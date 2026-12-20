//! Motor de compresión, inspección y extracción de archivos para RArchiver.
//!
//! Soporta formatos populares con dependencias permisivas (sin copyleft):
//! - ZIP (deflate y cifrado AES-256)
//! - 7Z (puro Rust vía `sevenz-rust2`, con cifrado AES-256)
//! - TAR, TAR.GZ, TAR.BZ2 (puro Rust `libbz2-rs-sys`), TAR.XZ y TAR.ZST
//!
//! Todas las rutas extraídas pasan por `safe_join_path` para impedir ataques
//! de path traversal (Zip-Slip) fuera de la carpeta de destino.

use std::fs::{self, File};
use std::io::{self, BufReader, BufWriter, Read, Write};
use std::path::{Component, Path, PathBuf};
use std::time::Instant;

use bzip2::read::BzDecoder;
use bzip2::write::BzEncoder;
use bzip2::Compression as BzCompression;
use flate2::read::GzDecoder;
use flate2::write::GzEncoder;
use flate2::Compression as GzCompression;
use sevenz_rust2::{
    encoder_options, Archive as SevenZArchive, ArchiveEntry as SevenZArchiveEntry, ArchiveReader,
    ArchiveWriter, Password,
};
use tar::{Archive as TarArchive, Builder as TarBuilder};
use walkdir::WalkDir;
use xz2::read::XzDecoder;
use xz2::write::XzEncoder;
use zip::write::SimpleFileOptions;
use zip::{AesMode, CompressionMethod, ZipArchive, ZipWriter};
use zstd::stream::read::Decoder as ZstdDecoder;
use zstd::stream::write::Encoder as ZstdEncoder;

use crate::error::{RArchiverError, RResult};
use crate::models::{
    ArchiveEntry, ArchiveFormat, ArchiveSummary, CompressRequest, OperationReport,
};

/// Detecta el formato de un archivo comprimido según su extensión doble o simple.
pub fn detect_archive_format(path: &str) -> Option<ArchiveFormat> {
    let lower = path.to_lowercase();
    if lower.ends_with(".tar.gz") || lower.ends_with(".tgz") {
        Some(ArchiveFormat::TarGz)
    } else if lower.ends_with(".tar.bz2") || lower.ends_with(".tbz2") {
        Some(ArchiveFormat::TarBz2)
    } else if lower.ends_with(".tar.xz") || lower.ends_with(".txz") {
        Some(ArchiveFormat::TarXz)
    } else if lower.ends_with(".tar.zst") || lower.ends_with(".tzst") {
        Some(ArchiveFormat::TarZst)
    } else if lower.ends_with(".tar") {
        Some(ArchiveFormat::Tar)
    } else if lower.ends_with(".zip") || lower.ends_with(".apk") || lower.ends_with(".jar") {
        Some(ArchiveFormat::Zip)
    } else if lower.ends_with(".7z") {
        Some(ArchiveFormat::SevenZ)
    } else {
        None
    }
}

/// Protege contra rutas maliciosas (`../`, prefijos absolutos, `C:\`) al extraer.
pub fn safe_join_path(dest_dir: &Path, raw_entry_path: &str) -> RResult<PathBuf> {
    let normalized = raw_entry_path.replace('\\', "/");
    let entry_path = Path::new(&normalized);
    let mut safe_relative = PathBuf::new();

    for component in entry_path.components() {
        match component {
            Component::Normal(part) => safe_relative.push(part),
            Component::CurDir => {}
            Component::ParentDir | Component::RootDir | Component::Prefix(_) => {
                return Err(RArchiverError::UnsafePath(raw_entry_path.to_string()));
            }
        }
    }

    Ok(dest_dir.join(safe_relative))
}

/// Inspecciona el contenido de un archivo comprimido sin extraerlo en disco.
pub fn inspect_archive(archive_path: &str, password: Option<String>) -> RResult<ArchiveSummary> {
    let path = Path::new(archive_path);
    if !path.exists() {
        return Err(RArchiverError::NotFound(archive_path.to_string()));
    }
    let format = detect_archive_format(archive_path)
        .ok_or_else(|| RArchiverError::UnsupportedFormat(archive_path.to_string()))?;
    let archive_size_bytes = fs::metadata(path)?.len();

    let (entries, is_encrypted) = match format {
        ArchiveFormat::Zip => inspect_zip(path)?,
        ArchiveFormat::SevenZ => inspect_sevenz(path, password.as_deref())?,
        ArchiveFormat::Tar => inspect_tar_reader(BufReader::new(File::open(path)?))?,
        ArchiveFormat::TarGz => inspect_tar_reader(GzDecoder::new(BufReader::new(File::open(path)?)))?,
        ArchiveFormat::TarBz2 => {
            inspect_tar_reader(BzDecoder::new(BufReader::new(File::open(path)?)))?
        }
        ArchiveFormat::TarXz => inspect_tar_reader(XzDecoder::new(BufReader::new(File::open(path)?)))?,
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            inspect_tar_reader(decoder)?
        }
    };

    let total_uncompressed_bytes = entries.iter().map(|e| e.uncompressed_size).sum();

    Ok(ArchiveSummary {
        archive_path: archive_path.to_string(),
        format,
        total_entries: entries.len() as u64,
        total_uncompressed_bytes,
        archive_size_bytes,
        is_encrypted,
        entries,
    })
}

fn inspect_zip(path: &Path) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;
    let mut entries = Vec::with_capacity(archive.len());
    let mut any_encrypted = false;

    for i in 0..archive.len() {
        let entry = archive.by_index_raw(i)?;
        let encrypted = entry.encrypted();
        any_encrypted |= encrypted;
        let full_path = entry.name()?.to_string();
        let display_name = Path::new(&full_path)
            .file_name()
            .map(|n| n.to_string_lossy().to_string())
            .unwrap_or_else(|| full_path.clone());

        entries.push(ArchiveEntry {
            name: display_name,
            path: full_path,
            is_dir: entry.is_dir(),
            uncompressed_size: entry.size(),
            compressed_size: entry.compressed_size(),
            encrypted,
            crc32: Some(entry.crc32()),
        });
    }

    Ok((entries, any_encrypted))
}

/// Convierte errores de `sevenz-rust2` en errores tipados amigables para la UI.
fn map_sevenz_error(err: sevenz_rust2::Error) -> RArchiverError {
    let msg = err.to_string();
    let lower = msg.to_lowercase();
    if lower.contains("passwordrequired")
        || lower.contains("maybebadpassword")
        || lower.contains("password")
    {
        RArchiverError::InvalidPassword
    } else {
        RArchiverError::SevenZ(msg)
    }
}

/// Distingue errores reales de contraseña de otros fallos de lectura/corrupción en ZIP.
fn map_zip_decrypt_error(err: zip::result::ZipError) -> RArchiverError {
    let lower = err.to_string().to_lowercase();
    if lower.contains("password") || lower.contains("decrypt") {
        RArchiverError::InvalidPassword
    } else {
        RArchiverError::Zip(err)
    }
}

fn inspect_sevenz(path: &Path, password: Option<&str>) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let pwd: Password = password.unwrap_or("").into();
    let archive = SevenZArchive::open_with_password(path, &pwd).map_err(map_sevenz_error)?;

    let mut entries = Vec::with_capacity(archive.files.len());
    let mut any_encrypted = false;

    for (index, file) in archive.files.iter().enumerate() {
        let encrypted = archive.is_file_encrypted(index);
        any_encrypted |= encrypted;

        let full_path = file.name().to_string();
        let display_name = Path::new(&full_path)
            .file_name()
            .map(|n| n.to_string_lossy().to_string())
            .unwrap_or_else(|| full_path.clone());

        entries.push(ArchiveEntry {
            name: display_name,
            path: full_path,
            is_dir: file.is_directory(),
            uncompressed_size: file.size(),
            compressed_size: file.compressed_size,
            encrypted,
            crc32: if file.has_crc { Some(file.crc as u32) } else { None },
        });
    }

    Ok((entries, any_encrypted))
}

fn inspect_tar_reader<R: Read>(reader: R) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let mut archive = TarArchive::new(reader);
    let mut entries = Vec::new();
    for item in archive.entries()? {
        let entry = item?;
        let full_path = entry.path()?.to_string_lossy().to_string();
        let display_name = Path::new(&full_path)
            .file_name()
            .map(|n| n.to_string_lossy().to_string())
            .unwrap_or_else(|| full_path.clone());
        let is_dir = entry.header().entry_type().is_dir();
        let size = entry.header().size()?;

        entries.push(ArchiveEntry {
            name: display_name,
            path: full_path,
            is_dir,
            uncompressed_size: size,
            compressed_size: size,
            encrypted: false,
            crc32: None,
        });
    }
    Ok((entries, false))
}

/// Extrae un archivo comprimido completo (o entradas seleccionadas) hacia `dest_dir`.
pub fn extract_archive(
    archive_path: &str,
    dest_dir: &str,
    password: Option<String>,
    selected_entries: Option<Vec<String>>,
    overwrite: bool,
) -> RResult<OperationReport> {
    let started = Instant::now();
    let path = Path::new(archive_path);
    if !path.exists() {
        return Err(RArchiverError::NotFound(archive_path.to_string()));
    }
    let dest = Path::new(dest_dir);
    fs::create_dir_all(dest)?;

    let format = detect_archive_format(archive_path)
        .ok_or_else(|| RArchiverError::UnsupportedFormat(archive_path.to_string()))?;

    let (processed_items, total_bytes, skipped_items) = match format {
        ArchiveFormat::Zip => extract_zip(
            path,
            dest,
            password.as_deref(),
            selected_entries.as_deref(),
            overwrite,
        )?,
        ArchiveFormat::SevenZ => extract_sevenz(
            path,
            dest,
            password.as_deref(),
            selected_entries.as_deref(),
            overwrite,
        )?,
        ArchiveFormat::Tar => extract_tar(
            BufReader::new(File::open(path)?),
            dest,
            selected_entries.as_deref(),
            overwrite,
        )?,
        ArchiveFormat::TarGz => extract_tar(
            GzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
            overwrite,
        )?,
        ArchiveFormat::TarBz2 => extract_tar(
            BzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
            overwrite,
        )?,
        ArchiveFormat::TarXz => extract_tar(
            XzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
            overwrite,
        )?,
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            extract_tar(decoder, dest, selected_entries.as_deref(), overwrite)?
        }
    };

    Ok(OperationReport {
        processed_items,
        total_bytes,
        output_path: dest_dir.to_string(),
        duration_ms: started.elapsed().as_millis() as u64,
        skipped_items,
    })
}

fn should_extract(entry_path: &str, selected: Option<&[String]>) -> bool {
    match selected {
        None => true,
        Some(list) if list.is_empty() => true,
        Some(list) => list
            .iter()
            .any(|s| entry_path == s || entry_path.starts_with(&format!("{}/", s.trim_end_matches('/')))),
    }
}

fn extract_zip(
    path: &Path,
    dest: &Path,
    password: Option<&str>,
    selected: Option<&[String]>,
    overwrite: bool,
) -> RResult<(u64, u64, u64)> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;
    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;

    for i in 0..archive.len() {
        let mut entry = if let Some(pwd) = password
            && !pwd.is_empty()
        {
            archive
                .by_index_decrypt(i, pwd.as_bytes())
                .map_err(map_zip_decrypt_error)?
        } else {
            archive.by_index(i).map_err(map_zip_decrypt_error)?
        };

        let raw_name = entry.name()?.to_string();
        if !should_extract(&raw_name, selected) {
            skipped += 1;
            continue;
        }

        let target = safe_join_path(dest, &raw_name)?;
        if entry.is_dir() {
            fs::create_dir_all(&target)?;
        } else {
            if target.exists() && !overwrite {
                return Err(RArchiverError::AlreadyExists(
                    target.to_string_lossy().to_string(),
                ));
            }
            if let Some(parent) = target.parent() {
                fs::create_dir_all(parent)?;
            }
            let mut out = BufWriter::new(File::create(&target)?);
            let bytes = io::copy(&mut entry, &mut out)?;
            out.flush()?;
            total_bytes = total_bytes.saturating_add(bytes);
        }
        processed += 1;
    }

    Ok((processed, total_bytes, skipped))
}

fn extract_sevenz(
    path: &Path,
    dest: &Path,
    password: Option<&str>,
    selected: Option<&[String]>,
    overwrite: bool,
) -> RResult<(u64, u64, u64)> {
    let pwd: Password = password.unwrap_or("").into();
    let file = File::open(path)?;
    let mut reader = ArchiveReader::new(file, pwd).map_err(map_sevenz_error)?;

    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;
    let mut closure_error: Option<RArchiverError> = None;

    let iter_result = reader.for_each_entries(|entry, data_reader| {
        if closure_error.is_some() {
            return Ok(false);
        }

        let raw_name = entry.name();
        if !should_extract(raw_name, selected) {
            skipped += 1;
            return Ok(true);
        }

        let target = match safe_join_path(dest, raw_name) {
            Ok(p) => p,
            Err(err) => {
                closure_error = Some(err);
                return Ok(false);
            }
        };

        if entry.is_directory() {
            if let Err(err) = fs::create_dir_all(&target) {
                closure_error = Some(RArchiverError::Io(err));
                return Ok(false);
            }
        } else {
            if target.exists() && !overwrite {
                closure_error = Some(RArchiverError::AlreadyExists(
                    target.to_string_lossy().to_string(),
                ));
                return Ok(false);
            }
            if let Some(parent) = target.parent() {
                if let Err(err) = fs::create_dir_all(parent) {
                    closure_error = Some(RArchiverError::Io(err));
                    return Ok(false);
                }
            }
            let out_file = match File::create(&target) {
                Ok(f) => f,
                Err(err) => {
                    closure_error = Some(RArchiverError::Io(err));
                    return Ok(false);
                }
            };
            let mut out = BufWriter::new(out_file);
            match io::copy(data_reader, &mut out).and_then(|bytes| out.flush().map(|_| bytes)) {
                Ok(bytes) => {
                    total_bytes = total_bytes.saturating_add(bytes);
                }
                Err(err) => {
                    closure_error = Some(RArchiverError::Io(err));
                    return Ok(false);
                }
            }
        }

        processed += 1;
        Ok(true)
    });

    if let Some(err) = closure_error {
        return Err(err);
    }

    iter_result.map_err(map_sevenz_error)?;
    Ok((processed, total_bytes, skipped))
}

fn extract_tar<R: Read>(
    reader: R,
    dest: &Path,
    selected: Option<&[String]>,
    overwrite: bool,
) -> RResult<(u64, u64, u64)> {
    let mut archive = TarArchive::new(reader);
    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;

    for item in archive.entries()? {
        let mut entry = item?;
        let raw_name = entry.path()?.to_string_lossy().to_string();
        if !should_extract(&raw_name, selected) {
            skipped += 1;
            continue;
        }
        let target = safe_join_path(dest, &raw_name)?;
        if entry.header().entry_type().is_dir() {
            fs::create_dir_all(&target)?;
        } else {
            if target.exists() && !overwrite {
                return Err(RArchiverError::AlreadyExists(
                    target.to_string_lossy().to_string(),
                ));
            }
            if let Some(parent) = target.parent() {
                fs::create_dir_all(parent)?;
            }
            let mut out = BufWriter::new(File::create(&target)?);
            let bytes = io::copy(&mut entry, &mut out)?;
            out.flush()?;
            total_bytes = total_bytes.saturating_add(bytes);
        }
        processed += 1;
    }

    Ok((processed, total_bytes, skipped))
}

/// Comprime una lista de rutas (archivos o carpetas) en el formato solicitado.
pub fn compress_entries(request: &CompressRequest) -> RResult<OperationReport> {
    if request.source_paths.is_empty() {
        return Err(RArchiverError::InvalidInput(
            "Debes seleccionar al menos un archivo o carpeta para comprimir".to_string(),
        ));
    }

    let started = Instant::now();
    let out_path = Path::new(&request.output_path);
    if let Some(parent) = out_path.parent() {
        fs::create_dir_all(parent)?;
    }

    let level = request.compression_level.min(9);

    let existed_before = out_path.exists();
    let result = match request.format {
        ArchiveFormat::Zip => compress_zip(request, out_path, level),
        ArchiveFormat::SevenZ => compress_sevenz(request, out_path, level),
        ArchiveFormat::Tar => File::create(out_path)
            .map(BufWriter::new)
            .map_err(RArchiverError::Io)
            .and_then(|file| compress_tar(file, &request.source_paths)),
        ArchiveFormat::TarGz => File::create(out_path)
            .map(|f| GzEncoder::new(BufWriter::new(f), GzCompression::new(level as u32)))
            .map_err(RArchiverError::Io)
            .and_then(|enc| compress_tar(enc, &request.source_paths)),
        ArchiveFormat::TarBz2 => File::create(out_path)
            .map(|f| {
                BzEncoder::new(
                    BufWriter::new(f),
                    BzCompression::new(level.clamp(1, 9) as u32),
                )
            })
            .map_err(RArchiverError::Io)
            .and_then(|enc| compress_tar(enc, &request.source_paths)),
        ArchiveFormat::TarXz => File::create(out_path)
            .map(|f| XzEncoder::new(BufWriter::new(f), level as u32))
            .map_err(RArchiverError::Io)
            .and_then(|enc| compress_tar(enc, &request.source_paths)),
        ArchiveFormat::TarZst => {
            let zstd_level = (level as i32 * 2).clamp(1, 19);
            File::create(out_path)
                .map_err(RArchiverError::Io)
                .and_then(|f| {
                    let mut enc = ZstdEncoder::new(BufWriter::new(f), zstd_level)?;
                    let res = compress_tar(&mut enc, &request.source_paths)?;
                    enc.finish()?;
                    Ok(res)
                })
        }
    };

    let (processed_items, total_bytes) = match result {
        Ok(stats) => stats,
        Err(err) => {
            // Evitamos dejar archivos comprimidos corruptos o incompletos si falla la operación.
            if !existed_before && out_path.exists() {
                let _ = fs::remove_file(out_path);
            }
            return Err(err);
        }
    };

    Ok(OperationReport {
        processed_items,
        total_bytes,
        output_path: request.output_path.clone(),
        duration_ms: started.elapsed().as_millis() as u64,
        skipped_items: 0,
    })
}

fn compress_zip(request: &CompressRequest, out_path: &Path, level: u8) -> RResult<(u64, u64)> {
    let file = File::create(out_path)?;
    let mut writer = ZipWriter::new(file);
    let mut options = if level == 0 {
        SimpleFileOptions::default().compression_method(CompressionMethod::Stored)
    } else {
        SimpleFileOptions::default()
            .compression_method(CompressionMethod::Deflated)
            .compression_level(Some(level as i64))
    };

    if let Some(pwd) = request.password.as_deref()
        && !pwd.is_empty()
    {
        options = options.with_aes_encryption(AesMode::Aes256, pwd);
    }

    let mut processed = 0u64;
    let mut total_bytes = 0u64;

    for raw in &request.source_paths {
        let src = Path::new(raw);
        if !src.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        let base_parent = src.parent().unwrap_or_else(|| Path::new(""));

        for item in WalkDir::new(src) {
            let entry = item?;
            let path = entry.path();
            let rel = path
                .strip_prefix(base_parent)
                .unwrap_or(path)
                .to_string_lossy()
                .replace('\\', "/");

            if path.is_dir() {
                writer.add_directory(format!("{}/", rel.trim_end_matches('/')), options)?;
            } else {
                writer.start_file(&rel, options)?;
                let mut input = BufReader::new(File::open(path)?);
                let bytes = io::copy(&mut input, &mut writer)?;
                total_bytes = total_bytes.saturating_add(bytes);
                processed += 1;
            }
        }
    }

    writer.finish()?;
    Ok((processed, total_bytes))
}

fn compress_sevenz(request: &CompressRequest, out_path: &Path, level: u8) -> RResult<(u64, u64)> {
    // Escribimos directamente cada ruta en el ArchiveWriter sin copiar archivos a un staging temporal.
    let mut writer = ArchiveWriter::create(out_path).map_err(map_sevenz_error)?;

    let mut methods = Vec::with_capacity(2);
    if let Some(pwd) = request.password.as_deref()
        && !pwd.is_empty()
    {
        methods.push(encoder_options::AesEncoderOptions::new(pwd.into()).into());
    }
    methods.push(encoder_options::Lzma2Options::from_level(level.min(9) as u32).into());
    writer.set_content_methods(methods);

    let mut processed = 0u64;
    let mut total_bytes = 0u64;

    for raw in &request.source_paths {
        let src = Path::new(raw);
        if !src.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        let base_parent = src.parent().unwrap_or_else(|| Path::new(""));

        for item in WalkDir::new(src) {
            let entry = item?;
            let path = entry.path();
            let rel = path
                .strip_prefix(base_parent)
                .unwrap_or(path)
                .to_string_lossy()
                .replace('\\', "/");

            if rel.is_empty() {
                continue;
            }

            let sz_entry = SevenZArchiveEntry::from_path(path, rel);
            if path.is_dir() {
                writer
                    .push_archive_entry(sz_entry, None::<File>)
                    .map_err(map_sevenz_error)?;
            } else {
                let file_len = fs::metadata(path)?.len();
                let reader = if file_len == 0 {
                    None
                } else {
                    Some(File::open(path)?)
                };
                writer
                    .push_archive_entry(sz_entry, reader)
                    .map_err(map_sevenz_error)?;
                processed += 1;
                total_bytes = total_bytes.saturating_add(file_len);
            }
        }
    }

    writer.finish()?;
    Ok((processed, total_bytes))
}

fn compress_tar<W: Write>(writer: W, source_paths: &[String]) -> RResult<(u64, u64)> {
    let mut builder = TarBuilder::new(writer);
    let mut processed = 0u64;
    let mut total_bytes = 0u64;

    for raw in source_paths {
        let src = Path::new(raw);
        if !src.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        let name = src
            .file_name()
            .ok_or_else(|| RArchiverError::InvalidInput("Ruta inválida para TAR".to_string()))?;

        if src.is_dir() {
            builder.append_dir_all(name, src)?;
            for item in WalkDir::new(src) {
                let entry = item?;
                if entry.file_type().is_file() {
                    processed += 1;
                    total_bytes = total_bytes.saturating_add(entry.metadata()?.len());
                }
            }
        } else {
            builder.append_path_with_name(src, name)?;
            processed += 1;
            total_bytes = total_bytes.saturating_add(fs::metadata(src)?.len());
        }
    }

    builder.finish()?;
    Ok((processed, total_bytes))
}

/// Lee hasta `max_bytes` de una entrada puntual dentro de un archivo comprimido
/// sin extraer todo el contenedor a disco (útil para el visor nativo de texto).
pub fn read_archive_entry_preview(
    archive_path: &str,
    entry_path: &str,
    password: Option<&str>,
    max_bytes: usize,
) -> RResult<(Vec<u8>, u64, bool)> {
    let path = Path::new(archive_path);
    if !path.exists() {
        return Err(RArchiverError::NotFound(archive_path.to_string()));
    }
    let format = detect_archive_format(archive_path)
        .ok_or_else(|| RArchiverError::UnsupportedFormat(archive_path.to_string()))?;
    let wanted = entry_path.replace('\\', "/");

    match format {
        ArchiveFormat::Zip => {
            let file = File::open(path)?;
            let mut archive = ZipArchive::new(file)?;
            for i in 0..archive.len() {
                let mut entry = if let Some(pwd) = password
                    && !pwd.is_empty()
                {
                    archive
                        .by_index_decrypt(i, pwd.as_bytes())
                        .map_err(|_| RArchiverError::InvalidPassword)?
                } else {
                    archive.by_index(i)?
                };
                if entry.name()?.replace('\\', "/") == wanted {
                    if entry.is_dir() {
                        return Err(RArchiverError::InvalidInput(
                            "La entrada seleccionada es una carpeta".to_string(),
                        ));
                    }
                    let total_size = entry.size();
                    let (buf, truncated) = read_limited(&mut entry, max_bytes)?;
                    let is_trunc = truncated || total_size > buf.len() as u64;
                    return Ok((buf, total_size, is_trunc));
                }
            }
            Err(RArchiverError::NotFound(entry_path.to_string()))
        }
        ArchiveFormat::SevenZ => {
            let pwd: Password = password.unwrap_or("").into();
            let file = File::open(path)?;
            let mut reader = ArchiveReader::new(file, pwd).map_err(map_sevenz_error)?;
            let mut found: Option<(Vec<u8>, u64, bool)> = None;
            let mut closure_error: Option<RArchiverError> = None;

            let iter_result = reader.for_each_entries(|entry, data_reader| {
                if found.is_some() || closure_error.is_some() {
                    return Ok(false);
                }
                if entry.name().replace('\\', "/") == wanted {
                    if entry.is_directory() {
                        closure_error = Some(RArchiverError::InvalidInput(
                            "La entrada seleccionada es una carpeta".to_string(),
                        ));
                        return Ok(false);
                    }
                    let total_size = entry.size();
                    match read_limited(data_reader, max_bytes) {
                        Ok((buf, truncated)) => {
                            let is_trunc = truncated || total_size > buf.len() as u64;
                            found = Some((buf, total_size, is_trunc));
                        }
                        Err(err) => {
                            closure_error = Some(RArchiverError::Io(err));
                        }
                    }
                    return Ok(false);
                }
                Ok(true)
            });

            if let Some(err) = closure_error {
                return Err(err);
            }
            if let Some(res) = found {
                return Ok(res);
            }
            iter_result.map_err(map_sevenz_error)?;
            Err(RArchiverError::NotFound(entry_path.to_string()))
        }
        ArchiveFormat::Tar => read_tar_entry_preview(BufReader::new(File::open(path)?), &wanted, max_bytes),
        ArchiveFormat::TarGz => read_tar_entry_preview(
            GzDecoder::new(BufReader::new(File::open(path)?)),
            &wanted,
            max_bytes,
        ),
        ArchiveFormat::TarBz2 => read_tar_entry_preview(
            BzDecoder::new(BufReader::new(File::open(path)?)),
            &wanted,
            max_bytes,
        ),
        ArchiveFormat::TarXz => read_tar_entry_preview(
            XzDecoder::new(BufReader::new(File::open(path)?)),
            &wanted,
            max_bytes,
        ),
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            read_tar_entry_preview(decoder, &wanted, max_bytes)
        }
    }
}

fn read_tar_entry_preview<R: Read>(
    reader: R,
    wanted: &str,
    max_bytes: usize,
) -> RResult<(Vec<u8>, u64, bool)> {
    let mut archive = TarArchive::new(reader);
    for item in archive.entries()? {
        let mut entry = item?;
        let name = entry.path()?.to_string_lossy().replace('\\', "/");
        if name == wanted {
            if entry.header().entry_type().is_dir() {
                return Err(RArchiverError::InvalidInput(
                    "La entrada seleccionada es una carpeta".to_string(),
                ));
            }
            let total_size = entry.header().size()?;
            let (buf, truncated) = read_limited(&mut entry, max_bytes)?;
            let is_trunc = truncated || total_size > buf.len() as u64;
            return Ok((buf, total_size, is_trunc));
        }
    }
    Err(RArchiverError::NotFound(wanted.to_string()))
}

fn read_limited<R: Read + ?Sized>(reader: &mut R, max_bytes: usize) -> io::Result<(Vec<u8>, bool)> {
    let mut buf = Vec::with_capacity(max_bytes.min(64 * 1024));
    reader.take((max_bytes as u64) + 1).read_to_end(&mut buf)?;
    if buf.len() > max_bytes {
        buf.truncate(max_bytes);
        Ok((buf, true))
    } else {
        Ok((buf, false))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::tempdir;

    #[test]
    fn bloquea_rutas_inseguras_zip_slip() {
        let dest = Path::new("/tmp/salida");
        assert!(safe_join_path(dest, "../../etc/passwd").is_err());
        assert!(safe_join_path(dest, "/absoluta/archivo.txt").is_err());
        assert_eq!(
            safe_join_path(dest, "docs/archivo.txt").expect("segura"),
            dest.join("docs/archivo.txt")
        );
    }

    #[test]
    fn comprime_inspecciona_y_extrae_zip_con_clave() {
        let dir = tempdir().expect("tempdir");
        let source = dir.path().join("notas.txt");
        fs::write(&source, b"Hola desde RArchiver en Rust!").expect("write");

        let zip_path = dir.path().join("paquete.zip");
        let out_dir = dir.path().join("extraido");

        let req = CompressRequest {
            source_paths: vec![source.to_string_lossy().to_string()],
            output_path: zip_path.to_string_lossy().to_string(),
            format: ArchiveFormat::Zip,
            compression_level: 6,
            password: Some("clave123".to_string()),
        };

        let report = compress_entries(&req).expect("comprimir zip");
        assert_eq!(report.processed_items, 1);

        let summary = inspect_archive(zip_path.to_str().expect("utf8"), None).expect("inspeccionar");
        assert!(summary.is_encrypted);
        assert_eq!(summary.total_entries, 1);

        extract_archive(
            zip_path.to_str().expect("utf8"),
            out_dir.to_str().expect("utf8"),
            Some("clave123".to_string()),
            None,
            false,
        )
        .expect("extraer");

        let extracted = fs::read_to_string(out_dir.join("notas.txt")).expect("leer extraido");
        assert_eq!(extracted, "Hola desde RArchiver en Rust!");

        // Sin overwrite debe fallar en lugar de sobrescribir silenciosamente.
        assert!(matches!(
            extract_archive(
                zip_path.to_str().expect("utf8"),
                out_dir.to_str().expect("utf8"),
                Some("clave123".to_string()),
                None,
                false,
            ),
            Err(RArchiverError::AlreadyExists(_))
        ));
    }

    #[test]
    fn comprime_y_extrae_tar_gz() {
        let dir = tempdir().expect("tempdir");
        let source = dir.path().join("datos.json");
        fs::write(&source, br#"{"motor":"rust"}"#).expect("write");

        let tgz_path = dir.path().join("datos.tar.gz");
        let out_dir = dir.path().join("out_tgz");

        let req = CompressRequest {
            source_paths: vec![source.to_string_lossy().to_string()],
            output_path: tgz_path.to_string_lossy().to_string(),
            format: ArchiveFormat::TarGz,
            compression_level: 4,
            password: None,
        };
        compress_entries(&req).expect("comprimir tar.gz");

        let summary = inspect_archive(tgz_path.to_str().expect("utf8"), None).expect("inspeccionar");
        assert_eq!(summary.format, ArchiveFormat::TarGz);
        assert_eq!(summary.total_entries, 1);

        extract_archive(
            tgz_path.to_str().expect("utf8"),
            out_dir.to_str().expect("utf8"),
            None,
            None,
            false,
        )
        .expect("extraer tar.gz");
        assert!(out_dir.join("datos.json").exists());
    }

    #[test]
    fn sevenz_multiorigen_detecta_cifrado_y_extrae_selectivamente() {
        let dir = tempdir().expect("tempdir");
        let file_a = dir.path().join("uno.txt");
        let file_b = dir.path().join("dos.txt");
        fs::write(&file_a, b"Contenido uno").expect("write a");
        fs::write(&file_b, b"Contenido dos").expect("write b");

        let plain_path = dir.path().join("plano.7z");
        let enc_path = dir.path().join("cifrado.7z");
        let out_dir = dir.path().join("out_7z");

        compress_entries(&CompressRequest {
            source_paths: vec![
                file_a.to_string_lossy().to_string(),
                file_b.to_string_lossy().to_string(),
            ],
            output_path: plain_path.to_string_lossy().to_string(),
            format: ArchiveFormat::SevenZ,
            compression_level: 5,
            password: None,
        })
        .expect("comprimir 7z plano");

        let plain_summary = inspect_archive(plain_path.to_str().expect("utf8"), None)
            .expect("inspeccionar 7z plano");
        assert!(!plain_summary.is_encrypted);
        assert_eq!(plain_summary.total_entries, 2);

        let report = extract_archive(
            plain_path.to_str().expect("utf8"),
            out_dir.to_str().expect("utf8"),
            None,
            Some(vec!["uno.txt".to_string()]),
            false,
        )
        .expect("extraer selectivo 7z");
        assert_eq!(report.processed_items, 1);
        assert_eq!(report.skipped_items, 1);
        assert!(out_dir.join("uno.txt").exists());
        assert!(!out_dir.join("dos.txt").exists());

        compress_entries(&CompressRequest {
            source_paths: vec![file_a.to_string_lossy().to_string()],
            output_path: enc_path.to_string_lossy().to_string(),
            format: ArchiveFormat::SevenZ,
            compression_level: 3,
            password: Some("clave7z".to_string()),
        })
        .expect("comprimir 7z cifrado");

        let enc_summary = inspect_archive(
            enc_path.to_str().expect("utf8"),
            Some("clave7z".to_string()),
        )
        .expect("inspeccionar 7z cifrado");
        assert!(enc_summary.is_encrypted);
    }

    #[test]
    fn previsualiza_binario_dentro_de_zip() {
        let dir = tempdir().expect("tempdir");
        let img = dir.path().join("icono.png");
        let payload = vec![0x89u8, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];
        fs::write(&img, &payload).expect("write png");

        let zip_path = dir.path().join("media.zip");
        compress_entries(&CompressRequest {
            source_paths: vec![img.to_string_lossy().to_string()],
            output_path: zip_path.to_string_lossy().to_string(),
            format: ArchiveFormat::Zip,
            compression_level: 3,
            password: None,
        })
        .expect("compress");

        let (bytes, total, truncated) =
            read_archive_entry_preview(zip_path.to_str().expect("utf8"), "icono.png", None, 4096)
                .expect("preview");
        assert!(!truncated);
        assert_eq!(total, payload.len() as u64);
        assert_eq!(bytes, payload);
    }
}

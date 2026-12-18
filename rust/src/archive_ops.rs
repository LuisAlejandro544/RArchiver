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
use sevenz_rust2::{Archive as SevenZArchive, Password};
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

fn inspect_sevenz(path: &Path, password: Option<&str>) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let pwd: Password = password.unwrap_or("").into();
    let archive = SevenZArchive::open_with_password(path, &pwd)
        .map_err(|e| RArchiverError::SevenZ(e.to_string()))?;

    let mut entries = Vec::with_capacity(archive.files.len());
    for file in &archive.files {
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
            encrypted: password.is_some(),
            crc32: if file.has_crc { Some(file.crc as u32) } else { None },
        });
    }

    Ok((entries, password.is_some()))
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
        ArchiveFormat::Zip => {
            extract_zip(path, dest, password.as_deref(), selected_entries.as_deref())?
        }
        ArchiveFormat::SevenZ => extract_sevenz(path, dest, password.as_deref())?,
        ArchiveFormat::Tar => extract_tar(
            BufReader::new(File::open(path)?),
            dest,
            selected_entries.as_deref(),
        )?,
        ArchiveFormat::TarGz => extract_tar(
            GzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
        )?,
        ArchiveFormat::TarBz2 => extract_tar(
            BzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
        )?,
        ArchiveFormat::TarXz => extract_tar(
            XzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
        )?,
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            extract_tar(decoder, dest, selected_entries.as_deref())?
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
) -> RResult<(u64, u64, u64)> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;
    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;

    for i in 0..archive.len() {
        let mut entry = if let Some(pwd) = password {
            archive
                .by_index_decrypt(i, pwd.as_bytes())
                .map_err(|_| RArchiverError::InvalidPassword)?
        } else {
            archive.by_index(i)?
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

fn extract_sevenz(path: &Path, dest: &Path, password: Option<&str>) -> RResult<(u64, u64, u64)> {
    if let Some(pwd) = password {
        sevenz_rust2::decompress_file_with_password(path, dest, pwd.into())
            .map_err(|e| RArchiverError::SevenZ(e.to_string()))?;
    } else {
        sevenz_rust2::decompress_file(path, dest)
            .map_err(|e| RArchiverError::SevenZ(e.to_string()))?;
    }

    let mut count = 0u64;
    let mut bytes = 0u64;
    for item in WalkDir::new(dest).into_iter().filter_map(Result::ok) {
        if item.file_type().is_file() {
            count += 1;
            bytes = bytes.saturating_add(item.metadata().map(|m| m.len()).unwrap_or(0));
        }
    }
    Ok((count, bytes, 0))
}

fn extract_tar<R: Read>(
    reader: R,
    dest: &Path,
    selected: Option<&[String]>,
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

    let (processed_items, total_bytes) = match request.format {
        ArchiveFormat::Zip => compress_zip(request, out_path, level)?,
        ArchiveFormat::SevenZ => compress_sevenz(request, out_path)?,
        ArchiveFormat::Tar => {
            let file = BufWriter::new(File::create(out_path)?);
            compress_tar(file, &request.source_paths)?
        }
        ArchiveFormat::TarGz => {
            let enc = GzEncoder::new(
                BufWriter::new(File::create(out_path)?),
                GzCompression::new(level as u32),
            );
            compress_tar(enc, &request.source_paths)?
        }
        ArchiveFormat::TarBz2 => {
            let enc = BzEncoder::new(
                BufWriter::new(File::create(out_path)?),
                BzCompression::new(level.clamp(1, 9) as u32),
            );
            compress_tar(enc, &request.source_paths)?
        }
        ArchiveFormat::TarXz => {
            let enc = XzEncoder::new(BufWriter::new(File::create(out_path)?), level as u32);
            compress_tar(enc, &request.source_paths)?
        }
        ArchiveFormat::TarZst => {
            let zstd_level = (level as i32 * 2).clamp(1, 19);
            let mut enc = ZstdEncoder::new(BufWriter::new(File::create(out_path)?), zstd_level)?;
            let res = compress_tar(&mut enc, &request.source_paths)?;
            enc.finish()?;
            res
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

        for entry in WalkDir::new(src).into_iter().filter_map(Result::ok) {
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

fn compress_sevenz(request: &CompressRequest, out_path: &Path) -> RResult<(u64, u64)> {
    // `sevenz-rust2` comprime un origen único de forma directa. Si el usuario
    // selecciona varias rutas, preparamos un staging temporal limpio.
    let mut temp_staging = None;
    let source_root: PathBuf = if request.source_paths.len() == 1 {
        PathBuf::from(&request.source_paths[0])
    } else {
        let staging = std::env::temp_dir().join(format!("rarchiver_{}", uuid::Uuid::new_v4()));
        fs::create_dir_all(&staging)?;
        crate::fs_ops::copy_entries(
            &request.source_paths,
            staging.to_str().unwrap_or_default(),
            true,
        )?;
        temp_staging = Some(staging.clone());
        staging
    };

    let result = if let Some(pwd) = request.password.as_deref()
        && !pwd.is_empty()
    {
        sevenz_rust2::compress_to_path_encrypted(&source_root, out_path, pwd.into())
    } else {
        sevenz_rust2::compress_to_path(&source_root, out_path)
    };

    if let Some(staging) = temp_staging {
        let _ = fs::remove_dir_all(staging);
    }

    result.map_err(|e| RArchiverError::SevenZ(e.to_string()))?;

    let mut count = 0u64;
    let mut bytes = 0u64;
    for raw in &request.source_paths {
        for item in WalkDir::new(raw).into_iter().filter_map(Result::ok) {
            if item.file_type().is_file() {
                count += 1;
                bytes = bytes.saturating_add(item.metadata().map(|m| m.len()).unwrap_or(0));
            }
        }
    }
    Ok((count, bytes))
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
            for item in WalkDir::new(src).into_iter().filter_map(Result::ok) {
                if item.file_type().is_file() {
                    processed += 1;
                    total_bytes = total_bytes
                        .saturating_add(item.metadata().map(|m| m.len()).unwrap_or(0));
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
        )
        .expect("extraer");

        let extracted = fs::read_to_string(out_dir.join("notas.txt")).expect("leer extraido");
        assert_eq!(extracted, "Hola desde RArchiver en Rust!");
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
        )
        .expect("extraer tar.gz");
        assert!(out_dir.join("datos.json").exists());
    }
}

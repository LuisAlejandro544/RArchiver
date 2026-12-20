//! Motor modular de compresión, inspección y extracción de archivos para RArchiver.
//!
//! Submódulos:
//! - `common`: protección anti Zip-Slip (`safe_join_path`), filtros y lectura limitada.
//! - `zip_ops`: ZIP (deflate/stored y cifrado AES-256).
//! - `sevenz_ops`: 7Z (puro Rust vía `sevenz-rust2`, LZMA2 y AES-256).
//! - `tar_ops`: TAR, TAR.GZ, TAR.BZ2 (`libbz2-rs-sys`), TAR.XZ y TAR.ZST.
//! - `rar_ops`: RAR (puro Rust vía `unrar-rs`, solo inspección y extracción bajo licencia UnRAR).

mod common;
pub mod rar_ops;
mod sevenz_ops;
mod tar_ops;
mod zip_ops;

use std::fs::{self, File};
use std::io::{BufReader, BufWriter};
use std::path::Path;
use std::time::Instant;

use bzip2::read::BzDecoder;
use bzip2::write::BzEncoder;
use bzip2::Compression as BzCompression;
use flate2::read::GzDecoder;
use flate2::write::GzEncoder;
use flate2::Compression as GzCompression;
use xz2::read::XzDecoder;
use xz2::write::XzEncoder;
use zstd::stream::read::Decoder as ZstdDecoder;
use zstd::stream::write::Encoder as ZstdEncoder;

use crate::error::{RArchiverError, RResult};
use crate::models::{ArchiveFormat, ArchiveSummary, CompressRequest, OperationReport};

pub use common::safe_join_path;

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
    } else if rar_ops::is_rar_path(&lower) {
        Some(ArchiveFormat::Rar)
    } else {
        None
    }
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
        ArchiveFormat::Zip => zip_ops::inspect_zip(path)?,
        ArchiveFormat::SevenZ => sevenz_ops::inspect_sevenz(path, password.as_deref())?,
        ArchiveFormat::Rar => rar_ops::inspect_rar(path, password.as_deref())?,
        ArchiveFormat::Tar => tar_ops::inspect_tar_reader(BufReader::new(File::open(path)?))?,
        ArchiveFormat::TarGz => {
            tar_ops::inspect_tar_reader(GzDecoder::new(BufReader::new(File::open(path)?)))?
        }
        ArchiveFormat::TarBz2 => {
            tar_ops::inspect_tar_reader(BzDecoder::new(BufReader::new(File::open(path)?)))?
        }
        ArchiveFormat::TarXz => {
            tar_ops::inspect_tar_reader(XzDecoder::new(BufReader::new(File::open(path)?)))?
        }
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            tar_ops::inspect_tar_reader(decoder)?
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

/// Extrae un archivo comprimido completo (o entradas seleccionadas) hacia `dest_dir`.
pub fn extract_archive(
    archive_path: &str,
    dest_dir: &str,
    password: Option<String>,
    selected_entries: Option<Vec<String>>,
    overwrite: bool,
    task_id: Option<&str>,
) -> RResult<OperationReport> {
    let started = Instant::now();
    let path = Path::new(archive_path);
    if !path.exists() {
        return Err(RArchiverError::NotFound(archive_path.to_string()));
    }
    let dest = Path::new(dest_dir);
    let format = detect_archive_format(archive_path)
        .ok_or_else(|| RArchiverError::UnsupportedFormat(archive_path.to_string()))?;
    fs::create_dir_all(dest)?;

    let archive_size_hint = fs::metadata(path).map(|m| m.len()).unwrap_or(0);
    let guard = crate::progress_ops::begin_task(task_id, "Extrayendo", 0, archive_size_hint);
    let control = guard.as_ref().map(|g| g.control());

    let (processed_items, total_bytes, skipped_items) = match format {
        ArchiveFormat::Zip => zip_ops::extract_zip(
            path,
            dest,
            password.as_deref(),
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::SevenZ => sevenz_ops::extract_sevenz(
            path,
            dest,
            password.as_deref(),
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::Rar => rar_ops::extract_rar(
            path,
            dest,
            password.as_deref(),
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::Tar => tar_ops::extract_tar(
            BufReader::new(File::open(path)?),
            dest,
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::TarGz => tar_ops::extract_tar(
            GzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::TarBz2 => tar_ops::extract_tar(
            BzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::TarXz => tar_ops::extract_tar(
            XzDecoder::new(BufReader::new(File::open(path)?)),
            dest,
            selected_entries.as_deref(),
            overwrite,
            control,
        )?,
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            tar_ops::extract_tar(decoder, dest, selected_entries.as_deref(), overwrite, control)?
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

/// Comprime una lista de rutas (archivos o carpetas) en el formato solicitado.
pub fn compress_entries(request: &CompressRequest) -> RResult<OperationReport> {
    if request.source_paths.is_empty() {
        return Err(RArchiverError::InvalidInput(
            "Debes seleccionar al menos un archivo o carpeta para comprimir".to_string(),
        ));
    }

    if request.format == ArchiveFormat::Rar {
        return Err(RArchiverError::UnsupportedFormat(
            "La compresión en formato .rar no está soportada ni permitida por la licencia oficial RARLAB UnRAR (solo extracción)"
                .to_string(),
        ));
    }

    let started = Instant::now();
    let out_path = Path::new(&request.output_path);
    if let Some(parent) = out_path.parent() {
        fs::create_dir_all(parent)?;
    }

    let level = request.compression_level.min(9);
    let (total_items, total_bytes_hint) = common::prescan_paths(&request.source_paths);
    let guard = crate::progress_ops::begin_task(
        request.task_id.as_deref(),
        "Comprimiendo",
        total_items,
        total_bytes_hint,
    );
    let control = guard.as_ref().map(|g| g.control());

    let existed_before = out_path.exists();
    let result = match request.format {
        ArchiveFormat::Zip => zip_ops::compress_zip(request, out_path, level, control),
        ArchiveFormat::SevenZ => sevenz_ops::compress_sevenz(request, out_path, level, control),
        ArchiveFormat::Tar => File::create(out_path)
            .map(BufWriter::new)
            .map_err(RArchiverError::Io)
            .and_then(|file| tar_ops::compress_tar(file, &request.source_paths, control)),
        ArchiveFormat::TarGz => File::create(out_path)
            .map(|f| GzEncoder::new(BufWriter::new(f), GzCompression::new(level as u32)))
            .map_err(RArchiverError::Io)
            .and_then(|enc| tar_ops::compress_tar(enc, &request.source_paths, control)),
        ArchiveFormat::TarBz2 => File::create(out_path)
            .map(|f| {
                BzEncoder::new(
                    BufWriter::new(f),
                    BzCompression::new(level.clamp(1, 9) as u32),
                )
            })
            .map_err(RArchiverError::Io)
            .and_then(|enc| tar_ops::compress_tar(enc, &request.source_paths, control)),
        ArchiveFormat::TarXz => File::create(out_path)
            .map(|f| XzEncoder::new(BufWriter::new(f), level as u32))
            .map_err(RArchiverError::Io)
            .and_then(|enc| tar_ops::compress_tar(enc, &request.source_paths, control)),
        ArchiveFormat::TarZst => {
            let zstd_level = (level as i32 * 2).clamp(1, 19);
            File::create(out_path)
                .map_err(RArchiverError::Io)
                .and_then(|f| {
                    let mut enc = ZstdEncoder::new(BufWriter::new(f), zstd_level)?;
                    let res = tar_ops::compress_tar(&mut enc, &request.source_paths, control)?;
                    enc.finish()?;
                    Ok(res)
                })
        }
        ArchiveFormat::Rar => Err(RArchiverError::UnsupportedFormat(
            "La compresión en formato .rar no está permitida por la licencia oficial RARLAB UnRAR"
                .to_string(),
        )),
    };

    let (processed_items, total_bytes) = match result {
        Ok(stats) => stats,
        Err(err) => {
            // Evitamos dejar archivos comprimidos corruptos o incompletos si falla o se aborta la operación.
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

/// Lee hasta `max_bytes` de una entrada puntual dentro de un archivo comprimido
/// sin extraer todo el contenedor a disco (útil para los visores nativos).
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
    let wanted = entry_path.replace('\\', "/");
    let format = detect_archive_format(archive_path)
        .ok_or_else(|| RArchiverError::UnsupportedFormat(archive_path.to_string()))?;

    match format {
        ArchiveFormat::Zip => zip_ops::read_zip_entry_preview(path, &wanted, password, max_bytes),
        ArchiveFormat::SevenZ => {
            sevenz_ops::read_sevenz_entry_preview(path, &wanted, password, max_bytes)
        }
        ArchiveFormat::Rar => rar_ops::read_rar_entry_preview(path, &wanted, password, max_bytes),
        ArchiveFormat::Tar => {
            tar_ops::read_tar_entry_preview(BufReader::new(File::open(path)?), &wanted, max_bytes)
        }
        ArchiveFormat::TarGz => tar_ops::read_tar_entry_preview(
            GzDecoder::new(BufReader::new(File::open(path)?)),
            &wanted,
            max_bytes,
        ),
        ArchiveFormat::TarBz2 => tar_ops::read_tar_entry_preview(
            BzDecoder::new(BufReader::new(File::open(path)?)),
            &wanted,
            max_bytes,
        ),
        ArchiveFormat::TarXz => tar_ops::read_tar_entry_preview(
            XzDecoder::new(BufReader::new(File::open(path)?)),
            &wanted,
            max_bytes,
        ),
        ArchiveFormat::TarZst => {
            let decoder = ZstdDecoder::new(BufReader::new(File::open(path)?))?;
            tar_ops::read_tar_entry_preview(decoder, &wanted, max_bytes)
        }
    }
}

#[cfg(test)]
mod tests;

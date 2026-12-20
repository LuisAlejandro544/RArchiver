//! Operaciones de inspección, extracción, compresión y vista previa para ZIP.
//!
//! Usa la crate permisiva `zip` (MIT) con soporte deflate, stored y cifrado AES-256.

use std::fs::{self, File};
use std::io::{BufReader, BufWriter, Write};
use std::path::Path;
use std::sync::Arc;

use walkdir::WalkDir;
use zip::write::SimpleFileOptions;
use zip::{AesMode, CompressionMethod, ZipArchive, ZipWriter};

use crate::error::{RArchiverError, RResult};
use crate::models::{ArchiveEntry, CompressRequest};
use crate::progress_ops::{check_cancelled, copy_with_progress, TaskControl};

use super::common::{display_name_from_path, read_limited, safe_join_path, should_extract};

/// Distingue errores reales de contraseña de otros fallos de lectura/corrupción en ZIP.
pub(super) fn map_zip_decrypt_error(err: zip::result::ZipError) -> RArchiverError {
    let lower = err.to_string().to_lowercase();
    if lower.contains("password") || lower.contains("decrypt") {
        RArchiverError::InvalidPassword
    } else {
        RArchiverError::Zip(err)
    }
}

pub(super) fn inspect_zip(path: &Path) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;
    let mut entries = Vec::with_capacity(archive.len());
    let mut any_encrypted = false;

    for i in 0..archive.len() {
        let entry = archive.by_index_raw(i)?;
        let encrypted = entry.encrypted();
        any_encrypted |= encrypted;
        let full_path = entry.name()?.to_string();

        entries.push(ArchiveEntry {
            name: display_name_from_path(&full_path),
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

pub(super) fn extract_zip(
    path: &Path,
    dest: &Path,
    password: Option<&str>,
    selected: Option<&[String]>,
    overwrite: bool,
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64, u64)> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;
    let ctrl_ref = control.map(Arc::as_ref);

    if let Some(ctrl) = ctrl_ref {
        let mut total_items = 0u64;
        let mut total_bytes = 0u64;
        for i in 0..archive.len() {
            if let Ok(raw) = archive.by_index_raw(i) {
                if let Ok(name) = raw.name() {
                    if should_extract(&name, selected) {
                        total_items = total_items.saturating_add(1);
                        if !raw.is_dir() {
                            total_bytes = total_bytes.saturating_add(raw.size());
                        }
                    }
                }
            }
        }
        ctrl.set_totals(total_items, total_bytes);
    }

    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;

    for i in 0..archive.len() {
        check_cancelled(ctrl_ref)?;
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
        if let Some(ctrl) = ctrl_ref {
            ctrl.set_current_item(&display_name_from_path(&raw_name));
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
            let bytes = copy_with_progress(&mut entry, &mut out, ctrl_ref)?;
            out.flush()?;
            total_bytes = total_bytes.saturating_add(bytes);
        }
        processed += 1;
        if let Some(ctrl) = ctrl_ref {
            ctrl.add_items(1);
        }
    }

    Ok((processed, total_bytes, skipped))
}

pub(super) fn compress_zip(
    request: &CompressRequest,
    out_path: &Path,
    level: u8,
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64)> {
    let ctrl_ref = control.map(Arc::as_ref);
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
        check_cancelled(ctrl_ref)?;
        let src = Path::new(raw);
        if !src.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        let base_parent = src.parent().unwrap_or_else(|| Path::new(""));

        for item in WalkDir::new(src) {
            check_cancelled(ctrl_ref)?;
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
                if let Some(ctrl) = ctrl_ref {
                    ctrl.set_current_item(&display_name_from_path(&rel));
                }
                writer.start_file(&rel, options)?;
                let mut input = BufReader::new(File::open(path)?);
                let bytes = copy_with_progress(&mut input, &mut writer, ctrl_ref)?;
                total_bytes = total_bytes.saturating_add(bytes);
                processed += 1;
                if let Some(ctrl) = ctrl_ref {
                    ctrl.add_items(1);
                }
            }
        }
    }

    writer.finish()?;
    Ok((processed, total_bytes))
}

pub(super) fn read_zip_entry_preview(
    path: &Path,
    wanted: &str,
    password: Option<&str>,
    max_bytes: usize,
) -> RResult<(Vec<u8>, u64, bool)> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;
    for i in 0..archive.len() {
        let mut entry = if let Some(pwd) = password
            && !pwd.is_empty()
        {
            archive
                .by_index_decrypt(i, pwd.as_bytes())
                .map_err(map_zip_decrypt_error)?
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
    Err(RArchiverError::NotFound(wanted.to_string()))
}

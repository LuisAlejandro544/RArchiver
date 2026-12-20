//! Operaciones de inspección, extracción, compresión y vista previa para 7Z.
//!
//! Usa la crate pura en Rust `sevenz-rust2` (Apache-2.0) con soporte LZMA2 y
//! cifrado AES-256 sin archivos de staging temporales.

use std::fs::{self, File};
use std::io::{BufWriter, Write};
use std::path::Path;
use std::sync::Arc;

use sevenz_rust2::{
    encoder_options, Archive as SevenZArchive, ArchiveEntry as SevenZArchiveEntry, ArchiveReader,
    ArchiveWriter, Password,
};
use walkdir::WalkDir;

use crate::error::{RArchiverError, RResult};
use crate::models::{ArchiveEntry, CompressRequest};
use crate::progress_ops::{
    check_cancelled, copy_with_progress, normalize_cancel_error, ProgressReader, TaskControl,
};

use super::common::{display_name_from_path, read_limited, safe_join_path, should_extract};

/// Convierte errores de `sevenz-rust2` en errores tipados amigables para la UI.
pub(super) fn map_sevenz_error(err: sevenz_rust2::Error) -> RArchiverError {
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

pub(super) fn inspect_sevenz(
    path: &Path,
    password: Option<&str>,
) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let pwd: Password = password.unwrap_or("").into();
    let archive = SevenZArchive::open_with_password(path, &pwd).map_err(map_sevenz_error)?;

    let mut entries = Vec::with_capacity(archive.files.len());
    let mut any_encrypted = false;

    for (index, file) in archive.files.iter().enumerate() {
        let encrypted = archive.is_file_encrypted(index);
        any_encrypted |= encrypted;

        let full_path = file.name().to_string();
        entries.push(ArchiveEntry {
            name: display_name_from_path(&full_path),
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

pub(super) fn extract_sevenz(
    path: &Path,
    dest: &Path,
    password: Option<&str>,
    selected: Option<&[String]>,
    overwrite: bool,
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64, u64)> {
    let pwd: Password = password.unwrap_or("").into();
    let ctrl_ref = control.map(Arc::as_ref);

    if let Some(ctrl) = ctrl_ref {
        if let Ok(meta_archive) = SevenZArchive::open_with_password(path, &pwd) {
            let mut total_items = 0u64;
            let mut total_bytes = 0u64;
            for f in &meta_archive.files {
                if should_extract(f.name(), selected) {
                    total_items = total_items.saturating_add(1);
                    if !f.is_directory() {
                        total_bytes = total_bytes.saturating_add(f.size());
                    }
                }
            }
            ctrl.set_totals(total_items, total_bytes);
        }
    }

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
        if let Err(err) = check_cancelled(ctrl_ref) {
            closure_error = Some(err);
            return Ok(false);
        }

        let raw_name = entry.name();
        if !should_extract(raw_name, selected) {
            skipped += 1;
            return Ok(true);
        }
        if let Some(ctrl) = ctrl_ref {
            ctrl.set_current_item(&display_name_from_path(raw_name));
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
            match copy_with_progress(data_reader, &mut out, ctrl_ref)
                .and_then(|bytes| out.flush().map(|_| bytes).map_err(RArchiverError::Io))
            {
                Ok(bytes) => {
                    total_bytes = total_bytes.saturating_add(bytes);
                }
                Err(err) => {
                    closure_error = Some(normalize_cancel_error(err, ctrl_ref));
                    return Ok(false);
                }
            }
        }

        processed += 1;
        if let Some(ctrl) = ctrl_ref {
            ctrl.add_items(1);
        }
        Ok(true)
    });

    if let Some(err) = closure_error {
        return Err(normalize_cancel_error(err, ctrl_ref));
    }

    iter_result.map_err(|e| normalize_cancel_error(map_sevenz_error(e), ctrl_ref))?;
    Ok((processed, total_bytes, skipped))
}

pub(super) fn compress_sevenz(
    request: &CompressRequest,
    out_path: &Path,
    level: u8,
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64)> {
    let ctrl_ref = control.map(Arc::as_ref);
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

            if rel.is_empty() {
                continue;
            }

            let sz_entry = SevenZArchiveEntry::from_path(path, rel.clone());
            if path.is_dir() {
                writer
                    .push_archive_entry(sz_entry, None::<ProgressReader<File>>)
                    .map_err(|e| normalize_cancel_error(map_sevenz_error(e), ctrl_ref))?;
            } else {
                if let Some(ctrl) = ctrl_ref {
                    ctrl.set_current_item(&display_name_from_path(&rel));
                }
                let file_len = fs::metadata(path)?.len();
                let reader = if file_len == 0 {
                    None
                } else {
                    Some(ProgressReader::new(File::open(path)?, control.cloned()))
                };
                writer
                    .push_archive_entry(sz_entry, reader)
                    .map_err(|e| normalize_cancel_error(map_sevenz_error(e), ctrl_ref))?;
                processed += 1;
                total_bytes = total_bytes.saturating_add(file_len);
                if let Some(ctrl) = ctrl_ref {
                    ctrl.add_items(1);
                }
            }
        }
    }

    check_cancelled(ctrl_ref)?;
    writer
        .finish()
        .map_err(|e| normalize_cancel_error(RArchiverError::Io(e), ctrl_ref))?;
    Ok((processed, total_bytes))
}

pub(super) fn read_sevenz_entry_preview(
    path: &Path,
    wanted: &str,
    password: Option<&str>,
    max_bytes: usize,
) -> RResult<(Vec<u8>, u64, bool)> {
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
    Err(RArchiverError::NotFound(wanted.to_string()))
}

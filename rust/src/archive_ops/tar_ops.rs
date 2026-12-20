//! Operaciones de inspección, extracción, compresión y vista previa para TAR
//! y sus variantes comprimidas (`GZ`, `BZ2`, `XZ`, `ZST`).

use std::fs::{self, File};
use std::io::{BufWriter, Read, Write};
use std::path::Path;
use std::sync::Arc;

use tar::{Archive as TarArchive, Builder as TarBuilder, Header as TarHeader};
use walkdir::WalkDir;

use crate::error::{RArchiverError, RResult};
use crate::models::ArchiveEntry;
use crate::progress_ops::{
    check_cancelled, copy_with_progress, normalize_cancel_error, ProgressReader, TaskControl,
};

use super::common::{display_name_from_path, read_limited, safe_join_path, should_extract};

pub(super) fn inspect_tar_reader<R: Read>(reader: R) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let mut archive = TarArchive::new(reader);
    let mut entries = Vec::new();
    for item in archive.entries()? {
        let entry = item?;
        let full_path = entry.path()?.to_string_lossy().to_string();
        let is_dir = entry.header().entry_type().is_dir();
        let size = entry.header().size()?;

        entries.push(ArchiveEntry {
            name: display_name_from_path(&full_path),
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

pub(super) fn extract_tar<R: Read>(
    reader: R,
    dest: &Path,
    selected: Option<&[String]>,
    overwrite: bool,
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64, u64)> {
    let ctrl_ref = control.map(Arc::as_ref);
    let mut archive = TarArchive::new(reader);
    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;

    for item in archive.entries()? {
        check_cancelled(ctrl_ref)?;
        let mut entry = item?;
        let raw_name = entry.path()?.to_string_lossy().to_string();
        if !should_extract(&raw_name, selected) {
            skipped += 1;
            continue;
        }
        if let Some(ctrl) = ctrl_ref {
            ctrl.set_current_item(&display_name_from_path(&raw_name));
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

pub(super) fn compress_tar<W: Write>(
    writer: W,
    source_paths: &[String],
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64)> {
    let ctrl_ref = control.map(Arc::as_ref);
    let mut builder = TarBuilder::new(writer);
    let mut processed = 0u64;
    let mut total_bytes = 0u64;

    for raw in source_paths {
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

            if path.is_dir() {
                builder.append_dir(&rel, path)?;
            } else {
                if let Some(ctrl) = ctrl_ref {
                    ctrl.set_current_item(&display_name_from_path(&rel));
                }
                let meta = fs::metadata(path)?;
                let file_len = meta.len();
                let mut header = TarHeader::new_gnu();
                header.set_metadata(&meta);
                header.set_cksum();
                let reader = ProgressReader::new(File::open(path)?, control.cloned());
                builder
                    .append_data(&mut header, &rel, reader)
                    .map_err(|e| normalize_cancel_error(RArchiverError::Io(e), ctrl_ref))?;
                processed += 1;
                total_bytes = total_bytes.saturating_add(file_len);
                if let Some(ctrl) = ctrl_ref {
                    ctrl.add_items(1);
                }
            }
        }
    }

    check_cancelled(ctrl_ref)?;
    builder
        .finish()
        .map_err(|e| normalize_cancel_error(RArchiverError::Io(e), ctrl_ref))?;
    Ok((processed, total_bytes))
}

pub(super) fn read_tar_entry_preview<R: Read>(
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

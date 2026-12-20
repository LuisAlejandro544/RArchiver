//! Operaciones de inspección, extracción y vista previa para archivos `.rar`.
//!
//! Usa la crate pura en Rust `unrar-rs` (derivada del código oficial UnRAR de
//! RARLAB, licencia Apache-2.0 + restricción UnRAR) para evitar errores de
//! enlace C++ (`libc++_shared` / `-lstdc++`) al compilar con `cargo-ndk` en
//! Android `arm64-v8a` y `armeabi-v7a`.
//!
//! Aviso legal obligatorio (RARLAB UnRAR):
//! - Este código se utiliza **únicamente** para leer, listar y descomprimir
//!   archivos `.rar`.
//! - No se implementa ni expone ninguna función de compresión o creación `.rar`,
//!   respetando la licencia oficial de RARLAB (ver `THIRD_PARTY_LICENSES.md`).

use std::fs::{self, File};
use std::io::{self, BufWriter, Write};
use std::path::Path;
use std::sync::Arc;

use unrar_rs::RarArchive;

use crate::error::{RArchiverError, RResult};
use crate::models::ArchiveEntry;
use crate::progress_ops::{check_cancelled, normalize_cancel_error, TaskControl};

use super::common::{display_name_from_path, safe_join_path, should_extract};

const PREVIEW_LIMIT_SENTINEL: &str = "__RARCHIVER_PREVIEW_LIMIT_REACHED__";

/// Detecta archivos `.rar` por extensión.
pub fn is_rar_path(path: &str) -> bool {
    path.to_lowercase().ends_with(".rar")
}

/// Convierte errores de `unrar-rs` en errores tipados legibles para la UI.
fn map_rar_error<E: std::fmt::Display>(err: E) -> RArchiverError {
    let msg = err.to_string();
    let lower = msg.to_lowercase();
    if lower.contains("password")
        || lower.contains("encrypted")
        || lower.contains("contraseña")
        || lower.contains("bad key")
    {
        RArchiverError::InvalidPassword
    } else {
        RArchiverError::Rar(msg)
    }
}

/// Abre un archivo `.rar` aplicando contraseña opcional tanto para cabeceras
/// cifradas (`-hp`) como para datos cifrados (`-p`).
fn open_rar(path: &Path, password: Option<&str>) -> RResult<RarArchive> {
    let file = File::open(path)?;
    match password.filter(|p| !p.is_empty()) {
        Some(pwd) => RarArchive::open_with_password(file, pwd).map_err(map_rar_error),
        None => RarArchive::open(file).map_err(map_rar_error),
    }
}

/// Envoltorio de `Write` para actualizar progreso en vivo y abortar limpiamente
/// durante la descompresión streaming (`copy_to`) de `unrar-rs`.
struct ProgressWriter<W> {
    inner: W,
    control: Option<Arc<TaskControl>>,
    written: u64,
}

impl<W> ProgressWriter<W> {
    fn new(inner: W, control: Option<Arc<TaskControl>>) -> Self {
        Self {
            inner,
            control,
            written: 0,
        }
    }
}

impl<W: Write> Write for ProgressWriter<W> {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        if let Some(ctrl) = self.control.as_ref() {
            if ctrl.is_cancelled() {
                return Err(io::Error::other("Operación cancelada por el usuario"));
            }
        }
        let n = self.inner.write(buf)?;
        if n > 0 {
            let chunk = n as u64;
            self.written = self.written.saturating_add(chunk);
            if let Some(ctrl) = self.control.as_ref() {
                ctrl.add_bytes(chunk);
            }
        }
        Ok(n)
    }

    fn flush(&mut self) -> io::Result<()> {
        self.inner.flush()
    }
}

/// Envoltorio de `Write` acotado para previsualizar archivos dentro de un `.rar`
/// sin cargar entradas gigantes en la memoria móvil.
struct LimitedPreviewWriter {
    buf: Vec<u8>,
    limit: usize,
    truncated: bool,
}

impl LimitedPreviewWriter {
    fn new(limit: usize) -> Self {
        Self {
            buf: Vec::with_capacity(limit.min(64 * 1024)),
            limit,
            truncated: false,
        }
    }
}

impl Write for LimitedPreviewWriter {
    fn write(&mut self, data: &[u8]) -> io::Result<usize> {
        let remaining = self.limit.saturating_sub(self.buf.len());
        if remaining == 0 {
            if !data.is_empty() {
                self.truncated = true;
                return Err(io::Error::other(PREVIEW_LIMIT_SENTINEL));
            }
            return Ok(0);
        }
        let take = data.len().min(remaining);
        self.buf.extend_from_slice(&data[..take]);
        if take < data.len() {
            self.truncated = true;
            return Err(io::Error::other(PREVIEW_LIMIT_SENTINEL));
        }
        Ok(data.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

/// Lista las entradas de un archivo `.rar` sin descomprimir su contenido.
pub(super) fn inspect_rar(
    path: &Path,
    password: Option<&str>,
) -> RResult<(Vec<ArchiveEntry>, bool)> {
    let archive = open_rar(path, password)?;
    let members = &archive.metadata().members;

    let mut entries = Vec::with_capacity(members.len());
    let mut any_encrypted = false;

    for member in members {
        let full_path = member.name.replace('\\', "/");
        let encrypted = member.is_encrypted;
        any_encrypted |= encrypted;

        entries.push(ArchiveEntry {
            name: display_name_from_path(&full_path),
            path: full_path,
            is_dir: member.is_directory,
            uncompressed_size: member.unpacked_size.unwrap_or(0),
            // `MemberInfo` en `unrar-rs` 0.14.x no expone el tamaño comprimido individual.
            compressed_size: 0,
            encrypted,
            crc32: member.crc32,
        });
    }

    Ok((entries, any_encrypted))
}

/// Extrae en orden secuencial (compatible con archivos RAR sólidos y normales)
/// hacia `dest`, respetando protección anti Zip-Slip, selección y cancelación.
pub(super) fn extract_rar(
    path: &Path,
    dest: &Path,
    password: Option<&str>,
    selected: Option<&[String]>,
    overwrite: bool,
    control: Option<&Arc<TaskControl>>,
) -> RResult<(u64, u64, u64)> {
    let ctrl_ref = control.map(Arc::as_ref);
    let mut archive = open_rar(path, password)?;

    // Clonamos metadatos mínimos para no mantener prestado `archive` al llamar `by_index`.
    let plan: Vec<(usize, String, bool, u64)> = archive
        .metadata()
        .members
        .iter()
        .enumerate()
        .map(|(idx, m)| {
            (
                idx,
                m.name.replace('\\', "/"),
                m.is_directory,
                m.unpacked_size.unwrap_or(0),
            )
        })
        .collect();

    if let Some(ctrl) = ctrl_ref {
        let mut total_items = 0u64;
        let mut total_bytes = 0u64;
        for (_, raw_name, is_dir, size) in &plan {
            if should_extract(raw_name, selected) {
                total_items = total_items.saturating_add(1);
                if !*is_dir {
                    total_bytes = total_bytes.saturating_add(*size);
                }
            }
        }
        ctrl.set_totals(total_items, total_bytes);
    }

    let mut processed = 0u64;
    let mut total_bytes = 0u64;
    let mut skipped = 0u64;

    for (index, raw_name, is_dir, _) in plan {
        check_cancelled(ctrl_ref)?;
        if !should_extract(&raw_name, selected) {
            skipped = skipped.saturating_add(1);
            continue;
        }
        if let Some(ctrl) = ctrl_ref {
            ctrl.set_current_item(&display_name_from_path(&raw_name));
        }

        let target = safe_join_path(dest, &raw_name)?;
        if is_dir {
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

            let out_file = File::create(&target)?;
            let mut writer = ProgressWriter::new(BufWriter::new(out_file), control.cloned());
            let entry = archive
                .by_index(index)
                .map_err(|e| normalize_cancel_error(map_rar_error(e), ctrl_ref))?;

            if let Err(err) = entry.copy_to(&mut writer) {
                let _ = fs::remove_file(&target);
                return Err(normalize_cancel_error(map_rar_error(err), ctrl_ref));
            }
            writer
                .flush()
                .map_err(|e| normalize_cancel_error(RArchiverError::Io(e), ctrl_ref))?;
            total_bytes = total_bytes.saturating_add(writer.written);
        }

        processed = processed.saturating_add(1);
        if let Some(ctrl) = ctrl_ref {
            ctrl.add_items(1);
        }
    }

    Ok((processed, total_bytes, skipped))
}

/// Lee hasta `max_bytes` de una entrada puntual dentro de un `.rar` sin
/// extraer todo el contenedor a disco (útil para visores de texto e imagen).
pub(super) fn read_rar_entry_preview(
    path: &Path,
    wanted: &str,
    password: Option<&str>,
    max_bytes: usize,
) -> RResult<(Vec<u8>, u64, bool)> {
    let mut archive = open_rar(path, password)?;
    let target_meta = archive
        .metadata()
        .members
        .iter()
        .enumerate()
        .find(|(_, m)| m.name.replace('\\', "/") == wanted)
        .map(|(idx, m)| (idx, m.is_directory, m.unpacked_size.unwrap_or(0)));

    let (index, is_dir, total_size) =
        target_meta.ok_or_else(|| RArchiverError::NotFound(wanted.to_string()))?;

    if is_dir {
        return Err(RArchiverError::InvalidInput(
            "La entrada seleccionada es una carpeta".to_string(),
        ));
    }

    let mut writer = LimitedPreviewWriter::new(max_bytes);
    let entry = archive.by_index(index).map_err(map_rar_error)?;

    match entry.copy_to(&mut writer) {
        Ok(_) => {
            let actual_len = writer.buf.len() as u64;
            let truncated = writer.truncated || total_size > actual_len;
            Ok((writer.buf, total_size.max(actual_len), truncated))
        }
        Err(err) if err.to_string().contains(PREVIEW_LIMIT_SENTINEL) => {
            Ok((writer.buf, total_size.max(max_bytes as u64 + 1), true))
        }
        Err(err) => Err(map_rar_error(err)),
    }
}

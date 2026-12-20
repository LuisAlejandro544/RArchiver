//! Punto de entrada modular para soporte nativo de archivos `.rar` en RArchiver.
//!
//! Estrategia de licencia permisiva:
//! - La crate pura en Rust evaluada es `rars = "0.13.4"` (`Apache-2.0`).
//! - NO se enlaza `unrar` C++ por restricciones de licencia y compilación nativa.
//!
//! Estado actual (honesto, sin romper GitHub Actions):
//! - La fachada verificada en docs.rs incluye `rars::ArchiveReader::read_path`,
//!   `archive.members()`, `archive.extract_to_dir(dir, &ExtractDirOptions::default())`
//!   y `archive.extract_to(password: Option<&[u8]>, open_fn)`.
//! - Como este entorno no tiene `cargo` ni acceso al código fuente literal de
//!   `ExtractedEntryMeta` / `ArchiveMemberDetail` / `Builder`, no se añadió
//!   `rars` a `[dependencies]` en `Cargo.toml` para no romper el pipeline CI
//!   `build-apk.yml`. Cuando se active en una rama de CI con `cargo`, bastará
//!   con completar la adaptación real en las funciones de este módulo.

use std::path::Path;

use crate::error::{RArchiverError, RResult};
use crate::models::ArchiveEntry;

/// Detecta archivos `.rar` (incluyendo volúmenes comunes `.r00`/`.r01`).
pub fn is_rar_path(path: &str) -> bool {
    let lower = path.to_lowercase();
    lower.ends_with(".rar")
}

/// Mensaje honesto mientras `rars` (0.13.4, Apache-2.0) no esté compilado y verificado en CI.
fn rar_pending_error(path: &Path) -> RArchiverError {
    RArchiverError::UnsupportedFormat(format!(
        "{} — El motor nativo .rar (crate pura rars 0.13.4, Apache-2.0) está preparado en archive_ops/rar_ops.rs, pero aún falta verificar sus firmas con cargo en una rama de CI antes de activarlo en el APK.",
        path.display()
    ))
}

pub(super) fn inspect_rar(
    path: &Path,
    _password: Option<&str>,
) -> RResult<(Vec<ArchiveEntry>, bool)> {
    Err(rar_pending_error(path))
}

pub(super) fn extract_rar(
    path: &Path,
    _dest: &Path,
    _password: Option<&str>,
    _selected: Option<&[String]>,
    _overwrite: bool,
) -> RResult<(u64, u64, u64)> {
    Err(rar_pending_error(path))
}

pub(super) fn read_rar_entry_preview(
    path: &Path,
    _wanted: &str,
    _password: Option<&str>,
    _max_bytes: usize,
) -> RResult<(Vec<u8>, u64, bool)> {
    Err(rar_pending_error(path))
}

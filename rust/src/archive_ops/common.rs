//! Utilidades compartidas del motor de archivos comprimidos de RArchiver.
//!
//! Centraliza la protección anti Zip-Slip (`safe_join_path`), filtros de
//! extracción selectiva, lectura limitada para vistas previas y obtención del
//! nombre visible de cada entrada evitando duplicación entre formatos.

use std::io::{self, Read};
use std::path::{Component, Path, PathBuf};

use crate::error::{RArchiverError, RResult};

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

/// Obtiene el nombre base visible de una entrada interna de un comprimido.
pub(super) fn display_name_from_path(full_path: &str) -> String {
    Path::new(full_path)
        .file_name()
        .map(|n| n.to_string_lossy().to_string())
        .unwrap_or_else(|| full_path.to_string())
}

/// Indica si una entrada debe extraerse según la selección opcional del usuario.
pub(super) fn should_extract(entry_path: &str, selected: Option<&[String]>) -> bool {
    match selected {
        None => true,
        Some(list) if list.is_empty() => true,
        Some(list) => list.iter().any(|s| {
            entry_path == s || entry_path.starts_with(&format!("{}/", s.trim_end_matches('/')))
        }),
    }
}

/// Lee hasta `max_bytes` de un reader y reporta si el contenido fue truncado.
pub(super) fn read_limited<R: Read + ?Sized>(
    reader: &mut R,
    max_bytes: usize,
) -> io::Result<(Vec<u8>, bool)> {
    let mut buf = Vec::with_capacity(max_bytes.min(64 * 1024));
    reader.take((max_bytes as u64) + 1).read_to_end(&mut buf)?;
    if buf.len() > max_bytes {
        buf.truncate(max_bytes);
        Ok((buf, true))
    } else {
        Ok((buf, false))
    }
}

/// Cuenta archivos y bytes totales en las rutas de origen para mostrar progreso real (% y ETA).
pub(super) fn prescan_paths(source_paths: &[String]) -> (u64, u64) {
    let mut files = 0u64;
    let mut bytes = 0u64;
    for raw in source_paths {
        let src = Path::new(raw);
        if !src.exists() {
            continue;
        }
        for entry in walkdir::WalkDir::new(src).into_iter().filter_map(Result::ok) {
            if entry.file_type().is_file() {
                files = files.saturating_add(1);
                if let Ok(meta) = entry.metadata() {
                    bytes = bytes.saturating_add(meta.len());
                }
            }
        }
    }
    (files, bytes)
}

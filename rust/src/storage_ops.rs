//! Analizador de uso de almacenamiento por categorías y archivos más grandes.
//!
//! Recorre un directorio raíz y clasifica los archivos usando `rayon` para
//! acelerar el conteo y ordenamiento en procesadores móviles multinúcleo.

use std::collections::HashMap;
use std::path::Path;

use rayon::prelude::*;
use walkdir::WalkDir;

use crate::error::{RArchiverError, RResult};
use crate::fs_ops::{build_file_entry, categorize_extension};
use crate::models::{CategoryStat, FileCategory, FileEntry, StorageAnalysis};

/// Escanea un directorio y devuelve estadísticas por categoría y los `top_n` archivos mayores.
pub fn analyze_storage(root_path: &str, top_n: usize) -> RResult<StorageAnalysis> {
    let root = Path::new(root_path);
    if !root.exists() {
        return Err(RArchiverError::NotFound(root_path.to_string()));
    }

    let mut scanned_dirs = 0u64;
    let mut file_paths = Vec::new();

    for entry in WalkDir::new(root)
        .follow_links(false)
        .into_iter()
        .filter_map(Result::ok)
    {
        if entry.file_type().is_dir() {
            scanned_dirs += 1;
        } else if entry.file_type().is_file() {
            file_paths.push(entry.into_path());
        }
    }

    // Procesamos metadatos en paralelo para aprovechar varios núcleos ARM64.
    let scanned_entries: Vec<FileEntry> = file_paths
        .par_iter()
        .filter_map(|p| build_file_entry(p).ok())
        .collect();

    let mut totals: HashMap<FileCategory, (u64, u64)> = HashMap::new();
    let mut total_bytes = 0u64;

    for entry in &scanned_entries {
        total_bytes = total_bytes.saturating_add(entry.size_bytes);
        let category = categorize_extension(&entry.extension, false);
        let slot = totals.entry(category).or_insert((0, 0));
        slot.0 += 1;
        slot.1 = slot.1.saturating_add(entry.size_bytes);
    }

    let mut categories: Vec<CategoryStat> = totals
        .into_iter()
        .map(|(category, (file_count, total_bytes))| CategoryStat {
            category,
            file_count,
            total_bytes,
        })
        .collect();
    categories.sort_by(|a, b| b.total_bytes.cmp(&a.total_bytes));

    let mut largest_files = scanned_entries;
    largest_files.par_sort_unstable_by(|a, b| b.size_bytes.cmp(&a.size_bytes));
    largest_files.truncate(top_n.clamp(1, 100));

    Ok(StorageAnalysis {
        root_path: root_path.to_string(),
        scanned_files: file_paths.len() as u64,
        scanned_dirs,
        total_bytes,
        categories,
        largest_files,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;
    use tempfile::tempdir;

    #[test]
    fn analiza_categorias_y_archivo_mas_grande() {
        let dir = tempdir().expect("tempdir");
        fs::write(dir.path().join("foto.png"), vec![1u8; 100]).expect("img");
        fs::write(dir.path().join("respaldo.zip"), vec![2u8; 4096]).expect("zip");
        fs::write(dir.path().join("app.apk"), vec![3u8; 1024]).expect("apk");

        let report = analyze_storage(dir.path().to_str().expect("utf8"), 2).expect("analyze");
        assert_eq!(report.scanned_files, 3);
        assert_eq!(report.total_bytes, 5220);
        assert_eq!(report.largest_files.len(), 2);
        assert_eq!(report.largest_files[0].name, "respaldo.zip");
    }
}

//! Funciones públicas FFI consumidas directamente desde Flutter/Dart.
//!
//! Todas las operaciones pesadas (compresión, extracción, análisis y cálculo
//! de hashes) se ejecutan en el thread pool de `flutter_rust_bridge` para no
//! bloquear nunca el hilo principal de interfaz en Android.

use crate::archive_ops;
use crate::fs_ops;
use crate::hash_ops;
use crate::models::{
    ArchiveSummary, CompressRequest, EngineInfo, FileEntry, FileHashReport, ListOptions,
    OperationReport, StorageAnalysis,
};
use crate::storage_ops;

/// Inicialización básica recomendada por `flutter_rust_bridge`.
#[flutter_rust_bridge::frb(init)]
pub fn init_rarchiver_core() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Devuelve información técnica del motor nativo compilado para la ABI actual.
#[flutter_rust_bridge::frb(sync)]
pub fn get_engine_info() -> EngineInfo {
    EngineInfo {
        app_name: "RArchiver".to_string(),
        core_version: env!("CARGO_PKG_VERSION").to_string(),
        rust_target_arch: std::env::consts::ARCH.to_string(),
        supported_formats: vec![
            "ZIP (AES-256)".to_string(),
            "7Z (AES-256)".to_string(),
            "TAR".to_string(),
            "TAR.GZ / TGZ".to_string(),
            "TAR.BZ2 / TBZ2".to_string(),
            "TAR.XZ / TXZ".to_string(),
            "TAR.ZST / TZST".to_string(),
        ],
    }
}

/// Lista el contenido de una carpeta aplicando ordenamiento y visibilidad.
pub fn api_list_directory(dir_path: String, options: ListOptions) -> Result<Vec<FileEntry>, String> {
    fs_ops::list_directory(&dir_path, &options).map_err(|e| e.to_string())
}

/// Crea una carpeta nueva dentro de `parent_path`.
pub fn api_create_directory(parent_path: String, folder_name: String) -> Result<FileEntry, String> {
    fs_ops::create_directory(&parent_path, &folder_name).map_err(|e| e.to_string())
}

/// Renombra un archivo o carpeta.
pub fn api_rename_entry(path: String, new_name: String) -> Result<FileEntry, String> {
    fs_ops::rename_entry(&path, &new_name).map_err(|e| e.to_string())
}

/// Elimina recursivamente archivos o carpetas seleccionadas.
pub fn api_delete_entries(paths: Vec<String>) -> Result<u64, String> {
    fs_ops::delete_entries(&paths).map_err(|e| e.to_string())
}

/// Copia archivos o carpetas al directorio de destino.
pub fn api_copy_entries(
    sources: Vec<String>,
    dest_dir: String,
    overwrite: bool,
) -> Result<u64, String> {
    fs_ops::copy_entries(&sources, &dest_dir, overwrite).map_err(|e| e.to_string())
}

/// Mueve archivos o carpetas al directorio de destino.
pub fn api_move_entries(
    sources: Vec<String>,
    dest_dir: String,
    overwrite: bool,
) -> Result<u64, String> {
    fs_ops::move_entries(&sources, &dest_dir, overwrite).map_err(|e| e.to_string())
}

/// Busca archivos recursivamente a partir de `root_path`.
pub fn api_search_entries(
    root_path: String,
    query: String,
    include_hidden: bool,
    max_results: u32,
) -> Result<Vec<FileEntry>, String> {
    fs_ops::search_entries(&root_path, &query, include_hidden, max_results as usize)
        .map_err(|e| e.to_string())
}

/// Inspecciona un archivo comprimido sin extraerlo.
pub fn api_inspect_archive(
    archive_path: String,
    password: Option<String>,
) -> Result<ArchiveSummary, String> {
    archive_ops::inspect_archive(&archive_path, password).map_err(|e| e.to_string())
}

/// Extrae un archivo comprimido completo o un subconjunto seleccionado.
pub fn api_extract_archive(
    archive_path: String,
    dest_dir: String,
    password: Option<String>,
    selected_entries: Option<Vec<String>>,
) -> Result<OperationReport, String> {
    archive_ops::extract_archive(&archive_path, &dest_dir, password, selected_entries)
        .map_err(|e| e.to_string())
}

/// Crea un archivo comprimido nuevo en el formato elegido.
pub fn api_compress_entries(request: CompressRequest) -> Result<OperationReport, String> {
    archive_ops::compress_entries(&request).map_err(|e| e.to_string())
}

/// Calcula CRC32, MD5, SHA-256 y BLAKE3 en una sola lectura streaming.
pub fn api_compute_file_hashes(file_path: String) -> Result<FileHashReport, String> {
    hash_ops::compute_file_hashes(&file_path).map_err(|e| e.to_string())
}

/// Analiza el almacenamiento por categorías y lista los archivos más grandes.
pub fn api_analyze_storage(root_path: String, top_n: u32) -> Result<StorageAnalysis, String> {
    storage_ops::analyze_storage(&root_path, top_n as usize).map_err(|e| e.to_string())
}

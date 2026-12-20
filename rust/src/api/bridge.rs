//! Funciones públicas FFI consumidas directamente desde Flutter/Dart.
//!
//! Todas las operaciones pesadas (compresión, extracción, análisis y cálculo
//! de hashes) se ejecutan en el thread pool de `flutter_rust_bridge` para no
//! bloquear nunca el hilo principal de interfaz en Android.

use crate::archive_ops;
use crate::fs_ops;
use crate::hash_ops;
use crate::metrics_ops;
use crate::models::{
    ArchiveSummary, CompressRequest, EngineInfo, FileEntry, FileHashReport, ListOptions,
    OperationReport, RuntimeMetrics, StorageAnalysis, TaskProgress, TextFileChunk, TextSaveReport,
    TextSearchHit,
};
use crate::progress_ops;
use crate::storage_ops;
use crate::text_ops;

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
            "RAR (solo extracción · UnRAR)".to_string(),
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

/// Crea un archivo vacío nuevo dentro de `parent_path` sin sobrescribir existentes.
pub fn api_create_file(parent_path: String, file_name: String) -> Result<FileEntry, String> {
    fs_ops::create_file(&parent_path, &file_name).map_err(|e| e.to_string())
}

/// Renombra un archivo o carpeta.
pub fn api_rename_entry(path: String, new_name: String) -> Result<FileEntry, String> {
    fs_ops::rename_entry(&path, &new_name).map_err(|e| e.to_string())
}

/// Elimina recursivamente archivos o carpetas seleccionadas.
pub fn api_delete_entries(paths: Vec<String>, task_id: Option<String>) -> Result<u64, String> {
    fs_ops::delete_entries(&paths, task_id.as_deref()).map_err(|e| e.to_string())
}

/// Copia archivos o carpetas al directorio de destino.
pub fn api_copy_entries(
    sources: Vec<String>,
    dest_dir: String,
    overwrite: bool,
    task_id: Option<String>,
) -> Result<u64, String> {
    fs_ops::copy_entries(&sources, &dest_dir, overwrite, task_id.as_deref())
        .map_err(|e| e.to_string())
}

/// Mueve archivos o carpetas al directorio de destino.
pub fn api_move_entries(
    sources: Vec<String>,
    dest_dir: String,
    overwrite: bool,
    task_id: Option<String>,
) -> Result<u64, String> {
    fs_ops::move_entries(&sources, &dest_dir, overwrite, task_id.as_deref())
        .map_err(|e| e.to_string())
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
    overwrite: bool,
    task_id: Option<String>,
) -> Result<OperationReport, String> {
    archive_ops::extract_archive(
        &archive_path,
        &dest_dir,
        password,
        selected_entries,
        overwrite,
        task_id.as_deref(),
    )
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

/// Lee una ventana paginada de texto de un archivo local sin saturar la RAM móvil.
pub fn api_read_text_chunk(
    file_path: String,
    offset: u64,
    max_bytes: u32,
) -> Result<TextFileChunk, String> {
    text_ops::read_text_chunk(&file_path, offset, max_bytes as usize).map_err(|e| e.to_string())
}

/// Busca texto en streaming dentro de un archivo local y devuelve líneas coincidentes.
pub fn api_search_text_in_file(
    file_path: String,
    query: String,
    max_results: u32,
) -> Result<Vec<TextSearchHit>, String> {
    text_ops::search_text_in_file(&file_path, &query, max_results as usize)
        .map_err(|e| e.to_string())
}

/// Previsualiza un archivo de texto dentro de un ZIP, 7Z o TAR sin extraerlo.
pub fn api_read_archive_text_preview(
    archive_path: String,
    entry_path: String,
    password: Option<String>,
    max_bytes: u32,
) -> Result<TextFileChunk, String> {
    text_ops::read_archive_text_preview(&archive_path, &entry_path, password, max_bytes as usize)
        .map_err(|e| e.to_string())
}

/// Previsualiza un archivo binario (por ejemplo una imagen) dentro de un ZIP, 7Z o TAR
/// sin extraerlo a disco, limitado a un máximo seguro (12 MB) para proteger la RAM móvil.
pub fn api_read_archive_binary_preview(
    archive_path: String,
    entry_path: String,
    password: Option<String>,
    max_bytes: u32,
) -> Result<Vec<u8>, String> {
    let safe_limit = (max_bytes as usize).clamp(1, 12 * 1024 * 1024);
    let (bytes, total_size, truncated) = archive_ops::read_archive_entry_preview(
        &archive_path,
        &entry_path,
        password.as_deref(),
        safe_limit,
    )
    .map_err(|e| e.to_string())?;
    if truncated {
        return Err(format!(
            "El archivo es demasiado grande para vista previa directa ({} bytes, límite {} bytes). Extráelo para abrirlo.",
            total_size, safe_limit
        ));
    }
    Ok(bytes)
}

/// Guarda cambios de un archivo de texto mediante escritura atómica.
pub fn api_save_text_file(file_path: String, content: String) -> Result<TextSaveReport, String> {
    text_ops::save_text_file(&file_path, &content).map_err(|e| e.to_string())
}

/// Devuelve métricas reales de memoria de Rust, RSS del proceso y RAM del dispositivo.
pub fn api_get_runtime_metrics() -> Result<RuntimeMetrics, String> {
    Ok(metrics_ops::get_runtime_metrics())
}

/// Consulta el progreso en tiempo real (bytes, velocidad y elemento actual) de una tarea.
pub fn api_get_task_progress(task_id: String) -> Result<Option<TaskProgress>, String> {
    Ok(progress_ops::get_task_progress(&task_id))
}

/// Solicita la cancelación cooperativa de una tarea activa por su `task_id`.
pub fn api_cancel_task(task_id: String) -> Result<bool, String> {
    Ok(progress_ops::cancel_task(&task_id))
}

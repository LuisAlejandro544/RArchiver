//! Modelos de datos compartidos entre el núcleo Rust y la UI Flutter.
//!
//! Todos los structs y enums son planos y serializables con `serde`, lo que
//! facilita tanto el puente FFI con `flutter_rust_bridge` como las pruebas
//! unitarias y el registro de estado en Dart.

use serde::{Deserialize, Serialize};

/// Categoría visual del elemento para iconografía y estadísticas en Flutter.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum FileCategory {
    Folder,
    Archive,
    Image,
    Video,
    Audio,
    Document,
    Apk,
    Code,
    Other,
}

/// Criterio de ordenamiento para el explorador de archivos.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum SortField {
    Name,
    Size,
    Modified,
    FileType,
}

/// Opciones para listar el contenido de una carpeta.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ListOptions {
    pub show_hidden: bool,
    pub sort_by: SortField,
    pub ascending: bool,
    pub folders_first: bool,
}

impl Default for ListOptions {
    fn default() -> Self {
        Self {
            show_hidden: false,
            sort_by: SortField::Name,
            ascending: true,
            folders_first: true,
        }
    }
}

/// Metadatos de un archivo o carpeta mostrados en el explorador.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileEntry {
    pub name: String,
    pub path: String,
    pub is_dir: bool,
    pub is_symlink: bool,
    pub is_hidden: bool,
    pub size_bytes: u64,
    pub modified_unix_secs: i64,
    pub file_ext: String,
    pub category: FileCategory,
    pub item_count: Option<u64>,
    pub is_readonly: bool,
}

/// Formato de archivo comprimido soportado por RArchiver.
/// `Rar` está habilitado únicamente para inspección y extracción (licencia UnRAR).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum ArchiveFormat {
    Zip,
    SevenZ,
    Tar,
    TarGz,
    TarBz2,
    TarXz,
    TarZst,
    Rar,
}

/// Entrada individual dentro de un archivo comprimido sin extraerlo.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ArchiveEntry {
    pub name: String,
    pub path: String,
    pub is_dir: bool,
    pub uncompressed_size: u64,
    pub compressed_size: u64,
    pub encrypted: bool,
    pub crc32: Option<u32>,
}

/// Resumen completo de un archivo comprimido para el visor interno.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ArchiveSummary {
    pub archive_path: String,
    pub format: ArchiveFormat,
    pub total_entries: u64,
    pub total_uncompressed_bytes: u64,
    pub archive_size_bytes: u64,
    pub is_encrypted: bool,
    pub entries: Vec<ArchiveEntry>,
}

/// Parámetros de compresión enviados desde la pantalla dedicada en Flutter.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CompressRequest {
    pub source_paths: Vec<String>,
    pub output_path: String,
    pub format: ArchiveFormat,
    /// Nivel entre 0 (sin compresión / almacenar) y 9 (máxima compresión).
    pub compression_level: u8,
    pub password: Option<String>,
    /// Identificador opcional para reportar progreso real y soportar cancelación.
    pub task_id: Option<String>,
}

/// Resultado de una operación de compresión o extracción.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OperationReport {
    pub processed_items: u64,
    pub total_bytes: u64,
    pub output_path: String,
    pub duration_ms: u64,
    pub skipped_items: u64,
}

/// Resultados de verificación de integridad criptográfica y checksum.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileHashReport {
    pub file_path: String,
    pub file_size_bytes: u64,
    pub crc32: String,
    pub md5: String,
    pub sha256: String,
    pub blake3: String,
}

/// Estadísticas agregadas por categoría para el panel de almacenamiento.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CategoryStat {
    pub category: FileCategory,
    pub file_count: u64,
    pub total_bytes: u64,
}

/// Reporte del analizador de almacenamiento en un directorio raíz.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StorageAnalysis {
    pub root_path: String,
    pub scanned_files: u64,
    pub scanned_dirs: u64,
    pub total_bytes: u64,
    pub categories: Vec<CategoryStat>,
    pub largest_files: Vec<FileEntry>,
}

/// Información técnica del motor nativo (útil para diagnósticos y ajustes).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EngineInfo {
    pub app_name: String,
    pub core_version: String,
    pub rust_target_arch: String,
    pub supported_formats: Vec<String>,
}

/// Bloque de texto leído en streaming desde disco o desde un archivo comprimido.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TextFileChunk {
    pub source_label: String,
    pub content: String,
    pub encoding: String,
    pub line_ending: String,
    pub is_binary: bool,
    pub is_truncated: bool,
    pub is_editable: bool,
    pub start_offset: u64,
    pub end_offset: u64,
    pub total_size_bytes: u64,
    pub start_line_number: u64,
    pub line_count: u64,
    pub has_more: bool,
    pub has_previous: bool,
}

/// Coincidencia individual encontrada por el buscador streaming en Rust.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TextSearchHit {
    pub line_number: u64,
    pub byte_offset: u64,
    pub preview: String,
}

/// Resultado de guardar de forma atómica un archivo de texto editado.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TextSaveReport {
    pub output_path: String,
    pub bytes_written: u64,
    pub line_count: u64,
}

/// Métricas en tiempo real del núcleo Rust, del proceso y de la RAM del teléfono.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RuntimeMetrics {
    pub rust_allocated_bytes: u64,
    pub rust_peak_bytes: u64,
    pub rust_live_allocations: u64,
    pub process_rss_bytes: u64,
    pub process_threads: u32,
    pub system_ram_total_bytes: u64,
    pub system_ram_available_bytes: u64,
    pub cpu_cores: u32,
    pub rust_target_arch: String,
}

/// Progreso en tiempo real de una operación larga (compresión, extracción, copia, etc.).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TaskProgress {
    pub task_id: String,
    pub processed_bytes: u64,
    pub total_bytes: u64,
    pub processed_items: u64,
    pub total_items: u64,
    pub bytes_per_second: u64,
    pub elapsed_ms: u64,
    pub current_item: String,
    pub phase: String,
    pub cancelled: bool,
}

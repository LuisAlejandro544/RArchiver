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
    Extension,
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
    pub extension: String,
    pub category: FileCategory,
    pub item_count: Option<u64>,
    pub is_readonly: bool,
}

/// Formato de compresión soportado por RArchiver.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum ArchiveFormat {
    Zip,
    SevenZ,
    Tar,
    TarGz,
    TarBz2,
    TarXz,
    TarZst,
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

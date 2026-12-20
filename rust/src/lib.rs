//! Punto de entrada de la librería nativa `rarchiver_core`.
//!
//! Agrupa los módulos de sistema de archivos, compresión/descompresión,
//! verificación de hashes, análisis de almacenamiento y la capa FFI `api`
//! que consume la aplicación móvil Flutter.

pub mod archive_ops;
pub mod error;
pub mod fs_ops;
pub mod hash_ops;
pub mod metrics_ops;
pub mod models;
pub mod progress_ops;
pub mod storage_ops;
pub mod text_ops;

pub mod api;

#[global_allocator]
static GLOBAL_ALLOCATOR: metrics_ops::TrackingAllocator = metrics_ops::TrackingAllocator;

// El archivo `frb_generated.rs` se genera automáticamente durante el pipeline
// de GitHub Actions con `flutter_rust_bridge_codegen generate` (v2.13.0).
// Mientras no exista en compilaciones locales puras de Rust, el módulo se omite
// mediante la feature opcional `frb_gen` o se incluye cuando se ejecuta codegen.
#[cfg(feature = "frb_generated")]
mod frb_generated;

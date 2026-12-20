//! Módulo de errores tipados para RArchiver.
//!
//! Centraliza todos los fallos posibles de sistema de archivos, compresión,
//! validación de rutas y verificación de integridad usando `thiserror` para
//! entregar mensajes claros y seguros a la interfaz Flutter.

use thiserror::Error;

/// Error unificado del núcleo nativo `rarchiver_core`.
#[derive(Debug, Error)]
pub enum RArchiverError {
    /// La ruta solicitada no existe o no es accesible.
    #[error("La ruta no existe: {0}")]
    NotFound(String),

    /// Android o el sistema de archivos bloqueó el acceso a la carpeta o archivo.
    #[error("Acceso denegado: {0}")]
    AccessDenied(String),

    /// La carpeta está corrupta, truncada, tiene un enlace roto o devolvió un error de lectura.
    #[error("Carpeta corrupta o ilegible: {0}")]
    CorruptedDirectory(String),

    /// El destino ya existe y la operación no autorizó sobrescritura.
    #[error("El archivo o carpeta ya existe: {0}")]
    AlreadyExists(String),

    /// Intento de ruta insegura (por ejemplo `../` al extraer un archivo comprimido).
    #[error("Ruta no segura detectada (path traversal): {0}")]
    UnsafePath(String),

    /// Formato de archivo comprimido no soportado por el motor.
    #[error("Formato no soportado: {0}")]
    UnsupportedFormat(String),

    /// Contraseña faltante o incorrecta al abrir/extraer un archivo cifrado.
    #[error("Contraseña requerida o incorrecta para el archivo")]
    InvalidPassword,

    /// Error de validación en los parámetros recibidos desde Flutter.
    #[error("Parámetro inválido: {0}")]
    InvalidInput(String),

    /// Operación abortada explícitamente por el usuario desde la cola de tareas.
    #[error("Operación cancelada por el usuario")]
    Cancelled,

    /// Error estándar de entrada/salida del sistema operativo.
    #[error("Error de E/S: {0}")]
    Io(#[from] std::io::Error),

    /// Error interno del motor ZIP.
    #[error("Error ZIP: {0}")]
    Zip(#[from] zip::result::ZipError),

    /// Error interno del motor 7Z.
    #[error("Error 7Z: {0}")]
    SevenZ(String),

    /// Error interno del motor RAR (UnRAR, solo descompresión).
    #[error("Error RAR: {0}")]
    Rar(String),

    /// Error al recorrer directorios recursivamente.
    #[error("Error al recorrer directorios: {0}")]
    WalkDir(#[from] walkdir::Error),
}

/// Alias conveniente para resultados del núcleo.
pub type RResult<T> = Result<T, RArchiverError>;

//! Operaciones sobre el sistema de archivos local.
//!
//! Este módulo implementa lectura de directorios, clasificación por categorías,
//! ordenamiento configurable, búsqueda recursiva, creación de carpetas,
//! renombrado, copia, movimiento y borrado seguro con validación de rutas.

use std::cmp::Ordering;
use std::fs::{self, File, OpenOptions};
use std::io::{self, BufReader, BufWriter, Write};
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

use walkdir::WalkDir;

use crate::error::{RArchiverError, RResult};
use crate::models::{FileCategory, FileEntry, ListOptions, SortField};
use crate::progress_ops::{begin_task, check_cancelled, copy_with_progress, TaskControl};

/// Clasifica un archivo según su extensión en una categoría visual de RArchiver.
pub fn categorize_extension(ext: &str, is_dir: bool) -> FileCategory {
    if is_dir {
        return FileCategory::Folder;
    }

    match ext {
        "zip" | "7z" | "tar" | "gz" | "tgz" | "bz2" | "tbz2" | "xz" | "txz" | "zst" | "tzst"
        | "rar" | "iso" | "cab" | "arj" | "lzh" => FileCategory::Archive,
        "jpg" | "jpeg" | "png" | "gif" | "webp" | "bmp" | "heic" | "heif" | "svg" | "avif" => {
            FileCategory::Image
        }
        "mp4" | "mkv" | "avi" | "mov" | "webm" | "flv" | "wmv" | "3gp" | "m4v" => {
            FileCategory::Video
        }
        "mp3" | "wav" | "flac" | "ogg" | "m4a" | "aac" | "opus" | "wma" => FileCategory::Audio,
        "pdf" | "doc" | "docx" | "xls" | "xlsx" | "ppt" | "pptx" | "txt" | "md" | "rtf"
        | "csv" | "epub" => FileCategory::Document,
        "apk" | "apks" | "xapk" | "apkm" | "aab" => FileCategory::Apk,
        "rs" | "dart" | "kt" | "java" | "py" | "js" | "ts" | "json" | "yaml" | "yml" | "toml"
        | "xml" | "html" | "css" | "sql" | "sh" | "c" | "cpp" | "h" => FileCategory::Code,
        _ => FileCategory::Other,
    }
}

/// Construye un `FileEntry` a partir de una ruta existente en disco,
/// calculando el conteo de elementos hijos en carpetas.
pub fn build_file_entry(path: &Path) -> RResult<FileEntry> {
    build_file_entry_with_count(path, true)
}

/// Construye un `FileEntry` permitiendo omitir el conteo recursivo de hijos
/// (`fs::read_dir`) en listados masivos para evitar bloqueos de E/S en móvil.
pub fn build_file_entry_with_count(path: &Path, count_children: bool) -> RResult<FileEntry> {
    let symlink_meta = fs::symlink_metadata(path)?;
    let is_symlink = symlink_meta.file_type().is_symlink();
    // Si es un enlace simbólico roto, conservamos sus metadatos propios sin fallar.
    let meta = fs::metadata(path).unwrap_or(symlink_meta);
    let is_dir = meta.is_dir();

    let name = path
        .file_name()
        .map(|n| n.to_string_lossy().to_string())
        .unwrap_or_else(|| path.to_string_lossy().to_string());

    let is_hidden = name.starts_with('.');

    let file_ext = if is_dir {
        String::new()
    } else {
        path.extension()
            .map(|e| e.to_string_lossy().to_lowercase())
            .unwrap_or_default()
    };

    let modified_unix_secs = meta
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0);

    let item_count = if is_dir && count_children {
        fs::read_dir(path)
            .ok()
            .map(|iter| iter.filter_map(Result::ok).count() as u64)
    } else {
        None
    };

    let category = categorize_extension(&file_ext, is_dir);

    Ok(FileEntry {
        name,
        path: path.to_string_lossy().to_string(),
        is_dir,
        is_symlink,
        is_hidden,
        size_bytes: if is_dir { 0 } else { meta.len() },
        modified_unix_secs,
        file_ext,
        category,
        item_count,
        is_readonly: meta.permissions().readonly(),
    })
}

/// Clasifica un `io::Error` de acceso a carpeta en un error legible para la UI.
///
/// En Android / Linux:
/// - `EPERM` (1), `EACCES` (13) y `PermissionDenied` → `AccessDenied`.
/// - `EIO` (5), `ENOTDIR` (20), `ELOOP` (40), `EBADMSG` (74), `ESTALE` (116),
///   `EUCLEAN` (117), `InvalidData` y `NotADirectory` → `CorruptedDirectory`.
/// - `NotFound` → `NotFound`.
pub fn classify_directory_io_error(dir_path: &str, err: io::Error) -> RArchiverError {
    if err.kind() == io::ErrorKind::PermissionDenied
        || matches!(err.raw_os_error(), Some(1 | 13))
    {
        return RArchiverError::AccessDenied(dir_path.to_string());
    }

    if err.kind() == io::ErrorKind::NotFound {
        return RArchiverError::NotFound(dir_path.to_string());
    }

    if err.kind() == io::ErrorKind::InvalidData
        || err.kind() == io::ErrorKind::NotADirectory
        || matches!(err.raw_os_error(), Some(5 | 20 | 40 | 74 | 116 | 117))
    {
        return RArchiverError::CorruptedDirectory(dir_path.to_string());
    }

    RArchiverError::Io(err)
}

/// Lista el contenido de un directorio aplicando visibilidad y ordenamiento.
pub fn list_directory(dir_path: &str, options: &ListOptions) -> RResult<Vec<FileEntry>> {
    let root = Path::new(dir_path);
    // Usamos symlink_metadata() en vez de exists() porque exists() oculta EACCES/EIO como false.
    let link_meta = fs::symlink_metadata(root)
        .map_err(|err| classify_directory_io_error(dir_path, err))?;

    let meta = if link_meta.file_type().is_symlink() {
        fs::metadata(root).map_err(|err| match err.kind() {
            io::ErrorKind::NotFound => RArchiverError::CorruptedDirectory(dir_path.to_string()),
            _ => classify_directory_io_error(dir_path, err),
        })?
    } else {
        link_meta
    };

    if !meta.is_dir() {
        return Err(RArchiverError::InvalidInput(format!(
            "La ruta no es un directorio: {dir_path}"
        )));
    }

    let read_iter = fs::read_dir(root)
        .map_err(|err| classify_directory_io_error(dir_path, err))?;

    let mut entries = Vec::new();
    let mut first_entry_error: Option<RArchiverError> = None;

    for item in read_iter {
        let dir_entry = match item {
            Ok(e) => e,
            Err(err) => {
                if first_entry_error.is_none() {
                    first_entry_error = Some(classify_directory_io_error(dir_path, err));
                }
                continue;
            }
        };
        let path = dir_entry.path();
        // Omitimos contar hijos de cada subcarpeta aquí para mantener el listado fluido en flash móvil.
        let entry = match build_file_entry_with_count(&path, false) {
            Ok(e) => e,
            Err(RArchiverError::Io(err)) => {
                if first_entry_error.is_none() {
                    first_entry_error = Some(classify_directory_io_error(dir_path, err));
                }
                continue;
            }
            Err(_) => continue,
        };
        if !options.show_hidden && entry.is_hidden {
            continue;
        }
        entries.push(entry);
    }

    // Si no se pudo leer ningún elemento pero hubo errores de E/S o permiso,
    // propagamos el motivo real en lugar de fingir que la carpeta está vacía.
    if entries.is_empty() {
        if let Some(err) = first_entry_error {
            return Err(err);
        }
    }

    entries.sort_by(|a, b| compare_entries(a, b, options));
    Ok(entries)
}

/// Compara dos entradas según `ListOptions` respetando carpetas primero si aplica.
fn compare_entries(a: &FileEntry, b: &FileEntry, options: &ListOptions) -> Ordering {
    if options.folders_first && a.is_dir != b.is_dir {
        return if a.is_dir {
            Ordering::Less
        } else {
            Ordering::Greater
        };
    }

    let ord = match options.sort_by {
        SortField::Name => a.name.to_lowercase().cmp(&b.name.to_lowercase()),
        SortField::Size => a.size_bytes.cmp(&b.size_bytes),
        SortField::Modified => a.modified_unix_secs.cmp(&b.modified_unix_secs),
        SortField::FileType => a
            .file_ext
            .cmp(&b.file_ext)
            .then_with(|| a.name.to_lowercase().cmp(&b.name.to_lowercase())),
    };

    if options.ascending {
        ord
    } else {
        ord.reverse()
    }
}

/// Valida un nombre simple de archivo o carpeta (sin separadores ni navegación `..`).
fn validate_entry_name(raw_name: &str, label: &str) -> RResult<String> {
    let trimmed = raw_name.trim();
    if trimmed.is_empty()
        || trimmed == "."
        || trimmed == ".."
        || trimmed.contains('/')
        || trimmed.contains('\\')
        || trimmed.contains('\0')
    {
        return Err(RArchiverError::InvalidInput(format!(
            "Nombre de {label} inválido"
        )));
    }
    Ok(trimmed.to_string())
}

/// Crea un directorio (incluyendo carpetas padre si aún no existen).
pub fn create_directory(parent_path: &str, folder_name: &str) -> RResult<FileEntry> {
    let trimmed = validate_entry_name(folder_name, "carpeta")?;

    let target = Path::new(parent_path).join(trimmed);
    if target.exists() {
        return Err(RArchiverError::AlreadyExists(
            target.to_string_lossy().to_string(),
        ));
    }

    fs::create_dir_all(&target)?;
    build_file_entry(&target)
}

/// Crea un archivo vacío nuevo dentro de `parent_path` sin sobrescribir archivos existentes.
pub fn create_file(parent_path: &str, file_name: &str) -> RResult<FileEntry> {
    let trimmed = validate_entry_name(file_name, "archivo")?;

    let parent = Path::new(parent_path);
    if !parent.exists() {
        return Err(RArchiverError::NotFound(parent_path.to_string()));
    }
    if !parent.is_dir() {
        return Err(RArchiverError::InvalidInput(format!(
            "La ruta no es un directorio: {parent_path}"
        )));
    }

    let target = parent.join(trimmed);
    match OpenOptions::new().write(true).create_new(true).open(&target) {
        Ok(_) => build_file_entry(&target),
        Err(err) if err.kind() == io::ErrorKind::AlreadyExists => Err(RArchiverError::AlreadyExists(
            target.to_string_lossy().to_string(),
        )),
        Err(err) => Err(RArchiverError::Io(err)),
    }
}

/// Renombra un archivo o carpeta dentro de su mismo directorio padre.
pub fn rename_entry(path: &str, new_name: &str) -> RResult<FileEntry> {
    let trimmed = validate_entry_name(new_name, "archivo o carpeta")?;

    let source = Path::new(path);
    if !source.exists() {
        return Err(RArchiverError::NotFound(path.to_string()));
    }
    let parent = source
        .parent()
        .ok_or_else(|| RArchiverError::InvalidInput("No se encontró carpeta padre".to_string()))?;

    let target = parent.join(trimmed);
    if target.exists() {
        return Err(RArchiverError::AlreadyExists(
            target.to_string_lossy().to_string(),
        ));
    }

    fs::rename(source, &target)?;
    build_file_entry(&target)
}

/// Cuenta archivos y bytes totales en las rutas indicadas para mostrar progreso real.
fn prescan_fs_entries(sources: &[String]) -> (u64, u64) {
    let mut files = 0u64;
    let mut bytes = 0u64;
    for raw in sources {
        let src = Path::new(raw);
        if !src.exists() {
            continue;
        }
        for entry in WalkDir::new(src).into_iter().filter_map(Result::ok) {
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

fn copy_single_file_with_progress(
    src: &Path,
    dst: &Path,
    control: Option<&TaskControl>,
) -> RResult<()> {
    if let Some(ctrl) = control {
        let name = src
            .file_name()
            .map(|n| n.to_string_lossy().to_string())
            .unwrap_or_else(|| src.to_string_lossy().to_string());
        ctrl.set_current_item(&name);
    }
    let mut input = BufReader::new(File::open(src)?);
    let mut output = BufWriter::new(File::create(dst)?);
    let res = copy_with_progress(&mut input, &mut output, control).and_then(|_| {
        output.flush().map_err(RArchiverError::Io)
    });
    if let Err(err) = res {
        let _ = fs::remove_file(dst);
        return Err(err);
    }
    if let Some(ctrl) = control {
        ctrl.add_items(1);
    }
    Ok(())
}

/// Elimina recursivamente una lista de rutas (archivos o carpetas completas).
pub fn delete_entries(paths: &[String], task_id: Option<&str>) -> RResult<u64> {
    let guard = begin_task(task_id, "Eliminando", paths.len() as u64, 0);
    let control = guard.as_ref().map(|g| g.control().as_ref());
    delete_entries_with_control(paths, control)
}

fn delete_entries_with_control(paths: &[String], control: Option<&TaskControl>) -> RResult<u64> {
    let mut deleted = 0u64;
    for raw in paths {
        check_cancelled(control)?;
        let p = Path::new(raw);
        if !p.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        if let Some(ctrl) = control {
            let name = p
                .file_name()
                .map(|n| n.to_string_lossy().to_string())
                .unwrap_or_else(|| raw.clone());
            ctrl.set_current_item(&name);
        }
        if p.is_dir() {
            fs::remove_dir_all(p)?;
        } else {
            fs::remove_file(p)?;
        }
        deleted += 1;
        if let Some(ctrl) = control {
            ctrl.add_items(1);
        }
    }
    Ok(deleted)
}

/// Copia una lista de archivos o directorios hacia `dest_dir`.
pub fn copy_entries(
    sources: &[String],
    dest_dir: &str,
    overwrite: bool,
    task_id: Option<&str>,
) -> RResult<u64> {
    let (total_items, total_bytes) = prescan_fs_entries(sources);
    let guard = begin_task(task_id, "Copiando", total_items, total_bytes);
    let control = guard.as_ref().map(|g| g.control().as_ref());
    copy_entries_with_control(sources, dest_dir, overwrite, control)
}

fn copy_entries_with_control(
    sources: &[String],
    dest_dir: &str,
    overwrite: bool,
    control: Option<&TaskControl>,
) -> RResult<u64> {
    let destination = Path::new(dest_dir);
    if !destination.exists() {
        fs::create_dir_all(destination)?;
    }

    let mut copied = 0u64;
    for raw in sources {
        check_cancelled(control)?;
        let src = Path::new(raw);
        if !src.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        let file_name = src
            .file_name()
            .ok_or_else(|| RArchiverError::InvalidInput("Ruta de origen inválida".to_string()))?;
        let target = destination.join(file_name);

        if src.is_dir() {
            copied += copy_dir_recursive(src, &target, overwrite, control)?;
        } else {
            if target.exists() && !overwrite {
                return Err(RArchiverError::AlreadyExists(
                    target.to_string_lossy().to_string(),
                ));
            }
            copy_single_file_with_progress(src, &target, control)?;
            copied += 1;
        }
    }
    Ok(copied)
}

/// Copia recursivamente un directorio completo evitando sobreescrituras no deseadas.
fn copy_dir_recursive(
    src: &Path,
    dst: &Path,
    overwrite: bool,
    control: Option<&TaskControl>,
) -> RResult<u64> {
    check_cancelled(control)?;
    fs::create_dir_all(dst)?;
    let mut count = 0u64;
    for entry in fs::read_dir(src)? {
        check_cancelled(control)?;
        let entry = entry?;
        let src_path = entry.path();
        let dst_path = dst.join(entry.file_name());
        if src_path.is_dir() {
            count += copy_dir_recursive(&src_path, &dst_path, overwrite, control)?;
        } else {
            if dst_path.exists() && !overwrite {
                return Err(RArchiverError::AlreadyExists(
                    dst_path.to_string_lossy().to_string(),
                ));
            }
            copy_single_file_with_progress(&src_path, &dst_path, control)?;
            count += 1;
        }
    }
    Ok(count)
}

/// Mueve archivos o carpetas hacia `dest_dir` con fallback a copiar+borrar
/// únicamente si el origen y destino están en distintos puntos de montaje (EXDEV).
pub fn move_entries(
    sources: &[String],
    dest_dir: &str,
    overwrite: bool,
    task_id: Option<&str>,
) -> RResult<u64> {
    let destination = Path::new(dest_dir);
    if !destination.exists() {
        fs::create_dir_all(destination)?;
    }

    let (total_items, total_bytes) = prescan_fs_entries(sources);
    let guard = begin_task(task_id, "Moviendo", total_items.max(sources.len() as u64), total_bytes);
    let control = guard.as_ref().map(|g| g.control().as_ref());

    let mut moved = 0u64;
    for raw in sources {
        check_cancelled(control)?;
        let src = Path::new(raw);
        if !src.exists() {
            return Err(RArchiverError::NotFound(raw.clone()));
        }
        let file_name = src
            .file_name()
            .ok_or_else(|| RArchiverError::InvalidInput("Ruta de origen inválida".to_string()))?;
        let target: PathBuf = destination.join(file_name);

        if src == target {
            continue;
        }

        if src.is_dir() && target.starts_with(src) {
            return Err(RArchiverError::InvalidInput(
                "No se puede mover una carpeta dentro de sí misma".to_string(),
            ));
        }

        if target.exists() && !overwrite {
            return Err(RArchiverError::AlreadyExists(
                target.to_string_lossy().to_string(),
            ));
        }

        if let Some(ctrl) = control {
            ctrl.set_current_item(&file_name.to_string_lossy());
        }

        if target.exists() && overwrite && (src.is_dir() || target.is_dir()) {
            if target.is_dir() {
                fs::remove_dir_all(&target)?;
            } else {
                fs::remove_file(&target)?;
            }
        }

        match fs::rename(src, &target) {
            Ok(()) => {
                if let Some(ctrl) = control {
                    let (_, bytes) = prescan_fs_entries(std::slice::from_ref(raw));
                    ctrl.add_bytes(bytes);
                    ctrl.add_items(1);
                }
            }
            Err(err) if err.kind() == io::ErrorKind::CrossesDevices => {
                // Entre volúmenes distintos (por ejemplo memoria interna y tarjeta SD),
                // rename() falla con EXDEV; resolvemos copiando y solo luego eliminando el origen.
                copy_entries_with_control(std::slice::from_ref(raw), dest_dir, overwrite, control)?;
                delete_entries_with_control(std::slice::from_ref(raw), control)?;
            }
            Err(err) => return Err(RArchiverError::Io(err)),
        }
        moved += 1;
    }
    Ok(moved)
}

/// Busca archivos y carpetas recursivamente por nombre con límite seguro de resultados.
pub fn search_entries(
    root_path: &str,
    query: &str,
    include_hidden: bool,
    max_results: usize,
) -> RResult<Vec<FileEntry>> {
    let root = Path::new(root_path);
    if !root.exists() {
        return Err(RArchiverError::NotFound(root_path.to_string()));
    }
    let normalized = query.trim().to_lowercase();
    if normalized.is_empty() {
        return Ok(Vec::new());
    }

    let mut matches = Vec::new();
    let limit = max_results.clamp(1, 1000);

    for entry in WalkDir::new(root)
        .follow_links(false)
        .into_iter()
        .filter_map(Result::ok)
    {
        if entry.path() == root {
            continue;
        }
        let file_name = entry.file_name().to_string_lossy();
        if !include_hidden && file_name.starts_with('.') {
            continue;
        }
        if file_name.to_lowercase().contains(&normalized) {
            if let Ok(info) = build_file_entry(entry.path()) {
                matches.push(info);
                if matches.len() >= limit {
                    break;
                }
            }
        }
    }

    Ok(matches)
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::tempdir;

    #[test]
    fn crear_listar_renombrar_y_borrar_carpeta() {
        let dir = tempdir().expect("tempdir");
        let root = dir.path().to_str().expect("utf8");

        let created = create_directory(root, "Proyectos").expect("crear carpeta");
        assert!(created.is_dir);
        assert_eq!(created.name, "Proyectos");

        let renamed = rename_entry(&created.path, "Respaldos").expect("renombrar");
        assert_eq!(renamed.name, "Respaldos");

        let list = list_directory(root, &ListOptions::default()).expect("listar");
        assert_eq!(list.len(), 1);
        assert_eq!(list[0].name, "Respaldos");

        let deleted = delete_entries(&[renamed.path], None).expect("borrar");
        assert_eq!(deleted, 1);
    }

    #[test]
    fn rechaza_nombres_invalidos_y_oculta_dotfiles() {
        let dir = tempdir().expect("tempdir");
        let root = dir.path().to_str().expect("utf8");

        assert!(create_directory(root, "../escape").is_err());
        fs::write(dir.path().join(".secreto"), b"hola").expect("dotfile");
        fs::write(dir.path().join("visible.zip"), b"pk").expect("zip");

        let hidden_off = list_directory(root, &ListOptions::default()).expect("listar");
        assert_eq!(hidden_off.len(), 1);
        assert_eq!(hidden_off[0].category, FileCategory::Archive);

        let hidden_on = list_directory(
            root,
            &ListOptions {
                show_hidden: true,
                ..ListOptions::default()
            },
        )
        .expect("listar ocultos");
        assert_eq!(hidden_on.len(), 2);
    }

    #[test]
    fn copiar_mover_y_buscar_funcionan() {
        let dir = tempdir().expect("tempdir");
        let src_file = dir.path().join("informe_final.pdf");
        let dest = dir.path().join("destino");
        fs::write(&src_file, b"contenido").expect("archivo");

        let copied = copy_entries(
            &[src_file.to_string_lossy().to_string()],
            dest.to_str().expect("utf8"),
            true,
            None,
        )
        .expect("copiar");
        assert_eq!(copied, 1);
        assert!(dest.join("informe_final.pdf").exists());

        let found = search_entries(dir.path().to_str().expect("utf8"), "informe", false, 50)
            .expect("buscar");
        assert_eq!(found.len(), 2);

        let moved_dir = dir.path().join("movido");
        let moved = move_entries(
            &[src_file.to_string_lossy().to_string()],
            moved_dir.to_str().expect("utf8"),
            true,
            None,
        )
        .expect("mover");
        assert_eq!(moved, 1);
        assert!(!src_file.exists());
        assert!(moved_dir.join("informe_final.pdf").exists());
    }

    #[test]
    fn crear_archivo_valida_nombre_y_evita_sobrescritura() {
        let dir = tempdir().expect("tempdir");
        let root = dir.path().to_str().expect("utf8");

        let created = create_file(root, "nota.txt").expect("crear archivo");
        assert!(!created.is_dir);
        assert_eq!(created.name, "nota.txt");
        assert_eq!(created.size_bytes, 0);

        // No debe sobrescribir un archivo ya existente.
        assert!(matches!(
            create_file(root, "nota.txt"),
            Err(RArchiverError::AlreadyExists(_))
        ));

        // Rechaza nombres peligrosos o vacíos.
        assert!(create_file(root, "").is_err());
        assert!(create_file(root, "..").is_err());
        assert!(create_file(root, "sub/archivo.txt").is_err());
    }

    #[test]
    fn copy_y_move_respetan_overwrite_false() {
        let dir = tempdir().expect("tempdir");
        let src = dir.path().join("a.txt");
        let dest = dir.path().join("destino");
        fs::create_dir_all(&dest).expect("mkdir");
        fs::write(&src, b"nuevo").expect("write src");
        fs::write(dest.join("a.txt"), b"existente").expect("write dst");

        assert!(matches!(
            copy_entries(
                &[src.to_string_lossy().to_string()],
                dest.to_str().expect("utf8"),
                false,
                None,
            ),
            Err(RArchiverError::AlreadyExists(_))
        ));
        assert_eq!(fs::read_to_string(dest.join("a.txt")).expect("read"), "existente");

        assert!(matches!(
            move_entries(
                &[src.to_string_lossy().to_string()],
                dest.to_str().expect("utf8"),
                false,
                None,
            ),
            Err(RArchiverError::AlreadyExists(_))
        ));
        assert!(src.exists());
    }

    #[test]
    fn clasifica_acceso_denegado_y_carpeta_corrupta() {
        let perm = classify_directory_io_error(
            "/storage/emulated/0/Android/data",
            io::Error::from(io::ErrorKind::PermissionDenied),
        );
        assert!(matches!(perm, RArchiverError::AccessDenied(_)));
        assert!(perm.to_string().contains("Acceso denegado"));

        let eacces = classify_directory_io_error(
            "/data/user/0",
            io::Error::from_raw_os_error(13),
        );
        assert!(matches!(eacces, RArchiverError::AccessDenied(_)));

        let corrupted = classify_directory_io_error(
            "/sdcard/rota",
            io::Error::from(io::ErrorKind::InvalidData),
        );
        assert!(matches!(corrupted, RArchiverError::CorruptedDirectory(_)));
        assert!(corrupted.to_string().contains("Carpeta corrupta"));

        let eio = classify_directory_io_error(
            "/sdcard/eio",
            io::Error::from_raw_os_error(5),
        );
        assert!(matches!(eio, RArchiverError::CorruptedDirectory(_)));

        let missing = classify_directory_io_error(
            "/sdcard/no_existe",
            io::Error::from(io::ErrorKind::NotFound),
        );
        assert!(matches!(missing, RArchiverError::NotFound(_)));
    }

    #[cfg(unix)]
    #[test]
    fn symlink_roto_se_reporta_como_carpeta_corrupta() {
        use std::os::unix::fs::symlink;

        let dir = tempdir().expect("tempdir");
        let broken = dir.path().join("enlace_roto");
        symlink(dir.path().join("destino_inexistente"), &broken).expect("symlink");

        let res = list_directory(broken.to_str().expect("utf8"), &ListOptions::default());
        assert!(matches!(res, Err(RArchiverError::CorruptedDirectory(_))));
    }
}

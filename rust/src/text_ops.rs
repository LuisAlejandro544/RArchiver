//! Motor nativo de lectura, búsqueda, vista previa en comprimidos y guardado
//! seguro de archivos de texto para RArchiver.
//!
//! Diseñado específicamente para teléfonos Android:
//! - Lee por ventanas de bytes (streaming) con alineación segura de UTF-8 para
//!   abrir logs o archivos enormes sin agotar la memoria RAM.
//! - Detecta contenido binario para evitar mostrar caracteres basura.
//! - Permite buscar texto sin cargar todo el archivo en la interfaz Flutter.
//! - Permite previsualizar archivos de texto dentro de ZIP, 7Z y TAR sin extraer.
//! - Guarda cambios mediante archivo temporal + renombrado atómico.

use std::fs::{self, File};
use std::io::{BufReader, Read, Seek, SeekFrom, Write};
use std::path::Path;

use crate::archive_ops;
use crate::error::{RArchiverError, RResult};
use crate::models::{TextFileChunk, TextSaveReport, TextSearchHit};

/// Tamaño predeterminado de lectura por página (128 KB).
pub const DEFAULT_CHUNK_BYTES: usize = 128 * 1024;
/// Límite máximo permitido por página para proteger la memoria móvil (512 KB).
pub const MAX_CHUNK_BYTES: usize = 512 * 1024;
/// Límite de tamaño de archivo local para habilitar edición directa segura (2 MB).
pub const MAX_EDITABLE_BYTES: u64 = 2 * 1024 * 1024;
/// Tamaño de muestra inicial para detectar archivos binarios.
const BINARY_SAMPLE_BYTES: usize = 8 * 1024;

/// Comprueba de forma heurística si una muestra de bytes corresponde a datos binarios.
pub fn looks_binary(sample: &[u8]) -> bool {
    if sample.is_empty() {
        return false;
    }
    let check_len = sample.len().min(BINARY_SAMPLE_BYTES);
    let slice = &sample[..check_len];
    if slice.contains(&0) {
        return true;
    }
    let control_count = slice
        .iter()
        .filter(|&&b| b < 0x09 || (b > 0x0D && b < 0x20))
        .count();
    // Si más del 15% son caracteres de control no imprimibles, lo tratamos como binario.
    control_count * 100 / check_len > 15
}

/// Detecta si el bloque usa saltos de línea CRLF (Windows) o LF (Unix/Android).
fn detect_line_ending(text: &str) -> String {
    if text.contains("\r\n") {
        "CRLF".to_string()
    } else {
        "LF".to_string()
    }
}

/// Ajusta un índice de inicio hacia adelante si cae en un byte de continuación UTF-8.
fn align_utf8_start(bytes: &[u8], mut index: usize) -> usize {
    let limit = bytes.len().min(index + 3);
    while index < limit && (bytes[index] & 0b1100_0000) == 0b1000_0000 {
        index += 1;
    }
    index
}

/// Ajusta un índice final hacia atrás para no cortar una secuencia multibyte UTF-8.
fn align_utf8_end(bytes: &[u8]) -> usize {
    if bytes.is_empty() {
        return 0;
    }
    // Comprobamos los últimos 4 bytes para ver si hay una secuencia incompleta.
    let tail_start = bytes.len().saturating_sub(4);
    for i in (tail_start..bytes.len()).rev() {
        let b = bytes[i];
        if (b & 0b1100_0000) == 0b1000_0000 {
            continue;
        }
        let expected_len = if b < 0x80 {
            1
        } else if (b & 0b1110_0000) == 0b1100_0000 {
            2
        } else if (b & 0b1111_0000) == 0b1110_0000 {
            3
        } else if (b & 0b1111_1000) == 0b1111_0000 {
            4
        } else {
            return bytes.len();
        };
        if i + expected_len > bytes.len() {
            return i;
        }
        break;
    }
    bytes.len()
}

/// Cuenta cuántas líneas (`\n`) aparecen antes de `end_offset` mediante streaming.
fn count_lines_before(path: &Path, end_offset: u64) -> RResult<u64> {
    if end_offset == 0 {
        return Ok(1);
    }
    let file = File::open(path)?;
    let mut reader = BufReader::with_capacity(64 * 1024, file.take(end_offset));
    let mut buf = [0u8; 32 * 1024];
    let mut newlines = 0u64;
    loop {
        let read = reader.read(&mut buf)?;
        if read == 0 {
            break;
        }
        newlines += buf[..read].iter().filter(|&&b| b == b'\n').count() as u64;
    }
    Ok(newlines + 1)
}

/// Decodifica una ventana de bytes a UTF-8 informando si fue necesario reemplazo lossy.
fn decode_bytes(bytes: &[u8]) -> (String, String) {
    match std::str::from_utf8(bytes) {
        Ok(valid) => (valid.to_string(), "UTF-8".to_string()),
        Err(_) => (
            String::from_utf8_lossy(bytes).into_owned(),
            "UTF-8 (lossy)".to_string(),
        ),
    }
}

/// Lee una ventana paginada de bytes de un archivo local sin cargarlo entero en RAM.
pub fn read_text_chunk(
    file_path: &str,
    offset: u64,
    max_bytes: usize,
) -> RResult<TextFileChunk> {
    let path = Path::new(file_path);
    if !path.exists() || !path.is_file() {
        return Err(RArchiverError::NotFound(file_path.to_string()));
    }

    let total_size_bytes = fs::metadata(path)?.len();
    let window_size = if max_bytes == 0 {
        DEFAULT_CHUNK_BYTES
    } else {
        max_bytes.min(MAX_CHUNK_BYTES)
    };
    let safe_offset = offset.min(total_size_bytes);

    let mut file = File::open(path)?;
    file.seek(SeekFrom::Start(safe_offset))?;

    // Leemos 4 bytes extra de margen para alinear sin partir caracteres UTF-8.
    let mut raw = Vec::with_capacity(window_size + 4);
    file.take((window_size + 4) as u64).read_to_end(&mut raw)?;

    // Si estamos dentro del archivo (offset > 0), saltamos bytes de continuación iniciales.
    let trim_start = if safe_offset > 0 {
        align_utf8_start(&raw, 0)
    } else {
        0
    };
    let actual_start = safe_offset + trim_start as u64;
    let slice_after_start = &raw[trim_start..];
    let capped_len = slice_after_start.len().min(window_size);
    let candidate = &slice_after_start[..capped_len];

    if looks_binary(candidate) {
        return Ok(TextFileChunk {
            source_label: file_path.to_string(),
            content: String::new(),
            encoding: "Binario".to_string(),
            line_ending: "—".to_string(),
            is_binary: true,
            is_truncated: false,
            is_editable: false,
            start_offset: safe_offset,
            end_offset: safe_offset,
            total_size_bytes,
            start_line_number: 1,
            line_count: 0,
            has_more: false,
            has_previous: false,
        });
    }

    let has_more_raw = (actual_start + candidate.len() as u64) < total_size_bytes;
    let valid_end = if has_more_raw {
        align_utf8_end(candidate)
    } else {
        candidate.len()
    };
    let final_slice = &candidate[..valid_end];
    let end_offset = actual_start + valid_end as u64;
    let has_more = end_offset < total_size_bytes;
    let has_previous = safe_offset > 0;

    let (content, encoding) = decode_bytes(final_slice);
    let line_ending = detect_line_ending(&content);
    let start_line_number = count_lines_before(path, actual_start)?;
    let line_count = if content.is_empty() {
        0
    } else {
        content.lines().count() as u64
    };
    let is_editable = total_size_bytes <= MAX_EDITABLE_BYTES && encoding == "UTF-8";

    Ok(TextFileChunk {
        source_label: file_path.to_string(),
        content,
        encoding,
        line_ending,
        is_binary: false,
        is_truncated: has_more || has_previous,
        is_editable,
        start_offset: actual_start,
        end_offset,
        total_size_bytes,
        start_line_number,
        line_count,
        has_more,
        has_previous,
    })
}

/// Busca texto (insensible a mayúsculas) en todo el archivo mediante lectura por líneas.
pub fn search_text_in_file(
    file_path: &str,
    query: &str,
    max_results: usize,
) -> RResult<Vec<TextSearchHit>> {
    let path = Path::new(file_path);
    if !path.exists() || !path.is_file() {
        return Err(RArchiverError::NotFound(file_path.to_string()));
    }
    let needle = query.trim().to_lowercase();
    if needle.is_empty() {
        return Ok(Vec::new());
    }

    let limit = max_results.clamp(1, 200);
    let file = File::open(path)?;
    let mut reader = BufReader::with_capacity(64 * 1024, file);

    let mut line_buf = Vec::new();
    let mut line_number = 0u64;
    let mut current_offset = 0u64;
    let mut hits = Vec::new();

    loop {
        line_buf.clear();
        let bytes_read = reader.read_until_nl(&mut line_buf)?;
        if bytes_read == 0 {
            break;
        }
        line_number += 1;

        let line_offset = current_offset;
        current_offset += bytes_read as u64;

        let text = String::from_utf8_lossy(&line_buf);
        let trimmed = text.trim_end_matches(&['\r', '\n'][..]);
        if trimmed.to_lowercase().contains(&needle) {
            let preview: String = trimmed.chars().take(160).collect();
            hits.push(TextSearchHit {
                line_number,
                byte_offset: line_offset,
                preview,
            });
            if hits.len() >= limit {
                break;
            }
        }
    }

    Ok(hits)
}

/// Extensión local para leer líneas sin fallar si una línea contiene bytes no UTF-8.
trait ReadUntilNl {
    fn read_until_nl(&mut self, buf: &mut Vec<u8>) -> std::io::Result<usize>;
}

impl<R: std::io::BufRead> ReadUntilNl for R {
    fn read_until_nl(&mut self, buf: &mut Vec<u8>) -> std::io::Result<usize> {
        self.read_until(b'\n', buf)
    }
}

/// Previsualiza un archivo de texto dentro de un ZIP, 7Z o TAR sin extraerlo a disco.
pub fn read_archive_text_preview(
    archive_path: &str,
    entry_path: &str,
    password: Option<String>,
    max_bytes: usize,
) -> RResult<TextFileChunk> {
    let limit = if max_bytes == 0 {
        DEFAULT_CHUNK_BYTES * 2
    } else {
        max_bytes.min(MAX_CHUNK_BYTES)
    };

    let (bytes, total_size_bytes, truncated) =
        archive_ops::read_archive_entry_preview(archive_path, entry_path, password.as_deref(), limit)?;

    if looks_binary(&bytes) {
        return Ok(TextFileChunk {
            source_label: entry_path.to_string(),
            content: String::new(),
            encoding: "Binario".to_string(),
            line_ending: "—".to_string(),
            is_binary: true,
            is_truncated: truncated,
            is_editable: false,
            start_offset: 0,
            end_offset: 0,
            total_size_bytes,
            start_line_number: 1,
            line_count: 0,
            has_more: truncated,
            has_previous: false,
        });
    }

    let valid_end = if truncated {
        align_utf8_end(&bytes)
    } else {
        bytes.len()
    };
    let (content, encoding) = decode_bytes(&bytes[..valid_end]);
    let line_ending = detect_line_ending(&content);
    let line_count = if content.is_empty() {
        0
    } else {
        content.lines().count() as u64
    };

    Ok(TextFileChunk {
        source_label: entry_path.to_string(),
        content,
        encoding,
        line_ending,
        is_binary: false,
        is_truncated: truncated,
        is_editable: false,
        start_offset: 0,
        end_offset: valid_end as u64,
        total_size_bytes,
        start_line_number: 1,
        line_count,
        has_more: truncated,
        has_previous: false,
    })
}

/// Guarda un archivo de texto de forma atómica usando un archivo temporal hermano
/// para evitar corrupción si el teléfono se apaga o la app se cierra durante la escritura.
pub fn save_text_file(file_path: &str, content: &str) -> RResult<TextSaveReport> {
    let target = Path::new(file_path);
    let parent = target
        .parent()
        .ok_or_else(|| RArchiverError::InvalidInput("Ruta de archivo inválida".to_string()))?;
    if !parent.as_os_str().is_empty() {
        fs::create_dir_all(parent)?;
    }

    let tmp_name = format!(
        ".{}.rarchiver_tmp_{}",
        target
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("texto"),
        uuid::Uuid::new_v4()
    );
    let tmp_path = if parent.as_os_str().is_empty() {
        Path::new(".").join(tmp_name)
    } else {
        parent.join(tmp_name)
    };

    {
        let mut tmp_file = File::create(&tmp_path)?;
        tmp_file.write_all(content.as_bytes())?;
        tmp_file.sync_all()?;
    }

    if let Err(err) = fs::rename(&tmp_path, target) {
        let _ = fs::remove_file(&tmp_path);
        return Err(RArchiverError::Io(err));
    }

    let line_count = if content.is_empty() {
        0
    } else {
        content.lines().count() as u64
    };

    Ok(TextSaveReport {
        output_path: file_path.to_string(),
        bytes_written: content.len() as u64,
        line_count,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::models::{ArchiveFormat, CompressRequest};
    use tempfile::tempdir;

    #[test]
    fn lee_ventanas_utf8_paginadas_sin_romper_caracteres() {
        let dir = tempdir().expect("tempdir");
        let file = dir.path().join("notas.txt");
        let body = "Línea con acento: áéíóú ñ 🚀\n".repeat(40);
        fs::write(&file, body.as_bytes()).expect("write");

        let first = read_text_chunk(file.to_str().expect("utf8"), 0, 200).expect("page 1");
        assert!(!first.is_binary);
        assert!(first.has_more);
        assert!(!first.has_previous);
        assert_eq!(first.start_line_number, 1);
        assert_eq!(first.encoding, "UTF-8");

        let second =
            read_text_chunk(file.to_str().expect("utf8"), first.end_offset, 200).expect("page 2");
        assert!(second.has_previous);
        assert!(second.start_line_number > 1);
    }

    #[test]
    fn detecta_archivo_binario_y_evita_basura() {
        let dir = tempdir().expect("tempdir");
        let bin = dir.path().join("datos.bin");
        fs::write(&bin, [0u8, 1, 2, 3, 255, 0, 4]).expect("write bin");

        let chunk = read_text_chunk(bin.to_str().expect("utf8"), 0, 1024).expect("chunk");
        assert!(chunk.is_binary);
        assert!(!chunk.is_editable);
        assert!(chunk.content.is_empty());
    }

    #[test]
    fn busca_texto_y_guarda_atomico() {
        let dir = tempdir().expect("tempdir");
        let file = dir.path().join("registro.log");
        save_text_file(
            file.to_str().expect("utf8"),
            "Inicio del sistema\nError de conexión\nOperación completada\n",
        )
        .expect("save");

        let hits = search_text_in_file(file.to_str().expect("utf8"), "error", 20).expect("search");
        assert_eq!(hits.len(), 1);
        assert_eq!(hits[0].line_number, 2);
        assert!(hits[0].preview.contains("Error"));
    }

    #[test]
    fn previsualiza_texto_dentro_de_zip_sin_extraer() {
        let dir = tempdir().expect("tempdir");
        let src = dir.path().join("leeme.md");
        fs::write(&src, "# RArchiver\nVista previa interna\n").expect("write");
        let zip_path = dir.path().join("docs.zip");

        archive_ops::compress_entries(&CompressRequest {
            source_paths: vec![src.to_string_lossy().to_string()],
            output_path: zip_path.to_string_lossy().to_string(),
            format: ArchiveFormat::Zip,
            compression_level: 5,
            password: None,
            task_id: None,
        })
        .expect("compress");

        let preview = read_archive_text_preview(
            zip_path.to_str().expect("utf8"),
            "leeme.md",
            None,
            4096,
        )
        .expect("preview");
        assert!(!preview.is_binary);
        assert!(preview.content.contains("Vista previa interna"));
        assert!(!preview.is_editable);
    }
}

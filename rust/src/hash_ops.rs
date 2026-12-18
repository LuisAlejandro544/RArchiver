//! Módulo de verificación de integridad y cálculo de checksums/hashes.
//!
//! Calcula CRC32, MD5, SHA-256 y BLAKE3 en una sola pasada de lectura
//! por bloques de 64 KB para evitar agotar la memoria RAM en teléfonos Android
//! al inspeccionar APKs, ROMs o respaldos muy grandes.

use std::fs::File;
use std::io::{BufReader, Read};
use std::path::Path;

use crc32fast::Hasher as Crc32Hasher;
use md5::Md5;
use sha2::{Digest, Sha256};

use crate::error::{RArchiverError, RResult};
use crate::models::FileHashReport;

/// Tamaño del búfer streaming (64 KB) equilibrado para E/S flash móvil.
const CHUNK_SIZE: usize = 64 * 1024;

/// Calcula CRC32, MD5, SHA-256 y BLAKE3 simultáneamente sobre un archivo.
pub fn compute_file_hashes(file_path: &str) -> RResult<FileHashReport> {
    let path = Path::new(file_path);
    if !path.exists() || !path.is_file() {
        return Err(RArchiverError::NotFound(file_path.to_string()));
    }

    let file = File::open(path)?;
    let file_size_bytes = file.metadata()?.len();
    let mut reader = BufReader::with_capacity(CHUNK_SIZE, file);

    let mut crc32_hasher = Crc32Hasher::new();
    let mut md5_hasher = Md5::new();
    let mut sha256_hasher = Sha256::new();
    let mut blake3_hasher = blake3::Hasher::new();

    let mut buffer = vec![0u8; CHUNK_SIZE];
    loop {
        let read = reader.read(&mut buffer)?;
        if read == 0 {
            break;
        }
        let slice = &buffer[..read];
        crc32_hasher.update(slice);
        md5_hasher.update(slice);
        sha256_hasher.update(slice);
        blake3_hasher.update(slice);
    }

    Ok(FileHashReport {
        file_path: file_path.to_string(),
        file_size_bytes,
        crc32: format!("{:08x}", crc32_hasher.finalize()),
        md5: hex::encode(md5_hasher.finalize()),
        sha256: hex::encode(sha256_hasher.finalize()),
        blake3: blake3_hasher.finalize().to_hex().to_string(),
    })
}

/// Compara un hash esperado contra cualquiera de los digests calculados del archivo.
pub fn verify_hash_match(report: &FileHashReport, expected_hex: &str) -> bool {
    let cleaned = expected_hex.trim().to_lowercase();
    if cleaned.is_empty() {
        return false;
    }
    report.crc32 == cleaned
        || report.md5 == cleaned
        || report.sha256 == cleaned
        || report.blake3 == cleaned
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;
    use tempfile::NamedTempFile;

    #[test]
    fn calcula_hashes_conocidos_para_texto_simple() {
        let mut tmp = NamedTempFile::new().expect("tempfile");
        tmp.write_all(b"RArchiver").expect("write");
        let path = tmp.path().to_str().expect("utf8");

        let report = compute_file_hashes(path).expect("hashes");
        assert_eq!(report.file_size_bytes, 9);
        assert_eq!(report.crc32.len(), 8);
        assert_eq!(report.md5.len(), 32);
        assert_eq!(report.sha256.len(), 64);
        assert_eq!(report.blake3.len(), 64);
        assert!(verify_hash_match(&report, &report.sha256.to_uppercase()));
        assert!(!verify_hash_match(&report, "0000"));
    }

    #[test]
    fn falla_controladamente_si_archivo_no_existe() {
        assert!(compute_file_hashes("/ruta/que/no/existe/archivo.bin").is_err());
    }
}

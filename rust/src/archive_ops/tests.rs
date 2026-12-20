//! Pruebas unitarias del motor modular `archive_ops`.
//!
//! Verifican defensa anti Zip-Slip, compresión/extracción ZIP (AES-256), TAR.GZ,
//! 7Z selectivo/cifrado, vista previa binaria en memoria y detección de `.rar`.

use std::fs;
use std::path::Path;

use tempfile::tempdir;

use super::{
    compress_entries, extract_archive, inspect_archive, rar_ops, read_archive_entry_preview,
    safe_join_path,
};
use crate::error::RArchiverError;
use crate::models::{ArchiveFormat, CompressRequest};

#[test]
fn bloquea_rutas_inseguras_zip_slip() {
    let dest = Path::new("/tmp/salida");
    assert!(safe_join_path(dest, "../../etc/passwd").is_err());
    assert!(safe_join_path(dest, "/absoluta/archivo.txt").is_err());
    assert_eq!(
        safe_join_path(dest, "docs/archivo.txt").expect("segura"),
        dest.join("docs/archivo.txt")
    );
}

#[test]
fn comprime_inspecciona_y_extrae_zip_con_clave() {
    let dir = tempdir().expect("tempdir");
    let source = dir.path().join("notas.txt");
    fs::write(&source, b"Hola desde RArchiver en Rust!").expect("write");

    let zip_path = dir.path().join("paquete.zip");
    let out_dir = dir.path().join("extraido");

    let req = CompressRequest {
        source_paths: vec![source.to_string_lossy().to_string()],
        output_path: zip_path.to_string_lossy().to_string(),
        format: ArchiveFormat::Zip,
        compression_level: 6,
        password: Some("clave123".to_string()),
        task_id: None,
    };

    let report = compress_entries(&req).expect("comprimir zip");
    assert_eq!(report.processed_items, 1);

    let summary = inspect_archive(zip_path.to_str().expect("utf8"), None).expect("inspeccionar");
    assert!(summary.is_encrypted);
    assert_eq!(summary.total_entries, 1);

    extract_archive(
        zip_path.to_str().expect("utf8"),
        out_dir.to_str().expect("utf8"),
        Some("clave123".to_string()),
        None,
        false,
        None,
    )
    .expect("extraer");

    let extracted = fs::read_to_string(out_dir.join("notas.txt")).expect("leer extraido");
    assert_eq!(extracted, "Hola desde RArchiver en Rust!");

    // Sin overwrite debe fallar en lugar de sobrescribir silenciosamente.
    assert!(matches!(
        extract_archive(
            zip_path.to_str().expect("utf8"),
            out_dir.to_str().expect("utf8"),
            Some("clave123".to_string()),
            None,
            false,
            None,
        ),
        Err(RArchiverError::AlreadyExists(_))
    ));
}

#[test]
fn comprime_y_extrae_tar_gz() {
    let dir = tempdir().expect("tempdir");
    let source = dir.path().join("datos.json");
    fs::write(&source, br#"{"motor":"rust"}"#).expect("write");

    let tgz_path = dir.path().join("datos.tar.gz");
    let out_dir = dir.path().join("out_tgz");

    let req = CompressRequest {
        source_paths: vec![source.to_string_lossy().to_string()],
        output_path: tgz_path.to_string_lossy().to_string(),
        format: ArchiveFormat::TarGz,
        compression_level: 4,
        password: None,
        task_id: None,
    };
    compress_entries(&req).expect("comprimir tar.gz");

    let summary = inspect_archive(tgz_path.to_str().expect("utf8"), None).expect("inspeccionar");
    assert_eq!(summary.format, ArchiveFormat::TarGz);
    assert_eq!(summary.total_entries, 1);

    extract_archive(
        tgz_path.to_str().expect("utf8"),
        out_dir.to_str().expect("utf8"),
        None,
        None,
        false,
        None,
    )
    .expect("extraer tar.gz");
    assert!(out_dir.join("datos.json").exists());
}

#[test]
fn sevenz_multiorigen_detecta_cifrado_y_extrae_selectivamente() {
    let dir = tempdir().expect("tempdir");
    let file_a = dir.path().join("uno.txt");
    let file_b = dir.path().join("dos.txt");
    fs::write(&file_a, b"Contenido uno").expect("write a");
    fs::write(&file_b, b"Contenido dos").expect("write b");

    let plain_path = dir.path().join("plano.7z");
    let enc_path = dir.path().join("cifrado.7z");
    let out_dir = dir.path().join("out_7z");

    compress_entries(&CompressRequest {
        source_paths: vec![
            file_a.to_string_lossy().to_string(),
            file_b.to_string_lossy().to_string(),
        ],
        output_path: plain_path.to_string_lossy().to_string(),
        format: ArchiveFormat::SevenZ,
        compression_level: 5,
        password: None,
        task_id: None,
    })
    .expect("comprimir 7z plano");

    let plain_summary =
        inspect_archive(plain_path.to_str().expect("utf8"), None).expect("inspeccionar 7z plano");
    assert!(!plain_summary.is_encrypted);
    assert_eq!(plain_summary.total_entries, 2);

    let report = extract_archive(
        plain_path.to_str().expect("utf8"),
        out_dir.to_str().expect("utf8"),
        None,
        Some(vec!["uno.txt".to_string()]),
        false,
        None,
    )
    .expect("extraer selectivo 7z");
    assert_eq!(report.processed_items, 1);
    assert_eq!(report.skipped_items, 1);
    assert!(out_dir.join("uno.txt").exists());
    assert!(!out_dir.join("dos.txt").exists());

    compress_entries(&CompressRequest {
        source_paths: vec![file_a.to_string_lossy().to_string()],
        output_path: enc_path.to_string_lossy().to_string(),
        format: ArchiveFormat::SevenZ,
        compression_level: 3,
        password: Some("clave7z".to_string()),
        task_id: None,
    })
    .expect("comprimir 7z cifrado");

    let enc_summary = inspect_archive(
        enc_path.to_str().expect("utf8"),
        Some("clave7z".to_string()),
    )
    .expect("inspeccionar 7z cifrado");
    assert!(enc_summary.is_encrypted);
}

#[test]
fn previsualiza_binario_dentro_de_zip() {
    let dir = tempdir().expect("tempdir");
    let img = dir.path().join("icono.png");
    let payload = vec![0x89u8, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];
    fs::write(&img, &payload).expect("write png");

    let zip_path = dir.path().join("media.zip");
    compress_entries(&CompressRequest {
        source_paths: vec![img.to_string_lossy().to_string()],
        output_path: zip_path.to_string_lossy().to_string(),
        format: ArchiveFormat::Zip,
        compression_level: 3,
        password: None,
        task_id: None,
    })
    .expect("compress");

    let (bytes, total, truncated) =
        read_archive_entry_preview(zip_path.to_str().expect("utf8"), "icono.png", None, 4096)
            .expect("preview");
    assert!(!truncated);
    assert_eq!(total, payload.len() as u64);
    assert_eq!(bytes, payload);
}

#[test]
fn detecta_rar_y_devuelve_error_explicito_sin_fallback_falso() {
    assert!(rar_ops::is_rar_path("/sdcard/juego.rar"));
    assert!(rar_ops::is_rar_path("/sdcard/COPIA.RAR"));
    assert!(!rar_ops::is_rar_path("/sdcard/copia.zip"));

    let dir = tempdir().expect("tempdir");
    let fake_rar = dir.path().join("prueba.rar");
    fs::write(&fake_rar, b"Rar!").expect("write");

    let err = inspect_archive(fake_rar.to_str().expect("utf8"), None).unwrap_err();
    assert!(matches!(err, RArchiverError::UnsupportedFormat(_)));
    assert!(err.to_string().contains("rar_ops.rs"));
}

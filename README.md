# RArchiver

Gestor de archivos y archivador móvil para Android (`.apk`) con motor nativo en **Rust 1.100.1** e interfaz en **Flutter 3.50.3 + Dart 3.14.3**. Pensado para compilarse en la nube desde el teléfono usando GitHub Actions y distribuirse como APK directo (por ejemplo, en Uptodown).

> **Nota del entorno web:** En la vista web de este proyecto solo se muestra un `Hello World` mínimo tal como se solicitó; toda la aplicación móvil real está en `/rust` y `/mobile`.

## Stack y versiones

- **Rust estable:** `1.100.1` (`edition = "2024"`)
- **Flutter estable:** `3.50.3` (Dart `3.14.3`)
- **Puente FFI:** `flutter_rust_bridge` `2.13.0` + `cargo-ndk` `4.1.2`
- **Arquitecturas Android soportadas:** `armeabi-v7a` (32 bits móvil) y `arm64-v8a` (64 bits móvil) — sin arquitecturas de PC (`x86` / `x86_64`)
- **Gradle / AGP / Kotlin:** `gradlew 9.9.4` · `AGP 9.1.1` · `Kotlin 2.5.0`
- **Android mínimo / objetivo / compilación:** `minSdk 24` (Android 7.0) · `targetSdk 36` · `compileSdk 37` · `NDK 28.2.13676358`

## Estructura del proyecto

```text
/
├── src/App.tsx                        # Vista web mínima ("Hello World")
├── rust/                              # Núcleo nativo rarchiver_core (librarchiver_core.so)
│   ├── Cargo.toml                     # Dependencias con licencias permisivas
│   ├── rust-toolchain.toml            # Rust 1.100.1 + targets Android 32/64 bits
│   ├── flutter_rust_bridge.yaml       # Generador FFI v2.13.0
│   └── src/
│       ├── lib.rs                     # Punto de entrada y módulos
│       ├── error.rs                   # Errores tipados con thiserror
│       ├── models.rs                  # Structs y enums compartidos
│       ├── fs_ops.rs                  # Listar, copiar, mover, renombrar, borrar, buscar
│       ├── archive_ops.rs             # ZIP/7Z (AES-256), TAR, GZ, BZ2, XZ, ZST + anti Zip-Slip
│       ├── hash_ops.rs                # CRC32, MD5, SHA-256 y BLAKE3 en streaming
│       ├── storage_ops.rs             # Análisis paralelo con rayon
│       └── api/bridge.rs              # Funciones FFI expuestas a Dart
├── mobile/                            # App móvil Flutter + Android
│   ├── pubspec.yaml                   # Dependencias 100% permisivas
│   ├── android/                       # Manifest (MANAGE_EXTERNAL_STORAGE), Gradle, FileProvider
│   ├── lib/
│   │   ├── main.dart                  # Inicio del motor Rust + ProviderScope
│   │   ├── core/                      # Tema visual, enrutador, servicios y formateadores
│   │   ├── state/                     # Riverpod (explorador, tareas, ajustes)
│   │   ├── widgets/                   # Tarjetas, lista/cuadrícula, breadcrumbs y popups
│   │   └── screens/                   # 9 pantallas independientes
│   └── test/file_models_test.dart     # Pruebas unitarias en Dart
├── .github/workflows/build-apk.yml    # Compilación automática del .apk en la nube
└── THIRD_PARTY_LICENSES.md            # Auditoría de licencias (sin copyleft)
```

## Pantallas incluidas en RArchiver

1. **Explorar:** Multipestaña, barra de ruta táctil, búsqueda recursiva, ordenamiento, archivos ocultos, selección múltiple, portapapeles de copiar/mover y solicitud de permisos Android 11+.
2. **Espacio:** Escaneo paralelo en Rust con barra segmentada por categorías y archivos más pesados.
3. **Favoritos:** Accesos rápidos del teléfono y carpetas ancladas por el usuario.
4. **Tareas:** Cola reactiva con estado, progreso y duración en milisegundos.
5. **Visor de comprimidos:** Inspección sin extraer, relación de ahorro, contraseña AES-256/7Z y extracción selectiva.
6. **Crear archivo comprimido:** Elección de formato (`ZIP`, `7Z`, `TAR`, `TAR.GZ`, `TAR.BZ2`, `TAR.XZ`, `TAR.ZST`), nivel 0–9 y cifrado opcional.
7. **Verificar integridad:** Cálculo en una sola lectura de `CRC32`, `MD5`, `SHA-256` y `BLAKE3` con comparador.
8. **Ajustes:** Tema oscuro/claro/sistema, opciones del explorador, compresión predeterminada, permisos e información del motor Rust.

## Cómo obtener tu `.apk` desde el teléfono (sin PC)

1. Sube este proyecto a un repositorio en GitHub.
2. Abre la pestaña **Actions** desde el navegador de tu teléfono.
3. Selecciona **Build RArchiver Debug APKs** y pulsa **Run workflow** (también se ejecuta automáticamente al hacer push).
4. El pipeline descarga todo el proyecto, usa caché de Rust/Cargo/Flutter/Pub/Gradle, ejecuta `cargo fetch`, genera el puente FFI, corre `cargo check`, `cargo test`, `cargo clean`, compila `librarchiver_core.so` en **Debug** solo para ARM 32/64 bits y ejecuta `flutter test`.
5. Al terminar, entra a la ejecución y descarga el artefacto **RArchiver-Debug-APKs**, que contiene exactamente 2 APKs: `RArchiver-arm64-v8a-debug.apk` (64 bits) y `RArchiver-armeabi-v7a-debug.apk` (32 bits).
6. Antes de publicar en Uptodown o tiendas externas, cambia a compilación release con tu propio keystore de firma.

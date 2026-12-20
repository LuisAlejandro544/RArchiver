# AI_CONTEXT — Contexto Técnico Compacto

Documento de referencia rápida para que cualquier sesión de IA entienda el estado real de **RArchiver** sin leer todo el repositorio.

## Identidad del proyecto

- **Nombre:** RArchiver (`com.rarchiver.app`)
- **Tipo:** App Android nativa (APK directo / Uptodown) construida con **Rust + Flutter**.
- **Propietario / entorno:** El usuario trabaja desde un **teléfono móvil (sin PC)**; todo build y test nativo ocurre en **GitHub Actions**.
- **Carpeta web raíz (`src/`):** Placeholder `Hello World` intencional. La app real vive en `/rust` y `/mobile`.

## Versiones y toolchain verificadas

- **Rust:** `1.100.1` (`edition = "2024"`, targets `aarch64-linux-android`, `armv7-linux-androideabi`).
- **Flutter / Dart:** `3.50.3` / `3.14.3` (soporta wildcard `_` y sintaxis moderna).
- **FFI:** `flutter_rust_bridge = "=2.13.0"`, `cargo-ndk 4.1.2`, `ffigen: ^23.0.0`.
- **Android:** `minSdk = 24`, `targetSdk = 36`, `compileSdk = 37`, `ndkVersion = "28.2.13676358"`, `gradle 9.9.4`, `AGP 9.1.1`, `Kotlin 2.5.0`, `useLegacyPackaging = false`.
- **Modo de compilación CI:** **Release optimizado** en ambos lados (`cargo ndk ... build --release --features frb_generated` + `flutter build apk --release --split-per-abi --target-platform=android-arm,android-arm64`).
- **Artefactos CI:** exactamente 2 APKs en `RArchiver-Release-APKs`:
  - `RArchiver-arm64-v8a-release.apk`
  - `RArchiver-armeabi-v7a-release.apk`
- **Firma actual:** `release` usa `signingConfigs.getByName("debug")` temporalmente para instalación directa sin keystore.

## Mapeo FFI clave (`flutter_rust_bridge` 2.13.0)

- `u64` en Rust → `BigInt` en Dart (usar `BigInt.from(x)` al enviar y `.toInt()` al formatear).
- `u32` en Rust → `int` en Dart.
- `Result<Vec<u8>, String>` en Rust → `Future<Uint8List>` en Dart (usado en `api_read_archive_binary_preview`).
- `snake_case` en `rust/src/api/bridge.rs` → `camelCase` en `bridge.dart` (ej. `api_create_file`, `api_read_archive_binary_preview`).
- Convención: las funciones pesadas en `bridge.rs` devuelven `Result<T, String>` y corren en el thread pool de FRB (no bloquear el hilo UI).

## Detalles de APIs de crates verificados

- **`zip = "9.0"`:** `entry.name()` devuelve `Result`, usar `entry.name()?`. Soporta `with_aes_encryption(AesMode::Aes256, pwd)` y `by_index_decrypt`.
- **`sevenz-rust2 = "0.27.0"`:**
  - `Archive::is_file_encrypted(index)` para detección real de cifrado.
  - `ArchiveReader::new(file, pwd)` + `for_each_entries(|entry, data_reader| ...)`.
  - `ArchiveWriter::create` + `set_content_methods` (`encoder_options::AesEncoderOptions`, `Lzma2Options::from_level`) + `push_archive_entry(entry, Option<File>)`.
  - Usar `R: Read + ?Sized` en helpers como `read_limited` porque `data_reader` puede ser `&mut dyn Read`.
  - Mapear errores de contraseña mediante inspección de string (`map_sevenz_error`) en vez de destructurar variantes frágiles.
- **`audioplayers = "^6.8.1"` (Dart/Android, MIT):** `AudioPlayer`, `DeviceFileSource`, `ReleaseMode.stop`/`loop`, `setPlaybackRate`; requiere Dart `>=3.6.0`, Flutter `>=3.27.0` y Android `minSdk >=16` (compatible con `minSdk = 24`).
- **`.rar` (`rars = "0.13.4"`, Apache-2.0) — NO integrado aún:** investigado como crate pura en Rust, pero no se añadió a `Cargo.toml` porque no hay `cargo` en este entorno y las búsquedas resumidas no permiten verificar firmas exactas de `rars::Builder` / metadatos sin riesgo de romper GitHub Actions.
- **Global allocator (`metrics_ops.rs`):** `TrackingAllocator` envuelve `std::alloc::System` con `AtomicUsize` (`Relaxed`), sin asignaciones ni panics internos; compatible con 32 y 64 bits.

## Decisiones de arquitectura y estabilidad recientes

- **Fix `_dependents.isEmpty`:** `rootNavigatorKey` explícito, `parentNavigatorKey: rootNavigatorKey` en rutas full-screen (`/archive`, `/compress`, `/hash`, `/settings`, `/text-viewer`, `/image-viewer`, `/audio-viewer`), `StatefulShellRoute.indexedStack` en `HomeShell`, `PopScope` solo en `HomeShell`, `useRootNavigator: true` en diálogos/sheets, `TextEditingController` liberado en `State.dispose()` (`_TextInputDialog`), y guarda `if (!ref.mounted) return;` tras `await` en providers.
- **Seguridad de E/S y conflictos:** `create_file` valida nombres (`validate_entry_name`) y usa `create_new(true)`. `move_entries` solo cae a copia+borrado en `ErrorKind::CrossesDevices`. `copyEntries`, `moveEntries` y `extractArchive` usan `overwrite = false` por defecto y disparan `showOverwriteConfirmDialog` ante `AlreadyExists`. `archive_ops.rs` propaga errores de `WalkDir`, limpia archivos parciales ante fallo y clasifica errores reales de contraseña ZIP (`map_zip_decrypt_error`). `archiveBaseName` evita nombres erróneos al extraer `.tar.*`.
- **Fix race condition y fuga de caché en `ACTION_VIEW`:** `MainActivity.kt` copia `content://` de forma atómica (`.tmp` → rename) en hilo secundario, coordina con `flutterReady` y ejecuta `cleanupIncomingCache` (borra `.tmp` >10 min, archivos >24 h, tope 10 archivos / 256 MB).
- **Visores multimedia nativos:** `image_viewer_screen.dart` (`cacheWidth: 2048`, zoom/rotación/hermanas y preview en memoria hasta 12 MB) y `audio_viewer_screen.dart` (`audioplayers`, limpieza de carpeta temporal `rarchiver_audio_preview/` en `dispose()`).
- **Overlay sin `SYSTEM_ALERT_WINDOW`:** `DebugMonitorOverlay` vive dentro del `Stack` de `MaterialApp.router.builder`. Por no tener `Overlay` ancestro allí, usar `Semantics` en lugar de `Tooltip` para evitar `No Overlay widget found`.
- **Rendimiento de explorador:** `list_directory` llama a `build_file_entry_with_count(&path, false)` para evitar `fs::read_dir` eager por cada subcarpeta.
- **Estilo visual actual:** obsidiana/grafito (`#0A0C10`, `#11151D`, `#171C26`, borde `#232B39`) con acento cobre Rust (`#EA580C` / `#FF8347`), filas planas sin dobles bordes con separadores finos, pestañas compactas sin checkmark, FAB compacto (`+`), `formatItemCount` para pluralización en español.

## Limitación del entorno de desarrollo en la nube

- Los contenedores de edición web normalmente **no** tienen instalados `rustc`/`cargo` ni `flutter`/`dart`.
- **Nunca afirmar** que se ejecutaron `cargo test` o `flutter test` si no se corrieron realmente; indicar con honestidad que la validación nativa final se ejecuta en GitHub Actions.

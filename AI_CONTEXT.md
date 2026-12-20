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
- **`audioplayers = "^6.8.1"` (Dart/Android, MIT):** `AudioPlayer`, `DeviceFileSource`, `ReleaseMode.stop`/`loop`, `setPlaybackRate`; compatible con `minSdk = 24`.
- **`video_player = "^2.14.1"` (Dart/Android, BSD-3-Clause):** `VideoPlayerController.file`, `setLooping`, `setVolume`, `setPlaybackSpeed`; compatible con `minSdk = 24`.
- **`flutter_markdown_plus = "^1.1.0"` (Dart, BSD-3-Clause):** sucesor comunitario de `flutter_markdown`; `Markdown`, `MarkdownStyleSheet`, `selectable: true`.
- **`unrar-rs = "0.14.1"` (puro Rust, Apache-2.0 + RARLAB UnRAR, solo descompresión):** integrado en `rust/src/archive_ops/rar_ops.rs` evitando compilación C++ (`unrar_sys`) en Android NDK 28. Solo lectura, listado, vista previa acotada (`LimitedPreviewWriter`) y extracción secuencial (`ProgressWriter` + `safe_join_path`). `ArchiveFormat::Rar` se rechaza explícitamente en `compress_entries` y se excluye de la UI mediante `compressibleArchiveFormats`. **Pendiente de validar firmas literales con `cargo` en GitHub Actions.**
- **Global allocator (`metrics_ops.rs`):** `TrackingAllocator` envuelve `std::alloc::System` con `AtomicUsize` (`Relaxed`), sin asignaciones ni panics internos; compatible con 32 y 64 bits.

## Decisiones de arquitectura y estabilidad recientes

- **Progreso real y cancelación cooperativa (`progress_ops.rs`):** registro con `Mutex<TaskSnapshot>` + `AtomicBool` (seguro en 32 bits `armeabi-v7a` sin depender de `AtomicU64`). Usa `copy_with_progress` (buffer 64 KB) y `ProgressReader` (devuelve `io::ErrorKind::Other` al cancelar para evitar reintentos de `io::copy`). Conectado a `compress_entries`, `extract_archive`, `copy_entries`, `move_entries` y `delete_entries`. Expuesto vía `api_get_task_progress` y `api_cancel_task`, consultado cada 250 ms por `TasksNotifier`.
- **Visores nativos e inspector APK:** `video_viewer_screen.dart` (`video_player` + limpieza de `rarchiver_video_preview/` en `dispose()`), `markdown_viewer_screen.dart` (`flutter_markdown_plus` + TOC + salto al editor de texto) y `apk_inspector_screen.dart` (canal Kotlin `ApkInspectorChannel.kt` usando `PackageManager.getPackageArchiveInfo` en hilo secundario con ramas API 24–32 / 33+, combinado con `inspectArchive` de Rust para ABIs, DEX y firma). En `explorer_screen.dart`, `isApkFileName` se evalúa **antes** que `isArchiveFileName`.
- **Animaciones del cangrejo y ajuste de splash:** `crab_painter_shared.dart` centraliza el dibujo de la mascota, polvo y chispas reutilizado por:
  - `crab_folder_splash.dart` (`CrabFolderSplash`, ~3.05 s, omitible al tocar, montado en `MaterialApp.router.builder` sin `Tooltip`). Desactivable desde **Ajustes → Apariencia → Animación de entrada** (`showSplashAnimation` en `settings_provider.dart`, clave `show_splash_animation` precargada en `main.dart` antes de `runApp` para evitar parpadeos).
  - `crab_magnifier_loader.dart` (`CrabMagnifierLoader`, bucle ~2.6 s con lupa de cristal escaneando chips de archivo) en `storage_screen.dart` dentro de `AnimatedSwitcher`.
  - `crab_zipper_compress.dart` (`CrabZipperCompressOverlay`, bucle ~2.8 s con archivo de borde cosido y cremallera que el cangrejo llena y cierra) en `compress_screen.dart` con progreso real, velocidad y botón **Abortar** (bloqueando el pop accidental vía `PopScope` mientras comprime).
- **Errores claros de carpetas:** `rust/src/error.rs` agrega `AccessDenied` y `CorruptedDirectory`; `fs_ops::list_directory` usa `symlink_metadata()` (en vez de `exists()`, que ocultaba `EACCES`/`EIO`), clasifica códigos POSIX (`1`, `13`, `5`, `20`, `40`, `74`, `116`, `117`), symlinks rotos y errores de `read_dir`. Flutter (`file_models.dart`, `explorer_provider.dart`, `ExplorerErrorView`) limpia entradas viejas al fallar y muestra **Acceso denegado** o **Carpeta corrupta o ilegible** con botones *Subir* / *Reintentar*.
- **Documentación integrada de librerías y licencias (`/licenses`):** `dependency_licenses.dart` centraliza las 38 dependencias directas (21 Rust incl. `unrar-rs` y `tempfile` dev + 17 Flutter incl. `flutter_lints` y `ffigen` dev) con propósitos en español y textos legales completos (incluyendo el aviso oficial RARLAB UnRAR). `licenses_screen.dart` ofrece buscador, filtros por ecosistema, tarjeta legal destacada, hoja inferior con copia (`useRootNavigator: true`) y enlace a `showLicensePage` para avisos transitivos del SDK.
- **Modularización sin cambios visuales ni FFI:** `archive_ops.rs` → `rust/src/archive_ops/` (`mod.rs`, `common.rs`, `zip_ops.rs`, `sevenz_ops.rs`, `tar_ops.rs`, `rar_ops.rs`, `tests.rs`); `explorer_screen.dart` → `explorer/`; `text_viewer_screen.dart` → `text_viewer/`; `markdown_viewer_screen.dart` → `markdown_viewer/`; `audio_viewer_screen.dart` → `audio_viewer/`; `video_viewer_screen.dart` → `video_viewer/`; `apk_inspector_screen.dart` → `apk_inspector/`. Pruebas actuales: **26 tests Rust** y **23 tests Dart**.
- **Fix `_dependents.isEmpty`:** `rootNavigatorKey` explícito, `parentNavigatorKey: rootNavigatorKey` en rutas full-screen (`/archive`, `/compress`, `/hash`, `/settings`, `/licenses`, `/text-viewer`, `/markdown-viewer`, `/image-viewer`, `/audio-viewer`, `/video-viewer`, `/apk-inspector`), `StatefulShellRoute.indexedStack` en `HomeShell`, `PopScope` solo en `HomeShell`, `useRootNavigator: true` en diálogos/sheets, `TextEditingController` liberado en `State.dispose()` (`_TextInputDialog`), y guarda `if (!ref.mounted) return;` tras `await` en providers.
- **Seguridad de E/S y conflictos:** `create_file` valida nombres (`validate_entry_name`) y usa `create_new(true)`. `move_entries` solo cae a copia+borrado en `ErrorKind::CrossesDevices`. `copyEntries`, `moveEntries` y `extractArchive` usan `overwrite = false` por defecto y disparan `showOverwriteConfirmDialog` ante `AlreadyExists`. `archive_ops/` propaga errores de `WalkDir`, limpia archivos parciales ante fallo/cancelación y clasifica errores reales de contraseña ZIP (`map_zip_decrypt_error`). `archiveBaseName` evita nombres erróneos al extraer `.tar.*`.
- **Fix race condition y fuga de caché en `ACTION_VIEW`:** `MainActivity.kt` copia `content://` de forma atómica (`.tmp` → rename) en hilo secundario, coordina con `flutterReady` y ejecuta `cleanupIncomingCache` (borra `.tmp` >10 min, archivos >24 h, tope 10 archivos / 256 MB).
- **Overlay sin `SYSTEM_ALERT_WINDOW`:** `DebugMonitorOverlay` y `CrabFolderSplash` viven dentro del `Stack` de `MaterialApp.router.builder`. Por no tener `Overlay` ancestro allí, usar `Semantics` en lugar de `Tooltip` para evitar `No Overlay widget found`.
- **Rendimiento de explorador:** `list_directory` llama a `build_file_entry_with_count(&path, false)` para evitar `fs::read_dir` eager por cada subcarpeta.
- **Estilo visual actual:** obsidiana/grafito (`#0A0C10`, `#11151D`, `#171C26`, borde `#232B39`) con acento cobre Rust (`#EA580C` / `#FF8347`), filas planas sin dobles bordes con separadores finos, pestañas compactas sin checkmark, FAB compacto (`+`), `formatItemCount` para pluralización en español.

## Limitación del entorno de desarrollo en la nube

- Los contenedores de edición web normalmente **no** tienen instalados `rustc`/`cargo` ni `flutter`/`dart`.
- **Nunca afirmar** que se ejecutaron `cargo test` o `flutter test` si no se corrieron realmente; indicar con honestidad que la validación nativa final se ejecuta en GitHub Actions.

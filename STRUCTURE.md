# STRUCTURE — Arquitectura y Mapa de Archivos

Referencia exacta de la organización del repositorio de **RArchiver**, responsabilidades por módulo y flujos principales entre **Flutter/Dart** y **Rust**.

## Árbol de archivos

```text
/
├── .github/workflows/
│   └── build-apk.yml                    # CI GitHub Actions: tests + codegen + 2 APKs Release (arm64/armv7)
├── rust/                                # Núcleo nativo rarchiver_core (cdylib + rlib)
│   ├── Cargo.toml                       # Crates permisivos, perfil release (opt-level 3, lto thin, strip)
│   ├── rust-toolchain.toml              # Rust 1.100.1 + targets aarch64/armv7 Android
│   ├── flutter_rust_bridge.yaml         # Configuración codegen FFI v2.13.0
│   └── src/
│       ├── lib.rs                       # Módulos públicos, #[global_allocator] y mod frb_generated
│       ├── error.rs                     # RArchiverError (thiserror) y alias RResult<T>
│       ├── models.rs                    # Structs/enums planos serde compartidos con Dart
│       ├── fs_ops.rs                    # list_directory, create_dir/create_file, rename/delete/copy/move/search
│       ├── archive_ops.rs               # ZIP/7Z (AES-256), TAR/GZ/BZ2/XZ/ZST, Zip-Slip, overwrite y vista previa
│       ├── text_ops.rs                  # Lectura paginada UTF-8, detección binaria, búsqueda y guardado atómico
│       ├── hash_ops.rs                  # CRC32, MD5, SHA-256 y BLAKE3 streaming en una sola lectura
│       ├── storage_ops.rs               # Escaneo paralelo por categorías con rayon
│       ├── metrics_ops.rs               # TrackingAllocator (atomics) + parsers /proc/meminfo y /proc/self/status
│       └── api/
│           ├── mod.rs                   # Exportación de la capa api
│           └── bridge.rs                # FFI público (incl. api_create_file y api_read_archive_binary_preview)
├── mobile/                              # Aplicación móvil Flutter + Android
│   ├── pubspec.yaml                     # Dependencias 100% permisivas (incl. audioplayers ^6.8.1 MIT)
│   ├── android/
│   │   └── app/
│   │       ├── build.gradle.kts         # compileSdk 37, targetSdk 36, minSdk 24, NDK 28, useLegacyPackaging=false
│   │       ├── proguard-rules.pro       # Reglas de preservación ProGuard/R8
│   │       └── src/main/
│   │           ├── AndroidManifest.xml  # MANAGE_EXTERNAL_STORAGE, FileProvider e intent-filters ACTION_VIEW
│   │           └── kotlin/com/rarchiver/app/
│   │               └── MainActivity.kt  # MethodChannel com.rarchiver.app/intents (copia atómica + limpieza caché)
│   ├── lib/
│   │   ├── main.dart                    # RustService.ensureInitialized(), ProviderScope, DebugMonitorOverlay
│   │   ├── core/
│   │   │   ├── models/
│   │   │   │   └── file_models.dart     # formatBytes, archiveBaseName, isImage/Audio/TextFileName, formatDuration
│   │   │   ├── router/
│   │   │   │   └── app_router.dart      # GoRouter con rootNavigatorKey y StatefulShellRoute.indexedStack
│   │   │   ├── services/
│   │   │   │   ├── incoming_intent_service.dart  # Escucha de archivos enviados desde otras apps
│   │   │   │   ├── permission_service.dart       # Permisos de almacenamiento Android 11+
│   │   │   │   ├── rust_service.dart             # Fachada Dart tipada sobre bridge.dart generado
│   │   │   │   └── storage_paths.dart            # Rutas base y accesos rápidos del teléfono
│   │   │   └── theme/
│   │   │       └── app_theme.dart       # Tema moderno obsidiana/grafito + acento cobre y modo claro
│   │   ├── state/
│   │   │   ├── explorer_provider.dart   # Pestañas, ruta actual, selección múltiple, portapapeles y búsqueda
│   │   │   ├── settings_provider.dart   # Preferencias persistentes (SharedPreferences) incl. showDebugMonitor
│   │   │   └── tasks_provider.dart      # Cola reactiva de tareas largas y duración en ms
│   │   ├── widgets/
│   │   │   ├── breadcrumb_bar.dart      # Barra de ruta táctil compacta
│   │   │   ├── confirm_dialogs.dart     # Diálogos modales con useRootNavigator y dispose seguro
│   │   │   ├── debug_monitor_overlay.dart # Burbuja flotante arrastrable (FPS, Rust heap, RSS, RAM)
│   │   │   ├── file_tile.dart           # Fila plana FileListTile y tarjeta FileGridCard
│   │   │   ├── quick_action_sheet.dart  # Menú inferior de acciones por archivo/carpeta
│   │   │   └── storage_gauge_card.dart  # Indicador segmentado de uso de almacenamiento
│   │   └── screens/
│   │       ├── home_shell.dart          # Shell con NavigationBar y PopScope centralizado
│   │       ├── explorer_screen.dart     # Explorador principal multipestaña
│   │       ├── storage_screen.dart      # Analizador de espacio y archivos más pesados
│   │       ├── bookmarks_screen.dart    # Carpetas favoritas y accesos rápidos
│   │       ├── tasks_screen.dart        # Historial y estado de tareas
│   │       ├── archive_viewer_screen.dart # Inspector de comprimidos, contraseña y vista previa texto/imagen/audio
│   │       ├── compress_screen.dart     # Creación de archivos comprimidos (formatos, nivel, clave)
│   │       ├── text_viewer_screen.dart  # Visor/editor nativo de texto paginado y búsqueda streaming
│   │       ├── image_viewer_screen.dart # Visor nativo de imágenes (local o vista previa dentro de comprimido)
│   │       ├── audio_viewer_screen.dart # Reproductor nativo de audio con audioplayers (local o comprimido)
│   │       ├── hash_screen.dart         # Cálculo y comparación CRC32/MD5/SHA-256/BLAKE3
│   │       └── settings_screen.dart     # Ajustes generales, burbuja Debug e info del motor Rust
│   └── test/
│       └── file_models_test.dart        # Pruebas unitarias Dart (formatters, detección texto/imagen/audio, etc.)
├── src/                                 # Placeholder web mínimo ("Hello World")
├── README.md
├── ROADMAP.md
├── STRUCTURE.md
├── AI_CONTEXT.md
├── AGENTS.md
├── README_AI.md
└── THIRD_PARTY_LICENSES.md
```

## Código generado en CI (no versionado manualmente)

Durante `.github/workflows/build-apk.yml`, `flutter_rust_bridge_codegen generate` crea:

- `rust/src/frb_generated.rs` (activado con `--features frb_generated`)
- `mobile/lib/src/rust/**` (`frb_generated.dart`, `api/bridge.dart`, `models.dart`)
- `mobile/android/app/src/main/jniLibs/{arm64-v8a,armeabi-v7a}/librarchiver_core.so`

## Flujos arquitectónicos clave

1. **Llamada Flutter → Rust:**
   `Screen` / `Notifier` → `RustService` → `bridge.dart` (generado por FRB) → `rust/src/api/bridge.rs` (thread pool nativo, sin bloquear UI) → módulo `*_ops.rs` → `Result<T, String>`.
2. **Navegación sin fugas ni choques de estado:**
   `app_router.dart` separa `rootNavigatorKey` (rutas a pantalla completa: `/archive`, `/compress`, `/hash`, `/settings`, `/text-viewer`, `/image-viewer`, `/audio-viewer`) del `StatefulShellRoute.indexedStack` de `HomeShell` (4 pestañas principales). El botón atrás (`PopScope`) vive únicamente en `HomeShell`.
3. **Apertura de comprimidos externos (`ACTION_VIEW`) y limpieza de caché:**
   Android → `MainActivity.kt` (hilo secundario copia `content://` de forma atómica `.tmp` → rename a `cacheDir/incoming/`, sanitiza nombre, ejecuta `cleanupIncomingCache` por TTL/tamaño/cantidad y espera `flutterReady`) → `MethodChannel("com.rarchiver.app/intents")` → `IncomingIntentService` → `router.push('/archive', extra: path)`.
4. **Visor nativo de texto:**
   Archivo local: `TextViewerScreen` → `RustService.readTextChunk(offset, 128 KB)` → `text_ops::read_text_chunk` (alineación UTF-8 + heurística binaria).
   Dentro de comprimido: `ArchiveViewerScreen` → `TextViewerScreen(isArchivePreview)` → `archive_ops::read_archive_entry_preview` (hasta 256 KB sin extraer).
   Guardado seguro: `save_text_file` escribe en archivo temporal hermano → `sync_all()` → `fs::rename()`.
5. **Visor de imágenes y reproductor de audio:**
   Imágenes locales: `ImageViewerScreen` con `Image.file(cacheWidth: 2048)` y navegación entre hermanas. Imágenes dentro de comprimido: `RustService.readArchiveBinaryPreview` → `api_read_archive_binary_preview` (tope 12 MB sin extraer).
   Audio local: `AudioViewerScreen` (`audioplayers`, `DeviceFileSource`). Audio dentro de comprimido: `RustService.extractArchive(selectedEntries: [entryPath])` extrae solo esa pista a `rarchiver_audio_preview/<ts>/` y la elimina en `dispose()`.
6. **Burbuja de rendimiento (Debug):**
   `SettingsScreen` activa `showDebugMonitor` (`SharedPreferences`) → `main.dart` monta `DebugMonitorOverlay` dentro del `Stack` de `MaterialApp.router.builder` (sin `SYSTEM_ALERT_WINDOW`) → cada 1 s lee FPS (`SchedulerBinding.addTimingsCallback`), latencia FFI (`Stopwatch`) y `RustService.getRuntimeMetrics()` (`TrackingAllocator` + `/proc/meminfo` + `/proc/self/status`).

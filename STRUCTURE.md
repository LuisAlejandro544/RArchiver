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
│       ├── error.rs                     # RArchiverError (AccessDenied, CorruptedDirectory, Cancelled, etc.) y RResult<T>
│       ├── models.rs                    # Structs/enums planos serde (incl. TaskProgress y CompressRequest.task_id)
│       ├── progress_ops.rs              # Progreso real (bytes/velocidad/fase) y cancelación cooperativa (AtomicBool)
│       ├── fs_ops.rs                    # list_directory (clasifica permisos/corrupción), create/rename/delete/copy/move/search
│       ├── archive_ops/                 # Motor modular de archivos comprimidos
│       │   ├── mod.rs                   # Fachada pública y detección de formatos
│       │   ├── common.rs                # safe_join_path (anti Zip-Slip), filtros, read_limited y prescan_paths
│       │   ├── zip_ops.rs               # ZIP (deflate/stored y AES-256)
│       │   ├── sevenz_ops.rs            # 7Z (sevenz-rust2, LZMA2 y AES-256)
│       │   ├── tar_ops.rs               # TAR, TAR.GZ, TAR.BZ2, TAR.XZ y TAR.ZST
│       │   ├── rar_ops.rs               # RAR (puro Rust vía unrar-rs, solo inspección/extracción bajo licencia UnRAR)
│       │   └── tests.rs                 # Pruebas unitarias de compresión, extracción, Zip-Slip y .rar
│       ├── text_ops.rs                  # Lectura paginada UTF-8, detección binaria, búsqueda y guardado atómico
│       ├── hash_ops.rs                  # CRC32, MD5, SHA-256 y BLAKE3 streaming en una sola lectura
│       ├── storage_ops.rs               # Escaneo paralelo por categorías con rayon
│       ├── metrics_ops.rs               # TrackingAllocator (atomics) + parsers /proc/meminfo y /proc/self/status
│       └── api/
│           ├── mod.rs                   # Exportación de la capa api
│           └── bridge.rs                # FFI público (incl. api_get_task_progress y api_cancel_task)
├── mobile/                              # Aplicación móvil Flutter + Android
│   ├── pubspec.yaml                     # Dependencias 100% permisivas (audioplayers, video_player, flutter_markdown_plus)
│   ├── android/
│   │   └── app/
│   │       ├── build.gradle.kts         # compileSdk 37, targetSdk 36, minSdk 24, NDK 28, useLegacyPackaging=false
│   │       ├── proguard-rules.pro       # Reglas de preservación ProGuard/R8
│   │       └── src/main/
│   │           ├── AndroidManifest.xml  # MANAGE_EXTERNAL_STORAGE, FileProvider e intent-filters ACTION_VIEW (incl. .rar)
│   │           └── kotlin/com/rarchiver/app/
│   │               ├── MainActivity.kt         # MethodChannel com.rarchiver.app/intents y registro de canales
│   │               └── ApkInspectorChannel.kt  # MethodChannel com.rarchiver.app/apk_inspector (PackageManager async)
│   ├── lib/
│   │   ├── main.dart                    # RustService.ensureInitialized(), ProviderScope, DebugMonitorOverlay y CrabFolderSplash
│   │   ├── core/
│   │   │   ├── models/
│   │   │   │   ├── dependency_licenses.dart # Catálogo de dependencias Rust/Flutter y textos de licencia (incl. UnRAR)
│   │   │   │   └── file_models.dart     # formatBytes, compressibleArchiveFormats, formatTransferSpeed, formatEta, helpers APK/RAR
│   │   │   ├── router/
│   │   │   │   └── app_router.dart      # GoRouter con rootNavigatorKey y StatefulShellRoute.indexedStack
│   │   │   ├── services/
│   │   │   │   ├── apk_inspector_service.dart    # Cliente Dart del canal Kotlin de inspección APK
│   │   │   │   ├── incoming_intent_service.dart  # Escucha de archivos enviados desde otras apps
│   │   │   │   ├── permission_service.dart       # Permisos de almacenamiento Android 11+
│   │   │   │   ├── rust_service.dart             # Fachada Dart tipada sobre bridge.dart generado
│   │   │   │   └── storage_paths.dart            # Rutas base y accesos rápidos del teléfono
│   │   │   └── theme/
│   │   │       └── app_theme.dart       # Tema moderno obsidiana/grafito + acento cobre y modo claro
│   │   ├── state/
│   │   │   ├── explorer_provider.dart   # Pestañas, ruta actual, selección múltiple, portapapeles y búsqueda
│   │   │   ├── settings_provider.dart   # Preferencias persistentes (SharedPreferences) incl. showDebugMonitor
│   │   │   └── tasks_provider.dart      # Cola reactiva con polling 250ms de progreso real y cancelTask()
│   │   ├── widgets/
│   │   │   ├── breadcrumb_bar.dart      # Barra de ruta táctil compacta
│   │   │   ├── confirm_dialogs.dart     # Diálogos modales con useRootNavigator y dispose seguro
│   │   │   ├── crab_folder_splash.dart  # Animación inicial CustomPainter (cangrejo cobre entrando en carpeta)
│   │   │   ├── crab_magnifier_loader.dart # Animación de carga con cangrejo y lupa en Espacio y categorías
│   │   │   ├── crab_painter_shared.dart # Primitivas compartidas del cangrejo, polvo y chispas
│   │   │   ├── crab_zipper_compress.dart # Overlay animado con archivo con borde/cierre al comprimir
│   │   │   ├── debug_monitor_overlay.dart # Burbuja flotante arrastrable (FPS, Rust heap, RSS, RAM)
│   │   │   ├── file_tile.dart           # Fila plana FileListTile y tarjeta FileGridCard
│   │   │   ├── quick_action_sheet.dart  # Menú inferior de acciones (incl. Video, Markdown e Inspector APK)
│   │   │   └── storage_gauge_card.dart  # Indicador segmentado de uso de almacenamiento
│   │   ├── screens/
│   │   │   ├── home_shell.dart          # Shell con NavigationBar y PopScope centralizado
│   │   │   ├── explorer_screen.dart     # Explorador principal multipestaña
│   │   │   ├── explorer/                # Submódulos del explorador
│   │   │   │   ├── explorer_tabs_bar.dart # Barra compacta de pestañas
│   │   │   │   ├── explorer_banners.dart  # Permisos, búsqueda, portapapeles y ExplorerErrorView
│   │   │   │   └── explorer_sheets.dart   # Hojas modales de ordenamiento y menú '+'
│   │   │   ├── storage_screen.dart      # Analizador de espacio con CrabMagnifierLoader y archivos más pesados
│   │   │   ├── bookmarks_screen.dart    # Carpetas favoritas y accesos rápidos
│   │   │   ├── tasks_screen.dart        # Cola de tareas con barra %, KB/s o MB/s, ETA y botón Abortar
│   │   │   ├── archive_viewer_screen.dart # Inspector de comprimidos, contraseña y preview texto/md/img/audio/video
│   │   │   ├── compress_screen.dart     # Creación de archivos comprimidos con CrabZipperCompressOverlay en vivo
│   │   │   ├── text_viewer_screen.dart  # Visor/editor nativo de texto paginado y búsqueda streaming
│   │   │   ├── text_viewer/             # Submódulos del visor de texto
│   │   │   │   ├── text_viewer_args.dart     # Parámetros TextViewerArgs (re-exportado)
│   │   │   │   ├── text_viewer_panels.dart   # Búsqueda, banners, paginación, binario y ajustes
│   │   │   │   └── text_viewer_viewport.dart # Viewport virtualizado de líneas
│   │   │   ├── markdown_viewer_screen.dart # Visor nativo Markdown (flutter_markdown_plus)
│   │   │   ├── markdown_viewer/         # Submódulos del visor Markdown
│   │   │   │   ├── markdown_viewer_args.dart # Parámetros MarkdownViewerArgs (re-exportado)
│   │   │   │   └── markdown_toc_sheet.dart   # Parser de encabezados y sheet TOC
│   │   │   ├── image_viewer_screen.dart # Visor nativo de imágenes (local o vista previa dentro de comprimido)
│   │   │   ├── audio_viewer_screen.dart # Reproductor nativo de audio con audioplayers (local o comprimido)
│   │   │   ├── audio_viewer/            # Submódulos del reproductor de audio
│   │   │   │   ├── audio_viewer_args.dart    # Parámetros AudioViewerArgs (re-exportado)
│   │   │   │   ├── audio_artwork_card.dart   # Tarjeta visual de pista activa
│   │   │   │   ├── audio_controls_card.dart  # Slider, salto ±10 s, repetición y velocidad
│   │   │   │   └── audio_origin_card.dart    # Ruta o archivo comprimido de origen
│   │   │   ├── video_viewer_screen.dart # Reproductor nativo de video con video_player (local o comprimido)
│   │   │   ├── video_viewer/            # Submódulos del reproductor de video
│   │   │   │   ├── video_viewer_args.dart       # Parámetros VideoViewerArgs (re-exportado)
│   │   │   │   └── video_controls_overlay.dart  # Controles táctiles, velocidad, bucle y fullscreen
│   │   │   ├── apk_inspector_screen.dart # Inspector nativo de paquetes APK (Kotlin + Rust ZIP)
│   │   │   ├── apk_inspector/           # Submódulos del inspector APK
│   │   │   │   ├── apk_info_cards.dart          # Encabezado con icono, SDKs, DEX y ABIs
│   │   │   │   └── apk_permissions_section.dart # Lista desplegable de permisos declarados
│   │   │   ├── hash_screen.dart         # Cálculo y comparación CRC32/MD5/SHA-256/BLAKE3
│   │   │   ├── licenses_screen.dart     # Documentación interactiva de librerías, filtros y textos legales (incl. UnRAR)
│   │   │   └── settings_screen.dart     # Ajustes generales, burbuja Debug, info del motor Rust y acceso a /licenses
│   │   └── test/
│   │       └── file_models_test.dart    # Pruebas unitarias Dart (23 tests)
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
   `app_router.dart` separa `rootNavigatorKey` (rutas a pantalla completa: `/archive`, `/compress`, `/hash`, `/settings`, `/licenses`, `/text-viewer`, `/markdown-viewer`, `/image-viewer`, `/audio-viewer`, `/video-viewer`, `/apk-inspector`) del `StatefulShellRoute.indexedStack` de `HomeShell` (4 pestañas principales). El botón atrás (`PopScope`) vive únicamente en `HomeShell`.
3. **Apertura de comprimidos externos (`ACTION_VIEW`) y limpieza de caché:**
   Android → `MainActivity.kt` (hilo secundario copia `content://` de forma atómica `.tmp` → rename a `cacheDir/incoming/`, sanitiza nombre, ejecuta `cleanupIncomingCache` por TTL/tamaño/cantidad y espera `flutterReady`) → `MethodChannel("com.rarchiver.app/intents")` → `IncomingIntentService` → `router.push('/archive', extra: path)`.
4. **Progreso real y cancelación cooperativa en Cola de Tareas:**
   `CompressScreen`, `ArchiveViewerScreen` y `ExplorerNotifier` generan un `taskId` y lo envían a Rust (`progress_ops::begin_task`). Durante la operación, `copy_with_progress` / `ProgressReader` actualizan bytes, elemento actual y verifican `AtomicBool`. `TasksNotifier` consulta `api_get_task_progress` cada 250 ms y el botón **Abortar** invoca `api_cancel_task`.
5. **Visores nativos e inspector de APK:**
   - Texto / Markdown: `RustService.readTextChunk` o `readArchiveTextPreview`; Markdown se renderiza con `flutter_markdown_plus` + TOC.
   - Imágenes: `ImageViewerScreen` (`cacheWidth: 2048`) o `api_read_archive_binary_preview` (tope 12 MB sin extraer).
   - Audio / Video: `AudioViewerScreen` (`audioplayers`) y `VideoViewerScreen` (`video_player`), con extracción temporal autolimpiable en `dispose()`.
   - APK: `ApkInspectorScreen` combina `ApkInspectorChannel.kt` (`PackageManager.getPackageArchiveInfo` en hilo secundario) con `RustService.inspectArchive` (ABIs en `lib/*/`, DEX, firma básica).
6. **Animaciones del cangrejo, splash y burbuja de rendimiento (Debug):**
   `crab_painter_shared.dart` unifica la mascota. `main.dart` precarga `show_splash_animation` desde `SharedPreferences` antes de `runApp` para montar `CrabFolderSplash` solo si está activo en Ajustes (se retira al terminar o al tocar), junto con `DebugMonitorOverlay` dentro del `Stack` de `MaterialApp.router.builder` sin usar `Tooltip`. `StorageScreen` muestra `CrabMagnifierLoader` durante el escaneo y `CompressScreen` muestra `CrabZipperCompressOverlay` con progreso real y cancelación mientras comprime.

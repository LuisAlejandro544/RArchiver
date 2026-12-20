# ROADMAP — RArchiver

Hoja de ruta viva del proyecto, ordenada por impacto real para uso diario en teléfonos Android y distribución directa como APK (Uptodown).

## Completado (v0.1 base funcional)

- [x] Núcleo nativo `rarchiver_core` en Rust 1.100.1 (`cdylib` + `rlib`) para `arm64-v8a` y `armeabi-v7a`.
- [x] Puente FFI con `flutter_rust_bridge` `2.13.0` y generación automática en GitHub Actions.
- [x] Explorador multipestaña con `StatefulShellRoute.indexedStack`, búsqueda recursiva, portapapeles de copiar/mover, selección múltiple y apertura de comprimidos desde `ACTION_VIEW`.
- [x] Compresión y extracción: `ZIP` (AES-256), `7Z` (AES-256 + LZMA2 sin staging temporal), `TAR`, `TAR.GZ`, `TAR.BZ2`, `TAR.XZ`, `TAR.ZST` y defensa anti Zip-Slip.
- [x] Detección real de cifrado por archivo en `7Z` y extracción selectiva.
- [x] Optimización de `list_directory` (sin escaneo recursivo ansioso de subcarpetas).
- [x] Visor y editor nativo de texto en Rust con paginación UTF-8, detección de binarios, búsqueda streaming, vista previa dentro de comprimidos sin extraer y guardado atómico hasta 2 MB.
- [x] Verificación streaming de hashes (`CRC32`, `MD5`, `SHA-256`, `BLAKE3`) y analizador de almacenamiento paralelo con `rayon`.
- [x] Rediseño moderno obsidiana/grafito con acento cobre, filas planas, pestañas compactas y pluralización correcta.
- [x] Pipeline CI en modo **Release optimizado** generando exactamente 2 APKs ARM (64 y 32 bits).
- [x] **Burbuja de rendimiento (Debug)** activable en Ajustes con FPS reales, latencia FFI, memoria exacta de Rust (`TrackingAllocator`), RSS del proceso y RAM libre/total del teléfono.
- [x] Navegación automática a nueva carpeta recién creada y creación de archivos con cualquier extensión (`api_create_file`).
- [x] Confirmación de sobrescritura ante conflictos al copiar, mover o extraer (`overwrite = false` por defecto + `showOverwriteConfirmDialog`).
- [x] Correcciones de estabilidad: limpieza automática de `cacheDir/incoming/` en `MainActivity.kt`, nombres de carpeta correctos para `.tar.*` (`archiveBaseName`), propagación de errores en `WalkDir`, limpieza de archivos parciales y fallback `CrossesDevices` en `move_entries`.
- [x] **Visor nativo de imágenes (`image_viewer_screen.dart`):** zoom, rotación, navegación entre hermanas y vista previa directa dentro de comprimidos sin extraer (`api_read_archive_binary_preview`).
- [x] **Reproductor nativo de audio (`audio_viewer_screen.dart`):** reproducción local y desde comprimidos (con limpieza temporal automática) usando `audioplayers` (`^6.8.1`, licencia MIT).
- [x] **Errores claros de carpetas:** detección tipada en Rust (`AccessDenied` / `CorruptedDirectory` usando `symlink_metadata`, códigos POSIX y symlinks rotos) y vista dedicada en Flutter (**Acceso denegado** / **Carpeta corrupta o ilegible** con botones *Subir* y *Reintentar*).
- [x] **Refactorización modular:** división de `archive_ops.rs` en `rust/src/archive_ops/` (incluyendo `rar_ops.rs` preparado para `rars`), `explorer_screen.dart` en `explorer/`, `text_viewer_screen.dart` en `text_viewer/` y `audio_viewer_screen.dart` en `audio_viewer/` sin cambiar diseño ni firmas FFI.
- [x] **Progreso real y botón Abortar en Cola de Tareas:** módulo `rust/src/progress_ops.rs` conectado a compresión, extracción, copia, movimiento y borrado, con velocidad real (`KB/s`/`MB/s`), porcentaje, bytes procesados/totales, ETA, archivo actual y cancelación cooperativa.
- [x] **Visor nativo de videos (`video_viewer_screen.dart`):** reproducción local y desde comprimidos (extracción temporal autolimpiable) con `video_player` (`^2.14.1`, `BSD-3-Clause`).
- [x] **Visor nativo de Markdown (`markdown_viewer_screen.dart`):** renderizado en tema obsidiana/cobre con `flutter_markdown_plus` (`^1.1.0`, `BSD-3-Clause`), índice de encabezados (TOC), vista previa en comprimidos y salto al editor de texto.
- [x] **Inspector nativo de APK (`apk_inspector_screen.dart` + `ApkInspectorChannel.kt`):** metadatos Android reales (`PackageManager.getPackageArchiveInfo`), icono, `minSdk`/`targetSdk`, permisos, ABIs nativas, cantidad de DEX, firma básica e instalación/exploración ZIP.
- [x] **Animación splash (`CrabFolderSplash`):** escena `CustomPainter` de un cangrejo color cobre entrando en una carpeta al abrir la app (~3.05 s, omitible con un toque).
- [x] **Animaciones de escaneo y compresión + control en Ajustes:**
  - `crab_painter_shared.dart`: primitivas reutilizables del cangrejo, polvo y chispas.
  - `CrabMagnifierLoader` en `storage_screen.dart` (cangrejo con lupa buscando archivos, con transición `AnimatedSwitcher`).
  - `CrabZipperCompressOverlay` en `compress_screen.dart` (cangrejo llenando y cerrando un archivo con borde cosido y cremallera, con progreso real y botón **Abortar**).
  - Interruptor **Animación de entrada** en **Ajustes → Apariencia** (`show_splash_animation`, precargado antes de `runApp` para no parpadear).
- [x] **Pantalla de Librerías y licencias (`/licenses`):** accesible desde **Ajustes → Información legal y dependencias**, con buscador, filtros (*Todas / Rust / Flutter / RAR / Dev*), resumen, aviso destacado de **RARLAB UnRAR**, textos legales completos copiables y acceso a avisos transitivos del SDK.
- [x] **Descompresión `.rar` integrada en código (`archive_ops/rar_ops.rs`):** usa `unrar-rs = "0.14.1"` (puro Rust, Apache-2.0 + licencia oficial RARLAB UnRAR, **solo extracción**), con MIME types `ACTION_VIEW`, protección anti Zip-Slip, exclusión de compresión RAR (`compressibleArchiveFormats` + bloqueo en Rust) y pruebas unitarias actualizadas.

---

## Corto plazo (v0.2 — Estabilidad y experiencia diaria)

- [ ] **Firma de publicación (keystore propio):** configurar secretos de GitHub Actions (`KEYSTORE_BASE64`, alias y contraseñas) para firmar APKs listos para Uptodown sin usar la firma debug temporal.
- [ ] **Validar compilación de `unrar-rs` en GitHub Actions:** ejecutar el workflow `build-apk.yml` para verificar en `cargo` (no instalado en este entorno) las firmas exactas de `unrar-rs = "0.14.1"` y la extracción real en `arm64-v8a` y `armeabi-v7a`.
- [ ] **Progreso en analizador de espacio:** extender `progress_ops.rs` al escaneo paralelo de almacenamiento (`storage_ops.rs`).
- [ ] **Edición incremental y búsqueda mejorada en visor de texto:**
  - Salto directo por número de línea.
  - Resaltado de sintaxis ligero para `json`, `xml`, `yaml`, `toml`, `dart`, `rs`, `kt`, `log`.
  - Detección de codificaciones comunes además de UTF-8 (Latin-1 / Windows-1252) de solo lectura.
- [ ] **Opciones adicionales ante conflictos:** añadir *Omitir* y *Renombrar automáticamente* junto a la confirmación de sobrescritura actual.
- [ ] **Suite de herramientas Debug en Ajustes:**
  - Registro de logs internos persistente (errores recientes y tiempos FFI).
  - Inspector de caché temporal (`incoming/`, audio preview) con limpieza manual.
  - Benchmark rápido de E/S, compresión y hashes (sin `persist.sys.*`).
  - Simulador de errores de carpeta / vista de permisos Android (`MANAGE_EXTERNAL_STORAGE`).

---

## Mediano plazo (v0.3 — Archivo y productividad móvil)

- [ ] **Miniaturas cacheadas en explorador:** vistas previas asíncronas de imágenes y vídeos (con límite de caché en disco y memoria).
- [ ] **Pruebas de integridad de archivos comprimidos:** botón *Verificar archivo* en el visor de comprimidos (`CRC32` y lectura completa sin escribir en disco).
- [ ] **Archivos divididos (split archives):** creación y extracción de volúmenes `.zip.001` / `.7z.001`.
- [ ] **Búsqueda global con filtros:** filtrar por categoría, extensión, rango de tamaño o fecha de modificación.
- [ ] **Limpieza inteligente en pantalla Espacio:** detección de archivos duplicados por hash (`BLAKE3`) y carpetas vacías.
- [ ] **Hardening de tamaño APK:** probar `isMinifyEnabled = true` y `isShrinkResources = true` en `release` con reglas explícitas para preservar símbolos JNI de `flutter_rust_bridge`.

---

## Largo plazo (v0.4+ — Funciones avanzadas)

- [ ] **Visores nativos adicionales:** visor Hex/binario en Rust, inspector de bases de datos SQLite, visor de PDF y previsualizador de SVG/HTML seguro.
- [ ] **Acceso a carpetas protegidas de Android:** soporte guiado con SAF (Storage Access Framework) para ubicaciones restringidas donde `MANAGE_EXTERNAL_STORAGE` no alcance.
- [ ] **Pestaña de Apps instaladas:** respaldo de APKs instalados y consulta rápida de hashes/tamaño (sin violar políticas de marcas).
- [ ] **Atajos en Ajustes / accesos rápidos de Android:** abrir directamente *Descargas*, *Espacio* o *Comprimir*.
- [ ] **Internacionalización (`l10n`):** separar cadenas de español en archivos `.arb` para añadir inglés u otros idiomas.
- [ ] **Pruebas de integración automatizadas en CI:** smoke tests de widgets para las pantallas críticas (`ExplorerScreen`, `TextViewerScreen`, `ArchiveViewerScreen`).
- [ ] **Publicación con Releases automáticas en GitHub:** generar un *GitHub Release* etiquetado con ambos APKs Release y notas de cambios en español.

---

## Restricciones permanentes del roadmap

- No introducir dependencias con licencias copyleft (GPL/LGPL/AGPL).
- Mantener soporte completo para **`arm64-v8a` (64 bits)** y **`armeabi-v7a` (32 bits)**; sin `x86` / `x86_64`.
- Todo flujo de compilación y prueba debe ejecutarse desde GitHub Actions sin requerir PC local.
- No usar `persist.sys.*` ni nombres de marcas protegidas en archivos o identificadores.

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

---

## Corto plazo (v0.2 — Estabilidad y experiencia diaria)

- [ ] **Firma de publicación (keystore propio):** configurar secretos de GitHub Actions (`KEYSTORE_BASE64`, alias y contraseñas) para firmar APKs listos para Uptodown sin usar la firma debug temporal.
- [ ] **Soporte `.rar` (comprimir y extraer):** integrar la crate pura en Rust `rars` (`0.13.4`, `Apache-2.0`) una vez verificadas sus firmas exactas de API en código fuente y compilación real con `cargo` (CI/rama dedicada).
- [ ] **Progreso real en operaciones largas:** enviar eventos/streams desde Rust (`StreamSink` de FRB) para compresión, extracción, copia, borrado y escaneo de espacio, con botón de **cancelar**.
- [ ] **Edición incremental y búsqueda mejorada en visor de texto:**
  - Salto directo por número de línea.
  - Resaltado de sintaxis ligero para `json`, `xml`, `yaml`, `toml`, `dart`, `rs`, `kt`, `log`.
  - Detección de codificaciones comunes además de UTF-8 (Latin-1 / Windows-1252) de solo lectura.
- [ ] **Opciones adicionales ante conflictos:** añadir *Omitir* y *Renombrar automáticamente* junto a la confirmación de sobrescritura actual.
- [ ] **Registro de logs internos en Ajustes (Debug):** visor simple de errores recientes y resultados de operaciones para diagnosticar fallos desde el teléfono sin PC.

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

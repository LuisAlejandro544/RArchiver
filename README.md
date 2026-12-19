# RArchiver

Gestor de archivos, visor nativo de texto y archivador móvil para Android (`.apk`) con motor nativo en **Rust 1.100.1** e interfaz en **Flutter 3.50.3 + Dart 3.14.3**. Diseñado para compilarse en la nube desde el teléfono mediante GitHub Actions y distribuirse como APK directo (por ejemplo, en Uptodown).

> **Nota del entorno web:** La raíz web (`src/App.tsx`) es únicamente un placeholder mínimo; toda la aplicación real reside en `/rust` y `/mobile`.

## Stack y versiones

| Componente | Versión / Configuración |
| --- | --- |
| Rust (`rarchiver_core`) | `1.100.1` · `edition = "2024"` · `opt-level = 3`, `lto = "thin"`, `strip = "symbols"` |
| Flutter / Dart | Flutter `3.50.3` · Dart `3.14.3` |
| Puente FFI | `flutter_rust_bridge` `2.13.0` · `cargo-ndk` `4.1.2` · `ffigen` `^23.0.0` |
| Arquitecturas Android | `arm64-v8a` (64 bits) y `armeabi-v7a` (32 bits) — sin `x86` / `x86_64` |
| Android / Gradle | `minSdk 24` (Android 7.0) · `targetSdk 36` · `compileSdk 37` · `NDK 28.2.13676358` · `gradlew 9.9.4` |
| Licencias | 100% permisivas (MIT, Apache-2.0, BSD-3-Clause, CC0-1.0, Unlicense) — ver `THIRD_PARTY_LICENSES.md` |

## Características principales

- **Explorador multipestaña:** navegación con barra de ruta táctil, búsqueda recursiva en Rust, ordenamiento, archivos ocultos, selección múltiple, portapapeles de copiar/mover, vista lista/cuadrícula y apertura directa de archivos comprimidos enviados por otras apps (`ACTION_VIEW`).
- **Compresión y extracción:** `ZIP` (AES-256), `7Z` (AES-256 + LZMA2), `TAR`, `TAR.GZ`, `TAR.BZ2`, `TAR.XZ` y `TAR.ZST` con protección anti Zip-Slip, detección real de cifrado por entrada y extracción selectiva.
- **Visor y editor nativo de texto (Rust):** lectura paginada por ventanas UTF-8 (128 KB por página, sin agotar RAM en logs grandes), detección automática de binarios, búsqueda streaming con salto a la línea coincidente, vista previa dentro de `ZIP`/`7Z`/`TAR` sin extraer, ajustes de lectura (fuente, ajuste de línea, números de línea, monoespaciada) y edición segura con guardado atómico hasta 2 MB.
- **Integridad de archivos:** cálculo streaming de `CRC32`, `MD5`, `SHA-256` y `BLAKE3` en una sola pasada con comparador.
- **Análisis de almacenamiento:** escaneo paralelo con `rayon` agrupado por categorías y lista de archivos más pesados.
- **Burbuja de rendimiento (Debug):** activable en **Ajustes → Herramientas de desarrollo**, sin permisos `SYSTEM_ALERT_WINDOW`. Muestra en vivo FPS, tiempo por fotograma, latencia FFI Rust↔Flutter, heap activo/pico/bloques del motor Rust (`TrackingAllocator`), RAM total del proceso (RSS), hilos/núcleos CPU y RAM libre vs. total del teléfono (`/proc/meminfo`).

## Pantallas incluidas

1. **Explorar** (`explorer_screen.dart`)
2. **Espacio** (`storage_screen.dart`)
3. **Favoritos** (`bookmarks_screen.dart`)
4. **Tareas** (`tasks_screen.dart`)
5. **Visor de comprimidos** (`archive_viewer_screen.dart`)
6. **Crear archivo comprimido** (`compress_screen.dart`)
7. **Visor y editor de texto** (`text_viewer_screen.dart`)
8. **Verificar integridad** (`hash_screen.dart`)
9. **Ajustes** (`settings_screen.dart`)
10. **Contenedor de navegación** (`home_shell.dart` con `StatefulShellRoute.indexedStack`)

## Inicio rápido: cómo generar los 2 APKs Release (sin PC)

1. Sube el proyecto a un repositorio de GitHub.
2. Abre la pestaña **Actions** desde el navegador del teléfono.
3. Selecciona **Build RArchiver Release APKs** y pulsa **Run workflow** (también corre en `push` / `pull_request` a `main` o `master`).
4. El pipeline ejecuta:
   - `flutter pub get` y `cargo fetch`
   - `flutter_rust_bridge_codegen generate`
   - `cargo check --features frb_generated`, `cargo test --features frb_generated` y `cargo clean`
   - `cargo ndk -t armeabi-v7a -t arm64-v8a build --release --features frb_generated`
   - `flutter analyze --no-fatal-infos` y `flutter test`
   - `gradle wrapper --gradle-version 9.9.4 --distribution-type all`
   - `flutter build apk --release --split-per-abi --target-platform=android-arm,android-arm64`
5. Descarga el artefacto **`RArchiver-Release-APKs`** (vigencia 30 días), que contiene exactamente 2 APKs listos para instalar:
   - `RArchiver-arm64-v8a-release.apk` (64 bits móvil)
   - `RArchiver-armeabi-v7a-release.apk` (32 bits móvil)

> **Firma actual:** `release` usa temporalmente la firma debug en `mobile/android/app/build.gradle.kts` para que los APKs puedan instalarse directo en el teléfono. Antes de publicar una versión definitiva en Uptodown o tiendas externas, sustitúyela por tu propio keystore de firma.

## Pruebas unitarias (referencia para CI / entorno local)

```bash
# Núcleo Rust (evitando dejar residuos en target/)
cd rust
cargo check --features frb_generated
cargo test --features frb_generated
cargo clean

# Interfaz Flutter/Dart
cd ../mobile
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

## Documentación adicional

- [`STRUCTURE.md`](STRUCTURE.md) — Árbol completo de carpetas, responsabilidades y flujos de datos.
- [`ROADMAP.md`](ROADMAP.md) — Hoja de ruta priorizada por fases.
- [`AI_CONTEXT.md`](AI_CONTEXT.md) — Contexto técnico compacto para sesiones con IA.
- [`AGENTS.md`](AGENTS.md) — Reglas obligatorias para agentes y colaboradores automatizados.
- [`README_AI.md`](README_AI.md) — Guía rápida para trabajar con asistentes de IA sobre este repo.
- [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) — Inventario de licencias permisivas.

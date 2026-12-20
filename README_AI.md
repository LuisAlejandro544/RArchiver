# README_AI — Guía Rápida para Trabajar con IA en este Repositorio

Punto de entrada pensado para humanos (desde el móvil) y asistentes de IA al iniciar una nueva conversación sobre **RArchiver**.

## Orden de lectura recomendado para la IA

1. **[`AI_CONTEXT.md`](AI_CONTEXT.md)** — Versiones exactas, convenciones FFI, decisiones recientes y limitaciones del entorno.
2. **[`AGENTS.md`](AGENTS.md)** — Reglas obligatorias (licencias permisivas, ARM 32/64 bits, CI Release, no `persist.sys.*`, etc.).
3. **[`STRUCTURE.md`](STRUCTURE.md)** — Árbol de archivos y flujos reales (Flutter ↔ Rust ↔ Android).
4. **[`ROADMAP.md`](ROADMAP.md)** — Qué está hecho y qué sigue.
5. **Solo los archivos de código afectados** por la tarea actual (no escanear todo el repo innecesariamente).

## Mapa rápido por tipo de tarea

| Qué quieres pedir | Archivos principales que conviene citar |
| --- | --- |
| Nueva función en explorador o errores de carpeta | `rust/src/error.rs`, `rust/src/fs_ops.rs`, `rust/src/api/bridge.rs`, `mobile/lib/state/explorer_provider.dart`, `mobile/lib/screens/explorer_screen.dart`, `mobile/lib/screens/explorer/` |
| Compresión, extracción, cifrado o `.rar` | `rust/src/archive_ops/` (`mod.rs`, `common.rs`, `zip_ops.rs`, `sevenz_ops.rs`, `tar_ops.rs`, `rar_ops.rs`), `mobile/lib/screens/archive_viewer_screen.dart`, `mobile/lib/screens/compress_screen.dart` |
| Progreso real, velocidad y cancelación | `rust/src/progress_ops.rs`, `mobile/lib/state/tasks_provider.dart`, `mobile/lib/screens/tasks_screen.dart` |
| Visor o editor nativo de texto / Markdown | `rust/src/text_ops.rs`, `mobile/lib/screens/text_viewer_screen.dart`, `mobile/lib/screens/text_viewer/`, `mobile/lib/screens/markdown_viewer_screen.dart`, `mobile/lib/screens/markdown_viewer/` |
| Visores multimedia (imagen, audio y video) | `mobile/lib/screens/image_viewer_screen.dart`, `mobile/lib/screens/audio_viewer_screen.dart`, `mobile/lib/screens/audio_viewer/`, `mobile/lib/screens/video_viewer_screen.dart`, `mobile/lib/screens/video_viewer/` |
| Inspector nativo de APK | `mobile/android/app/src/main/kotlin/com/rarchiver/app/ApkInspectorChannel.kt`, `mobile/lib/core/services/apk_inspector_service.dart`, `mobile/lib/screens/apk_inspector_screen.dart`, `mobile/lib/screens/apk_inspector/` |
| Animaciones del cangrejo (splash, lupa y cierre) | `mobile/lib/widgets/crab_painter_shared.dart`, `mobile/lib/widgets/crab_folder_splash.dart`, `mobile/lib/widgets/crab_magnifier_loader.dart`, `mobile/lib/widgets/crab_zipper_compress.dart`, `mobile/lib/screens/storage_screen.dart`, `mobile/lib/screens/compress_screen.dart`, `mobile/lib/state/settings_provider.dart`, `mobile/lib/main.dart` |
| Hashes o análisis de espacio | `rust/src/hash_ops.rs`, `rust/src/storage_ops.rs`, `mobile/lib/screens/hash_screen.dart`, `mobile/lib/screens/storage_screen.dart` |
| Burbuja de rendimiento (Debug) o RAM | `rust/src/metrics_ops.rs`, `mobile/lib/widgets/debug_monitor_overlay.dart`, `mobile/lib/screens/settings_screen.dart`, `mobile/lib/state/settings_provider.dart` |
| Permisos o intents de Android (`ACTION_VIEW`) | `mobile/android/app/src/main/AndroidManifest.xml`, `mobile/android/app/src/main/kotlin/com/rarchiver/app/MainActivity.kt`, `mobile/lib/core/services/incoming_intent_service.dart` |
| Documentación de librerías y licencias | `THIRD_PARTY_LICENSES.md`, `mobile/lib/core/models/dependency_licenses.dart`, `mobile/lib/screens/licenses_screen.dart`, `mobile/lib/screens/settings_screen.dart`, `mobile/lib/core/router/app_router.dart` |
| Compilación en la nube (APKs) | `.github/workflows/build-apk.yml`, `mobile/android/app/build.gradle.kts`, `rust/Cargo.toml` |

## Checklist antes de cerrar cualquier cambio

- [ ] Si se tocó `rust/src/models.rs` o `rust/src/api/bridge.rs`, ¿se actualizó `mobile/lib/core/services/rust_service.dart` con tipos FRB correctos (`u64` → `BigInt`)?
- [ ] ¿Se respetó la compatibilidad con **32 bits (`armeabi-v7a`)** y **64 bits (`arm64-v8a`)**?
- [ ] ¿Todas las dependencias añadidas tienen licencia permisiva (sin GPL/LGPL/AGPL)?
- [ ] ¿Se añadieron o actualizaron tests unitarios en `rust/src/*_ops.rs` y/o `mobile/test/`?
- [ ] ¿Los diálogos y bottom sheets usan `useRootNavigator: true` y los `TextEditingController` se liberan en `State.dispose()`?
- [ ] ¿`.github/workflows/build-apk.yml` sigue generando los **2 APKs Release** (`arm64-v8a` y `armeabi-v7a`) y corriendo `cargo check + cargo test + cargo clean`?
- [ ] ¿La respuesta deja claro qué se pudo verificar en este entorno y qué se validará en GitHub Actions?

## Plantillas rápidas de prompt (útiles desde el teléfono)

- **Explorar sin romper nada:** *"Lee `AI_CONTEXT.md` y `<archivo>`. Propón un plan antes de editar. No hagas cambios todavía."*
- **Implementar módulo nuevo:** *"Siguiendo `AGENTS.md` y `STRUCTURE.md`, implementa `<funcionalidad>` en Rust + Flutter, con tests unitarios y sin dependencias copyleft."*
- **Depurar un crash:** *"Analiza este error paso a paso (hipótesis → causa raíz → fix mínimo). Ya intenté `<intento>`. No cambies el diseño."*
- **Revisar calidad antes de subir a GitHub:** *"Revisa los archivos modificados buscando bugs de 32 bits, fugas de estado en Flutter, errores de FFI o riesgos de seguridad."*

# AGENTS — Reglas para Agentes de Código en RArchiver

Instrucciones operativas obligatorias para cualquier agente o asistente de IA que edite este repositorio.

## 1. Principios de trabajo

- **Razonar antes de editar:** identifica qué archivos son estrictamente necesarios, qué herramientas vas a usar y qué impacto tendrá cada cambio. No leas archivos ajenos a la tarea.
- **No tomar atajos:** no pongas fallbacks ficticios ni reemplaces funcionalidad pedida en Rust por código improvisado en Dart/Kotlin.
- **No romper lo que funciona:** no cambies diseño visual, iconos ni lógica ajena a la petición explícita del usuario.
- **Desarrollo modular:** mantén la lógica separada en módulos claros (`rust/src/*_ops.rs`, `mobile/lib/core/`, `state/`, `widgets/`, `screens/`). Cada archivo debe explicar brevemente en su cabecera qué propósito cumple.
- **Interfaces multipantalla:** cuando una función justifique un apartado propio, crea una pantalla dedicada en `mobile/lib/screens/` y navega con `GoRouter` sobre `rootNavigatorKey`. Para acciones rápidas puntuales, usa popups/bottom sheets con `useRootNavigator: true`.
- **Estilo visual:** evitar minimalismo extremo; preservar la identidad cálida cobre Rust + paleta obsidiana/grafito y los colores por categoría.

## 2. Reglas técnicas obligatorias

- **Sin PC local:** el usuario trabaja exclusivamente desde un teléfono; todo build y prueba debe funcionar en `.github/workflows/build-apk.yml`.
- **Solo ARM 32 y 64 bits:** mantener compilación dividida en **`arm64-v8a`** (64 bits) y **`armeabi-v7a`** (32 bits). No añadir `x86` / `x86_64`. Verificar siempre casts `usize` ↔ `u64` para compatibilidad de 32 bits.
- **Distribución directa APK (Uptodown):** el target es instalación directa `.apk`, no Google Play. No subir `minSdk` (`24`) sin justificarlo claramente.
- **Workflow en Release optimizado:** mantener `cargo ndk ... build --release --features frb_generated` y `flutter build apk --release --split-per-abi --target-platform=android-arm,android-arm64`, generando exactamente 2 APKs: `RArchiver-arm64-v8a-release.apk` y `RArchiver-armeabi-v7a-release.apk`.
- **Licencias estrictamente permisivas:** prohibido recomendar o agregar librerías/crates con licencias copyleft o que obliguen a abrir código / dar créditos (`GPL`, `LGPL`, `AGPL`). Usar solo `MIT`, `Apache-2.0`, `BSD-3-Clause`, `CC0-1.0`, `Unlicense` o `0BSD`. Registrar cualquier dependencia nueva en `THIRD_PARTY_LICENSES.md`.
- **Priorizar dependencias reales y funcionales:** no reimplementar a mano formatos o criptografía compleja cuando exista una librería permisiva sólida y mantenida.
- **Seguridad y marcas:**
  - Nunca usar `persist.sys.*`.
  - Nunca nombrar archivos ni identificadores con marcas protegidas por derechos de autor.
  - Nunca hardcodear claves, tokens o keystores reales en el repo.
  - Mantener protección anti Zip-Slip (`safe_join_path`) en toda extracción.
  - Sanitizar nombres de archivo de intents externos (`content://`) en `MainActivity.kt`.
- **Hilos y concurrencia:** no bloquear el hilo principal UI. En Rust/FRB, operaciones de E/S o CPU van en funciones async del puente; en Kotlin usar ejecutores en segundo plano.

## 3. Reglas de verificación y control de errores

- **Rust:** ejecutar/mantener `cargo check --features frb_generated`, `cargo test --features frb_generated` y **`cargo clean`** (evitar conservar `target/` pesado).
- **Flutter/Dart:** ejecutar/mantener `flutter analyze --no-fatal-infos` y `flutter test`.
- **Sincronía FFI:** todo cambio en firmas o structs de `rust/src/api/bridge.rs` o `rust/src/models.rs` debe reflejarse exactamente en `mobile/lib/core/services/rust_service.dart` (recordando que `u64` → `BigInt`, `u32` → `int`, `snake_case` → `camelCase`).
- **`TrackingAllocator`:** nunca asignar memoria, imprimir logs ni hacer `panic!` dentro de los métodos de `GlobalAlloc` en `rust/src/metrics_ops.rs`.
- **Flutter UI:**
  - No usar `Tooltip` dentro de `MaterialApp.router.builder` (no hay `Overlay` ancestro allí); usar `Semantics`.
  - Liberar `TextEditingController` en `State.dispose()` cuando el widget vive dentro de un diálogo animado.
  - Verificar `if (!ref.mounted) return;` / `if (!mounted) return;` después de operaciones `await`.
- **`commit_message.txt`:** si existe ese archivo en el repositorio, mantener su contenido en español y **no** modificarlo a menos que el usuario lo pida explícitamente.

## 4. Comunicación y honestidad

- Responder de forma clara y concisa en **español**.
- Si el entorno donde corres no tiene `cargo` o `flutter` instalados, **indícalo explícitamente** y nunca digas que compilaste o corriste pruebas nativas si no ocurrió.
- Respetar cuando el usuario pida **"No hagas cambios"** (modo solo lectura).

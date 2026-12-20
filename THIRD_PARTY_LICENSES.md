# Auditoría de licencias de terceros

Todas las dependencias directas seleccionadas para **RArchiver** utilizan licencias permisivas (**MIT**, **Apache-2.0**, **BSD-3-Clause**, **CC0-1.0** o **Unlicense**). **No se incluye ninguna dependencia GPL, AGPL ni LGPL.**

## Núcleo nativo (`/rust/Cargo.toml`)

| Crate | Versión | Licencia |
| :--- | :--- | :--- |
| `flutter_rust_bridge` | `=2.13.0` | MIT |
| `zip` | `9.0` | MIT |
| `tar` | `0.4.46` | MIT OR Apache-2.0 |
| `flate2` | `1.1.11` | MIT OR Apache-2.0 |
| `bzip2` (`libbz2-rs-sys`) | `0.5.2` | MIT OR Apache-2.0 |
| `xz2` | `0.1.7` | MIT OR Apache-2.0 |
| `zstd` | `0.14.5` | BSD-3-Clause |
| `sevenz-rust2` | `0.27.0` | Apache-2.0 |
| `walkdir` | `2.5.0` | MIT OR Unlicense |
| `rayon` | `1.12.0` | MIT OR Apache-2.0 |
| `uuid` | `1.24.0` | MIT OR Apache-2.0 |
| `serde` | `1.0.230` | MIT OR Apache-2.0 |
| `anyhow` | `1.0.105` | MIT OR Apache-2.0 |
| `thiserror` | `2.0.21` | MIT OR Apache-2.0 |
| `crc32fast` | `1.5.6` | MIT OR Apache-2.0 |
| `md-5` | `0.11.0` | MIT OR Apache-2.0 |
| `sha2` | `0.11.3` | MIT OR Apache-2.0 |
| `blake3` | `1.8.7` | CC0-1.0 OR Apache-2.0 |
| `hex` | `0.4.3` | MIT OR Apache-2.0 |
| `tempfile` (dev) | `3` | MIT OR Apache-2.0 |

## Aplicación móvil (`/mobile/pubspec.yaml`)

| Paquete | Versión | Licencia |
| :--- | :--- | :--- |
| `flutter_rust_bridge` | `2.13.0` | MIT |
| `ffi` | `^2.1.3` | BSD-3-Clause |
| `flutter_riverpod` | `^3.5.0` | MIT |
| `go_router` | `^18.2.0` | BSD-3-Clause |
| `permission_handler` | `^13.1.1` | MIT |
| `path_provider` | `^2.1.5` | BSD-3-Clause |
| `open_filex` | `^5.0.0` | BSD-3-Clause |
| `share_plus` | `^13.1.0` | BSD-3-Clause |
| `audioplayers` | `^6.8.1` | MIT |
| `video_player` | `^2.14.1` | BSD-3-Clause |
| `flutter_markdown_plus` | `^1.1.0` | BSD-3-Clause |
| `device_info_plus` | `^13.3.0` | BSD-3-Clause |
| `shared_preferences` | `^2.5.6` | BSD-3-Clause |
| `path` | `^1.9.1` | BSD-3-Clause |
| `intl` | `^0.20.2` | BSD-3-Clause |
| `flutter_lints` (dev) | `^6.0.0` | BSD-3-Clause |
| `ffigen` (dev) | `^23.0.0` | BSD-3-Clause |

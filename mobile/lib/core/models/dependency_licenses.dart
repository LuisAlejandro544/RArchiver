/// Catálogo documental de librerías, dependencias y avisos de licencia de RArchiver.
///
/// Reúne todas las crates de `/rust/Cargo.toml` y los paquetes de
/// `/mobile/pubspec.yaml`, junto con sus versiones, propósito en la app y
/// textos de licencia completos (incluyendo el aviso oficial de RARLAB UnRAR
/// exigido para distribuir descompresión `.rar`).
library;

/// Ecosistema al que pertenece cada dependencia registrada.
enum DependencyEcosystem { rust, flutter, rar }

/// Identificador interno de cada texto legal de licencia incluido.
enum LicenseTextId { mit, apache2, bsd3, cc0, unlicense, unrar }

/// Metadatos y texto legal asociado a una dependencia directa del proyecto.
class DependencyLicense {
  const DependencyLicense({
    required this.name,
    required this.version,
    required this.ecosystem,
    required this.licenseLabel,
    required this.purpose,
    required this.licenseIds,
    this.isDev = false,
  });

  final String name;
  final String version;
  final DependencyEcosystem ecosystem;
  final String licenseLabel;
  final String purpose;
  final List<LicenseTextId> licenseIds;
  final bool isDev;
}

/// Título corto en español para cada texto de licencia.
String licenseTextTitle(LicenseTextId id) {
  return switch (id) {
    LicenseTextId.mit => 'Licencia MIT',
    LicenseTextId.apache2 => 'Licencia Apache 2.0',
    LicenseTextId.bsd3 => 'Licencia BSD 3-Clause',
    LicenseTextId.cc0 => 'CC0 1.0 Universal',
    LicenseTextId.unlicense => 'The Unlicense (Dominio público)',
    LicenseTextId.unrar => 'Aviso oficial RARLAB UnRAR',
  };
}

/// Texto completo de cada licencia usada en RArchiver.
String licenseFullText(LicenseTextId id) {
  return switch (id) {
    LicenseTextId.mit => _kMitText,
    LicenseTextId.apache2 => _kApache2Text,
    LicenseTextId.bsd3 => _kBsd3Text,
    LicenseTextId.cc0 => _kCc0Text,
    LicenseTextId.unlicense => _kUnlicenseText,
    LicenseTextId.unrar => _kUnrarText,
  };
}

/// Aviso oficial resumido mostrado en la cabecera legal para archivos `.rar`.
const String kRarLicenseSummary =
    'La descompresión de archivos .rar usa un motor puro en Rust derivado del '
    'código oficial UnRAR de RARLAB. Es gratuito, no obliga a abrir el código '
    'de RArchiver (no es GPL/LGPL/AGPL), prohíbe implementar compresión .rar '
    'y exige conservar este aviso legal en la aplicación.';

/// Todas las dependencias directas de Rust y Flutter declaradas en el proyecto.
const List<DependencyLicense> kProjectDependencies = [
  // ── Núcleo nativo Rust (/rust/Cargo.toml) ────────────────────────────────
  DependencyLicense(
    name: 'flutter_rust_bridge',
    version: '=2.13.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT',
    purpose: 'Puente FFI seguro y asíncrono entre el núcleo Rust y Flutter/Dart.',
    licenseIds: [LicenseTextId.mit],
  ),
  DependencyLicense(
    name: 'zip',
    version: '9.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT',
    purpose: 'Lectura, inspección, compresión y extracción ZIP/APK/JAR con AES-256.',
    licenseIds: [LicenseTextId.mit],
  ),
  DependencyLicense(
    name: 'sevenz-rust2',
    version: '0.27.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'Apache-2.0',
    purpose: 'Compresión y descompresión 7Z pura en Rust (LZMA2 y AES-256).',
    licenseIds: [LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'unrar-rs',
    version: '0.14.1',
    ecosystem: DependencyEcosystem.rar,
    licenseLabel: 'Apache-2.0 + UnRAR',
    purpose:
        'Solo lectura, listado y descompresión de archivos .rar (RAR4/RAR5, puro Rust, sin compresión RAR).',
    licenseIds: [LicenseTextId.unrar, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'tar',
    version: '0.4.46',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Empaquetado y extracción secuencial de contenedores TAR.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'flate2',
    version: '1.1.11',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Compresión y descompresión Gzip/Deflate para archivos TAR.GZ y TGZ.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'bzip2 (libbz2-rs-sys)',
    version: '0.5.2',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Compresión y descompresión Bzip2 pura en Rust para TAR.BZ2 y TBZ2.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'xz2',
    version: '0.1.7',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Compresión y descompresión LZMA/XZ para archivos TAR.XZ y TXZ (liblzma 0BSD).',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'zstd',
    version: '0.14.5',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Compresión y descompresión ultra rápida Zstandard para TAR.ZST y TZST.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'walkdir',
    version: '2.5.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Unlicense',
    purpose: 'Recorrido recursivo seguro de carpetas para búsqueda y análisis de espacio.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.unlicense],
  ),
  DependencyLicense(
    name: 'rayon',
    version: '1.12.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Paralelismo de datos ligero en CPU para operaciones intensivas de archivos.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'uuid',
    version: '1.24.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Generación de identificadores únicos v4 para tareas y archivos temporales.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'serde',
    version: '1.0.230',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Serialización y deserialización tipada de los modelos de datos.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'anyhow',
    version: '1.0.105',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Contexto y propagación ergonómica de errores internos en Rust.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'thiserror',
    version: '2.0.21',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Definición de errores tipados legibles enviados hacia la interfaz Flutter.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'crc32fast',
    version: '1.5.6',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Cálculo acelerado de sumas de verificación CRC32.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'md-5',
    version: '0.11.0',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Cálculo de hash MD5 en streaming para verificación de integridad.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'sha2',
    version: '0.11.3',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Cálculo de hash criptográfico SHA-256 en streaming.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'blake3',
    version: '1.8.7',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'CC0-1.0 OR Apache-2.0',
    purpose: 'Cálculo de hash moderno BLAKE3 de alto rendimiento.',
    licenseIds: [LicenseTextId.cc0, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'hex',
    version: '0.4.3',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Codificación hexadecimal legible de hashes y checksums.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
  ),
  DependencyLicense(
    name: 'tempfile',
    version: '3',
    ecosystem: DependencyEcosystem.rust,
    licenseLabel: 'MIT OR Apache-2.0',
    purpose: 'Directorios temporales aislados para las pruebas unitarias de Rust.',
    licenseIds: [LicenseTextId.mit, LicenseTextId.apache2],
    isDev: true,
  ),

  // ── Aplicación móvil Flutter (/mobile/pubspec.yaml) ──────────────────────
  DependencyLicense(
    name: 'flutter_rust_bridge',
    version: '2.13.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'MIT',
    purpose: 'Runtime Dart para invocar funciones de librarchiver_core.so.',
    licenseIds: [LicenseTextId.mit],
  ),
  DependencyLicense(
    name: 'ffi',
    version: '^2.1.3',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Utilidades de memoria nativa para la comunicación FFI entre Dart y Rust.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'flutter_riverpod',
    version: '^3.5.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'MIT',
    purpose: 'Gestión modular de estado para explorador, ajustes, tareas y favoritos.',
    licenseIds: [LicenseTextId.mit],
  ),
  DependencyLicense(
    name: 'go_router',
    version: '^18.2.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Enrutamiento multipantalla con StatefulShellRoute y rootNavigatorKey.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'permission_handler',
    version: '^13.1.1',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'MIT',
    purpose: 'Solicitud y verificación de permisos de almacenamiento en Android.',
    licenseIds: [LicenseTextId.mit],
  ),
  DependencyLicense(
    name: 'path_provider',
    version: '^2.1.5',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Resolución de directorios internos, caché y rutas de sistema en Android.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'open_filex',
    version: '^5.0.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Apertura externa de archivos e instaladores APK mediante FileProvider.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'share_plus',
    version: '^13.1.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Envío y compartición nativa de archivos con otras aplicaciones Android.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'device_info_plus',
    version: '^13.3.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Detección de versión de Android (SDK) para flujos de permisos y almacenamiento.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'shared_preferences',
    version: '^2.5.6',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Persistencia local de ajustes, tema, favoritos y animación de entrada.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'audioplayers',
    version: '^6.8.1',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'MIT',
    purpose: 'Reproducción nativa de pistas de audio dentro del visor interno.',
    licenseIds: [LicenseTextId.mit],
  ),
  DependencyLicense(
    name: 'video_player',
    version: '^2.14.1',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Reproducción nativa de videos mediante ExoPlayer/MediaPlayer en Android.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'flutter_markdown_plus',
    version: '^1.1.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Renderizado nativo de documentación Markdown (.md) en el visor interno.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'path',
    version: '^1.9.1',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Manipulación segura de rutas y nombres de archivo multiplataforma.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'intl',
    version: '^0.20.2',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Formateo localizado de fechas y horas en el explorador.',
    licenseIds: [LicenseTextId.bsd3],
  ),
  DependencyLicense(
    name: 'flutter_lints',
    version: '^6.0.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Reglas de análisis estático y calidad de código Dart/Flutter.',
    licenseIds: [LicenseTextId.bsd3],
    isDev: true,
  ),
  DependencyLicense(
    name: 'ffigen',
    version: '^23.0.0',
    ecosystem: DependencyEcosystem.flutter,
    licenseLabel: 'BSD-3-Clause',
    purpose: 'Generación de bindings FFI usada por flutter_rust_bridge_codegen en CI.',
    licenseIds: [LicenseTextId.bsd3],
    isDev: true,
  ),
];

const String _kUnrarText = '''
UnRAR Source Code License (RARLAB / Alexander Roshal)

The UnRAR source code may be used in any software to handle RAR archives
without limitations free of charge, but cannot be used to re-create the
RAR compression algorithm, which is proprietary. Distribution of modified
UnRAR source code in separate form or as a part of other software is
permitted, provided that it is clearly stated in the documentation and
source comments that the code may not be used to develop a RAR (WinRAR)
compatible archiver.

Notice for RArchiver:
- RArchiver uses the pure-Rust crate `unrar-rs` (derived from RARLAB UnRAR)
  exclusively to inspect, list and decompress .rar archives.
- RArchiver NEVER implements, exposes or enables .rar archive creation or
  compression.
- This license is NOT copyleft (it does not require releasing RArchiver
  under GPL, LGPL or AGPL).
''';

const String _kMitText = '''
MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
''';

const String _kApache2Text = '''
Apache License, Version 2.0

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this software except in compliance with the License.
You may obtain a copy of the License at:

    https://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
''';

const String _kBsd3Text = '''
BSD 3-Clause License

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice,
   this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.
3. Neither the name of the copyright holder nor the names of its contributors
   may be used to endorse or promote products derived from this software
   without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE.
''';

const String _kCc0Text = '''
CC0 1.0 Universal (Public Domain Dedication)

The person who associated a work with this deed has dedicated the work to the
public domain by waiving all of his or her rights to the work worldwide under
copyright law, including all related and neighboring rights, to the extent
allowed by law.

You can copy, modify, distribute and perform the work, even for commercial
purposes, all without asking permission.
''';

const String _kUnlicenseText = '''
The Unlicense

This is free and unencumbered software released into the public domain.
Anyone is free to copy, modify, publish, use, compile, sell, or distribute
this software, either in source code form or as a compiled binary, for any
purpose, commercial or non-commercial, and by any means.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
''';

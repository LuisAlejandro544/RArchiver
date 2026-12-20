/// Modelos auxiliares de interfaz y formateadores legibles en español.
///
/// Separan la lógica de presentación (tamaños, fechas, colores e iconos por
/// categoría) de los widgets y de los structs generados por `flutter_rust_bridge`.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

enum ViewMode { list, grid }

enum ClipboardMode { copy, move }

enum TaskStatus { running, completed, failed }

/// Representa una operación registrada en la pantalla de Tareas.
class FileTask {
  FileTask({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.createdAt,
    this.durationMs,
    this.errorMessage,
  });

  final String id;
  final String title;
  final String subtitle;
  final TaskStatus status;
  final DateTime createdAt;
  final int? durationMs;
  final String? errorMessage;

  FileTask copyWith({
    TaskStatus? status,
    int? durationMs,
    String? errorMessage,
    String? subtitle,
  }) {
    return FileTask(
      id: id,
      title: title,
      subtitle: subtitle ?? this.subtitle,
      status: status ?? this.status,
      createdAt: createdAt,
      durationMs: durationMs ?? this.durationMs,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// Portapapeles interno para copiar o mover elementos entre carpetas y pestañas.
class ExplorerClipboard {
  const ExplorerClipboard({
    required this.paths,
    required this.mode,
  });

  final List<String> paths;
  final ClipboardMode mode;
}

/// Formatea un tamaño en bytes a una cadena legible (B, KB, MB, GB, TB).
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  double value = bytes / 1024.0;
  int index = 0;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024.0;
    index++;
  }
  return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} ${units[index]}';
}

/// Formatea un timestamp Unix en segundos usando formato compacto legible.
String formatUnixDate(int unixSecs) {
  if (unixSecs <= 0) return 'Sin fecha';
  final date = DateTime.fromMillisecondsSinceEpoch(unixSecs * 1000);
  return DateFormat('dd/MM/yyyy HH:mm').format(date);
}

/// Devuelve el color distintivo asociado a una categoría de archivo.
Color categoryColor(rust.FileCategory category) {
  return switch (category) {
    rust.FileCategory.folder => AppPalette.folder,
    rust.FileCategory.archive => AppPalette.archive,
    rust.FileCategory.image => AppPalette.image,
    rust.FileCategory.video => AppPalette.video,
    rust.FileCategory.audio => AppPalette.audio,
    rust.FileCategory.document => AppPalette.document,
    rust.FileCategory.apk => AppPalette.apk,
    rust.FileCategory.code => AppPalette.code,
    rust.FileCategory.other => AppPalette.other,
  };
}

/// Devuelve el icono Material asociado a una categoría de archivo.
IconData categoryIcon(rust.FileCategory category) {
  return switch (category) {
    rust.FileCategory.folder => Icons.folder_rounded,
    rust.FileCategory.archive => Icons.folder_zip_rounded,
    rust.FileCategory.image => Icons.image_rounded,
    rust.FileCategory.video => Icons.movie_rounded,
    rust.FileCategory.audio => Icons.audiotrack_rounded,
    rust.FileCategory.document => Icons.description_rounded,
    rust.FileCategory.apk => Icons.android_rounded,
    rust.FileCategory.code => Icons.code_rounded,
    rust.FileCategory.other => Icons.insert_drive_file_rounded,
  };
}

/// Etiqueta en español para cada categoría de archivo.
String categoryLabel(rust.FileCategory category) {
  return switch (category) {
    rust.FileCategory.folder => 'Carpetas',
    rust.FileCategory.archive => 'Comprimidos',
    rust.FileCategory.image => 'Imágenes',
    rust.FileCategory.video => 'Videos',
    rust.FileCategory.audio => 'Audio',
    rust.FileCategory.document => 'Documentos',
    rust.FileCategory.apk => 'Instaladores APK',
    rust.FileCategory.code => 'Código',
    rust.FileCategory.other => 'Otros',
  };
}

/// Extensión recomendada según el formato de compresión seleccionado.
String formatExtension(rust.ArchiveFormat format) {
  return switch (format) {
    rust.ArchiveFormat.zip => '.zip',
    rust.ArchiveFormat.sevenZ => '.7z',
    rust.ArchiveFormat.tar => '.tar',
    rust.ArchiveFormat.tarGz => '.tar.gz',
    rust.ArchiveFormat.tarBz2 => '.tar.bz2',
    rust.ArchiveFormat.tarXz => '.tar.xz',
    rust.ArchiveFormat.tarZst => '.tar.zst',
  };
}

/// Etiqueta descriptiva de cada formato soportado por el motor Rust.
String formatDisplayName(rust.ArchiveFormat format) {
  return switch (format) {
    rust.ArchiveFormat.zip => 'ZIP (Universal · AES-256)',
    rust.ArchiveFormat.sevenZ => '7Z (Alta compresión · AES-256)',
    rust.ArchiveFormat.tar => 'TAR (Sin compresión)',
    rust.ArchiveFormat.tarGz => 'TAR.GZ (Gzip rápido)',
    rust.ArchiveFormat.tarBz2 => 'TAR.BZ2 (Bzip2 puro Rust)',
    rust.ArchiveFormat.tarXz => 'TAR.XZ (LZMA compacto)',
    rust.ArchiveFormat.tarZst => 'TAR.ZST (Zstd ultra rápido)',
  };
}

/// Determina si una ruta corresponde a un archivo comprimido navegable.
bool isArchiveFileName(String name) {
  final lower = name.toLowerCase();
  return lower.endsWith('.zip') ||
      lower.endsWith('.7z') ||
      lower.endsWith('.tar') ||
      lower.endsWith('.tar.gz') ||
      lower.endsWith('.tgz') ||
      lower.endsWith('.tar.bz2') ||
      lower.endsWith('.tbz2') ||
      lower.endsWith('.tar.xz') ||
      lower.endsWith('.txz') ||
      lower.endsWith('.tar.zst') ||
      lower.endsWith('.tzst') ||
      lower.endsWith('.apk') ||
      lower.endsWith('.jar');
}

/// Obtiene el nombre base de un archivo comprimido eliminando extensiones dobles
/// como `.tar.gz`, `.tar.bz2`, `.tar.xz` o `.tar.zst`.
String archiveBaseName(String archivePath) {
  final normalized = archivePath.replaceAll('\\', '/');
  final fileName = normalized.contains('/') ? normalized.split('/').last : normalized;
  final lower = fileName.toLowerCase();

  const knownExtensions = [
    '.tar.gz',
    '.tar.bz2',
    '.tar.xz',
    '.tar.zst',
    '.tgz',
    '.tbz2',
    '.txz',
    '.tzst',
    '.tar',
    '.zip',
    '.7z',
    '.apk',
    '.jar',
  ];

  for (final ext in knownExtensions) {
    if (lower.endsWith(ext) && fileName.length > ext.length) {
      return fileName.substring(0, fileName.length - ext.length);
    }
  }

  final dotIndex = fileName.lastIndexOf('.');
  if (dotIndex > 0) {
    return fileName.substring(0, dotIndex);
  }
  return fileName;
}

/// Detecta si un error devuelto por Rust corresponde a un conflicto de archivo existente.
bool isAlreadyExistsError(Object error) {
  final msg = error.toString().toLowerCase();
  return msg.contains('ya existe') || msg.contains('already exists');
}

/// Formatea correctamente el conteo de elementos de una carpeta en español.
String formatItemCount(int? count) {
  if (count == null) return 'Carpeta';
  return count == 1 ? '1 elemento' : '$count elementos';
}

/// Determina si un archivo debería abrirse directamente en el visor nativo de texto.
bool isTextFileName(String name) {
  final lower = name.toLowerCase();
  const exactNames = {
    'makefile',
    'dockerfile',
    'license',
    'readme',
    'changelog',
    'procfile',
    '.gitignore',
    '.gitattributes',
    '.editorconfig',
    '.env',
  };
  final baseName = lower.contains('/') ? lower.split('/').last : lower;
  if (exactNames.contains(baseName)) return true;

  const extensions = [
    '.txt', '.md', '.log', '.json', '.yaml', '.yml', '.toml', '.xml',
    '.csv', '.tsv', '.ini', '.cfg', '.conf', '.env', '.properties',
    '.rs', '.dart', '.kt', '.kts', '.java', '.js', '.jsx', '.ts', '.tsx',
    '.mjs', '.cjs', '.py', '.sh', '.bash', '.zsh', '.bat', '.cmd', '.ps1',
    '.sql', '.html', '.htm', '.css', '.scss', '.sass', '.svg', '.c', '.cc',
    '.cpp', '.h', '.hpp', '.go', '.rb', '.php', '.swift', '.gradle', '.pro',
    '.lock', '.cmake', '.tex', '.srt', '.vtt',
  ];
  return extensions.any(lower.endsWith);
}

/// Determina si un archivo corresponde a una imagen compatible con el visor nativo de Flutter.
bool isImageFileName(String name) {
  final lower = name.toLowerCase();
  const extensions = [
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.wbmp',
    '.avif',
  ];
  return extensions.any(lower.endsWith);
}

/// Determina si un archivo corresponde a una pista de audio reproducible en Android.
bool isAudioFileName(String name) {
  final lower = name.toLowerCase();
  const extensions = [
    '.mp3',
    '.wav',
    '.flac',
    '.ogg',
    '.m4a',
    '.aac',
    '.opus',
    '.amr',
    '.3ga',
    '.mid',
    '.midi',
  ];
  return extensions.any(lower.endsWith);
}

/// Formatea una duración en formato compacto `mm:ss` o `h:mm:ss`.
String formatDuration(Duration duration) {
  final totalSeconds = duration.isNegative ? 0 : duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(hours > 0 ? 2 : 1, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$mm:$ss';
  }
  return '$mm:$ss';
}

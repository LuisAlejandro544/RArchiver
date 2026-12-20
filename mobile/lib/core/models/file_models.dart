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

enum TaskStatus { running, completed, failed, cancelled }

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
    this.processedBytes = 0,
    this.totalBytes = 0,
    this.processedItems = 0,
    this.totalItems = 0,
    this.bytesPerSecond = 0,
    this.elapsedMs = 0,
    this.currentItem = '',
    this.phase = '',
    this.isCancelling = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final TaskStatus status;
  final DateTime createdAt;
  final int? durationMs;
  final String? errorMessage;
  final int processedBytes;
  final int totalBytes;
  final int processedItems;
  final int totalItems;
  final int bytesPerSecond;
  final int elapsedMs;
  final String currentItem;
  final String phase;
  final bool isCancelling;

  /// Fracción de progreso real `0.0..1.0` o `null` si aún es indeterminado.
  double? get progressFraction {
    if (totalBytes > 0) {
      return (processedBytes / totalBytes).clamp(0.0, 1.0);
    }
    if (totalItems > 0) {
      return (processedItems / totalItems).clamp(0.0, 1.0);
    }
    return null;
  }

  FileTask copyWith({
    TaskStatus? status,
    int? durationMs,
    String? errorMessage,
    String? subtitle,
    int? processedBytes,
    int? totalBytes,
    int? processedItems,
    int? totalItems,
    int? bytesPerSecond,
    int? elapsedMs,
    String? currentItem,
    String? phase,
    bool? isCancelling,
  }) {
    return FileTask(
      id: id,
      title: title,
      subtitle: subtitle ?? this.subtitle,
      status: status ?? this.status,
      createdAt: createdAt,
      durationMs: durationMs ?? this.durationMs,
      errorMessage: errorMessage ?? this.errorMessage,
      processedBytes: processedBytes ?? this.processedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      processedItems: processedItems ?? this.processedItems,
      totalItems: totalItems ?? this.totalItems,
      bytesPerSecond: bytesPerSecond ?? this.bytesPerSecond,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      currentItem: currentItem ?? this.currentItem,
      phase: phase ?? this.phase,
      isCancelling: isCancelling ?? this.isCancelling,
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

/// Formatos permitidos al crear archivos comprimidos (excluye `.rar` porque
/// la licencia oficial RARLAB UnRAR prohíbe implementar compresión RAR).
const List<rust.ArchiveFormat> compressibleArchiveFormats = [
  rust.ArchiveFormat.zip,
  rust.ArchiveFormat.sevenZ,
  rust.ArchiveFormat.tar,
  rust.ArchiveFormat.tarGz,
  rust.ArchiveFormat.tarBz2,
  rust.ArchiveFormat.tarXz,
  rust.ArchiveFormat.tarZst,
];

/// Extensión recomendada según el formato de archivo comprimido.
String formatExtension(rust.ArchiveFormat format) {
  return switch (format) {
    rust.ArchiveFormat.zip => '.zip',
    rust.ArchiveFormat.sevenZ => '.7z',
    rust.ArchiveFormat.tar => '.tar',
    rust.ArchiveFormat.tarGz => '.tar.gz',
    rust.ArchiveFormat.tarBz2 => '.tar.bz2',
    rust.ArchiveFormat.tarXz => '.tar.xz',
    rust.ArchiveFormat.tarZst => '.tar.zst',
    rust.ArchiveFormat.rar => '.rar',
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
    rust.ArchiveFormat.rar => 'RAR (Solo extracción · UnRAR)',
  };
}

/// Determina si una ruta corresponde a un archivo comprimido navegable.
bool isArchiveFileName(String name) {
  final lower = name.toLowerCase();
  return lower.endsWith('.zip') ||
      lower.endsWith('.7z') ||
      lower.endsWith('.rar') ||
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
    '.rar',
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

/// Detecta si un error devuelto por Rust indica cancelación solicitada por el usuario.
bool isCancelledError(Object error) {
  final msg = error.toString().toLowerCase();
  return msg.contains('cancelada por el usuario') ||
      msg.contains('operación cancelada') ||
      msg.contains('cancelled');
}

/// Formatea velocidad de transferencia en `B/s`, `KB/s`, `MB/s` o `GB/s`.
String formatTransferSpeed(int bytesPerSecond) {
  if (bytesPerSecond <= 0) return '0 B/s';
  if (bytesPerSecond < 1024) return '$bytesPerSecond B/s';
  const units = ['KB/s', 'MB/s', 'GB/s'];
  double value = bytesPerSecond / 1024.0;
  int index = 0;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024.0;
    index++;
  }
  return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} ${units[index]}';
}

/// Estima el tiempo restante legible a partir de bytes pendientes y velocidad actual.
String formatEta(int remainingBytes, int bytesPerSecond) {
  if (remainingBytes <= 0 || bytesPerSecond <= 0) return 'Calculando...';
  final secs = (remainingBytes / bytesPerSecond).ceil();
  if (secs < 60) return '$secs s';
  final hours = secs ~/ 3600;
  final minutes = (secs % 3600) ~/ 60;
  final seconds = secs % 60;
  if (hours > 0) {
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }
  return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
}

/// Tipo de error al intentar abrir o leer una carpeta desde el explorador.
enum DirectoryErrorKind { accessDenied, corrupted, notFound, generic }

/// Clasifica el error devuelto por Rust/Android al abrir una carpeta.
DirectoryErrorKind classifyDirectoryError(Object error) {
  final msg = error.toString().toLowerCase();
  if (msg.contains('acceso denegado') ||
      msg.contains('permission denied') ||
      msg.contains('os error 13') ||
      msg.contains('os error 1)') ||
      msg.contains('eacces') ||
      msg.contains('eperm')) {
    return DirectoryErrorKind.accessDenied;
  }
  if (msg.contains('carpeta corrupta') ||
      msg.contains('corrupta o ilegible') ||
      msg.contains('invalid data') ||
      msg.contains('not a directory') ||
      msg.contains('os error 5') ||
      msg.contains('os error 20') ||
      msg.contains('os error 40') ||
      msg.contains('os error 74') ||
      msg.contains('os error 116') ||
      msg.contains('os error 117') ||
      msg.contains('bad message') ||
      msg.contains('input/output error') ||
      msg.contains('stale file handle') ||
      msg.contains('too many levels of symbolic links')) {
    return DirectoryErrorKind.corrupted;
  }
  if (msg.contains('la ruta no existe') ||
      msg.contains('no such file or directory') ||
      msg.contains('not found')) {
    return DirectoryErrorKind.notFound;
  }
  return DirectoryErrorKind.generic;
}

/// Título breve y claro para el estado de error al abrir una carpeta.
String directoryErrorTitle(DirectoryErrorKind kind) {
  return switch (kind) {
    DirectoryErrorKind.accessDenied => 'Acceso denegado',
    DirectoryErrorKind.corrupted => 'Carpeta corrupta o ilegible',
    DirectoryErrorKind.notFound => 'Carpeta no encontrada',
    DirectoryErrorKind.generic => 'No se pudo abrir la carpeta',
  };
}

/// Explicación amigable en español para mostrar debajo del título de error.
String directoryErrorDescription(DirectoryErrorKind kind) {
  return switch (kind) {
    DirectoryErrorKind.accessDenied =>
      'Android o los permisos del sistema impiden entrar a esta carpeta (por ejemplo Android/data u obb).',
    DirectoryErrorKind.corrupted =>
      'Esta carpeta parece dañada, tiene un enlace roto o devolvió un error de lectura en el almacenamiento.',
    DirectoryErrorKind.notFound =>
      'La ruta ya no existe o fue movida por otra aplicación.',
    DirectoryErrorKind.generic =>
      'Ocurrió un error al leer el contenido de esta ubicación.',
  };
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

/// Determina si un archivo corresponde a un video reproducible en Android.
bool isVideoFileName(String name) {
  final lower = name.toLowerCase();
  const extensions = [
    '.mp4',
    '.mkv',
    '.avi',
    '.mov',
    '.webm',
    '.3gp',
    '.m4v',
    '.ts',
  ];
  return extensions.any(lower.endsWith);
}

/// Determina si un archivo es documentación Markdown renderizable en el visor nativo.
bool isMarkdownFileName(String name) {
  final lower = name.toLowerCase();
  return lower.endsWith('.md') || lower.endsWith('.markdown');
}

/// Determina si un archivo es un paquete instalable Android APK.
bool isApkFileName(String name) {
  return name.toLowerCase().endsWith('.apk');
}

/// Estadísticas estructurales extraídas del ZIP interno de un archivo `.apk`.
class ApkArchiveStats {
  const ApkArchiveStats({
    required this.abis,
    required this.dexCount,
    required this.fileCount,
    required this.hasResourcesArsc,
    required this.hasSignature,
  });

  final List<String> abis;
  final int dexCount;
  final int fileCount;
  final bool hasResourcesArsc;
  final bool hasSignature;
}

/// Extrae ABIs nativas (`lib/<abi>/`), cantidad de DEX y firma básica de un APK.
ApkArchiveStats extractApkArchiveStats(List<rust.ArchiveEntry> entries) {
  final abiSet = <String>{};
  int dexCount = 0;
  int fileCount = 0;
  bool hasResources = false;
  bool hasSignature = false;

  for (final entry in entries) {
    if (entry.isDir) continue;
    fileCount++;
    final normalized = entry.path.replaceAll('\\', '/');
    final lower = normalized.toLowerCase();

    if (lower.startsWith('lib/')) {
      final parts = normalized.split('/');
      if (parts.length >= 3 && parts[1].isNotEmpty) {
        abiSet.add(parts[1]);
      }
    }
    if (!lower.contains('/') && lower.endsWith('.dex')) {
      dexCount++;
    }
    if (lower == 'resources.arsc') {
      hasResources = true;
    }
    if (lower.startsWith('meta-inf/') &&
        (lower.endsWith('.rsa') ||
            lower.endsWith('.dsa') ||
            lower.endsWith('.ec') ||
            lower.endsWith('.sf'))) {
      hasSignature = true;
    }
  }

  final sortedAbis = abiSet.toList()..sort();
  return ApkArchiveStats(
    abis: sortedAbis,
    dexCount: dexCount,
    fileCount: fileCount,
    hasResourcesArsc: hasResources,
    hasSignature: hasSignature,
  );
}

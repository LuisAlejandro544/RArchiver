/// Rutas rápidas estándar de Android para navegación cómoda desde el teléfono.
library;

import 'dart:io';

class StoragePaths {
  static const String internalRoot = '/storage/emulated/0';

  static String get downloads => '$internalRoot/Download';
  static String get documents => '$internalRoot/Documents';
  static String get pictures => '$internalRoot/Pictures';
  static String get dcim => '$internalRoot/DCIM';
  static String get music => '$internalRoot/Music';
  static String get movies => '$internalRoot/Movies';
  static String get androidData => '$internalRoot/Android/data';

  /// Devuelve el directorio inicial más seguro disponible.
  static String resolveInitialDirectory() {
    if (Platform.isAndroid && Directory(internalRoot).existsSync()) {
      return internalRoot;
    }
    return Directory.current.path;
  }
}

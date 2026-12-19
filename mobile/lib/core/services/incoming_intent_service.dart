/// Servicio puente para abrir archivos comprimidos recibidos desde otras apps
/// mediante `ACTION_VIEW` en Android (`MainActivity.kt`).
library;

import 'dart:io';

import 'package:flutter/services.dart';

class IncomingIntentService {
  static const MethodChannel _channel = MethodChannel('com.rarchiver.app/intents');

  /// Inicializa la escucha de intents en caliente y devuelve la ruta inicial
  /// si la app se abrió directamente al pulsar un archivo comprimido externo.
  static Future<void> initialize({
    required void Function(String path) onArchiveReceived,
  }) async {
    if (!Platform.isAndroid) return;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onIncomingArchive') {
        final path = call.arguments as String?;
        if (path != null && path.isNotEmpty) {
          onArchiveReceived(path);
        }
      }
    });

    try {
      final initialPath = await _channel.invokeMethod<String>('getInitialArchive');
      if (initialPath != null && initialPath.isNotEmpty) {
        onArchiveReceived(initialPath);
      }
    } on MissingPluginException {
      // Ignorado en plataformas no Android o en pruebas unitarias sin canal nativo.
    }
  }
}

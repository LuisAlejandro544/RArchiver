/// Servicio Dart que invoca el canal nativo `ApkInspectorChannel` en Kotlin.
///
/// Combina metadatos reales de Android (`PackageManager.getPackageArchiveInfo`)
/// con la inspección estructural ZIP hecha en Rust desde `ApkInspectorScreen`.
library;

import 'package:flutter/services.dart';

class ApkMetadata {
  const ApkMetadata({
    required this.appName,
    required this.packageName,
    required this.versionName,
    required this.versionCode,
    required this.minSdk,
    required this.targetSdk,
    required this.permissions,
    this.iconBytes,
  });

  final String appName;
  final String packageName;
  final String versionName;
  final int versionCode;
  final int minSdk;
  final int targetSdk;
  final List<String> permissions;
  final Uint8List? iconBytes;
}

class ApkInspectorService {
  static const MethodChannel _channel =
      MethodChannel('com.rarchiver.app/apk_inspector');

  static Future<ApkMetadata> inspectApk(String apkPath) async {
    final map = await _channel.invokeMapMethod<String, dynamic>(
      'inspectApk',
      {'path': apkPath},
    );
    if (map == null) {
      throw Exception('Sin respuesta del inspector nativo de APK.');
    }

    final rawPerms = map['permissions'];
    final permissions = rawPerms is List
        ? rawPerms.whereType<String>().toList()
        : const <String>[];

    final rawIcon = map['iconBytes'];
    final iconBytes = rawIcon is Uint8List ? rawIcon : null;

    return ApkMetadata(
      appName: (map['appName'] as String?) ?? 'Aplicación',
      packageName: (map['packageName'] as String?) ?? 'Desconocido',
      versionName: (map['versionName'] as String?) ?? '—',
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
      minSdk: (map['minSdk'] as num?)?.toInt() ?? 0,
      targetSdk: (map['targetSdk'] as num?)?.toInt() ?? 0,
      permissions: permissions,
      iconBytes: iconBytes,
    );
  }
}

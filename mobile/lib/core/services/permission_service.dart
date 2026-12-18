/// Gestión real de permisos de almacenamiento completo en Android.
///
/// Como RArchiver se distribuye como APK directo (Uptodown / sideload),
/// solicita `MANAGE_EXTERNAL_STORAGE` en Android 11+ para explorar, comprimir
/// y extraer en cualquier carpeta del dispositivo.
library;

import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// Comprueba si la app ya dispone de permiso para gestionar archivos.
  static Future<bool> hasStoragePermission() async {
    if (!Platform.isAndroid) return true;
    final info = await DeviceInfoPlugin().androidInfo;
    if (info.version.sdkInt >= 30) {
      return Permission.manageExternalStorage.isGranted;
    }
    return Permission.storage.isGranted;
  }

  /// Solicita el permiso de almacenamiento correspondiente a la versión de Android.
  static Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) return true;
    final info = await DeviceInfoPlugin().androidInfo;
    if (info.version.sdkInt >= 30) {
      final status = await Permission.manageExternalStorage.request();
      return status.isGranted;
    }
    final status = await Permission.storage.request();
    return status.isGranted;
  }

  /// Abre los ajustes del sistema si el usuario rechazó el permiso permanentemente.
  static Future<void> openSystemSettings() async {
    await openAppSettings();
  }
}

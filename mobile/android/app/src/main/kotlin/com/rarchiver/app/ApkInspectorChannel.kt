package com.rarchiver.app

import android.app.Activity
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Canal nativo Kotlin para inspeccionar archivos `.apk` usando `PackageManager`.
 *
 * Extrae icono PNG, nombre visible, paquete, versión, SDK mínimo/objetivo y
 * permisos declarados en un hilo secundario para no bloquear nunca la interfaz
 * de Flutter. Compatible con `minSdk = 24` y Android 13–16+.
 */
class ApkInspectorChannel(private val activity: Activity) {
    companion object {
        const val CHANNEL_NAME = "com.rarchiver.app/apk_inspector"
        private const val MAX_ICON_PX = 128
    }

    private val executor = Executors.newSingleThreadExecutor()
    private var channel: MethodChannel? = null

    fun register(flutterEngine: FlutterEngine) {
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        ch.setMethodCallHandler { call, result ->
            if (call.method == "inspectApk") {
                val apkPath = call.argument<String>("path")
                if (apkPath.isNullOrBlank()) {
                    result.error("INVALID_ARG", "Ruta de APK vacía", null)
                    return@setMethodCallHandler
                }
                executor.execute {
                    val payload = readApkMetadata(apkPath)
                    activity.runOnUiThread {
                        if (payload.containsKey("error")) {
                            result.error("INSPECT_FAILED", payload["error"] as String, null)
                        } else {
                            result.success(payload)
                        }
                    }
                }
            } else {
                result.notImplemented()
            }
        }
        channel = ch
    }

    fun dispose() {
        executor.shutdownNow()
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun readApkMetadata(apkPath: String): Map<String, Any?> {
        return try {
            val file = File(apkPath)
            if (!file.exists() || !file.isFile) {
                return mapOf("error" to "El archivo APK no existe: $apkPath")
            }

            val pm = activity.packageManager
            val pkgInfo = getArchivePackageInfo(pm, apkPath)
                ?: return mapOf("error" to "Android no pudo leer el manifiesto del APK")

            val appInfo = pkgInfo.applicationInfo
            // Requerido para que Android cargue el nombre y el icono reales desde un APK no instalado.
            if (appInfo != null) {
                appInfo.sourceDir = apkPath
                appInfo.publicSourceDir = apkPath
            }

            val appName = appInfo?.loadLabel(pm)?.toString() ?: pkgInfo.packageName
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                pkgInfo.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                pkgInfo.versionCode.toLong()
            }

            val iconBytes = try {
                appInfo?.loadIcon(pm)?.let { drawableToPngBytes(it) }
            } catch (_: Exception) {
                null
            }

            val permissions = pkgInfo.requestedPermissions?.toList() ?: emptyList()

            mapOf(
                "appName" to appName,
                "packageName" to pkgInfo.packageName,
                "versionName" to (pkgInfo.versionName ?: "—"),
                "versionCode" to versionCode,
                "minSdk" to (appInfo?.minSdkVersion ?: 0),
                "targetSdk" to (appInfo?.targetSdkVersion ?: 0),
                "permissions" to permissions,
                "iconBytes" to iconBytes,
            )
        } catch (err: Exception) {
            mapOf("error" to (err.message ?: "Error al inspeccionar APK"))
        }
    }

    private fun getArchivePackageInfo(pm: PackageManager, apkPath: String): PackageInfo? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageArchiveInfo(
                apkPath,
                PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageArchiveInfo(apkPath, PackageManager.GET_PERMISSIONS)
        }
    }

    private fun drawableToPngBytes(drawable: Drawable): ByteArray? {
        val rawBitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
            drawable.bitmap
        } else {
            val width = drawable.intrinsicWidth.takeIf { it > 0 } ?: MAX_ICON_PX
            val height = drawable.intrinsicHeight.takeIf { it > 0 } ?: MAX_ICON_PX
            val bmp = Bitmap.createBitmap(
                width.coerceAtMost(MAX_ICON_PX),
                height.coerceAtMost(MAX_ICON_PX),
                Bitmap.Config.ARGB_8888,
            )
            val canvas = Canvas(bmp)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            bmp
        }

        val scaled = if (rawBitmap.width > MAX_ICON_PX || rawBitmap.height > MAX_ICON_PX) {
            Bitmap.createScaledBitmap(rawBitmap, MAX_ICON_PX, MAX_ICON_PX, true)
        } else {
            rawBitmap
        }

        val stream = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.PNG, 92, stream)
        return stream.toByteArray()
    }
}

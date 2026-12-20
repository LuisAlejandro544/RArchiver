package com.rarchiver.app

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Actividad principal de RArchiver.
 * La interfaz corre sobre Flutter/Impeller, el motor de archivos/compresión
 * se carga directamente como librería nativa Rust (`librarchiver_core.so`),
 * y este canal reenvía archivos abiertos externamente vía `ACTION_VIEW`.
 */
class MainActivity : FlutterActivity() {
    companion object {
        private const val INTENT_CHANNEL = "com.rarchiver.app/intents"
        private const val INCOMING_DIR_NAME = "incoming"
        private const val MAX_INCOMING_AGE_MS = 24L * 60L * 60L * 1000L
        private const val MAX_INCOMING_FILES = 10
        private const val MAX_INCOMING_TOTAL_BYTES = 256L * 1024L * 1024L
    }

    private var methodChannel: MethodChannel? = null
    private var apkInspectorChannel: ApkInspectorChannel? = null
    private var pendingArchivePath: String? = null
    private var flutterReady: Boolean = false
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ioExecutor.execute { cleanupIncomingCache(excludeFile = null) }
        handleIncomingIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, INTENT_CHANNEL)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "getInitialArchive") {
                flutterReady = true
                val path = pendingArchivePath
                pendingArchivePath = null
                result.success(path)
            } else {
                result.notImplemented()
            }
        }
        methodChannel = channel
        val inspector = ApkInspectorChannel(this)
        inspector.register(flutterEngine)
        apkInspectorChannel = inspector
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    override fun onDestroy() {
        flutterReady = false
        ioExecutor.shutdownNow()
        apkInspectorChannel?.dispose()
        apkInspectorChannel = null
        methodChannel = null
        super.onDestroy()
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return

        ioExecutor.execute {
            val resolvedPath = resolveUriToLocalPath(uri) ?: return@execute
            runOnUiThread {
                val channel = methodChannel
                if (flutterReady && channel != null) {
                    channel.invokeMethod("onIncomingArchive", resolvedPath)
                } else {
                    pendingArchivePath = resolvedPath
                }
            }
        }
    }

    private fun resolveUriToLocalPath(uri: Uri): String? {
        return when (uri.scheme?.lowercase()) {
            "file" -> uri.path
            "content" -> copyContentUriToCache(uri)
            else -> null
        }
    }

    private fun copyContentUriToCache(uri: Uri): String? {
        val incomingDir = File(cacheDir, INCOMING_DIR_NAME)
        if (!incomingDir.exists()) {
            incomingDir.mkdirs()
        }

        val rawName = queryDisplayName(uri) ?: "archivo_externo.zip"
        val safeName = sanitizeFileName(rawName)
        val target = File(incomingDir, safeName)
        val tmpFile = File(incomingDir, ".$safeName.${System.nanoTime()}.tmp")

        return try {
            contentResolver.openInputStream(uri)?.use { input ->
                tmpFile.outputStream().use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            if (target.exists()) {
                target.delete()
            }
            if (!tmpFile.renameTo(target)) {
                tmpFile.copyTo(target, overwrite = true)
                tmpFile.delete()
            }
            target.setLastModified(System.currentTimeMillis())

            cleanupIncomingCache(excludeFile = target)
            target.absolutePath
        } catch (_: Exception) {
            if (tmpFile.exists()) {
                tmpFile.delete()
            }
            null
        }
    }

    /**
     * Limpia copias antiguas de `ACTION_VIEW` en `cacheDir/incoming` para evitar
     * que el almacenamiento interno crezca indefinidamente:
     * - Elimina archivos temporales huérfanos (`.tmp`).
     * - Elimina archivos con más de 24 horas de antigüedad.
     * - Si se supera el límite de cantidad o tamaño total, borra los más antiguos.
     */
    private fun cleanupIncomingCache(excludeFile: File?) {
        try {
            val incomingDir = File(cacheDir, INCOMING_DIR_NAME)
            if (!incomingDir.exists() || !incomingDir.isDirectory) return

            val now = System.currentTimeMillis()
            val excludedPath = excludeFile?.absolutePath
            val files = incomingDir.listFiles()?.toList() ?: return

            for (file in files) {
                if (!file.isFile) continue
                if (file.absolutePath == excludedPath) continue
                val isStaleTmp = file.name.endsWith(".tmp") &&
                    (now - file.lastModified() > 10 * 60 * 1000L)
                val isExpired = now - file.lastModified() > MAX_INCOMING_AGE_MS
                if (isStaleTmp || isExpired) {
                    file.delete()
                }
            }

            val remaining = incomingDir.listFiles()
                ?.filter { it.isFile && it.absolutePath != excludedPath }
                ?.sortedBy { it.lastModified() }
                ?.toMutableList()
                ?: return

            var totalBytes = (excludeFile?.takeIf { it.exists() }?.length() ?: 0L) +
                remaining.sumOf { it.length() }
            var totalCount = (if (excludeFile != null && excludeFile.exists()) 1 else 0) +
                remaining.size

            val iterator = remaining.iterator()
            while (iterator.hasNext() &&
                (totalCount > MAX_INCOMING_FILES || totalBytes > MAX_INCOMING_TOTAL_BYTES)
            ) {
                val oldest = iterator.next()
                val size = oldest.length()
                if (oldest.delete()) {
                    totalCount -= 1
                    totalBytes -= size
                }
            }
        } catch (_: Exception) {
            // La limpieza de caché no debe interrumpir la apertura del archivo.
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) cursor.getString(idx) else null
                    } else {
                        null
                    }
                }
        } catch (_: Exception) {
            null
        }
    }

    private fun sanitizeFileName(raw: String): String {
        val cleaned = raw
            .replace('\\', '_')
            .replace('/', '_')
            .replace("..", "_")
            .trim()
        return if (cleaned.isEmpty()) "archivo_externo.zip" else cleaned
    }
}

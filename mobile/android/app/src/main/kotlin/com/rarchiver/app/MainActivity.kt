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
    }

    private var methodChannel: MethodChannel? = null
    private var pendingArchivePath: String? = null
    private var flutterReady: Boolean = false
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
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
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    override fun onDestroy() {
        flutterReady = false
        ioExecutor.shutdownNow()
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
        return try {
            val incomingDir = File(cacheDir, "incoming")
            if (!incomingDir.exists()) {
                incomingDir.mkdirs()
            }

            val rawName = queryDisplayName(uri) ?: "archivo_externo.zip"
            val safeName = sanitizeFileName(rawName)
            val target = File(incomingDir, safeName)

            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            target.absolutePath
        } catch (_: Exception) {
            null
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

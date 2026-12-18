package com.sangditoive.ezwallet

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.UUID

/**
 * Buffers incoming Android ACTION_SEND image intents into app cacheDir
 * so cold-start and warm-start (singleInstance onNewIntent) never drop receipts,
 * then notifies Flutter over MethodChannel to consume atomically.
 */
object ShareIntentHandler {
    private const val MAX_QUEUED_IMAGES = 20
    private const val MAX_IMAGE_BYTES = 20 * 1024 * 1024 // 20 MiB cap
    private val lock = Any()
    private val pendingPaths = ArrayDeque<String>()

    @Volatile
    private var channel: MethodChannel? = null

    fun attachChannel(methodChannel: MethodChannel) {
        channel = methodChannel
        val hasQueued = synchronized(lock) { pendingPaths.isNotEmpty() }
        if (hasQueued) {
            notifyFlutterAvailable()
        }
    }

    fun consumePending(): List<String> {
        synchronized(lock) {
            if (pendingPaths.isEmpty()) return emptyList()
            val drained = pendingPaths.toList()
            pendingPaths.clear()
            return drained
        }
    }

    fun handleIntent(context: Context, intent: Intent?) {
        if (intent == null) return
        if (intent.action != Intent.ACTION_SEND) return
        val mime = intent.type ?: return
        if (!mime.startsWith("image/", ignoreCase = true)) return

        val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (uri == null) return

        val cachedPath = copyUriToCache(context.applicationContext, uri) ?: return
        synchronized(lock) {
            while (pendingPaths.size >= MAX_QUEUED_IMAGES) {
                pendingPaths.removeFirst()
            }
            pendingPaths.addLast(cachedPath)
        }
        notifyFlutterAvailable()
    }

    private fun notifyFlutterAvailable() {
        val activeChannel = channel ?: return
        Handler(Looper.getMainLooper()).post {
            try {
                activeChannel.invokeMethod("onSharedImageAvailable", null)
            } catch (_: Throwable) {
                // Keep queued path intact until Flutter engine pulls consumePending().
            }
        }
    }

    private fun copyUriToCache(context: Context, uri: Uri): String? {
        return try {
            val dir = File(context.cacheDir, "shared_receipts")
            if (!dir.exists()) {
                dir.mkdirs()
            }
            val outFile = File(
                dir,
                "receipt_${System.currentTimeMillis()}_${UUID.randomUUID().toString().take(8)}.jpg"
            )
            context.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    val buffer = ByteArray(16 * 1024)
                    var totalBytes = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        totalBytes += read
                        if (totalBytes > MAX_IMAGE_BYTES) {
                            output.close()
                            outFile.delete()
                            return null
                        }
                        output.write(buffer, 0, read)
                    }
                    output.flush()
                }
            } ?: return null
            if (outFile.exists() && outFile.length() > 0) outFile.absolutePath else null
        } catch (_: SecurityException) {
            null
        } catch (_: Throwable) {
            null
        }
    }
}

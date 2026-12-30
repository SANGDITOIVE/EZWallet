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
 * Buffers incoming Android ACTION_SEND intents:
 * - image intents: cached into `cacheDir/shared_receipts` for OCR receipt ingestion.
 * - text intents: buffered in memory (e.g. Google Maps shared place links) so
 *   cold-start and warm-start (singleTop onNewIntent) never drop shared places.
 */
object ShareIntentHandler {
    private const val MAX_QUEUED_IMAGES = 20
    private const val MAX_IMAGE_BYTES = 20 * 1024 * 1024 // 20 MiB cap
    private const val MAX_QUEUED_TEXTS = 10
    private const val MAX_TEXT_CHARS = 4096

    private val lock = Any()
    private val pendingPaths = ArrayDeque<String>()
    private val pendingTexts = ArrayDeque<String>()

    @Volatile
    private var channel: MethodChannel? = null

    fun attachChannel(methodChannel: MethodChannel) {
        channel = methodChannel
        val hasQueuedImages = synchronized(lock) { pendingPaths.isNotEmpty() }
        val hasQueuedTexts = synchronized(lock) { pendingTexts.isNotEmpty() }
        if (hasQueuedImages) {
            notifyFlutterAvailable("onSharedImageAvailable")
        }
        if (hasQueuedTexts) {
            notifyFlutterAvailable("onSharedTextAvailable")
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

    fun consumePendingTexts(): List<String> {
        synchronized(lock) {
            if (pendingTexts.isEmpty()) return emptyList()
            val drained = pendingTexts.toList()
            pendingTexts.clear()
            return drained
        }
    }

    fun handleIntent(context: Context, intent: Intent?) {
        if (intent == null) return
        if (intent.action != Intent.ACTION_SEND) return
        val mime = intent.type ?: return

        if (mime.startsWith("image/", ignoreCase = true)) {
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
            notifyFlutterAvailable("onSharedImageAvailable")
            return
        }

        if (mime.startsWith("text/", ignoreCase = true)) {
            val rawText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
            val rawSubject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim().orEmpty()
            if (rawText.isEmpty() && rawSubject.isEmpty()) return

            val combined = when {
                rawSubject.isEmpty() -> rawText
                rawText.isEmpty() -> rawSubject
                rawText.contains(rawSubject, ignoreCase = true) -> rawText
                else -> "$rawSubject\n$rawText"
            }.take(MAX_TEXT_CHARS)

            val lower = combined.lowercase()
            val looksMapRelated = lower.contains("http") ||
                lower.contains("maps") ||
                lower.contains("goo.gl") ||
                lower.contains("g.co/") ||
                lower.contains("share.google") ||
                Regex("-?\\d{1,2}\\.\\d{3,}\\s*,\\s*-?\\d{1,3}\\.\\d{3,}").containsMatchIn(combined)
            if (!looksMapRelated) return

            synchronized(lock) {
                while (pendingTexts.size >= MAX_QUEUED_TEXTS) {
                    pendingTexts.removeFirst()
                }
                pendingTexts.addLast(combined)
            }
            notifyFlutterAvailable("onSharedTextAvailable")
        }
    }

    private fun notifyFlutterAvailable(methodName: String) {
        val activeChannel = channel ?: return
        Handler(Looper.getMainLooper()).post {
            try {
                activeChannel.invokeMethod(methodName, null)
            } catch (_: Throwable) {
                // Keep queued payload intact until Flutter engine pulls it.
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

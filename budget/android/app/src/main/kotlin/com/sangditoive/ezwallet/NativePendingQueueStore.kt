package com.sangditoive.ezwallet

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

/**
 * Thread-safe atomic local queue stored inside `context.filesDir` so notifications
 * captured while Flutter Engine is killed are never lost.
 */
object NativePendingQueueStore {
    private const val QUEUE_FILE_NAME = "v2_native_pending_queue.json"
    private const val TEMP_FILE_NAME = "v2_native_pending_queue.tmp"
    private val lock = Any()

    data class NativeQueuedNotification(
        val queueId: String,
        val packageName: String,
        val title: String,
        val sanitizedBody: String,
        val postedAtMs: Long
    ) {
        fun toJson(): JSONObject = JSONObject().apply {
            put("queueId", queueId)
            put("packageName", packageName)
            put("title", title)
            put("sanitizedBody", sanitizedBody)
            put("postedAtMs", postedAtMs)
        }
    }

    fun enqueue(
        context: Context,
        packageName: String,
        title: String,
        rawText: String,
        postedAtMs: Long
    ): Boolean {
        val combined = "$title $rawText"
        if (NotificationSanitizer.containsSensitiveOtp(combined)) {
            return false
        }
        val sanitizedTitle = NotificationSanitizer.sanitizeText(title) ?: title
        val sanitizedBody = NotificationSanitizer.sanitizeText(rawText) ?: return false

        val record = NativeQueuedNotification(
            queueId = UUID.randomUUID().toString(),
            packageName = packageName,
            title = sanitizedTitle,
            sanitizedBody = sanitizedBody,
            postedAtMs = postedAtMs
        )

        synchronized(lock) {
            val array = readArrayLocked(context)
            array.put(record.toJson())
            writeArrayAtomicLocked(context, array)
        }
        return true
    }

    fun readAll(context: Context): List<Map<String, Any>> {
        synchronized(lock) {
            val array = readArrayLocked(context)
            val items = mutableListOf<Map<String, Any>>()
            for (i in 0 until array.length()) {
                val obj = array.optJSONObject(i) ?: continue
                items.add(
                    mapOf(
                        "queueId" to obj.optString("queueId"),
                        "packageName" to obj.optString("packageName"),
                        "title" to obj.optString("title"),
                        "sanitizedBody" to obj.optString("sanitizedBody"),
                        "postedAtMs" to obj.optLong("postedAtMs")
                    )
                )
            }
            return items
        }
    }

    fun acknowledgeIds(context: Context, ids: Set<String>) {
        if (ids.isEmpty()) return
        synchronized(lock) {
            val array = readArrayLocked(context)
            val remaining = JSONArray()
            for (i in 0 until array.length()) {
                val obj = array.optJSONObject(i) ?: continue
                if (!ids.contains(obj.optString("queueId"))) {
                    remaining.put(obj)
                }
            }
            writeArrayAtomicLocked(context, remaining)
        }
    }

    private fun readArrayLocked(context: Context): JSONArray {
        val file = File(context.filesDir, QUEUE_FILE_NAME)
        if (!file.exists()) return JSONArray()
        return try {
            val text = file.readText(Charsets.UTF_8)
            if (text.isBlank()) JSONArray() else JSONArray(text)
        } catch (_: Exception) {
            JSONArray()
        }
    }

    private fun writeArrayAtomicLocked(context: Context, array: JSONArray) {
        val tempFile = File(context.filesDir, TEMP_FILE_NAME)
        val targetFile = File(context.filesDir, QUEUE_FILE_NAME)
        tempFile.writeText(array.toString(), Charsets.UTF_8)
        if (!tempFile.renameTo(targetFile)) {
            targetFile.writeText(array.toString(), Charsets.UTF_8)
            tempFile.delete()
        }
    }
}

package com.sangditoive.ezwallet.finamap

import android.content.Context
import org.json.JSONObject
import java.io.File

/**
 * FIFO bounded disk buffer storing validated foreground/session GPS fixes in
 * `context.filesDir/finamap_location_buffer.jsonl` (excluded from Android
 * Auto Backup in `backup_rules.xml` & `data_extraction_rules.xml`).
 */
object NativeLocationBufferStore {
    private const val FILE_NAME = "finamap_location_buffer.jsonl"
    private const val MAX_ENTRIES = 5000
    private val lock = Any()

    private fun bufferFile(context: Context): File = File(context.filesDir, FILE_NAME)

    fun appendFix(
        context: Context,
        id: String,
        lat: Double,
        lng: Double,
        accuracyMeters: Double,
        capturedAtMs: Long,
    ): Boolean {
        if (!lat.isFinite() || !lng.isFinite() || !accuracyMeters.isFinite()) return false
        synchronized(lock) {
            return try {
                val file = bufferFile(context)
                val existingLines = if (file.exists()) {
                    file.readLines(Charsets.UTF_8).filter { it.isNotBlank() }.toMutableList()
                } else {
                    mutableListOf()
                }
                val item = JSONObject().apply {
                    put("id", id)
                    put("lat", lat)
                    put("lng", lng)
                    put("accuracy", accuracyMeters)
                    put("capturedAtMs", capturedAtMs)
                }
                existingLines.add(item.toString())
                while (existingLines.size > MAX_ENTRIES) {
                    existingLines.removeAt(0)
                }
                file.writeText(existingLines.joinToString("\n") + "\n", Charsets.UTF_8)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    fun readAll(context: Context): List<Map<String, Any>> {
        synchronized(lock) {
            val file = bufferFile(context)
            if (!file.exists()) return emptyList()
            val out = mutableListOf<Map<String, Any>>()
            try {
                for (line in file.readLines(Charsets.UTF_8)) {
                    if (line.isBlank()) continue
                    val json = JSONObject(line)
                    out.add(
                        mapOf(
                            "id" to json.optString("id", ""),
                            "lat" to json.optDouble("lat", 0.0),
                            "lng" to json.optDouble("lng", 0.0),
                            "accuracy" to json.optDouble("accuracy", 999.0),
                            "capturedAtMs" to json.optLong("capturedAtMs", 0L),
                        )
                    )
                }
            } catch (_: Exception) {
            }
            return out
        }
    }

    fun acknowledgeIds(context: Context, ids: Set<String>) {
        if (ids.isEmpty()) return
        synchronized(lock) {
            val file = bufferFile(context)
            if (!file.exists()) return
            try {
                val remaining = file.readLines(Charsets.UTF_8).filter { line ->
                    if (line.isBlank()) return@filter false
                    val id = try {
                        JSONObject(line).optString("id", "")
                    } catch (_: Exception) {
                        ""
                    }
                    id.isNotEmpty() && !ids.contains(id)
                }
                if (remaining.isEmpty()) {
                    file.delete()
                } else {
                    file.writeText(remaining.joinToString("\n") + "\n", Charsets.UTF_8)
                }
            } catch (_: Exception) {
            }
        }
    }
}

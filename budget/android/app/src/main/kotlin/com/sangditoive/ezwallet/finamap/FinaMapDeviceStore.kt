package com.sangditoive.ezwallet.finamap

import android.content.Context
import org.json.JSONObject
import java.io.File
import java.util.UUID

/**
 * Hardware-local FinaMap state persisted strictly in `context.noBackupFilesDir`.
 *
 * Excluded from both EZWallet JSON backup and Android Auto Backup / device
 * transfer by design (plan Section 3.2 / P0.2). Always stores a full UUID v4
 * `finamapDeviceId` so pixel buckets across devices do not collide.
 */
object FinaMapDeviceStore {
    private const val FILE_NAME = "finamap_device_state.json"
    private const val KEY_DEVICE_ID = "finamapDeviceId"
    private const val KEY_RECORDING_ACTIVE = "recordingActive"
    private const val KEY_BG_TRACKING_ENABLED = "bgTrackingEnabled"

    private val lock = Any()

    private fun stateFile(context: Context): File {
        return File(context.noBackupFilesDir, FILE_NAME)
    }

    private fun readJsonLocked(context: Context): JSONObject {
        val file = stateFile(context)
        if (!file.exists()) return JSONObject()
        return try {
            JSONObject(file.readText(Charsets.UTF_8))
        } catch (_: Exception) {
            JSONObject()
        }
    }

    private fun writeJsonLocked(context: Context, json: JSONObject) {
        val file = stateFile(context)
        val tmp = File(context.noBackupFilesDir, "$FILE_NAME.tmp")
        tmp.writeText(json.toString(), Charsets.UTF_8)
        if (!tmp.renameTo(file)) {
            file.writeText(json.toString(), Charsets.UTF_8)
            tmp.delete()
        }
    }

    fun getOrCreateDeviceId(context: Context): String {
        synchronized(lock) {
            val json = readJsonLocked(context)
            val existing = json.optString(KEY_DEVICE_ID, "").trim()
            if (existing.length >= 32) return existing
            val created = UUID.randomUUID().toString()
            json.put(KEY_DEVICE_ID, created)
            json.put(KEY_RECORDING_ACTIVE, false)
            json.put(KEY_BG_TRACKING_ENABLED, false)
            writeJsonLocked(context, json)
            return created
        }
    }

    fun resetDeviceId(context: Context): String {
        synchronized(lock) {
            val json = readJsonLocked(context)
            val created = UUID.randomUUID().toString()
            json.put(KEY_DEVICE_ID, created)
            json.put(KEY_RECORDING_ACTIVE, false)
            json.put(KEY_BG_TRACKING_ENABLED, false)
            writeJsonLocked(context, json)
            return created
        }
    }

    fun isRecordingActive(context: Context): Boolean {
        synchronized(lock) {
            val json = readJsonLocked(context)
            return json.optBoolean(KEY_RECORDING_ACTIVE, false)
        }
    }

    fun setRecordingActive(context: Context, active: Boolean) {
        synchronized(lock) {
            val json = readJsonLocked(context)
            if (!json.has(KEY_DEVICE_ID)) {
                json.put(KEY_DEVICE_ID, UUID.randomUUID().toString())
            }
            json.put(KEY_RECORDING_ACTIVE, active)
            writeJsonLocked(context, json)
        }
    }

    fun isBgTrackingEnabled(context: Context): Boolean {
        synchronized(lock) {
            val json = readJsonLocked(context)
            return json.optBoolean(KEY_BG_TRACKING_ENABLED, false)
        }
    }

    fun setBgTrackingEnabled(context: Context, enabled: Boolean) {
        synchronized(lock) {
            val json = readJsonLocked(context)
            if (!json.has(KEY_DEVICE_ID)) {
                json.put(KEY_DEVICE_ID, UUID.randomUUID().toString())
            }
            json.put(KEY_BG_TRACKING_ENABLED, enabled)
            writeJsonLocked(context, json)
        }
    }

    fun snapshot(context: Context, liveServiceRunning: Boolean): Map<String, Any> {
        val deviceId = getOrCreateDeviceId(context)
        val storedRecording = isRecordingActive(context)
        if (storedRecording && !liveServiceRunning) {
            // Reconcile stale recording flag after process death / restore.
            setRecordingActive(context, false)
        }
        return mapOf(
            "finamapDeviceId" to deviceId,
            "recordingActive" to (storedRecording && liveServiceRunning),
            "bgTrackingEnabled" to isBgTrackingEnabled(context),
        )
    }
}

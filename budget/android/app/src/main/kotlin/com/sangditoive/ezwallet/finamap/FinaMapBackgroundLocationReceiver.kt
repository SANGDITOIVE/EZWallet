package com.sangditoive.ezwallet.finamap

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationManager
import android.os.Build
import java.util.UUID

/**
 * Receives battery-smart background location updates registered via
 * [FinaMapBackgroundTracker] and appends accurate fixes into
 * [NativeLocationBufferStore] for seamless Bump-style auto-scratch.
 */
class FinaMapBackgroundLocationReceiver : BroadcastReceiver() {
    companion object {
        private const val MAX_ACCURACY_METERS = 35f
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null) return
        if (!FinaMapDeviceStore.isBgTrackingEnabled(context)) return

        val location: Location? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED, Location::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED)
        }
        if (location == null) return
        if (!location.hasAccuracy() || location.accuracy <= 0f || location.accuracy > MAX_ACCURACY_METERS) {
            return
        }

        val id = UUID.randomUUID().toString()
        val capturedAtMs = if (location.time > 0L) location.time else System.currentTimeMillis()
        NativeLocationBufferStore.appendFix(
            context = context.applicationContext,
            id = id,
            lat = location.latitude,
            lng = location.longitude,
            accuracyMeters = location.accuracy.toDouble(),
            capturedAtMs = capturedAtMs
        )

        FinaMapTrackingService.onFixCaptured?.invoke(
            mapOf(
                "id" to id,
                "lat" to location.latitude,
                "lng" to location.longitude,
                "accuracy" to location.accuracy.toDouble(),
                "capturedAtMs" to capturedAtMs,
            )
        )
    }
}

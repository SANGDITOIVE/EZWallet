package com.sangditoive.ezwallet.finamap

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.os.Build

/**
 * Registers or cancels battery-smart background `LocationManager` updates
 * delivered to [FinaMapBackgroundLocationReceiver] via a mutable `PendingIntent`.
 *
 * Strictly opt-in per device (`FinaMapDeviceStore.isBgTrackingEnabled` is stored
 * in `noBackupFilesDir`, so restoring a backup onto another phone never auto-enables
 * background tracking).
 */
object FinaMapBackgroundTracker {
    private const val REQUEST_CODE = 42084

    private fun buildPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context.applicationContext, FinaMapBackgroundLocationReceiver::class.java)
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(context.applicationContext, REQUEST_CODE, intent, flags)
    }

    @SuppressLint("MissingPermission")
    fun syncRegistration(context: Context): Boolean {
        val ctx = context.applicationContext
        val lm = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        val pi = buildPendingIntent(ctx)

        // Always cancel old registration first so toggles/revokes are deterministic.
        try {
            lm.removeUpdates(pi)
        } catch (_: Exception) {
        }

        val enabled = FinaMapDeviceStore.isBgTrackingEnabled(ctx)
        val hasAny = FinaMapLocationManager.hasAnyLocationPermission(ctx)
        val hasBg = FinaMapLocationManager.hasBackgroundPermission(ctx)

        if (!enabled || !hasAny || !hasBg) {
            FinaMapTrackingService.stop(ctx)
            return false
        }

        var registered = false
        try {
            lm.requestLocationUpdates(LocationManager.PASSIVE_PROVIDER, 30_000L, 20f, pi)
            registered = true
        } catch (_: Exception) {
        }
        val useOsFused = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            try {
                lm.allProviders.contains(LocationManager.FUSED_PROVIDER)
            } catch (_: Exception) {
                false
            }
        if (useOsFused) {
            try {
                lm.requestLocationUpdates(LocationManager.FUSED_PROVIDER, 60_000L, 25f, pi)
                registered = true
            } catch (_: Exception) {
            }
        }
        try {
            if (FinaMapLocationManager.hasFinePermission(ctx) &&
                lm.isProviderEnabled(LocationManager.GPS_PROVIDER)
            ) {
                lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 90_000L, 35f, pi)
                registered = true
            }
        } catch (_: Exception) {
        }
        if (!useOsFused) {
            try {
                if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                    lm.requestLocationUpdates(LocationManager.NETWORK_PROVIDER, 120_000L, 40f, pi)
                    registered = true
                }
            } catch (_: Exception) {
            }
        }
        return registered
    }
}

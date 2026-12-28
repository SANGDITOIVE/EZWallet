package com.sangditoive.ezwallet.finamap

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import com.sangditoive.ezwallet.MainActivity
import java.util.UUID

/**
 * User-initiated foreground location recording service for FinaMap Stage 2.
 *
 * - Requires active foreground permission (`ACCESS_FINE_LOCATION` or `COARSE`).
 * - Shows a persistent notification with an explicit **Dừng ghi** action.
 * - Never auto-starts on boot or restore; `onDestroy` always resets
 *   `FinaMapDeviceStore.recordingActive = false`.
 * - Does NOT declare `ACCESS_BACKGROUND_LOCATION`.
 */
class FinaMapTrackingService : Service(), LocationListener {
    companion object {
        const val CHANNEL_ID = "finamap_tracking_session"
        const val NOTIFICATION_ID = 42082
        const val ACTION_START = "com.sangditoive.ezwallet.finamap.ACTION_START"
        const val ACTION_STOP = "com.sangditoive.ezwallet.finamap.ACTION_STOP"
        private const val MAX_ACCURACY_METERS = 35f

        @Volatile
        var isRunning: Boolean = false
            private set

        var onFixCaptured: ((Map<String, Any>) -> Unit)? = null

        fun start(context: Context): Boolean {
            if (!FinaMapLocationManager.hasAnyLocationPermission(context)) {
                return false
            }
            val intent = Intent(context, FinaMapTrackingService::class.java).apply {
                action = ACTION_START
            }
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                true
            } catch (_: Exception) {
                false
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, FinaMapTrackingService::class.java))
            } catch (_: Exception) {
            }
        }
    }

    private var locationManager: LocationManager? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
        locationManager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopRecordingAndSelf()
            return START_NOT_STICKY
        }

        if (!FinaMapLocationManager.hasAnyLocationPermission(this)) {
            stopRecordingAndSelf()
            return START_NOT_STICKY
        }

        val notification = buildNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (_: Exception) {
            stopRecordingAndSelf()
            return START_NOT_STICKY
        }

        isRunning = true
        FinaMapDeviceStore.setRecordingActive(this, true)
        startLocationUpdates()
        return START_NOT_STICKY
    }

    private fun startLocationUpdates() {
        val lm = locationManager ?: return
        try {
            if (FinaMapLocationManager.hasFinePermission(this) &&
                lm.isProviderEnabled(LocationManager.GPS_PROVIDER)
            ) {
                lm.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER,
                    5000L,
                    12f,
                    this,
                    Looper.getMainLooper()
                )
            } else if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER,
                    8000L,
                    20f,
                    this,
                    Looper.getMainLooper()
                )
            }
        } catch (_: SecurityException) {
            stopRecordingAndSelf()
        } catch (_: Exception) {
        }
    }

    override fun onLocationChanged(location: Location) {
        if (!location.hasAccuracy() || location.accuracy <= 0f || location.accuracy > MAX_ACCURACY_METERS) {
            return
        }
        val id = UUID.randomUUID().toString()
        val capturedAtMs = if (location.time > 0L) location.time else System.currentTimeMillis()
        NativeLocationBufferStore.appendFix(
            context = applicationContext,
            id = id,
            lat = location.latitude,
            lng = location.longitude,
            accuracyMeters = location.accuracy.toDouble(),
            capturedAtMs = capturedAtMs
        )
        onFixCaptured?.invoke(
            mapOf(
                "id" to id,
                "lat" to location.latitude,
                "lng" to location.longitude,
                "accuracy" to location.accuracy.toDouble(),
                "capturedAtMs" to capturedAtMs,
            )
        )
    }

    @Deprecated("Deprecated in Java")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}

    private fun stopRecordingAndSelf() {
        isRunning = false
        FinaMapDeviceStore.setRecordingActive(this, false)
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        isRunning = false
        FinaMapDeviceStore.setRecordingActive(this, false)
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val existing = nm?.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "FinaMap — Phiên ghi khám phá",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Hiển thị khi bạn chủ động bật ghi nhận ô pixel khám phá."
                    setShowBadge(false)
                }
                nm?.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val openPending = PendingIntent.getActivity(this, 0, openIntent, piFlags)

        val stopIntent = Intent(this, FinaMapTrackingService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(this, 1, stopIntent, piFlags)

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("FinaMap đang ghi hành trình")
            .setContentText("Chạm Dừng ghi để kết thúc phiên khám phá.")
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentIntent(openPending)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .addAction(android.R.drawable.ic_media_pause, "Dừng ghi", stopPending)
            .build()
    }
}

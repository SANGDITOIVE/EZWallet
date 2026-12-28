package com.sangditoive.ezwallet.finamap

import android.annotation.SuppressLint
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Looper
import kotlin.math.abs

/**
 * Active foreground sensor manager powering FinaMap's Google Maps / Bump style
 * live "My Location" dot and compass heading cone.
 *
 * Strictly bound to the visible FinaMap tab lifecycle: started on resume/open,
 * stopped on pause/dispose so zero battery is spent when the map is hidden.
 */
object FinaMapLiveSensorManager : LocationListener, SensorEventListener {
    private var appContext: Context? = null
    private var locationManager: LocationManager? = null
    private var sensorManager: SensorManager? = null
    private var onLocationCb: ((Map<String, Any>) -> Unit)? = null
    private var onHeadingCb: ((Double) -> Unit)? = null
    private var active: Boolean = false

    private val rotationMatrix = FloatArray(9)
    private val orientationAngles = FloatArray(3)
    private val lastAccel = FloatArray(3)
    private val lastMag = FloatArray(3)
    private var hasAccel = false
    private var hasMag = false

    private var smoothedHeadingDeg: Double? = null
    private var lastDispatchedHeadingDeg: Double = -999.0
    private var lastHeadingDispatchMs: Long = 0L

    @SuppressLint("MissingPermission")
    fun start(
        context: Context,
        onLocation: (Map<String, Any>) -> Unit,
        onHeading: (Double) -> Unit
    ): Boolean {
        stop()
        val ctx = context.applicationContext
        if (!FinaMapLocationManager.hasAnyLocationPermission(ctx)) {
            return false
        }
        appContext = ctx
        onLocationCb = onLocation
        onHeadingCb = onHeading

        val lm = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        locationManager = lm
        if (lm != null) {
            // Emit freshest cached fix immediately so dot appears instantaneously.
            var best: Location? = null
            val providers = listOfNotNull(
                if (FinaMapLocationManager.hasFinePermission(ctx)) LocationManager.GPS_PROVIDER else null,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.PASSIVE_PROVIDER
            )
            for (p in providers) {
                try {
                    val loc = lm.getLastKnownLocation(p) ?: continue
                    val ageMs = System.currentTimeMillis() - loc.time
                    if (ageMs <= 600_000L && (best == null || loc.accuracy < best!!.accuracy)) {
                        best = loc
                    }
                } catch (_: Exception) {
                }
            }
            if (best != null) {
                dispatchLocation(best)
            }

            try {
                if (FinaMapLocationManager.hasFinePermission(ctx) &&
                    lm.isProviderEnabled(LocationManager.GPS_PROVIDER)
                ) {
                    lm.requestLocationUpdates(
                        LocationManager.GPS_PROVIDER,
                        2500L,
                        5f,
                        this,
                        Looper.getMainLooper()
                    )
                }
            } catch (_: Exception) {
            }
            try {
                if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                    lm.requestLocationUpdates(
                        LocationManager.NETWORK_PROVIDER,
                        5000L,
                        10f,
                        this,
                        Looper.getMainLooper()
                    )
                }
            } catch (_: Exception) {
            }
        }

        val sm = ctx.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        sensorManager = sm
        if (sm != null) {
            val rotVec = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            if (rotVec != null) {
                sm.registerListener(this, rotVec, SensorManager.SENSOR_DELAY_UI)
            } else {
                val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                val mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
                if (accel != null && mag != null) {
                    sm.registerListener(this, accel, SensorManager.SENSOR_DELAY_UI)
                    sm.registerListener(this, mag, SensorManager.SENSOR_DELAY_UI)
                }
            }
        }

        active = true
        return true
    }

    fun stop() {
        active = false
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
        }
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {
        }
        locationManager = null
        sensorManager = null
        appContext = null
        onLocationCb = null
        onHeadingCb = null
        hasAccel = false
        hasMag = false
        smoothedHeadingDeg = null
        lastDispatchedHeadingDeg = -999.0
    }

    private fun dispatchLocation(location: Location) {
        val cb = onLocationCb ?: return
        cb(
            mapOf(
                "id" to "",
                "lat" to location.latitude,
                "lng" to location.longitude,
                "accuracy" to location.accuracy.toDouble(),
                "capturedAtMs" to (if (location.time > 0L) location.time else System.currentTimeMillis()),
            )
        )
    }

    override fun onLocationChanged(location: Location) {
        if (!active) return
        dispatchLocation(location)
    }

    @Deprecated("Deprecated in Java")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}

    override fun onSensorChanged(event: SensorEvent?) {
        if (!active || event == null) return
        var rawAzimuthDeg: Double? = null

        when (event.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
                SensorManager.getOrientation(rotationMatrix, orientationAngles)
                rawAzimuthDeg = (Math.toDegrees(orientationAngles[0].toDouble()) + 360.0) % 360.0
            }
            Sensor.TYPE_ACCELEROMETER -> {
                System.arraycopy(event.values, 0, lastAccel, 0, 3)
                hasAccel = true
                if (hasMag && SensorManager.getRotationMatrix(rotationMatrix, null, lastAccel, lastMag)) {
                    SensorManager.getOrientation(rotationMatrix, orientationAngles)
                    rawAzimuthDeg = (Math.toDegrees(orientationAngles[0].toDouble()) + 360.0) % 360.0
                }
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                System.arraycopy(event.values, 0, lastMag, 0, 3)
                hasMag = true
                if (hasAccel && SensorManager.getRotationMatrix(rotationMatrix, null, lastAccel, lastMag)) {
                    SensorManager.getOrientation(rotationMatrix, orientationAngles)
                    rawAzimuthDeg = (Math.toDegrees(orientationAngles[0].toDouble()) + 360.0) % 360.0
                }
            }
        }

        val raw = rawAzimuthDeg ?: return
        val prev = smoothedHeadingDeg
        val smoothed = if (prev == null) {
            raw
        } else {
            var delta = raw - prev
            if (delta > 180.0) delta -= 360.0
            if (delta < -180.0) delta += 360.0
            (prev + 0.25 * delta + 360.0) % 360.0
        }
        smoothedHeadingDeg = smoothed

        val now = System.currentTimeMillis()
        var diff = abs(smoothed - lastDispatchedHeadingDeg)
        if (diff > 180.0) diff = 360.0 - diff
        if (diff >= 2.5 && (now - lastHeadingDispatchMs) >= 80L) {
            lastDispatchedHeadingDeg = smoothed
            lastHeadingDispatchMs = now
            onHeadingCb?.invoke(smoothed)
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}

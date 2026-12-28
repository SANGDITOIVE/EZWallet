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
import android.os.Build
import android.os.Bundle
import android.os.Looper
import com.google.android.gms.location.FusedLocationProviderClient
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import kotlin.math.abs

/**
 * Active foreground sensor manager powering FinaMap's live location and heading.
 *
 * Uses Google Play Services `FusedLocationProviderClient` with
 * `PRIORITY_HIGH_ACCURACY` (matching MapLibre's LocationEngine) and applies
 * accuracy & freshness gating so noisy cell/Wi-Fi fixes never overwrite GPS.
 * Falls back cleanly to Android `LocationManager` on de-Googled devices.
 *
 * Strictly bound to the visible FinaMap tab lifecycle: started on resume/open,
 * stopped on pause/dispose so zero battery is spent when the map is hidden.
 */
object FinaMapLiveSensorManager : LocationListener, SensorEventListener {
    private var appContext: Context? = null
    private var locationManager: LocationManager? = null
    private var fusedClient: FusedLocationProviderClient? = null
    private var fusedCallback: LocationCallback? = null
    private var sensorManager: SensorManager? = null
    private var onLocationCb: ((Map<String, Any>) -> Unit)? = null
    private var onHeadingCb: ((Double) -> Unit)? = null
    private var active: Boolean = false
    private var lastGoodFix: Location? = null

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
        lastGoodFix = null

        var usingFused = false
        if (FinaMapLocationManager.isPlayServicesAvailable(ctx)) {
            try {
                val client = LocationServices.getFusedLocationProviderClient(ctx)
                val cb = object : LocationCallback() {
                    override fun onLocationResult(result: LocationResult) {
                        if (!active) return
                        val loc = result.lastLocation ?: return
                        dispatchLocation(loc)
                    }
                }
                val priority = if (FinaMapLocationManager.hasFinePermission(ctx)) {
                    Priority.PRIORITY_HIGH_ACCURACY
                } else {
                    Priority.PRIORITY_BALANCED_POWER_ACCURACY
                }
                val request = LocationRequest.Builder(priority, 2500L)
                    .setMinUpdateIntervalMillis(1500L)
                    .setMinUpdateDistanceMeters(3f)
                    .build()

                client.lastLocation.addOnSuccessListener { lastLoc ->
                    if (!active || !FinaMapLocationManager.isValidFix(lastLoc)) return@addOnSuccessListener
                    val ageMs = System.currentTimeMillis() - lastLoc!!.time
                    if (ageMs <= 60_000L && lastLoc.accuracy <= 40f) {
                        dispatchLocation(lastLoc)
                    }
                }

                client.requestLocationUpdates(request, cb, Looper.getMainLooper())
                fusedClient = client
                fusedCallback = cb
                usingFused = true
            } catch (_: Throwable) {
                fusedClient = null
                fusedCallback = null
                usingFused = false
            }
        }

        if (!usingFused) {
            val lm = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            locationManager = lm
            if (lm != null) {
                // Emit freshest cached fix immediately only if <= 60s old & accurate <= 40m.
                var best: Location? = null
                val providers = listOfNotNull(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) LocationManager.FUSED_PROVIDER else null,
                    if (FinaMapLocationManager.hasFinePermission(ctx)) LocationManager.GPS_PROVIDER else null,
                    LocationManager.NETWORK_PROVIDER
                )
                for (p in providers) {
                    try {
                        val loc = lm.getLastKnownLocation(p) ?: continue
                        if (!FinaMapLocationManager.isValidFix(loc)) continue
                        val ageMs = System.currentTimeMillis() - loc.time
                        if (ageMs <= 60_000L && loc.accuracy <= 40f && (best == null || loc.accuracy < best!!.accuracy)) {
                            best = loc
                        }
                    } catch (_: Exception) {
                    }
                }
                if (best != null) {
                    dispatchLocation(best)
                }

                val useOsFused = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    try {
                        lm.allProviders.contains(LocationManager.FUSED_PROVIDER)
                    } catch (_: Exception) {
                        false
                    }
                if (useOsFused) {
                    try {
                        lm.requestLocationUpdates(
                            LocationManager.FUSED_PROVIDER,
                            2500L,
                            3f,
                            this,
                            Looper.getMainLooper()
                        )
                    } catch (_: Exception) {
                    }
                }
                try {
                    if (FinaMapLocationManager.hasFinePermission(ctx) &&
                        lm.isProviderEnabled(LocationManager.GPS_PROVIDER)
                    ) {
                        lm.requestLocationUpdates(
                            LocationManager.GPS_PROVIDER,
                            2500L,
                            3f,
                            this,
                            Looper.getMainLooper()
                        )
                    }
                } catch (_: Exception) {
                }
                if (!useOsFused) {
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
            val cb = fusedCallback
            if (cb != null) {
                fusedClient?.removeLocationUpdates(cb)
            }
        } catch (_: Exception) {
        }
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
        }
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {
        }
        fusedClient = null
        fusedCallback = null
        locationManager = null
        sensorManager = null
        appContext = null
        onLocationCb = null
        onHeadingCb = null
        lastGoodFix = null
        hasAccel = false
        hasMag = false
        smoothedHeadingDeg = null
        lastDispatchedHeadingDeg = -999.0
    }

    private fun dispatchLocation(location: Location) {
        if (!FinaMapLocationManager.isValidFix(location)) return
        val prev = lastGoodFix
        if (prev != null) {
            val ageMs = System.currentTimeMillis() - prev.time
            // Prevent coarse Wi-Fi / cell tower bounces (> 45m) from overwriting a recent accurate fix.
            if (location.accuracy > 45f && ageMs < 30_000L && prev.accuracy < location.accuracy) {
                return
            }
        }
        if (location.accuracy <= 45f || prev == null || (System.currentTimeMillis() - prev.time) >= 30_000L) {
            lastGoodFix = location
        }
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

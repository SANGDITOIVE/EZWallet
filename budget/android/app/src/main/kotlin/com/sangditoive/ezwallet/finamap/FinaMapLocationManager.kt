package com.sangditoive.ezwallet.finamap

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Foreground location & best-effort reverse geocoding helper for FinaMap.
 *
 * Uses Android `LocationManager` directly (no Play Services dependency, keeps
 * APK lightweight and works on de-Googled devices).
 */
object FinaMapLocationManager {
    const val REQUEST_CODE_LOCATION = 42081
    const val REQUEST_CODE_BG_LOCATION = 42083
    private val geocoderExecutor = Executors.newSingleThreadExecutor()

    fun hasFinePermission(context: Context): Boolean {
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun hasCoarsePermission(context: Context): Boolean {
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun hasBackgroundPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_BACKGROUND_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun hasAnyLocationPermission(context: Context): Boolean {
        return hasFinePermission(context) || hasCoarsePermission(context)
    }

    fun getPermissionStatus(context: Context): Map<String, Any> {
        val state = FinaMapDeviceStore.snapshot(
            context = context,
            liveServiceRunning = FinaMapTrackingService.isRunning
        )
        return mapOf(
            "fineGranted" to hasFinePermission(context),
            "coarseGranted" to hasCoarsePermission(context),
            "backgroundGranted" to hasBackgroundPermission(context),
            "serviceRunning" to FinaMapTrackingService.isRunning,
            "finamapDeviceId" to (state["finamapDeviceId"] ?: ""),
            "recordingActive" to (state["recordingActive"] ?: false),
            "bgTrackingEnabled" to (state["bgTrackingEnabled"] ?: false),
        )
    }

    fun requestForegroundPermission(activity: Activity) {
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION
            ),
            REQUEST_CODE_LOCATION
        )
    }

    fun requestBackgroundPermission(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
            REQUEST_CODE_BG_LOCATION
        )
    }

    fun openAppLocationSettings(activity: Activity) {
        try {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", activity.packageName, null)
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
        } catch (_: Exception) {
        }
    }

    @SuppressLint("MissingPermission")
    fun getCurrentLocation(
        context: Context,
        timeoutMs: Long = 6000L,
        callback: (Map<String, Any>?) -> Unit
    ) {
        if (!hasAnyLocationPermission(context)) {
            callback(null)
            return
        }
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            callback(null)
            return
        }

        val mainHandler = Handler(Looper.getMainLooper())
        var completed = false

        fun finish(loc: Location?) {
            if (completed) return
            completed = true
            if (loc == null) {
                callback(null)
            } else {
                callback(
                    mapOf(
                        "lat" to loc.latitude,
                        "lng" to loc.longitude,
                        "accuracy" to loc.accuracy.toDouble(),
                        "capturedAtMs" to (if (loc.time > 0) loc.time else System.currentTimeMillis()),
                        "provider" to (loc.provider ?: "unknown"),
                    )
                )
            }
        }

        // Check cached last known location first (prefer fresh <= 2 min, accurate).
        var bestCached: Location? = null
        val providers = listOfNotNull(
            if (hasFinePermission(context)) LocationManager.GPS_PROVIDER else null,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER
        )
        for (p in providers) {
            try {
                if (!lm.isProviderEnabled(p) && p != LocationManager.PASSIVE_PROVIDER) continue
                val loc = lm.getLastKnownLocation(p) ?: continue
                val ageMs = System.currentTimeMillis() - loc.time
                if (ageMs <= 120_000L && (bestCached == null || loc.accuracy < bestCached!!.accuracy)) {
                    bestCached = loc
                }
            } catch (_: Exception) {
            }
        }
        if (bestCached != null && bestCached!!.accuracy <= 40f) {
            finish(bestCached)
            return
        }

        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                try {
                    lm.removeUpdates(this)
                } catch (_: Exception) {
                }
                finish(location)
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }

        var requested = false
        for (p in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                if (p == LocationManager.GPS_PROVIDER && !hasFinePermission(context)) continue
                if (!lm.isProviderEnabled(p)) continue
                lm.requestLocationUpdates(p, 0L, 0f, listener, Looper.getMainLooper())
                requested = true
            } catch (_: Exception) {
            }
        }

        if (!requested) {
            finish(bestCached)
            return
        }

        mainHandler.postDelayed({
            try {
                lm.removeUpdates(listener)
            } catch (_: Exception) {
            }
            finish(bestCached)
        }, timeoutMs.coerceIn(1500L, 12000L))
    }

    /**
     * Best-effort Android Geocoder reverse lookup. Always runs off the main thread
     * and returns `null` when offline or when no backend geocoder is available.
     */
    fun reverseGeocode(
        context: Context,
        lat: Double,
        lng: Double,
        callback: (Map<String, String>?) -> Unit
    ) {
        if (!Geocoder.isPresent()) {
            callback(null)
            return
        }
        val mainHandler = Handler(Looper.getMainLooper())
        geocoderExecutor.execute {
            try {
                val geocoder = Geocoder(context, Locale("vi", "VN"))
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    var delivered = false
                    geocoder.getFromLocation(lat, lng, 1) { list ->
                        if (delivered) return@getFromLocation
                        delivered = true
                        val first = list.firstOrNull()
                        val map = first?.let {
                            mapOf(
                                "name" to (it.featureName ?: it.thoroughfare ?: ""),
                                "address" to (it.getAddressLine(0) ?: ""),
                            )
                        }
                        mainHandler.post { callback(map) }
                    }
                    mainHandler.postDelayed({
                        if (!delivered) {
                            delivered = true
                            callback(null)
                        }
                    }, 4000L)
                } else {
                    @Suppress("DEPRECATION")
                    val list = geocoder.getFromLocation(lat, lng, 1)
                    val first = list?.firstOrNull()
                    val map = first?.let {
                        mapOf(
                            "name" to (it.featureName ?: it.thoroughfare ?: ""),
                            "address" to (it.getAddressLine(0) ?: ""),
                        )
                    }
                    mainHandler.post { callback(map) }
                }
            } catch (_: Exception) {
                mainHandler.post { callback(null) }
            }
        }
    }

    /**
     * Best-effort Android Geocoder forward search (backed by Google Play Services
     * on standard Android devices — zero API key). Runs off the main thread.
     */
    fun forwardGeocode(
        context: Context,
        query: String,
        lowerLeftLat: Double?,
        lowerLeftLng: Double?,
        upperRightLat: Double?,
        upperRightLng: Double?,
        maxResults: Int = 8,
        callback: (List<Map<String, Any>>) -> Unit
    ) {
        val trimmed = query.trim()
        if (trimmed.isEmpty() || !Geocoder.isPresent()) {
            callback(emptyList())
            return
        }
        val mainHandler = Handler(Looper.getMainLooper())
        val limit = maxResults.coerceIn(1, 15)
        val hasBounds = lowerLeftLat != null && lowerLeftLng != null &&
            upperRightLat != null && upperRightLng != null

        fun toMaps(list: List<android.location.Address>?): List<Map<String, Any>> {
            if (list.isNullOrEmpty()) return emptyList()
            val out = mutableListOf<Map<String, Any>>()
            for (addr in list) {
                if (!addr.hasLatitude() || !addr.hasLongitude()) continue
                val fullAddr = addr.getAddressLine(0) ?: ""
                val feature = (addr.featureName ?: "").trim()
                val isBareNumber = feature.isNotEmpty() && feature.matches(Regex("^\\d+[A-Za-z/-]*$"))
                val name = when {
                    feature.isNotEmpty() && !isBareNumber -> feature
                    !addr.thoroughfare.isNullOrBlank() -> addr.thoroughfare.trim()
                    fullAddr.isNotEmpty() -> fullAddr.substringBefore(",").trim()
                    else -> trimmed
                }
                out.add(
                    mapOf(
                        "name" to name,
                        "address" to fullAddr,
                        "lat" to addr.latitude,
                        "lng" to addr.longitude,
                        "countryCode" to (addr.countryCode ?: ""),
                    )
                )
            }
            return out
        }

        geocoderExecutor.execute {
            try {
                val geocoder = Geocoder(context, Locale("vi", "VN"))
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    var delivered = false
                    val listener = Geocoder.GeocodeListener { list ->
                        if (delivered) return@GeocodeListener
                        delivered = true
                        val mapped = toMaps(list)
                        mainHandler.post { callback(mapped) }
                    }
                    if (hasBounds) {
                        geocoder.getFromLocationName(
                            trimmed,
                            limit,
                            lowerLeftLat!!,
                            lowerLeftLng!!,
                            upperRightLat!!,
                            upperRightLng!!,
                            listener
                        )
                    } else {
                        geocoder.getFromLocationName(trimmed, limit, listener)
                    }
                    mainHandler.postDelayed({
                        if (!delivered) {
                            delivered = true
                            callback(emptyList())
                        }
                    }, 4000L)
                } else {
                    @Suppress("DEPRECATION")
                    val list = if (hasBounds) {
                        geocoder.getFromLocationName(
                            trimmed,
                            limit,
                            lowerLeftLat!!,
                            lowerLeftLng!!,
                            upperRightLat!!,
                            upperRightLng!!
                        )
                    } else {
                        geocoder.getFromLocationName(trimmed, limit)
                    }
                    val mapped = toMaps(list)
                    mainHandler.post { callback(mapped) }
                }
            } catch (_: Exception) {
                mainHandler.post { callback(emptyList()) }
            }
        }
    }
}

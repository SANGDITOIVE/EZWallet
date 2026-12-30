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
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.google.android.gms.tasks.CancellationTokenSource
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Foreground location & best-effort reverse geocoding helper for FinaMap.
 *
 * Uses Google Play Services `FusedLocationProviderClient` when available for
 * Google Maps-grade accuracy (matching MapLibre's LocationEngine), and falls
 * back cleanly to Android `LocationManager` (`FUSED_PROVIDER` on Android 12+
 * or accuracy-filtered `GPS_PROVIDER` + `NETWORK_PROVIDER`) on de-Googled devices.
 */
object FinaMapLocationManager {
    const val REQUEST_CODE_LOCATION = 42081
    const val REQUEST_CODE_BG_LOCATION = 42083
    private val geocoderExecutor = Executors.newSingleThreadExecutor()

    fun isPlayServicesAvailable(context: Context): Boolean {
        return try {
            GoogleApiAvailability.getInstance()
                .isGooglePlayServicesAvailable(context.applicationContext) == ConnectionResult.SUCCESS
        } catch (_: Throwable) {
            false
        }
    }

    fun isValidFix(loc: Location?): Boolean {
        if (loc == null) return false
        if (!loc.latitude.isFinite() || !loc.longitude.isFinite()) return false
        if (loc.latitude == 0.0 && loc.longitude == 0.0) return false
        return true
    }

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
        val appCtx = context.applicationContext
        val safeTimeout = timeoutMs.coerceIn(1500L, 12000L)
        val mainHandler = Handler(Looper.getMainLooper())
        var completed = false

        fun finish(loc: Location?) {
            if (completed) return
            completed = true
            if (!isValidFix(loc)) {
                callback(null)
            } else {
                val valid = loc!!
                callback(
                    mapOf(
                        "lat" to valid.latitude,
                        "lng" to valid.longitude,
                        "accuracy" to valid.accuracy.toDouble(),
                        "capturedAtMs" to (if (valid.time > 0) valid.time else System.currentTimeMillis()),
                        "provider" to (valid.provider ?: "unknown"),
                    )
                )
            }
        }

        val lm = appCtx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager

        // Inspect cached last-known location across providers first (prefer fresh <= 60s, accurate <= 30m).
        var bestCached: Location? = null
        if (lm != null) {
            val providers = listOfNotNull(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) LocationManager.FUSED_PROVIDER else null,
                if (hasFinePermission(appCtx)) LocationManager.GPS_PROVIDER else null,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.PASSIVE_PROVIDER
            )
            for (p in providers) {
                try {
                    val loc = lm.getLastKnownLocation(p) ?: continue
                    if (!isValidFix(loc)) continue
                    val ageMs = System.currentTimeMillis() - loc.time
                    if (ageMs <= 10 * 60_000L && loc.accuracy <= 100f &&
                        (bestCached == null || loc.accuracy < bestCached!!.accuracy)
                    ) {
                        bestCached = loc
                    }
                } catch (_: Exception) {
                }
            }
        }

        fun runLocationManagerFallback() {
            if (completed) return
            if (lm == null) {
                finish(bestCached)
                return
            }

            var bestFix: Location? = bestCached
            val listener = object : LocationListener {
                override fun onLocationChanged(location: Location) {
                    if (completed || !isValidFix(location)) return
                    val currentBest = bestFix
                    val currentAge = currentBest?.let { System.currentTimeMillis() - it.time } ?: Long.MAX_VALUE
                    if (currentBest == null || currentAge > 60_000L || location.accuracy <= currentBest.accuracy) {
                        bestFix = location
                    }
                    // Finish early only for accurate fixes; never abort GPS on a coarse network fix!
                    val isAccurateEnough = location.accuracy <= 30f ||
                        (location.provider == LocationManager.GPS_PROVIDER && location.accuracy <= 50f)
                    if (isAccurateEnough) {
                        try {
                            lm.removeUpdates(this)
                        } catch (_: Exception) {
                        }
                        finish(bestFix)
                    }
                }

                @Deprecated("Deprecated in Java")
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                override fun onProviderEnabled(provider: String) {}
                override fun onProviderDisabled(provider: String) {}
            }

            var requested = false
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
                        0L,
                        0f,
                        listener,
                        Looper.getMainLooper()
                    )
                    requested = true
                } catch (_: Exception) {
                }
            }
            for (p in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
                try {
                    if (p == LocationManager.GPS_PROVIDER && !hasFinePermission(appCtx)) continue
                    if (!lm.isProviderEnabled(p)) continue
                    lm.requestLocationUpdates(p, 0L, 0f, listener, Looper.getMainLooper())
                    requested = true
                } catch (_: Exception) {
                }
            }

            if (!requested) {
                finish(bestFix)
                return
            }

            mainHandler.postDelayed({
                try {
                    lm.removeUpdates(listener)
                } catch (_: Exception) {
                }
                finish(bestFix)
            }, safeTimeout)
        }

        // Primary path: Google Play Services FusedLocationProviderClient.
        if (isPlayServicesAvailable(appCtx)) {
            try {
                val fusedClient = LocationServices.getFusedLocationProviderClient(appCtx)
                val cts = CancellationTokenSource()
                val timeoutRunnable = Runnable {
                    cts.cancel()
                    finish(bestCached)
                }
                mainHandler.postDelayed(timeoutRunnable, safeTimeout)

                fusedClient.lastLocation
                    .addOnSuccessListener { lastLoc ->
                        if (completed) return@addOnSuccessListener
                        if (isValidFix(lastLoc)) {
                            val ageMs = System.currentTimeMillis() - lastLoc!!.time
                            if (ageMs <= 60_000L && lastLoc.accuracy <= 30f) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                cts.cancel()
                                finish(lastLoc)
                                return@addOnSuccessListener
                            }
                            if (bestCached == null || lastLoc.accuracy < bestCached!!.accuracy) {
                                bestCached = lastLoc
                            }
                        }
                        val priority = if (hasFinePermission(appCtx)) {
                            Priority.PRIORITY_HIGH_ACCURACY
                        } else {
                            Priority.PRIORITY_BALANCED_POWER_ACCURACY
                        }
                        fusedClient.getCurrentLocation(priority, cts.token)
                            .addOnSuccessListener { fresh ->
                                if (isValidFix(fresh)) {
                                    mainHandler.removeCallbacks(timeoutRunnable)
                                    finish(fresh)
                                } else if (priority == Priority.PRIORITY_HIGH_ACCURACY) {
                                    // Indoors HIGH_ACCURACY can return null; try BALANCED before falling back.
                                    fusedClient.getCurrentLocation(
                                        Priority.PRIORITY_BALANCED_POWER_ACCURACY,
                                        cts.token
                                    )
                                        .addOnSuccessListener { balanced ->
                                            mainHandler.removeCallbacks(timeoutRunnable)
                                            if (isValidFix(balanced)) {
                                                finish(balanced)
                                            } else if (bestCached != null) {
                                                finish(bestCached)
                                            } else {
                                                runLocationManagerFallback()
                                            }
                                        }
                                        .addOnFailureListener {
                                            mainHandler.removeCallbacks(timeoutRunnable)
                                            if (bestCached != null) finish(bestCached) else runLocationManagerFallback()
                                        }
                                } else if (bestCached != null) {
                                    mainHandler.removeCallbacks(timeoutRunnable)
                                    finish(bestCached)
                                } else {
                                    mainHandler.removeCallbacks(timeoutRunnable)
                                    runLocationManagerFallback()
                                }
                            }
                            .addOnFailureListener {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                runLocationManagerFallback()
                            }
                    }
                    .addOnFailureListener {
                        mainHandler.removeCallbacks(timeoutRunnable)
                        cts.cancel()
                        runLocationManagerFallback()
                    }
                return
            } catch (_: Throwable) {
                // Fall through to Android LocationManager on de-Googled / broken GMS builds.
            }
        }

        // If cached fix is already very fresh & accurate, return immediately on fallback devices.
        if (bestCached != null) {
            val ageMs = System.currentTimeMillis() - bestCached!!.time
            if (ageMs <= 60_000L && bestCached!!.accuracy <= 30f) {
                finish(bestCached)
                return
            }
        }
        runLocationManagerFallback()
    }

    private fun addressToReverseMap(addr: android.location.Address): Map<String, String> {
        return mapOf(
            "name" to (addr.featureName ?: addr.thoroughfare ?: ""),
            "address" to (addr.getAddressLine(0) ?: ""),
            "subThoroughfare" to (addr.subThoroughfare ?: ""),
            "thoroughfare" to (addr.thoroughfare ?: ""),
            "subLocality" to (addr.subLocality ?: ""),
            "locality" to (addr.locality ?: ""),
            "subAdminArea" to (addr.subAdminArea ?: ""),
            "adminArea" to (addr.adminArea ?: ""),
            "featureName" to (addr.featureName ?: ""),
        )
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
                        val map = list.firstOrNull()?.let { addressToReverseMap(it) }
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
                    val map = list?.firstOrNull()?.let { addressToReverseMap(it) }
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

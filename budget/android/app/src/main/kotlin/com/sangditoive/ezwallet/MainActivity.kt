package com.sangditoive.ezwallet

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.CalendarContract
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.sangditoive.ezwallet.finamap.FinaMapBackgroundTracker
import com.sangditoive.ezwallet.finamap.FinaMapDeviceStore
import com.sangditoive.ezwallet.finamap.FinaMapLiveSensorManager
import com.sangditoive.ezwallet.finamap.FinaMapLocationManager
import com.sangditoive.ezwallet.finamap.FinaMapTrackingService
import com.sangditoive.ezwallet.finamap.NativeLocationBufferStore
import com.sangditoive.ezwallet.plugins.PluginPaths
import com.sangditoive.ezwallet.plugins.PluginSandboxWebView
import com.sangditoive.ezwallet.plugins.PluginSandboxWebViewFactory
import com.sangditoive.ezwallet.plugins.PluginSignatureVerifier
import com.sangditoive.ezwallet.plugins.PluginWebViewSupport
import com.sangditoive.ezwallet.widgets.*
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL_NATIVE_QUEUE = "com.sangditoive.ezwallet/v2_native_queue"
        private const val CHANNEL_SHARE_INTENT = "com.sangditoive.ezwallet/v2_share_intent"
        private const val CHANNEL_IN_APP_UPDATE = "com.sangditoive.ezwallet/v2_in_app_update"
        private const val CHANNEL_WIDGETS = "com.sangditoive.ezwallet/v2_widgets"
        private const val CHANNEL_HAPTICS = "com.sangditoive.ezwallet/haptics"
        private const val CHANNEL_APP_ICON = "com.sangditoive.ezwallet/v2_app_icon"
        private const val CHANNEL_WINDOW_INSETS = "com.sangditoive.ezwallet/window_insets"
        private const val CHANNEL_PLUGIN_HOST = "com.sangditoive.ezwallet/plugin_host"
        private const val CHANNEL_FINAMAP = "com.sangditoive.ezwallet/finamap"
        private const val CHANNEL_CALENDAR = "com.sangditoive.ezwallet/calendar"
    }

    private var nativeQueueChannel: MethodChannel? = null
    private var finamapChannel: MethodChannel? = null
    private var pendingLocationPermResult: MethodChannel.Result? = null

    private fun getVibratorCompat(): Vibrator? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val mgr = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                mgr?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun playNativeHaptic(type: String, intensity: String): Boolean {
        val vibrator = getVibratorCompat() ?: return false
        if (!vibrator.hasVibrator()) return false

        val level = when (intensity) {
            "light" -> 0
            "normal" -> 1
            "strong" -> 2
            else -> 0
        }

        val timings: LongArray
        val amplitudes: IntArray
        when (type) {
            "select", "drag" -> {
                val ms = longArrayOf(12, 18, 28)[level]
                val amp = intArrayOf(55, 125, 215)[level]
                timings = longArrayOf(0, ms)
                amplitudes = intArrayOf(0, amp)
            }
            "tap", "toggle" -> {
                val ms = longArrayOf(16, 26, 40)[level]
                val amp = intArrayOf(65, 145, 235)[level]
                timings = longArrayOf(0, ms)
                amplitudes = intArrayOf(0, amp)
            }
            "snap" -> {
                val ms = longArrayOf(12, 16, 22)[level]
                val amp = intArrayOf(85, 175, 255)[level]
                timings = longArrayOf(0, ms)
                amplitudes = intArrayOf(0, amp)
            }
            "press" -> {
                val ms = longArrayOf(20, 34, 54)[level]
                val amp = intArrayOf(85, 175, 255)[level]
                timings = longArrayOf(0, ms)
                amplitudes = intArrayOf(0, amp)
            }
            "warning" -> {
                val ms = longArrayOf(26, 42, 60)[level]
                val amp = intArrayOf(105, 185, 255)[level]
                timings = longArrayOf(0, ms)
                amplitudes = intArrayOf(0, amp)
            }
            "success" -> {
                val d1 = longArrayOf(14, 20, 28)[level]
                val d2 = longArrayOf(22, 32, 48)[level]
                val a1 = intArrayOf(55, 125, 190)[level]
                val a2 = intArrayOf(105, 200, 255)[level]
                timings = longArrayOf(0, d1, 65, d2)
                amplitudes = intArrayOf(0, a1, 0, a2)
            }
            "error" -> {
                val d1 = longArrayOf(22, 32, 48)[level]
                val d2 = longArrayOf(26, 38, 56)[level]
                val a1 = intArrayOf(110, 190, 255)[level]
                val a2 = intArrayOf(125, 215, 255)[level]
                timings = longArrayOf(0, d1, 80, d2)
                amplitudes = intArrayOf(0, a1, 0, a2)
            }
            else -> return false
        }

        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = if (timings.size == 2) {
                    val amp = if (vibrator.hasAmplitudeControl()) {
                        amplitudes[1]
                    } else {
                        VibrationEffect.DEFAULT_AMPLITUDE
                    }
                    VibrationEffect.createOneShot(timings[1], amp)
                } else {
                    if (vibrator.hasAmplitudeControl()) {
                        VibrationEffect.createWaveform(timings, amplitudes, -1)
                    } else {
                        VibrationEffect.createWaveform(timings, -1)
                    }
                }
                vibrator.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                if (timings.size == 2) {
                    vibrator.vibrate(timings[1])
                } else {
                    vibrator.vibrate(timings, -1)
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        AppIconManager.applyPreCreateTheme(this)
        super.onCreate(savedInstanceState)
        AppIconManager.applySplashScreenTheme(this)
        ShareIntentHandler.handleIntent(applicationContext, intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        ShareIntentHandler.handleIntent(applicationContext, intent)
    }

    private fun isListenerEnabled(): Boolean {
        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners"
        ) ?: ""
        val matchedSetting = enabledListeners.split(":").any { entry ->
            val cn = ComponentName.unflattenFromString(entry.trim())
            cn != null &&
                cn.packageName == packageName &&
                (cn.className == FinanceNotificationListener::class.java.name ||
                    cn.className.endsWith(".FinanceNotificationListener"))
        }
        val matchedPackages = NotificationManagerCompat
            .getEnabledListenerPackages(applicationContext)
            .contains(packageName)
        return matchedSetting || matchedPackages
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val shareChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_SHARE_INTENT)
        shareChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumePendingSharedImages" -> {
                    result.success(ShareIntentHandler.consumePending())
                }
                "consumePendingSharedTexts" -> {
                    result.success(ShareIntentHandler.consumePendingTexts())
                }
                else -> result.notImplemented()
            }
        }
        ShareIntentHandler.attachChannel(shareChannel)

        val channel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NATIVE_QUEUE)
        nativeQueueChannel = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "readPendingNotifications" -> {
                        result.success(NativePendingQueueStore.readAll(applicationContext))
                    }
                    "ackPendingNotifications" -> {
                        val ids = (call.argument<List<String>>("ids") ?: emptyList()).toSet()
                        NativePendingQueueStore.acknowledgeIds(applicationContext, ids)
                        result.success(true)
                    }
                    "enqueueSimulatedNotification" -> {
                        val pkg = call.argument<String>("packageName") ?: "com.vnpay.bidv"
                        val title = call.argument<String>("title") ?: ""
                        val body = call.argument<String>("body") ?: ""
                        val postedAtMs = call.argument<Number>("postedAtMs")?.toLong()
                            ?: System.currentTimeMillis()
                        val notify = call.argument<Boolean>("notify") ?: true
                        val accepted = NativePendingQueueStore.enqueue(
                            context = applicationContext,
                            packageName = pkg,
                            title = title,
                            rawText = body,
                            postedAtMs = postedAtMs
                        )
                        if (accepted && notify) {
                            FinanceNotificationListener.notifyFlutterNewNotification()
                        }
                        result.success(accepted)
                    }
                    "isNotificationListenerEnabled" -> {
                        result.success(isListenerEnabled())
                    }
                    "isMicrophonePermissionGranted" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }
                    "getAndroidPermissionStatuses" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            pm?.isIgnoringBatteryOptimizations(packageName) == true
                        } else {
                            true
                        }
                        val isPowerSave = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                            pm?.isPowerSaveMode == true
                        } else {
                            false
                        }
                        val postNotifications = NotificationManagerCompat
                            .from(applicationContext)
                            .areNotificationsEnabled()
                        result.success(
                            mapOf(
                                "notificationListenerEnabled" to isListenerEnabled(),
                                "ignoringBatteryOptimizations" to ignoringBattery,
                                "isPowerSaveMode" to isPowerSave,
                                "postNotificationsEnabled" to postNotifications,
                                "androidSdkInt" to Build.VERSION.SDK_INT,
                                "manufacturer" to (Build.MANUFACTURER ?: "")
                            )
                        )
                    }
                    "isPowerSaveMode" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val isPowerSave = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                            pm?.isPowerSaveMode == true
                        } else {
                            false
                        }
                        result.success(isPowerSave)
                    }
                    "openNotificationListenerSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    "openBatteryOptimizationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            } else {
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null)
                                )
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        } catch (_: Exception) {
                            try {
                                val fallback = Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null)
                                )
                                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(fallback)
                            } catch (_: Exception) {}
                        }
                        result.success(true)
                    }
                    "openAppDetailsSettings" -> {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null)
                        )
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    "openAutoStartSettings" -> {
                        val candidates = listOf(
                            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
                            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
                            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
                            ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                            ComponentName("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
                            ComponentName("com.asus.mobilemanager", "com.asus.mobilemanager.MainActivity")
                        )
                        var launched = false
                        for (component in candidates) {
                            try {
                                val intent = Intent().apply {
                                    this.component = component
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                if (packageManager.resolveActivity(intent, 0) != null) {
                                    startActivity(intent)
                                    launched = true
                                    break
                                }
                            } catch (_: Exception) {
                            }
                        }
                        if (!launched) {
                            try {
                                val fallback = Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null)
                                )
                                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(fallback)
                            } catch (_: Exception) {
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        FinanceNotificationListener.attachChannel(channel)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_IN_APP_UPDATE)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canRequestPackageInstalls" -> {
                        result.success(ApkUpdater.canRequestPackageInstalls(applicationContext))
                    }
                    "openInstallPermissionSettings" -> {
                        result.success(ApkUpdater.openInstallPermissionSettings(applicationContext))
                    }
                    "installApk" -> {
                        val filePath = call.argument<String>("filePath") ?: ""
                        result.success(ApkUpdater.installApk(applicationContext, filePath))
                    }
                    "getInstalledVersion" -> {
                        result.success(ApkUpdater.getInstalledVersion(applicationContext))
                    }
                    else -> result.notImplemented()
                }
            }

        EzWidgetWorkScheduler.ensureScheduled(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_HAPTICS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val type = call.argument<String>("type") ?: "tap"
                        val intensity = call.argument<String>("intensity") ?: "light"
                        result.success(playNativeHaptic(type, intensity))
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_CALENDAR)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "insertEvent" -> {
                        try {
                            val title = call.argument<String>("title") ?: ""
                            val description = call.argument<String>("description") ?: ""
                            val startMs = call.argument<Number>("startEpochMs")?.toLong()
                                ?: System.currentTimeMillis()
                            val endMs = call.argument<Number>("endEpochMs")?.toLong()
                                ?: (startMs + 3600_000L)
                            val allDay = call.argument<Boolean>("allDay") ?: true
                            val intent = Intent(Intent.ACTION_INSERT).apply {
                                data = CalendarContract.Events.CONTENT_URI
                                putExtra(CalendarContract.Events.TITLE, title)
                                putExtra(CalendarContract.Events.DESCRIPTION, description)
                                putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMs)
                                putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMs)
                                putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, allDay)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_WINDOW_INSETS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getWindowInsets" -> {
                        val insets = ViewCompat.getRootWindowInsets(window.decorView)
                        val density = resources.displayMetrics.density.takeIf { it > 0f } ?: 1f
                        fun pxToDp(px: Int): Double = px.toDouble() / density.toDouble()

                        if (insets == null) {
                            result.success(null)
                        } else {
                            val sysBars = insets.getInsets(
                                WindowInsetsCompat.Type.systemBars() or
                                    WindowInsetsCompat.Type.displayCutout() or
                                    WindowInsetsCompat.Type.captionBar()
                            )
                            val tappable = insets.getInsets(WindowInsetsCompat.Type.tappableElement())
                            val navBars = insets.getInsets(WindowInsetsCompat.Type.navigationBars())
                            val caption = insets.getInsets(WindowInsetsCompat.Type.captionBar())
                            val gestures = insets.getInsets(WindowInsetsCompat.Type.systemGestures())
                            val ime = insets.getInsets(WindowInsetsCompat.Type.ime())
                            result.success(
                                mapOf(
                                    "top" to pxToDp(sysBars.top),
                                    "bottom" to pxToDp(maxOf(sysBars.bottom, tappable.bottom, navBars.bottom, caption.bottom)),
                                    "left" to pxToDp(sysBars.left),
                                    "right" to pxToDp(sysBars.right),
                                    "tappableBottom" to pxToDp(tappable.bottom),
                                    "navigationBarBottom" to pxToDp(navBars.bottom),
                                    "captionBottom" to pxToDp(caption.bottom),
                                    "systemGestureBottom" to pxToDp(gestures.bottom),
                                    "imeBottom" to pxToDp(ime.bottom)
                                )
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_APP_ICON)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCurrentIcon" -> {
                        result.success(AppIconManager.getCurrentEnabledIcon(applicationContext))
                    }
                    "setAppIcon" -> {
                        val iconId = call.argument<String>("iconId") ?: AppIconManager.ICON_CLASSIC_BLUE
                        result.success(AppIconManager.setAppIcon(this, iconId))
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_WIDGETS)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "refreshAllWidgets" -> {
                        EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(applicationContext)
                        result.success(true)
                    }
                    "renderWidgetPreview" -> {
                        val typeId = call.argument<String>("widgetType")
                        val type = EzWidgetType.fromId(typeId) ?: EzWidgetType.NET_WORTH
                        val theme = EzWidgetTheme.fromId(call.argument<String>("theme"))
                        val widthDp = call.argument<Number>("widthDp")?.toInt() ?: 160
                        val heightDp = call.argument<Number>("heightDp")?.toInt() ?: 160
                        val hideAmounts = call.argument<Boolean>("hideAmounts") ?: false
                        val goalPk = call.argument<String>("goalPk")
                        val trendMonths = call.argument<Number>("trendMonths")?.toInt() ?: 6
                        val cfg = EzWidgetConfig(theme, hideAmounts, goalPk, trendMonths)
                        Thread {
                            try {
                                val snapshot = EzWidgetSnapshot.load(applicationContext)
                                val bytes = EzWidgetCanvasRenderer.renderPngBytes(
                                    applicationContext,
                                    type,
                                    cfg,
                                    snapshot,
                                    widthDp,
                                    heightDp
                                )
                                runOnUiThread { result.success(bytes) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("RENDER_ERR", e.message, null) }
                            }
                        }.start()
                    }
                    "requestPinWidget" -> {
                        val providerClass = call.argument<String>("providerClass") ?: ""
                        val theme = EzWidgetTheme.fromId(call.argument<String>("theme"))
                        val hideAmounts = call.argument<Boolean>("hideAmounts") ?: false
                        val goalPk = call.argument<String>("goalPk")
                        val trendMonths = call.argument<Number>("trendMonths")?.toInt() ?: 6
                        val cfg = EzWidgetConfig(theme, hideAmounts, goalPk, trendMonths)
                        val ok = EzWidgetRemoteViewsHelper.requestPinWidget(
                            applicationContext,
                            providerClass,
                            cfg
                        )
                        result.success(ok)
                    }
                    "configureAiBriefSchedule" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val morningHour = call.argument<Number>("morningHour")?.toInt() ?: 7
                        val morningMinute = call.argument<Number>("morningMinute")?.toInt() ?: 30
                        val eveningHour = call.argument<Number>("eveningHour")?.toInt() ?: 20
                        val eveningMinute = call.argument<Number>("eveningMinute")?.toInt() ?: 0
                        com.sangditoive.ezwallet.widgets.EzWidgetWorkScheduler.configureAiBriefSchedule(
                            context = applicationContext,
                            enabled = enabled,
                            morningHour = morningHour,
                            morningMinute = morningMinute,
                            eveningHour = eveningHour,
                            eveningMinute = eveningMinute
                        )
                        result.success(true)
                    }
                    "cancelAiBriefSchedule" -> {
                        com.sangditoive.ezwallet.widgets.EzWidgetWorkScheduler.cancelAiBriefSchedule(
                            applicationContext
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        flutterEngine
            .platformViewsController
            .registry
            .registerViewFactory(
                PluginSandboxWebView.VIEW_TYPE,
                PluginSandboxWebViewFactory(flutterEngine.dartExecutor.binaryMessenger)
            )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_PLUGIN_HOST)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPluginsRootDir" -> {
                        result.success(PluginPaths.getPluginsRootDir(applicationContext).canonicalPath)
                    }
                    "checkWebViewSupport" -> {
                        result.success(PluginWebViewSupport.checkSupport(applicationContext))
                    }
                    "verifyEcdsaP256" -> {
                        val publicKeySpkiBase64 = call.argument<String>("publicKeySpkiBase64") ?: ""
                        val payloadBytes = call.argument<ByteArray>("payloadBytes") ?: ByteArray(0)
                        val signatureDerBase64 = call.argument<String>("signatureDerBase64") ?: ""
                        result.success(
                            PluginSignatureVerifier.verifyEcdsaP256(
                                publicKeySpkiBase64 = publicKeySpkiBase64,
                                payloadBytes = payloadBytes,
                                signatureDerBase64 = signatureDerBase64
                            )
                        )
                    }
                    "readDebugBundledAsset" -> {
                        val isDebuggable =
                            (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0
                        if (!isDebuggable) {
                            result.success(null)
                        } else {
                            val assetName = call.argument<String>("assetName") ?: ""
                            if (assetName.isEmpty() || assetName.contains("..") || assetName.contains("/")) {
                                result.success(null)
                            } else {
                                try {
                                    val bytes = applicationContext.assets.open(assetName).use { it.readBytes() }
                                    result.success(bytes)
                                } catch (_: Exception) {
                                    result.success(null)
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        val fmChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_FINAMAP)
        finamapChannel = fmChannel
        FinaMapTrackingService.onFixCaptured = { fix ->
            runOnUiThread {
                fmChannel.invokeMethod("onLocationFix", fix)
            }
        }
        fmChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPermissionStatus" -> {
                    result.success(FinaMapLocationManager.getPermissionStatus(applicationContext))
                }
                "requestForegroundPermission" -> {
                    if (FinaMapLocationManager.hasAnyLocationPermission(applicationContext)) {
                        result.success(FinaMapLocationManager.getPermissionStatus(applicationContext))
                    } else {
                        pendingLocationPermResult = result
                        FinaMapLocationManager.requestForegroundPermission(this)
                    }
                }
                "requestBackgroundPermission" -> {
                    if (FinaMapLocationManager.hasBackgroundPermission(applicationContext)) {
                        result.success(FinaMapLocationManager.getPermissionStatus(applicationContext))
                    } else if (!FinaMapLocationManager.hasAnyLocationPermission(applicationContext)) {
                        result.success(FinaMapLocationManager.getPermissionStatus(applicationContext))
                    } else {
                        pendingLocationPermResult = result
                        FinaMapLocationManager.requestBackgroundPermission(this)
                    }
                }
                "openAppLocationSettings" -> {
                    FinaMapLocationManager.openAppLocationSettings(this)
                    result.success(true)
                }
                "startLivePreview" -> {
                    val started = FinaMapLiveSensorManager.start(
                        context = applicationContext,
                        onLocation = { fix ->
                            runOnUiThread { fmChannel.invokeMethod("onLiveLocation", fix) }
                        },
                        onHeading = { deg ->
                            runOnUiThread { fmChannel.invokeMethod("onHeadingUpdate", deg) }
                        }
                    )
                    result.success(started)
                }
                "stopLivePreview" -> {
                    FinaMapLiveSensorManager.stop()
                    result.success(true)
                }
                "getCurrentLocation" -> {
                    val timeoutMs = call.argument<Number>("timeoutMs")?.toLong() ?: 6000L
                    FinaMapLocationManager.getCurrentLocation(applicationContext, timeoutMs) { loc ->
                        runOnUiThread { result.success(loc) }
                    }
                }
                "reverseGeocode" -> {
                    val lat = call.argument<Double>("lat") ?: 0.0
                    val lng = call.argument<Double>("lng") ?: 0.0
                    FinaMapLocationManager.reverseGeocode(applicationContext, lat, lng) { info ->
                        runOnUiThread { result.success(info) }
                    }
                }
                "forwardGeocode" -> {
                    val query = call.argument<String>("query") ?: ""
                    val llLat = call.argument<Double>("lowerLeftLat")
                    val llLng = call.argument<Double>("lowerLeftLng")
                    val urLat = call.argument<Double>("upperRightLat")
                    val urLng = call.argument<Double>("upperRightLng")
                    val maxResults = call.argument<Int>("maxResults") ?: 8
                    FinaMapLocationManager.forwardGeocode(
                        context = applicationContext,
                        query = query,
                        lowerLeftLat = llLat,
                        lowerLeftLng = llLng,
                        upperRightLat = urLat,
                        upperRightLng = urLng,
                        maxResults = maxResults
                    ) { hits ->
                        runOnUiThread { result.success(hits) }
                    }
                }
                "getDeviceState" -> {
                    result.success(
                        FinaMapDeviceStore.snapshot(
                            context = applicationContext,
                            liveServiceRunning = FinaMapTrackingService.isRunning
                        )
                    )
                }
                "resetDeviceId" -> {
                    result.success(FinaMapDeviceStore.resetDeviceId(applicationContext))
                }
                "setBgTrackingEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    FinaMapDeviceStore.setBgTrackingEnabled(applicationContext, enabled)
                    val active = FinaMapBackgroundTracker.syncRegistration(applicationContext)
                    result.success(active)
                }
                "startTrackingSession" -> {
                    val started = FinaMapTrackingService.start(applicationContext)
                    result.success(started)
                }
                "stopTrackingSession" -> {
                    FinaMapTrackingService.stop(applicationContext)
                    result.success(true)
                }
                "drainBufferedLocations" -> {
                    result.success(NativeLocationBufferStore.readAll(applicationContext))
                }
                "ackBufferedLocations" -> {
                    val ids = (call.argument<List<String>>("ids") ?: emptyList()).toSet()
                    NativeLocationBufferStore.acknowledgeIds(applicationContext, ids)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == FinaMapLocationManager.REQUEST_CODE_LOCATION ||
            requestCode == FinaMapLocationManager.REQUEST_CODE_BG_LOCATION
        ) {
            val cb = pendingLocationPermResult
            pendingLocationPermResult = null
            cb?.success(FinaMapLocationManager.getPermissionStatus(applicationContext))
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        FinaMapLiveSensorManager.stop()
        FinaMapTrackingService.onFixCaptured = null
        finamapChannel = null
        FinanceNotificationListener.detachChannel(nativeQueueChannel)
        nativeQueueChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        FinaMapLiveSensorManager.stop()
        FinaMapTrackingService.onFixCaptured = null
        finamapChannel = null
        FinanceNotificationListener.detachChannel(nativeQueueChannel)
        nativeQueueChannel = null
        super.onDestroy()
    }
}

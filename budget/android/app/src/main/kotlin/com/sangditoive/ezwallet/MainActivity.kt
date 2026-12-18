package com.sangditoive.ezwallet

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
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
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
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
                else -> result.notImplemented()
            }
        }
        ShareIntentHandler.attachChannel(shareChannel)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NATIVE_QUEUE)
            .setMethodCallHandler { call, result ->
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
                        val accepted = NativePendingQueueStore.enqueue(
                            context = applicationContext,
                            packageName = pkg,
                            title = title,
                            rawText = body,
                            postedAtMs = postedAtMs
                        )
                        result.success(accepted)
                    }
                    "isNotificationListenerEnabled" -> {
                        result.success(isListenerEnabled())
                    }
                    "getAndroidPermissionStatuses" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            pm?.isIgnoringBatteryOptimizations(packageName) == true
                        } else {
                            true
                        }
                        val postNotifications = NotificationManagerCompat
                            .from(applicationContext)
                            .areNotificationsEnabled()
                        result.success(
                            mapOf(
                                "notificationListenerEnabled" to isListenerEnabled(),
                                "ignoringBatteryOptimizations" to ignoringBattery,
                                "postNotificationsEnabled" to postNotifications,
                                "androidSdkInt" to Build.VERSION.SDK_INT
                            )
                        )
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
                    else -> result.notImplemented()
                }
            }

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
                    else -> result.notImplemented()
                }
            }
    }
}

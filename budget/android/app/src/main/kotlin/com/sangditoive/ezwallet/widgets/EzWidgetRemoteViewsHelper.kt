package com.sangditoive.ezwallet.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import com.sangditoive.ezwallet.MainActivity
import com.sangditoive.ezwallet.R

object EzWidgetRemoteViewsHelper {

    fun updateWidgets(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        providerClassName: String
    ) {
        val type = EzWidgetType.fromProviderClass(providerClassName)
        val snapshot = EzWidgetSnapshot.load(context)

        for (widgetId in appWidgetIds) {
            EzWidgetConfigStore.consumePendingPinIfUnconfigured(context, widgetId, providerClassName)
            val config = EzWidgetConfigStore.load(context, widgetId)
            val options = runCatching { appWidgetManager.getAppWidgetOptions(widgetId) }.getOrNull()
            val (widthDp, heightDp) = resolveWidgetDpSize(options, type, providerClassName)

            val delivered = runCatching {
                val bitmap = EzWidgetCanvasRenderer.renderBitmap(
                    context = context,
                    type = type,
                    config = config,
                    snapshot = snapshot,
                    widthDp = widthDp,
                    heightDp = heightDp,
                    maxPixels = EzWidgetCanvasRenderer.MAX_REMOTEVIEWS_PIXELS
                )
                val views = buildRemoteViews(context, type, providerClassName, bitmap, widgetId)
                appWidgetManager.updateAppWidget(widgetId, views)
            }.isSuccess

            if (!delivered) {
                runCatching {
                    val compactBitmap = EzWidgetCanvasRenderer.renderBitmap(
                        context = context,
                        type = type,
                        config = config,
                        snapshot = snapshot,
                        widthDp = widthDp,
                        heightDp = heightDp,
                        maxPixels = 65_000f
                    )
                    val compactViews = buildRemoteViews(context, type, providerClassName, compactBitmap, widgetId)
                    appWidgetManager.updateAppWidget(widgetId, compactViews)
                }
            }
        }
    }

    private fun resolveWidgetDpSize(
        options: Bundle?,
        type: EzWidgetType,
        providerClassName: String
    ): Pair<Int, Int> {
        val defaultCellsW = if (providerClassName.endsWith("NetWorthPlusWidgetProvider")) 3 else type.cellsW
        val defaultW = (defaultCellsW * 82).coerceAtLeast(76)
        val defaultH = (type.cellsH * 82).coerceAtLeast(76)
        if (options == null) return Pair(defaultW, defaultH)

        val minW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val maxH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        val minH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val maxW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0)

        val resolvedW = if (minW > 0 && maxW > 0) ((minW + maxW) / 2) else if (minW > 0) minW else defaultW
        val resolvedH = if (minH > 0 && maxH > 0) ((minH + maxH) / 2) else if (minH > 0) minH else defaultH
        return Pair(resolvedW.coerceAtLeast(68), resolvedH.coerceAtLeast(68))
    }

    private fun buildRemoteViews(
        context: Context,
        type: EzWidgetType,
        providerClassName: String,
        bitmap: android.graphics.Bitmap,
        widgetId: Int
    ): RemoteViews {
        val layoutId = when {
            type == EzWidgetType.SHORTCUTS -> R.layout.ez_widget_host_shortcuts
            type == EzWidgetType.DASHBOARD -> R.layout.ez_widget_host_dashboard
            else -> R.layout.ez_widget_host_single
        }

        val views = RemoteViews(context.packageName, layoutId)
        views.setImageViewBitmap(R.id.ez_widget_bitmap, bitmap)

        when (type) {
            EzWidgetType.SHORTCUTS -> {
                views.setOnClickPendingIntent(
                    R.id.ez_shortcut_add,
                    launchPendingIntent(context, "addTransactionWidget", widgetId * 10 + 1)
                )
                views.setOnClickPendingIntent(
                    R.id.ez_shortcut_transfer,
                    launchPendingIntent(context, "transferTransactionWidget", widgetId * 10 + 2)
                )
                views.setOnClickPendingIntent(
                    R.id.ez_shortcut_scan,
                    launchPendingIntent(context, "scanReceiptWidget", widgetId * 10 + 3)
                )
            }
            EzWidgetType.DASHBOARD -> {
                views.setOnClickPendingIntent(
                    R.id.ez_dashboard_body,
                    launchPendingIntent(context, "ezwallet://home", widgetId * 10)
                )
                views.setOnClickPendingIntent(
                    R.id.ez_dash_qa_add,
                    launchPendingIntent(context, "addTransactionWidget", widgetId * 10 + 1)
                )
                views.setOnClickPendingIntent(
                    R.id.ez_dash_qa_transfer,
                    launchPendingIntent(context, "transferTransactionWidget", widgetId * 10 + 2)
                )
                views.setOnClickPendingIntent(
                    R.id.ez_dash_qa_goal,
                    launchPendingIntent(context, "ezwallet://goals", widgetId * 10 + 3)
                )
                views.setOnClickPendingIntent(
                    R.id.ez_dash_qa_history,
                    launchPendingIntent(context, "ezwallet://history", widgetId * 10 + 4)
                )
            }
            else -> {
                val uri = if (providerClassName.endsWith("NetWorthPlusWidgetProvider")) {
                    "netWorthLaunchWidget"
                } else {
                    type.tapUri
                }
                views.setOnClickPendingIntent(
                    R.id.ez_widget_container,
                    launchPendingIntent(context, uri, widgetId)
                )
            }
        }
        return views
    }

    private fun launchPendingIntent(context: Context, uriString: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = "es.antonborri.home_widget.action.LAUNCH"
            data = Uri.parse(uriString)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    fun updateAllPlacedWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val allProviders = EzWidgetType.values().map { it.providerClassName }.distinct() +
            "com.sangditoive.ezwallet.NetWorthPlusWidgetProvider"
        for (className in allProviders) {
            runCatching {
                val cn = ComponentName(context, className)
                val ids = manager.getAppWidgetIds(cn)
                if (ids != null && ids.isNotEmpty()) {
                    updateWidgets(context, manager, ids, className)
                }
            }
        }
    }

    fun requestPinWidget(
        context: Context,
        providerClassName: String,
        config: EzWidgetConfig
    ): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(context)
        if (!manager.isRequestPinAppWidgetSupported) return false

        val fullClass = if (providerClassName.contains('.')) {
            providerClassName
        } else {
            "com.sangditoive.ezwallet.$providerClassName"
        }
        EzWidgetConfigStore.savePendingPin(context, fullClass, config)

        val previewBundle = runCatching {
            val type = EzWidgetType.fromProviderClass(fullClass)
            val snapshot = EzWidgetSnapshot.load(context)
            val wDp = (type.cellsW * 82).coerceAtLeast(76)
            val hDp = (type.cellsH * 82).coerceAtLeast(76)
            val previewBmp = EzWidgetCanvasRenderer.renderBitmap(
                context = context,
                type = type,
                config = config,
                snapshot = snapshot,
                widthDp = wDp,
                heightDp = hDp,
                maxPixels = 80_000f
            )
            val previewViews = buildRemoteViews(context, type, fullClass, previewBmp, 0)
            Bundle().apply {
                putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, previewViews)
            }
        }.getOrNull()

        val callbackIntent = Intent(context, EzWidgetPinReceiver::class.java).apply {
            action = "com.sangditoive.ezwallet.ACTION_WIDGET_PINNED"
            putExtra("providerClassName", fullClass)
            putExtra("theme", config.theme.id)
            putExtra("hideAmounts", config.hideAmounts)
            putExtra("goalPk", config.goalPk)
            putExtra("trendMonths", config.trendMonths)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        val callback = PendingIntent.getBroadcast(
            context,
            fullClass.hashCode(),
            callbackIntent,
            flags
        )
        return manager.requestPinAppWidget(ComponentName(context, fullClass), previewBundle, callback)
    }
}

class EzWidgetPinReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        )
        val providerClass = intent.getStringExtra("providerClassName") ?: return
        val cfg = EzWidgetConfig(
            theme = EzWidgetTheme.fromId(intent.getStringExtra("theme")),
            hideAmounts = intent.getBooleanExtra("hideAmounts", false),
            goalPk = intent.getStringExtra("goalPk")?.takeIf { it.isNotEmpty() },
            trendMonths = intent.getIntExtra("trendMonths", 6)
        )
        if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            EzWidgetConfigStore.save(context, appWidgetId, cfg)
            EzWidgetRemoteViewsHelper.updateWidgets(
                context,
                AppWidgetManager.getInstance(context),
                intArrayOf(appWidgetId),
                providerClass
            )
        } else {
            EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(context)
        }
    }
}

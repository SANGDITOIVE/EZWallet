package com.sangditoive.ezwallet.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.sangditoive.ezwallet.MainActivity
import com.sangditoive.ezwallet.R
import kotlin.math.max
import kotlin.math.roundToInt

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

            val delivered = runCatching {
                val multiSizes = extractAppWidgetSizes(options)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && multiSizes != null && multiSizes.isNotEmpty()) {
                    if (multiSizes.size == 1) {
                        val sz = multiSizes[0]
                        val views = buildRemoteViewsForSize(
                            context = context,
                            type = type,
                            providerClassName = providerClassName,
                            config = config,
                            snapshot = snapshot,
                            widthDp = sz.width.roundToInt().coerceAtLeast(56),
                            heightDp = sz.height.roundToInt().coerceAtLeast(56),
                            widgetId = widgetId,
                            chartMaxPixels = EzWidgetCanvasRenderer.MAX_CHART_REMOTEVIEWS_PIXELS
                        )
                        appWidgetManager.updateAppWidget(widgetId, views)
                    } else {
                        val selected = multiSizes.take(4)
                        val perChartMax = (EzWidgetCanvasRenderer.MAX_CHART_REMOTEVIEWS_PIXELS / selected.size.coerceAtMost(2))
                            .coerceAtLeast(EzWidgetCanvasRenderer.COMPACT_CHART_PIXELS)
                        val sizeMap = LinkedHashMap<SizeF, RemoteViews>(selected.size)
                        for (sz in selected) {
                            sizeMap[sz] = buildRemoteViewsForSize(
                                context = context,
                                type = type,
                                providerClassName = providerClassName,
                                config = config,
                                snapshot = snapshot,
                                widthDp = sz.width.roundToInt().coerceAtLeast(56),
                                heightDp = sz.height.roundToInt().coerceAtLeast(56),
                                widgetId = widgetId,
                                chartMaxPixels = perChartMax
                            )
                        }
                        appWidgetManager.updateAppWidget(widgetId, RemoteViews(sizeMap))
                    }
                } else {
                    val (widthDp, heightDp) = resolveWidgetDpSize(context, options, type, providerClassName)
                    val views = buildRemoteViewsForSize(
                        context = context,
                        type = type,
                        providerClassName = providerClassName,
                        config = config,
                        snapshot = snapshot,
                        widthDp = widthDp,
                        heightDp = heightDp,
                        widgetId = widgetId,
                        chartMaxPixels = EzWidgetCanvasRenderer.MAX_CHART_REMOTEVIEWS_PIXELS
                    )
                    appWidgetManager.updateAppWidget(widgetId, views)
                }
            }.isSuccess

            if (!delivered) {
                runCatching {
                    val (widthDp, heightDp) = resolveWidgetDpSize(context, options, type, providerClassName)
                    val compactViews = buildRemoteViewsForSize(
                        context = context,
                        type = type,
                        providerClassName = providerClassName,
                        config = config,
                        snapshot = snapshot,
                        widthDp = widthDp,
                        heightDp = heightDp,
                        widgetId = widgetId,
                        chartMaxPixels = EzWidgetCanvasRenderer.COMPACT_CHART_PIXELS
                    )
                    appWidgetManager.updateAppWidget(widgetId, compactViews)
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun extractAppWidgetSizes(options: Bundle?): List<SizeF>? {
        if (options == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                options.getParcelableArrayList(AppWidgetManager.OPTION_APPWIDGET_SIZES, SizeF::class.java)
            } else {
                options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            }
        }.getOrNull()?.takeIf { it.isNotEmpty() }
    }

    private fun resolveWidgetDpSize(
        context: Context,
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

        val isLandscape = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val resolvedW = if (isLandscape) {
            if (maxW > 0) maxW else if (minW > 0) minW else defaultW
        } else {
            if (minW > 0) minW else if (maxW > 0) maxW else defaultW
        }
        val resolvedH = if (isLandscape) {
            if (minH > 0) minH else if (maxH > 0) maxH else defaultH
        } else {
            if (maxH > 0) maxH else if (minH > 0) minH else defaultH
        }
        return Pair(resolvedW.coerceAtLeast(56), resolvedH.coerceAtLeast(56))
    }

    fun buildRemoteViewsForSize(
        context: Context,
        type: EzWidgetType,
        providerClassName: String,
        config: EzWidgetConfig,
        snapshot: EzWidgetSnapshot,
        widthDp: Int,
        heightDp: Int,
        widgetId: Int,
        chartMaxPixels: Float = EzWidgetCanvasRenderer.MAX_CHART_REMOTEVIEWS_PIXELS,
        includePendingIntents: Boolean = true
    ): RemoteViews {
        val layoutId = when (type) {
            EzWidgetType.ADD_TRANSACTION -> R.layout.ez_w_add_tx
            EzWidgetType.TRANSFER -> R.layout.ez_w_transfer
            EzWidgetType.TODAY_SPENDING -> R.layout.ez_w_today_spending
            EzWidgetType.SHORTCUTS -> R.layout.ez_w_shortcuts
            EzWidgetType.NET_WORTH -> R.layout.ez_w_net_worth
            EzWidgetType.INCOME_EXPENSE -> R.layout.ez_w_income_expense
            EzWidgetType.BUDGET -> R.layout.ez_w_budget
            EzWidgetType.CATEGORIES -> R.layout.ez_w_categories
            EzWidgetType.LOANS -> R.layout.ez_w_loans
            EzWidgetType.SAVINGS_GOAL -> R.layout.ez_w_savings_goal
            EzWidgetType.WEEKLY_SPENDING -> R.layout.ez_w_weekly
            EzWidgetType.MONTHLY_TREND -> R.layout.ez_w_monthly_trend
            EzWidgetType.SUBSCRIPTIONS -> R.layout.ez_w_subscriptions
            EzWidgetType.DASHBOARD -> R.layout.ez_w_dashboard
        }

        val views = RemoteViews(context.packageName, layoutId)
        val palette = EzWidgetPalette.forTheme(config.theme)
        applyThemeChrome(views, type, palette)

        when (type) {
            EzWidgetType.ADD_TRANSACTION -> bindAddTx(views, palette, snapshot, widthDp)
            EzWidgetType.TRANSFER -> bindTransfer(views, palette, snapshot, widthDp)
            EzWidgetType.TODAY_SPENDING -> bindTodaySpending(views, palette, snapshot, config, widthDp)
            EzWidgetType.SHORTCUTS -> bindShortcuts(views, palette, snapshot, widthDp, heightDp)
            EzWidgetType.NET_WORTH -> bindNetWorth(views, palette, snapshot, config, widthDp)
            EzWidgetType.INCOME_EXPENSE -> bindIncomeExpense(views, palette, snapshot, config, widthDp)
            EzWidgetType.BUDGET -> bindBudget(context, views, palette, snapshot, config, widthDp, heightDp, chartMaxPixels)
            EzWidgetType.CATEGORIES -> bindCategories(context, views, palette, snapshot, config, widthDp, heightDp, chartMaxPixels)
            EzWidgetType.LOANS -> bindLoans(views, palette, snapshot, config, heightDp)
            EzWidgetType.SAVINGS_GOAL -> bindSavingsGoal(context, views, palette, snapshot, config, widthDp, heightDp, chartMaxPixels)
            EzWidgetType.WEEKLY_SPENDING -> bindWeekly(context, views, palette, snapshot, config, widthDp, heightDp, chartMaxPixels)
            EzWidgetType.MONTHLY_TREND -> bindMonthlyTrend(context, views, palette, snapshot, config, widthDp, heightDp, chartMaxPixels)
            EzWidgetType.SUBSCRIPTIONS -> bindSubscriptions(context, views, palette, snapshot, config, heightDp)
            EzWidgetType.DASHBOARD -> bindDashboard(context, views, palette, snapshot, config, widthDp, heightDp, chartMaxPixels)
        }

        if (includePendingIntents) {
            attachClickIntents(context, views, type, providerClassName, widgetId)
        }
        return views
    }

    private fun attachClickIntents(
        context: Context,
        views: RemoteViews,
        type: EzWidgetType,
        providerClassName: String,
        widgetId: Int
    ) {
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
                    R.id.ez_widget_container,
                    launchPendingIntent(context, "ezwallet://home", widgetId * 10 + 5)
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
    }

    private fun applyThemeChrome(views: RemoteViews, type: EzWidgetType, palette: EzWidgetPalette) {
        val bgRes = when (palette.theme) {
            EzWidgetTheme.MATERIAL -> when (type) {
                EzWidgetType.ADD_TRANSACTION,
                EzWidgetType.WEEKLY_SPENDING -> R.drawable.ez_card_material_yellow
                EzWidgetType.TRANSFER,
                EzWidgetType.SAVINGS_GOAL -> R.drawable.ez_card_material_mint
                EzWidgetType.TODAY_SPENDING,
                EzWidgetType.LOANS -> R.drawable.ez_card_material_lavender
                EzWidgetType.NET_WORTH,
                EzWidgetType.SHORTCUTS,
                EzWidgetType.DASHBOARD -> R.drawable.ez_card_material_blue
                EzWidgetType.BUDGET,
                EzWidgetType.CATEGORIES,
                EzWidgetType.SUBSCRIPTIONS -> R.drawable.ez_card_material_peach
                EzWidgetType.INCOME_EXPENSE,
                EzWidgetType.MONTHLY_TREND -> R.drawable.ez_card_material_cream
            }
            EzWidgetTheme.GOLDEN -> R.drawable.ez_card_golden
            EzWidgetTheme.RAINY -> R.drawable.ez_card_rainy
            EzWidgetTheme.NIGHT -> R.drawable.ez_card_night
        }
        views.setInt(R.id.ez_widget_container, "setBackgroundResource", bgRes)

        if (palette.theme != EzWidgetTheme.MATERIAL && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val artRes = when (palette.theme) {
                EzWidgetTheme.GOLDEN -> R.drawable.ez_bg_golden
                EzWidgetTheme.RAINY -> R.drawable.ez_bg_rainy
                EzWidgetTheme.NIGHT -> R.drawable.ez_bg_night
                EzWidgetTheme.MATERIAL -> 0
            }
            val strokeRes = when (palette.theme) {
                EzWidgetTheme.GOLDEN -> R.drawable.ez_stroke_golden
                EzWidgetTheme.RAINY -> R.drawable.ez_stroke_rainy
                EzWidgetTheme.NIGHT -> R.drawable.ez_stroke_night
                EzWidgetTheme.MATERIAL -> 0
            }
            views.setImageViewResource(R.id.ez_widget_bg_art, artRes)
            views.setViewVisibility(R.id.ez_widget_bg_art, View.VISIBLE)
            views.setImageViewResource(R.id.ez_widget_stroke_overlay, strokeRes)
            views.setViewVisibility(R.id.ez_widget_stroke_overlay, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.ez_widget_bg_art, View.GONE)
            views.setViewVisibility(R.id.ez_widget_stroke_overlay, View.GONE)
        }
    }

    private fun subcardBgRes(theme: EzWidgetTheme): Int = when (theme) {
        EzWidgetTheme.MATERIAL -> R.drawable.ez_subcard_material
        EzWidgetTheme.GOLDEN -> R.drawable.ez_subcard_golden
        EzWidgetTheme.RAINY -> R.drawable.ez_subcard_rainy
        EzWidgetTheme.NIGHT -> R.drawable.ez_subcard_night
    }

    private fun pillBgRes(theme: EzWidgetTheme): Int = when (theme) {
        EzWidgetTheme.MATERIAL -> R.drawable.ez_pill_blue
        EzWidgetTheme.GOLDEN -> R.drawable.ez_pill_mint
        EzWidgetTheme.RAINY -> R.drawable.ez_pill_rainy
        EzWidgetTheme.NIGHT -> R.drawable.ez_pill_night
    }

    private fun bindHeader(views: RemoteViews, title: String, palette: EzWidgetPalette, showCornerBadge: Boolean = true) {
        views.setTextViewText(R.id.ez_title, title)
        views.setTextColor(R.id.ez_title, palette.textPrimary)
        if (!showCornerBadge || palette.theme == EzWidgetTheme.MATERIAL) {
            views.setViewVisibility(R.id.ez_corner_badge, View.GONE)
            return
        }
        views.setViewVisibility(R.id.ez_corner_badge, View.VISIBLE)
        when (palette.theme) {
            EzWidgetTheme.GOLDEN -> {
                views.setImageViewResource(R.id.ez_corner_badge, R.drawable.ez_crown_badge)
                views.setInt(R.id.ez_corner_badge, "setColorFilter", Color.TRANSPARENT)
            }
            EzWidgetTheme.RAINY -> {
                views.setImageViewResource(R.id.ez_corner_badge, R.drawable.ez_ic_umbrella)
                views.setInt(R.id.ez_corner_badge, "setColorFilter", palette.textPrimary)
            }
            EzWidgetTheme.NIGHT -> {
                views.setImageViewResource(R.id.ez_corner_badge, R.drawable.ez_ic_moon_star)
                views.setInt(R.id.ez_corner_badge, "setColorFilter", palette.primary)
            }
            EzWidgetTheme.MATERIAL -> Unit
        }
    }

    private fun bindEmptyState(views: RemoteViews, message: String, palette: EzWidgetPalette) {
        views.setViewVisibility(R.id.ez_data_box, View.GONE)
        views.setViewVisibility(R.id.ez_empty_box, View.VISIBLE)
        val parts = message.split(" — ", " - ")
        if (parts.size == 2) {
            views.setTextViewText(R.id.ez_empty_title, parts[0])
            views.setTextColor(R.id.ez_empty_title, palette.textSecondary)
            views.setTextViewText(R.id.ez_empty_sub, parts[1])
            views.setTextColor(R.id.ez_empty_sub, palette.primary)
            views.setViewVisibility(R.id.ez_empty_sub, View.VISIBLE)
        } else {
            views.setTextViewText(R.id.ez_empty_title, message)
            views.setTextColor(R.id.ez_empty_title, palette.textSecondary)
            views.setViewVisibility(R.id.ez_empty_sub, View.GONE)
        }
    }

    private fun showDataBox(views: RemoteViews) {
        views.setViewVisibility(R.id.ez_empty_box, View.GONE)
        views.setViewVisibility(R.id.ez_data_box, View.VISIBLE)
    }

    // #1 Add Transaction
    private fun bindAddTx(views: RemoteViews, palette: EzWidgetPalette, snapshot: EzWidgetSnapshot, widthDp: Int) {
        val circleBg = when (palette.theme) {
            EzWidgetTheme.MATERIAL -> R.drawable.ez_circle_material_primary
            EzWidgetTheme.GOLDEN -> R.drawable.ez_circle_golden_primary
            else -> R.drawable.ez_circle_plain_primary
        }
        views.setInt(R.id.ez_add_circle_bg, "setBackgroundResource", circleBg)
        val plusTint = if (palette.theme == EzWidgetTheme.NIGHT || palette.theme == EzWidgetTheme.GOLDEN) {
            Color.parseColor("#1D2D44")
        } else Color.WHITE
        views.setInt(R.id.ez_add_icon, "setColorFilter", plusTint)
        views.setTextViewText(R.id.ez_add_label, snapshot.str("w_add_tx"))
        views.setTextColor(R.id.ez_add_label, palette.textPrimary)
        views.setTextViewTextSize(R.id.ez_add_label, TypedValue.COMPLEX_UNIT_SP, if (widthDp >= 130) 13.5f else 12f)
    }

    // #2 Transfer
    private fun bindTransfer(views: RemoteViews, palette: EzWidgetPalette, snapshot: EzWidgetSnapshot, widthDp: Int) {
        val arrowColor = if (palette.theme == EzWidgetTheme.MATERIAL) palette.borderColor else palette.income
        views.setInt(R.id.ez_transfer_icon, "setColorFilter", arrowColor)
        views.setTextViewText(R.id.ez_transfer_label, snapshot.str("w_transfer"))
        views.setTextColor(R.id.ez_transfer_label, palette.textPrimary)
        views.setTextViewTextSize(R.id.ez_transfer_label, TypedValue.COMPLEX_UNIT_SP, if (widthDp >= 130) 13.5f else 12f)
    }

    // #3 Today's spending
    private fun bindTodaySpending(
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int
    ) {
        views.setInt(R.id.ez_today_icon, "setColorFilter", palette.expense)
        val amountStr = snapshot.maskIfHidden(snapshot.todaySpentFormatted, config.hideAmounts)
        views.setTextViewText(R.id.ez_today_amount, amountStr)
        views.setTextColor(R.id.ez_today_amount, if (palette.isDark) Color.WHITE else palette.expense)
        val amtSp = when {
            widthDp >= 140 -> 18f
            amountStr.length > 10 -> 13.5f
            else -> 15.5f
        }
        views.setTextViewTextSize(R.id.ez_today_amount, TypedValue.COMPLEX_UNIT_SP, amtSp)
        views.setTextViewText(R.id.ez_today_label, snapshot.str("w_today"))
        views.setTextColor(R.id.ez_today_label, palette.textSecondary)
    }

    // #4 Shortcuts
    private fun bindShortcuts(
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        widthDp: Int,
        heightDp: Int
    ) {
        bindHeader(views, snapshot.str("w_shortcut_actions"), palette)
        views.setViewVisibility(R.id.ez_header_row, if (heightDp < 68) View.GONE else View.VISIBLE)

        val tileBg = subcardBgRes(palette.theme)
        val tiles = listOf(R.id.ez_shortcut_add, R.id.ez_shortcut_transfer, R.id.ez_shortcut_scan)
        val icons = listOf(R.id.ez_shortcut_icon_add, R.id.ez_shortcut_icon_transfer, R.id.ez_shortcut_icon_scan)
        val lbls = listOf(R.id.ez_shortcut_lbl_add, R.id.ez_shortcut_lbl_transfer, R.id.ez_shortcut_lbl_scan)
        val texts = listOf(snapshot.str("w_add"), snapshot.str("w_transfer"), snapshot.str("w_scan"))
        val tints = listOf(palette.primary, palette.income, palette.balance)

        for (i in 0 until 3) {
            views.setInt(tiles[i], "setBackgroundResource", tileBg)
            views.setInt(icons[i], "setColorFilter", tints[i])
            views.setTextViewText(lbls[i], texts[i])
            views.setTextColor(lbls[i], palette.textPrimary)
            views.setTextViewTextSize(lbls[i], TypedValue.COMPLEX_UNIT_SP, if (widthDp >= 240) 12f else 11f)
        }
    }

    // #5 Net worth
    private fun bindNetWorth(
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int
    ) {
        views.setTextViewText(R.id.ez_title, snapshot.str("w_net_worth"))
        views.setTextColor(R.id.ez_title, palette.textSecondary)

        val amountText = snapshot.maskIfHidden(snapshot.netWorthFormatted, config.hideAmounts)
        val amtColor = if (snapshot.netWorthRaw < 0 && !config.hideAmounts) palette.expense else palette.textPrimary
        views.setTextViewText(R.id.ez_nw_amount, amountText)
        views.setTextColor(R.id.ez_nw_amount, amtColor)
        val amtSp = when {
            widthDp < 120 -> 15.5f
            widthDp >= 230 -> 22.5f
            else -> 19.5f
        }
        views.setTextViewTextSize(R.id.ez_nw_amount, TypedValue.COMPLEX_UNIT_SP, amtSp)

        val subText = if (palette.theme != EzWidgetTheme.MATERIAL && !snapshot.netWorthDeltaLabel.isNullOrBlank()) {
            if (config.hideAmounts) snapshot.netWorthCountLabel else snapshot.netWorthDeltaLabel
        } else {
            snapshot.netWorthCountLabel
        }
        views.setTextViewText(R.id.ez_nw_pill, subText)
        views.setTextColor(R.id.ez_nw_pill, palette.chipText)
        views.setInt(R.id.ez_nw_pill, "setBackgroundResource", pillBgRes(palette.theme))

        if (widthDp < 120 || palette.theme == EzWidgetTheme.MATERIAL) {
            views.setViewVisibility(R.id.ez_nw_badge, View.GONE)
        } else {
            views.setViewVisibility(R.id.ez_nw_badge, View.VISIBLE)
            when (palette.theme) {
                EzWidgetTheme.GOLDEN -> {
                    views.setImageViewResource(R.id.ez_nw_badge, R.drawable.ez_crown_badge)
                    views.setInt(R.id.ez_nw_badge, "setColorFilter", Color.TRANSPARENT)
                }
                EzWidgetTheme.RAINY -> {
                    views.setImageViewResource(R.id.ez_nw_badge, R.drawable.ez_ic_umbrella)
                    views.setInt(R.id.ez_nw_badge, "setColorFilter", Color.parseColor("#2563EB"))
                }
                EzWidgetTheme.NIGHT -> {
                    views.setImageViewResource(R.id.ez_nw_badge, R.drawable.ez_ic_moon_star)
                    views.setInt(R.id.ez_nw_badge, "setColorFilter", palette.primary)
                }
                EzWidgetTheme.MATERIAL -> Unit
            }
        }
    }

    // #7 Income / Expense
    private fun bindIncomeExpense(
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int
    ) {
        bindHeader(views, snapshot.str("w_month_inout"), palette)
        val incStr = snapshot.maskIfHidden(snapshot.monthIncomeFormatted, config.hideAmounts)
        val expStr = snapshot.maskIfHidden(snapshot.monthExpenseFormatted, config.hideAmounts)
        val balStr = snapshot.maskIfHidden(snapshot.monthBalanceFormatted, config.hideAmounts)

        if (palette.theme == EzWidgetTheme.MATERIAL) {
            views.setViewVisibility(R.id.ez_ie_cols, View.VISIBLE)
            views.setViewVisibility(R.id.ez_ie_bars, View.GONE)
            val valIds = listOf(R.id.ez_ie_val_0, R.id.ez_ie_val_1, R.id.ez_ie_val_2)
            val lblIds = listOf(R.id.ez_ie_lbl_0, R.id.ez_ie_lbl_1, R.id.ez_ie_lbl_2)
            val iconIds = listOf(R.id.ez_ie_icon_0, R.id.ez_ie_icon_1, R.id.ez_ie_icon_2)
            val vals = listOf(incStr, expStr, balStr)
            val lbls = listOf(snapshot.str("w_income"), snapshot.str("w_expense"), snapshot.str("w_balance"))
            val cols = listOf(palette.income, palette.expense, palette.balance)
            val valSp = if (widthDp < 170) 11.5f else 13.5f

            for (i in 0 until 3) {
                views.setInt(iconIds[i], "setColorFilter", cols[i])
                views.setTextViewText(valIds[i], vals[i])
                views.setTextColor(valIds[i], cols[i])
                views.setTextViewTextSize(valIds[i], TypedValue.COMPLEX_UNIT_SP, valSp)
                views.setTextViewText(lblIds[i], lbls[i])
                views.setTextColor(lblIds[i], palette.textSecondary)
            }
        } else {
            views.setViewVisibility(R.id.ez_ie_cols, View.GONE)
            views.setViewVisibility(R.id.ez_ie_bars, View.VISIBLE)

            val maxFlow = max(1.0, max(snapshot.monthIncomeRaw, kotlin.math.abs(snapshot.monthExpenseRaw)))
            val incPct = ((snapshot.monthIncomeRaw / maxFlow) * 100).roundToInt().coerceIn(5, 100)
            val expPct = ((kotlin.math.abs(snapshot.monthExpenseRaw) / maxFlow) * 100).roundToInt().coerceIn(5, 100)

            views.setTextViewText(R.id.ez_ie_bar_lbl_0, snapshot.str("w_income"))
            views.setTextColor(R.id.ez_ie_bar_lbl_0, palette.textSecondary)
            views.setTextViewText(R.id.ez_ie_bar_val_0, incStr)
            views.setTextColor(R.id.ez_ie_bar_val_0, palette.textPrimary)
            views.setProgressBar(R.id.ez_ie_progress_0, 100, incPct, false)

            views.setTextViewText(R.id.ez_ie_bar_lbl_1, snapshot.str("w_expense"))
            views.setTextColor(R.id.ez_ie_bar_lbl_1, palette.textSecondary)
            views.setTextViewText(R.id.ez_ie_bar_val_1, expStr)
            views.setTextColor(R.id.ez_ie_bar_val_1, palette.textPrimary)
            views.setProgressBar(R.id.ez_ie_progress_1, 100, expPct, false)
        }
    }

    // #6 Budget
    private fun bindBudget(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int,
        heightDp: Int,
        chartMaxPixels: Float
    ) {
        bindHeader(views, snapshot.budget.title, palette)
        if (!snapshot.budget.hasBudget) {
            bindEmptyState(views, snapshot.str("w_empty_budget"), palette)
            return
        }
        showDataBox(views)
        val boxDp = max(72f, (minOf(widthDp, heightDp) - 48).toFloat())
        val ringBmp = EzWidgetCanvasRenderer.renderBudgetRingBitmap(
            context = context,
            palette = palette,
            percentUsed = snapshot.budget.percentUsed,
            isOverBudget = snapshot.budget.isOverBudget,
            boxDp = boxDp,
            maxPixels = chartMaxPixels
        )
        views.setImageViewBitmap(R.id.ez_budget_ring_img, ringBmp)

        views.setTextViewText(R.id.ez_budget_left_lbl, snapshot.str("w_left"))
        views.setTextColor(R.id.ez_budget_left_lbl, palette.textSecondary)
        views.setTextViewText(
            R.id.ez_budget_left_amt,
            snapshot.maskIfHidden(snapshot.budget.leftFormatted, config.hideAmounts)
        )
        views.setTextColor(R.id.ez_budget_left_amt, palette.textPrimary)

        val footer = "${snapshot.str("w_used")}: ${snapshot.maskIfHidden(snapshot.budget.usedFormatted, config.hideAmounts)}"
        views.setTextViewText(R.id.ez_budget_used_footer, footer)
        views.setTextColor(R.id.ez_budget_used_footer, palette.textSecondary)
        views.setViewVisibility(R.id.ez_budget_used_footer, if (heightDp < 92) View.GONE else View.VISIBLE)
    }

    // #8 Categories
    private fun bindCategories(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int,
        heightDp: Int,
        chartMaxPixels: Float
    ) {
        bindHeader(views, snapshot.str("w_categories"), palette)
        if (!snapshot.categories.hasData || snapshot.categories.slices.isEmpty()) {
            bindEmptyState(views, snapshot.str("w_empty_categories"), palette)
            return
        }
        showDataBox(views)
        val slices = snapshot.categories.slices
        val boxDp = max(72f, minOf(widthDp * 0.45f, (heightDp - 36).toFloat()))
        val donutBmp = EzWidgetCanvasRenderer.renderCategoriesDonutBitmap(
            context = context,
            palette = palette,
            slices = slices,
            boxDp = boxDp,
            maxPixels = chartMaxPixels
        )
        views.setImageViewBitmap(R.id.ez_cat_donut_img, donutBmp)

        views.setTextViewText(R.id.ez_cat_total_lbl, snapshot.str("w_total"))
        views.setTextColor(R.id.ez_cat_total_lbl, palette.textSecondary)
        views.setTextViewText(
            R.id.ez_cat_total_amt,
            snapshot.maskIfHidden(snapshot.categories.totalFormatted, config.hideAmounts)
        )
        views.setTextColor(R.id.ez_cat_total_amt, palette.textPrimary)

        val rowIds = listOf(R.id.ez_cat_row_0, R.id.ez_cat_row_1, R.id.ez_cat_row_2, R.id.ez_cat_row_3, R.id.ez_cat_row_4)
        val dotIds = listOf(R.id.ez_cat_dot_0, R.id.ez_cat_dot_1, R.id.ez_cat_dot_2, R.id.ez_cat_dot_3, R.id.ez_cat_dot_4)
        val nameIds = listOf(R.id.ez_cat_name_0, R.id.ez_cat_name_1, R.id.ez_cat_name_2, R.id.ez_cat_name_3, R.id.ez_cat_name_4)
        val showLegend = widthDp >= 115
        views.setViewVisibility(R.id.ez_cat_legend, if (showLegend) View.VISIBLE else View.GONE)

        val maxRows = if (heightDp < 120) 3 else 5
        for (i in 0 until 5) {
            if (i < slices.size && i < maxRows && showLegend) {
                val slice = slices[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                val color = EzWidgetCanvasRenderer.parseHexSafe(
                    slice.colorHex,
                    palette.donutColors[i % palette.donutColors.size]
                )
                val iconBmp = EzWidgetArtwork.loadCategoryBitmap(context, slice.iconName)
                if (iconBmp != null) {
                    views.setImageViewBitmap(dotIds[i], iconBmp)
                    views.setInt(dotIds[i], "setColorFilter", Color.TRANSPARENT)
                } else {
                    views.setImageViewResource(dotIds[i], R.drawable.ez_circle_solid)
                    views.setInt(dotIds[i], "setColorFilter", color)
                }
                views.setTextViewText(nameIds[i], "${slice.name} ${slice.percent.toInt()}%")
                views.setTextColor(nameIds[i], palette.textPrimary)
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }
    }

    // #9 Loans
    private fun bindLoans(
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        heightDp: Int
    ) {
        bindHeader(views, snapshot.str("w_loans"), palette)
        if (!snapshot.loans.hasLoans) {
            bindEmptyState(views, snapshot.str("w_empty_loans"), palette)
            return
        }
        showDataBox(views)
        val cardBg = subcardBgRes(palette.theme)
        views.setInt(R.id.ez_loan_card_0, "setBackgroundResource", cardBg)
        views.setInt(R.id.ez_loan_card_1, "setBackgroundResource", cardBg)

        views.setInt(R.id.ez_loan_icon_0, "setColorFilter", palette.income)
        views.setTextViewText(R.id.ez_loan_lbl_0, snapshot.str("w_owed_to_you"))
        views.setTextColor(R.id.ez_loan_lbl_0, palette.textSecondary)
        views.setTextViewText(
            R.id.ez_loan_amt_0,
            snapshot.maskIfHidden(snapshot.loans.owedToYouFormatted, config.hideAmounts)
        )
        views.setTextColor(R.id.ez_loan_amt_0, palette.income)

        views.setInt(R.id.ez_loan_icon_1, "setColorFilter", palette.expense)
        views.setTextViewText(R.id.ez_loan_lbl_1, snapshot.str("w_you_owe"))
        views.setTextColor(R.id.ez_loan_lbl_1, palette.textSecondary)
        views.setTextViewText(
            R.id.ez_loan_amt_1,
            snapshot.maskIfHidden(snapshot.loans.youOweFormatted, config.hideAmounts)
        )
        views.setTextColor(R.id.ez_loan_amt_1, palette.expense)

        views.setViewVisibility(R.id.ez_loan_card_1, if (heightDp < 84) View.GONE else View.VISIBLE)
    }

    // #10 Savings Goal
    private fun bindSavingsGoal(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int,
        heightDp: Int,
        chartMaxPixels: Float
    ) {
        val goal = snapshot.goals.firstOrNull { it.objectivePk == config.goalPk }
            ?: snapshot.goals.firstOrNull { it.isPinned }
            ?: snapshot.goals.firstOrNull()
        val title = goal?.name?.takeIf { it.isNotBlank() } ?: snapshot.str("w_goal")
        bindHeader(views, title, palette)

        if (goal == null) {
            bindEmptyState(views, snapshot.str("w_empty_goal"), palette)
            return
        }
        showDataBox(views)

        val pct = goal.percent.coerceIn(0.0, 999.0)
        val boxDp = max(68f, (minOf(widthDp, heightDp) - 48).toFloat())
        val chartBmp = EzWidgetCanvasRenderer.renderSavingsGoalVisualBitmap(
            context = context,
            palette = palette,
            percent = pct,
            boxDp = boxDp,
            maxPixels = chartMaxPixels
        )
        views.setImageViewBitmap(R.id.ez_goal_chart_img, chartBmp)

        val showMascot = palette.theme == EzWidgetTheme.MATERIAL && widthDp >= 145
        views.setViewVisibility(R.id.ez_goal_mascot, if (showMascot) View.VISIBLE else View.GONE)

        if (palette.theme == EzWidgetTheme.GOLDEN) {
            // Golden shows jar; move % pill text over center lightly or show reached below
            views.setTextViewText(R.id.ez_goal_pct, "${pct.toInt()}%")
            views.setTextColor(R.id.ez_goal_pct, Color.parseColor("#1C1917"))
            views.setViewVisibility(R.id.ez_goal_reached, View.GONE)
        } else {
            views.setTextViewText(R.id.ez_goal_pct, "${pct.toInt()}%")
            views.setTextColor(R.id.ez_goal_pct, palette.textPrimary)
            if (showMascot) {
                views.setViewVisibility(R.id.ez_goal_reached, View.GONE)
            } else {
                views.setTextViewText(R.id.ez_goal_reached, snapshot.str("w_reached"))
                views.setTextColor(R.id.ez_goal_reached, palette.textSecondary)
                views.setViewVisibility(R.id.ez_goal_reached, View.VISIBLE)
            }
        }

        val curStr = snapshot.maskIfHidden(goal.currentFormatted, config.hideAmounts)
        val tgtStr = snapshot.maskIfHidden(goal.targetFormatted, config.hideAmounts)
        views.setTextViewText(R.id.ez_goal_footer, "$curStr / $tgtStr")
        views.setTextColor(R.id.ez_goal_footer, palette.textPrimary)
        views.setViewVisibility(R.id.ez_goal_footer, if (heightDp < 92) View.GONE else View.VISIBLE)
    }

    // #11 Weekly Spending
    private fun bindWeekly(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int,
        heightDp: Int,
        chartMaxPixels: Float
    ) {
        views.setTextViewText(R.id.ez_title, snapshot.str("w_weekly"))
        views.setTextColor(R.id.ez_title, palette.textPrimary)
        val totalText = "${snapshot.str("w_total")}: ${snapshot.maskIfHidden(snapshot.weekly.totalFormatted, config.hideAmounts)}"
        views.setTextViewText(R.id.ez_weekly_total, totalText)
        views.setTextColor(R.id.ez_weekly_total, palette.textPrimary)

        val days = snapshot.weekly.days
        if (days.isEmpty()) {
            bindEmptyState(views, snapshot.str("w_empty_categories"), palette)
            return
        }
        showDataBox(views)

        val barsBmp = EzWidgetCanvasRenderer.renderWeeklyBarsBitmap(
            context = context,
            palette = palette,
            days = days,
            boxWdp = max(140f, (widthDp - 24).toFloat()),
            boxHdp = max(48f, (heightDp - 58).toFloat()),
            maxPixels = chartMaxPixels
        )
        views.setImageViewBitmap(R.id.ez_weekly_bars_img, barsBmp)

        val dayIds = listOf(
            R.id.ez_w_day_0, R.id.ez_w_day_1, R.id.ez_w_day_2,
            R.id.ez_w_day_3, R.id.ez_w_day_4, R.id.ez_w_day_5, R.id.ez_w_day_6
        )
        for (i in 0 until 7) {
            val day = days.getOrNull(i)
            if (day != null) {
                views.setViewVisibility(dayIds[i], View.VISIBLE)
                views.setTextViewText(dayIds[i], day.label)
                views.setTextColor(dayIds[i], if (day.isToday) palette.primary else palette.textSecondary)
            } else {
                views.setViewVisibility(dayIds[i], View.GONE)
            }
        }

        val avgStr = "${snapshot.str("w_avg")}: ${snapshot.maskIfHidden(snapshot.weekly.avgFormatted, config.hideAmounts)}"
        views.setTextViewText(R.id.ez_weekly_avg, avgStr)
        views.setTextColor(R.id.ez_weekly_avg, palette.textSecondary)
        views.setViewVisibility(R.id.ez_weekly_avg, if (heightDp < 100) View.GONE else View.VISIBLE)
    }

    // #12 Monthly Trend
    private fun bindMonthlyTrend(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int,
        heightDp: Int,
        chartMaxPixels: Float
    ) {
        views.setTextViewText(R.id.ez_title, snapshot.str("w_trend"))
        views.setTextColor(R.id.ez_title, palette.textPrimary)

        val count = config.trendMonths.let { if (it == 3 || it == 6 || it == 12) it else 6 }
        val points = snapshot.trend.months12.takeLast(count)

        val peakText = when (count) {
            3 -> snapshot.trend.peak3Formatted
            12 -> snapshot.trend.peak12Formatted
            else -> snapshot.trend.peak6Formatted
        }
        val peakDisplay = snapshot.maskIfHidden(peakText, config.hideAmounts)
        if (peakDisplay.isNotBlank()) {
            views.setViewVisibility(R.id.ez_trend_peak_pill, View.VISIBLE)
            views.setTextViewText(R.id.ez_trend_peak_pill, peakDisplay)
            views.setTextColor(R.id.ez_trend_peak_pill, palette.chipText)
            views.setInt(R.id.ez_trend_peak_pill, "setBackgroundResource", pillBgRes(palette.theme))
        } else {
            views.setViewVisibility(R.id.ez_trend_peak_pill, View.GONE)
        }

        if (points.isEmpty()) {
            bindEmptyState(views, snapshot.str("w_empty_trend"), palette)
            return
        }
        showDataBox(views)

        val trendBmp = EzWidgetCanvasRenderer.renderMonthlyTrendBitmap(
            context = context,
            palette = palette,
            points = points,
            boxWdp = max(140f, (widthDp - 24).toFloat()),
            boxHdp = max(56f, (heightDp - 52).toFloat()),
            showGrid = true,
            maxPixels = chartMaxPixels
        )
        views.setImageViewBitmap(R.id.ez_trend_img, trendBmp)

        val lblIds = listOf(
            R.id.ez_trend_lbl_0, R.id.ez_trend_lbl_1, R.id.ez_trend_lbl_2,
            R.id.ez_trend_lbl_3, R.id.ez_trend_lbl_4, R.id.ez_trend_lbl_5
        )
        val sampled = if (points.size <= 6) {
            points
        } else {
            List(6) { idx ->
                val srcIdx = ((idx / 5.0) * (points.size - 1)).roundToInt().coerceIn(0, points.lastIndex)
                points[srcIdx]
            }
        }
        for (i in 0 until 6) {
            val pt = sampled.getOrNull(i)
            if (pt != null) {
                views.setViewVisibility(lblIds[i], View.VISIBLE)
                views.setTextViewText(lblIds[i], pt.shortLabel)
                views.setTextColor(lblIds[i], palette.textSecondary)
            } else {
                views.setViewVisibility(lblIds[i], View.GONE)
            }
        }
    }

    // #13 Subscriptions & Scheduled
    private fun bindSubscriptions(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        heightDp: Int
    ) {
        bindHeader(views, snapshot.str("w_subs"), palette)
        val items = snapshot.upcoming.take(4)
        if (items.isEmpty()) {
            bindEmptyState(views, snapshot.str("w_empty_subs"), palette)
            return
        }
        showDataBox(views)

        val rowIds = listOf(R.id.ez_sub_row_0, R.id.ez_sub_row_1, R.id.ez_sub_row_2, R.id.ez_sub_row_3)
        val iconIds = listOf(R.id.ez_sub_icon_0, R.id.ez_sub_icon_1, R.id.ez_sub_icon_2, R.id.ez_sub_icon_3)
        val textIds = listOf(R.id.ez_sub_text_0, R.id.ez_sub_text_1, R.id.ez_sub_text_2, R.id.ez_sub_text_3)
        val badgeIds = listOf(R.id.ez_sub_badge_0, R.id.ez_sub_badge_1, R.id.ez_sub_badge_2, R.id.ez_sub_badge_3)

        val maxRows = when {
            heightDp < 92 -> 2
            heightDp < 130 -> 3
            else -> 4
        }

        for (i in 0 until 4) {
            if (i < items.size && i < maxRows) {
                val item = items[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                val catColor = EzWidgetCanvasRenderer.parseHexSafe(item.colorHex, palette.primary)
                val iconBmp = EzWidgetArtwork.loadCategoryBitmap(context, item.iconName)
                if (iconBmp != null) {
                    views.setImageViewBitmap(iconIds[i], iconBmp)
                    views.setInt(iconIds[i], "setColorFilter", Color.TRANSPARENT)
                } else {
                    views.setImageViewResource(iconIds[i], R.drawable.ez_circle_solid)
                    views.setInt(iconIds[i], "setColorFilter", catColor)
                }

                val amtStr = snapshot.maskIfHidden(item.amountFormatted, config.hideAmounts)
                views.setTextViewText(textIds[i], "${item.name} (${item.dateLabel}) · $amtStr")
                views.setTextColor(textIds[i], palette.textPrimary)

                views.setTextViewText(badgeIds[i], item.badgeLabel)
                views.setTextColor(badgeIds[i], if (item.isOverdue) palette.expense else palette.chipText)
                views.setInt(
                    badgeIds[i],
                    "setBackgroundResource",
                    if (item.isOverdue) R.drawable.ez_pill_red else pillBgRes(palette.theme)
                )
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }
    }

    // #14 Dashboard
    private fun bindDashboard(
        context: Context,
        views: RemoteViews,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        widthDp: Int,
        heightDp: Int,
        chartMaxPixels: Float
    ) {
        views.setTextColor(R.id.ez_dash_brand, palette.textPrimary)
        views.setTextViewText(R.id.ez_dash_nw_lbl, snapshot.str("w_net_worth"))
        views.setTextColor(R.id.ez_dash_nw_lbl, palette.textSecondary)

        val nwAmtStr = snapshot.maskIfHidden(snapshot.netWorthFormatted, config.hideAmounts)
        val nwColor = if (snapshot.netWorthRaw < 0 && !config.hideAmounts) palette.expense else palette.textPrimary
        views.setTextViewText(R.id.ez_dash_nw_amt, nwAmtStr)
        views.setTextColor(R.id.ez_dash_nw_amt, nwColor)
        val nwSp = when {
            widthDp < 190 -> 17.5f
            heightDp < 180 -> 19f
            else -> 22f
        }
        views.setTextViewTextSize(R.id.ez_dash_nw_amt, TypedValue.COMPLEX_UNIT_SP, nwSp)

        val mascotRes = when (palette.theme) {
            EzWidgetTheme.MATERIAL -> R.drawable.ez_mascot_material
            EzWidgetTheme.GOLDEN -> R.drawable.ez_mascot_golden
            EzWidgetTheme.RAINY -> R.drawable.ez_mascot_rainy
            EzWidgetTheme.NIGHT -> R.drawable.ez_mascot_night
        }
        views.setImageViewResource(R.id.ez_dash_mascot, mascotRes)
        views.setViewVisibility(R.id.ez_dash_mascot, if (widthDp < 140) View.GONE else View.VISIBLE)

        // Quick Actions
        views.setTextViewText(R.id.ez_dash_qa_lbl, snapshot.str("w_quick_actions"))
        views.setTextColor(R.id.ez_dash_qa_lbl, palette.textSecondary)
        views.setViewVisibility(R.id.ez_dash_qa_lbl, if (heightDp < 195) View.GONE else View.VISIBLE)

        val qaTileIds = listOf(R.id.ez_dash_qa_add, R.id.ez_dash_qa_transfer, R.id.ez_dash_qa_goal, R.id.ez_dash_qa_history)
        val qaIconIds = listOf(R.id.ez_dash_qa_icon_add, R.id.ez_dash_qa_icon_transfer, R.id.ez_dash_qa_icon_goal, R.id.ez_dash_qa_icon_history)
        val qaLblIds = listOf(R.id.ez_dash_qa_lbl_add, R.id.ez_dash_qa_lbl_transfer, R.id.ez_dash_qa_lbl_goal, R.id.ez_dash_qa_lbl_history)
        val qaLabels = listOf(
            snapshot.str("w_add"),
            snapshot.str("w_transfer"),
            snapshot.str("w_goal_short"),
            snapshot.str("w_history")
        )
        val qaBg = subcardBgRes(palette.theme)
        for (i in 0 until 4) {
            views.setInt(qaTileIds[i], "setBackgroundResource", qaBg)
            views.setInt(qaIconIds[i], "setColorFilter", palette.primary)
            views.setTextViewText(qaLblIds[i], qaLabels[i])
            views.setTextColor(qaLblIds[i], palette.textPrimary)
        }

        // Bottom cards (adapts cleanly when resized short or narrow)
        val showBottom = heightDp >= 145
        views.setViewVisibility(R.id.ez_dash_bottom_row, if (showBottom) View.VISIBLE else View.GONE)
        if (!showBottom) return

        val showTrendCard = widthDp >= 185
        views.setViewVisibility(R.id.ez_dash_trend_card, if (showTrendCard) View.VISIBLE else View.GONE)
        views.setInt(R.id.ez_dash_trend_card, "setBackgroundResource", qaBg)
        views.setInt(R.id.ez_dash_recent_card, "setBackgroundResource", qaBg)

        if (showTrendCard) {
            views.setTextViewText(R.id.ez_dash_trend_lbl, snapshot.str("w_trend"))
            views.setTextColor(R.id.ez_dash_trend_lbl, palette.textPrimary)
            val miniPts = snapshot.trend.months12.takeLast(6)
            if (miniPts.size < 2) {
                views.setViewVisibility(R.id.ez_dash_trend_img, View.GONE)
                views.setViewVisibility(R.id.ez_dash_trend_empty, View.VISIBLE)
                views.setTextViewText(R.id.ez_dash_trend_empty, snapshot.str("w_empty_trend"))
                views.setTextColor(R.id.ez_dash_trend_empty, palette.textSecondary)
            } else {
                views.setViewVisibility(R.id.ez_dash_trend_empty, View.GONE)
                views.setViewVisibility(R.id.ez_dash_trend_img, View.VISIBLE)
                val miniBmp = EzWidgetCanvasRenderer.renderMonthlyTrendBitmap(
                    context = context,
                    palette = palette,
                    points = miniPts,
                    boxWdp = max(90f, widthDp * 0.42f),
                    boxHdp = max(56f, heightDp * 0.36f),
                    showGrid = false,
                    maxPixels = chartMaxPixels
                )
                views.setImageViewBitmap(R.id.ez_dash_trend_img, miniBmp)
            }
        }

        views.setTextViewText(R.id.ez_dash_recent_lbl, snapshot.str("w_recent"))
        views.setTextColor(R.id.ez_dash_recent_lbl, palette.textPrimary)
        val recents = snapshot.recentTransactions.take(3)
        val txRowIds = listOf(R.id.ez_dash_tx_row_0, R.id.ez_dash_tx_row_1, R.id.ez_dash_tx_row_2)
        val txNameIds = listOf(R.id.ez_dash_tx_name_0, R.id.ez_dash_tx_name_1, R.id.ez_dash_tx_name_2)
        val txAmtIds = listOf(R.id.ez_dash_tx_amt_0, R.id.ez_dash_tx_amt_1, R.id.ez_dash_tx_amt_2)

        if (recents.isEmpty()) {
            views.setViewVisibility(R.id.ez_dash_recent_empty, View.VISIBLE)
            views.setTextViewText(R.id.ez_dash_recent_empty, snapshot.str("w_empty_recent"))
            views.setTextColor(R.id.ez_dash_recent_empty, palette.textSecondary)
            txRowIds.forEach { views.setViewVisibility(it, View.GONE) }
        } else {
            views.setViewVisibility(R.id.ez_dash_recent_empty, View.GONE)
            for (i in 0 until 3) {
                if (i < recents.size) {
                    val tx = recents[i]
                    views.setViewVisibility(txRowIds[i], View.VISIBLE)
                    views.setTextViewText(txNameIds[i], tx.name)
                    views.setTextColor(txNameIds[i], palette.textPrimary)
                    val amtStr = snapshot.maskIfHidden(
                        "${if (tx.isIncome) "+" else "-"}${tx.amountFormatted}",
                        config.hideAmounts
                    )
                    views.setTextViewText(txAmtIds[i], amtStr)
                    views.setTextColor(txAmtIds[i], if (tx.isIncome) palette.income else palette.expense)
                } else {
                    views.setViewVisibility(txRowIds[i], View.GONE)
                }
            }
        }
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
            val previewViews = buildRemoteViewsForSize(
                context = context,
                type = type,
                providerClassName = fullClass,
                config = config,
                snapshot = snapshot,
                widthDp = wDp,
                heightDp = hDp,
                widgetId = 0,
                chartMaxPixels = EzWidgetCanvasRenderer.COMPACT_CHART_PIXELS,
                includePendingIntents = false
            )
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

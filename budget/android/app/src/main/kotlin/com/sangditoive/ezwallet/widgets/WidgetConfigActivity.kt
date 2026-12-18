package com.sangditoive.ezwallet.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.*
import kotlin.math.max

/**
 * Widget configuration Activity opened when adding or reconfiguring any EZwallet
 * home-screen widget. Uses [EzWidgetCanvasRenderer] for live 1:1 preview.
 */
class WidgetConfigActivity : Activity() {

    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var widgetType = EzWidgetType.NET_WORTH
    private var providerClassName = EzWidgetType.NET_WORTH.providerClassName

    private lateinit var snapshot: EzWidgetSnapshot
    private var selectedTheme = EzWidgetTheme.MATERIAL
    private var hideAmounts = false
    private var selectedGoalPk: String? = null
    private var selectedTrendMonths = 6

    private lateinit var previewImage: ImageView
    private val themeCards = mutableMapOf<EzWidgetTheme, LinearLayout>()
    private val periodChips = mutableMapOf<Int, TextView>()
    private val goalButtons = mutableMapOf<String?, TextView>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val info = AppWidgetManager.getInstance(this).getAppWidgetInfo(appWidgetId)
        providerClassName = info?.provider?.className ?: EzWidgetType.NET_WORTH.providerClassName
        widgetType = EzWidgetType.fromProviderClass(providerClassName)

        snapshot = EzWidgetSnapshot.load(this)
        val existing = EzWidgetConfigStore.load(this, appWidgetId)
        selectedTheme = existing.theme
        hideAmounts = existing.hideAmounts
        selectedGoalPk = existing.goalPk
        selectedTrendMonths = existing.trendMonths

        buildUi()
        refreshPreview()
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun buildUi() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#F7F9FC"))
            setPadding(dp(18), dp(22), dp(18), dp(18))
        }

        // Top Bar: Title + Cancel
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val title = TextView(this).apply {
            text = snapshot.str("w_config_title")
            textSize = 20f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.parseColor("#111827"))
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        val cancelBtn = TextView(this).apply {
            text = snapshot.str("w_config_cancel")
            textSize = 14f
            setTextColor(Color.parseColor("#6B7280"))
            setPadding(dp(12), dp(8), dp(8), dp(8))
            setOnClickListener { finish() }
        }
        header.addView(title)
        header.addView(cancelBtn)
        root.addView(header)

        // Scrollable config body
        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f
            )
            isVerticalScrollBarEnabled = false
        }
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, dp(12), 0, dp(16))
        }

        // Live preview card
        val previewWrap = FrameLayout(this).apply {
            setPadding(dp(12), dp(14), dp(12), dp(14))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#EAEFF5"))
                cornerRadius = dp(18).toFloat()
            }
        }
        previewImage = ImageView(this).apply {
            scaleType = ImageView.ScaleType.FIT_CENTER
            adjustViewBounds = true
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(if (widgetType.cellsH >= 4) 240 else if (widgetType.cellsH >= 2) 160 else 108)
            )
        }
        previewWrap.addView(previewImage)
        body.addView(previewWrap)

        // Theme selector section
        body.addView(sectionLabel(snapshot.str("w_theme_label")))
        val themeRow1 = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val themeRow2 = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(8), 0, 0)
        }
        val themes = listOf(
            EzWidgetTheme.MATERIAL to snapshot.str("w_theme_material"),
            EzWidgetTheme.GOLDEN to snapshot.str("w_theme_golden"),
            EzWidgetTheme.RAINY to snapshot.str("w_theme_rainy"),
            EzWidgetTheme.NIGHT to snapshot.str("w_theme_night")
        )
        themes.forEachIndexed { idx, (theme, label) ->
            val card = buildThemeCard(theme, label).apply {
                layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                    if (idx % 2 == 0) marginEnd = dp(8)
                }
            }
            themeCards[theme] = card
            if (idx < 2) themeRow1.addView(card) else themeRow2.addView(card)
        }
        body.addView(themeRow1)
        body.addView(themeRow2)

        // Savings goal picker
        if (widgetType.hasGoalPicker && snapshot.goals.isNotEmpty()) {
            body.addView(sectionLabel(snapshot.str("w_select_goal")))
            val autoChip = buildChoiceChip(snapshot.str("w_auto_goal"), selectedGoalPk == null) {
                selectedGoalPk = null
                updateGoalChips()
                refreshPreview()
            }
            goalButtons[null] = autoChip
            body.addView(autoChip)
            for (g in snapshot.goals) {
                val chip = buildChoiceChip("${g.name} (${g.percent.toInt()}%)", selectedGoalPk == g.objectivePk) {
                    selectedGoalPk = g.objectivePk
                    updateGoalChips()
                    refreshPreview()
                }
                goalButtons[g.objectivePk] = chip
                body.addView(chip)
            }
        }

        // Trend period picker (3/6/12m)
        if (widgetType.hasTrendPicker) {
            body.addView(sectionLabel(snapshot.str("w_select_period")))
            val pRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            val periods = listOf(
                3 to snapshot.str("w_months_3"),
                6 to snapshot.str("w_months_6"),
                12 to snapshot.str("w_months_12")
            )
            periods.forEachIndexed { idx, (m, lbl) ->
                val chip = buildChoiceChip(lbl, selectedTrendMonths == m) {
                    selectedTrendMonths = m
                    updatePeriodChips()
                    refreshPreview()
                }.apply {
                    layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                        if (idx < 2) marginEnd = dp(8)
                    }
                }
                periodChips[m] = chip
                pRow.addView(chip)
            }
            body.addView(pRow)
        }

        // Hide amounts toggle
        val hideCard = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(16) }
            background = GradientDrawable().apply {
                setColor(Color.WHITE)
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), Color.parseColor("#E5E7EB"))
            }
        }
        val hideTextCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        hideTextCol.addView(TextView(this).apply {
            text = snapshot.str("w_hide_amounts")
            textSize = 14.5f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.parseColor("#111827"))
        })
        hideTextCol.addView(TextView(this).apply {
            text = snapshot.str("w_hide_amounts_desc")
            textSize = 12f
            setTextColor(Color.parseColor("#6B7280"))
        })
        val hideSwitch = Switch(this).apply {
            isChecked = hideAmounts
            setOnCheckedChangeListener { _, isChecked ->
                hideAmounts = isChecked
                refreshPreview()
            }
        }
        hideCard.addView(hideTextCol)
        hideCard.addView(hideSwitch)
        body.addView(hideCard)

        scroll.addView(body)
        root.addView(scroll)

        // Apply button
        val saveBtn = Button(this).apply {
            text = snapshot.str("w_config_save")
            textSize = 15f
            isAllCaps = false
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#0075DE"))
                cornerRadius = dp(14).toFloat()
            }
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(48)
            )
            setOnClickListener { applyAndFinish() }
        }
        root.addView(saveBtn)
        setContentView(root)
        updateThemeCardsStyle()
    }

    private fun sectionLabel(txt: String): TextView = TextView(this).apply {
        text = txt
        textSize = 13f
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(Color.parseColor("#4B5563"))
        setPadding(dp(2), dp(16), 0, dp(8))
    }

    private fun buildThemeCard(theme: EzWidgetTheme, label: String): LinearLayout {
        val pal = EzWidgetPalette.forTheme(theme)
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(11), dp(12), dp(11))
            val swatch = View(context).apply {
                layoutParams = LinearLayout.LayoutParams(dp(20), dp(20)).apply { marginEnd = dp(9) }
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(if (theme == EzWidgetTheme.MATERIAL) Color.parseColor("#FFF4C7") else pal.bgBottom)
                    setStroke(dp(2), pal.borderColor)
                }
            }
            val tv = TextView(context).apply {
                text = label
                textSize = 13f
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(Color.parseColor("#111827"))
            }
            addView(swatch)
            addView(tv)
            setOnClickListener {
                selectedTheme = theme
                updateThemeCardsStyle()
                refreshPreview()
            }
        }
    }

    private fun buildChoiceChip(label: String, selected: Boolean, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(dp(12), dp(10), dp(12), dp(10))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(6) }
            styleChip(this, selected)
            setOnClickListener { onClick() }
        }
    }

    private fun styleChip(tv: TextView, selected: Boolean) {
        tv.setTextColor(Color.parseColor(if (selected) "#005BB5" else "#374151"))
        tv.typeface = if (selected) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        tv.background = GradientDrawable().apply {
            setColor(Color.parseColor(if (selected) "#E6F1FC" else "#FFFFFF"))
            cornerRadius = dp(12).toFloat()
            setStroke(dp(if (selected) 2 else 1), Color.parseColor(if (selected) "#0075DE" else "#E5E7EB"))
        }
    }

    private fun updateThemeCardsStyle() {
        themeCards.forEach { (theme, card) ->
            val selected = theme == selectedTheme
            card.background = GradientDrawable().apply {
                setColor(Color.parseColor(if (selected) "#EBF4FF" else "#FFFFFF"))
                cornerRadius = dp(13).toFloat()
                setStroke(dp(if (selected) 2 else 1), Color.parseColor(if (selected) "#0075DE" else "#E5E7EB"))
            }
        }
    }

    private fun updateGoalChips() {
        goalButtons.forEach { (pk, tv) -> styleChip(tv, pk == selectedGoalPk) }
    }

    private fun updatePeriodChips() {
        periodChips.forEach { (m, tv) -> styleChip(tv, m == selectedTrendMonths) }
    }

    private fun refreshPreview() {
        val cfg = EzWidgetConfig(
            theme = selectedTheme,
            hideAmounts = hideAmounts,
            goalPk = selectedGoalPk,
            trendMonths = selectedTrendMonths
        )
        val wDp = max(92, widgetType.cellsW * 84)
        val hDp = max(92, widgetType.cellsH * 84)
        val bmp = EzWidgetCanvasRenderer.renderBitmap(this, widgetType, cfg, snapshot, wDp, hDp)
        previewImage.setImageBitmap(bmp)
    }

    private fun applyAndFinish() {
        val cfg = EzWidgetConfig(
            theme = selectedTheme,
            hideAmounts = hideAmounts,
            goalPk = selectedGoalPk,
            trendMonths = selectedTrendMonths
        )
        EzWidgetConfigStore.save(this, appWidgetId, cfg)
        runCatching {
            EzWidgetRemoteViewsHelper.updateWidgets(
                this,
                AppWidgetManager.getInstance(this),
                intArrayOf(appWidgetId),
                providerClassName
            )
        }
        val resultValue = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        setResult(RESULT_OK, resultValue)
        finish()
    }
}

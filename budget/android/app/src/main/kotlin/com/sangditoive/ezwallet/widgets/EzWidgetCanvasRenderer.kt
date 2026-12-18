package com.sangditoive.ezwallet.widgets

import android.content.Context
import android.graphics.*
import android.text.TextPaint
import android.text.TextUtils
import java.io.ByteArrayOutputStream
import kotlin.math.max
import kotlin.math.min

/**
 * SINGLE shared renderer for both Android home-screen RemoteViews AND the
 * in-app Flutter Widgets Gallery + Configuration previews.
 */
object EzWidgetCanvasRenderer {

    private const val MAX_PREVIEW_PIXELS = 850_000f
    const val MAX_REMOTEVIEWS_PIXELS = 150_000f // ~600 KB ARGB_8888, safely below 1 MB Binder IPC limit

    fun renderPngBytes(
        context: Context,
        type: EzWidgetType,
        config: EzWidgetConfig,
        snapshot: EzWidgetSnapshot,
        widthDp: Int,
        heightDp: Int
    ): ByteArray {
        val bmp = renderBitmap(context, type, config, snapshot, widthDp, heightDp, MAX_PREVIEW_PIXELS)
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 95, out)
        bmp.recycle()
        return out.toByteArray()
    }

    fun renderBitmap(
        context: Context,
        type: EzWidgetType,
        config: EzWidgetConfig,
        snapshot: EzWidgetSnapshot,
        widthDp: Int,
        heightDp: Int,
        maxPixels: Float = MAX_PREVIEW_PIXELS
    ): Bitmap {
        val safeW = max(widthDp, 64)
        val safeH = max(heightDp, 64)
        val screenDensity = context.resources.displayMetrics.density.coerceIn(1.5f, 3.0f)

        var pxW = safeW * screenDensity
        var pxH = safeH * screenDensity
        val pixels = pxW * pxH
        val scale = if (pixels > maxPixels) {
            kotlin.math.sqrt(maxPixels / pixels)
        } else 1f
        val effectiveDensity = screenDensity * scale
        val bmpW = max(1, (pxW * scale).toInt())
        val bmpH = max(1, (pxH * scale).toInt())

        val bitmap = Bitmap.createBitmap(bmpW, bmpH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val palette = EzWidgetPalette.forTheme(config.theme)

        drawCardChrome(context, canvas, bmpW.toFloat(), bmpH.toFloat(), type, palette, effectiveDensity)

        val inset = 12f * effectiveDensity
        val content = RectF(inset, inset, bmpW - inset, bmpH - inset)

        when (type) {
            EzWidgetType.ADD_TRANSACTION -> drawAddTx(canvas, content, palette, snapshot, effectiveDensity)
            EzWidgetType.TRANSFER -> drawTransfer(canvas, content, palette, snapshot, effectiveDensity)
            EzWidgetType.TODAY_SPENDING -> drawTodaySpending(canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.SHORTCUTS -> drawShortcuts(context, canvas, content, palette, snapshot, effectiveDensity)
            EzWidgetType.NET_WORTH -> drawNetWorth(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.INCOME_EXPENSE -> drawIncomeExpense(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.BUDGET -> drawBudget(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.CATEGORIES -> drawCategories(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.LOANS -> drawLoans(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.SAVINGS_GOAL -> drawSavingsGoal(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.WEEKLY_SPENDING -> drawWeeklySpending(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.MONTHLY_TREND -> drawMonthlyTrend(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.SUBSCRIPTIONS -> drawSubscriptions(context, canvas, content, palette, snapshot, config, effectiveDensity)
            EzWidgetType.DASHBOARD -> drawDashboard(context, canvas, content, palette, snapshot, config, effectiveDensity)
        }

        return bitmap
    }

    private fun drawCardChrome(
        context: Context,
        canvas: Canvas,
        w: Float,
        h: Float,
        type: EzWidgetType,
        palette: EzWidgetPalette,
        d: Float
    ) {
        val margin = 2f * d
        val rect = RectF(margin, margin, w - margin, h - margin)
        val radius = 22f * d

        if (palette.theme != EzWidgetTheme.MATERIAL) {
            val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (palette.isDark) Color.argb(65, 0, 0, 0) else Color.argb(24, 15, 23, 42)
            }
            val shadowRect = RectF(rect.left, rect.top + 2f * d, rect.right, rect.bottom + 2.5f * d)
            canvas.drawRoundRect(shadowRect, radius, radius, shadowPaint)
        }

        canvas.save()
        val clip = Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) }
        canvas.clipPath(clip)

        val drewAsset = EzWidgetArtwork.drawThemeBackdrop(context, canvas, rect, type, palette, d)
        if (!drewAsset) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, rect.top, 0f, rect.bottom,
                    palette.bgTop, palette.bgBottom,
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawRoundRect(rect, radius, radius, fillPaint)
        }
        canvas.restore()

        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.borderColor
            style = Paint.Style.STROKE
            strokeWidth = palette.borderStrokeDp * d
        }
        canvas.drawRoundRect(rect, radius, radius, borderPaint)
    }

    private fun textPaint(color: Int, sp: Float, d: Float, bold: Boolean = false): TextPaint {
        return TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            this.textSize = sp * d
            this.typeface = if (bold) Typeface.create(Typeface.DEFAULT, Typeface.BOLD) else Typeface.DEFAULT
        }
    }

    private fun drawEllipsized(
        canvas: Canvas,
        text: String,
        x: Float,
        baselineY: Float,
        maxWidth: Float,
        paint: TextPaint,
        align: Paint.Align = Paint.Align.LEFT
    ) {
        if (maxWidth <= 4f) return
        val safeText = TextUtils.ellipsize(text, paint, maxWidth, TextUtils.TruncateAt.END).toString()
        paint.textAlign = align
        canvas.drawText(safeText, x, baselineY, paint)
    }

    private fun drawTitleWithOptionalBadge(
        context: Context,
        canvas: Canvas,
        box: RectF,
        title: String,
        palette: EzWidgetPalette,
        d: Float,
        hasCornerBadge: Boolean = true
    ): Float {
        val maxW = if (hasCornerBadge && palette.theme != EzWidgetTheme.MATERIAL) {
            box.width() - 34f * d
        } else {
            box.width()
        }
        val tp = textPaint(palette.textPrimary, 13.5f, d, bold = true)
        val y = box.top + 14f * d
        drawEllipsized(canvas, title, box.left, y, maxW, tp)
        if (hasCornerBadge && palette.theme != EzWidgetTheme.MATERIAL) {
            EzWidgetArtwork.drawCornerThemeBadge(context, canvas, box, palette, d)
        }
        return y + 10f * d
    }

    // #1 Add Transaction (1x1)
    private fun drawAddTx(
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        d: Float
    ) {
        val cx = box.centerX()
        val cy = box.centerY() - 10f * d
        val r = min(box.width(), box.height()) * 0.25f

        val circlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (palette.theme == EzWidgetTheme.GOLDEN) Color.parseColor("#EAB308") else palette.primary
        }
        canvas.drawCircle(cx, cy, r, circlePaint)
        if (palette.theme == EzWidgetTheme.MATERIAL) {
            val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.borderColor
                style = Paint.Style.STROKE
                strokeWidth = 2f * d
            }
            canvas.drawCircle(cx, cy, r, ring)
        }

        val plusPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (palette.theme == EzWidgetTheme.NIGHT || palette.theme == EzWidgetTheme.GOLDEN) {
                Color.parseColor("#1D2D44")
            } else Color.WHITE
            strokeWidth = 3.0f * d
            strokeCap = Paint.Cap.ROUND
        }
        val arm = r * 0.48f
        canvas.drawLine(cx - arm, cy, cx + arm, cy, plusPaint)
        canvas.drawLine(cx, cy - arm, cx, cy + arm, plusPaint)

        val labelPaint = textPaint(palette.textPrimary, 12f, d, bold = true)
        drawEllipsized(
            canvas,
            snapshot.str("w_add_tx"),
            cx,
            box.bottom - 4f * d,
            box.width(),
            labelPaint,
            Paint.Align.CENTER
        )
    }

    // #2 Transfer (1x1)
    private fun drawTransfer(
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        d: Float
    ) {
        val cx = box.centerX()
        val cy = box.centerY() - 10f * d
        val s = min(box.width(), box.height()) * 0.36f
        val arrowColor = if (palette.theme == EzWidgetTheme.MATERIAL) palette.borderColor else palette.income

        drawDoubleArrowIcon(canvas, cx, cy, s, arrowColor, 2.8f * d)

        val labelPaint = textPaint(palette.textPrimary, 12f, d, bold = true)
        drawEllipsized(
            canvas,
            snapshot.str("w_transfer"),
            cx,
            box.bottom - 4f * d,
            box.width(),
            labelPaint,
            Paint.Align.CENTER
        )
    }

    private fun drawDoubleArrowIcon(canvas: Canvas, cx: Float, cy: Float, s: Float, color: Int, strokeW: Float) {
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            style = Paint.Style.STROKE
            strokeWidth = strokeW
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        val w = s * 0.65f
        val y1 = cy - s * 0.22f
        val y2 = cy + s * 0.22f
        val head = s * 0.22f
        // Top arrow right
        canvas.drawLine(cx - w, y1, cx + w, y1, p)
        canvas.drawLine(cx + w - head, y1 - head, cx + w, y1, p)
        canvas.drawLine(cx + w - head, y1 + head, cx + w, y1, p)
        // Bottom arrow left
        canvas.drawLine(cx - w, y2, cx + w, y2, p)
        canvas.drawLine(cx - w + head, y2 - head, cx - w, y2, p)
        canvas.drawLine(cx - w + head, y2 + head, cx - w, y2, p)
    }

    // #3 Today's spending (1x1)
    private fun drawTodaySpending(
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val cx = box.centerX()
        val cy = box.top + box.height() * 0.30f
        val r = 16f * d

        // Downward red arrow badge
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.expense
            style = Paint.Style.STROKE
            strokeWidth = 3.2f * d
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawLine(cx, cy - r * 0.55f, cx, cy + r * 0.55f, p)
        canvas.drawLine(cx - r * 0.42f, cy + r * 0.15f, cx, cy + r * 0.58f, p)
        canvas.drawLine(cx + r * 0.42f, cy + r * 0.15f, cx, cy + r * 0.58f, p)

        val amountStr = snapshot.maskIfHidden(snapshot.todaySpentFormatted, config.hideAmounts)
        val amtPaint = textPaint(
            if (palette.isDark) Color.WHITE else palette.expense,
            16f,
            d,
            bold = true
        )
        drawEllipsized(canvas, amountStr, cx, box.centerY() + 18f * d, box.width(), amtPaint, Paint.Align.CENTER)

        val labelPaint = textPaint(palette.textSecondary, 11.5f, d, bold = true)
        drawEllipsized(canvas, snapshot.str("w_today"), cx, box.bottom - 3f * d, box.width(), labelPaint, Paint.Align.CENTER)
    }

    // #4 Shortcuts (2x1): Add, Transfer, Scan
    private fun drawShortcuts(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_shortcut_actions"), palette, d)
        val gap = 8f * d
        val slotW = (box.width() - gap * 2f) / 3f
        val slotH = max(36f * d, box.bottom - topY)

        val labels = listOf(snapshot.str("w_add"), snapshot.str("w_transfer"), snapshot.str("w_scan"))
        val colors = listOf(palette.primary, palette.income, palette.balance)

        for (i in 0 until 3) {
            val left = box.left + i * (slotW + gap)
            val tileRect = RectF(left, topY, left + slotW, topY + slotH)
            val tilePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.subCardSurface }
            canvas.drawRoundRect(tileRect, 12f * d, 12f * d, tilePaint)
            if (palette.theme == EzWidgetTheme.MATERIAL) {
                val b = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = palette.borderColor
                    style = Paint.Style.STROKE
                    strokeWidth = 1.4f * d
                }
                canvas.drawRoundRect(tileRect, 12f * d, 12f * d, b)
            }

            val iconCx = tileRect.centerX()
            val iconCy = tileRect.top + tileRect.height() * 0.40f
            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = colors[i]
                style = Paint.Style.STROKE
                strokeWidth = 2.1f * d
                strokeCap = Paint.Cap.ROUND
            }
            when (i) {
                0 -> {
                    val arm = 6.5f * d
                    canvas.drawLine(iconCx - arm, iconCy, iconCx + arm, iconCy, stroke)
                    canvas.drawLine(iconCx, iconCy - arm, iconCx, iconCy + arm, stroke)
                }
                1 -> drawDoubleArrowIcon(canvas, iconCx, iconCy, 14f * d, colors[i], 2.0f * d)
                2 -> {
                    val sr = 6.5f * d
                    canvas.drawRoundRect(RectF(iconCx - sr, iconCy - sr, iconCx + sr, iconCy + sr), 2.5f * d, 2.5f * d, stroke)
                    canvas.drawLine(iconCx - sr * 1.1f, iconCy, iconCx + sr * 1.1f, iconCy, stroke)
                }
            }

            val lp = textPaint(palette.textPrimary, 11f, d, bold = true)
            drawEllipsized(canvas, labels[i], iconCx, tileRect.bottom - 6f * d, slotW - 4f * d, lp, Paint.Align.CENTER)
        }
    }

    // #5 Net worth (2x1)
    private fun drawNetWorth(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val rightArtW = if (palette.theme == EzWidgetTheme.MATERIAL) 0f else 54f * d
        val textMaxW = box.width() - rightArtW

        val tpTitle = textPaint(palette.textSecondary, 13f, d, bold = true)
        drawEllipsized(canvas, snapshot.str("w_net_worth"), box.left, box.top + 15f * d, textMaxW, tpTitle)

        val amountText = snapshot.maskIfHidden(snapshot.netWorthFormatted, config.hideAmounts)
        val amtColor = if (snapshot.netWorthRaw < 0 && !config.hideAmounts) palette.expense else palette.textPrimary
        val tpAmt = textPaint(amtColor, 21f, d, bold = true)
        drawEllipsized(canvas, amountText, box.left, box.centerY() + 7f * d, textMaxW, tpAmt)

        // Pill below: Material uses tx count pill; others use delta % pill when available or tx count
        val subText = if (palette.theme != EzWidgetTheme.MATERIAL && !snapshot.netWorthDeltaLabel.isNullOrBlank()) {
            if (config.hideAmounts) snapshot.netWorthCountLabel else snapshot.netWorthDeltaLabel
        } else {
            snapshot.netWorthCountLabel
        }
        val pillTp = textPaint(palette.chipText, 11f, d, bold = true)
        val pillText = TextUtils.ellipsize(subText, pillTp, textMaxW - 14f * d, TextUtils.TruncateAt.END).toString()
        val pillW = min(textMaxW, pillTp.measureText(pillText) + 18f * d)
        val pillH = 20f * d
        val pillRect = RectF(box.left, box.bottom - pillH, box.left + pillW, box.bottom)
        val pillBg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.chipBg }
        canvas.drawRoundRect(pillRect, 10f * d, 10f * d, pillBg)
        canvas.drawText(pillText, pillRect.left + 9f * d, pillRect.bottom - 5.5f * d, pillTp)

        when (palette.theme) {
            EzWidgetTheme.GOLDEN -> {
                EzWidgetArtwork.drawCrownBadge(context, canvas, box.right - 22f * d, box.top + 24f * d, 18f * d)
            }
            EzWidgetTheme.NIGHT -> {
                EzWidgetArtwork.drawCrownCoin(canvas, box.right - 22f * d, box.top + 22f * d, 18f * d)
            }
            EzWidgetTheme.RAINY -> {
                EzWidgetArtwork.drawUmbrellaIcon(
                    canvas,
                    box.right - 24f * d,
                    box.centerY() + 4f * d,
                    36f * d,
                    Color.parseColor("#FACC15"),
                    Color.parseColor("#1D2D44"),
                    showRain = true
                )
            }
            EzWidgetTheme.MATERIAL -> Unit
        }
    }

    // #6 Budget (2x2)
    private fun drawBudget(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.budget.title, palette, d)
        if (!snapshot.budget.hasBudget) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_budget"), palette, d)
            return
        }

        val availH = box.bottom - topY - 24f * d
        val ringR = (min(box.width() * 0.42f, availH * 0.48f)).coerceAtLeast(22f * d)
        val cx = box.centerX()
        val cy = topY + availH * 0.48f

        val strokeW = 9f * d
        val arcRect = RectF(cx - ringR, cy - ringR, cx + ringR, cy + ringR)
        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.progressTrack
            style = Paint.Style.STROKE
            strokeWidth = strokeW
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawCircle(cx, cy, ringR, trackPaint)

        val sweep = ((snapshot.budget.percentUsed / 100.0).coerceIn(0.0, 1.0) * 360.0).toFloat()
        val ringColor = if (snapshot.budget.isOverBudget) palette.expense else palette.income
        val progPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = ringColor
            style = Paint.Style.STROKE
            strokeWidth = strokeW
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawArc(arcRect, -90f, sweep, false, progPaint)

        val leftLabel = textPaint(palette.textSecondary, 11f, d)
        drawEllipsized(canvas, snapshot.str("w_left"), cx, cy - 4f * d, ringR * 1.55f, leftLabel, Paint.Align.CENTER)

        val leftStr = snapshot.maskIfHidden(snapshot.budget.leftFormatted, config.hideAmounts)
        val leftAmt = textPaint(palette.textPrimary, 14f, d, bold = true)
        drawEllipsized(canvas, leftStr, cx, cy + 13f * d, ringR * 1.65f, leftAmt, Paint.Align.CENTER)

        val footer = "${snapshot.str("w_used")}: ${snapshot.maskIfHidden(snapshot.budget.usedFormatted, config.hideAmounts)}"
        val footPaint = textPaint(palette.textSecondary, 11.5f, d, bold = true)
        drawEllipsized(canvas, footer, cx, box.bottom - 2f * d, box.width(), footPaint, Paint.Align.CENTER)
    }

    // #7 Income / Expense (3x1)
    private fun drawIncomeExpense(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_month_inout"), palette, d)
        val incStr = snapshot.maskIfHidden(snapshot.monthIncomeFormatted, config.hideAmounts)
        val expStr = snapshot.maskIfHidden(snapshot.monthExpenseFormatted, config.hideAmounts)
        val balStr = snapshot.maskIfHidden(snapshot.monthBalanceFormatted, config.hideAmounts)

        if (palette.theme == EzWidgetTheme.MATERIAL) {
            val colW = box.width() / 3f
            val labels = listOf(snapshot.str("w_income"), snapshot.str("w_expense"), snapshot.str("w_balance"))
            val values = listOf(incStr, expStr, balStr)
            val cols = listOf(palette.income, palette.expense, palette.balance)

            for (i in 0 until 3) {
                val cx = box.left + colW * i + colW / 2f
                val badgeY = topY + 14f * d
                val pillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = cols[i]
                    alpha = 34
                }
                canvas.drawCircle(cx, badgeY, 12f * d, pillPaint)

                val iconTp = textPaint(cols[i], 12f, d, bold = true)
                val sym = when (i) {
                    0 -> "▲"
                    1 -> "▼"
                    else -> "="
                }
                iconTp.textAlign = Paint.Align.CENTER
                canvas.drawText(sym, cx, badgeY + 4f * d, iconTp)

                val valTp = textPaint(cols[i], 14f, d, bold = true)
                drawEllipsized(canvas, values[i], cx, box.bottom - 15f * d, colW - 8f * d, valTp, Paint.Align.CENTER)
                val lblTp = textPaint(palette.textSecondary, 11f, d)
                drawEllipsized(canvas, labels[i], cx, box.bottom - 2f * d, colW - 8f * d, lblTp, Paint.Align.CENTER)

                if (i < 2) {
                    val sepPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.gridLine; strokeWidth = 1f * d }
                    val sx = box.left + colW * (i + 1)
                    canvas.drawLine(sx, topY + 4f * d, sx, box.bottom - 4f * d, sepPaint)
                }
            }
        } else {
            val maxFlow = max(1.0, max(snapshot.monthIncomeRaw, kotlin.math.abs(snapshot.monthExpenseRaw)))
            val rowH = (box.bottom - topY) / 2.2f
            drawFlowBarRow(
                canvas, box.left, topY, box.width(), rowH,
                snapshot.str("w_income"), incStr, (snapshot.monthIncomeRaw / maxFlow).toFloat().coerceIn(0.05f, 1f),
                palette.income, palette, d
            )
            drawFlowBarRow(
                canvas, box.left, topY + rowH + 4f * d, box.width(), rowH,
                snapshot.str("w_expense"), expStr, (kotlin.math.abs(snapshot.monthExpenseRaw) / maxFlow).toFloat().coerceIn(0.05f, 1f),
                palette.expense, palette, d
            )
        }
    }

    private fun drawFlowBarRow(
        canvas: Canvas,
        x: Float,
        y: Float,
        w: Float,
        h: Float,
        label: String,
        value: String,
        ratio: Float,
        barColor: Int,
        palette: EzWidgetPalette,
        d: Float
    ) {
        val lblTp = textPaint(palette.textSecondary, 11.5f, d, bold = true)
        val valTp = textPaint(palette.textPrimary, 12.5f, d, bold = true)
        drawEllipsized(canvas, label, x, y + 11f * d, w * 0.45f, lblTp)
        drawEllipsized(canvas, value, x + w, y + 11f * d, w * 0.53f, valTp, Paint.Align.RIGHT)

        val barTop = y + 16f * d
        val barH = max(6f * d, min(10f * d, h - 18f * d))
        val trackRect = RectF(x, barTop, x + w, barTop + barH)
        val trackP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.progressTrack }
        canvas.drawRoundRect(trackRect, barH / 2f, barH / 2f, trackP)

        val fillRect = RectF(x, barTop, x + max(barH, w * ratio), barTop + barH)
        val fillP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = barColor }
        canvas.drawRoundRect(fillRect, barH / 2f, barH / 2f, fillP)
    }

    // #8 Spending categories (2x2)
    private fun drawCategories(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_categories"), palette, d)
        if (!snapshot.categories.hasData || snapshot.categories.slices.isEmpty()) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_categories"), palette, d)
            return
        }

        val slices = snapshot.categories.slices
        val chartH = box.bottom - topY
        val donutSize = min(box.width() * 0.48f, chartH * 0.88f)
        val cx = box.left + donutSize * 0.54f
        val cy = topY + chartH * 0.52f
        val radius = donutSize * 0.44f
        val thickness = radius * 0.34f
        val arcRect = RectF(cx - radius, cy - radius, cx + radius, cy + radius)

        var startAngle = -90f
        slices.forEachIndexed { idx, slice ->
            val sweep = ((slice.percent / 100.0) * 360.0).toFloat().coerceAtLeast(4f)
            val color = parseHexSafe(slice.colorHex, palette.donutColors[idx % palette.donutColors.size])
            val segPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                style = Paint.Style.STROKE
                strokeWidth = thickness
                strokeCap = Paint.Cap.BUTT
            }
            canvas.drawArc(arcRect, startAngle, max(2f, sweep - 3f), false, segPaint)
            startAngle += sweep
        }

        val totalLbl = textPaint(palette.textSecondary, 11f, d)
        drawEllipsized(canvas, snapshot.str("w_total"), cx, cy - 3f * d, radius * 1.3f, totalLbl, Paint.Align.CENTER)
        val totalStr = snapshot.maskIfHidden(snapshot.categories.totalFormatted, config.hideAmounts)
        val totalVal = textPaint(palette.textPrimary, 12.5f, d, bold = true)
        drawEllipsized(canvas, totalStr, cx, cy + 12f * d, radius * 1.35f, totalVal, Paint.Align.CENTER)

        // Legend on right side (top 4 + Other)
        val legX = box.left + donutSize + 8f * d
        val legW = box.right - legX
        if (legW > 28f * d) {
            val itemH = chartH / max(1, slices.size)
            slices.forEachIndexed { idx, slice ->
                val iy = topY + itemH * idx + itemH * 0.5f
                val c = parseHexSafe(slice.colorHex, palette.donutColors[idx % palette.donutColors.size])
                val iconBmp = EzWidgetArtwork.loadCategoryBitmap(context, slice.iconName)
                if (iconBmp != null) {
                    val iconRect = RectF(legX, iy - 6f * d, legX + 12f * d, iy + 6f * d)
                    canvas.drawBitmap(iconBmp, null, iconRect, Paint(Paint.FILTER_BITMAP_FLAG))
                } else {
                    val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = c }
                    canvas.drawCircle(legX + 5f * d, iy, 4.5f * d, dot)
                }
                val text = "${slice.name} ${slice.percent.toInt()}%"
                val lp = textPaint(palette.textPrimary, 11f, d, bold = idx == 0)
                drawEllipsized(canvas, text, legX + 15f * d, iy + 4f * d, legW - 15f * d, lp)
            }
        }
    }

    // #9 Loans (2x2)
    private fun drawLoans(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_loans"), palette, d)
        if (!snapshot.loans.hasLoans) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_loans"), palette, d)
            return
        }

        val lentStr = snapshot.maskIfHidden(snapshot.loans.owedToYouFormatted, config.hideAmounts)
        val oweStr = snapshot.maskIfHidden(snapshot.loans.youOweFormatted, config.hideAmounts)

        val rowH = (box.bottom - topY - 8f * d) / 2f
        val r1 = RectF(box.left, topY + 2f * d, box.right, topY + 2f * d + rowH)
        val r2 = RectF(box.left, r1.bottom + 6f * d, box.right, box.bottom)

        drawLoanSubCard(canvas, r1, snapshot.str("w_owed_to_you"), lentStr, palette.income, true, palette, d)
        drawLoanSubCard(canvas, r2, snapshot.str("w_you_owe"), oweStr, palette.expense, false, palette, d)
    }

    private fun drawLoanSubCard(
        canvas: Canvas,
        rect: RectF,
        label: String,
        amount: String,
        accent: Int,
        isUp: Boolean,
        palette: EzWidgetPalette,
        d: Float
    ) {
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.subCardSurface }
        canvas.drawRoundRect(rect, 12f * d, 12f * d, bg)
        if (palette.theme == EzWidgetTheme.MATERIAL) {
            val b = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.borderColor
                style = Paint.Style.STROKE
                strokeWidth = 1.2f * d
            }
            canvas.drawRoundRect(rect, 12f * d, 12f * d, b)
        }
        val iconR = 11f * d
        val ix = rect.left + 18f * d
        val iy = rect.centerY()
        val circle = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accent; alpha = 40 }
        canvas.drawCircle(ix, iy, iconR, circle)
        val symTp = textPaint(accent, 11.5f, d, bold = true)
        symTp.textAlign = Paint.Align.CENTER
        canvas.drawText(if (isUp) "↑" else "↓", ix, iy + 4f * d, symTp)

        val textX = ix + iconR + 8f * d
        val textW = rect.right - textX - 8f * d
        val lTp = textPaint(palette.textSecondary, 11f, d)
        val vTp = textPaint(accent, 14f, d, bold = true)
        drawEllipsized(canvas, label, textX, iy - 2f * d, textW, lTp)
        drawEllipsized(canvas, amount, textX, iy + 14f * d, textW, vTp)
    }

    // #10 Savings goal (2x2)
    private fun drawSavingsGoal(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val goal = snapshot.goals.firstOrNull { it.objectivePk == config.goalPk }
            ?: snapshot.goals.firstOrNull { it.isPinned }
            ?: snapshot.goals.firstOrNull()

        val title = goal?.name?.takeIf { it.isNotBlank() } ?: snapshot.str("w_goal")
        val topY = drawTitleWithOptionalBadge(context, canvas, box, title, palette, d)
        if (goal == null) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_goal"), palette, d)
            return
        }

        val pct = goal.percent.coerceIn(0.0, 999.0)
        val curStr = snapshot.maskIfHidden(goal.currentFormatted, config.hideAmounts)
        val tgtStr = snapshot.maskIfHidden(goal.targetFormatted, config.hideAmounts)

        val artSize = min(box.width() * 0.45f, (box.bottom - topY - 28f * d))
        val cx = box.centerX()
        val cy = topY + artSize * 0.52f + 2f * d

        if (palette.theme == EzWidgetTheme.GOLDEN) {
            val jarRect = RectF(cx - artSize * 0.42f, cy - artSize * 0.48f, cx + artSize * 0.42f, cy + artSize * 0.48f)
            EzWidgetArtwork.drawCoinJar(canvas, jarRect, pct)
            val pctTp = textPaint(palette.primary, 13f, d, bold = true)
            drawEllipsized(canvas, "${pct.toInt()}%", jarRect.right + 18f * d, cy + 4f * d, 42f * d, pctTp, Paint.Align.CENTER)
        } else if (palette.theme == EzWidgetTheme.MATERIAL && box.width() >= 145f * d) {
            // Match Material mockup: cute mascot on left + blue ring on right
            val pigS = min(box.width() * 0.44f, (box.bottom - topY - 22f * d))
            val pigRect = RectF(box.left, cy - pigS * 0.5f, box.left + pigS, cy + pigS * 0.5f)
            EzWidgetArtwork.drawPiggyMascot(context, canvas, pigRect, palette.theme)

            val ringX = box.left + pigS + (box.right - (box.left + pigS)) * 0.52f
            val ringR = (min((box.right - pigRect.right) * 0.44f, artSize * 0.42f)).coerceAtLeast(18f * d)
            val trackP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.progressTrack; style = Paint.Style.STROKE; strokeWidth = 7.5f * d
            }
            canvas.drawCircle(ringX, cy, ringR, trackP)
            val progP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.balance; style = Paint.Style.STROKE; strokeWidth = 7.5f * d; strokeCap = Paint.Cap.ROUND
            }
            canvas.drawArc(
                RectF(ringX - ringR, cy - ringR, ringX + ringR, cy + ringR),
                -90f, ((pct / 100.0).coerceIn(0.0, 1.0) * 360.0).toFloat(), false, progP
            )
            val pctTp = textPaint(palette.textPrimary, 14f, d, bold = true)
            drawEllipsized(canvas, "${pct.toInt()}%", ringX, cy + 4f * d, ringR * 1.55f, pctTp, Paint.Align.CENTER)
        } else {
            val ringR = (artSize * 0.45f).coerceAtLeast(20f * d)
            val trackP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.progressTrack
                style = Paint.Style.STROKE
                strokeWidth = 8.5f * d
            }
            canvas.drawCircle(cx, cy, ringR, trackP)
            val progP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (palette.theme == EzWidgetTheme.NIGHT) palette.primary else palette.balance
                style = Paint.Style.STROKE
                strokeWidth = 8.5f * d
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawArc(
                RectF(cx - ringR, cy - ringR, cx + ringR, cy + ringR),
                -90f,
                ((pct / 100.0).coerceIn(0.0, 1.0) * 360.0).toFloat(),
                false,
                progP
            )
            val pctTp = textPaint(palette.textPrimary, 16f, d, bold = true)
            drawEllipsized(canvas, "${pct.toInt()}%", cx, cy + 4f * d, ringR * 1.6f, pctTp, Paint.Align.CENTER)
            val reachedTp = textPaint(palette.textSecondary, 11f, d)
            drawEllipsized(canvas, snapshot.str("w_reached"), cx, cy + 18f * d, ringR * 1.5f, reachedTp, Paint.Align.CENTER)
        }

        val valTp = textPaint(palette.textPrimary, 13f, d, bold = true)
        drawEllipsized(canvas, "$curStr / $tgtStr", cx, box.bottom - 2f * d, box.width(), valTp, Paint.Align.CENTER)
    }

    // #11 Weekly spending (4x2)
    private fun drawWeeklySpending(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_weekly"), palette, d, hasCornerBadge = false)
        val totalText = "${snapshot.str("w_total")}: ${snapshot.maskIfHidden(snapshot.weekly.totalFormatted, config.hideAmounts)}"
        val rightTp = textPaint(palette.textPrimary, 12.5f, d, bold = true)
        drawEllipsized(canvas, totalText, box.right, box.top + 14f * d, box.width() * 0.52f, rightTp, Paint.Align.RIGHT)

        val days = snapshot.weekly.days
        if (days.isEmpty()) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_categories"), palette, d)
            return
        }

        val footerH = 18f * d
        val labelsH = 16f * d
        val chartTop = topY + 8f * d
        val chartBottom = box.bottom - footerH - labelsH
        val chartH = max(24f * d, chartBottom - chartTop)
        val maxVal = max(1.0, days.maxOf { it.amountRaw })

        // Baseline & 2 subtle horizontal grid lines
        val gridP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.gridLine
            strokeWidth = 1f * d
        }
        canvas.drawLine(box.left, chartBottom, box.right, chartBottom, gridP)
        canvas.drawLine(box.left, chartTop + chartH * 0.5f, box.right, chartTop + chartH * 0.5f, gridP)

        val colW = box.width() / 7f
        val barW = min(22f * d, colW * 0.55f)

        days.take(7).forEachIndexed { i, day ->
            val cx = box.left + colW * i + colW / 2f
            val hRatio = if (day.amountRaw <= 0) 0.06f else (day.amountRaw / maxVal).toFloat().coerceIn(0.10f, 1f)
            val barTop = chartBottom - chartH * hRatio
            val barRect = RectF(cx - barW / 2f, barTop, cx + barW / 2f, chartBottom)

            val barColor = if (day.isPeak && palette.theme != EzWidgetTheme.MATERIAL) {
                Color.parseColor("#FBBF24")
            } else {
                palette.barColors[i % palette.barColors.size]
            }
            val barPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = barColor }
            val radii = floatArrayOf(6f * d, 6f * d, 6f * d, 6f * d, 2f * d, 2f * d, 2f * d, 2f * d)
            val path = Path().apply { addRoundRect(barRect, radii, Path.Direction.CW) }
            canvas.drawPath(path, barPaint)

            if (palette.theme == EzWidgetTheme.MATERIAL) {
                val b = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = palette.borderColor
                    style = Paint.Style.STROKE
                    strokeWidth = 1.4f * d
                }
                canvas.drawPath(path, b)
            }

            val dayTp = textPaint(
                if (day.isToday) palette.primary else palette.textSecondary,
                11f,
                d,
                bold = day.isToday || day.isPeak
            )
            drawEllipsized(canvas, day.label, cx, chartBottom + 13f * d, colW - 2f * d, dayTp, Paint.Align.CENTER)
        }

        val avgStr = "${snapshot.str("w_avg")}: ${snapshot.maskIfHidden(snapshot.weekly.avgFormatted, config.hideAmounts)}"
        val footTp = textPaint(palette.textSecondary, 11.5f, d, bold = true)
        drawEllipsized(canvas, avgStr, box.left, box.bottom - 1f * d, box.width(), footTp)
    }

    // #12 Monthly trend (4x2)
    private fun drawMonthlyTrend(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_trend"), palette, d, hasCornerBadge = false)
        val count = config.trendMonths.let { if (it == 3 || it == 6 || it == 12) it else 6 }
        val points = snapshot.trend.months12.takeLast(count)

        val peakText = when (count) {
            3 -> snapshot.trend.peak3Formatted
            12 -> snapshot.trend.peak12Formatted
            else -> snapshot.trend.peak6Formatted
        }
        val peakDisplay = snapshot.maskIfHidden(peakText, config.hideAmounts)
        if (peakDisplay.isNotBlank()) {
            val pTp = textPaint(palette.chipText, 11f, d, bold = true)
            val pillW = min(box.width() * 0.48f, pTp.measureText(peakDisplay) + 14f * d)
            val pr = RectF(box.right - pillW, box.top + 1f * d, box.right, box.top + 18f * d)
            canvas.drawRoundRect(pr, 9f * d, 9f * d, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.chipBg })
            drawEllipsized(canvas, peakDisplay, pr.centerX(), pr.bottom - 4.5f * d, pillW - 6f * d, pTp, Paint.Align.CENTER)
        }

        if (points.isEmpty()) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_trend"), palette, d)
            return
        }

        val labelsH = 16f * d
        val chartRect = RectF(box.left + 4f * d, topY + 6f * d, box.right - 4f * d, box.bottom - labelsH)
        val maxVal = max(1.0, points.maxOf { max(it.incomeRaw, it.expenseRaw) })

        val gridP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.gridLine; strokeWidth = 1f * d }
        for (step in 0..2) {
            val gy = chartRect.top + (chartRect.height() / 2f) * step
            canvas.drawLine(chartRect.left, gy, chartRect.right, gy, gridP)
        }

        drawSmoothLine(canvas, chartRect, points.map { it.incomeRaw }, maxVal, palette.income, palette, d)
        drawSmoothLine(canvas, chartRect, points.map { it.expenseRaw }, maxVal, palette.expense, palette, d)

        val stepW = if (points.size > 1) chartRect.width() / (points.size - 1) else chartRect.width()
        val labelStep = if (points.size > 8) 2 else 1
        points.forEachIndexed { idx, pt ->
            if (idx % labelStep == 0 || idx == points.lastIndex) {
                val x = chartRect.left + idx * stepW
                val align = when (idx) {
                    0 -> Paint.Align.LEFT
                    points.lastIndex -> Paint.Align.RIGHT
                    else -> Paint.Align.CENTER
                }
                val lTp = textPaint(palette.textSecondary, 11f, d)
                drawEllipsized(canvas, pt.shortLabel, x, box.bottom - 1f * d, 36f * d, lTp, align)
            }
        }
    }

    private fun drawSmoothLine(
        canvas: Canvas,
        chart: RectF,
        values: List<Double>,
        maxVal: Double,
        color: Int,
        palette: EzWidgetPalette,
        d: Float
    ) {
        if (values.size < 2) return
        val pts = values.mapIndexed { idx, v ->
            val x = chart.left + (chart.width() / (values.size - 1)) * idx
            val y = chart.bottom - ((v / maxVal).toFloat().coerceIn(0f, 1f)) * (chart.height() * 0.90f)
            PointF(x, y)
        }

        val linePath = Path()
        linePath.moveTo(pts.first().x, pts.first().y)
        for (i in 0 until pts.size - 1) {
            val p0 = pts[i]
            val p1 = pts[i + 1]
            val cx = (p0.x + p1.x) / 2f
            linePath.cubicTo(cx, p0.y, cx, p1.y, p1.x, p1.y)
        }

        val areaPath = Path(linePath).apply {
            lineTo(pts.last().x, chart.bottom)
            lineTo(pts.first().x, chart.bottom)
            close()
        }
        val areaPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, chart.top, 0f, chart.bottom,
                Color.argb(if (palette.isDark) 75 else 60, Color.red(color), Color.green(color), Color.blue(color)),
                Color.argb(0, Color.red(color), Color.green(color), Color.blue(color)),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(areaPath, areaPaint)

        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            style = Paint.Style.STROKE
            strokeWidth = 2.4f * d
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawPath(linePath, linePaint)

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        val dotCenter = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = palette.cardSurface }
        pts.forEach { pt ->
            canvas.drawCircle(pt.x, pt.y, 3.2f * d, dotPaint)
            canvas.drawCircle(pt.x, pt.y, 1.4f * d, dotCenter)
        }
    }

    // #13 Subscriptions & Scheduled (4x2)
    private fun drawSubscriptions(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val topY = drawTitleWithOptionalBadge(context, canvas, box, snapshot.str("w_subs"), palette, d)
        val items = snapshot.upcoming.take(4)
        if (items.isEmpty()) {
            drawEmptyCenterMessage(canvas, box, topY, snapshot.str("w_empty_subs"), palette, d)
            return
        }

        val availH = box.bottom - topY
        val maxRows = if (availH < 100f * d) min(3, items.size) else min(4, items.size)
        val rowH = availH / maxRows

        items.take(maxRows).forEachIndexed { i, item ->
            val rowTop = topY + rowH * i
            val cy = rowTop + rowH * 0.5f
            val catColor = parseHexSafe(item.colorHex, palette.primary)

            val iconBmp = EzWidgetArtwork.loadCategoryBitmap(context, item.iconName)
            if (iconBmp != null) {
                canvas.drawBitmap(
                    iconBmp,
                    null,
                    RectF(box.left, cy - 8f * d, box.left + 16f * d, cy + 8f * d),
                    Paint(Paint.FILTER_BITMAP_FLAG)
                )
            } else {
                canvas.drawCircle(box.left + 7f * d, cy, 6f * d, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = catColor })
            }

            // Right badge ("Due" / "Overdue")
            val badgeTp = textPaint(if (item.isOverdue) palette.expense else palette.chipText, 11f, d, bold = true)
            val badgeText = item.badgeLabel
            val badgeW = min(68f * d, badgeTp.measureText(badgeText) + 12f * d)
            val badgeRect = RectF(box.right - badgeW, cy - 9f * d, box.right, cy + 9f * d)
            val badgeBg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (item.isOverdue) Color.argb(40, 220, 38, 38) else palette.chipBg
            }
            canvas.drawRoundRect(badgeRect, 9f * d, 9f * d, badgeBg)
            drawEllipsized(canvas, badgeText, badgeRect.centerX(), badgeRect.bottom - 5f * d, badgeW - 6f * d, badgeTp, Paint.Align.CENTER)

            val amtStr = snapshot.maskIfHidden(item.amountFormatted, config.hideAmounts)
            val textX = box.left + 22f * d
            val maxTextW = badgeRect.left - textX - 6f * d
            val rowText = "${item.name} (${item.dateLabel}) · $amtStr"
            val rTp = textPaint(palette.textPrimary, 12.5f, d, bold = true)
            drawEllipsized(canvas, rowText, textX, cy + 4.5f * d, maxTextW, rTp)
        }
    }

    // #14 Dashboard (4x4): Net worth, Mascot, 4 Quick Actions, Mini Trend + 3 Recent Tx
    private fun drawDashboard(
        context: Context,
        canvas: Canvas,
        box: RectF,
        palette: EzWidgetPalette,
        snapshot: EzWidgetSnapshot,
        config: EzWidgetConfig,
        d: Float
    ) {
        val headerY = box.top + 15f * d
        val titleTp = textPaint(palette.textPrimary, 14f, d, bold = true)
        drawEllipsized(canvas, "EZwallet", box.left, headerY, box.width() * 0.56f, titleTp)

        val nwLblTp = textPaint(palette.textSecondary, 11.5f, d)
        drawEllipsized(canvas, snapshot.str("w_net_worth"), box.left, headerY + 18f * d, box.width() * 0.58f, nwLblTp)

        val nwAmtStr = snapshot.maskIfHidden(snapshot.netWorthFormatted, config.hideAmounts)
        val nwColor = if (snapshot.netWorthRaw < 0 && !config.hideAmounts) palette.expense else palette.textPrimary
        val nwTp = textPaint(nwColor, 22f, d, bold = true)
        drawEllipsized(canvas, nwAmtStr, box.left, headerY + 42f * d, box.width() * 0.62f, nwTp)

        // Piggy mascot top-right
        val mascotSize = min(84f * d, box.height() * 0.27f)
        val mascotRect = RectF(box.right - mascotSize, box.top - 2f * d, box.right, box.top + mascotSize - 2f * d)
        EzWidgetArtwork.drawPiggyMascot(context, canvas, mascotRect, palette.theme)

        // Quick Actions section
        val qaLabelY = max(headerY + 58f * d, mascotRect.bottom - 4f * d) + 8f * d
        val qaLblTp = textPaint(palette.textSecondary, 11.5f, d, bold = true)
        drawEllipsized(canvas, snapshot.str("w_quick_actions"), box.left, qaLabelY, box.width(), qaLblTp)

        val qaTop = qaLabelY + 6f * d
        val qaH = 48f * d
        val qaGap = 7f * d
        val qaW = (box.width() - qaGap * 3f) / 4f
        val qaLabels = listOf(
            snapshot.str("w_add"),
            snapshot.str("w_transfer"),
            snapshot.str("w_goal_short"),
            snapshot.str("w_history")
        )
        val qaIcons = listOf("+", "⇄", "◎", "↺")

        for (i in 0 until 4) {
            val l = box.left + i * (qaW + qaGap)
            val qr = RectF(l, qaTop, l + qaW, qaTop + qaH)
            canvas.drawRoundRect(qr, 11f * d, 11f * d, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.subCardSurface })
            if (palette.theme == EzWidgetTheme.MATERIAL) {
                canvas.drawRoundRect(qr, 11f * d, 11f * d, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = palette.borderColor; style = Paint.Style.STROKE; strokeWidth = 1.2f * d
                })
            }
            val iTp = textPaint(palette.primary, 15f, d, bold = true)
            iTp.textAlign = Paint.Align.CENTER
            canvas.drawText(qaIcons[i], qr.centerX(), qr.top + 22f * d, iTp)

            val qTp = textPaint(palette.textPrimary, 11f, d)
            drawEllipsized(canvas, qaLabels[i], qr.centerX(), qr.bottom - 6f * d, qaW - 4f * d, qTp, Paint.Align.CENTER)
        }

        // Bottom split: Left mini trend chart, Right recent 3 transactions
        val bottomTop = qaTop + qaH + 10f * d
        val cardGap = 8f * d
        val leftW = box.width() * 0.44f
        val leftCard = RectF(box.left, bottomTop, box.left + leftW, box.bottom)
        val rightCard = RectF(leftCard.right + cardGap, bottomTop, box.right, box.bottom)

        val cardBgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.subCardSurface }
        canvas.drawRoundRect(leftCard, 13f * d, 13f * d, cardBgPaint)
        canvas.drawRoundRect(rightCard, 13f * d, 13f * d, cardBgPaint)
        if (palette.theme == EzWidgetTheme.MATERIAL) {
            val b = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.borderColor; style = Paint.Style.STROKE; strokeWidth = 1.2f * d
            }
            canvas.drawRoundRect(leftCard, 13f * d, 13f * d, b)
            canvas.drawRoundRect(rightCard, 13f * d, 13f * d, b)
        }

        // Left: Mini Trend
        val pad = 8f * d
        val secTp = textPaint(palette.textPrimary, 11.5f, d, bold = true)
        drawEllipsized(canvas, snapshot.str("w_trend"), leftCard.left + pad, leftCard.top + 16f * d, leftCard.width() - pad * 2f, secTp)
        val miniPts = snapshot.trend.months12.takeLast(6)
        if (miniPts.isEmpty()) {
            drawEllipsized(canvas, snapshot.str("w_empty_trend"), leftCard.centerX(), leftCard.centerY() + 8f * d, leftCard.width() - pad * 2f, textPaint(palette.textSecondary, 11f, d), Paint.Align.CENTER)
        } else {
            val miniChart = RectF(leftCard.left + pad, leftCard.top + 26f * d, leftCard.right - pad, leftCard.bottom - 10f * d)
            val mMax = max(1.0, miniPts.maxOf { max(it.incomeRaw, it.expenseRaw) })
            drawSmoothLine(canvas, miniChart, miniPts.map { it.incomeRaw }, mMax, palette.income, palette, d)
            drawSmoothLine(canvas, miniChart, miniPts.map { it.expenseRaw }, mMax, palette.expense, palette, d)
        }

        // Right: Recent 3 transactions
        drawEllipsized(canvas, snapshot.str("w_recent"), rightCard.left + pad, rightCard.top + 16f * d, rightCard.width() - pad * 2f, secTp)
        val recents = snapshot.recentTransactions.take(3)
        if (recents.isEmpty()) {
            drawEllipsized(canvas, snapshot.str("w_empty_recent"), rightCard.centerX(), rightCard.centerY() + 8f * d, rightCard.width() - pad * 2f, textPaint(palette.textSecondary, 11f, d), Paint.Align.CENTER)
        } else {
            val listTop = rightCard.top + 24f * d
            val itemH = (rightCard.bottom - listTop - 4f * d) / 3f
            recents.forEachIndexed { idx, tx ->
                val y = listTop + itemH * idx + itemH * 0.6f
                val amtStr = snapshot.maskIfHidden(
                    "${if (tx.isIncome) "+" else "-"}${tx.amountFormatted}",
                    config.hideAmounts
                )
                val aColor = if (tx.isIncome) palette.income else palette.expense
                val aTp = textPaint(aColor, 11.5f, d, bold = true)
                val amtW = min(rightCard.width() * 0.48f, aTp.measureText(amtStr) + 4f * d)
                drawEllipsized(canvas, amtStr, rightCard.right - pad, y, amtW, aTp, Paint.Align.RIGHT)

                val nTp = textPaint(palette.textPrimary, 11.5f, d)
                val nameW = rightCard.width() - pad * 2f - amtW - 4f * d
                drawEllipsized(canvas, tx.name, rightCard.left + pad, y, nameW, nTp)
            }
        }
    }

    private fun drawEmptyCenterMessage(
        canvas: Canvas,
        box: RectF,
        topY: Float,
        message: String,
        palette: EzWidgetPalette,
        d: Float
    ) {
        val cy = (topY + box.bottom) / 2f
        val tp = textPaint(palette.textSecondary, 12f, d)
        val words = message.split(" — ", " - ")
        if (words.size == 2) {
            drawEllipsized(canvas, words[0], box.centerX(), cy - 4f * d, box.width() - 8f * d, tp, Paint.Align.CENTER)
            val subTp = textPaint(palette.primary, 11.5f, d, bold = true)
            drawEllipsized(canvas, words[1], box.centerX(), cy + 14f * d, box.width() - 8f * d, subTp, Paint.Align.CENTER)
        } else {
            drawEllipsized(canvas, message, box.centerX(), cy + 4f * d, box.width() - 8f * d, tp, Paint.Align.CENTER)
        }
    }

    private fun parseHexSafe(hex: String?, fallback: Int): Int {
        if (hex.isNullOrBlank()) return fallback
        return try {
            val clean = if (hex.startsWith("#")) hex else "#$hex"
            Color.parseColor(clean)
        } catch (_: Exception) {
            fallback
        }
    }
}

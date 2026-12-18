package com.sangditoive.ezwallet.widgets

import android.content.Context
import android.graphics.*
import android.os.Handler
import android.os.Looper
import android.view.ContextThemeWrapper
import android.view.View
import android.widget.FrameLayout
import android.widget.RemoteViews
import java.io.ByteArrayOutputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Shared chart-bitmap and preview renderer.
 *
 * Home-screen widgets and in-app / config previews share the exact same
 * RemoteViews definition built by [EzWidgetRemoteViewsHelper.buildRemoteViewsForSize]:
 * text, borders, cards, buttons, icons and mascots render via native Android
 * views & drawables at full screen DPI, while this object supplies sharp
 * transparent-background chart bitmaps and rasterizes any RemoteViews for
 * in-app gallery / configuration previews.
 */
object EzWidgetCanvasRenderer {

    private const val MAX_PREVIEW_PIXELS = 850_000f
    const val MAX_CHART_REMOTEVIEWS_PIXELS = 110_000f // ~440 KB max ARGB_8888 per chart bitmap
    const val COMPACT_CHART_PIXELS = 55_000f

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
        val screenDensity = context.resources.displayMetrics.density.coerceIn(2.0f, 3.0f)

        val rawPxW = safeW * screenDensity
        val rawPxH = safeH * screenDensity
        val rawPixels = rawPxW * rawPxH
        val scale = if (rawPixels > maxPixels) sqrt(maxPixels / rawPixels) else 1f
        val bmpW = max(1, (rawPxW * scale).roundToInt())
        val bmpH = max(1, (rawPxH * scale).roundToInt())

        val remoteViews = EzWidgetRemoteViewsHelper.buildRemoteViewsForSize(
            context = context,
            type = type,
            providerClassName = type.providerClassName,
            config = config,
            snapshot = snapshot,
            widthDp = safeW,
            heightDp = safeH,
            widgetId = 0,
            chartMaxPixels = MAX_CHART_REMOTEVIEWS_PIXELS,
            includePendingIntents = false
        )

        return rasterizeRemoteViews(context, remoteViews, bmpW, bmpH)
    }

    private fun rasterizeRemoteViews(
        context: Context,
        remoteViews: RemoteViews,
        bmpW: Int,
        bmpH: Int
    ): Bitmap {
        val bitmap = Bitmap.createBitmap(bmpW, bmpH, Bitmap.Config.ARGB_8888)
        val drawBlock = {
            val themed = ContextThemeWrapper(context.applicationContext, android.R.style.Theme_DeviceDefault_Light)
            val parent = FrameLayout(themed)
            val view = remoteViews.apply(themed, parent)
            val wSpec = View.MeasureSpec.makeMeasureSpec(bmpW, View.MeasureSpec.EXACTLY)
            val hSpec = View.MeasureSpec.makeMeasureSpec(bmpH, View.MeasureSpec.EXACTLY)
            view.measure(wSpec, hSpec)
            view.layout(0, 0, bmpW, bmpH)
            val canvas = Canvas(bitmap)
            view.draw(canvas)
        }

        if (Looper.myLooper() == Looper.getMainLooper()) {
            drawBlock()
        } else {
            val latch = CountDownLatch(1)
            var err: Throwable? = null
            Handler(Looper.getMainLooper()).post {
                try {
                    drawBlock()
                } catch (t: Throwable) {
                    err = t
                } finally {
                    latch.countDown()
                }
            }
            latch.await(2500, TimeUnit.MILLISECONDS)
            err?.let { throw RuntimeException(it) }
        }
        return bitmap
    }

    // -------------------------------------------------------------------------
    // High-DPI transparent-background chart-only bitmaps
    // -------------------------------------------------------------------------

    private fun allocateChartBitmap(
        context: Context,
        boxWdp: Float,
        boxHdp: Float,
        maxPixels: Float
    ): Triple<Bitmap, Canvas, Float> {
        val density = context.resources.displayMetrics.density.coerceIn(2.0f, 3.0f)
        val rawW = max(32f, boxWdp) * density
        val rawH = max(32f, boxHdp) * density
        val pixels = rawW * rawH
        val scale = if (pixels > maxPixels) sqrt(maxPixels / pixels) else 1f
        val d = density * scale
        val w = max(16, (rawW * scale).roundToInt())
        val h = max(16, (rawH * scale).roundToInt())
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        return Triple(bmp, Canvas(bmp), d)
    }

    fun renderBudgetRingBitmap(
        context: Context,
        palette: EzWidgetPalette,
        percentUsed: Double,
        isOverBudget: Boolean,
        boxDp: Float = 104f,
        maxPixels: Float = MAX_CHART_REMOTEVIEWS_PIXELS
    ): Bitmap {
        val (bmp, canvas, d) = allocateChartBitmap(context, boxDp, boxDp, maxPixels)
        val size = min(bmp.width, bmp.height).toFloat()
        val cx = bmp.width / 2f
        val cy = bmp.height / 2f
        val strokeW = max(8f * d, size * 0.115f)
        val r = (size - strokeW) * 0.48f
        val arcRect = RectF(cx - r, cy - r, cx + r, cy + r)

        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.progressTrack
            style = Paint.Style.STROKE
            strokeWidth = strokeW
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawCircle(cx, cy, r, trackPaint)

        val sweep = ((percentUsed / 100.0).coerceIn(0.0, 1.0) * 360.0).toFloat()
        if (sweep > 0.5f) {
            val progPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (isOverBudget) palette.expense else palette.income
                style = Paint.Style.STROKE
                strokeWidth = strokeW
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawArc(arcRect, -90f, sweep, false, progPaint)
        }
        return bmp
    }

    fun renderCategoriesDonutBitmap(
        context: Context,
        palette: EzWidgetPalette,
        slices: List<SnapshotCategorySlice>,
        boxDp: Float = 96f,
        maxPixels: Float = MAX_CHART_REMOTEVIEWS_PIXELS
    ): Bitmap {
        val (bmp, canvas, _) = allocateChartBitmap(context, boxDp, boxDp, maxPixels)
        val size = min(bmp.width, bmp.height).toFloat()
        val cx = bmp.width / 2f
        val cy = bmp.height / 2f
        val thickness = size * 0.155f
        val radius = (size - thickness) * 0.48f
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
        return bmp
    }

    fun renderSavingsGoalVisualBitmap(
        context: Context,
        palette: EzWidgetPalette,
        percent: Double,
        boxDp: Float = 100f,
        maxPixels: Float = MAX_CHART_REMOTEVIEWS_PIXELS
    ): Bitmap {
        val (bmp, canvas, d) = allocateChartBitmap(context, boxDp, boxDp, maxPixels)
        if (palette.theme == EzWidgetTheme.GOLDEN) {
            val s = min(bmp.width, bmp.height).toFloat()
            val jarRect = RectF(
                bmp.width / 2f - s * 0.36f,
                bmp.height * 0.08f,
                bmp.width / 2f + s * 0.36f,
                bmp.height * 0.92f
            )
            EzWidgetArtwork.drawCoinJar(canvas, jarRect, percent)
            return bmp
        }

        val size = min(bmp.width, bmp.height).toFloat()
        val cx = bmp.width / 2f
        val cy = bmp.height / 2f
        val strokeW = max(7.5f * d, size * 0.115f)
        val r = (size - strokeW) * 0.47f
        val trackP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.progressTrack
            style = Paint.Style.STROKE
            strokeWidth = strokeW
        }
        canvas.drawCircle(cx, cy, r, trackP)

        val sweep = ((percent / 100.0).coerceIn(0.0, 1.0) * 360.0).toFloat()
        if (sweep > 0.5f) {
            val progP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (palette.theme == EzWidgetTheme.NIGHT) palette.primary else palette.balance
                style = Paint.Style.STROKE
                strokeWidth = strokeW
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawArc(
                RectF(cx - r, cy - r, cx + r, cy + r),
                -90f,
                sweep,
                false,
                progP
            )
        }
        return bmp
    }

    fun renderWeeklyBarsBitmap(
        context: Context,
        palette: EzWidgetPalette,
        days: List<SnapshotDayBar>,
        boxWdp: Float = 280f,
        boxHdp: Float = 96f,
        maxPixels: Float = MAX_CHART_REMOTEVIEWS_PIXELS
    ): Bitmap {
        val (bmp, canvas, d) = allocateChartBitmap(context, boxWdp, boxHdp, maxPixels)
        val padTop = 6f * d
        val padBottom = 3f * d
        val chartH = max(12f * d, bmp.height - padTop - padBottom)
        val chartBottom = padTop + chartH
        val maxVal = max(1.0, days.maxOfOrNull { it.amountRaw } ?: 1.0)

        val gridP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.gridLine
            strokeWidth = max(1f, 1f * d)
        }
        canvas.drawLine(0f, chartBottom, bmp.width.toFloat(), chartBottom, gridP)
        canvas.drawLine(0f, padTop + chartH * 0.5f, bmp.width.toFloat(), padTop + chartH * 0.5f, gridP)

        val colW = bmp.width / 7f
        val barW = min(24f * d, colW * 0.56f)

        days.take(7).forEachIndexed { i, day ->
            val cx = colW * i + colW / 2f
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
                    strokeWidth = max(1.2f, 1.4f * d)
                }
                canvas.drawPath(path, b)
            }
        }
        return bmp
    }

    fun renderMonthlyTrendBitmap(
        context: Context,
        palette: EzWidgetPalette,
        points: List<SnapshotTrendPoint>,
        boxWdp: Float = 280f,
        boxHdp: Float = 104f,
        showGrid: Boolean = true,
        maxPixels: Float = MAX_CHART_REMOTEVIEWS_PIXELS
    ): Bitmap {
        val (bmp, canvas, d) = allocateChartBitmap(context, boxWdp, boxHdp, maxPixels)
        if (points.size < 2) return bmp

        val chartRect = RectF(5f * d, 6f * d, bmp.width - 5f * d, bmp.height - 5f * d)
        val maxVal = max(1.0, points.maxOf { max(it.incomeRaw, it.expenseRaw) })

        if (showGrid) {
            val gridP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.gridLine
                strokeWidth = max(1f, 1f * d)
            }
            for (step in 0..2) {
                val gy = chartRect.top + (chartRect.height() / 2f) * step
                canvas.drawLine(chartRect.left, gy, chartRect.right, gy, gridP)
            }
        }

        drawSmoothLine(canvas, chartRect, points.map { it.incomeRaw }, maxVal, palette.income, palette, d)
        drawSmoothLine(canvas, chartRect, points.map { it.expenseRaw }, maxVal, palette.expense, palette, d)
        return bmp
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
            strokeWidth = max(2f, 2.3f * d)
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawPath(linePath, linePaint)

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        val dotCenter = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = if (palette.isDark) Color.parseColor("#1E293B") else Color.WHITE
        }
        pts.forEach { pt ->
            canvas.drawCircle(pt.x, pt.y, 3.1f * d, dotPaint)
            canvas.drawCircle(pt.x, pt.y, 1.35f * d, dotCenter)
        }
    }

    fun parseHexSafe(hex: String?, fallback: Int): Int {
        if (hex.isNullOrBlank()) return fallback
        return try {
            val clean = if (hex.startsWith("#")) hex else "#$hex"
            Color.parseColor(clean)
        } catch (_: Exception) {
            fallback
        }
    }
}

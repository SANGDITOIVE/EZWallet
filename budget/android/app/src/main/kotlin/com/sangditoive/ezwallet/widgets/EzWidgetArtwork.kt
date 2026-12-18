package com.sangditoive.ezwallet.widgets

import android.content.Context
import android.graphics.*
import com.sangditoive.ezwallet.R
import kotlin.math.max
import kotlin.math.min

object EzWidgetArtwork {

    private val categoryBitmapCache = HashMap<String, Bitmap?>()
    private val drawableBitmapCache = HashMap<Int, Bitmap?>()

    private fun loadResBitmap(context: Context, resId: Int): Bitmap? {
        if (resId == 0) return null
        drawableBitmapCache[resId]?.let { if (!it.isRecycled) return it }
        val bmp = runCatching { BitmapFactory.decodeResource(context.resources, resId) }.getOrNull()
        if (bmp != null) drawableBitmapCache[resId] = bmp
        return bmp
    }

    fun loadCategoryBitmap(context: Context, iconName: String): Bitmap? {
        if (iconName.isBlank() || iconName.startsWith("mi:")) return null
        val key = iconName.trim()
        if (categoryBitmapCache.containsKey(key)) return categoryBitmapCache[key]
        val cleanName = key.removePrefix("assets/categories/")
        val candidates = listOf(
            "flutter_assets/assets/categories/$cleanName",
            "flutter_assets/$cleanName"
        )
        var loaded: Bitmap? = null
        for (path in candidates) {
            try {
                context.assets.open(path).use { stream ->
                    loaded = BitmapFactory.decodeStream(stream)
                }
                if (loaded != null) break
            } catch (_: Exception) {
            }
        }
        if (categoryBitmapCache.size > 64) categoryBitmapCache.clear()
        categoryBitmapCache[key] = loaded
        return loaded
    }

    fun drawThemeBackdrop(
        context: Context,
        canvas: Canvas,
        rect: RectF,
        type: EzWidgetType,
        palette: EzWidgetPalette,
        d: Float
    ): Boolean {
        val bgRes = when (palette.theme) {
            EzWidgetTheme.GOLDEN -> R.drawable.ez_bg_golden
            EzWidgetTheme.RAINY -> R.drawable.ez_bg_rainy
            EzWidgetTheme.NIGHT -> R.drawable.ez_bg_night
            EzWidgetTheme.MATERIAL -> 0
        }
        if (bgRes != 0) {
            val bmp = loadResBitmap(context, bgRes)
            if (bmp != null) {
                drawCenterCropBitmap(canvas, bmp, rect)
                return true
            }
        }
        if (palette.theme == EzWidgetTheme.MATERIAL) {
            val baseColor = palette.surfaceFor(type)
            val lighter = blendWhite(baseColor, 0.28f)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    rect.left, rect.top, rect.right, rect.bottom,
                    lighter, baseColor,
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawRect(rect, paint)
            drawMaterialSparkles(canvas, rect, d)
            return true
        }
        return false
    }

    private fun drawCenterCropBitmap(canvas: Canvas, bmp: Bitmap, dst: RectF) {
        val srcW = bmp.width.toFloat()
        val srcH = bmp.height.toFloat()
        if (srcW <= 0f || srcH <= 0f) return
        val scale = max(dst.width() / srcW, dst.height() / srcH)
        val dx = dst.left + (dst.width() - srcW * scale) / 2f
        val dy = dst.top + (dst.height() - srcH * scale) / 2f
        val matrix = Matrix().apply {
            setScale(scale, scale)
            postTranslate(dx, dy)
        }
        canvas.drawBitmap(bmp, matrix, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
    }

    private fun blendWhite(color: Int, factor: Float): Int {
        val r = (Color.red(color) + (255 - Color.red(color)) * factor).toInt().coerceIn(0, 255)
        val g = (Color.green(color) + (255 - Color.green(color)) * factor).toInt().coerceIn(0, 255)
        val b = (Color.blue(color) + (255 - Color.blue(color)) * factor).toInt().coerceIn(0, 255)
        return Color.rgb(r, g, b)
    }

    private fun drawMaterialSparkles(canvas: Canvas, rect: RectF, d: Float) {
        val p1 = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(65, 255, 255, 255) }
        canvas.drawCircle(rect.right - 22f * d, rect.top + 18f * d, 26f * d, p1)
        canvas.drawCircle(rect.left + 16f * d, rect.bottom - 14f * d, 18f * d, p1)
    }

    fun drawFourPointStar(canvas: Canvas, cx: Float, cy: Float, r: Float, paint: Paint) {
        val path = Path().apply {
            moveTo(cx, cy - r)
            quadTo(cx, cy, cx + r, cy)
            quadTo(cx, cy, cx, cy + r)
            quadTo(cx, cy, cx - r, cy)
            quadTo(cx, cy, cx, cy - r)
            close()
        }
        canvas.drawPath(path, paint)
    }

    fun drawCrownBadge(context: Context, canvas: Canvas, cx: Float, cy: Float, r: Float) {
        val bmp = loadResBitmap(context, R.drawable.ez_crown_badge)
        if (bmp != null) {
            val dst = RectF(cx - r * 1.25f, cy - r * 1.25f, cx + r * 1.25f, cy + r * 1.25f)
            canvas.drawBitmap(bmp, null, dst, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
            return
        }
        drawCrownCoin(canvas, cx, cy, r)
    }

    fun drawCrownCoin(canvas: Canvas, cx: Float, cy: Float, r: Float) {
        val outerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                cx - r, cy - r, cx + r, cy + r,
                intArrayOf(Color.parseColor("#FDE68A"), Color.parseColor("#F59E0B"), Color.parseColor("#B45309")),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, cy, r, outerPaint)

        val innerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#FCD34D")
        }
        canvas.drawCircle(cx, cy, r * 0.78f, innerPaint)

        val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#B45309")
            style = Paint.Style.STROKE
            strokeWidth = (r * 0.12f).coerceAtLeast(1.2f)
        }
        canvas.drawCircle(cx, cy, r * 0.78f, rimPaint)
    }

    fun drawUmbrellaIcon(canvas: Canvas, cx: Float, cy: Float, size: Float, canopyColor: Int, strokeColor: Int, showRain: Boolean = true) {
        val r = size * 0.42f
        val canopyPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = canopyColor
            style = Paint.Style.FILL
        }
        val dome = RectF(cx - r, cy - r * 0.85f, cx + r, cy + r * 0.75f)
        canvas.drawArc(dome, 180f, 180f, true, canopyPaint)

        val outline = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = strokeColor
            style = Paint.Style.STROKE
            strokeWidth = (size * 0.06f).coerceAtLeast(1.4f)
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawArc(dome, 180f, 180f, true, outline)
        canvas.drawLine(cx, cy - r * 0.05f, cx, cy + r * 0.65f, outline)
        val hookRect = RectF(cx, cy + r * 0.45f, cx + r * 0.34f, cy + r * 0.82f)
        canvas.drawArc(hookRect, 0f, 180f, false, outline)

        if (showRain) {
            val rainPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#60A5FA")
                strokeWidth = (size * 0.05f).coerceAtLeast(1.2f)
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawLine(cx - r * 0.7f, cy - r * 1.15f, cx - r * 0.82f, cy - r * 0.9f, rainPaint)
            canvas.drawLine(cx + r * 0.6f, cy - r * 1.1f, cx + r * 0.48f, cy - r * 0.85f, rainPaint)
        }
    }

    fun drawCoinJar(canvas: Canvas, rect: RectF, fillPercent: Double) {
        val w = rect.width()
        val h = rect.height()
        val lidH = h * 0.14f
        val bodyTop = rect.top + lidH * 0.85f
        val bodyRect = RectF(rect.left + w * 0.08f, bodyTop, rect.right - w * 0.08f, rect.bottom)

        val glassPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(190, 255, 252, 240)
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(bodyRect, w * 0.22f, w * 0.22f, glassPaint)

        canvas.save()
        val clipPath = Path().apply {
            addRoundRect(bodyRect, w * 0.22f, w * 0.22f, Path.Direction.CW)
        }
        canvas.clipPath(clipPath)

        val clamped = (fillPercent / 100.0).coerceIn(0.05, 1.0).toFloat()
        val usableH = bodyRect.height() * 0.84f
        val fillTop = bodyRect.bottom - usableH * clamped

        val coinFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                bodyRect.left, fillTop, bodyRect.right, bodyRect.bottom,
                Color.parseColor("#FDE68A"), Color.parseColor("#D97706"),
                Shader.TileMode.CLAMP
            )
        }
        val fillRect = RectF(bodyRect.left + w * 0.04f, fillTop, bodyRect.right - w * 0.04f, bodyRect.bottom)
        canvas.drawRoundRect(fillRect, w * 0.12f, w * 0.12f, coinFill)

        val coinRadius = w * 0.17f
        var yPos = bodyRect.bottom - coinRadius * 0.8f
        var rowIdx = 0
        while (yPos > fillTop + coinRadius * 0.35f) {
            val offsetX = if (rowIdx % 2 == 0) -coinRadius * 0.55f else coinRadius * 0.55f
            drawCrownCoin(canvas, bodyRect.centerX() + offsetX, yPos, coinRadius)
            drawCrownCoin(canvas, bodyRect.centerX() - offsetX * 0.7f, yPos - coinRadius * 0.2f, coinRadius * 0.9f)
            yPos -= coinRadius * 1.15f
            rowIdx++
        }
        canvas.restore()

        val outlinePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#C89B3C")
            style = Paint.Style.STROKE
            strokeWidth = (w * 0.035f).coerceAtLeast(1.4f)
        }
        canvas.drawRoundRect(bodyRect, w * 0.22f, w * 0.22f, outlinePaint)

        val lidRect = RectF(rect.left + w * 0.18f, rect.top, rect.right - w * 0.18f, rect.top + lidH)
        val lidPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                lidRect.left, lidRect.top, lidRect.right, lidRect.bottom,
                Color.parseColor("#FDE68A"), Color.parseColor("#CA8A04"),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(lidRect, lidH * 0.45f, lidH * 0.45f, lidPaint)
        canvas.drawRoundRect(lidRect, lidH * 0.45f, lidH * 0.45f, outlinePaint)
    }

    fun drawPiggyMascot(context: Context, canvas: Canvas, bounds: RectF, theme: EzWidgetTheme) {
        val resId = when (theme) {
            EzWidgetTheme.MATERIAL -> R.drawable.ez_mascot_material
            EzWidgetTheme.GOLDEN -> R.drawable.ez_mascot_golden
            EzWidgetTheme.RAINY -> R.drawable.ez_mascot_rainy
            EzWidgetTheme.NIGHT -> R.drawable.ez_mascot_night
        }
        val bmp = loadResBitmap(context, resId)
        if (bmp != null) {
            val s = min(bounds.width(), bounds.height())
            val dst = RectF(
                bounds.centerX() - s * 0.5f,
                bounds.centerY() - s * 0.5f,
                bounds.centerX() + s * 0.5f,
                bounds.centerY() + s * 0.5f
            )
            canvas.drawBitmap(bmp, null, dst, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
        }
    }

    fun drawCornerThemeBadge(context: Context, canvas: Canvas, rect: RectF, palette: EzWidgetPalette, d: Float) {
        val bx = rect.right - 20f * d
        val by = rect.top + 18f * d
        when (palette.theme) {
            EzWidgetTheme.GOLDEN -> drawCrownBadge(context, canvas, bx, by, 10f * d)
            EzWidgetTheme.RAINY -> drawUmbrellaIcon(
                canvas,
                bx,
                by,
                18f * d,
                Color.parseColor("#64748B"),
                palette.textPrimary,
                showRain = false
            )
            EzWidgetTheme.NIGHT -> drawCrownCoin(canvas, bx, by, 8.5f * d)
            EzWidgetTheme.MATERIAL -> Unit
        }
    }
}

package com.sangditoive.ezwallet.widgets

import android.content.Context
import android.graphics.*
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

object EzWidgetArtwork {

    private val categoryBitmapCache = HashMap<String, Bitmap?>()

    /**
     * Checks if user supplied a custom drawable named e.g. `ez_mascot_material.png`.
     * If absent, callers fall back to crisp programmatic vector art.
     */
    fun loadOptionalDrawableBitmap(context: Context, name: String): Bitmap? {
        val resId = context.resources.getIdentifier(name, "drawable", context.packageName)
        if (resId == 0) return null
        return runCatching { BitmapFactory.decodeResource(context.resources, resId) }.getOrNull()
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

    fun drawThemeDecorations(canvas: Canvas, rect: RectF, palette: EzWidgetPalette, density: Float) {
        when (palette.theme) {
            EzWidgetTheme.NIGHT -> {
                // Soft constellation lines & stars in top/bottom corners
                val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.argb(120, 251, 191, 36)
                    style = Paint.Style.FILL
                }
                val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.argb(55, 165, 186, 214)
                    strokeWidth = 1.0f * density
                    style = Paint.Style.STROKE
                }
                val p1 = PointF(rect.right - 34f * density, rect.top + 16f * density)
                val p2 = PointF(rect.right - 22f * density, rect.top + 24f * density)
                val p3 = PointF(rect.right - 12f * density, rect.top + 14f * density)
                canvas.drawLine(p1.x, p1.y, p2.x, p2.y, linePaint)
                canvas.drawLine(p2.x, p2.y, p3.x, p3.y, linePaint)
                drawFourPointStar(canvas, p1.x, p1.y, 2.5f * density, starPaint)
                drawFourPointStar(canvas, p2.x, p2.y, 1.8f * density, starPaint)
                drawFourPointStar(canvas, p3.x, p3.y, 2.8f * density, starPaint)
            }
            EzWidgetTheme.GOLDEN -> {
                val sparkPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.argb(150, 245, 158, 11)
                    style = Paint.Style.FILL
                }
                drawFourPointStar(canvas, rect.right - 18f * density, rect.top + 16f * density, 3.2f * density, sparkPaint)
                drawFourPointStar(canvas, rect.left + 16f * density, rect.bottom - 14f * density, 2.3f * density, sparkPaint)
            }
            EzWidgetTheme.RAINY -> {
                val dropPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.argb(75, 59, 130, 246)
                    strokeWidth = 1.4f * density
                    strokeCap = Paint.Cap.ROUND
                }
                canvas.drawLine(rect.right - 26f * density, rect.top + 8f * density, rect.right - 30f * density, rect.top + 16f * density, dropPaint)
                canvas.drawLine(rect.right - 15f * density, rect.top + 12f * density, rect.right - 19f * density, rect.top + 20f * density, dropPaint)
            }
            EzWidgetTheme.MATERIAL -> Unit
        }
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

        // Small crown inside coin
        val crownPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#92400E")
            style = Paint.Style.FILL
        }
        val cw = r * 0.85f
        val ch = r * 0.55f
        val crown = Path().apply {
            moveTo(cx - cw * 0.5f, cy + ch * 0.45f)
            lineTo(cx - cw * 0.5f, cy - ch * 0.25f)
            lineTo(cx - cw * 0.2f, cy + ch * 0.1f)
            lineTo(cx, cy - ch * 0.45f)
            lineTo(cx + cw * 0.2f, cy + ch * 0.1f)
            lineTo(cx + cw * 0.5f, cy - ch * 0.25f)
            lineTo(cx + cw * 0.5f, cy + ch * 0.45f)
            close()
        }
        canvas.drawPath(crown, crownPaint)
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
        // Handle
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

        // Glass body
        val glassPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(180, 255, 252, 240)
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(bodyRect, w * 0.22f, w * 0.22f, glassPaint)

        // Clip coins inside jar body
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

        // Individual stacked coins visible inside fill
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

        // Jar outline + gold cap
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
        val customName = when (theme) {
            EzWidgetTheme.MATERIAL -> "ez_mascot_material"
            EzWidgetTheme.GOLDEN -> "ez_mascot_golden"
            EzWidgetTheme.RAINY -> "ez_mascot_rainy"
            EzWidgetTheme.NIGHT -> "ez_mascot_night"
        }
        val customBmp = loadOptionalDrawableBitmap(context, customName)
        if (customBmp != null) {
            canvas.drawBitmap(customBmp, null, bounds, Paint(Paint.FILTER_BITMAP_FLAG))
            return
        }

        val cx = bounds.centerX()
        val cy = bounds.centerY()
        val s = min(bounds.width(), bounds.height())
        val strokeW = (s * 0.032f).coerceAtLeast(1.3f)
        val strokeColor = if (theme == EzWidgetTheme.MATERIAL) Color.parseColor("#1D2D44") else Color.parseColor("#9E4B63")

        val outline = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = strokeColor
            style = Paint.Style.STROKE
            strokeWidth = strokeW
            strokeJoin = Paint.Join.ROUND
            strokeCap = Paint.Cap.ROUND
        }

        // Theme base support (cloud / puddle / coins)
        if (theme == EzWidgetTheme.NIGHT) {
            val cloudPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#E2ECF7")
            }
            val cloudY = cy + s * 0.24f
            canvas.drawCircle(cx - s * 0.24f, cloudY, s * 0.14f, cloudPaint)
            canvas.drawCircle(cx, cloudY - s * 0.04f, s * 0.19f, cloudPaint)
            canvas.drawCircle(cx + s * 0.24f, cloudY, s * 0.14f, cloudPaint)
            canvas.drawRoundRect(
                RectF(cx - s * 0.36f, cloudY - s * 0.03f, cx + s * 0.36f, cloudY + s * 0.15f),
                s * 0.08f, s * 0.08f, cloudPaint
            )
            drawCrownCoin(canvas, cx + s * 0.22f, cloudY + s * 0.09f, s * 0.075f)
            drawCrownCoin(canvas, cx + s * 0.33f, cloudY + s * 0.07f, s * 0.065f)
        } else if (theme == EzWidgetTheme.RAINY) {
            val puddlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#7CC4FA")
            }
            canvas.drawOval(RectF(cx - s * 0.42f, cy + s * 0.22f, cx + s * 0.42f, cy + s * 0.42f), puddlePaint)
            drawCrownCoin(canvas, cx + s * 0.25f, cy + s * 0.31f, s * 0.07f)
        } else if (theme == EzWidgetTheme.GOLDEN) {
            drawCrownCoin(canvas, cx - s * 0.30f, cy + s * 0.30f, s * 0.085f)
            drawCrownCoin(canvas, cx - s * 0.18f, cy + s * 0.34f, s * 0.075f)
            drawCrownCoin(canvas, cx + s * 0.24f, cy + s * 0.32f, s * 0.085f)
        }

        // Piggy body
        val pigFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                cx, cy - s * 0.25f, cx, cy + s * 0.25f,
                Color.parseColor("#FBB6C8"), Color.parseColor("#F47C98"),
                Shader.TileMode.CLAMP
            )
        }
        val bodyRect = RectF(cx - s * 0.29f, cy - s * 0.15f, cx + s * 0.29f, cy + s * 0.28f)

        // Ears
        val earPathL = Path().apply {
            moveTo(cx - s * 0.21f, cy - s * 0.08f)
            lineTo(cx - s * 0.25f, cy - s * 0.26f)
            lineTo(cx - s * 0.07f, cy - s * 0.16f)
            close()
        }
        val earPathR = Path().apply {
            moveTo(cx + s * 0.18f, cy - s * 0.11f)
            lineTo(cx + s * 0.24f, cy - s * 0.27f)
            lineTo(cx + s * 0.06f, cy - s * 0.17f)
            close()
        }
        canvas.drawPath(earPathL, pigFill)
        canvas.drawPath(earPathR, pigFill)
        canvas.drawPath(earPathL, outline)
        canvas.drawPath(earPathR, outline)

        // Legs
        val legPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#EE7491") }
        val legL = RectF(cx - s * 0.19f, cy + s * 0.20f, cx - s * 0.09f, cy + s * 0.33f)
        val legR = RectF(cx + s * 0.09f, cy + s * 0.20f, cx + s * 0.19f, cy + s * 0.33f)
        canvas.drawRoundRect(legL, s * 0.04f, s * 0.04f, legPaint)
        canvas.drawRoundRect(legR, s * 0.04f, s * 0.04f, legPaint)
        canvas.drawRoundRect(legL, s * 0.04f, s * 0.04f, outline)
        canvas.drawRoundRect(legR, s * 0.04f, s * 0.04f, outline)

        // Main oval body
        canvas.drawOval(bodyRect, pigFill)
        canvas.drawOval(bodyRect, outline)

        // Curly tail
        val tail = Path().apply {
            moveTo(cx + s * 0.28f, cy + s * 0.05f)
            cubicTo(cx + s * 0.38f, cy - s * 0.02f, cx + s * 0.38f, cy + s * 0.12f, cx + s * 0.33f, cy + s * 0.08f)
        }
        canvas.drawPath(tail, outline)

        // Snout
        val snoutRect = RectF(cx - s * 0.24f, cy + s * 0.01f, cx - s * 0.06f, cy + s * 0.14f)
        val snoutPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#F99BB2") }
        canvas.drawOval(snoutRect, snoutPaint)
        canvas.drawOval(snoutRect, outline)
        val nostrilPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = strokeColor }
        canvas.drawCircle(snoutRect.centerX() - s * 0.032f, snoutRect.centerY(), s * 0.018f, nostrilPaint)
        canvas.drawCircle(snoutRect.centerX() + s * 0.032f, snoutRect.centerY(), s * 0.018f, nostrilPaint)

        // Eyes (sleeping curved arc for Night Sky, happy dots for others)
        if (theme == EzWidgetTheme.NIGHT) {
            val eyeArc = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#1E293B")
                style = Paint.Style.STROKE
                strokeWidth = strokeW * 0.9f
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawArc(RectF(cx - s * 0.14f, cy - s * 0.05f, cx - s * 0.05f, cy + s * 0.02f), 10f, 160f, false, eyeArc)
            canvas.drawArc(RectF(cx + s * 0.01f, cy - s * 0.05f, cx + s * 0.10f, cy + s * 0.02f), 10f, 160f, false, eyeArc)
            val zPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = s * 0.13f
                typeface = Typeface.DEFAULT_BOLD
            }
            canvas.drawText("z", cx - s * 0.25f, cy - s * 0.22f, zPaint)
            zPaint.textSize = s * 0.16f
            canvas.drawText("Z", cx - s * 0.34f, cy - s * 0.32f, zPaint)
        } else {
            val eyePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#1D2D44") }
            canvas.drawCircle(cx - s * 0.09f, cy - s * 0.04f, s * 0.023f, eyePaint)
            canvas.drawCircle(cx + s * 0.05f, cy - s * 0.04f, s * 0.023f, eyePaint)
        }

        // Theme headgear!
        when (theme) {
            EzWidgetTheme.MATERIAL -> {
                // Yellow safety hard hat
                val hatPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#FACC15") }
                val hatDome = RectF(cx - s * 0.15f, cy - s * 0.33f, cx + s * 0.15f, cy - s * 0.09f)
                canvas.drawArc(hatDome, 180f, 180f, true, hatPaint)
                canvas.drawArc(hatDome, 180f, 180f, true, outline)
                val brim = RectF(cx - s * 0.19f, cy - s * 0.23f, cx + s * 0.18f, cy - s * 0.18f)
                canvas.drawRoundRect(brim, s * 0.02f, s * 0.02f, hatPaint)
                canvas.drawRoundRect(brim, s * 0.02f, s * 0.02f, outline)
            }
            EzWidgetTheme.GOLDEN -> {
                // Gold crown
                val crownPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    shader = LinearGradient(
                        cx - s * 0.12f, cy - s * 0.35f, cx + s * 0.12f, cy - s * 0.15f,
                        Color.parseColor("#FDE68A"), Color.parseColor("#D97706"),
                        Shader.TileMode.CLAMP
                    )
                }
                val crownPath = Path().apply {
                    moveTo(cx - s * 0.11f, cy - s * 0.16f)
                    lineTo(cx - s * 0.13f, cy - s * 0.31f)
                    lineTo(cx - s * 0.05f, cy - s * 0.23f)
                    lineTo(cx, cy - s * 0.35f)
                    lineTo(cx + s * 0.05f, cy - s * 0.23f)
                    lineTo(cx + s * 0.13f, cy - s * 0.31f)
                    lineTo(cx + s * 0.11f, cy - s * 0.16f)
                    close()
                }
                canvas.drawPath(crownPath, crownPaint)
                canvas.drawPath(crownPath, outline)
            }
            EzWidgetTheme.RAINY -> {
                drawUmbrellaIcon(
                    canvas,
                    cx + s * 0.02f,
                    cy - s * 0.33f,
                    s * 0.56f,
                    Color.parseColor("#FACC15"),
                    Color.parseColor("#1D2D44"),
                    showRain = true
                )
            }
            EzWidgetTheme.NIGHT -> {
                // Crescent moon accent in top-right
                val moonPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#FDE68A") }
                val mx = cx + s * 0.33f
                val my = cy - s * 0.29f
                val mr = s * 0.11f
                val moonPath = Path().apply {
                    addCircle(mx, my, mr, Path.Direction.CW)
                }
                val cutPath = Path().apply {
                    addCircle(mx + mr * 0.42f, my - mr * 0.25f, mr * 0.88f, Path.Direction.CW)
                }
                moonPath.op(cutPath, Path.Op.DIFFERENCE)
                canvas.drawPath(moonPath, moonPaint)
            }
        }
    }

    fun drawCornerThemeBadge(canvas: Canvas, rect: RectF, palette: EzWidgetPalette, density: Float) {
        val bx = rect.right - 22f * density
        val by = rect.top + 20f * density
        when (palette.theme) {
            EzWidgetTheme.GOLDEN -> drawCrownCoin(canvas, bx, by, 10f * density)
            EzWidgetTheme.RAINY -> drawUmbrellaIcon(
                canvas,
                bx,
                by,
                19f * density,
                Color.parseColor("#64748B"),
                palette.textPrimary,
                showRain = false
            )
            EzWidgetTheme.NIGHT -> {
                val badgeBg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(60, 251, 191, 36) }
                canvas.drawCircle(bx, by, 11f * density, badgeBg)
                drawCrownCoin(canvas, bx, by, 8.5f * density)
            }
            EzWidgetTheme.MATERIAL -> Unit
        }
    }
}

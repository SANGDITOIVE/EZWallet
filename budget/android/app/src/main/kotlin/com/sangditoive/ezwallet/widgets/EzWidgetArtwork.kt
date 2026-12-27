package com.sangditoive.ezwallet.widgets

import android.content.Context
import android.graphics.*

/**
 * Minimal artwork helper for home-screen widgets (single clean Light/Dark theme).
 */
object EzWidgetArtwork {

    fun loadCategoryBitmap(context: Context, iconName: String): Bitmap? = null

    fun drawThemeBackdrop(
        context: Context,
        canvas: Canvas,
        rect: RectF,
        type: EzWidgetType,
        palette: EzWidgetPalette,
        d: Float
    ): Boolean {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.cardSurface
            style = Paint.Style.FILL
        }
        canvas.drawRect(rect, paint)
        return true
    }

    fun drawPiggyMascot(context: Context, canvas: Canvas, bounds: RectF, theme: EzWidgetTheme) = Unit

    fun drawCornerThemeBadge(context: Context, canvas: Canvas, rect: RectF, palette: EzWidgetPalette, d: Float) = Unit
}

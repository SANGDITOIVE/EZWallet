package com.sangditoive.ezwallet.widgets

import android.graphics.Color

data class EzWidgetPalette(
    val theme: EzWidgetTheme,
    val bgTop: Int,
    val bgBottom: Int,
    val cardSurface: Int,
    val subCardSurface: Int,
    val borderColor: Int,
    val borderStrokeDp: Float,
    val textPrimary: Int,
    val textSecondary: Int,
    val primary: Int,
    val income: Int,
    val expense: Int,
    val balance: Int,
    val chipBg: Int,
    val chipText: Int,
    val progressTrack: Int,
    val gridLine: Int,
    val donutColors: IntArray,
    val barColors: IntArray,
    val isDark: Boolean
) {
    fun surfaceFor(type: EzWidgetType): Int = cardSurface

    companion object {
        fun forTheme(theme: EzWidgetTheme): EzWidgetPalette {
            return when (theme) {
                EzWidgetTheme.LIGHT -> EzWidgetPalette(
                    theme = theme,
                    bgTop = Color.parseColor("#FFFFFF"),
                    bgBottom = Color.parseColor("#FFFFFF"),
                    cardSurface = Color.parseColor("#FFFFFF"),
                    subCardSurface = Color.parseColor("#F7F6F3"),
                    borderColor = Color.parseColor("#E5E5E5"),
                    borderStrokeDp = 1.0f,
                    textPrimary = Color.parseColor("#1F1F1F"),
                    textSecondary = Color.parseColor("#787774"),
                    primary = Color.parseColor("#0075DE"),
                    income = Color.parseColor("#0F7B6C"),
                    expense = Color.parseColor("#E03E3E"),
                    balance = Color.parseColor("#0075DE"),
                    chipBg = Color.parseColor("#F1F1EF"),
                    chipText = Color.parseColor("#37352F"),
                    progressTrack = Color.parseColor("#EAEAEA"),
                    gridLine = Color.parseColor("#ECECE9"),
                    donutColors = intArrayOf(
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0F7B6C"),
                        Color.parseColor("#E03E3E"),
                        Color.parseColor("#D9730D"),
                        Color.parseColor("#9B9A97")
                    ),
                    barColors = intArrayOf(
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0075DE"),
                        Color.parseColor("#0075DE")
                    ),
                    isDark = false
                )

                EzWidgetTheme.DARK -> EzWidgetPalette(
                    theme = theme,
                    bgTop = Color.parseColor("#191919"),
                    bgBottom = Color.parseColor("#191919"),
                    cardSurface = Color.parseColor("#191919"),
                    subCardSurface = Color.parseColor("#202020"),
                    borderColor = Color.parseColor("#2F2F2F"),
                    borderStrokeDp = 1.0f,
                    textPrimary = Color.parseColor("#FFFFFF"),
                    textSecondary = Color.parseColor("#9B9A97"),
                    primary = Color.parseColor("#2EAADC"),
                    income = Color.parseColor("#4EC9B0"),
                    expense = Color.parseColor("#FF6B6B"),
                    balance = Color.parseColor("#2EAADC"),
                    chipBg = Color.parseColor("#2B2B2B"),
                    chipText = Color.parseColor("#E6E6E5"),
                    progressTrack = Color.parseColor("#2F2F2F"),
                    gridLine = Color.parseColor("#292929"),
                    donutColors = intArrayOf(
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#4EC9B0"),
                        Color.parseColor("#FF6B6B"),
                        Color.parseColor("#FFA344"),
                        Color.parseColor("#9B9A97")
                    ),
                    barColors = intArrayOf(
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#2EAADC"),
                        Color.parseColor("#2EAADC")
                    ),
                    isDark = true
                )
            }
        }
    }
}

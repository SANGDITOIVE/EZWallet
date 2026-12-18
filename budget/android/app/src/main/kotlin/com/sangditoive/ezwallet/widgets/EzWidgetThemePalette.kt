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
    fun surfaceFor(type: EzWidgetType): Int {
        if (theme != EzWidgetTheme.MATERIAL) return cardSurface
        return when (type) {
            EzWidgetType.ADD_TRANSACTION,
            EzWidgetType.WEEKLY_SPENDING -> Color.parseColor("#FFF4C7") // Pastel yellow
            EzWidgetType.TRANSFER,
            EzWidgetType.SAVINGS_GOAL -> Color.parseColor("#DDF6E7") // Pastel mint
            EzWidgetType.TODAY_SPENDING,
            EzWidgetType.LOANS -> Color.parseColor("#EFE6FC") // Pastel lavender
            EzWidgetType.NET_WORTH,
            EzWidgetType.SHORTCUTS,
            EzWidgetType.DASHBOARD -> Color.parseColor("#E3EFFD") // Pastel blue
            EzWidgetType.BUDGET,
            EzWidgetType.CATEGORIES,
            EzWidgetType.SUBSCRIPTIONS -> Color.parseColor("#FFE8D6") // Pastel peach
            EzWidgetType.INCOME_EXPENSE,
            EzWidgetType.MONTHLY_TREND -> Color.parseColor("#FDF8EE") // Warm cream
        }
    }

    companion object {
        fun forTheme(theme: EzWidgetTheme): EzWidgetPalette {
            return when (theme) {
                EzWidgetTheme.MATERIAL -> EzWidgetPalette(
                    theme = theme,
                    bgTop = Color.parseColor("#FFF4C7"),
                    bgBottom = Color.parseColor("#FFF4C7"),
                    cardSurface = Color.parseColor("#E3EFFD"),
                    subCardSurface = Color.parseColor("#FFFFFF"),
                    borderColor = Color.parseColor("#1D2D44"),
                    borderStrokeDp = 2.0f,
                    textPrimary = Color.parseColor("#10233A"),
                    textSecondary = Color.parseColor("#3E5066"),
                    primary = Color.parseColor("#0073E6"),
                    income = Color.parseColor("#15803D"),
                    expense = Color.parseColor("#DC2626"),
                    balance = Color.parseColor("#0073E6"),
                    chipBg = Color.parseColor("#BFDBFE"),
                    chipText = Color.parseColor("#0F2D52"),
                    progressTrack = Color.parseColor("#DCE6F2"),
                    gridLine = Color.parseColor("#1A1D2D44"),
                    donutColors = intArrayOf(
                        Color.parseColor("#60A5FA"),
                        Color.parseColor("#34D399"),
                        Color.parseColor("#FBBF24"),
                        Color.parseColor("#A78BFA"),
                        Color.parseColor("#94A3B8")
                    ),
                    barColors = intArrayOf(
                        Color.parseColor("#FDBA74"),
                        Color.parseColor("#6EE7B7"),
                        Color.parseColor("#FCA5A5"),
                        Color.parseColor("#7DD3FC"),
                        Color.parseColor("#C4B5FD"),
                        Color.parseColor("#FCD34D"),
                        Color.parseColor("#67E8F9")
                    ),
                    isDark = false
                )

                EzWidgetTheme.GOLDEN -> EzWidgetPalette(
                    theme = theme,
                    bgTop = Color.parseColor("#FFFDF7"),
                    bgBottom = Color.parseColor("#F7E9C4"),
                    cardSurface = Color.parseColor("#FFFDF8"),
                    subCardSurface = Color.argb(225, 255, 249, 232),
                    borderColor = Color.parseColor("#D4AC4B"),
                    borderStrokeDp = 1.6f,
                    textPrimary = Color.parseColor("#1C1917"),
                    textSecondary = Color.parseColor("#6B5A38"),
                    primary = Color.parseColor("#C88A12"),
                    income = Color.parseColor("#15803D"),
                    expense = Color.parseColor("#0284C7"),
                    balance = Color.parseColor("#B45309"),
                    chipBg = Color.parseColor("#DDF6E7"),
                    chipText = Color.parseColor("#14532D"),
                    progressTrack = Color.parseColor("#EFE4C4"),
                    gridLine = Color.parseColor("#24B4892B"),
                    donutColors = intArrayOf(
                        Color.parseColor("#E5A93B"),
                        Color.parseColor("#16A34A"),
                        Color.parseColor("#0284C7"),
                        Color.parseColor("#F97316"),
                        Color.parseColor("#94A3B8")
                    ),
                    barColors = intArrayOf(
                        Color.parseColor("#F59E0B"),
                        Color.parseColor("#EAB308"),
                        Color.parseColor("#D97706"),
                        Color.parseColor("#FBBF24"),
                        Color.parseColor("#16A34A"),
                        Color.parseColor("#CA8A04"),
                        Color.parseColor("#F59E0B")
                    ),
                    isDark = false
                )

                EzWidgetTheme.RAINY -> EzWidgetPalette(
                    theme = theme,
                    bgTop = Color.parseColor("#ECF3F9"),
                    bgBottom = Color.parseColor("#D6E4F0"),
                    cardSurface = Color.parseColor("#EBF3FA"),
                    subCardSurface = Color.argb(215, 248, 252, 255),
                    borderColor = Color.parseColor("#FFFFFF"),
                    borderStrokeDp = 1.5f,
                    textPrimary = Color.parseColor("#162336"),
                    textSecondary = Color.parseColor("#4C6079"),
                    primary = Color.parseColor("#2563EB"),
                    income = Color.parseColor("#0D9488"),
                    expense = Color.parseColor("#E11D48"),
                    balance = Color.parseColor("#3B82F6"),
                    chipBg = Color.parseColor("#D5ECEF"),
                    chipText = Color.parseColor("#0F5B54"),
                    progressTrack = Color.parseColor("#D1DFEC"),
                    gridLine = Color.parseColor("#2664829E"),
                    donutColors = intArrayOf(
                        Color.parseColor("#2DD4BF"),
                        Color.parseColor("#60A5FA"),
                        Color.parseColor("#FCD34D"),
                        Color.parseColor("#93C5FD"),
                        Color.parseColor("#94A3B8")
                    ),
                    barColors = intArrayOf(
                        Color.parseColor("#60A5FA"),
                        Color.parseColor("#38BDF8"),
                        Color.parseColor("#2DD4BF"),
                        Color.parseColor("#818CF8"),
                        Color.parseColor("#FBBF24"),
                        Color.parseColor("#67E8F9"),
                        Color.parseColor("#60A5FA")
                    ),
                    isDark = false
                )

                EzWidgetTheme.NIGHT -> EzWidgetPalette(
                    theme = theme,
                    bgTop = Color.parseColor("#122442"),
                    bgBottom = Color.parseColor("#1B3258"),
                    cardSurface = Color.parseColor("#192E50"),
                    subCardSurface = Color.argb(180, 26, 48, 84),
                    borderColor = Color.parseColor("#3A5B8C"),
                    borderStrokeDp = 1.3f,
                    textPrimary = Color.parseColor("#F8FAFC"),
                    textSecondary = Color.parseColor("#A5BAD6"),
                    primary = Color.parseColor("#FBBF24"),
                    income = Color.parseColor("#2DD4BF"),
                    expense = Color.parseColor("#FB7185"),
                    balance = Color.parseColor("#38BDF8"),
                    chipBg = Color.parseColor("#1E4652"),
                    chipText = Color.parseColor("#5EEAD4"),
                    progressTrack = Color.parseColor("#294570"),
                    gridLine = Color.parseColor("#336089C6"),
                    donutColors = intArrayOf(
                        Color.parseColor("#FB7185"),
                        Color.parseColor("#FBBF24"),
                        Color.parseColor("#2DD4BF"),
                        Color.parseColor("#60A5FA"),
                        Color.parseColor("#94A3B8")
                    ),
                    barColors = intArrayOf(
                        Color.parseColor("#38BDF8"),
                        Color.parseColor("#FBBF24"),
                        Color.parseColor("#2DD4BF"),
                        Color.parseColor("#60A5FA"),
                        Color.parseColor("#F59E0B"),
                        Color.parseColor("#38BDF8"),
                        Color.parseColor("#FBBF24")
                    ),
                    isDark = true
                )
            }
        }
    }
}

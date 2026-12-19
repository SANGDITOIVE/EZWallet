import 'dart:ui';

import 'package:budget/colors.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';

/// Motion & physics tokens for Phase 1 & Phase 4 (60/120fps friendly).
class V2Motion {
  const V2Motion._();

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration standard = Duration(milliseconds: 220);
  static const Curve easeOut = Curves.easeOutCubic;

  static const SpringDescription cardSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 28.0,
  );

  static void lightHaptic() => HapticService.instance.play(Haptic.tap);
  static void mediumHaptic() => HapticService.instance.play(Haptic.press);
  static void selectionHaptic() => HapticService.instance.play(Haptic.select);
}

@immutable
class V2Colors extends ThemeExtension<V2Colors> {
  final Color surfaceBase;
  final Color surfaceElevated;
  final Color surfaceRail;
  final Color textPrimary;
  final Color textSecondary;
  final Color income;
  final Color expense;
  final Color transfer;
  final Color warning;
  final Color accent;
  final Color borderSubtle;
  final Color glassFill;
  final Color glassBorder;

  const V2Colors({
    required this.surfaceBase,
    required this.surfaceElevated,
    required this.surfaceRail,
    required this.textPrimary,
    required this.textSecondary,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.warning,
    required this.accent,
    required this.borderSubtle,
    required this.glassFill,
    required this.glassBorder,
  });

  static const V2Colors light = V2Colors(
    surfaceBase: NotionColors.paperWarmth,
    surfaceElevated: NotionColors.pureWhite,
    surfaceRail: NotionColors.paperRail,
    textPrimary: NotionColors.inkBlack,
    textSecondary: NotionColors.graphite,
    income: NotionColors.incomeGreen,
    expense: NotionColors.coral,
    transfer: NotionColors.signalBlue,
    warning: NotionColors.marigold,
    accent: NotionColors.notionBlue,
    borderSubtle: NotionColors.hairlineBorder,
    glassFill: NotionColors.pureWhite,
    glassBorder: NotionColors.hairlineBorder,
  );

  /// True AMOLED Dark (`#000000` base) with elevated slate surfaces and crisp contrast.
  static const V2Colors amoledDark = V2Colors(
    surfaceBase: Color(0xFF000000),
    surfaceElevated: Color(0xFF0D1117),
    surfaceRail: Color(0xFF07090D),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    income: Color(0xFF34D399),
    expense: Color(0xFFF87171),
    transfer: Color(0xFF60A5FA),
    warning: Color(0xFFFBBF24),
    accent: Color(0xFF3B82F6),
    borderSubtle: Color(0xFF1E293B),
    glassFill: Color(0xB30D1117),
    glassBorder: Color(0x4D334155),
  );

  @override
  V2Colors copyWith({
    Color? surfaceBase,
    Color? surfaceElevated,
    Color? surfaceRail,
    Color? textPrimary,
    Color? textSecondary,
    Color? income,
    Color? expense,
    Color? transfer,
    Color? warning,
    Color? accent,
    Color? borderSubtle,
    Color? glassFill,
    Color? glassBorder,
  }) {
    return V2Colors(
      surfaceBase: surfaceBase ?? this.surfaceBase,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceRail: surfaceRail ?? this.surfaceRail,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      transfer: transfer ?? this.transfer,
      warning: warning ?? this.warning,
      accent: accent ?? this.accent,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
    );
  }

  @override
  V2Colors lerp(ThemeExtension<V2Colors>? other, double t) {
    if (other is! V2Colors) return this;
    return V2Colors(
      surfaceBase: Color.lerp(surfaceBase, other.surfaceBase, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceRail: Color.lerp(surfaceRail, other.surfaceRail, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      transfer: Color.lerp(transfer, other.transfer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
    );
  }
}

extension V2ThemeContext on BuildContext {
  V2Colors get v2Colors {
    final explicit = Theme.of(this).extension<V2Colors>();
    if (explicit != null) return explicit;

    final theme = Theme.of(this);
    final tokens = theme.extension<AppThemeTokens>();
    if (tokens != null) {
      return V2Colors(
        surfaceBase: tokens.bgBase,
        surfaceElevated: tokens.surface,
        surfaceRail: tokens.surfaceAlt,
        textPrimary: tokens.textPrimary,
        textSecondary: tokens.textSecondary,
        income: tokens.income,
        expense: tokens.expense,
        transfer: tokens.accent,
        warning: NotionColors.marigold,
        accent: tokens.accent,
        borderSubtle: tokens.cardBorder,
        glassFill: tokens.surface,
        glassBorder: tokens.cardBorder,
      );
    }

    final cashew = theme.extension<AppColors>();
    if (cashew != null) {
      final colors = cashew.colors;
      final scheme = theme.colorScheme;
      final isDark = theme.brightness == Brightness.dark;
      final elevated = colors['lightDarkAccentHeavyLight'] ?? scheme.surface;
      final border = colors['dividerColor'] ?? scheme.outlineVariant;
      return V2Colors(
        surfaceBase: scheme.background,
        surfaceElevated: elevated,
        surfaceRail: colors['lightDarkAccent'] ?? scheme.surfaceVariant,
        textPrimary: colors['black'] ?? scheme.onSurface,
        textSecondary: scheme.onSurface.withOpacity(isDark ? 0.68 : 0.62),
        income: colors['incomeAmount'] ?? const Color(0xFF59A849),
        expense: colors['expenseAmount'] ?? const Color(0xFFCA5A5A),
        transfer: scheme.primary,
        warning: colors['warningOrange'] ?? const Color(0xFFCA995A),
        accent: scheme.primary,
        borderSubtle: border,
        glassFill: elevated,
        glassBorder: border,
      );
    }

    return theme.brightness == Brightness.dark
        ? V2Colors.amoledDark
        : V2Colors.light;
  }
}

class V2Theme {
  const V2Theme._();

  static const String fontFamily = 'Inter';

  /// Line height >= 1.38 prevents Vietnamese diacritic clipping (`ễ, ộ, ử, ỹ`)
  /// across both 1.0x and 1.2x text scale factors.
  static TextTheme buildTextTheme(V2Colors colors) {
    return TextTheme(
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 26,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: colors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.24,
        color: colors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        height: 1.48,
        fontWeight: FontWeight.w400,
        color: colors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.43,
        fontWeight: FontWeight.w400,
        color: colors.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w500,
        color: colors.textPrimary,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 1.33,
        letterSpacing: 0.12,
        fontWeight: FontWeight.w500,
        color: colors.textSecondary,
      ),
    );
  }

  static TextStyle tabularAmountStyle(
    BuildContext context, {
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
  }) {
    final c = context.v2Colors;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: 1.35,
      fontWeight: fontWeight,
      color: color ?? c.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData light() {
    const colors = V2Colors.light;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: colors.surfaceBase,
      colorScheme: ColorScheme.light(
        primary: colors.accent,
        onPrimary: Colors.white,
        surface: colors.surfaceElevated,
        onSurface: colors.textPrimary,
        error: colors.expense,
        outline: colors.borderSubtle,
      ),
      textTheme: buildTextTheme(colors),
      cardTheme: CardTheme(
        color: colors.surfaceElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
          side: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      extensions: const [colors],
    );
  }

  static ThemeData amoledDark() {
    const colors = V2Colors.amoledDark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: colors.surfaceBase,
      colorScheme: ColorScheme.dark(
        primary: colors.accent,
        onPrimary: Colors.white,
        surface: colors.surfaceElevated,
        onSurface: colors.textPrimary,
        error: colors.expense,
        outline: colors.borderSubtle,
      ),
      textTheme: buildTextTheme(colors),
      cardTheme: CardTheme(
        color: colors.surfaceElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
          side: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      extensions: const [colors],
    );
  }
}

/// Restrained glass surface: soft translucent layer, optional backdrop blur
/// automatically disabled when reduced motion is requested to keep 60/120fps.
class V2GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final bool enableBlur;

  const V2GlassContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(NotionMetrics.cardPadding),
    this.borderRadius =
        const BorderRadius.all(Radius.circular(NotionMetrics.radiusCard)),
    this.enableBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCashewRuntime = theme.extension<AppColors>() != null;
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final ProTokens? pro = context.maybePro;
    final effectiveRadius = isCashewRuntime
        ? const BorderRadius.all(Radius.circular(NotionMetrics.radiusCard))
        : borderRadius;
    if (pro != null) {
      return ProElevatedSurface(
        borderRadius: effectiveRadius,
        padding: padding,
        child: child,
      );
    }
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: !isCashewRuntime && enableBlur && !disableAnimations && isDark
            ? c.glassFill
            : c.surfaceElevated,
        borderRadius: effectiveRadius,
        border: Border.all(
          color: c.borderSubtle,
          width: 1,
        ),
        // Notion Style Reference: hairline borders only, zero shadows on content cards in light mode
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.24),
                  offset: const Offset(0, 4),
                  blurRadius: 16,
                ),
              ]
            : const [],
      ),
      child: child,
    );

    if (isCashewRuntime || !enableBlur || disableAnimations) {
      return box;
    }

    return ClipRRect(
      borderRadius: effectiveRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: box,
      ),
    );
  }
}

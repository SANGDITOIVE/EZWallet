// Path: lib/features/settings/components/settings_tokens.dart
import 'dart:ui';

import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_style_spec.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:flutter/material.dart';

/// Unified visual tokens for the entire Settings module.
/// Adapts seamlessly across Classic (all 5 themes + solid color), Pro OKX,
/// and Pro Pocket Glass (Dark & Light) without any `if (style == ...)` in pages.
@immutable
class SettingsVisualTokens {
  const SettingsVisualTokens({
    required this.isDark,
    required this.bgBase,
    required this.bgGradientBottom,
    required this.surface,
    required this.surfaceElevated,
    required this.surfacePressed,
    required this.borderSubtle,
    required this.borderHighlight,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentSoft,
    required this.primaryButtonBg,
    required this.primaryButtonFg,
    required this.secondaryButtonBg,
    required this.secondaryButtonFg,
    required this.secondaryButtonBorder,
    required this.healthy,
    required this.healthySoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.cardRadius,
    required this.smallRadius,
    required this.pillRadius,
    required this.useGlass,
    required this.glassBlurSigma,
    required this.glassFill,
    required this.iconChipCircular,
    required this.shadows,
    required this.hatchEnabled,
    required this.hatchColor,
    required this.progressGradient,
  });

  final bool isDark;
  final Color bgBase;
  final Color? bgGradientBottom;
  final Color surface;
  final Color surfaceElevated;
  final Color surfacePressed;
  final Color borderSubtle;
  final Color borderHighlight;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentSoft;
  final Color primaryButtonBg;
  final Color primaryButtonFg;
  final Color secondaryButtonBg;
  final Color secondaryButtonFg;
  final Color secondaryButtonBorder;
  final Color healthy;
  final Color healthySoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final double cardRadius;
  final double smallRadius;
  final double pillRadius;
  final bool useGlass;
  final double glassBlurSigma;
  final Color glassFill;
  final bool iconChipCircular;
  final List<BoxShadow> shadows;
  final bool hatchEnabled;
  final Color hatchColor;
  final LinearGradient progressGradient;

  static SettingsVisualTokens of(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    if (pro != null) {
      final ProStyleSpec spec = ProStyleSpec.forStyle(pro.style);
      final bool lightGlass =
          appStateSettings[ProSettingKeys.proLightGlass] == true;
      final bool glassActive = spec.glassEnabled && !lightGlass;
      final bool isPillPrimary =
          spec.buttonStyle == ProButtonStyle.pillMonochrome;

      return SettingsVisualTokens(
        isDark: pro.isDark,
        bgBase: pro.bgBase,
        bgGradientBottom: pro.bgGradientBottom,
        surface: pro.surface,
        surfaceElevated: pro.surfaceHigh,
        surfacePressed: pro.surfacePressed,
        borderSubtle: glassActive ? pro.glassBorder : pro.borderSubtle,
        borderHighlight: glassActive ? pro.glassHighlight : pro.borderGlow,
        divider: pro.borderSubtle,
        textPrimary: pro.textPrimary,
        textSecondary: pro.textSecondary,
        textTertiary: pro.textTertiary,
        accent: pro.accent,
        accentSoft: pro.accentSoft,
        primaryButtonBg: isPillPrimary ? pro.pillSelectedBg : pro.brandLime,
        primaryButtonFg: isPillPrimary
            ? pro.pillSelectedFg
            : (pro.brandLime.computeLuminance() > 0.45
                ? const Color(0xFF0A0B0D)
                : pro.textOnAccent),
        secondaryButtonBg: pro.surfaceHigh,
        secondaryButtonFg: pro.textPrimary,
        secondaryButtonBorder: pro.borderSubtle,
        healthy: pro.income,
        healthySoft: pro.incomeSoft,
        warning: pro.warning,
        warningSoft: pro.warningSoft,
        danger: pro.expense,
        dangerSoft: pro.expenseSoft,
        cardRadius: spec.cardRadius,
        smallRadius: spec.smallCardRadius,
        pillRadius: spec.pillRadius,
        useGlass: glassActive,
        glassBlurSigma: glassActive ? spec.glassBlurSigma : 0.0,
        glassFill: pro.glassFill,
        iconChipCircular: spec.iconChipShape == ProIconChipShape.circle,
        shadows: <BoxShadow>[pro.shadowAmbient, pro.shadowKey],
        hatchEnabled: spec.hatchEnabled,
        hatchColor: pro.hatchColor,
        progressGradient: pro.gradProgress,
      );
    }

    // Classic mode (all 5 background themes + solid color)
    final AppThemeTokens classic = context.appTokens;
    final ColorScheme scheme = theme.colorScheme;
    final Color accent = scheme.primary;

    return SettingsVisualTokens(
      isDark: isDark,
      bgBase: theme.scaffoldBackgroundColor,
      bgGradientBottom: null,
      surface: classic.surface,
      surfaceElevated: scheme.surfaceVariant.withOpacity(
        isDark ? 0.45 : 0.55,
      ),
      surfacePressed: accent.withOpacity(isDark ? 0.14 : 0.08),
      borderSubtle: classic.cardBorder,
      borderHighlight: classic.cardBorder,
      divider: classic.divider,
      textPrimary: classic.textPrimary,
      textSecondary: classic.textSecondary,
      textTertiary: classic.textSecondary.withOpacity(0.75),
      accent: accent,
      accentSoft: accent.withOpacity(isDark ? 0.20 : 0.12),
      primaryButtonBg: scheme.primary,
      primaryButtonFg: scheme.onPrimary,
      secondaryButtonBg: scheme.secondaryContainer.withOpacity(
        isDark ? 0.45 : 0.7,
      ),
      secondaryButtonFg: scheme.onSecondaryContainer,
      secondaryButtonBorder: classic.cardBorder,
      healthy: classic.income,
      healthySoft: classic.income.withOpacity(isDark ? 0.18 : 0.12),
      warning: const Color(0xFFD97706),
      warningSoft: const Color(0xFFD97706).withOpacity(isDark ? 0.20 : 0.12),
      danger: scheme.error,
      dangerSoft: scheme.error.withOpacity(isDark ? 0.20 : 0.12),
      cardRadius: 16.0,
      smallRadius: 12.0,
      pillRadius: 999.0,
      useGlass: false,
      glassBlurSigma: 0.0,
      glassFill: Colors.transparent,
      iconChipCircular: false,
      shadows: const <BoxShadow>[],
      hatchEnabled: false,
      hatchColor: Colors.transparent,
      progressGradient: LinearGradient(
        colors: <Color>[accent, classic.income],
      ),
    );
  }

  /// Wraps [child] in a token-aware card surface (optionally blurred glass when
  /// [allowGlass] is true and the active style enables glass).
  Widget buildCardSurface({
    required Widget child,
    EdgeInsetsGeometry? padding,
    double? radius,
    bool allowGlass = false,
    Color? borderColorOverride,
    Color? backgroundOverride,
  }) {
    final double r = radius ?? cardRadius;
    final BorderRadius br = BorderRadius.circular(r);
    final bool applyGlass = allowGlass && useGlass && glassBlurSigma > 0;

    final Widget decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundOverride ?? (applyGlass ? glassFill : surface),
        borderRadius: br,
        border: Border.all(
          color: borderColorOverride ?? borderSubtle,
          width: 1.0,
        ),
        boxShadow: shadows.isEmpty ? null : shadows,
      ),
      child: child,
    );

    if (!applyGlass) return decorated;

    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: glassBlurSigma,
          sigmaY: glassBlurSigma,
        ),
        child: decorated,
      ),
    );
  }
}

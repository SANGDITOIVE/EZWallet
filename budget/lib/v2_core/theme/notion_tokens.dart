import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

/// Notion Mobile Style Reference Tokens ("warm paper notebook under afternoon sun").
/// Adapted for mobile viewports:
/// - Canvas: `#F6F5F4` (Paper Warmth)
/// - Card surface: `#FFFFFF` (Pure White) with 1px `rgba(0,0,0,0.08)` hairline border, zero shadows
/// - Primary CTA: `#0075DE` (Notion Blue)
/// - Accent hues (Marigold, Coral, Sky, Midnight, Mocha, etc.) reserved for highlighted cards & pill tags (`9999px`)
/// Mobile-adapted Notion spacing, radii, and touch targets.
class NotionMetrics {
  const NotionMetrics._();

  // Spacing
  static const double screenPadding = 16.0;
  static const double cardGap = 12.0;
  static const double cardPadding = 16.0;
  static const double elementGap = 8.0;

  // Radii
  static const double radiusSmall = 4.0;
  static const double radiusButton = 8.0;
  static const double radiusCard = 12.0;
  static const double radiusPill = 9999.0;

  // Touch targets
  static const double minTapTarget = 44.0;
  static const double preferredTapTarget = 48.0;

  // Motion (200ms ease)
  static const Duration motionFast = Duration(milliseconds: 200);
}

/// Mobile-adapted Notion typography scale (Inter / NotionInter substitute).
/// Main title: 24–28px, Section: 18–20px, Body: 14–16px, Caption: 12px.
class NotionTypography {
  const NotionTypography._();

  static const String fontFamily = 'Inter';

  static TextStyle pageTitle({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.6,
        color: color ?? ProTokens.light.textPrimary,
      );

  static TextStyle sectionTitle({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.24,
        color: color ?? ProTokens.light.textPrimary,
      );

  static TextStyle cardTitle({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.33,
        letterSpacing: -0.18,
        color: color ?? ProTokens.light.textPrimary,
      );

  static TextStyle body({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: color ?? ProTokens.light.textSecondary,
      );

  static TextStyle bodySm({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.43,
        color: color ?? ProTokens.light.textSecondary,
      );

  static TextStyle button({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: color ?? ProTokens.light.surface,
      );

  static TextStyle caption({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.33,
        letterSpacing: 0.12,
        color: color ?? ProTokens.light.textTertiary,
      );
}

/// Reusable Notion surface decoration helpers (flat fill, 1px hairline border, no shadows).
class NotionSurface {
  const NotionSurface._();

  static BoxDecoration cardDecoration(
    BuildContext context, {
    Color? color,
    Color? borderColor,
    double borderRadius = NotionMetrics.radiusCard,
    double borderWidth = 1.0,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: color ??
          (isDark ? const Color(0xFF161616) : ProTokens.light.surface),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: borderColor ??
            (isDark
                ? Colors.white.withOpacity(0.10)
                : ProTokens.light.borderSubtle),
        width: borderWidth,
      ),
    );
  }

  static BoxDecoration pillDecoration({
    required Color backgroundColor,
    Color? borderColor,
  }) {
    return BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(NotionMetrics.radiusPill),
      border: borderColor != null
          ? Border.all(color: borderColor, width: 1.0)
          : null,
    );
  }
}

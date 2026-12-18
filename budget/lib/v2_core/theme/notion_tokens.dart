import 'package:flutter/material.dart';

/// Notion Mobile Style Reference Tokens ("warm paper notebook under afternoon sun").
/// Adapted for mobile viewports:
/// - Canvas: `#F6F5F4` (Paper Warmth)
/// - Card surface: `#FFFFFF` (Pure White) with 1px `rgba(0,0,0,0.08)` hairline border, zero shadows
/// - Primary CTA: `#0075DE` (Notion Blue)
/// - Accent hues (Marigold, Coral, Sky, Midnight, Mocha, etc.) reserved for highlighted cards & pill tags (`9999px`)
class NotionColors {
  const NotionColors._();

  // Core neutrals & surfaces
  static const Color notionBlue = Color(0xFF0075DE);
  static const Color paperWarmth = Color(0xFFF6F5F4);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color inkBlack = Color(0xFF000000);
  static const Color charcoal = Color(0xFF111111);
  static const Color stone = Color(0xFF757575);
  static const Color graphite = Color(0xFF615D59);
  static const Color slate = Color(0xFF696969);

  // Subtle borders & warm neutral containers
  static const Color hairlineBorder = Color(0x14000000); // rgba(0, 0, 0, 0.08)
  static const Color paperRail = Color(0xFFEFEDEA);
  static const Color paperPressed = Color(0xFFE8E6E3);

  // Ghost CTA / soft wash
  static const Color skyTint = Color(0xFFE6F3FE);
  static const Color peachHighlight = Color(0xFFF6D5B8);

  // Rotating accent hues (accent feature cards & pill tags)
  static const Color marigold = Color(0xFFFFB110);
  static const Color coral = Color(0xFFF64932);
  static const Color saffron = Color(0xFFE89D01);
  static const Color vermillion = Color(0xFFE32D14);
  static const Color mocha = Color(0xFFB18164);
  static const Color signalBlue = Color(0xFF097FE8);
  static const Color skyWash = Color(0xFF62AEF0);
  static const Color midnightInk = Color(0xFF02093A);

  // Editorial semantic income green harmonizing with warm paper
  static const Color incomeGreen = Color(0xFF1A7F37);

  static const List<Color> rotatingAccents = [
    marigold,
    coral,
    skyWash,
    signalBlue,
    mocha,
    saffron,
  ];
}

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

  static TextStyle pageTitle({Color color = NotionColors.inkBlack}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.6,
        color: color,
      );

  static TextStyle sectionTitle({Color color = NotionColors.inkBlack}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.24,
        color: color,
      );

  static TextStyle cardTitle({Color color = NotionColors.inkBlack}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.33,
        letterSpacing: -0.18,
        color: color,
      );

  static TextStyle body({Color color = NotionColors.graphite}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: color,
      );

  static TextStyle bodySm({Color color = NotionColors.graphite}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.43,
        color: color,
      );

  static TextStyle button({Color color = NotionColors.pureWhite}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: color,
      );

  static TextStyle caption({Color color = NotionColors.stone}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.33,
        letterSpacing: 0.12,
        color: color,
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
          (isDark ? const Color(0xFF161616) : NotionColors.pureWhite),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: borderColor ??
            (isDark
                ? Colors.white.withOpacity(0.10)
                : NotionColors.hairlineBorder),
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

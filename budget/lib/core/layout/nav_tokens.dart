// Path: lib/core/layout/nav_tokens.dart
import 'package:flutter/material.dart';

/// Geometric, spacing, typography density, and motion tokens for the adaptive
/// tablet Floating Menu Bar + `ContentPane` + `PageHeader` system.
///
/// All values follow the 4/8dp grid. Colors MUST come from `ProTokens` /
/// `Theme.of(context).colorScheme` — never hard-coded here.
abstract final class NavTokens {
  // Tablet vertical floating pill
  static const double verticalPillWidth = 68.0;
  static const double verticalPillCornerRadius = 24.0;
  static const double verticalPillVerticalPadding = 8.0;
  static const double verticalPillHorizontalPadding = 4.0;
  static const double verticalItemHeight = 60.0;
  static const double verticalItemMinTouchTarget = 48.0;
  static const double verticalIconSize = 24.0;
  static const double verticalLabelFontSize = 11.0;
  static const double verticalLabelSpacing = 4.0;

  // Detached '+' ActionOrb on tablet
  static const double actionOrbDiameter = 68.0;
  static const double actionOrbGapToPill = 12.0;
  static const double actionOrbIconSize = 30.0;

  // Edge margins & content gutter on tablet
  static const double navEdgeMargin = 16.0;
  static const double contentGutterGap = 16.0;

  /// Left inset reserved by content so scrolling content never slides beneath
  /// the floating left nav pill + action orb.
  static const double tabletContentLeftGutter =
      navEdgeMargin + verticalPillWidth + contentGutterGap; // 100.0

  // Morph / indicator animation timings
  static const Duration morphDuration = Duration(milliseconds: 280);
  static const Curve morphCurve = Curves.easeOutCubic;
  static const Duration indicatorDuration = Duration(milliseconds: 260);
  static const Curve indicatorCurve = Curves.easeOutCubic;

  // Indicator geometry (tablet vertical pill)
  static const double verticalIndicatorBarWidth = 3.0;
  static const double verticalIndicatorBarHeight = 24.0;
  static const double verticalIndicatorInset = 4.0;
  static const double verticalIndicatorRadius = 16.0;

  // Speed-dial popover (tablet, expands right toward content)
  static const double speedDialOffsetFromOrb = 12.0;
  static const double speedDialWidth = 224.0;
  static const double speedDialRadius = 20.0;

  // ContentPane max widths (excluding the left nav gutter)
  static const double formMaxWidth = 720.0;
  static const double listMaxWidth = 840.0;
  static const double dashboardMaxWidth = 1200.0;

  // Shared horizontal padding inside ContentPane
  static const double paneHorizontalPaddingMedium = 20.0;
  static const double paneHorizontalPaddingExpanded = 24.0;

  // Unified PageHeader metrics (tablet)
  static const double pageHeaderHeight = 64.0;
  static const double pageHeaderTitleSizeMedium = 24.0;
  static const double pageHeaderTitleSizeExpanded = 26.0;

  // Tablet subtle typography / spacing scale factors (phone stays 1.0)
  static const double tabletCardPadding = 16.0;
  static const double tabletSectionGap = 20.0;
  static const double tabletGridGap = 16.0;

  // Heatmap cell constraints (prevents T11 stretching on wide screens)
  static const double heatmapMinDaySize = 18.0;
  static const double heatmapMaxDaySize = 24.0;
  static const double heatmapDayPadding = 2.0;
}

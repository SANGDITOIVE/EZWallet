// Path: lib/widgets/navigationSidebar.dart
//
// The legacy fixed tablet sidebar (`NavigationSidebar`, `SidebarClock`,
// `SyncButton`, `EditDataButtons`) has been removed and replaced by
// `AdaptiveNavShell` (`lib/widgets/adaptive_nav/tablet_floating_nav_shell.dart`).
//
// Shared layout helper functions remain here so existing callers keep
// importing them without churn.
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:flutter/material.dart';

/// Returns the reserved left content gutter on tablet windows (`>= 600dp`),
/// or `0` on compact/phone windows (mobile layout stays 100% untouched).
double getWidthNavigationSidebar(BuildContext context) {
  if (!isTabletWindowOf(context)) return 0;
  return NavTokens.tabletContentLeftGutter;
}

double getHeightNavigationSidebar(context) {
  if (getIsFullScreen(context)) {
    // No bottom navbar on tablet / full screen.
    return 0;
  }
  if (getPlatform() == PlatformOS.isIOS) {
    return 70 + MediaQuery.viewPaddingOf(context).bottom;
  }
  return 80 + MediaQuery.viewPaddingOf(context).bottom;
}

double getBottomInsetOfFAB(context) {
  if (MediaQuery.viewPaddingOf(context).bottom <= 15) {
    return 15;
  }
  return MediaQuery.viewPaddingOf(context).bottom;
}

bool enableDoubleColumn(context) {
  return MediaQuery.sizeOf(context).width >=
      WindowBreakpoints.doubleColumnMinWidth;
}

DateTime? getTimeLastSynced() {
  try {
    if (appStateSettings["lastSynced"] == null) return null;
    return DateTime.tryParse(appStateSettings["lastSynced"]);
  } catch (_) {
    return null;
  }
}

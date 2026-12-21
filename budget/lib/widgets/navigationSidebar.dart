// Path: lib/widgets/navigationSidebar.dart
//
// The legacy fixed tablet sidebar (`NavigationSidebar`, `SidebarClock`,
// `SyncButton`, `EditDataButtons`) has been removed and replaced by
// `AdaptiveNavShell` (`lib/widgets/adaptive_nav/tablet_floating_nav_shell.dart`).
//
// Shared layout helper functions remain here so existing callers keep
// importing them without churn.
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:flutter/material.dart';

/// Returns the reserved left content gutter on tablet windows.
///
/// With the Tablet "Dock" redesign, both Bubble and Rail modes float over an
/// edge-to-edge continuous background (fixes E4/E9 — zero blank white gutter).
/// Phone (`< 600dp`) always returns `0`.
double getWidthNavigationSidebar(BuildContext context) {
  return 0;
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

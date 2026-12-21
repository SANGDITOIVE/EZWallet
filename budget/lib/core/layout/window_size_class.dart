// Path: lib/core/layout/window_size_class.dart
import 'package:flutter/widgets.dart';

/// Material-style window width breakpoints derived from real window size
/// (`MediaQuery.sizeOf(context).width`), never device type.
enum WindowSizeClass {
  /// `< 600dp` — phone portrait / narrow split screen. Phone UI stays unchanged.
  compact,

  /// `600dp .. 839dp` — small tablet portrait / medium foldable.
  medium,

  /// `>= 840dp` — tablet landscape / large foldable / desktop window.
  expanded,
}

/// Breakpoint constants (single source of truth).
abstract final class WindowBreakpoints {
  static const double mediumMinWidth = 600.0;
  static const double expandedMinWidth = 840.0;
  static const double doubleColumnMinWidth = 1020.0;
}

/// Pure classifier mapping a logical window width (dp) to [WindowSizeClass].
WindowSizeClass windowSizeClassForWidth(double width) {
  if (width >= WindowBreakpoints.expandedMinWidth) {
    return WindowSizeClass.expanded;
  }
  if (width >= WindowBreakpoints.mediumMinWidth) {
    return WindowSizeClass.medium;
  }
  return WindowSizeClass.compact;
}

/// Reads the current [WindowSizeClass] from [MediaQuery.sizeOf].
WindowSizeClass windowSizeClassOf(BuildContext context) {
  return windowSizeClassForWidth(MediaQuery.sizeOf(context).width);
}

/// True only for medium/expanded windows (`>= 600dp`). Compact/phone windows
/// strictly return `false` so phone UI and behavior are never altered.
bool isTabletWindowWidth(double width) {
  return width >= WindowBreakpoints.mediumMinWidth;
}

bool isTabletWindowOf(BuildContext context) {
  return isTabletWindowWidth(MediaQuery.sizeOf(context).width);
}

/// Convenience extension on [BuildContext].
extension WindowSizeClassContext on BuildContext {
  WindowSizeClass get windowSizeClass => windowSizeClassOf(this);
  bool get isTabletWindow => isTabletWindowOf(this);
}

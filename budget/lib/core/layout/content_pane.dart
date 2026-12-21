// Path: lib/core/layout/content_pane.dart
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:flutter/widgets.dart';

/// Constrains page content width consistently on tablet windows (`>= 600dp`),
/// centered within the remaining space after the floating left nav gutter.
///
/// On compact/phone windows (`< 600dp`), returns [child] untouched so phone
/// layouts never shift by even a single pixel.
class ContentPane extends StatelessWidget {
  const ContentPane({
    super.key,
    required this.child,
    this.maxWidth = NavTokens.listMaxWidth,
    this.horizontalPadding,
    this.alignment = Alignment.topCenter,
  });

  /// Preset for single-column forms & settings pages (`<= 720dp`).
  const ContentPane.form({
    super.key,
    required this.child,
    this.horizontalPadding,
    this.alignment = Alignment.topCenter,
  }) : maxWidth = NavTokens.formMaxWidth;

  /// Preset for list / hub / analytics detail pages (`<= 840dp`).
  const ContentPane.list({
    super.key,
    required this.child,
    this.horizontalPadding,
    this.alignment = Alignment.topCenter,
  }) : maxWidth = NavTokens.listMaxWidth;

  /// Preset for dashboard pages like Home / All Spending (`<= 1200dp`).
  const ContentPane.dashboard({
    super.key,
    required this.child,
    this.horizontalPadding,
    this.alignment = Alignment.topCenter,
  }) : maxWidth = NavTokens.dashboardMaxWidth;

  final Widget child;
  final double maxWidth;
  final double? horizontalPadding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final WindowSizeClass sizeClass = context.windowSizeClass;
    if (sizeClass == WindowSizeClass.compact) {
      return child;
    }

    final double padH = horizontalPadding ??
        (sizeClass == WindowSizeClass.expanded
            ? NavTokens.paneHorizontalPaddingExpanded
            : NavTokens.paneHorizontalPaddingMedium);

    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth + padH * 2),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: padH),
          child: child,
        ),
      ),
    );
  }
}

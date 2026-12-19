import 'dart:ui';

import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:flutter/material.dart';

/// Frosted, high-opacity (`0.92`) backdrop layer for screen headers.
/// Uses [ClipRect] + [BackdropFilter] (blur 16) so scrolled list items never
/// bleed through the status bar or header title, with a crisp 1px divider
/// when the list is scrolled.
class AppFrostedHeaderSurface extends StatelessWidget {
  final bool isScrolled;
  final Widget? child;
  final double blurSigma;
  final bool showBottomBorder;

  const AppFrostedHeaderSurface({
    super.key,
    required this.isScrolled,
    this.child,
    this.blurSigma = 16.0,
    this.showBottomBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: tokens.headerSurface,
            border: Border(
              bottom: BorderSide(
                color: (showBottomBorder && isScrolled)
                    ? tokens.divider
                    : Colors.transparent,
                width: 1.0,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

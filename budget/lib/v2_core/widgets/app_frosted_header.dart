import 'dart:ui';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:flutter/material.dart';

/// Frosted, high-opacity (`0.92`) backdrop layer for screen headers.
/// In Pro Mode when unscrolled, remains transparent so ambient header
/// artwork blends seamlessly behind the status bar without a hard seam.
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
    final ProTokens? pro = context.maybePro;
    final bool seamlessProTop = pro != null && !isScrolled;
    final Widget surface = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: seamlessProTop ? Colors.transparent : tokens.headerSurface,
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
    );
    if (seamlessProTop) return surface;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: surface,
      ),
    );
  }
}

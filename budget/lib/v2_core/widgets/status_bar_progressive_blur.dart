import 'dart:ui' show ImageFilter;

import 'package:budget/colors.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:flutter/material.dart';

/// Progressive status-bar blur & soft top-to-bottom fade overlay.
///
/// Prevents scrolled content and full-bleed header orbs from clipping abruptly
/// at the Android/iOS status bar boundary by feathering smoothly from the top
/// edge outward into transparent space.
class StatusBarProgressiveBlur extends StatelessWidget {
  const StatusBarProgressiveBlur({
    super.key,
    this.extraHeight = 24.0,
    this.baseColorOverride,
  });

  /// Additional feather height below the system status bar.
  final double extraHeight;

  /// Optional tint override; defaults to the active Pro / theme base color.
  final Color? baseColorOverride;

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    if (topInset <= 0) return const SizedBox.shrink();

    final ProTokens? pro = context.maybePro;
    final AppThemeTokens tokens = context.appTokens;
    final Color baseColor = baseColorOverride ?? pro?.bgBase ?? tokens.bgBase;
    final bool enableBlur = allowProBackdropBlur();
    final double totalHeight = topInset + extraHeight;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: totalHeight,
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (enableBlur) ...[
              // Upper status-bar zone: stronger blur
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset * 0.72,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              // Transition zone: lighter blur feathering outward
              Positioned(
                top: topInset * 0.72,
                left: 0,
                right: 0,
                height: topInset * 0.28 + extraHeight * 0.45,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 4.0, sigmaY: 4.0),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ],
            // Smooth multi-stop gradient scrim that feathers from opaque-ish
            // at the very top edge down to 0% alpha with zero hard seam.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0.0, 0.42, 0.74, 1.0],
                  colors: <Color>[
                    baseColor.withOpacity(enableBlur ? 0.82 : 0.94),
                    baseColor.withOpacity(enableBlur ? 0.54 : 0.72),
                    baseColor.withOpacity(enableBlur ? 0.16 : 0.24),
                    baseColor.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

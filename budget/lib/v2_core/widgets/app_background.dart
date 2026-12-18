import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:flutter/material.dart';

/// Single root ambient background widget placed at the bottom of the root Stack.
/// Receives [AppThemeTokens] from `Theme.of(context)` so theme switches
/// animate smoothly over 300ms with zero flicker and 60fps compositor caching.
class AppBackground extends StatelessWidget {
  final AppThemeTokens? tokensOverride;
  final bool includeGrain;

  const AppBackground({
    super.key,
    this.tokensOverride,
    this.includeGrain = false,
  });

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = tokensOverride ?? context.appTokens;

    return RepaintBoundary(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _AppBackgroundPainter(tokens: tokens),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// Compact preview of [AppBackground] for Settings gallery cards.
class AppBackgroundPreview extends StatelessWidget {
  final AppThemeTokens tokens;
  final BorderRadius borderRadius;
  final Widget? child;

  const AppBackgroundPreview({
    super.key,
    required this.tokens,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppBackground(
            tokensOverride: tokens,
            includeGrain: false,
          ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

class _AppBackgroundPainter extends CustomPainter {
  final AppThemeTokens tokens;

  _AppBackgroundPainter({required this.tokens});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1. Subtle 2-3 stop linear gradient (or solid bgBase if single/identical stops)
    final stops = tokens.bgGradientStops;
    if (stops.length >= 2) {
      final stopPositions = stops.length == 2
          ? const [0.0, 1.0]
          : List<double>.generate(
              stops.length,
              (i) => i / (stops.length - 1),
            );
      final paint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.15, 0),
          Offset(size.width * 0.85, size.height),
          stops,
          stopPositions,
        );
      canvas.drawRect(rect, paint);
    } else {
      canvas.drawRect(rect, Paint()..color = tokens.bgBase);
    }

    // 2. Large soft ambient blobs (top-right and bottom-left)
    final blobs = tokens.blobColors;
    if (blobs.isNotEmpty) {
      final double shortest = math.min(size.width, size.height);
      final double topRadius = math.max(150.0, shortest * 0.52);
      final Offset topCenter = Offset(size.width * 0.88, size.height * 0.10);
      _drawSoftBlob(canvas, topCenter, topRadius, blobs[0]);

      if (blobs.length >= 2) {
        final double bottomRadius = math.max(140.0, shortest * 0.48);
        final Offset bottomCenter =
            Offset(size.width * 0.12, size.height * 0.84);
        _drawSoftBlob(canvas, bottomCenter, bottomRadius, blobs[1]);
      }

      if (blobs.length >= 3) {
        final double midRadius = math.max(130.0, shortest * 0.40);
        final Offset midCenter = Offset(size.width * 0.78, size.height * 0.56);
        _drawSoftBlob(canvas, midCenter, midRadius, blobs[2]);
      }
    }
  }

  void _drawSoftBlob(Canvas canvas, Offset center, double radius, Color color) {
    if (color.opacity <= 0.002) return;
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        center,
        radius,
        [
          color,
          color.withOpacity(color.opacity * 0.58),
          color.withOpacity(color.opacity * 0.18),
          color.withOpacity(0.0),
        ],
        const [0.0, 0.38, 0.72, 1.0],
      );
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _AppBackgroundPainter oldDelegate) {
    return oldDelegate.tokens != tokens;
  }
}

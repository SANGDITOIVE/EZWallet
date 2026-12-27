import 'dart:math' as math;

import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_state_machine.dart';
import 'package:flutter/material.dart';

/// Paints subtle grounding shadow, tiny dust puffs on landings/pushes,
/// and a soft radial shimmer pulse when the greeting teleports back.
class GingerCatEffectsPainter extends CustomPainter {
  const GingerCatEffectsPainter({
    required this.snapshot,
    required this.baselineY,
    required this.catBodyWidth,
    required this.textCenterX,
    required this.textCenterY,
    required this.isDark,
    required this.shimmerColor,
  });

  final GingerCatFrameSnapshot snapshot;
  final double baselineY;
  final double catBodyWidth;
  final double textCenterX;
  final double textCenterY;
  final bool isDark;
  final Color shimmerColor;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Soft grounding shadow under cat paws
    if (snapshot.catVisible && !snapshot.clipBelowBaseline) {
      final double elevation = math.max(0.0, -snapshot.catGroundOffsetY);
      final double factor = (1.0 - elevation / 100.0).clamp(0.18, 1.0);
      final double rx = (catBodyWidth * 0.34) * factor;
      final double ry = 4.6 * factor;
      final double shadowAlpha = (isDark ? 0.42 : 0.16) * factor * snapshot.catOpacity;
      final Paint shadowPaint = Paint()
        ..color = Colors.black.withOpacity(shadowAlpha.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(snapshot.catCenterX, baselineY - 0.5),
          width: rx * 2.0,
          height: ry * 2.0,
        ),
        shadowPaint,
      );
    }

    // 2. Soft tiny dust puffs on landing / push / hat bounce
    if (snapshot.dustPuffs.isNotEmpty) {
      final Color baseDust = isDark ? Colors.white : const Color(0xFF7B6C5A);
      for (final puff in snapshot.dustPuffs) {
        final Paint p = Paint()
          ..color = baseDust.withOpacity(puff.opacity.clamp(0.0, 1.0));
        canvas.drawCircle(Offset(puff.x, puff.y), puff.radius, p);
      }
    }

    // 3. Soft teleport shimmer ring pulse behind greeting center
    if (snapshot.teleportShimmerProgress > 0.0 &&
        snapshot.teleportShimmerProgress < 1.0) {
      final double p = snapshot.teleportShimmerProgress;
      final double eased = 1.0 - math.pow(1.0 - p, 2.0).toDouble();
      final double radius = 16.0 + eased * 54.0;
      final double alpha = (1.0 - p) * (isDark ? 0.36 : 0.28);
      final Paint ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * (1.0 - p * 0.65)
        ..color = shimmerColor.withOpacity(alpha.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(textCenterX, textCenterY), radius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant GingerCatEffectsPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.baselineY != baselineY ||
        oldDelegate.catBodyWidth != catBodyWidth ||
        oldDelegate.isDark != isDark ||
        oldDelegate.shimmerColor != shimmerColor;
  }
}

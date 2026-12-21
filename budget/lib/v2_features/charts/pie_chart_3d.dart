import 'dart:math';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

class Pie3DSlice {
  final String id;
  final String label;
  final double value;
  final Color color;

  const Pie3DSlice({
    required this.id,
    required this.label,
    required this.value,
    required this.color,
  });
}

/// Interactive 3D extruded pie chart rendered with perspective tilt,
/// 3D side-wall depth shading, specular top-face lighting, and tap-to-explode hit-testing.
class Interactive3DPieChart extends StatefulWidget {
  final List<Pie3DSlice> slices;
  final int? selectedIndex;
  final ValueChanged<int?>? onSelectSlice;
  final double depth;
  final double tilt;

  const Interactive3DPieChart({
    super.key,
    required this.slices,
    this.selectedIndex,
    this.onSelectSlice,
    this.depth = 18.0,
    this.tilt = 0.60,
  });

  @override
  State<Interactive3DPieChart> createState() => _Interactive3DPieChartState();
}

class _Interactive3DPieChartState extends State<Interactive3DPieChart> {
  void _handleTap(Offset localPosition, Size size) {
    if (widget.slices.isEmpty || widget.onSelectSlice == null) return;
    final total = widget.slices.fold<double>(0, (acc, s) => acc + s.value.abs());
    if (total <= 0) return;

    final double radiusX = (size.width / 2) - 10;
    final double radiusY = radiusX * widget.tilt;
    final Offset center = Offset(size.width / 2, (size.height - widget.depth) / 2);

    final double dx = (localPosition.dx - center.dx) / radiusX;
    final double dy = (localPosition.dy - center.dy) / radiusY;
    final double dist = sqrt(dx * dx + dy * dy);
    if (dist > 1.25) {
      widget.onSelectSlice!(null);
      return;
    }

    double angle = atan2(dy, dx);
    // Normalize to [-pi/2, 3*pi/2) starting from top (-pi/2)
    if (angle < -pi / 2) {
      angle += 2 * pi;
    }

    double currentStart = -pi / 2;
    for (int i = 0; i < widget.slices.length; i++) {
      final sweep = (widget.slices[i].value.abs() / total) * 2 * pi;
      if (angle >= currentStart && angle <= currentStart + sweep) {
        if (widget.selectedIndex == i) {
          widget.onSelectSlice!(null);
        } else {
          widget.onSelectSlice!(i);
        }
        return;
      }
      currentStart += sweep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 180.0;
          final height =
              constraints.maxHeight.isFinite ? constraints.maxHeight : 140.0;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) =>
                _handleTap(details.localPosition, Size(width, height)),
            child: CustomPaint(
              size: Size(width, height),
              painter: _Pie3DPainter(
                slices: widget.slices,
                selectedIndex: widget.selectedIndex,
                depth: widget.depth,
                tilt: widget.tilt,
                isDark: Theme.of(context).brightness == Brightness.dark,
                isPro: pro != null,
                groundShadowColor: pro?.shadowKey.color,
                selectedSeamColor: pro != null
                    ? (pro.isDark ? pro.brandLime : pro.textPrimary)
                    : null,
                seamColorOverride: pro != null
                    ? (pro.isDark ? pro.bgBase : pro.borderSubtle)
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SliceArc {
  final int index;
  final double startAngle;
  final double sweepAngle;
  final Color color;

  _SliceArc({
    required this.index,
    required this.startAngle,
    required this.sweepAngle,
    required this.color,
  });

  double get midAngle => startAngle + sweepAngle / 2;
}

class _Pie3DPainter extends CustomPainter {
  final List<Pie3DSlice> slices;
  final int? selectedIndex;
  final double depth;
  final double tilt;
  final bool isDark;
  final bool isPro;
  final Color? groundShadowColor;
  final Color? selectedSeamColor;
  final Color? seamColorOverride;

  _Pie3DPainter({
    required this.slices,
    required this.selectedIndex,
    required this.depth,
    required this.tilt,
    required this.isDark,
    this.isPro = false,
    this.groundShadowColor,
    this.selectedSeamColor,
    this.seamColorOverride,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (acc, s) => acc + s.value.abs());
    if (slices.isEmpty || total <= 0) {
      final center = Offset(size.width / 2, size.height / 2);
      final rx = max(24.0, (min(size.width, size.height) / 2) - 10);
      final ry = rx * tilt;
      final paint = Paint()
        ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.08);
      canvas.drawOval(
        Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
        paint,
      );
      return;
    }

    final double rx = max(28.0, min((size.width / 2) - 10, (size.height - depth) / (2 * tilt) - 6));
    final double ry = rx * tilt;
    final Offset baseCenter =
        Offset(size.width / 2, (size.height - depth) / 2 + 2);

    // Build slice arcs
    final List<_SliceArc> arcs = [];
    double start = -pi / 2;
    for (int i = 0; i < slices.length; i++) {
      final sweep = (slices[i].value.abs() / total) * 2 * pi;
      if (sweep > 0.001) {
        arcs.add(_SliceArc(
          index: i,
          startAngle: start,
          sweepAngle: sweep,
          color: slices[i].color,
        ));
      }
      start += sweep;
    }

    // Draw soft ambient shadow under the 3D disc
    final shadowPaint = Paint()
      ..color = isPro && groundShadowColor != null
          ? groundShadowColor!.withOpacity(isDark ? 0.55 : 0.20)
          : Colors.black.withOpacity(isDark ? 0.42 : 0.18)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, isPro ? 14 : 10);
    canvas.drawOval(
      Rect.fromCenter(
        center: baseCenter.translate(isPro ? 1.5 : 0, depth + 4),
        width: rx * 2,
        height: ry * 2,
      ),
      shadowPaint,
    );

    // Sort back-to-front by sin(midAngle) so front slices overlap back slices
    final sorted = List<_SliceArc>.from(arcs)
      ..sort((a, b) => sin(a.midAngle).compareTo(sin(b.midAngle)));

    // 1. Draw 3D extruded side walls
    for (final arc in sorted) {
      final bool isSelected = arc.index == selectedIndex;
      final double explode = isSelected ? 7.0 : 0.0;
      final double lift = isSelected ? -3.0 : 0.0;
      final Offset c = baseCenter.translate(
        cos(arc.midAngle) * explode,
        sin(arc.midAngle) * explode * tilt + lift,
      );

      final Color sideDark = Color.lerp(arc.color, Colors.black, 0.36)!;
      final Color sideMid = Color.lerp(arc.color, Colors.black, 0.20)!;

      // Subdivide arc into small segments for smooth 3D wall extrusion
      const int steps = 24;
      for (int s = 0; s < steps; s++) {
        final double a1 = arc.startAngle + (arc.sweepAngle * s / steps);
        final double a2 = arc.startAngle + (arc.sweepAngle * (s + 1) / steps);
        final double mid = (a1 + a2) / 2;

        // Only front-facing rim segments are visible on the outer wall (sin > -0.25)
        if (sin(mid) < -0.25) continue;

        final p1Top = Offset(c.dx + cos(a1) * rx, c.dy + sin(a1) * ry);
        final p2Top = Offset(c.dx + cos(a2) * rx, c.dy + sin(a2) * ry);
        final p2Bot = p2Top.translate(0, depth);
        final p1Bot = p1Top.translate(0, depth);

        final path = Path()
          ..moveTo(p1Top.dx, p1Top.dy)
          ..lineTo(p2Top.dx, p2Top.dy)
          ..lineTo(p2Bot.dx, p2Bot.dy)
          ..lineTo(p1Bot.dx, p1Bot.dy)
          ..close();

        // In Pro mode, key light comes from top-left so left side wall is brighter.
        final double lightFactor = isPro
            ? (1.0 - (cos(mid) + 1) / 2)
            : (cos(mid) + 1) / 2;
        final wallColor = Color.lerp(sideDark, sideMid, lightFactor)!;
        canvas.drawPath(
          path,
          Paint()
            ..color = wallColor
            ..style = PaintingStyle.fill,
        );
      }
    }

    // 2. Draw top elliptical faces
    for (final arc in sorted) {
      final bool isSelected = arc.index == selectedIndex;
      final double explode = isSelected ? 7.0 : 0.0;
      final double lift = isSelected ? -3.0 : 0.0;
      final Offset c = baseCenter.translate(
        cos(arc.midAngle) * explode,
        sin(arc.midAngle) * explode * tilt + lift,
      );

      final rect = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
      // T6: When there is only a single 100% slice, use addOval instead of
      // moveTo(center)+arcTo so no white radial seam line cuts vertically.
      final bool isSingleFullSlice =
          arcs.length == 1 || arc.sweepAngle >= (2 * pi - 0.001);
      final Path path = isSingleFullSlice
          ? (Path()..addOval(rect))
          : (Path()
            ..moveTo(c.dx, c.dy)
            ..arcTo(rect, arc.startAngle, arc.sweepAngle, false)
            ..close());

      final Color topHighlight = Color.lerp(
        arc.color,
        Colors.white,
        isPro ? (isDark ? 0.12 : 0.22) : 0.24,
      )!;
      final topPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topHighlight, arc.color],
        ).createShader(rect)
        ..style = PaintingStyle.fill;

      canvas.drawPath(path, topPaint);

      // Token-driven separator (T10); omit radial seam when single 100% slice (T6).
      if (!isSingleFullSlice || isSelected) {
        final Color seamColor = isSelected
            ? (selectedSeamColor ??
                (isPro && isDark
                    ? Colors.white.withOpacity(0.88)
                    : Colors.white.withOpacity(0.88)))
            : (seamColorOverride?.withOpacity(isDark ? 0.75 : 0.60) ??
                Colors.white.withOpacity(0.22));
        canvas.drawPath(
          path,
          Paint()
            ..color = seamColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 1.6 : (isPro ? 1.1 : 0.8),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Pie3DPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.depth != depth ||
        oldDelegate.tilt != tilt ||
        oldDelegate.isDark != isDark ||
        oldDelegate.isPro != isPro ||
        oldDelegate.groundShadowColor != groundShadowColor ||
        oldDelegate.selectedSeamColor != selectedSeamColor ||
        oldDelegate.seamColorOverride != seamColorOverride;
  }
}

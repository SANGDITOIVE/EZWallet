import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Google Maps / Bump style live "My Location" marker layer with:
/// - Translucent GPS accuracy radius halo
/// - Smooth radial-gradient compass heading cone
/// - Crisp shadow, white outer ring, and solid theme dot core
class FinaMapMyLocationLayer extends StatelessWidget {
  final LatLng? position;
  final double accuracyMeters;
  final double? headingDegrees;
  final Color dotColor;
  final Color ringColor;

  const FinaMapMyLocationLayer({
    super.key,
    required this.position,
    required this.dotColor,
    this.accuracyMeters = 20.0,
    this.headingDegrees,
    this.ringColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final pos = position;
    if (pos == null) return const SizedBox.shrink();
    final camera = MapCamera.of(context);
    return IgnorePointer(
      child: CustomPaint(
        size: Size(camera.size.x, camera.size.y),
        painter: _MyLocationPainter(
          camera: camera,
          position: pos,
          accuracyMeters: accuracyMeters,
          headingDegrees: headingDegrees,
          dotColor: dotColor,
          ringColor: ringColor,
        ),
      ),
    );
  }
}

class _MyLocationPainter extends CustomPainter {
  final MapCamera camera;
  final LatLng position;
  final double accuracyMeters;
  final double? headingDegrees;
  final Color dotColor;
  final Color ringColor;

  _MyLocationPainter({
    required this.camera,
    required this.position,
    required this.accuracyMeters,
    required this.headingDegrees,
    required this.dotColor,
    required this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pt = camera.latLngToScreenPoint(position);
    final center = Offset(pt.x, pt.y);
    if (center.dx < -160 ||
        center.dx > size.width + 160 ||
        center.dy < -160 ||
        center.dy > size.height + 160) {
      return;
    }

    // Approximate ground meters per pixel at current latitude & zoom.
    final latRad = position.latitude * math.pi / 180.0;
    final metersPerPixel =
        156543.03392 * math.cos(latRad) / math.pow(2.0, camera.zoom);
    final rawRadius =
        metersPerPixel > 0 ? (accuracyMeters / metersPerPixel) : 20.0;
    final accuracyRadius = rawRadius.clamp(14.0, 140.0);

    // 1. Accuracy halo.
    canvas.drawCircle(
      center,
      accuracyRadius,
      Paint()
        ..color = dotColor.withOpacity(0.14)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      accuracyRadius,
      Paint()
        ..color = dotColor.withOpacity(0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 2. Compass heading cone.
    final heading = headingDegrees;
    if (heading != null && heading.isFinite) {
      const coneRadius = 46.0;
      const sweepDeg = 52.0;
      final relDeg = heading - camera.rotation;
      // Screen canvas 0 rad is +X (east); north (heading 0) is -pi/2.
      final startAngle = (relDeg - 90.0 - sweepDeg / 2.0) * math.pi / 180.0;
      const sweepAngle = sweepDeg * math.pi / 180.0;

      final coneRect = Rect.fromCircle(center: center, radius: coneRadius);
      final conePaint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            dotColor.withOpacity(0.40),
            dotColor.withOpacity(0.12),
            dotColor.withOpacity(0.0),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(coneRect)
        ..style = PaintingStyle.fill;
      canvas.drawArc(coneRect, startAngle, sweepAngle, true, conePaint);
    }

    // 3. Soft drop shadow.
    canvas.drawCircle(
      center + const Offset(0, 1.5),
      12.0,
      Paint()
        ..color = Colors.black.withOpacity(0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );

    // 4. Crisp white outer ring.
    canvas.drawCircle(
      center,
      10.5,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.fill,
    );

    // 5. Solid dot core.
    canvas.drawCircle(
      center,
      7.5,
      Paint()
        ..color = dotColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _MyLocationPainter oldDelegate) {
    return oldDelegate.position != position ||
        oldDelegate.accuracyMeters != accuracyMeters ||
        oldDelegate.headingDegrees != headingDegrees ||
        oldDelegate.camera.center != camera.center ||
        oldDelegate.camera.zoom != camera.zoom ||
        oldDelegate.camera.rotation != camera.rotation ||
        oldDelegate.dotColor != dotColor;
  }
}

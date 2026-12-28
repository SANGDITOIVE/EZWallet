import 'dart:math' as math;

import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Bump-style rounded Fog-of-War scratch map overlay synced with
/// `MapCamera.of(context)`.
///
/// Covers unexplored areas with a translucent theme-matched veil while punching
/// soft, rounded clear cutouts around unlocked pixel cells, the user's live
/// position, and pinned places so the crisp minimalist vector map shines through.
class FinaMapPixelLayer extends StatelessWidget {
  final Iterable<FinaMapPixelCell> cells;
  final int? maxReplayDay;
  final Color fogColor;
  final Color rimColor;
  final LatLng? livePosition;
  final Iterable<LatLng> pinnedPoints;
  final bool showFog;

  const FinaMapPixelLayer({
    super.key,
    required this.cells,
    required this.fogColor,
    required this.rimColor,
    this.maxReplayDay,
    this.livePosition,
    this.pinnedPoints = const <LatLng>[],
    this.showFog = true,
  });

  /// Pure filter helper reused by Stage 2 replay unit tests.
  static List<FinaMapPixelCell> filterByReplayDay(
    Iterable<FinaMapPixelCell> cells,
    int? maxReplayDay,
  ) {
    if (maxReplayDay == null) return cells.toList(growable: false);
    return cells
        .where((c) => c.firstVisitedDay <= maxReplayDay)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    if (!showFog) return const SizedBox.shrink();
    final camera = MapCamera.of(context);
    final visible = filterByReplayDay(cells, maxReplayDay);
    final pins = maxReplayDay == null
        ? pinnedPoints.toList(growable: false)
        : const <LatLng>[];
    final live = maxReplayDay == null ? livePosition : null;

    return IgnorePointer(
      child: CustomPaint(
        size: Size(camera.size.x, camera.size.y),
        painter: _FogScratchPainter(
          camera: camera,
          cells: visible,
          fogColor: fogColor,
          rimColor: rimColor,
          livePosition: live,
          pinnedPoints: pins,
        ),
      ),
    );
  }
}

class _FogScratchPainter extends CustomPainter {
  final MapCamera camera;
  final List<FinaMapPixelCell> cells;
  final Color fogColor;
  final Color rimColor;
  final LatLng? livePosition;
  final List<LatLng> pinnedPoints;

  _FogScratchPainter({
    required this.camera,
    required this.cells,
    required this.fogColor,
    required this.rimColor,
    required this.livePosition,
    required this.pinnedPoints,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final bounds = Offset.zero & size;
    final int zoom = camera.zoom.floor();
    final int aggregateLevels = (kFinaMapBaseZoom - zoom - 2).clamp(0, 8);
    final int drawZoom = kFinaMapBaseZoom - aggregateLevels;

    const double minHalf = 11.0;
    const double pad = 4.0;
    const double rimExpand = 2.2;
    final capsules = <RRect>[];
    final drawn = <String>{};

    for (final c in cells) {
      final px = PixelGridEngine.parentCoord(c.x, aggregateLevels);
      final py = PixelGridEngine.parentCoord(c.y, aggregateLevels);
      final key = '$px:$py';
      if (!drawn.add(key)) continue;

      final nw = PixelGridEngine.cellCornerToLatLng(px, py, zoom: drawZoom);
      final se =
          PixelGridEngine.cellCornerToLatLng(px + 1, py + 1, zoom: drawZoom);
      final p1 = camera.latLngToScreenPoint(LatLng(nw.lat, nw.lng));
      final p2 = camera.latLngToScreenPoint(LatLng(se.lat, se.lng));

      final rawRect = Rect.fromPoints(Offset(p1.x, p1.y), Offset(p2.x, p2.y));
      final cx = rawRect.center.dx;
      final cy = rawRect.center.dy;
      final halfW = math.max(minHalf, rawRect.width * 0.5 + pad);
      final halfH = math.max(minHalf, rawRect.height * 0.5 + pad);

      final rect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: halfW * 2,
        height: halfH * 2,
      );
      if (rect.right < -rimExpand * 4 ||
          rect.left > size.width + rimExpand * 4 ||
          rect.bottom < -rimExpand * 4 ||
          rect.top > size.height + rimExpand * 4) {
        continue;
      }
      final radius = math.min(halfW, halfH);
      capsules.add(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    }

    for (final pin in pinnedPoints) {
      final pt = camera.latLngToScreenPoint(pin);
      const r = 14.0;
      if (pt.x + r < 0 ||
          pt.x - r > size.width ||
          pt.y + r < 0 ||
          pt.y - r > size.height) {
        continue;
      }
      capsules.add(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: Offset(pt.x, pt.y), radius: r),
          const Radius.circular(r),
        ),
      );
    }

    if (livePosition != null) {
      final pt = camera.latLngToScreenPoint(livePosition!);
      const r = 26.0;
      if (pt.x + r >= 0 &&
          pt.x - r <= size.width &&
          pt.y + r >= 0 &&
          pt.y - r <= size.height) {
        capsules.add(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: Offset(pt.x, pt.y), radius: r),
            const Radius.circular(r),
          ),
        );
      }
    }

    canvas.saveLayer(bounds, Paint());

    // Step A: translucent fog veil over the whole map.
    canvas.drawRect(
      bounds,
      Paint()
        ..color = fogColor
        ..style = PaintingStyle.fill,
    );

    if (capsules.isNotEmpty) {
      // Step B: soft Bump-style halo rim around cleared corridors.
      final rimPaint = Paint()
        ..color = rimColor
        ..style = PaintingStyle.fill;
      for (final cap in capsules) {
        final outer = cap.inflate(rimExpand);
        canvas.drawRRect(outer, rimPaint);
      }

      // Step C: punch crisp rounded cutouts revealing the minimalist map below.
      final clearPaint = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.fill;
      for (final cap in capsules) {
        canvas.drawRRect(cap, clearPaint);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FogScratchPainter oldDelegate) {
    return oldDelegate.cells.length != cells.length ||
        oldDelegate.camera.center != camera.center ||
        oldDelegate.camera.zoom != camera.zoom ||
        oldDelegate.fogColor != fogColor ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.livePosition != livePosition ||
        oldDelegate.pinnedPoints.length != pinnedPoints.length;
  }
}

import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Pure Web Mercator pixel overlay synced with `MapCamera.of(context)`.
/// Aggregates cells using `PixelGridEngine.parentCoord` when zoomed out so
/// panning/zooming remains smooth.
class FinaMapPixelLayer extends StatelessWidget {
  final Iterable<FinaMapPixelCell> cells;
  final int? maxReplayDay;
  final Color fillColor;
  final Color borderColor;

  const FinaMapPixelLayer({
    super.key,
    required this.cells,
    required this.fillColor,
    required this.borderColor,
    this.maxReplayDay,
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
    final camera = MapCamera.of(context);
    final visible = filterByReplayDay(cells, maxReplayDay);
    if (visible.isEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: CustomPaint(
        size: Size(camera.size.x, camera.size.y),
        painter: _PixelGridPainter(
          camera: camera,
          cells: visible,
          fillColor: fillColor,
          borderColor: borderColor,
        ),
      ),
    );
  }
}

class _PixelGridPainter extends CustomPainter {
  final MapCamera camera;
  final List<FinaMapPixelCell> cells;
  final Color fillColor;
  final Color borderColor;

  _PixelGridPainter({
    required this.camera,
    required this.cells,
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final int zoom = camera.zoom.floor();
    final int aggregateLevels = (kFinaMapBaseZoom - zoom - 2).clamp(0, 8);
    final int drawZoom = kFinaMapBaseZoom - aggregateLevels;

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;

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

      final rect = Rect.fromPoints(
        Offset(p1.x, p1.y),
        Offset(p2.x, p2.y),
      );
      if (rect.right < -4 ||
          rect.left > size.width + 4 ||
          rect.bottom < -4 ||
          rect.top > size.height + 4) {
        continue;
      }
      final minRect = Rect.fromLTWH(
        rect.left,
        rect.top,
        rect.width < 3 ? 3 : rect.width,
        rect.height < 3 ? 3 : rect.height,
      );
      canvas.drawRect(minRect, fillPaint);
      if (minRect.width >= 6) {
        canvas.drawRect(minRect, strokePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelGridPainter oldDelegate) {
    return oldDelegate.cells.length != cells.length ||
        oldDelegate.camera.center != camera.center ||
        oldDelegate.camera.zoom != camera.zoom ||
        oldDelegate.fillColor != fillColor;
  }
}

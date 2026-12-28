import 'dart:math' as math;

import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';

/// Generated GeoJSON FeatureCollections for GPU-rendered Fog-of-War in MapLibre.
class FinaMapFogGeoJson {
  final Map<String, dynamic> fogFeatureCollection;
  final Map<String, dynamic> rimFeatureCollection;
  final Map<String, dynamic> farTrailFeatureCollection;
  final int occupiedCellCount;
  final int loopCount;

  const FinaMapFogGeoJson({
    required this.fogFeatureCollection,
    required this.rimFeatureCollection,
    required this.farTrailFeatureCollection,
    required this.occupiedCellCount,
    required this.loopCount,
  });
}

/// Pure-Dart world-space Fog-of-War geometry engine.
///
/// Aggregates zoom-19 visited cells to zoom-18 (~71–75 m in Vietnam), extracts
/// exact non-crossing directed boundary loops (handling diagonal touches via
/// rightmost-turn tie-breaking), classifies outer boundaries vs inner unvisited
/// lakes via signed shoelace area, applies 1 pass of 0.22/0.78 Chaikin corner
/// smoothing, and outputs RFC 7946 GeoJSON polygons/rims/far-zoom trails.
class FinaMapFogGeometry {
  FinaMapFogGeometry._();

  /// Fog grid zoom level (zoom 18 ≈ 71–75 m per cell at Vietnam latitudes).
  static const int fogZoom = kFinaMapBaseZoom - 1;
  static const int _farTrailZoom = 14;
  static const int _levelsFromBaseToFog = 1;
  static const int _levelsFromBaseToTrail = kFinaMapBaseZoom - _farTrailZoom;

  static const List<List<double>> _worldOuterRing = <List<double>>[
    <double>[-180.0, -85.0],
    <double>[180.0, -85.0],
    <double>[180.0, 85.0],
    <double>[-180.0, 85.0],
    <double>[-180.0, -85.0],
  ];

  /// Pure replay day filter shared by Fog geometry & Stage 2 unit tests.
  static List<FinaMapPixelCell> filterByReplayDay(
    Iterable<FinaMapPixelCell> cells,
    int? maxReplayDay,
  ) {
    if (maxReplayDay == null) return cells.toList(growable: false);
    return cells
        .where((c) => c.firstVisitedDay <= maxReplayDay)
        .toList(growable: false);
  }

  /// Builds world-space fog cover polygon (with dissolved holes), inner
  /// unvisited lakes, rounded rim lines, and downsampled far-zoom trail dots.
  ///
  /// Never adds a fake fixed-pixel blob around the live GPS dot.
  static FinaMapFogGeoJson build({
    required Iterable<FinaMapPixelCell> cells,
    int? maxReplayDay,
    Iterable<({double lat, double lng})> pinnedPoints =
        const <({double lat, double lng})>[],
  }) {
    final filtered = filterByReplayDay(cells, maxReplayDay);
    final occupied = <(int, int)>{};
    final trailCells = <(int, int)>{};

    const maxCoord = (1 << fogZoom) - 1;

    for (final c in filtered) {
      final gx = PixelGridEngine.parentCoord(c.x, _levelsFromBaseToFog)
          .clamp(0, maxCoord);
      final gy = PixelGridEngine.parentCoord(c.y, _levelsFromBaseToFog)
          .clamp(0, maxCoord);
      occupied.add((gx, gy));

      final tx = PixelGridEngine.parentCoord(c.x, _levelsFromBaseToTrail);
      final ty = PixelGridEngine.parentCoord(c.y, _levelsFromBaseToTrail);
      trailCells.add((tx, ty));
    }

    if (maxReplayDay == null) {
      for (final p in pinnedPoints) {
        final cell = PixelGridEngine.latLngToCell(
          p.lat,
          p.lng,
          zoom: fogZoom,
        );
        occupied.add((cell.x.clamp(0, maxCoord), cell.y.clamp(0, maxCoord)));
        final trailCell = PixelGridEngine.latLngToCell(
          p.lat,
          p.lng,
          zoom: _farTrailZoom,
        );
        trailCells.add((trailCell.x, trailCell.y));
      }
    }

    // 1. Extract directed boundary edges around occupied cells.
    // Note: in Web Mercator grid coords, x increases East and y increases South.
    // Keeping the occupied cell on the RIGHT of each directed edge means:
    // - Outer boundaries of visited islands have positive signed area (> 0).
    // - Inner unvisited lakes have negative signed area (< 0).
    final outgoing = <(int, int), List<_GridEdge>>{};
    void addEdge(int x1, int y1, int x2, int y2) {
      final e = _GridEdge(x1, y1, x2, y2);
      outgoing.putIfAbsent((x1, y1), () => <_GridEdge>[]).add(e);
    }

    for (final (gx, gy) in occupied) {
      if (!occupied.contains((gx, gy - 1))) {
        addEdge(gx, gy, gx + 1, gy); // Top edge (East)
      }
      if (!occupied.contains((gx + 1, gy))) {
        addEdge(gx + 1, gy, gx + 1, gy + 1); // Right edge (South)
      }
      if (!occupied.contains((gx, gy + 1))) {
        addEdge(gx + 1, gy + 1, gx, gy + 1); // Bottom edge (West)
      }
      if (!occupied.contains((gx - 1, gy))) {
        addEdge(gx, gy + 1, gx, gy); // Left edge (North)
      }
    }

    // 2. Trace deterministic non-crossing closed loops.
    final loops = <List<({double x, double y})>>[];
    final totalEdges = outgoing.values.fold<int>(0, (s, l) => s + l.length);
    int visitedEdges = 0;

    while (visitedEdges < totalEdges) {
      _GridEdge? startEdge;
      for (final list in outgoing.values) {
        if (list.isNotEmpty) {
          startEdge = list.removeLast();
          break;
        }
      }
      if (startEdge == null) break;
      visitedEdges++;

      final rawVerts = <(int, int)>[(startEdge.x1, startEdge.y1)];
      var current = startEdge;
      final startVertex = (startEdge.x1, startEdge.y1);

      int guard = totalEdges + 4;
      while (guard-- > 0) {
        final nextVertex = (current.x2, current.y2);
        if (nextVertex == startVertex) break;
        rawVerts.add(nextVertex);

        final candidates = outgoing[nextVertex];
        if (candidates == null || candidates.isEmpty) break;

        _GridEdge chosen;
        if (candidates.length == 1) {
          chosen = candidates.removeLast();
        } else {
          // Rightmost turn relative to incoming direction (dx, dy) in y-down coords.
          final idx = _pickRightmostTurn(
            current.x2 - current.x1,
            current.y2 - current.y1,
            candidates,
          );
          chosen = candidates.removeAt(idx);
        }
        visitedEdges++;
        current = chosen;
      }

      if (rawVerts.length >= 4) {
        final simplified = _removeCollinear(rawVerts);
        if (simplified.length >= 4) {
          loops.add(simplified);
        }
      }
    }

    // 3. Classify outer holes vs inner unvisited lakes & apply Chaikin smoothing.
    final outerHoles = <List<List<double>>>[];
    final innerLakePolygons = <Map<String, dynamic>>[];
    final rimFeatures = <Map<String, dynamic>>[];

    for (final loop in loops) {
      final gridArea = _signedArea(loop);
      if (gridArea.abs() < 1e-9) continue;

      final smoothed = _chaikinSmooth(loop, ratio: 0.22);
      final lngLatRing = _convertLoopToLngLat(smoothed);
      if (lngLatRing.length < 4) continue;

      // LineString rim feature follows the closed boundary loop.
      rimFeatures.add(<String, dynamic>{
        'type': 'Feature',
        'properties': const <String, dynamic>{},
        'geometry': <String, dynamic>{
          'type': 'LineString',
          'coordinates': lngLatRing,
        },
      });

      if (gridArea > 0) {
        // Outer boundary of a visited island -> hole in world cover (CW in lng/lat).
        final hole = _ensureWinding(lngLatRing, ccw: false);
        outerHoles.add(hole);
      } else {
        // Inner unvisited lake -> standalone fog fill polygon (CCW in lng/lat).
        final lake = _ensureWinding(lngLatRing, ccw: true);
        innerLakePolygons.add(<String, dynamic>{
          'type': 'Feature',
          'properties': const <String, dynamic>{'kind': 'lake'},
          'geometry': <String, dynamic>{
            'type': 'Polygon',
            'coordinates': <List<List<double>>>[lake],
          },
        });
      }
    }

    final fogFeatures = <Map<String, dynamic>>[
      <String, dynamic>{
        'type': 'Feature',
        'properties': const <String, dynamic>{'kind': 'world'},
        'geometry': <String, dynamic>{
          'type': 'Polygon',
          'coordinates': <List<List<double>>>[
            _worldOuterRing,
            ...outerHoles,
          ],
        },
      },
      ...innerLakePolygons,
    ];

    final trailFeatures = <Map<String, dynamic>>[];
    for (final (tx, ty) in trailCells) {
      final center = PixelGridEngine.cellCenterToLatLng(
        tx,
        ty,
        zoom: _farTrailZoom,
      );
      trailFeatures.add(<String, dynamic>{
        'type': 'Feature',
        'properties': const <String, dynamic>{},
        'geometry': <String, dynamic>{
          'type': 'Point',
          'coordinates': <double>[center.lng, center.lat],
        },
      });
    }

    return FinaMapFogGeoJson(
      fogFeatureCollection: <String, dynamic>{
        'type': 'FeatureCollection',
        'features': fogFeatures,
      },
      rimFeatureCollection: <String, dynamic>{
        'type': 'FeatureCollection',
        'features': rimFeatures,
      },
      farTrailFeatureCollection: <String, dynamic>{
        'type': 'FeatureCollection',
        'features': trailFeatures,
      },
      occupiedCellCount: occupied.length,
      loopCount: loops.length,
    );
  }

  /// Picks the rightmost turn in y-down screen/grid space so diagonal touches
  /// never produce self-crossing contours.
  static int _pickRightmostTurn(int inDx, int inDy, List<_GridEdge> candidates) {
    // Incoming direction vector (inDx, inDy) has unit length 1.
    // Turning RIGHT in y-down coordinates maps (dx, dy) -> (-dy, dx).
    final rightDx = -inDy;
    final rightDy = inDx;
    int bestIdx = 0;
    int bestPriority = -1;

    for (int i = 0; i < candidates.length; i++) {
      final c = candidates[i];
      final outDx = c.x2 - c.x1;
      final outDy = c.y2 - c.y1;
      final int priority;
      if (outDx == rightDx && outDy == rightDy) {
        priority = 3; // Right turn (preferred)
      } else if (outDx == inDx && outDy == inDy) {
        priority = 2; // Straight
      } else if (outDx == -rightDx && outDy == -rightDy) {
        priority = 1; // Left turn
      } else {
        priority = 0; // U-turn fallback
      }
      if (priority > bestPriority) {
        bestPriority = priority;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  static List<({double x, double y})> _removeCollinear(List<(int, int)> verts) {
    final n = verts.length;
    if (n < 4) {
      return verts
          .map((v) => (x: v.$1.toDouble(), y: v.$2.toDouble()))
          .toList(growable: false);
    }
    final out = <({double x, double y})>[];
    for (int i = 0; i < n; i++) {
      final prev = verts[(i - 1 + n) % n];
      final curr = verts[i];
      final next = verts[(i + 1) % n];
      final dx1 = curr.$1 - prev.$1;
      final dy1 = curr.$2 - prev.$2;
      final dx2 = next.$1 - curr.$1;
      final dy2 = next.$2 - curr.$2;
      if (dx1 * dy2 - dy1 * dx2 != 0) {
        out.add((x: curr.$1.toDouble(), y: curr.$2.toDouble()));
      }
    }
    return out;
  }

  /// Single pass of Chaikin corner cutting (`ratio = 0.22`) that rounds
  /// orthogonal grid corners smoothly without creating self-intersections.
  static List<({double x, double y})> _chaikinSmooth(
    List<({double x, double y})> loop, {
    double ratio = 0.22,
  }) {
    final n = loop.length;
    final out = <({double x, double y})>[];
    final keep = 1.0 - ratio;
    for (int i = 0; i < n; i++) {
      final a = loop[i];
      final b = loop[(i + 1) % n];
      out.add((x: keep * a.x + ratio * b.x, y: keep * a.y + ratio * b.y));
      out.add((x: ratio * a.x + keep * b.x, y: ratio * a.y + keep * b.y));
    }
    return out;
  }

  static double _signedArea(List<({double x, double y})> ring) {
    double sum = 0.0;
    final n = ring.length;
    for (int i = 0; i < n; i++) {
      final a = ring[i];
      final b = ring[(i + 1) % n];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum * 0.5;
  }

  static double _signedAreaLngLat(List<List<double>> closedRing) {
    double sum = 0.0;
    final n = closedRing.length - 1;
    for (int i = 0; i < n; i++) {
      final a = closedRing[i];
      final b = closedRing[i + 1];
      sum += a[0] * b[1] - b[0] * a[1];
    }
    return sum * 0.5;
  }

  static List<List<double>> _convertLoopToLngLat(
    List<({double x, double y})> loop,
  ) {
    final n = (1 << fogZoom).toDouble();
    final out = <List<double>>[];
    for (final pt in loop) {
      final lng = (pt.x / n) * 360.0 - 180.0;
      final mercY = math.pi * (1.0 - (2.0 * pt.y) / n);
      final latRad = math.atan(_sinh(mercY));
      final lat = (latRad * 180.0 / math.pi).clamp(-85.0, 85.0);
      out.add(<double>[lng, lat]);
    }
    if (out.isNotEmpty) {
      out.add(<double>[out.first[0], out.first[1]]);
    }
    return out;
  }

  static double _sinh(double x) {
    final ex = math.exp(x.clamp(-20.0, 20.0));
    return (ex - 1.0 / ex) * 0.5;
  }

  static List<List<double>> _ensureWinding(
    List<List<double>> closedRing, {
    required bool ccw,
  }) {
    final area = _signedAreaLngLat(closedRing);
    final isCcw = area > 0;
    if (isCcw == ccw) return closedRing;
    return closedRing.reversed.toList(growable: false);
  }
}

class _GridEdge {
  final int x1;
  final int y1;
  final int x2;
  final int y2;

  const _GridEdge(this.x1, this.y1, this.x2, this.y2);
}

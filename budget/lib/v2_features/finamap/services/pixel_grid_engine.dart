import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';

/// Pure Web Mercator square-pixel grid engine for FinaMap exploration layer.
///
/// Key invariants (per plan Section 4.3):
/// - Latitude clamped to Web Mercator limits `[-85.05112878, 85.05112878]`.
/// - Longitude wrapped into `[-180, 180)`.
/// - Parent cell aggregation uses mathematical floor division so negative
///   coordinates never shift toward zero.
/// - Ground cell width accounts for `cos(latitude)` distortion.
/// - Accuracy-filtered fixes only; no interpolation across large gaps.
class PixelGridEngine {
  const PixelGridEngine._();

  static const double maxMercatorLat = 85.05112878;
  static const double earthEquatorialCircumferenceMeters = 40075016.68557849;

  /// Clamps latitude to valid Web Mercator projection bounds.
  static double clampLat(double lat) {
    if (!lat.isFinite) return 0.0;
    return lat.clamp(-maxMercatorLat, maxMercatorLat).toDouble();
  }

  /// Wraps longitude into `[-180.0, 180.0)`.
  static double wrapLng(double lng) {
    if (!lng.isFinite) return 0.0;
    final wrapped = ((lng + 180.0) % 360.0 + 360.0) % 360.0 - 180.0;
    return wrapped == 180.0 ? -180.0 : wrapped;
  }

  /// Approximate side length (in meters) of one grid cell at [lat] & [zoom].
  static double groundMetersAtLat(double lat, {int zoom = kFinaMapBaseZoom}) {
    final safeLat = clampLat(lat);
    final n = math.pow(2.0, zoom);
    final rad = safeLat * math.pi / 180.0;
    return (earthEquatorialCircumferenceMeters * math.cos(rad)) / n;
  }

  /// Converts `(lat, lng)` to integer Web Mercator pixel cell `(x, y)`.
  static ({int x, int y}) latLngToCell(
    double lat,
    double lng, {
    int zoom = kFinaMapBaseZoom,
  }) {
    final safeLat = clampLat(lat);
    final safeLng = wrapLng(lng);
    final n = 1 << zoom;
    final latRad = safeLat * math.pi / 180.0;

    final rawX = ((safeLng + 180.0) / 360.0) * n;
    final rawY =
        (1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
            2.0 *
            n;

    final x = rawX.floor().clamp(0, n - 1);
    final y = rawY.floor().clamp(0, n - 1);
    return (x: x, y: y);
  }

  /// Converts integer cell `(x, y)` back to its north-west corner `(lat, lng)`.
  static ({double lat, double lng}) cellCornerToLatLng(
    int x,
    int y, {
    int zoom = kFinaMapBaseZoom,
  }) {
    final n = 1 << zoom;
    final lng = (x / n) * 360.0 - 180.0;
    final latRad =
        math.atan(_sinh(math.pi * (1.0 - 2.0 * y / n)));
    final lat = latRad * 180.0 / math.pi;
    return (lat: clampLat(lat), lng: wrapLng(lng));
  }

  /// Returns center `(lat, lng)` of cell `(x, y)`.
  static ({double lat, double lng}) cellCenterToLatLng(
    int x,
    int y, {
    int zoom = kFinaMapBaseZoom,
  }) {
    final nw = cellCornerToLatLng(x, y, zoom: zoom);
    final se = cellCornerToLatLng(x + 1, y + 1, zoom: zoom);
    return (lat: (nw.lat + se.lat) / 2.0, lng: (nw.lng + se.lng) / 2.0);
  }

  /// Computes parent cell coordinate at [levels] coarser using floor division
  /// (safe for negative coordinates).
  static int parentCoord(int coord, int levels) {
    if (levels <= 0) return coord;
    final divisor = 1 << levels;
    return (coord / divisor).floor();
  }

  /// Local-timezone `uint16` day index relative to `2024-01-01` (clamped `0..65535`).
  static int localDayIndex(DateTime dateTime) {
    final local = dateTime.toLocal();
    final localMidnight = DateTime(local.year, local.month, local.day);
    final diff = localMidnight.difference(kFinaMapDayEpochLocal).inDays;
    return diff.clamp(0, 65535);
  }

  /// Converts a `localDayIndex` back to a local `DateTime` at midnight.
  static DateTime dayIndexToLocalDate(int dayIndex) {
    return DateTime(
      kFinaMapDayEpochLocal.year,
      kFinaMapDayEpochLocal.month,
      kFinaMapDayEpochLocal.day + dayIndex,
    );
  }

  /// Validates a GPS fix and maps it to a pixel cell without interpolation.
  /// Returns `null` if coordinates are invalid or accuracy exceeds threshold.
  static FinaMapPixelCell? acceptFix({
    required double lat,
    required double lng,
    required double accuracyMeters,
    required DateTime capturedAt,
    double maxAccuracyMeters = kFinaMapMaxGpsAccuracyMeters,
    int zoom = kFinaMapBaseZoom,
  }) {
    if (!lat.isFinite || !lng.isFinite || !accuracyMeters.isFinite) {
      return null;
    }
    if (accuracyMeters <= 0 || accuracyMeters > maxAccuracyMeters) {
      return null;
    }
    final cell = latLngToCell(lat, lng, zoom: zoom);
    return FinaMapPixelCell(
      x: cell.x,
      y: cell.y,
      firstVisitedDay: localDayIndex(capturedAt),
    );
  }

  /// Collision-free composite key for `(x, y)` up to Web Mercator zoom 24.
  static String cellKey(int x, int y) => '$x:$y';

  /// Deterministic compact encoding: sort `(x, y)` -> delta-encode -> gzip -> base64.
  static String encodeCells(List<FinaMapPixelCell> cells) {
    if (cells.isEmpty) return '';
    // Deduplicate keeping earliest firstVisitedDay.
    final dedup = <String, FinaMapPixelCell>{};
    for (final c in cells) {
      final key = cellKey(c.x, c.y);
      final prev = dedup[key];
      if (prev == null || c.firstVisitedDay < prev.firstVisitedDay) {
        dedup[key] = c;
      }
    }
    final sorted = dedup.values.toList()
      ..sort((a, b) {
        final cmpX = a.x.compareTo(b.x);
        return cmpX != 0 ? cmpX : a.y.compareTo(b.y);
      });

    final sb = StringBuffer();
    int prevX = 0;
    int prevY = 0;
    int prevDay = 0;
    for (int i = 0; i < sorted.length; i++) {
      final c = sorted[i];
      if (i > 0) sb.write(';');
      final dx = c.x - prevX;
      final dy = c.y - prevY;
      final dd = c.firstVisitedDay - prevDay;
      sb.write(dx);
      sb.write(',');
      sb.write(dy);
      sb.write(',');
      sb.write(dd);
      prevX = c.x;
      prevY = c.y;
      prevDay = c.firstVisitedDay;
    }
    final compressed = gzip.encode(utf8.encode(sb.toString()));
    return base64Encode(compressed);
  }

  /// Decodes a string produced by [encodeCells]. Returns empty list on empty/invalid input.
  static List<FinaMapPixelCell> decodeCells(String encoded) {
    if (encoded.isEmpty) return const [];
    final bytes = gzip.decode(base64Decode(encoded));
    final raw = utf8.decode(bytes);
    if (raw.isEmpty) return const [];

    final parts = raw.split(';');
    final out = <FinaMapPixelCell>[];
    int prevX = 0;
    int prevY = 0;
    int prevDay = 0;
    for (final token in parts) {
      final fields = token.split(',');
      if (fields.length != 3) continue;
      final dx = int.tryParse(fields[0]);
      final dy = int.tryParse(fields[1]);
      final dd = int.tryParse(fields[2]);
      if (dx == null || dy == null || dd == null) continue;
      prevX += dx;
      prevY += dy;
      prevDay += dd;
      out.add(FinaMapPixelCell(x: prevX, y: prevY, firstVisitedDay: prevDay));
    }
    return out;
  }

  /// Checks whether the serialized bucket JSON fits safely within the target budget.
  static bool fitsWithinBucketBudget(
    Map<String, dynamic> bucketJson, {
    int maxBytes = kFinaMapPixelBucketTargetBytes,
  }) {
    return utf8.encode(jsonEncode(bucketJson)).length <= maxBytes;
  }

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2.0;
}

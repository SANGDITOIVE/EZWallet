import 'dart:math' as math;

import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';

/// Detected dwell/stay cluster from raw chronological GPS fixes.
class DetectedStay {
  final double lat;
  final double lng;
  final DateTime arrivedAt;
  final DateTime departedAt;
  final int durationMinutes;

  const DetectedStay({
    required this.lat,
    required this.lng,
    required this.arrivedAt,
    required this.departedAt,
    required this.durationMinutes,
  });
}

/// Bump-style stay detector:
/// - Dwell >= [minDwellMinutes] (default 10 min) within [radiusMeters] (default 80m)
///   produces a stay.
/// - If a stay matches an existing [FinaMapPlace] within [radiusMeters], it
///   automatically increments `visitCount` and updates `lastVisitedAt` without
///   prompting the user again.
/// - Otherwise it persists a [FinaMapPendingStay] (`st:<stayId>`) for inline
///   Bump-style review on the Map tab.
class FinaMapStayDetector {
  FinaMapStayDetector._();

  static const double kDefaultRadiusMeters = 80.0;
  static const int kDefaultMinDwellMinutes = 10;

  /// Pure deterministic dwell clustering over chronological GPS points.
  static List<DetectedStay> detectStays(
    List<FinaMapTrackPoint> rawPoints, {
    double radiusMeters = kDefaultRadiusMeters,
    int minDwellMinutes = kDefaultMinDwellMinutes,
  }) {
    if (rawPoints.length < 2) return const [];
    final pts = [...rawPoints]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final stays = <DetectedStay>[];
    var cluster = <FinaMapTrackPoint>[pts.first];
    var sumLat = pts.first.lat;
    var sumLng = pts.first.lng;

    void flushCluster() {
      if (cluster.length < 2) return;
      final arrived = cluster.first.timestamp;
      final departed = cluster.last.timestamp;
      final durMin = departed.difference(arrived).inMinutes;
      if (durMin >= minDwellMinutes) {
        stays.add(
          DetectedStay(
            lat: sumLat / cluster.length,
            lng: sumLng / cluster.length,
            arrivedAt: arrived,
            departedAt: departed,
            durationMinutes: durMin,
          ),
        );
      }
    }

    for (var i = 1; i < pts.length; i++) {
      final p = pts[i];
      final centerLat = sumLat / cluster.length;
      final centerLng = sumLng / cluster.length;
      final dist = haversineMeters(centerLat, centerLng, p.lat, p.lng);
      if (dist <= radiusMeters) {
        cluster.add(p);
        sumLat += p.lat;
        sumLng += p.lng;
      } else {
        flushCluster();
        cluster = <FinaMapTrackPoint>[p];
        sumLat = p.lat;
        sumLng = p.lng;
      }
    }
    flushCluster();
    return stays;
  }

  /// Processes newly drained GPS fixes:
  /// - Auto-increments matching saved places (`visitCount`, `lastVisitedAt`).
  /// - Creates or updates [FinaMapPendingStay] records for unknown dwell stops.
  static Future<({int matchedPlaces, int newPendingStays})> processFixes({
    required FinaMapStorageRepository repo,
    required List<FinaMapTrackPoint> fixes,
    double radiusMeters = kDefaultRadiusMeters,
    int minDwellMinutes = kDefaultMinDwellMinutes,
  }) async {
    final stays = detectStays(
      fixes,
      radiusMeters: radiusMeters,
      minDwellMinutes: minDwellMinutes,
    );
    if (stays.isEmpty) return (matchedPlaces: 0, newPendingStays: 0);

    final places = await repo.listPlaces();
    final existingStays = await repo.listPendingStays(pendingOnly: false);

    var matched = 0;
    var created = 0;

    for (final stay in stays) {
      // 1. Check existing saved places within 80m.
      FinaMapPlace? nearestPlace;
      var bestDist = double.infinity;
      for (final p in places) {
        if (!p.hasCoordinates) continue;
        final d = haversineMeters(stay.lat, stay.lng, p.lat!, p.lng!);
        if (d <= radiusMeters && d < bestDist) {
          bestDist = d;
          nearestPlace = p;
        }
      }
      if (nearestPlace != null) {
        final alreadyCounted = nearestPlace.lastVisitedAt != null &&
            nearestPlace.lastVisitedAt!.difference(stay.departedAt).inMinutes.abs() < 30;
        if (!alreadyCounted) {
          final updated = nearestPlace.copyWith(
            visitCount: nearestPlace.visitCount + 1,
            lastVisitedAt: stay.departedAt.toUtc(),
          );
          await repo.savePlace(updated);
          final idx = places.indexWhere((x) => x.placeId == nearestPlace!.placeId);
          if (idx >= 0) places[idx] = updated;
          matched++;
        }
        continue;
      }

      // 2. Deduplicate against existing pending/reviewed stays nearby & overlapping in time.
      FinaMapPendingStay? dup;
      for (final ex in existingStays) {
        final d = haversineMeters(stay.lat, stay.lng, ex.lat, ex.lng);
        final timeGapMin = ex.arrivedAt.difference(stay.arrivedAt).inMinutes.abs();
        if (d <= radiusMeters && timeGapMin <= 60) {
          dup = ex;
          break;
        }
      }
      if (dup != null) {
        if (dup.isPending && stay.durationMinutes > dup.durationMinutes) {
          await repo.savePendingStay(
            dup.copyWith(
              departedAt: stay.departedAt,
              durationMinutes: stay.durationMinutes,
            ),
          );
        }
        continue;
      }

      final stayId = 'stay_${stay.arrivedAt.toUtc().millisecondsSinceEpoch}';
      final record = FinaMapPendingStay(
        stayId: stayId,
        lat: stay.lat,
        lng: stay.lng,
        arrivedAt: stay.arrivedAt.toUtc(),
        departedAt: stay.departedAt.toUtc(),
        durationMinutes: stay.durationMinutes,
        status: 'pending',
      );
      await repo.savePendingStay(record);
      existingStays.add(record);
      created++;
    }

    return (matchedPlaces: matched, newPendingStays: created);
  }

  static double haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371000.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double deg) => deg * math.pi / 180.0;
}

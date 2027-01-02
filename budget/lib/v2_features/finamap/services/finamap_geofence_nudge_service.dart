import 'dart:convert';
import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_stay_detector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Feature #9: Geofencing Nudge for FinaMap.
/// - Auto-enabled for high-spend places (`visitCount >= 2` or spend >= 300,000đ in 60 days).
/// - `120m` trigger radius.
/// - `12h` per-place cooldown.
/// - Respects `place.nudgeMuted == true`.
class FinaMapGeofenceNudgeService {
  FinaMapGeofenceNudgeService._();

  static const double kRadiusMeters = 120.0;
  static const Duration kCooldown = Duration(hours: 12);
  static const double kHighSpendThresholdVnd = 300000.0;
  static const int kHighVisitThreshold = 2;
  static const String kCooldownPrefKey = 'finamap_device_nudge_cooldowns';

  /// Returns whether [place] is eligible for automatic geofence nudges.
  static bool isEligiblePlace(
    FinaMapPlace place, {
    required double spend60dPrimary,
  }) {
    if (place.deleted || !place.hasCoordinates || place.nudgeMuted) {
      return false;
    }
    return place.visitCount >= kHighVisitThreshold ||
        spend60dPrimary >= kHighSpendThresholdVnd;
  }

  /// Pure matcher returning the closest eligible place within [kRadiusMeters]
  /// that is not on cooldown.
  static FinaMapPlace? findTriggerPlace({
    required double lat,
    required double lng,
    required List<FinaMapPlace> places,
    required Map<String, double> spend60dByPlace,
    required Map<String, int> lastNotifiedMsByPlace,
    DateTime? now,
  }) {
    final currentNow = (now ?? DateTime.now()).toUtc();
    FinaMapPlace? best;
    var bestDist = double.infinity;

    for (final p in places) {
      final spend = spend60dByPlace[p.placeId] ?? 0;
      if (!isEligiblePlace(p, spend60dPrimary: spend)) continue;

      final lastMs = lastNotifiedMsByPlace[p.placeId];
      if (lastMs != null) {
        final elapsed = currentNow.difference(
          DateTime.fromMillisecondsSinceEpoch(lastMs, isUtc: true),
        );
        if (elapsed < kCooldown) continue;
      }

      final dist = FinaMapStayDetector.haversineMeters(lat, lng, p.lat!, p.lng!);
      if (dist <= kRadiusMeters && dist < bestDist) {
        bestDist = dist;
        best = p;
      }
    }
    return best;
  }

  /// Computes per-place spending across the last 60 days from transactions and links.
  static Map<String, double> computeSpend60dByPlace({
    required List<Transaction> allTransactions,
    required List<FinaMapTxLink> links,
    DateTime? now,
  }) {
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 60));
    final txByPk = {for (final tx in allTransactions) tx.transactionPk: tx};
    final out = <String, double>{};
    for (final link in links) {
      if (link.deleted) continue;
      final tx = txByPk[link.transactionPk];
      if (tx == null || tx.income || !tx.paid) continue;
      if (tx.dateCreated.isBefore(cutoff)) continue;
      out[link.placeId] = (out[link.placeId] ?? 0) + tx.amount.abs();
    }
    return out;
  }

  static Map<String, int> _loadCooldowns(SharedPreferences? prefs) {
    if (prefs == null) return <String, int>{};
    final raw = prefs.getString(kCooldownPrefKey);
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
        );
      }
    } catch (_) {}
    return <String, int>{};
  }

  static Future<void> _saveCooldowns(
    SharedPreferences prefs,
    Map<String, int> map,
  ) async {
    await prefs.setString(kCooldownPrefKey, jsonEncode(map));
  }

  /// Checks current coordinates against eligible high-spend places and fires a
  /// gentle local notification showing the remaining weekly budget.
  static Future<FinaMapPlace?> evaluateAndNotify({
    required double lat,
    required double lng,
    required List<FinaMapPlace> places,
    required List<Transaction> allTransactions,
    required List<FinaMapTxLink> links,
    required double? weeklyRemainingBudget,
    required String currencySymbol,
    SharedPreferences? prefs,
    DateTime? now,
    Future<void> Function(String placeName, String body)? notifyOverride,
  }) async {
    final currentNow = (now ?? DateTime.now()).toUtc();
    final spend60d = computeSpend60dByPlace(
      allTransactions: allTransactions,
      links: links,
      now: currentNow,
    );
    final cooldowns = _loadCooldowns(prefs);
    final matched = findTriggerPlace(
      lat: lat,
      lng: lng,
      places: places,
      spend60dByPlace: spend60d,
      lastNotifiedMsByPlace: cooldowns,
      now: currentNow,
    );
    if (matched == null) return null;

    cooldowns[matched.placeId] = currentNow.millisecondsSinceEpoch;
    if (prefs != null) {
      await _saveCooldowns(prefs, cooldowns);
    }

    final budgetLine = weeklyRemainingBudget != null && weeklyRemainingBudget > 0
        ? 'Ngân sách tuần còn ${_formatCompact(weeklyRemainingBudget)} $currencySymbol.'
        : 'Cân nhắc nhẹ trước khi chi tại đây nhé.';
    final body = 'Bạn vừa ghé ${matched.name}. $budgetLine';

    if (notifyOverride != null) {
      await notifyOverride(matched.name, body);
      return matched;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final id = 9800 + (math.max(0, matched.placeId.hashCode) % 150);
        await flutterLocalNotificationsPlugin.show(
          id,
          'Nhắc nhẹ tại ${matched.name}',
          body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'ezwallet_finamap_nudge',
              'Nhắc chi tiêu theo địa điểm',
              channelDescription:
                  'Thông báo nhẹ khi bạn ghé quán quen hoặc nơi hay chi tiêu',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          ),
          payload: 'finamap_nudge:${matched.placeId}',
        );
      } catch (_) {}
    }
    return matched;
  }

  static String _formatCompact(double amount) {
    final abs = amount.abs();
    if (abs >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}tr';
    }
    if (abs >= 1000) {
      return '${(amount / 1000).round()}k';
    }
    return amount.round().toString();
  }
}

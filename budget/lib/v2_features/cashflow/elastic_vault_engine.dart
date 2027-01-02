import 'dart:convert';
import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:flutter/foundation.dart';

const String kElasticVaultPluginId = 'elastic-income-jars';

enum IncomeRegime { lean, baseline, surplus }

@immutable
class ElasticVaultAllocation {
  final String key;
  final String name;
  final String role; // essential | reserve | tax | growth
  final int percent;
  final int amountVnd;

  const ElasticVaultAllocation({
    required this.key,
    required this.name,
    required this.role,
    required this.percent,
    required this.amountVnd,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'key': key,
        'name': name,
        'role': role,
        'percent': percent,
        'amountVnd': amountVnd,
      };
}

@immutable
class ElasticVaultPlan {
  final IncomeRegime regime;
  final double avgMonthlyIncome;
  final double minMonthlyIncome;
  final double maxMonthlyIncome;
  final double cvPercent;
  final int targetPayoutVnd;
  final List<ElasticVaultAllocation> allocations;

  const ElasticVaultPlan({
    required this.regime,
    required this.avgMonthlyIncome,
    required this.minMonthlyIncome,
    required this.maxMonthlyIncome,
    required this.cvPercent,
    required this.targetPayoutVnd,
    required this.allocations,
  });

  Map<String, dynamic> toToolJson() => <String, dynamic>{
        'regime': regime.name,
        'avgMonthlyIncome': avgMonthlyIncome.round(),
        'minMonthlyIncome': minMonthlyIncome.round(),
        'maxMonthlyIncome': maxMonthlyIncome.round(),
        'cvPercent': cvPercent.round(),
        'targetPayoutVnd': targetPayoutVnd,
        'allocations': allocations.map((a) => a.toJson()).toList(growable: false),
      };
}

/// Pure 0-token engine mirroring the `elastic-income-jars` plugin logic for
/// AI Copilot tool calls and VoiceIntentRouter.
class ElasticVaultEngine {
  const ElasticVaultEngine._();

  static const List<({String key, String name, String role, int basePct})>
      defaultVaults = [
    (key: 'essential', name: 'Thiết yếu', role: 'essential', basePct: 55),
    (key: 'emergency', name: 'Dự phòng', role: 'reserve', basePct: 20),
    (key: 'tax', name: 'Thuế & Nghĩa vụ', role: 'tax', basePct: 10),
    (key: 'invest', name: 'Đầu tư & Mục tiêu', role: 'growth', basePct: 15),
  ];

  static Future<ElasticVaultPlan> computePlan(
    FinanceDatabase db, {
    int? payoutOverrideVnd,
    DateTime? now,
  }) async {
    final refNow = now ?? DateTime.now();
    final cutoff = refNow.subtract(const Duration(days: 90));

    // Load custom vault ratios if user configured the plugin
    List<({String key, String name, String role, int basePct})> vaults =
        List.of(defaultVaults);
    final rawCfg = await db.getPluginStorageValue(
      kElasticVaultPluginId,
      'vault_config',
    );
    if (rawCfg != null) {
      try {
        final decoded = jsonDecode(rawCfg);
        final list = (decoded is Map<String, dynamic>) ? decoded['vaults'] : null;
        if (list is List && list.length >= 2) {
          vaults = [
            for (final item in list)
              if (item is Map)
                (
                  key: (item['key']?.toString() ?? 'vault'),
                  name: (item['name']?.toString() ?? 'Quỹ'),
                  role: (item['role']?.toString() ?? 'growth'),
                  basePct: (item['basePct'] as num?)?.round() ?? 0,
                ),
          ];
        }
      } catch (_) {}
    }

    final txs = await db.select(db.transactions).get();
    final buckets = <double>[0, 0, 0];
    double latestIncome = 0;
    DateTime? latestDate;

    for (final tx in txs) {
      if (!tx.income || !tx.paid) continue;
      if (tx.pairedTransactionFk != null && tx.pairedTransactionFk!.isNotEmpty) {
        continue;
      }
      if (tx.dateCreated.isBefore(cutoff) || tx.dateCreated.isAfter(refNow)) {
        continue;
      }
      final amt = tx.amount.abs();
      if (amt <= 0) continue;
      if (latestDate == null || tx.dateCreated.isAfter(latestDate)) {
        latestDate = tx.dateCreated;
        latestIncome = amt;
      }
      final ageDays = refNow.difference(tx.dateCreated).inDays;
      final idx = ageDays < 30 ? 0 : (ageDays < 60 ? 1 : 2);
      buckets[idx] += amt;
    }

    final nonZero = buckets.where((v) => v > 0).toList(growable: false);
    double avg = 0, minV = 0, maxV = 0, cv = 0;
    if (nonZero.isNotEmpty) {
      avg = nonZero.reduce((a, b) => a + b) / nonZero.length;
      minV = nonZero.reduce(math.min);
      maxV = nonZero.reduce(math.max);
      final variance = nonZero
              .map((v) => math.pow(v - avg, 2))
              .reduce((a, b) => a + b) /
          nonZero.length;
      cv = avg > 0 ? (math.sqrt(variance) / avg) * 100 : 0;
    }

    final targetPayout = (payoutOverrideVnd != null && payoutOverrideVnd > 0)
        ? payoutOverrideVnd
        : (latestIncome > 0 ? latestIncome.round() : avg.round());

    return buildPlanFromStats(
      vaults: vaults,
      payoutVnd: targetPayout,
      avgMonthlyIncome: avg,
      minMonthlyIncome: minV,
      maxMonthlyIncome: maxV,
      cvPercent: cv,
    );
  }

  /// Pure deterministic calculator used by both production code and unit tests.
  static ElasticVaultPlan buildPlanFromStats({
    List<({String key, String name, String role, int basePct})> vaults =
        defaultVaults,
    required int payoutVnd,
    required double avgMonthlyIncome,
    double minMonthlyIncome = 0,
    double maxMonthlyIncome = 0,
    double cvPercent = 0,
  }) {
    final IncomeRegime regime;
    if (avgMonthlyIncome <= 0 || payoutVnd <= 0) {
      regime = IncomeRegime.baseline;
    } else {
      final ratio = payoutVnd / avgMonthlyIncome;
      if (ratio < 0.85) {
        regime = IncomeRegime.lean;
      } else if (ratio > 1.15) {
        regime = IncomeRegime.surplus;
      } else {
        regime = IncomeRegime.baseline;
      }
    }

    final mutable = [
      for (final v in vaults)
        <String, dynamic>{
          'key': v.key,
          'name': v.name,
          'role': v.role,
          'pct': v.basePct,
        },
    ];

    int findByRole(String role) =>
        mutable.indexWhere((m) => m['role'] == role);

    final essIdx = findByRole('essential') >= 0 ? findByRole('essential') : 0;
    final resIdx = findByRole('reserve');
    final groIdx = findByRole('growth');

    if (regime == IncomeRegime.lean) {
      final int takeG = groIdx >= 0 ? math.min(mutable[groIdx]['pct'] as int, 8) : 0;
      final int takeR =
          resIdx >= 0 ? math.min(mutable[resIdx]['pct'] as int, 15 - takeG) : 0;
      if (groIdx >= 0) mutable[groIdx]['pct'] = (mutable[groIdx]['pct'] as int) - takeG;
      if (resIdx >= 0) mutable[resIdx]['pct'] = (mutable[resIdx]['pct'] as int) - takeR;
      mutable[essIdx]['pct'] = (mutable[essIdx]['pct'] as int) + takeG + takeR;
    } else if (regime == IncomeRegime.surplus) {
      final int essPct = mutable[essIdx]['pct'] as int;
      final int give = math.min(math.max(essPct - 30, 0), 15);
      final int toR = (give * 0.55).round();
      final int toG = give - toR;
      mutable[essIdx]['pct'] = essPct - give;
      if (resIdx >= 0) mutable[resIdx]['pct'] = (mutable[resIdx]['pct'] as int) + toR;
      if (groIdx >= 0) mutable[groIdx]['pct'] = (mutable[groIdx]['pct'] as int) + toG;
    }

    final sum = mutable.fold<int>(0, (a, m) => a + (m['pct'] as int));
    if (sum != 100 && mutable.isNotEmpty) {
      mutable[0]['pct'] = (mutable[0]['pct'] as int) + (100 - sum);
    }

    return ElasticVaultPlan(
      regime: regime,
      avgMonthlyIncome: avgMonthlyIncome,
      minMonthlyIncome: minMonthlyIncome,
      maxMonthlyIncome: maxMonthlyIncome,
      cvPercent: cvPercent,
      targetPayoutVnd: payoutVnd,
      allocations: [
        for (final m in mutable)
          ElasticVaultAllocation(
            key: m['key'] as String,
            name: m['name'] as String,
            role: m['role'] as String,
            percent: m['pct'] as int,
            amountVnd: ((payoutVnd * (m['pct'] as int)) / 100).round(),
          ),
      ],
    );
  }
}

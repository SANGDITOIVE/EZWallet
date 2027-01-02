import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

enum SubscriptionFindingKind {
  shadow,
  priceCreep,
  overlap,
}

@immutable
class SubscriptionFinding {
  final String id;
  final SubscriptionFindingKind kind;
  final String serviceName;
  final String clusterKey;
  final String cadence; // 'weekly' | 'monthly' | 'yearly'
  final double latestAmount;
  final double previousAmount;
  final double priceDeltaPct;
  final double monthlyEquivalent;
  final double annualizedCost;
  final int occurrenceCount;
  final DateTime lastDate;
  final String reasonVi;
  final String reasonEn;
  final List<String> txIds;
  final String cancelGuideKey;

  const SubscriptionFinding({
    required this.id,
    required this.kind,
    required this.serviceName,
    this.clusterKey = '',
    this.cadence = 'monthly',
    required this.latestAmount,
    this.previousAmount = 0,
    this.priceDeltaPct = 0,
    required this.monthlyEquivalent,
    required this.annualizedCost,
    required this.occurrenceCount,
    required this.lastDate,
    required this.reasonVi,
    required this.reasonEn,
    this.txIds = const [],
    this.cancelGuideKey = 'generic',
  });

  String reason(AiCopilotL10n l) => l.isVi ? reasonVi : reasonEn;

  Map<String, dynamic> toCompactJson() => {
        'id': id,
        'kind': kind.name,
        'service': serviceName,
        'cadence': cadence,
        'latestAmount': (latestAmount * 100).round() / 100,
        if (previousAmount > 0)
          'previousAmount': (previousAmount * 100).round() / 100,
        if (priceDeltaPct != 0)
          'priceDeltaPct': (priceDeltaPct * 10).round() / 10,
        'monthly': (monthlyEquivalent * 100).round() / 100,
        'annual': (annualizedCost * 100).round() / 100,
        'count': occurrenceCount,
        'lastDate':
            '${lastDate.year}-${lastDate.month.toString().padLeft(2, '0')}-${lastDate.day.toString().padLeft(2, '0')}',
        'cancelGuideKey': cancelGuideKey,
      };
}

@immutable
class TrackedSubscriptionSummary {
  final String key;
  final String name;
  final String cadence;
  final double monthlyEquivalent;
  final double annualizedCost;
  final DateTime lastDate;
  final String clusterKey;
  final String cancelGuideKey;

  const TrackedSubscriptionSummary({
    required this.key,
    required this.name,
    required this.cadence,
    required this.monthlyEquivalent,
    required this.annualizedCost,
    required this.lastDate,
    required this.clusterKey,
    required this.cancelGuideKey,
  });

  Map<String, dynamic> toCompactJson() => {
        'name': name,
        'cadence': cadence,
        'monthly': (monthlyEquivalent * 100).round() / 100,
        'annual': (annualizedCost * 100).round() / 100,
        if (clusterKey.isNotEmpty) 'cluster': clusterKey,
        'cancelGuideKey': cancelGuideKey,
      };
}

@immutable
class SubscriptionAuditReport {
  final int lookbackDays;
  final int trackedCount;
  final double monthlyBurn;
  final double annualizedBurn;
  final List<TrackedSubscriptionSummary> tracked;
  final List<SubscriptionFinding> findings;
  final Set<String> validTxIds;

  const SubscriptionAuditReport({
    required this.lookbackDays,
    required this.trackedCount,
    required this.monthlyBurn,
    required this.annualizedBurn,
    required this.tracked,
    required this.findings,
    required this.validTxIds,
  });

  List<SubscriptionFinding> get shadowFindings =>
      findings.where((f) => f.kind == SubscriptionFindingKind.shadow).toList();
  List<SubscriptionFinding> get priceCreepFindings =>
      findings.where((f) => f.kind == SubscriptionFindingKind.priceCreep).toList();
  List<SubscriptionFinding> get overlapFindings =>
      findings.where((f) => f.kind == SubscriptionFindingKind.overlap).toList();

  Map<String, dynamic> toCompactJson() => {
        'lookbackDays': lookbackDays,
        'trackedCount': trackedCount,
        'monthlyBurn': (monthlyBurn * 100).round() / 100,
        'annualizedBurn': (annualizedBurn * 100).round() / 100,
        'shadowCount': shadowFindings.length,
        'priceCreepCount': priceCreepFindings.length,
        'overlapCount': overlapFindings.length,
        'tracked': tracked.take(12).map((t) => t.toCompactJson()).toList(),
        'findings': findings.take(12).map((f) => f.toCompactJson()).toList(),
      };
}

/// Pure 0-token Subscription Audit engine over the last [lookbackDays] days:
/// - Detects untracked shadow subscriptions (~7d / ~30d cadence)
/// - Detects >= 10% price creep between consecutive recurring charges
/// - Detects overlapping services within the same functional cluster
/// - Computes monthly & annualized burn + local VI/EN cancel guides
class AiSubscriptionAuditEngine {
  AiSubscriptionAuditEngine._();

  static const Map<String, List<String>> _clusterKeywords = {
    'video': ['netflix', 'youtube', 'disney', 'vieon', 'fpt play', 'galaxy play', 'tv360', 'hbo', 'prime video', 'bilibili'],
    'music': ['spotify', 'apple music', 'tidal', 'soundcloud', 'zing mp3', 'nhaccuatui', 'deezer'],
    'cloud': ['icloud', 'google one', 'dropbox', 'onedrive', 'mega', 'gdrive'],
    'ai': ['chatgpt', 'openai', 'claude', 'anthropic', 'gemini', 'midjourney', 'copilot', 'perplexity', 'cursor'],
    'creative': ['adobe', 'photoshop', 'canva', 'figma', 'capcut', 'notion'],
    'fitness': ['gym', 'california', 'elite fitness', 'strava', 'yoga', 'pilates'],
  };

  static const Map<String, List<String>> _clusterLabelsVi = {
    'video': ['Xem phim / video'],
    'music': ['Nghe nhạc'],
    'cloud': ['Lưu trữ đám mây'],
    'ai': ['Công cụ AI'],
    'creative': ['Thiết kế & năng suất'],
    'fitness': ['Thể thao & gym'],
  };

  static const Map<String, List<String>> _clusterLabelsEn = {
    'video': ['Video streaming'],
    'music': ['Music streaming'],
    'cloud': ['Cloud storage'],
    'ai': ['AI tools'],
    'creative': ['Creative & productivity'],
    'fitness': ['Fitness'],
  };

  static double _safeRatio(
    AllWallets allWallets,
    String walletFk,
    Map<String, dynamic> settings,
  ) {
    if (allWallets.list.isEmpty) return 1.0;
    try {
      return amountRatioToPrimaryCurrencyGivenPk(
        allWallets,
        walletFk,
        appStateSettingsPassed: settings,
      );
    } catch (_) {
      return 1.0;
    }
  }

  static String normalizeTitle(String raw) {
    var s = raw.toLowerCase().trim();
    s = s
        .replaceAll(RegExp(r'\b(thanh toan|thanh toán|hoa don|hóa đơn|phi|phí|gia han|gia hạn|auto|pay|bill|subscription|sub|plan|monthly|yearly|thang|tháng)\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}[/-]\d{1,4}\b'), ' ')
        .replaceAll(RegExp(r'[^a-z0-9\p{L}\s]+', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return s;
  }

  static String detectCluster(String name) {
    final lower = name.toLowerCase();
    for (final entry in _clusterKeywords.entries) {
      for (final kw in entry.value) {
        if (lower.contains(kw)) return entry.key;
      }
    }
    return '';
  }

  static String detectCancelGuideKey(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('youtube')) return 'youtube';
    if (lower.contains('spotify')) return 'spotify';
    if (lower.contains('netflix')) return 'netflix';
    if (lower.contains('icloud') || lower.contains('apple')) return 'apple';
    if (lower.contains('google one') || lower.contains('google')) return 'google_one';
    if (lower.contains('chatgpt') || lower.contains('openai')) return 'chatgpt';
    if (lower.contains('claude') || lower.contains('anthropic')) return 'claude';
    if (lower.contains('adobe') || lower.contains('photoshop')) return 'adobe';
    return 'generic';
  }

  static ({String title, List<String> steps}) getCancelGuide(
    String guideKey, {
    required bool isVi,
  }) {
    if (isVi) {
      return switch (guideKey) {
        'youtube' => (
            title: 'Hủy YouTube Premium',
            steps: const [
              'Mở ứng dụng YouTube → chạm ảnh đại diện → Giao dịch mua và gói thành viên.',
              'Chọn YouTube Premium → Quản lý gói thành viên.',
              'Chọn Hủy kích hoạt / Hủy gói → xác nhận lý do.',
              'Nếu đăng ký qua Apple/Google Play, hủy trực tiếp trong mục Đăng ký của cửa hàng.',
            ],
          ),
        'spotify' => (
            title: 'Hủy Spotify Premium',
            steps: const [
              'Truy cập spotify.com/account trên trình duyệt.',
              'Vào mục Gói của bạn → Thay đổi gói.',
              'Cuộn xuống chọn Hủy Premium → Tiếp tục hủy.',
            ],
          ),
        'netflix' => (
            title: 'Hủy Netflix',
            steps: const [
              'Mở netflix.com → Tài khoản → Tư cách thành viên & Thanh toán.',
              'Nhấn Hủy tư cách thành viên → Hoàn tất việc hủy.',
            ],
          ),
        'apple' => (
            title: 'Hủy gói Apple / iCloud',
            steps: const [
              'Mở Cài đặt trên iPhone/iPad → chạm tên Apple ID ở đầu.',
              'Chọn Đăng ký (Subscriptions) → chọn gói muốn hủy.',
              'Nhấn Hủy đăng ký và xác nhận.',
            ],
          ),
        'google_one' => (
            title: 'Hủy Google One',
            steps: const [
              'Mở Google Play hoặc one.google.com → Gói thành viên.',
              'Chọn Thay đổi gói → Hủy gói thành viên.',
            ],
          ),
        'chatgpt' => (
            title: 'Hủy ChatGPT Plus',
            steps: const [
              'Mở chatgpt.com → ảnh đại diện → Cài đặt → Đăng ký.',
              'Chọn Quản lý → Hủy gói (nếu mua qua App Store/Play Store, hủy tại cửa hàng).',
            ],
          ),
        'claude' => (
            title: 'Hủy Claude Pro',
            steps: const [
              'Mở claude.ai → ảnh đại diện → Cài đặt → Thanh toán.',
              'Chọn Hủy đăng ký và xác nhận.',
            ],
          ),
        'adobe' => (
            title: 'Hủy Adobe Creative Cloud',
            steps: const [
              'Đăng nhập account.adobe.com/plans.',
              'Chọn Quản lý gói → Hủy gói của bạn.',
              'Lưu ý kiểm tra phí hủy sớm nếu đang dùng gói năm trả theo tháng.',
            ],
          ),
        _ => (
            title: 'Hướng dẫn hủy gói định kỳ',
            steps: const [
              'Kiểm tra Google Play → Đăng ký hoặc Apple ID → Subscriptions.',
              'Hoặc đăng nhập website dịch vụ → Cài đặt → Thanh toán / Gói.',
              'Tắt tự động gia hạn và lưu lại ảnh xác nhận đã hủy.',
            ],
          ),
      };
    }

    return switch (guideKey) {
      'youtube' => (
          title: 'Cancel YouTube Premium',
          steps: const [
            'Open YouTube → Profile picture → Purchases and memberships.',
            'Select YouTube Premium → Manage membership.',
            'Tap Deactivate / Cancel and confirm.',
            'If billed via Apple or Google Play, cancel in the store Subscriptions menu.',
          ],
        ),
      'spotify' => (
          title: 'Cancel Spotify Premium',
          steps: const [
            'Go to spotify.com/account in a browser.',
            'Open Your plan → Change plan.',
            'Scroll down to Cancel Premium and confirm.',
          ],
        ),
      'netflix' => (
          title: 'Cancel Netflix',
          steps: const [
            'Open netflix.com → Account → Membership & Billing.',
            'Tap Cancel Membership → Finish Cancellation.',
          ],
        ),
      'apple' => (
          title: 'Cancel Apple / iCloud',
          steps: const [
            'Open iPhone/iPad Settings → tap your Apple ID.',
            'Go to Subscriptions → choose the active plan.',
            'Tap Cancel Subscription and confirm.',
          ],
        ),
      'google_one' => (
          title: 'Cancel Google One',
          steps: const [
            'Open Google Play or one.google.com → Membership.',
            'Select Change plan → Cancel membership.',
          ],
        ),
      'chatgpt' => (
          title: 'Cancel ChatGPT Plus',
          steps: const [
            'Open chatgpt.com → Profile → Settings → Subscription.',
            'Click Manage → Cancel plan (or cancel via App Store/Google Play).',
          ],
        ),
      'claude' => (
          title: 'Cancel Claude Pro',
          steps: const [
            'Open claude.ai → Profile → Settings → Billing.',
            'Click Cancel subscription and confirm.',
          ],
        ),
      'adobe' => (
          title: 'Cancel Adobe Creative Cloud',
          steps: const [
            'Sign in at account.adobe.com/plans.',
            'Click Manage plan → Cancel your plan.',
            'Watch for early-termination fees on annual-billed-monthly plans.',
          ],
        ),
      _ => (
          title: 'How to cancel a subscription',
          steps: const [
            'Check Google Play → Subscriptions or Apple ID → Subscriptions.',
            'Or sign in to the service website → Settings → Billing / Plan.',
            'Turn off auto-renew and keep a screenshot of the cancellation.',
          ],
        ),
    };
  }

  static double _cadenceToMonthly(double amount, String cadence) => switch (cadence) {
        'weekly' => amount * (52.0 / 12.0),
        'yearly' => amount / 12.0,
        _ => amount,
      };

  static bool _isTrackedSubscription(Transaction tx) =>
      tx.type == TransactionSpecialType.subscription ||
      tx.type == TransactionSpecialType.repetitive;

  static Future<SubscriptionAuditReport> audit(
    FinanceDatabase db,
    AllWallets allWallets, {
    int lookbackDays = 180,
    DateTime? now,
    Map<String, dynamic>? settings,
  }) async {
    final currentNow = now ?? DateTime.now();
    final cutoff = currentNow.subtract(Duration(days: lookbackDays));
    Map<String, dynamic> resolvedSettings = settings ?? const <String, dynamic>{};
    if (settings == null) {
      try {
        resolvedSettings = appStateSettings;
      } catch (_) {}
    }

    final allTxs = await db.select(db.transactions).get();
    final paidExpenses = allTxs
        .where((tx) =>
            !tx.income &&
            tx.categoryFk != '0' &&
            !tx.skipPaid &&
            tx.pairedTransactionFk == null &&
            tx.dateCreated.isAfter(cutoff) &&
            !tx.dateCreated.isAfter(currentNow.add(const Duration(days: 1))))
        .toList();

    final validTxIds = <String>{};
    final trackedByKey = <String, List<Transaction>>{};
    final untrackedByKey = <String, List<Transaction>>{};

    for (final tx in paidExpenses) {
      final norm = normalizeTitle(tx.name);
      if (norm.length < 2) continue;
      final isTracked = _isTrackedSubscription(tx);
      if (!isTracked && !tx.paid) continue;
      final map = isTracked ? trackedByKey : untrackedByKey;
      map.putIfAbsent(norm, () => <Transaction>[]).add(tx);
      validTxIds.add(tx.transactionPk);
    }

    final trackedSummaries = <TrackedSubscriptionSummary>[];
    final findings = <SubscriptionFinding>[];
    final clusterServices = <String, List<({String name, double monthly})>>{};

    // 1. Tracked subscriptions & price creep check
    for (final entry in trackedByKey.entries) {
      final list = entry.value..sort((a, b) => a.dateCreated.compareTo(b.dateCreated));
      final latest = list.last;
      final latestAmt = latest.amount.abs() * _safeRatio(allWallets, latest.walletFk, resolvedSettings);
      final cadence = _inferCadence(list);
      final monthly = _cadenceToMonthly(latestAmt, cadence);
      final annual = monthly * 12;
      final displayName = latest.name.trim().isNotEmpty ? latest.name.trim() : entry.key;
      final cluster = detectCluster(displayName);
      final guideKey = detectCancelGuideKey(displayName);

      trackedSummaries.add(
        TrackedSubscriptionSummary(
          key: entry.key,
          name: displayName,
          cadence: cadence,
          monthlyEquivalent: monthly,
          annualizedCost: annual,
          lastDate: latest.dateCreated,
          clusterKey: cluster,
          cancelGuideKey: guideKey,
        ),
      );
      if (cluster.isNotEmpty) {
        clusterServices
            .putIfAbsent(cluster, () => [])
            .add((name: displayName, monthly: monthly));
      }

      final paidOnly = list.where((t) => t.paid).toList();
      if (paidOnly.length >= 2) {
        final prev = paidOnly[paidOnly.length - 2];
        final cur = paidOnly.last;
        final prevAmt = prev.amount.abs() * _safeRatio(allWallets, prev.walletFk, resolvedSettings);
        final curAmt = cur.amount.abs() * _safeRatio(allWallets, cur.walletFk, resolvedSettings);
        if (prevAmt > 0 && curAmt > prevAmt) {
          final pct = ((curAmt - prevAmt) / prevAmt) * 100.0;
          if (pct >= 10.0) {
            findings.add(
              SubscriptionFinding(
                id: 'sub_creep_${entry.key}',
                kind: SubscriptionFindingKind.priceCreep,
                serviceName: displayName,
                clusterKey: cluster,
                cadence: cadence,
                latestAmount: curAmt,
                previousAmount: prevAmt,
                priceDeltaPct: pct,
                monthlyEquivalent: monthly,
                annualizedCost: annual,
                occurrenceCount: paidOnly.length,
                lastDate: cur.dateCreated,
                reasonVi: 'Tăng ${pct.toStringAsFixed(0)}% so với kỳ trước.',
                reasonEn: 'Up ${pct.toStringAsFixed(0)}% vs previous bill.',
                txIds: [prev.transactionPk, cur.transactionPk],
                cancelGuideKey: guideKey,
              ),
            );
          }
        }
      }
    }

    // 2. Shadow subscriptions (untracked recurring ~7d or ~30d) + price creep
    for (final entry in untrackedByKey.entries) {
      if (trackedByKey.containsKey(entry.key)) continue;
      final list = entry.value..sort((a, b) => a.dateCreated.compareTo(b.dateCreated));
      if (list.length < 2) continue;

      final cadence = _detectShadowCadence(list);
      if (cadence == null) continue;

      // Check amount consistency (within 35% tolerance so price creep still matches)
      final amts = list
          .map((t) => t.amount.abs() * _safeRatio(allWallets, t.walletFk, resolvedSettings))
          .where((a) => a > 0)
          .toList();
      if (amts.length < 2) continue;
      final medianAmt = _median(amts);
      final consistent = amts.every((a) => (a - medianAmt).abs() <= medianAmt * 0.35);
      if (!consistent) continue;

      final latest = list.last;
      final prev = list[list.length - 2];
      final latestAmt = amts.last;
      final prevAmt = amts[amts.length - 2];
      final monthly = _cadenceToMonthly(latestAmt, cadence);
      final annual = monthly * 12;
      final displayName = latest.name.trim().isNotEmpty ? latest.name.trim() : entry.key;
      final cluster = detectCluster(displayName);
      final guideKey = detectCancelGuideKey(displayName);
      final cadenceVi = cadence == 'weekly' ? 'hằng tuần' : 'hằng tháng';
      final cadenceEn = cadence == 'weekly' ? 'weekly' : 'monthly';

      findings.add(
        SubscriptionFinding(
          id: 'sub_shadow_${entry.key}',
          kind: SubscriptionFindingKind.shadow,
          serviceName: displayName,
          clusterKey: cluster,
          cadence: cadence,
          latestAmount: latestAmt,
          previousAmount: prevAmt,
          priceDeltaPct: prevAmt > 0 ? ((latestAmt - prevAmt) / prevAmt) * 100.0 : 0,
          monthlyEquivalent: monthly,
          annualizedCost: annual,
          occurrenceCount: list.length,
          lastDate: latest.dateCreated,
          reasonVi: 'Lặp $cadenceVi (${list.length} lần), chưa gắn gói định kỳ.',
          reasonEn: 'Repeats $cadenceEn (${list.length}x), not tracked.',
          txIds: list.map((t) => t.transactionPk).toList(),
          cancelGuideKey: guideKey,
        ),
      );

      if (cluster.isNotEmpty) {
        clusterServices
            .putIfAbsent(cluster, () => [])
            .add((name: displayName, monthly: monthly));
      }

      if (prevAmt > 0 && latestAmt > prevAmt) {
        final pct = ((latestAmt - prevAmt) / prevAmt) * 100.0;
        if (pct >= 10.0) {
          findings.add(
            SubscriptionFinding(
              id: 'sub_creep_${entry.key}',
              kind: SubscriptionFindingKind.priceCreep,
              serviceName: displayName,
              clusterKey: cluster,
              cadence: cadence,
              latestAmount: latestAmt,
              previousAmount: prevAmt,
              priceDeltaPct: pct,
              monthlyEquivalent: monthly,
              annualizedCost: annual,
              occurrenceCount: list.length,
              lastDate: latest.dateCreated,
              reasonVi: 'Tăng ${pct.toStringAsFixed(0)}% so với lần trừ trước.',
              reasonEn: 'Up ${pct.toStringAsFixed(0)}% vs previous charge.',
              txIds: [prev.transactionPk, latest.transactionPk],
              cancelGuideKey: guideKey,
            ),
          );
        }
      }
    }

    // 3. Overlapping services in the same cluster
    for (final entry in clusterServices.entries) {
      final uniqueNames = <String>{};
      final items = <({String name, double monthly})>[];
      for (final item in entry.value) {
        final k = normalizeTitle(item.name);
        if (uniqueNames.add(k)) items.add(item);
      }
      if (items.length < 2) continue;
      final totalMonthly = items.fold<double>(0, (s, e) => s + e.monthly);
      final labelVi = (_clusterLabelsVi[entry.key] ?? [entry.key]).first;
      final labelEn = (_clusterLabelsEn[entry.key] ?? [entry.key]).first;
      final names = items.map((e) => e.name).join(', ');
      findings.add(
        SubscriptionFinding(
          id: 'sub_overlap_${entry.key}',
          kind: SubscriptionFindingKind.overlap,
          serviceName: '$labelVi ($names)',
          clusterKey: entry.key,
          cadence: 'monthly',
          latestAmount: totalMonthly,
          monthlyEquivalent: totalMonthly,
          annualizedCost: totalMonthly * 12,
          occurrenceCount: items.length,
          lastDate: currentNow,
          reasonVi: 'Có ${items.length} dịch vụ trùng nhóm $labelVi.',
          reasonEn: '${items.length} overlapping $labelEn services.',
          cancelGuideKey: detectCancelGuideKey(items.first.name),
        ),
      );
    }

    final trackedMonthly =
        trackedSummaries.fold<double>(0, (s, t) => s + t.monthlyEquivalent);
    final shadowMonthly = findings
        .where((f) => f.kind == SubscriptionFindingKind.shadow)
        .fold<double>(0, (s, f) => s + f.monthlyEquivalent);
    final totalMonthly = trackedMonthly + shadowMonthly;

    return SubscriptionAuditReport(
      lookbackDays: lookbackDays,
      trackedCount: trackedSummaries.length,
      monthlyBurn: totalMonthly,
      annualizedBurn: totalMonthly * 12,
      tracked: trackedSummaries
        ..sort((a, b) => b.monthlyEquivalent.compareTo(a.monthlyEquivalent)),
      findings: findings,
      validTxIds: validTxIds,
    );
  }

  static String _inferCadence(List<Transaction> list) {
    final reocc = list.last.reoccurrence;
    if (reocc == BudgetReoccurence.weekly) return 'weekly';
    if (reocc == BudgetReoccurence.yearly) return 'yearly';
    if (list.length >= 2) {
      final detected = _detectShadowCadence(list);
      if (detected != null) return detected;
    }
    return 'monthly';
  }

  static String? _detectShadowCadence(List<Transaction> sorted) {
    final gaps = <int>[];
    for (var i = 1; i < sorted.length; i++) {
      final days = sorted[i].dateCreated.difference(sorted[i - 1].dateCreated).inDays;
      if (days > 0) gaps.add(days);
    }
    if (gaps.isEmpty) return null;
    final weeklyMatches = gaps.where((d) => d >= 6 && d <= 8).length;
    final monthlyMatches = gaps.where((d) => d >= 27 && d <= 33).length;
    if (monthlyMatches > 0 && monthlyMatches >= weeklyMatches) return 'monthly';
    if (weeklyMatches > 0) return 'weekly';
    return null;
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2.0;
  }

  /// Schedules a gentle local notification reminding the user to review or
  /// cancel [serviceName].
  static Future<bool> scheduleCancelReminder({
    required String serviceName,
    required bool isVi,
    DateTime? now,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final id = 9600 + (math.max(0, serviceName.hashCode) % 300);
      await flutterLocalNotificationsPlugin.show(
        id,
        isVi ? 'Nhắc xem lại gói định kỳ' : 'Subscription review reminder',
        isVi
            ? 'Kiểm tra và hủy nếu không còn dùng: $serviceName'
            : 'Review or cancel if unused: $serviceName',
        NotificationDetails(
          android: AndroidNotificationDetails(
            'ezwallet_subscription_audit',
            isVi ? 'Rà soát gói định kỳ' : 'Subscription Audit',
            channelDescription: isVi
                ? 'Nhắc hủy các gói đăng ký ít dùng'
                : 'Reminders to cancel unused subscriptions',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';

enum ChartGranularity { week, month, year }

class LedgerEntryView {
  final String id;
  final String title;
  final int amountMinor;
  final bool isIncome;
  final bool isTransfer;
  final bool isRefund;
  final String walletId;
  final String walletName;
  final String categoryId;
  final String categoryName;
  final DateTime occurredAt;
  final String note;

  const LedgerEntryView({
    required this.id,
    required this.title,
    required this.amountMinor,
    required this.isIncome,
    required this.isTransfer,
    required this.isRefund,
    required this.walletId,
    required this.walletName,
    required this.categoryId,
    required this.categoryName,
    required this.occurredAt,
    this.note = '',
  });
}

class WalletSummaryView {
  final String walletId;
  final String name;
  final int balanceMinor;

  const WalletSummaryView({
    required this.walletId,
    required this.name,
    required this.balanceMinor,
  });
}

class BudgetConfigView {
  final String budgetId;
  final String name;
  final int limitMinor;
  final DateTime startDate;
  final DateTime endDate;
  final List<String> walletFks;
  final List<String> categoryFks;
  final List<String> categoryFksExclude;
  final bool isIncomeBudget;
  final bool archived;

  const BudgetConfigView({
    required this.budgetId,
    required this.name,
    required this.limitMinor,
    required this.startDate,
    required this.endDate,
    this.walletFks = const [],
    this.categoryFks = const [],
    this.categoryFksExclude = const [],
    this.isIncomeBudget = false,
    this.archived = false,
  });
}

class CashflowBucket {
  final String label;
  final DateTime start;
  final DateTime end;
  final int incomeMinor;
  final int netExpenseMinor;
  final int refundMinor;
  final int netSavingsMinor;

  const CashflowBucket({
    required this.label,
    required this.start,
    required this.end,
    required this.incomeMinor,
    required this.netExpenseMinor,
    required this.refundMinor,
    required this.netSavingsMinor,
  });
}

class CategorySliceView {
  final String categoryId;
  final String categoryName;
  final int netExpenseMinor;
  final int previousPeriodMinor;
  final double sharePct;
  final double? changePct;
  final List<LedgerEntryView> transactions;

  const CategorySliceView({
    required this.categoryId,
    required this.categoryName,
    required this.netExpenseMinor,
    required this.previousPeriodMinor,
    required this.sharePct,
    required this.changePct,
    required this.transactions,
  });
}

class BudgetBulletView {
  final String budgetId;
  final String name;
  final int limitMinor;
  final int spentMinor;
  final int remainingMinor;
  final double progressRatio;
  final double expectedPaceRatio;
  final int elapsedDays;
  final int totalDays;
  final int remainingDays;
  final int burnRatePerDayMinor;
  final int safeDailyAllowanceMinor;
  final List<LedgerEntryView> transactions;

  const BudgetBulletView({
    required this.budgetId,
    required this.name,
    required this.limitMinor,
    required this.spentMinor,
    required this.remainingMinor,
    required this.progressRatio,
    required this.expectedPaceRatio,
    required this.elapsedDays,
    required this.totalDays,
    required this.remainingDays,
    required this.burnRatePerDayMinor,
    required this.safeDailyAllowanceMinor,
    required this.transactions,
  });
}

class HeatmapDayCell {
  final DateTime date;
  final int netExpenseMinor;
  final int count;
  final int intensityLevel; // 0..4
  final List<LedgerEntryView> transactions;

  const HeatmapDayCell({
    required this.date,
    required this.netExpenseMinor,
    required this.count,
    required this.intensityLevel,
    required this.transactions,
  });
}

class NetWorthPoint {
  final DateTime date;
  final String label;
  final int balanceMinor;

  const NetWorthPoint({
    required this.date,
    required this.label,
    required this.balanceMinor,
  });
}

class ChartsFilterState {
  final ChartGranularity granularity;
  final String? walletId;
  final String? categoryId;
  final DateTime anchorDate;

  const ChartsFilterState({
    this.granularity = ChartGranularity.month,
    this.walletId,
    this.categoryId,
    required this.anchorDate,
  });

  ChartsFilterState copyWith({
    ChartGranularity? granularity,
    String? walletId,
    bool clearWallet = false,
    String? categoryId,
    bool clearCategory = false,
    DateTime? anchorDate,
  }) {
    return ChartsFilterState(
      granularity: granularity ?? this.granularity,
      walletId: clearWallet ? null : (walletId ?? this.walletId),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      anchorDate: anchorDate ?? this.anchorDate,
    );
  }
}

class ChartsDashboardData {
  final int grossIncomeMinor;
  final int grossExpenseMinor;
  final int totalRefundMinor;
  final int netExpenseMinor;
  final int netSavingsMinor;
  final int unattributedRefundMinor;
  final List<WalletSummaryView> walletBalances;
  final List<CashflowBucket> cashflow;
  final List<CategorySliceView> categorySlices;
  final List<BudgetBulletView> budgets;
  final List<HeatmapDayCell> heatmapDays;
  final List<NetWorthPoint> netWorthSeries;
  final List<WalletSummaryView> availableWallets;
  final Map<String, String> availableCategories;

  const ChartsDashboardData({
    required this.grossIncomeMinor,
    required this.grossExpenseMinor,
    required this.totalRefundMinor,
    required this.netExpenseMinor,
    required this.netSavingsMinor,
    required this.unattributedRefundMinor,
    required this.walletBalances,
    required this.cashflow,
    required this.categorySlices,
    required this.budgets,
    required this.heatmapDays,
    required this.netWorthSeries,
    this.availableWallets = const [],
    this.availableCategories = const {},
  });
}

/// Pure accounting-correct analytics engine for Phase 6.
/// Rules:
/// 1. Internal transfers (`isTransfer`) NEVER inflate income or expense totals.
/// 2. Wallet balances and single-wallet Net Worth DO include transfers so each wallet is exact.
/// 3. Refunds (`isRefund`) deduct cleanly from gross expenses and matching category slices.
class V2AccountingEngine {
  const V2AccountingEngine._();

  static bool classifyIsTransfer({
    required String? pairedTransactionFk,
    required List<String>? budgetFksExclude,
  }) {
    return pairedTransactionFk != null ||
        (budgetFksExclude?.contains('transfer_excluded') ?? false);
  }

  static bool classifyIsRefund({
    required bool isTransfer,
    required bool isIncome,
    required String categoryFk,
    required String note,
    required List<String>? budgetFksExclude,
  }) {
    if (isTransfer || !isIncome) return false;
    return categoryFk == 'refund' ||
        note.startsWith('[Hoàn tiền]') ||
        (budgetFksExclude?.contains('refund_credit') ?? false);
  }

  static ChartsDashboardData compute({
    required List<LedgerEntryView> entries,
    required List<WalletSummaryView> wallets,
    required Map<String, String> categoryNames,
    required List<BudgetConfigView> budgets,
    required ChartsFilterState filter,
  }) {
    // 1. Live wallet balances across full ledger (INCLUDING transfers, ignoring period filter)
    final walletTotals = <String, int>{
      for (final w in wallets) w.walletId: 0,
    };
    final resolvedWalletNames = <String, String>{
      for (final w in wallets) w.walletId: w.name,
    };
    for (final tx in entries) {
      resolvedWalletNames.putIfAbsent(tx.walletId, () => tx.walletName);
      final delta = tx.isIncome ? tx.amountMinor : -tx.amountMinor;
      walletTotals[tx.walletId] = (walletTotals[tx.walletId] ?? 0) + delta;
    }
    final walletBalances = walletTotals.entries
        .map(
          (e) => WalletSummaryView(
            walletId: e.key,
            name: resolvedWalletNames[e.key] ?? e.key,
            balanceMinor: e.value,
          ),
        )
        .toList();

    final availableCategories = <String, String>{...categoryNames};
    for (final tx in entries) {
      if (!tx.isTransfer && !tx.isRefund) {
        availableCategories.putIfAbsent(tx.categoryId, () => tx.categoryName);
      }
    }

    // 2. Active & previous period bounds in local calendar space
    final anchorDay = DateTime(
      filter.anchorDate.year,
      filter.anchorDate.month,
      filter.anchorDate.day,
    );
    final (periodStart, periodEnd, prevStart, prevEnd) =
        _periodBounds(filter.granularity, anchorDay);

    bool matchesGlobalFilter(LedgerEntryView tx) {
      if (filter.walletId != null && tx.walletId != filter.walletId) {
        return false;
      }
      if (filter.categoryId != null && tx.categoryId != filter.categoryId) {
        return false;
      }
      return true;
    }

    bool inWindow(LedgerEntryView tx, DateTime start, DateTime end) {
      final local = tx.occurredAt.toLocal();
      return !local.isBefore(start) && !local.isAfter(end);
    }

    final filteredNonTransfer = entries
        .where((tx) => !tx.isTransfer && matchesGlobalFilter(tx))
        .toList();

    final currentPeriodTxs = filteredNonTransfer
        .where((tx) => inWindow(tx, periodStart, periodEnd))
        .toList();
    final prevPeriodTxs = filteredNonTransfer
        .where((tx) => inWindow(tx, prevStart, prevEnd))
        .toList();

    // 3. Period KPI summary
    final periodSummary = _summarizeExpenseIncome(currentPeriodTxs);
    final netSavingsMinor =
        periodSummary.incomeMinor - periodSummary.netExpenseMinor;

    // 4. Cashflow series
    final bucketDefs = _buildBuckets(filter.granularity, anchorDay);
    final cashflow = <CashflowBucket>[];
    for (final b in bucketDefs) {
      final bTxs = filteredNonTransfer
          .where((tx) => inWindow(tx, b.start, b.end))
          .toList();
      final s = _summarizeExpenseIncome(bTxs);
      cashflow.add(
        CashflowBucket(
          label: b.label,
          start: b.start,
          end: b.end,
          incomeMinor: s.incomeMinor,
          netExpenseMinor: s.netExpenseMinor,
          refundMinor: s.refundMinor,
          netSavingsMinor: s.incomeMinor - s.netExpenseMinor,
        ),
      );
    }

    // 5. Category Donut slices + period-over-period % + unattributed refunds
    final catMap = <String, _CategoryAcc>{};
    var unattributedRefundMinor = 0;

    for (final tx in currentPeriodTxs) {
      if (tx.isRefund) {
        if (tx.categoryId == 'refund' || tx.categoryId.isEmpty) {
          unattributedRefundMinor += tx.amountMinor;
        } else {
          final acc = catMap.putIfAbsent(
            tx.categoryId,
            () => _CategoryAcc(
              tx.categoryId,
              availableCategories[tx.categoryId] ?? tx.categoryName,
            ),
          );
          acc.refundMinor += tx.amountMinor;
          acc.transactions.add(tx);
        }
      } else if (!tx.isIncome) {
        final acc = catMap.putIfAbsent(
          tx.categoryId,
          () => _CategoryAcc(
            tx.categoryId,
            availableCategories[tx.categoryId] ?? tx.categoryName,
          ),
        );
        acc.grossExpenseMinor += tx.amountMinor;
        acc.transactions.add(tx);
      }
    }

    final prevCatTotals = <String, int>{};
    final prevCatRefunds = <String, int>{};
    for (final tx in prevPeriodTxs) {
      if (tx.isRefund && tx.categoryId != 'refund' && tx.categoryId.isNotEmpty) {
        prevCatRefunds[tx.categoryId] =
            (prevCatRefunds[tx.categoryId] ?? 0) + tx.amountMinor;
      } else if (!tx.isRefund && !tx.isIncome) {
        prevCatTotals[tx.categoryId] =
            (prevCatTotals[tx.categoryId] ?? 0) + tx.amountMinor;
      }
    }

    final rawSlices = <_CategoryAcc>[];
    var slicePositiveSum = 0;
    for (final acc in catMap.values) {
      final net = math.max(0, acc.grossExpenseMinor - acc.refundMinor);
      if (net <= 0) continue;
      acc.netMinor = net;
      slicePositiveSum += net;
      rawSlices.add(acc);
    }
    rawSlices.sort((a, b) => b.netMinor.compareTo(a.netMinor));

    final categorySlices = rawSlices.map((acc) {
      final prevNet = math.max(
        0,
        (prevCatTotals[acc.categoryId] ?? 0) -
            (prevCatRefunds[acc.categoryId] ?? 0),
      );
      double? changePct;
      if (prevNet > 0) {
        changePct = ((acc.netMinor - prevNet) / prevNet) * 100.0;
      } else if (acc.netMinor > 0) {
        changePct = null;
      }
      final sortedTxs = [...acc.transactions]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      return CategorySliceView(
        categoryId: acc.categoryId,
        categoryName: acc.categoryName,
        netExpenseMinor: acc.netMinor,
        previousPeriodMinor: prevNet,
        sharePct: slicePositiveSum > 0
            ? (acc.netMinor / slicePositiveSum) * 100.0
            : 0.0,
        changePct: changePct,
        transactions: sortedTxs,
      );
    }).toList();

    // 6. Budget bullet progress & burn rate
    final budgetViews = <BudgetBulletView>[];
    for (final b in budgets) {
      if (b.archived || b.isIncomeBudget || b.limitMinor <= 0) continue;
      if (filter.walletId != null &&
          b.walletFks.isNotEmpty &&
          !b.walletFks.contains(filter.walletId)) {
        continue;
      }
      if (filter.categoryId != null &&
          b.categoryFks.isNotEmpty &&
          !b.categoryFks.contains(filter.categoryId)) {
        continue;
      }
      if (filter.categoryId != null &&
          b.categoryFksExclude.contains(filter.categoryId)) {
        continue;
      }

      final startDay = DateTime(b.startDate.year, b.startDate.month, b.startDate.day);
      final endDay = DateTime(b.endDate.year, b.endDate.month, b.endDate.day);
      final bEnd = DateTime(endDay.year, endDay.month, endDay.day, 23, 59, 59, 999);

      final matchingTxs = filteredNonTransfer.where((tx) {
        if (tx.isIncome && !tx.isRefund) return false;
        if (!inWindow(tx, startDay, bEnd)) return false;
        if (b.walletFks.isNotEmpty && !b.walletFks.contains(tx.walletId)) {
          return false;
        }
        if (b.categoryFks.isNotEmpty && !b.categoryFks.contains(tx.categoryId)) {
          return false;
        }
        if (b.categoryFksExclude.contains(tx.categoryId)) return false;
        return true;
      }).toList()
        ..sort((a, b2) => b2.occurredAt.compareTo(a.occurredAt));

      var gross = 0;
      var ref = 0;
      for (final tx in matchingTxs) {
        if (tx.isRefund) {
          ref += tx.amountMinor;
        } else {
          gross += tx.amountMinor;
        }
      }
      final spent = math.max(0, gross - ref);
      final remaining = math.max(0, b.limitMinor - spent);
      final totalDays = math.max(1, endDay.difference(startDay).inDays + 1);
      final rawElapsed = anchorDay.difference(startDay).inDays + 1;
      final elapsedDays = rawElapsed.clamp(1, totalDays);
      final remainingDays = math.max(0, totalDays - elapsedDays);
      final burnRate = (spent / elapsedDays).round();
      final safeAllowance =
          remainingDays > 0 ? (remaining / remainingDays).floor() : 0;

      budgetViews.add(
        BudgetBulletView(
          budgetId: b.budgetId,
          name: b.name,
          limitMinor: b.limitMinor,
          spentMinor: spent,
          remainingMinor: remaining,
          progressRatio: spent / b.limitMinor,
          expectedPaceRatio: (elapsedDays / totalDays).clamp(0.0, 1.0),
          elapsedDays: elapsedDays,
          totalDays: totalDays,
          remainingDays: remainingDays,
          burnRatePerDayMinor: burnRate,
          safeDailyAllowanceMinor: safeAllowance,
          transactions: matchingTxs,
        ),
      );
    }

    // 7. Calendar Heatmap for anchorDate's calendar month
    final daysInMonth =
        DateTime(anchorDay.year, anchorDay.month + 1, 0).day;
    final dayBuckets = <int, List<LedgerEntryView>>{
      for (var d = 1; d <= daysInMonth; d++) d: [],
    };
    final dayNetMap = <int, int>{};
    var maxDaySpend = 0;

    for (final tx in filteredNonTransfer) {
      final local = tx.occurredAt.toLocal();
      if (local.year == anchorDay.year && local.month == anchorDay.month) {
        if (!tx.isIncome || tx.isRefund) {
          dayBuckets[local.day]!.add(tx);
        }
      }
    }
    for (var d = 1; d <= daysInMonth; d++) {
      final list = dayBuckets[d]!;
      var g = 0;
      var r = 0;
      for (final tx in list) {
        if (tx.isRefund) {
          r += tx.amountMinor;
        } else {
          g += tx.amountMinor;
        }
      }
      final net = math.max(0, g - r);
      dayNetMap[d] = net;
      if (net > maxDaySpend) maxDaySpend = net;
    }

    final heatmapDays = <HeatmapDayCell>[];
    for (var d = 1; d <= daysInMonth; d++) {
      final net = dayNetMap[d] ?? 0;
      int level = 0;
      if (net > 0 && maxDaySpend > 0) {
        final ratio = net / maxDaySpend;
        if (ratio >= 0.75) {
          level = 4;
        } else if (ratio >= 0.50) {
          level = 3;
        } else if (ratio >= 0.25) {
          level = 2;
        } else {
          level = 1;
        }
      }
      final sorted = [...dayBuckets[d]!]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      heatmapDays.add(
        HeatmapDayCell(
          date: DateTime(anchorDay.year, anchorDay.month, d),
          netExpenseMinor: net,
          count: sorted.length,
          intensityLevel: level,
          transactions: sorted,
        ),
      );
    }

    // 8. Net Worth / Balance cumulative trend across bucketDefs
    // Transfers cancel to 0 across all wallets, but accurately shift single-wallet series.
    final walletFilteredAll = entries.where((tx) {
      if (filter.walletId != null && tx.walletId != filter.walletId) {
        return false;
      }
      if (filter.categoryId != null && tx.categoryId != filter.categoryId) {
        return false;
      }
      return true;
    }).toList();

    final seriesStart = bucketDefs.first.start;
    var runningBalance = 0;
    for (final tx in walletFilteredAll) {
      final local = tx.occurredAt.toLocal();
      if (local.isBefore(seriesStart)) {
        runningBalance += tx.isIncome ? tx.amountMinor : -tx.amountMinor;
      }
    }

    final netWorthSeries = <NetWorthPoint>[];
    for (final b in bucketDefs) {
      for (final tx in walletFilteredAll) {
        if (inWindow(tx, b.start, b.end)) {
          runningBalance += tx.isIncome ? tx.amountMinor : -tx.amountMinor;
        }
      }
      netWorthSeries.add(
        NetWorthPoint(
          date: b.end,
          label: b.label,
          balanceMinor: runningBalance,
        ),
      );
    }

    return ChartsDashboardData(
      grossIncomeMinor: periodSummary.incomeMinor,
      grossExpenseMinor: periodSummary.grossExpenseMinor,
      totalRefundMinor: periodSummary.refundMinor,
      netExpenseMinor: periodSummary.netExpenseMinor,
      netSavingsMinor: netSavingsMinor,
      unattributedRefundMinor: unattributedRefundMinor,
      walletBalances: walletBalances,
      cashflow: cashflow,
      categorySlices: categorySlices,
      budgets: budgetViews,
      heatmapDays: heatmapDays,
      netWorthSeries: netWorthSeries,
      availableWallets: wallets,
      availableCategories: availableCategories,
    );
  }

  static _PeriodSummary _summarizeExpenseIncome(List<LedgerEntryView> txs) {
    var income = 0;
    var grossExpense = 0;
    var refund = 0;
    for (final tx in txs) {
      if (tx.isTransfer) continue;
      if (tx.isRefund) {
        refund += tx.amountMinor;
      } else if (tx.isIncome) {
        income += tx.amountMinor;
      } else {
        grossExpense += tx.amountMinor;
      }
    }
    final netExpense = math.max(0, grossExpense - refund);
    return _PeriodSummary(
      incomeMinor: income,
      grossExpenseMinor: grossExpense,
      refundMinor: refund,
      netExpenseMinor: netExpense,
    );
  }

  static (DateTime, DateTime, DateTime, DateTime) _periodBounds(
    ChartGranularity granularity,
    DateTime anchorDay,
  ) {
    switch (granularity) {
      case ChartGranularity.week:
        final mon =
            anchorDay.subtract(Duration(days: anchorDay.weekday - DateTime.monday));
        final sun = DateTime(mon.year, mon.month, mon.day + 6, 23, 59, 59, 999);
        final prevMon = mon.subtract(const Duration(days: 7));
        final prevSun = DateTime(
            prevMon.year, prevMon.month, prevMon.day + 6, 23, 59, 59, 999);
        return (mon, sun, prevMon, prevSun);
      case ChartGranularity.month:
        final start = DateTime(anchorDay.year, anchorDay.month, 1);
        final lastDay = DateTime(anchorDay.year, anchorDay.month + 1, 0);
        final end =
            DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 59, 999);
        final prevStart = DateTime(anchorDay.year, anchorDay.month - 1, 1);
        final prevLast = DateTime(anchorDay.year, anchorDay.month, 0);
        final prevEnd = DateTime(
            prevLast.year, prevLast.month, prevLast.day, 23, 59, 59, 999);
        return (start, end, prevStart, prevEnd);
      case ChartGranularity.year:
        final start = DateTime(anchorDay.year, 1, 1);
        final end = DateTime(anchorDay.year, 12, 31, 23, 59, 59, 999);
        final prevStart = DateTime(anchorDay.year - 1, 1, 1);
        final prevEnd = DateTime(anchorDay.year - 1, 12, 31, 23, 59, 59, 999);
        return (start, end, prevStart, prevEnd);
    }
  }

  static List<({String label, DateTime start, DateTime end})> _buildBuckets(
    ChartGranularity granularity,
    DateTime anchorDay,
  ) {
    switch (granularity) {
      case ChartGranularity.week:
        final mon =
            anchorDay.subtract(Duration(days: anchorDay.weekday - DateTime.monday));
        final dayLabels = [
          'v2.charts.weekday_mon'.tr(),
          'v2.charts.weekday_tue'.tr(),
          'v2.charts.weekday_wed'.tr(),
          'v2.charts.weekday_thu'.tr(),
          'v2.charts.weekday_fri'.tr(),
          'v2.charts.weekday_sat'.tr(),
          'v2.charts.weekday_sun'.tr(),
        ];
        return [
          for (var i = 0; i < 7; i++)
            (
              label: dayLabels[i],
              start: DateTime(mon.year, mon.month, mon.day + i),
              end: DateTime(
                  mon.year, mon.month, mon.day + i, 23, 59, 59, 999),
            ),
        ];
      case ChartGranularity.month:
        return [
          for (var offset = 5; offset >= 0; offset--)
            () {
              final start =
                  DateTime(anchorDay.year, anchorDay.month - offset, 1);
              final last =
                  DateTime(start.year, start.month + 1, 0);
              return (
                label: 'v2.charts.month_short_${start.month}'.tr(),
                start: start,
                end: DateTime(
                    last.year, last.month, last.day, 23, 59, 59, 999),
              );
            }(),
        ];
      case ChartGranularity.year:
        return [
          for (var m = 1; m <= 12; m++)
            () {
              final start = DateTime(anchorDay.year, m, 1);
              final last = DateTime(anchorDay.year, m + 1, 0);
              return (
                label: 'v2.charts.month_short_$m'.tr(),
                start: start,
                end: DateTime(
                    last.year, last.month, last.day, 23, 59, 59, 999),
              );
            }(),
        ];
    }
  }
}

class _PeriodSummary {
  final int incomeMinor;
  final int grossExpenseMinor;
  final int refundMinor;
  final int netExpenseMinor;

  const _PeriodSummary({
    required this.incomeMinor,
    required this.grossExpenseMinor,
    required this.refundMinor,
    required this.netExpenseMinor,
  });
}

class _CategoryAcc {
  final String categoryId;
  final String categoryName;
  int grossExpenseMinor = 0;
  int refundMinor = 0;
  int netMinor = 0;
  final List<LedgerEntryView> transactions = [];

  _CategoryAcc(this.categoryId, this.categoryName);
}

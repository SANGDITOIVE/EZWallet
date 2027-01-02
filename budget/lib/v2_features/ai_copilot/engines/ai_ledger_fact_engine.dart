import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_subscription_audit_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/cashflow/cashflow_forecast_engine.dart';
import 'package:budget/v2_features/cashflow/elastic_vault_engine.dart';
import 'package:budget/v2_features/tax/tax_tag_repository.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:flutter/material.dart' show DateTimeRange;

double _safeRatio(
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

Map<String, dynamic> _safeSettings(Map<String, dynamic>? passed) {
  if (passed != null) return passed;
  try {
    return appStateSettings;
  } catch (_) {
    return const <String, dynamic>{};
  }
}

String _isoDate(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

String _ddMmDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

double _round2(double v) => (v * 100).roundToDouble() / 100.0;

class DailyBriefFacts {
  final String dateKey;
  final String currencySymbol;
  final bool hasBudget;
  final String budgetSourceLabel;
  final double budgetLimit;
  final double monthSpent;
  final double monthIncome;
  final double budgetRemaining;
  final double budgetPercentUsed;
  final int daysLeftInPeriod;
  final double safeDailyAllowance;
  final double todaySpent;
  final double todayRemaining;
  final double projectedMonthEndSpend;
  final String statusLevel; // 'ok' | 'warn' | 'over' | 'no_budget'
  final List<Map<String, dynamic>> overdueBills;
  final List<Map<String, dynamic>> upcomingBills7Days;
  final List<Map<String, dynamic>> duplicateBillGroups;
  final List<Map<String, dynamic>> topCategories;
  final List<Map<String, dynamic>> goalsProgress;
  final Set<String> validTxIds;

  const DailyBriefFacts({
    required this.dateKey,
    required this.currencySymbol,
    required this.hasBudget,
    required this.budgetSourceLabel,
    required this.budgetLimit,
    required this.monthSpent,
    required this.monthIncome,
    required this.budgetRemaining,
    required this.budgetPercentUsed,
    required this.daysLeftInPeriod,
    required this.safeDailyAllowance,
    required this.todaySpent,
    required this.todayRemaining,
    required this.projectedMonthEndSpend,
    required this.statusLevel,
    this.overdueBills = const [],
    required this.upcomingBills7Days,
    this.duplicateBillGroups = const [],
    required this.topCategories,
    required this.goalsProgress,
    required this.validTxIds,
  });

  Map<String, dynamic> toCompactJson() => {
        'date': dateKey,
        'currency': currencySymbol,
        'hasBudget': hasBudget,
        'budgetSource': budgetSourceLabel,
        'budgetLimit': _round2(budgetLimit),
        'monthSpent': _round2(monthSpent),
        'monthIncome': _round2(monthIncome),
        'budgetRemaining': _round2(budgetRemaining),
        'budgetUsedPct': _round2(budgetPercentUsed),
        'daysLeft': daysLeftInPeriod,
        'safeDaily': _round2(safeDailyAllowance),
        'todaySpent': _round2(todaySpent),
        'todayRemaining': _round2(todayRemaining),
        'projectedMonthEnd': _round2(projectedMonthEndSpend),
        'status': statusLevel,
        'overdueBills': overdueBills,
        'upcoming7d': upcomingBills7Days,
        'duplicateBillGroupsCount': duplicateBillGroups.length,
        if (duplicateBillGroups.isNotEmpty)
          'duplicateBillGroups': duplicateBillGroups.take(8).toList(),
        'topCats': topCategories,
        'goals': goalsProgress,
      };
}

class SelectiveSummaryFacts {
  final DateTime start;
  final DateTime end;
  final String periodLabel;
  final String currencySymbol;
  final double income;
  final double expense;
  final double netCashflow;
  final double savingsRatePct;
  final int txCount;
  final double dailyAverageExpense;
  final String peakDayLabel;
  final double peakDayAmount;
  final double recurringSharePct;
  final double? prevExpense;
  final double? expenseDeltaPct;
  final List<Map<String, dynamic>> categoryBreakdown;
  final List<Map<String, dynamic>> topMerchants;
  final List<Map<String, dynamic>> largestTransactions;
  final Set<String> validTxIds;

  const SelectiveSummaryFacts({
    required this.start,
    required this.end,
    required this.periodLabel,
    required this.currencySymbol,
    required this.income,
    required this.expense,
    required this.netCashflow,
    required this.savingsRatePct,
    required this.txCount,
    required this.dailyAverageExpense,
    required this.peakDayLabel,
    required this.peakDayAmount,
    required this.recurringSharePct,
    this.prevExpense,
    this.expenseDeltaPct,
    required this.categoryBreakdown,
    required this.topMerchants,
    required this.largestTransactions,
    required this.validTxIds,
  });

  Map<String, dynamic> toCompactJson() => {
        'period': periodLabel,
        'start': _isoDate(start),
        'end': _isoDate(end),
        'currency': currencySymbol,
        'income': _round2(income),
        'expense': _round2(expense),
        'net': _round2(netCashflow),
        'savingsRatePct': _round2(savingsRatePct),
        'txCount': txCount,
        'dailyAvgExp': _round2(dailyAverageExpense),
        'peakDay': peakDayLabel,
        'peakDayAmt': _round2(peakDayAmount),
        'recurringPct': _round2(recurringSharePct),
        if (prevExpense != null) 'prevExpense': _round2(prevExpense!),
        if (expenseDeltaPct != null) 'expDeltaPct': _round2(expenseDeltaPct!),
        'categories': categoryBreakdown,
        'topMerchants': topMerchants,
        'largestTxs': largestTransactions,
      };
}

class PortfolioGoalsFacts {
  final String currencySymbol;
  final double stockMarketValueVnd;
  final double stockCostBasisVnd;
  final double stockUnrealizedPnlVnd;
  final double stockMarginDebtVnd;
  final List<Map<String, dynamic>> holdings;
  final List<String> concentrationWarnings;
  final List<Map<String, dynamic>> goals;
  final double owedToYou;
  final double youOwe;
  final int activeLoanCount;

  const PortfolioGoalsFacts({
    required this.currencySymbol,
    required this.stockMarketValueVnd,
    required this.stockCostBasisVnd,
    required this.stockUnrealizedPnlVnd,
    required this.stockMarginDebtVnd,
    required this.holdings,
    required this.concentrationWarnings,
    required this.goals,
    required this.owedToYou,
    required this.youOwe,
    required this.activeLoanCount,
  });

  Map<String, dynamic> toCompactJson() => {
        'currency': currencySymbol,
        'stocks': {
          'marketValueVnd': _round2(stockMarketValueVnd),
          'costBasisVnd': _round2(stockCostBasisVnd),
          'unrealizedPnlVnd': _round2(stockUnrealizedPnlVnd),
          'marginDebtVnd': _round2(stockMarginDebtVnd),
          'holdings': holdings,
          'warnings': concentrationWarnings,
        },
        'goals': goals,
        'loans': {
          'owedToYou': _round2(owedToYou),
          'youOwe': _round2(youOwe),
          'activeCount': activeLoanCount,
        },
      };
}

/// Deterministic 0-token local fact builder & read-only query tool executor.
class AiLedgerFactEngine {
  const AiLedgerFactEngine._();

  static Future<DailyBriefFacts> buildDailyBriefFacts(
    FinanceDatabase db,
    AllWallets allWallets, {
    required AiFinancialProfile profile,
    Map<String, dynamic>? settings,
    DateTime? now,
    Set<String>? dismissedBillDupKeys,
  }) async {
    final resolvedSettings = _safeSettings(settings);
    final currentNow = now ?? DateTime.now();
    Set<String> dismissedDups = dismissedBillDupKeys ?? const <String>{};
    if (dismissedBillDupKeys == null) {
      try {
        dismissedDups = await AiCopilotStorageRepository(db)
            .listDismissedRawKeys('bill_dup');
      } catch (_) {}
    }
    final todayDay = DateTime(currentNow.year, currentNow.month, currentNow.day);
    final monthStart = DateTime(currentNow.year, currentNow.month, 1);
    final monthEnd =
        DateTime(currentNow.year, currentNow.month + 1, 0, 23, 59, 59, 999);
    final symbol =
        allWallets.list.isNotEmpty ? getCurrencyString(allWallets) : '₫';

    final allCats = await db.getAllCategories(includeSubCategories: true);
    final catMap = {for (final c in allCats) c.categoryPk: c};
    final validTxIds = <String>{};

    final allTxs = await db.select(db.transactions).get();
    double monthIncome = 0;
    double monthSpent = 0;
    double todaySpent = 0;
    final catTotals = <String, double>{};

    for (final tx in allTxs) {
      if (!tx.paid || tx.categoryFk == '0') continue;
      if (tx.dateCreated.isBefore(monthStart) ||
          tx.dateCreated.isAfter(monthEnd)) {
        continue;
      }
      final converted = tx.amount *
          _safeRatio(allWallets, tx.walletFk, resolvedSettings);
      validTxIds.add(tx.transactionPk);
      if (converted > 0) {
        monthIncome += converted;
      } else if (converted < 0) {
        final absVal = converted.abs();
        monthSpent += absVal;
        final catName =
            catMap[tx.categoryFk]?.name ?? AiCopilotL10n.current.t('Khác', 'Other');
        catTotals[catName] = (catTotals[catName] ?? 0) + absVal;
        final txDay = DateTime(
          tx.dateCreated.year,
          tx.dateCreated.month,
          tx.dateCreated.day,
        );
        if (txDay == todayDay) {
          todaySpent += absVal;
        }
      }
    }

    // Resolve active monthly budget (prefer pinned active budget), fallback to profile cap.
    final budgets = (await db.getAllBudgets())
        .where((b) => !b.archived)
        .toList(growable: false);
    Budget? chosenBudget;
    DateTimeRange? chosenRange;
    for (final b in budgets) {
      final range = getBudgetDate(b, currentNow);
      final inRange =
          !currentNow.isBefore(range.start) && !currentNow.isAfter(range.end);
      if (inRange && b.pinned) {
        chosenBudget = b;
        chosenRange = range;
        break;
      }
      if (inRange && chosenBudget == null) {
        chosenBudget = b;
        chosenRange = range;
      }
    }

    bool hasBudget = false;
    String budgetSourceLabel = AiCopilotL10n.current.t('Chưa đặt hạn mức', 'No limit set');
    double budgetLimit = 0;
    double trackedSpent = monthSpent;
    int daysLeftInPeriod = math.max(1, monthEnd.day - currentNow.day + 1);
    int daysElapsed = math.max(1, currentNow.day);

    if (chosenBudget != null && chosenRange != null) {
      hasBudget = true;
      budgetSourceLabel = chosenBudget.name;
      budgetLimit = budgetAmountToPrimaryCurrency(allWallets, chosenBudget);
      final endDay = DateTime(
        chosenRange.end.year,
        chosenRange.end.month,
        chosenRange.end.day,
      );
      final startDay = DateTime(
        chosenRange.start.year,
        chosenRange.start.month,
        chosenRange.start.day,
      );
      daysLeftInPeriod = math.max(1, endDay.difference(todayDay).inDays + 1);
      daysElapsed = math.max(1, todayDay.difference(startDay).inDays + 1);

      // Compute spent strictly within chosen budget's scope & range.
      double scopedSpent = 0;
      final includeFks = chosenBudget.categoryFks;
      final excludeFks = chosenBudget.categoryFksExclude;
      for (final tx in allTxs) {
        if (!tx.paid || tx.categoryFk == '0') continue;
        if (tx.dateCreated.isBefore(chosenRange.start) ||
            tx.dateCreated.isAfter(chosenRange.end)) {
          continue;
        }
        if (includeFks != null &&
            includeFks.isNotEmpty &&
            !includeFks.contains(tx.categoryFk)) {
          continue;
        }
        if (excludeFks != null && excludeFks.contains(tx.categoryFk)) {
          continue;
        }
        final converted = tx.amount *
            _safeRatio(allWallets, tx.walletFk, resolvedSettings);
        if (converted < 0) {
          scopedSpent += converted.abs();
        }
      }
      trackedSpent = scopedSpent;
    } else if (profile.monthlySpendingCap > 0) {
      hasBudget = true;
      budgetSourceLabel =
          AiCopilotL10n.current.t('Hạn mức cá nhân', 'Personal limit');
      budgetLimit = profile.monthlySpendingCap;
      trackedSpent = monthSpent;
    }

    final budgetRemaining = hasBudget ? budgetLimit - trackedSpent : 0.0;
    final budgetPct =
        (hasBudget && budgetLimit > 0) ? (trackedSpent / budgetLimit) * 100 : 0.0;
    final safeDaily = hasBudget
        ? math.max(0.0, (budgetRemaining + todaySpent) / daysLeftInPeriod)
        : 0.0;
    final todayRemaining = hasBudget ? safeDaily - todaySpent : 0.0;
    final totalDaysInPeriod = daysElapsed + daysLeftInPeriod - 1;
    final projectedMonthEnd =
        daysElapsed > 0 ? (trackedSpent / daysElapsed) * totalDaysInPeriod : 0.0;

    final String statusLevel;
    if (!hasBudget) {
      statusLevel = 'no_budget';
    } else if (budgetRemaining < 0 || todayRemaining < 0 && budgetPct >= 95) {
      statusLevel = 'over';
    } else if (budgetPct >= 80 ||
        projectedMonthEnd > budgetLimit * 1.05 ||
        todayRemaining < 0) {
      statusLevel = 'warn';
    } else {
      statusLevel = 'ok';
    }

    // Split unpaid bills into Overdue (< todayDay) and Upcoming (todayDay..+7d).
    // Never auto-delete suspected duplicates; surface them in duplicateBillGroups.
    final sevenDaysLater =
        todayDay.add(const Duration(days: 7, hours: 23, minutes: 59));
    final walletsByPk = {for (final w in allWallets.list) w.walletPk: w.name};
    final unpaidPool = allTxs
        .where((tx) =>
            !tx.paid &&
            !tx.skipPaid &&
            tx.amount < 0 &&
            tx.categoryFk != '0' &&
            !tx.dateCreated.isAfter(sevenDaysLater))
        .toList()
      ..sort((a, b) => a.dateCreated.compareTo(b.dateCreated));

    Map<String, dynamic> billToMap(Transaction tx, {required bool overdue}) {
      final converted = tx.amount.abs() *
          _safeRatio(allWallets, tx.walletFk, resolvedSettings);
      validTxIds.add(tx.transactionPk);
      return {
        'txId': tx.transactionPk,
        'name': tx.name.isNotEmpty
            ? tx.name
            : (catMap[tx.categoryFk]?.name ?? AiCopilotL10n.current.t('Hóa đơn', 'Bill')),
        'date': _isoDate(tx.dateCreated),
        'displayDate': _ddMmDate(tx.dateCreated),
        'walletName': walletsByPk[tx.walletFk] ?? tx.walletFk,
        'amount': _round2(converted),
        'overdue': overdue,
      };
    }

    final overdueRows = <Map<String, dynamic>>[];
    final upcomingRows = <Map<String, dynamic>>[];
    final dupBuckets = <String, List<Map<String, dynamic>>>{};

    for (final tx in unpaidPool) {
      final isOverdue = tx.dateCreated.isBefore(todayDay);
      final row = billToMap(tx, overdue: isOverdue);
      if (isOverdue) {
        if (overdueRows.length < 10) overdueRows.add(row);
      } else {
        if (upcomingRows.length < 10) upcomingRows.add(row);
      }
      final normName = tx.name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (normName.isNotEmpty) {
        final roundedAmt = (row['amount'] as num).round();
        final bucketKey = '$normName|$roundedAmt';
        dupBuckets.putIfAbsent(bucketKey, () => <Map<String, dynamic>>[]).add(row);
      }
    }

    final duplicateBillGroups = <Map<String, dynamic>>[];
    dupBuckets.forEach((key, items) {
      if (items.length < 2) return;
      if (dismissedDups.contains(key)) return;
      duplicateBillGroups.add({
        'groupKey': key,
        'name': items.first['name'],
        'amount': items.first['amount'],
        'items': items,
      });
    });

    final sortedCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCats = sortedCats
        .take(5)
        .map((e) => {
              'name': e.key,
              'amount': _round2(e.value),
              'pct': monthSpent > 0 ? _round2((e.value / monthSpent) * 100) : 0,
            })
        .toList(growable: false);

    // Top 3 goals progress
    final goalRows = await db.getAllObjectives(
      objectiveType: ObjectiveType.goal,
      isArchived: false,
    );
    final goalsList = <Map<String, dynamic>>[];
    for (final g in goalRows.take(3)) {
      final target = objectiveAmountToPrimaryCurrency(allWallets, g);
      double prog = 0;
      if (allWallets.list.isNotEmpty) {
        try {
          prog = await db.watchTotalTowardsObjective(allWallets, g).first ?? 0;
          if (!g.income) prog = -prog;
        } catch (_) {}
      }
      final clamped = math.max(0.0, prog);
      goalsList.add({
        'name': g.name,
        'current': _round2(clamped),
        'target': _round2(target),
        'pct': target > 0 ? _round2((clamped / target) * 100) : 0,
      });
    }

    return DailyBriefFacts(
      dateKey: _isoDate(currentNow),
      currencySymbol: symbol,
      hasBudget: hasBudget,
      budgetSourceLabel: budgetSourceLabel,
      budgetLimit: budgetLimit,
      monthSpent: trackedSpent,
      monthIncome: monthIncome,
      budgetRemaining: budgetRemaining,
      budgetPercentUsed: budgetPct,
      daysLeftInPeriod: daysLeftInPeriod,
      safeDailyAllowance: safeDaily,
      todaySpent: todaySpent,
      todayRemaining: todayRemaining,
      projectedMonthEndSpend: projectedMonthEnd,
      statusLevel: statusLevel,
      overdueBills: overdueRows,
      upcomingBills7Days: upcomingRows,
      duplicateBillGroups: duplicateBillGroups,
      topCategories: topCats,
      goalsProgress: goalsList,
      validTxIds: validTxIds,
    );
  }

  static Future<SelectiveSummaryFacts> buildSelectiveSummaryFacts(
    FinanceDatabase db,
    AllWallets allWallets, {
    required DateTime start,
    required DateTime end,
    String? periodLabel,
    List<String>? walletPks,
    List<String>? categoryPks,
    bool? isIncome,
    bool comparePreviousPeriod = true,
    Map<String, dynamic>? settings,
  }) async {
    final resolvedSettings = _safeSettings(settings);
    final symbol =
        allWallets.list.isNotEmpty ? getCurrencyString(allWallets) : '₫';
    final rangeStart = DateTime(start.year, start.month, start.day);
    final rangeEnd = DateTime(end.year, end.month, end.day, 23, 59, 59, 999);
    final daysInRange =
        math.max(1, rangeEnd.difference(rangeStart).inDays + 1);
    final label = periodLabel ?? '${_isoDate(rangeStart)} → ${_isoDate(rangeEnd)}';

    final allCats = await db.getAllCategories(includeSubCategories: true);
    final catMap = {for (final c in allCats) c.categoryPk: c};
    final allTxs = await db.select(db.transactions).get();

    final walletFilter =
        (walletPks != null && walletPks.isNotEmpty) ? walletPks.toSet() : null;
    final catFilter = (categoryPks != null && categoryPks.isNotEmpty)
        ? categoryPks.toSet()
        : null;

    bool matches(Transaction tx, DateTime s, DateTime e) {
      if (!tx.paid || tx.categoryFk == '0') return false;
      if (tx.dateCreated.isBefore(s) || tx.dateCreated.isAfter(e)) return false;
      if (walletFilter != null && !walletFilter.contains(tx.walletFk)) {
        return false;
      }
      if (catFilter != null && !catFilter.contains(tx.categoryFk)) {
        return false;
      }
      if (isIncome == true && tx.amount <= 0) return false;
      if (isIncome == false && tx.amount >= 0) return false;
      return true;
    }

    double income = 0;
    double expense = 0;
    double recurringExpense = 0;
    int txCount = 0;
    final catExp = <String, double>{};
    final catInc = <String, double>{};
    final merchantExp = <String, double>{};
    final dayExp = <String, double>{};
    final largest = <({Transaction tx, double absConverted})>[];
    final validTxIds = <String>{};

    for (final tx in allTxs) {
      if (!matches(tx, rangeStart, rangeEnd)) continue;
      final converted = tx.amount *
          _safeRatio(allWallets, tx.walletFk, resolvedSettings);
      txCount++;
      validTxIds.add(tx.transactionPk);
      final catName =
          catMap[tx.categoryFk]?.name ?? AiCopilotL10n.current.t('Khác', 'Other');

      if (converted > 0) {
        income += converted;
        catInc[catName] = (catInc[catName] ?? 0) + converted;
      } else if (converted < 0) {
        final absVal = converted.abs();
        expense += absVal;
        if (tx.type == TransactionSpecialType.subscription ||
            tx.type == TransactionSpecialType.repetitive) {
          recurringExpense += absVal;
        }
        catExp[catName] = (catExp[catName] ?? 0) + absVal;
        final merchant = tx.name.trim().isNotEmpty ? tx.name.trim() : catName;
        merchantExp[merchant] = (merchantExp[merchant] ?? 0) + absVal;
        final dayKey = _isoDate(tx.dateCreated);
        dayExp[dayKey] = (dayExp[dayKey] ?? 0) + absVal;
      }
      largest.add((tx: tx, absConverted: converted.abs()));
    }

    // Previous period comparison
    double? prevExpense;
    double? expDeltaPct;
    final prevCatExp = <String, double>{};
    if (comparePreviousPeriod) {
      final prevEnd = rangeStart.subtract(const Duration(milliseconds: 1));
      final prevStart = DateTime(prevEnd.year, prevEnd.month, prevEnd.day)
          .subtract(Duration(days: daysInRange - 1));
      double sumPrev = 0;
      for (final tx in allTxs) {
        if (!matches(tx, prevStart, prevEnd)) continue;
        final converted = tx.amount *
            _safeRatio(allWallets, tx.walletFk, resolvedSettings);
        if (converted < 0) {
          final absVal = converted.abs();
          sumPrev += absVal;
          final catName =
              catMap[tx.categoryFk]?.name ?? AiCopilotL10n.current.t('Khác', 'Other');
          prevCatExp[catName] = (prevCatExp[catName] ?? 0) + absVal;
        }
      }
      prevExpense = sumPrev;
      if (sumPrev > 0) {
        expDeltaPct = ((expense - sumPrev) / sumPrev) * 100.0;
      }
    }

    // Peak day
    String peakDayLabel = '';
    double peakDayAmt = 0;
    for (final entry in dayExp.entries) {
      if (entry.value > peakDayAmt) {
        peakDayAmt = entry.value;
        peakDayLabel = entry.key;
      }
    }

    // Category breakdown sorted by magnitude
    final sourceCats = (isIncome == true) ? catInc : catExp;
    final denom = (isIncome == true) ? income : expense;
    final sortedCats = sourceCats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final catBreakdown = sortedCats.take(8).map((e) {
      final prev = prevCatExp[e.key];
      final deltaPct = (prev != null && prev > 0)
          ? _round2(((e.value - prev) / prev) * 100)
          : null;
      return <String, dynamic>{
        'name': e.key,
        'amount': _round2(e.value),
        'pct': denom > 0 ? _round2((e.value / denom) * 100) : 0,
        if (deltaPct != null) 'deltaPct': deltaPct,
      };
    }).toList(growable: false);

    final sortedMerchants = merchantExp.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topMerchants = sortedMerchants
        .take(5)
        .map((e) => {'name': e.key, 'amount': _round2(e.value)})
        .toList(growable: false);

    largest.sort((a, b) => b.absConverted.compareTo(a.absConverted));
    final largestTxs = largest.take(5).map((e) {
      return {
        'txId': e.tx.transactionPk,
        'name': e.tx.name.isNotEmpty
            ? e.tx.name
            : (catMap[e.tx.categoryFk]?.name ??
                AiCopilotL10n.current.t('Giao dịch', 'Transaction')),
        'date': _isoDate(e.tx.dateCreated),
        'amount': _round2(e.absConverted),
        'isIncome': e.tx.amount > 0,
      };
    }).toList(growable: false);

    final net = income - expense;
    final savingsRate = income > 0 ? (net / income) * 100.0 : 0.0;
    final recurringShare =
        expense > 0 ? (recurringExpense / expense) * 100.0 : 0.0;

    return SelectiveSummaryFacts(
      start: rangeStart,
      end: rangeEnd,
      periodLabel: label,
      currencySymbol: symbol,
      income: income,
      expense: expense,
      netCashflow: net,
      savingsRatePct: savingsRate,
      txCount: txCount,
      dailyAverageExpense: expense / daysInRange,
      peakDayLabel: peakDayLabel,
      peakDayAmount: peakDayAmt,
      recurringSharePct: recurringShare,
      prevExpense: prevExpense,
      expenseDeltaPct: expDeltaPct,
      categoryBreakdown: catBreakdown,
      topMerchants: topMerchants,
      largestTransactions: largestTxs,
      validTxIds: validTxIds,
    );
  }

  static Future<PortfolioGoalsFacts> buildPortfolioAndGoalsFacts(
    FinanceDatabase db,
    AllWallets allWallets, {
    Map<String, dynamic>? settings,
    DateTime? now,
  }) async {
    final currentNow = now ?? DateTime.now();
    final symbol =
        allWallets.list.isNotEmpty ? getCurrencyString(allWallets) : '₫';

    // Stocks
    double marketVal = 0;
    double costBasis = 0;
    double unrealized = 0;
    double marginDebt = 0;
    final holdingsAgg = <String, ({double mv, double cost, double pnl, int qty})>{};

    final stockConfigs = await db.getActiveSecuritiesConfigs();
    if (stockConfigs.isNotEmpty) {
      final trades = await db.getAllActiveStockTrades();
      final quoteRows = await db.getStockQuotesMap();
      final quoteSnaps = {
        for (final e in quoteRows.entries)
          e.key: StockDatabaseDao.quoteEntryToSnapshot(e.value),
      };
      for (final cfg in stockConfigs) {
        final wTrades = trades
            .where((t) => t.walletFk == cfg.walletPk)
            .map(StockDatabaseDao.tradeEntryToRecord)
            .toList(growable: false);
        final summary = StockAccountingEngine.computeWalletSummary(
          config: StockDatabaseDao.configEntryToModel(cfg),
          cashVnd: 0,
          trades: wTrades,
          quotesBySymbol: quoteSnaps,
        );
        marketVal += summary.stockMarketValueVnd.toDouble();
        costBasis += summary.costBasisVnd.toDouble();
        unrealized += summary.unrealizedPnlVnd.toDouble();
        marginDebt += summary.marginDebtVnd.toDouble();
        for (final h in summary.holdings) {
          final prev = holdingsAgg[h.symbol];
          holdingsAgg[h.symbol] = (
            mv: (prev?.mv ?? 0) + h.marketValueVnd.toDouble(),
            cost: (prev?.cost ?? 0) + h.costBasisVnd.toDouble(),
            pnl: (prev?.pnl ?? 0) + h.unrealizedPnlVnd.toDouble(),
            qty: (prev?.qty ?? 0) + h.totalQty,
          );
        }
      }
    }

    final sortedHoldings = holdingsAgg.entries.toList()
      ..sort((a, b) => b.value.mv.compareTo(a.value.mv));
    final warnings = <String>[];
    final holdingsOut = sortedHoldings.take(8).map((e) {
      final weight = marketVal > 0 ? (e.value.mv / marketVal) * 100.0 : 0.0;
      if (weight >= 40) {
        warnings.add(
          AiCopilotL10n.current.t(
            '${e.key} chiếm ${_round2(weight)}% danh mục',
            '${e.key} is ${_round2(weight)}% of portfolio',
          ),
        );
      }
      return {
        'symbol': e.key,
        'qty': e.value.qty,
        'marketValue': _round2(e.value.mv),
        'pnl': _round2(e.value.pnl),
        'weightPct': _round2(weight),
      };
    }).toList(growable: false);

    // Goals
    final goalRows = await db.getAllObjectives(
      objectiveType: ObjectiveType.goal,
      isArchived: false,
    );
    final goalsOut = <Map<String, dynamic>>[];
    for (final g in goalRows) {
      final target = objectiveAmountToPrimaryCurrency(allWallets, g);
      double prog = 0;
      if (allWallets.list.isNotEmpty) {
        try {
          prog = await db.watchTotalTowardsObjective(allWallets, g).first ?? 0;
          if (!g.income) prog = -prog;
        } catch (_) {}
      }
      final clamped = math.max(0.0, prog);
      final remaining = math.max(0.0, target - clamped);
      double? monthlyNeeded;
      if (g.endDate != null && remaining > 0) {
        final daysLeft = math.max(1, g.endDate!.difference(currentNow).inDays);
        monthlyNeeded = remaining / math.max(0.5, daysLeft / 30.0);
      }
      goalsOut.add({
        'name': g.name,
        'current': _round2(clamped),
        'target': _round2(target),
        'pct': target > 0 ? _round2((clamped / target) * 100) : 0,
        if (g.endDate != null) 'targetDate': _isoDate(g.endDate!),
        if (monthlyNeeded != null) 'monthlyNeeded': _round2(monthlyNeeded),
      });
    }

    // Loans & debts
    double owedToYou = 0;
    double youOwe = 0;
    int activeLoanCount = 0;
    if (allWallets.list.isNotEmpty) {
      try {
        final lent = await db
            .watchTotalWithCountOfCreditDebt(
              allWallets: allWallets,
              isCredit: true,
              selectedTab: null,
            )
            .first;
        final lentOff = await db
            .watchTotalWithCountOfCreditDebtLongTermLoansOffset(
              allWallets: allWallets,
              isCredit: true,
              selectedTab: null,
            )
            .first;
        final borrowed = await db
            .watchTotalWithCountOfCreditDebt(
              allWallets: allWallets,
              isCredit: false,
              selectedTab: null,
            )
            .first;
        final borrowedOff = await db
            .watchTotalWithCountOfCreditDebtLongTermLoansOffset(
              allWallets: allWallets,
              isCredit: false,
              selectedTab: null,
            )
            .first;
        owedToYou =
            math.max(0.0, -((lent?.total ?? 0) + (lentOff?.total ?? 0)));
        youOwe =
            math.max(0.0, (borrowed?.total ?? 0) + (borrowedOff?.total ?? 0));
        activeLoanCount = (lent?.count ?? 0) + (borrowed?.count ?? 0);
      } catch (_) {}
    }

    return PortfolioGoalsFacts(
      currencySymbol: symbol,
      stockMarketValueVnd: marketVal,
      stockCostBasisVnd: costBasis,
      stockUnrealizedPnlVnd: unrealized,
      stockMarginDebtVnd: marginDebt,
      holdings: holdingsOut,
      concentrationWarnings: warnings,
      goals: goalsOut,
      owedToYou: owedToYou,
      youOwe: youOwe,
      activeLoanCount: activeLoanCount,
    );
  }

  static Future<Map<String, dynamic>> buildLedgerCoverageContext(
    FinanceDatabase db,
    AllWallets allWallets, {
    Map<String, dynamic>? settings,
    DateTime? now,
    int maxMonths = 6,
  }) async {
    final resolvedSettings = _safeSettings(settings);
    final allCats = await db.getAllCategories(includeSubCategories: true);
    final catMap = {for (final c in allCats) c.categoryPk: c};
    final allTxs = await db.select(db.transactions).get();

    DateTime? earliest;
    DateTime? latest;
    int totalPaid = 0;

    final monthBuckets = <String,
        ({
          double income,
          double expense,
          int txCount,
          Map<String, double> cats,
        })>{};

    for (final tx in allTxs) {
      if (!tx.paid || tx.categoryFk == '0') continue;
      totalPaid++;
      final dt = tx.dateCreated;
      if (earliest == null || dt.isBefore(earliest)) earliest = dt;
      if (latest == null || dt.isAfter(latest)) latest = dt;
      final ym =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}';
      final converted =
          tx.amount * _safeRatio(allWallets, tx.walletFk, resolvedSettings);
      final prev = monthBuckets[ym] ??
          (income: 0.0, expense: 0.0, txCount: 0, cats: <String, double>{});
      double nextInc = prev.income;
      double nextExp = prev.expense;
      if (converted > 0) {
        nextInc += converted;
      } else if (converted < 0) {
        final absVal = converted.abs();
        nextExp += absVal;
        final catName =
            catMap[tx.categoryFk]?.name ?? AiCopilotL10n.current.t('Khác', 'Other');
        prev.cats[catName] = (prev.cats[catName] ?? 0) + absVal;
      }
      monthBuckets[ym] = (
        income: nextInc,
        expense: nextExp,
        txCount: prev.txCount + 1,
        cats: prev.cats,
      );
    }

    final sortedMonths = monthBuckets.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final activeMonths = sortedMonths.take(maxMonths).map((ym) {
      final b = monthBuckets[ym]!;
      final topCats = b.cats.entries.toList()
        ..sort((a, c) => c.value.compareTo(a.value));
      return <String, dynamic>{
        'month': ym,
        'income': _round2(b.income),
        'expense': _round2(b.expense),
        'txCount': b.txCount,
        'topCats': topCats
            .take(3)
            .map((e) => {'name': e.key, 'amount': _round2(e.value)})
            .toList(growable: false),
      };
    }).toList(growable: false);

    return <String, dynamic>{
      'earliestDate': earliest != null ? _isoDate(earliest) : null,
      'latestDate': latest != null ? _isoDate(latest) : null,
      'totalPaidTxCount': totalPaid,
      'recentActiveMonths': activeMonths,
    };
  }

  static ({DateTime start, DateTime end, String label}) _monthRange(
    int year,
    int month,
  ) {
    final safeMonth = month.clamp(1, 12);
    final start = DateTime(year, safeMonth, 1);
    final end = DateTime(year, safeMonth + 1, 0, 23, 59, 59, 999);
    final label =
        '${safeMonth.toString().padLeft(2, '0')}/${year.toString().padLeft(4, '0')}';
    return (start: start, end: end, label: label);
  }

  static DateTime? _parseFlexibleDate(Object? raw, {bool isEnd = false}) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty) return null;

    final iso = DateTime.tryParse(s);
    if (iso != null) {
      return isEnd
          ? DateTime(iso.year, iso.month, iso.day, 23, 59, 59, 999)
          : DateTime(iso.year, iso.month, iso.day);
    }

    final dmy = RegExp(r'^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})$').firstMatch(s);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      final y = int.tryParse(dmy.group(3)!);
      if (d != null && m != null && y != null && m >= 1 && m <= 12) {
        final maxDay = DateTime(y, m + 1, 0).day;
        final safeDay = d.clamp(1, maxDay);
        return isEnd
            ? DateTime(y, m, safeDay, 23, 59, 59, 999)
            : DateTime(y, m, safeDay);
      }
    }

    final ym = RegExp(r'^(\d{4})[\/\-](\d{1,2})$').firstMatch(s);
    if (ym != null) {
      final y = int.tryParse(ym.group(1)!);
      final m = int.tryParse(ym.group(2)!);
      if (y != null && m != null && m >= 1 && m <= 12) {
        final r = _monthRange(y, m);
        return isEnd ? r.end : r.start;
      }
    }

    final my = RegExp(r'^(\d{1,2})[\/\-](\d{4})$').firstMatch(s);
    if (my != null) {
      final m = int.tryParse(my.group(1)!);
      final y = int.tryParse(my.group(2)!);
      if (y != null && m != null && m >= 1 && m <= 12) {
        final r = _monthRange(y, m);
        return isEnd ? r.end : r.start;
      }
    }
    return null;
  }

  static ({DateTime start, DateTime end, String label})? _parseMonthSpec(
    Object? raw, {
    int? yearHint,
  }) {
    if (raw == null) return null;
    if (raw is int && raw >= 1 && raw <= 12 && yearHint != null) {
      return _monthRange(yearHint, raw);
    }
    final s = raw.toString().toLowerCase().trim();
    if (s.isEmpty) return null;

    final ym = RegExp(r'(\d{4})[\/\-](\d{1,2})').firstMatch(s);
    if (ym != null) {
      final y = int.tryParse(ym.group(1)!);
      final m = int.tryParse(ym.group(2)!);
      if (y != null && m != null && m >= 1 && m <= 12) {
        return _monthRange(y, m);
      }
    }

    final my = RegExp(r'(?:tháng\s*|thang\s*|t)?(\d{1,2})[\/\-](\d{4})')
        .firstMatch(s);
    if (my != null) {
      final m = int.tryParse(my.group(1)!);
      final y = int.tryParse(my.group(2)!);
      if (y != null && m != null && m >= 1 && m <= 12) {
        return _monthRange(y, m);
      }
    }

    final onlyM = RegExp(r'^(\d{1,2})$').firstMatch(s);
    if (onlyM != null && yearHint != null) {
      final m = int.tryParse(onlyM.group(1)!);
      if (m != null && m >= 1 && m <= 12) {
        return _monthRange(yearHint, m);
      }
    }
    return null;
  }

  static ({DateTime start, DateTime end, String label})? resolvePeriodFromArgs(
    Map<String, dynamic> args,
    DateTime currentNow,
  ) {
    final startRaw = args['start'] ?? args['startDate'] ?? args['from'] ?? args['fromDate'];
    final endRaw = args['end'] ?? args['endDate'] ?? args['to'] ?? args['toDate'];
    final parsedStart = _parseFlexibleDate(startRaw, isEnd: false);
    final parsedEnd = _parseFlexibleDate(endRaw, isEnd: true);
    if (parsedStart != null || parsedEnd != null) {
      final s = parsedStart ??
          DateTime(parsedEnd!.year, parsedEnd.month, 1);
      final e = parsedEnd ??
          DateTime(s.year, s.month + 1, 0, 23, 59, 59, 999);
      return (
        start: s,
        end: e,
        label: '${_ddMmDate(s)} - ${_ddMmDate(e)}',
      );
    }

    final yearHint = (args['year'] is num)
        ? (args['year'] as num).toInt()
        : int.tryParse((args['year'] ?? '').toString());
    if (args['month'] != null) {
      final mRange = _parseMonthSpec(
        args['month'],
        yearHint: yearHint ?? currentNow.year,
      );
      if (mRange != null) return mRange;
    }

    final periodRaw = (args['period'] ?? '').toString().toLowerCase().trim();
    if (periodRaw.isNotEmpty) {
      final l = AiCopilotL10n.current;
      if (periodRaw == 'last_month' ||
          periodRaw == 'previous_month' ||
          periodRaw == 'last month' ||
          periodRaw == 'previous month' ||
          periodRaw == 'tháng trước' ||
          periodRaw == 'thang truoc') {
        final prev = DateTime(currentNow.year, currentNow.month - 1, 1);
        return _monthRange(prev.year, prev.month);
      }
      if (periodRaw == 'this_month' ||
          periodRaw == 'this month' ||
          periodRaw == 'tháng này' ||
          periodRaw == 'thang nay') {
        return _monthRange(currentNow.year, currentNow.month);
      }
      if (periodRaw == 'this_year' ||
          periodRaw == 'this year' ||
          periodRaw == 'năm nay' ||
          periodRaw == 'nam nay') {
        return (
          start: DateTime(currentNow.year, 1, 1),
          end: DateTime(currentNow.year, 12, 31, 23, 59, 59, 999),
          label: l.t('Năm ${currentNow.year}', 'Year ${currentNow.year}'),
        );
      }
      if (periodRaw == 'last_year' ||
          periodRaw == 'last year' ||
          periodRaw == 'năm ngoái' ||
          periodRaw == 'nam ngoai') {
        final y = currentNow.year - 1;
        return (
          start: DateTime(y, 1, 1),
          end: DateTime(y, 12, 31, 23, 59, 59, 999),
          label: l.t('Năm $y', 'Year $y'),
        );
      }
      final parsedPeriodMonth = _parseMonthSpec(
        periodRaw,
        yearHint: yearHint ?? currentNow.year,
      );
      if (parsedPeriodMonth != null) return parsedPeriodMonth;
    }

    if (yearHint != null && yearHint >= 2000 && yearHint <= 2100) {
      return (
        start: DateTime(yearHint, 1, 1),
        end: DateTime(yearHint, 12, 31, 23, 59, 59, 999),
        label: AiCopilotL10n.current.t('Năm $yearHint', 'Year $yearHint'),
      );
    }

    final daysRaw = (args['days'] as num?)?.toInt();
    if (daysRaw != null && daysRaw > 0) {
      final safeDays = daysRaw.clamp(1, 366);
      final end = DateTime(
        currentNow.year,
        currentNow.month,
        currentNow.day,
        23,
        59,
        59,
        999,
      );
      final start = DateTime(
        currentNow.year,
        currentNow.month,
        currentNow.day,
      ).subtract(Duration(days: safeDays - 1));
      return (
        start: start,
        end: end,
        label: AiCopilotL10n.current.t(
          '$safeDays ngày gần nhất',
          'Last $safeDays days',
        ),
      );
    }

    return null;
  }

  static const Map<String, int> _englishMonthNames = {
    'january': 1,
    'jan': 1,
    'february': 2,
    'feb': 2,
    'march': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'may': 5,
    'june': 6,
    'jun': 6,
    'july': 7,
    'jul': 7,
    'august': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'october': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'december': 12,
    'dec': 12,
  };

  static ({DateTime start, DateTime end, String label})? extractPeriodFromQuestion(
    String question,
    DateTime currentNow,
  ) {
    final l = AiCopilotL10n.current;
    final lower = question.toLowerCase().trim();
    if (lower.isEmpty) return null;

    if (lower.contains('tháng trước') ||
        lower.contains('thang truoc') ||
        lower.contains('last month') ||
        lower.contains('previous month')) {
      final prev = DateTime(currentNow.year, currentNow.month - 1, 1);
      return _monthRange(prev.year, prev.month);
    }

    if (lower.contains('tháng này') ||
        lower.contains('thang nay') ||
        lower.contains('this month')) {
      return _monthRange(currentNow.year, currentNow.month);
    }

    final myMatch = RegExp(
      r'(?:(?:tháng|thang|t)\s*)?(\d{1,2})\s*[\/\-]\s*(20\d{2})',
    ).firstMatch(lower);
    if (myMatch != null) {
      final m = int.tryParse(myMatch.group(1)!);
      final y = int.tryParse(myMatch.group(2)!);
      if (m != null && y != null && m >= 1 && m <= 12) {
        return _monthRange(y, m);
      }
    }

    final ymMatch = RegExp(r'\b(20\d{2})\s*[\/\-]\s*(\d{1,2})\b').firstMatch(lower);
    if (ymMatch != null) {
      final y = int.tryParse(ymMatch.group(1)!);
      final m = int.tryParse(ymMatch.group(2)!);
      if (m != null && y != null && m >= 1 && m <= 12) {
        return _monthRange(y, m);
      }
    }

    final enMonthMatch = RegExp(
      r'\b(january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sept|sep|october|oct|november|nov|december|dec)\b(?:\s+(20\d{2}))?',
    ).firstMatch(lower);
    if (enMonthMatch != null) {
      final m = _englishMonthNames[enMonthMatch.group(1)!];
      if (m != null) {
        final yStr = enMonthMatch.group(2);
        final y = yStr != null
            ? (int.tryParse(yStr) ?? currentNow.year)
            : (m > currentNow.month ? currentNow.year - 1 : currentNow.year);
        return _monthRange(y, m);
      }
    }

    final mOnly = RegExp(r'(?:tháng|thang)\s+(\d{1,2})\b').firstMatch(lower);
    if (mOnly != null) {
      final m = int.tryParse(mOnly.group(1)!);
      if (m != null && m >= 1 && m <= 12) {
        final y = m > currentNow.month ? currentNow.year - 1 : currentNow.year;
        return _monthRange(y, m);
      }
    }

    if (lower.contains('this year') ||
        lower.contains('năm nay') ||
        lower.contains('nam nay')) {
      final y = currentNow.year;
      return (
        start: DateTime(y, 1, 1),
        end: DateTime(y, 12, 31, 23, 59, 59, 999),
        label: l.t('Năm $y', 'Year $y'),
      );
    }

    if (lower.contains('năm ngoái') ||
        lower.contains('nam ngoai') ||
        lower.contains('last year')) {
      final y = currentNow.year - 1;
      return (
        start: DateTime(y, 1, 1),
        end: DateTime(y, 12, 31, 23, 59, 59, 999),
        label: l.t('Năm $y', 'Year $y'),
      );
    }

    final yOnly = RegExp(r'(?:năm|nam|year)\s+(20\d{2})\b').firstMatch(lower);
    if (yOnly != null) {
      final y = int.tryParse(yOnly.group(1)!);
      if (y != null) {
        return (
          start: DateTime(y, 1, 1),
          end: DateTime(y, 12, 31, 23, 59, 59, 999),
          label: l.t('Năm $y', 'Year $y'),
        );
      }
    }

    return null;
  }

  /// Executes one of the 9 read-only local query tools while strictly
  /// respecting agent module / wallet / category scopes.
  static Future<({Map<String, dynamic> data, Set<String> validTxIds})>
      executeLocalTool(
    FinanceDatabase db,
    AllWallets allWallets, {
    required String toolName,
    required Map<String, dynamic> args,
    required Set<String> allowedModules,
    List<String>? scopedWalletPks,
    List<String>? scopedCategoryPks,
    Map<String, dynamic>? settings,
    DateTime? now,
  }) async {
    final resolvedSettings = _safeSettings(settings);
    final currentNow = now ?? DateTime.now();
    final emptyIds = <String>{};

    bool hasModule(String mod) =>
        allowedModules.isEmpty || allowedModules.contains(mod);

    switch (toolName) {
      case 'get_audit_findings':
        if (!hasModule('transactions') && !hasModule('wallets')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module transactions bị giới hạn',
                'Transactions module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final lookbackDays =
            ((args['lookbackDays'] as num?)?.toInt() ?? 30).clamp(7, 365);
        final report = await AiTransactionAuditorEngine.auditTransactions(
          db,
          allWallets,
          lookbackDays: lookbackDays,
          now: currentNow,
          settings: resolvedSettings,
        );
        final briefForDups = await buildDailyBriefFacts(
          db,
          allWallets,
          profile: AiFinancialProfile.empty(),
          settings: resolvedSettings,
          now: currentNow,
        );
        final ids = <String>{...report.validTxIds, ...briefForDups.validTxIds};
        return (
          data: {
            'auditCount': report.findings.length,
            'lookbackDays': report.lookbackDays,
            'findings': report.findings.take(25).map((f) => {
                  ...f.toCompactJson(),
                  if (f.proposal != null)
                    'proposalType': f.proposal!.actionType.name,
                }).toList(),
            'duplicateBillGroups': briefForDups.duplicateBillGroups.take(15).toList(),
          },
          validTxIds: ids,
        );

      case 'get_categories':
        final allCats = await db.getAllCategories(includeSubCategories: true);
        return (
          data: {
            'categories': allCats
                .where((c) => c.categoryPk != '0')
                .map((c) => {
                      'categoryPk': c.categoryPk,
                      'name': c.name,
                      'income': c.income,
                    })
                .toList(),
          },
          validTxIds: emptyIds,
        );

      case 'get_budgets':
        if (!hasModule('budgets')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module budgets bị giới hạn',
                'Budgets module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final allBudgets =
            (await db.getAllBudgets()).where((b) => !b.archived).toList();
        return (
          data: {
            'budgets': allBudgets
                .map((b) => {
                      'budgetPk': b.budgetPk,
                      'name': b.name,
                      'amount': _round2(b.amount),
                      'reoccurrence': b.reoccurrence?.name ?? 'monthly',
                      'pinned': b.pinned,
                      'startDate': _isoDate(b.startDate),
                      'endDate': _isoDate(b.endDate),
                    })
                .toList(),
          },
          validTxIds: emptyIds,
        );

      case 'get_available_months':
        final coverage = await buildLedgerCoverageContext(
          db,
          allWallets,
          settings: resolvedSettings,
          now: currentNow,
          maxMonths: 24,
        );
        return (
          data: {
            'earliestDate': coverage['earliestDate'],
            'latestDate': coverage['latestDate'],
            'totalTxCount': coverage['totalPaidTxCount'],
            'months': coverage['recentActiveMonths'],
          },
          validTxIds: emptyIds,
        );

      case 'get_period_summary':
        if (!hasModule('summary')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module summary bị giới hạn',
                'Summary module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final resolved = resolvePeriodFromArgs(args, currentNow);
        final start =
            resolved?.start ?? DateTime(currentNow.year, currentNow.month, 1);
        final end = resolved?.end ?? currentNow;
        final facts = await buildSelectiveSummaryFacts(
          db,
          allWallets,
          start: start,
          end: end,
          periodLabel: resolved?.label,
          walletPks: scopedWalletPks,
          categoryPks: scopedCategoryPks,
          settings: resolvedSettings,
        );
        return (data: facts.toCompactJson(), validTxIds: facts.validTxIds);

      case 'search_transactions':
        if (!hasModule('transactions')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module transactions bị giới hạn',
                'Transactions module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final query = (args['query'] ?? '').toString().trim().toLowerCase();
        final limit = ((args['limit'] as num?)?.toInt() ?? 15).clamp(1, 25);
        final resolved = resolvePeriodFromArgs(args, currentNow);
        final start =
            resolved?.start ?? currentNow.subtract(const Duration(days: 90));
        final end =
            resolved?.end ?? currentNow.add(const Duration(days: 1));
        final minAmt = (args['minAmount'] as num?)?.toDouble();
        final maxAmt = (args['maxAmount'] as num?)?.toDouble();
        final walletSet = (scopedWalletPks != null && scopedWalletPks.isNotEmpty)
            ? scopedWalletPks.toSet()
            : null;
        final catSet = (scopedCategoryPks != null && scopedCategoryPks.isNotEmpty)
            ? scopedCategoryPks.toSet()
            : null;

        final cats = await db.getAllCategories(includeSubCategories: true);
        final catMap = {for (final c in cats) c.categoryPk: c};
        final allTxs = await db.select(db.transactions).get();
        allTxs.sort((a, b) => b.dateCreated.compareTo(a.dateCreated));

        final results = <Map<String, dynamic>>[];
        final ids = <String>{};
        for (final tx in allTxs) {
          if (!tx.paid || tx.categoryFk == '0') continue;
          if (tx.dateCreated.isBefore(start)) continue;
          if (tx.dateCreated.isAfter(end)) continue;
          if (walletSet != null && !walletSet.contains(tx.walletFk)) continue;
          if (catSet != null && !catSet.contains(tx.categoryFk)) continue;
          final converted = tx.amount *
              _safeRatio(allWallets, tx.walletFk, resolvedSettings);
          final absVal = converted.abs();
          if (minAmt != null && absVal < minAmt) continue;
          if (maxAmt != null && absVal > maxAmt) continue;
          final catName = catMap[tx.categoryFk]?.name ?? '';
          if (query.isNotEmpty) {
            final hay =
                '${tx.name} ${tx.note} $catName'.toLowerCase();
            if (!hay.contains(query)) continue;
          }
          ids.add(tx.transactionPk);
          results.add({
            'txId': tx.transactionPk,
            'name': tx.name.isNotEmpty ? tx.name : catName,
            'category': catName,
            'date': _isoDate(tx.dateCreated),
            'amount': _round2(converted),
            'note': tx.note,
          });
          if (results.length >= limit) break;
        }
        return (
          data: {'count': results.length, 'items': results},
          validTxIds: ids
        );

      case 'get_category_breakdown':
        if (!hasModule('summary') && !hasModule('transactions')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module bị giới hạn',
                'Module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final resolved = resolvePeriodFromArgs(args, currentNow);
        final start =
            resolved?.start ?? DateTime(currentNow.year, currentNow.month, 1);
        final end = resolved?.end ?? currentNow;
        final isIncome = args['isIncome'] is bool ? args['isIncome'] as bool : false;
        final facts = await buildSelectiveSummaryFacts(
          db,
          allWallets,
          start: start,
          end: end,
          periodLabel: resolved?.label,
          walletPks: scopedWalletPks,
          categoryPks: scopedCategoryPks,
          isIncome: isIncome,
          settings: resolvedSettings,
        );
        return (
          data: {
            'period': facts.periodLabel,
            'total': _round2(isIncome ? facts.income : facts.expense),
            'categories': facts.categoryBreakdown,
          },
          validTxIds: facts.validTxIds
        );

      case 'get_budget_status':
        if (!hasModule('budgets')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module budgets bị giới hạn',
                'Budgets module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final profile = await AiCopilotStorageRepository(db).getProfile();
        final brief = await buildDailyBriefFacts(
          db,
          allWallets,
          profile: profile,
          settings: resolvedSettings,
          now: currentNow,
        );
        return (data: brief.toCompactJson(), validTxIds: brief.validTxIds);

      case 'get_subscription_audit':
        if (!hasModule('transactions') && !hasModule('upcoming')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module subscription audit bị giới hạn',
                'Subscription audit module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final subDays =
            ((args['lookbackDays'] as num?)?.toInt() ?? 180).clamp(30, 365);
        final subReport = await AiSubscriptionAuditEngine.audit(
          db,
          allWallets,
          lookbackDays: subDays,
          now: currentNow,
          settings: resolvedSettings,
        );
        return (
          data: subReport.toCompactJson(),
          validTxIds: subReport.validTxIds,
        );

      case 'get_cashflow_forecast':
        final days = ((args['horizonDays'] as num?)?.toInt() ?? 30).clamp(7, 180);
        final cfReport = await CashFlowForecastEngine.computeForecast(
          db,
          horizonDays: days,
          now: currentNow,
        );
        return (data: cfReport.toToolJson(), validTxIds: emptyIds);

      case 'get_elastic_vault_plan':
        final payout = (args['payoutVnd'] as num?)?.round();
        final vaultPlan = await ElasticVaultEngine.computePlan(
          db,
          payoutOverrideVnd: payout,
          now: currentNow,
        );
        return (data: vaultPlan.toToolJson(), validTxIds: emptyIds);

      case 'get_tax_deduction_summary':
        final year = (args['year'] as num?)?.toInt();
        final quarter = (args['quarter'] as num?)?.toInt();
        final taxSum = await TaxTagRepository(db).summarizeByPeriod(
          year: year,
          quarter: quarter,
        );
        return (data: taxSum.toJson(), validTxIds: emptyIds);

      case 'get_wallet_balances':
        if (!hasModule('wallets')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module wallets bị giới hạn',
                'Wallets module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final walletSet = (scopedWalletPks != null && scopedWalletPks.isNotEmpty)
            ? scopedWalletPks.toSet()
            : null;
        final allTxs = await db.select(db.transactions).get();
        final balances = <String, double>{};
        for (final tx in allTxs) {
          if (!tx.paid) continue;
          balances[tx.walletFk] = (balances[tx.walletFk] ?? 0) + tx.amount;
        }
        final wallets = await db.getAllWallets();
        final out = <Map<String, dynamic>>[];
        for (final w in wallets) {
          if (walletSet != null && !walletSet.contains(w.walletPk)) continue;
          out.add({
            'walletPk': w.walletPk,
            'name': w.name,
            'currency': w.currency ?? 'vnd',
            'balance': _round2(balances[w.walletPk] ?? 0),
          });
        }
        return (data: {'wallets': out}, validTxIds: emptyIds);

      case 'get_upcoming_bills':
        if (!hasModule('upcoming')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module upcoming bị giới hạn',
                'Upcoming bills module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final daysAhead = ((args['days'] as num?)?.toInt() ?? 30).clamp(1, 90);
        final horizon = currentNow.add(Duration(days: daysAhead));
        final cats = await db.getAllCategories(includeSubCategories: true);
        final catMap = {for (final c in cats) c.categoryPk: c};
        final allTxs = await db.select(db.transactions).get();
        final upcoming = allTxs
            .where((t) =>
                !t.paid && !t.skipPaid && !t.dateCreated.isAfter(horizon))
            .toList()
          ..sort((a, b) => a.dateCreated.compareTo(b.dateCreated));
        final ids = <String>{};
        final items = upcoming.take(15).map((t) {
          ids.add(t.transactionPk);
          return {
            'txId': t.transactionPk,
            'name': t.name.isNotEmpty
                ? t.name
                : (catMap[t.categoryFk]?.name ??
                    AiCopilotL10n.current.t('Lịch hẹn', 'Scheduled bill')),
            'date': _isoDate(t.dateCreated),
            'amount': _round2(
              t.amount * _safeRatio(allWallets, t.walletFk, resolvedSettings),
            ),
          };
        }).toList(growable: false);
        return (
          data: {'count': items.length, 'items': items},
          validTxIds: ids
        );

      case 'get_goals_and_loans':
        if (!hasModule('goals') && !hasModule('loans')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module goals/loans bị giới hạn',
                'Goals/loans module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final pf = await buildPortfolioAndGoalsFacts(
          db,
          allWallets,
          settings: resolvedSettings,
          now: currentNow,
        );
        return (
          data: {
            'goals': pf.goals,
            'loans': {
              'owedToYou': _round2(pf.owedToYou),
              'youOwe': _round2(pf.youOwe),
              'activeCount': pf.activeLoanCount,
            },
          },
          validTxIds: emptyIds
        );

      case 'get_stock_portfolio':
        if (!hasModule('stocks')) {
          return (
            data: {
              'error': AiCopilotL10n.current.t(
                'Module stocks bị giới hạn',
                'Stocks module is restricted',
              ),
            },
            validTxIds: emptyIds,
          );
        }
        final pf = await buildPortfolioAndGoalsFacts(
          db,
          allWallets,
          settings: resolvedSettings,
          now: currentNow,
        );
        return (
          data: pf.toCompactJson()['stocks'] as Map<String, dynamic>,
          validTxIds: emptyIds
        );

      default:
        return (
          data: {
            'error': AiCopilotL10n.current.t(
              'Tool không được hỗ trợ: $toolName',
              'Unsupported tool: $toolName',
            ),
          },
          validTxIds: emptyIds,
        );
    }
  }
}

import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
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
  }) async {
    final resolvedSettings = _safeSettings(settings);
    final currentNow = now ?? DateTime.now();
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
        final catName = catMap[tx.categoryFk]?.name ?? 'Khác';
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
    String budgetSourceLabel = 'Chưa đặt hạn mức';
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
      budgetSourceLabel = 'Hạn mức cá nhân';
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
            : (catMap[tx.categoryFk]?.name ?? 'Hóa đơn'),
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
      final catName = catMap[tx.categoryFk]?.name ?? 'Khác';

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
          final catName = catMap[tx.categoryFk]?.name ?? 'Khác';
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
            : (catMap[e.tx.categoryFk]?.name ?? 'Giao dịch'),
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
        warnings.add('${e.key} chiếm ${_round2(weight)}% danh mục');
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

  /// Executes one of the 8 read-only local query tools while strictly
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

    DateTime parseDate(Object? raw, DateTime fallback) {
      if (raw is String && raw.trim().isNotEmpty) {
        return DateTime.tryParse(raw.trim()) ?? fallback;
      }
      return fallback;
    }

    switch (toolName) {
      case 'get_period_summary':
        if (!hasModule('summary')) {
          return (data: {'error': 'Module summary bị giới hạn'}, validTxIds: emptyIds);
        }
        final start = parseDate(
          args['start'],
          DateTime(currentNow.year, currentNow.month, 1),
        );
        final end = parseDate(args['end'], currentNow);
        final facts = await buildSelectiveSummaryFacts(
          db,
          allWallets,
          start: start,
          end: end,
          walletPks: scopedWalletPks,
          categoryPks: scopedCategoryPks,
          settings: resolvedSettings,
        );
        return (data: facts.toCompactJson(), validTxIds: facts.validTxIds);

      case 'search_transactions':
        if (!hasModule('transactions')) {
          return (
            data: {'error': 'Module transactions bị giới hạn'},
            validTxIds: emptyIds
          );
        }
        final query = (args['query'] ?? '').toString().trim().toLowerCase();
        final limit = ((args['limit'] as num?)?.toInt() ?? 15).clamp(1, 25);
        final start = args['start'] != null
            ? DateTime.tryParse(args['start'].toString())
            : currentNow.subtract(const Duration(days: 90));
        final end = args['end'] != null
            ? DateTime.tryParse(args['end'].toString())
            : currentNow.add(const Duration(days: 1));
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
          if (start != null && tx.dateCreated.isBefore(start)) continue;
          if (end != null && tx.dateCreated.isAfter(end)) continue;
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
            data: {'error': 'Module bị giới hạn'},
            validTxIds: emptyIds
          );
        }
        final start = parseDate(
          args['start'],
          DateTime(currentNow.year, currentNow.month, 1),
        );
        final end = parseDate(args['end'], currentNow);
        final isIncome = args['isIncome'] is bool ? args['isIncome'] as bool : false;
        final facts = await buildSelectiveSummaryFacts(
          db,
          allWallets,
          start: start,
          end: end,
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
            data: {'error': 'Module budgets bị giới hạn'},
            validTxIds: emptyIds
          );
        }
        final brief = await buildDailyBriefFacts(
          db,
          allWallets,
          profile: AiFinancialProfile.empty(),
          settings: resolvedSettings,
          now: currentNow,
        );
        return (data: brief.toCompactJson(), validTxIds: brief.validTxIds);

      case 'get_wallet_balances':
        if (!hasModule('wallets')) {
          return (
            data: {'error': 'Module wallets bị giới hạn'},
            validTxIds: emptyIds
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
            data: {'error': 'Module upcoming bị giới hạn'},
            validTxIds: emptyIds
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
                : (catMap[t.categoryFk]?.name ?? 'Lịch hẹn'),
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
            data: {'error': 'Module goals/loans bị giới hạn'},
            validTxIds: emptyIds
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
            data: {'error': 'Module stocks bị giới hạn'},
            validTxIds: emptyIds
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
          data: {'error': 'Tool không được hỗ trợ: $toolName'},
          validTxIds: emptyIds
        );
    }
  }
}

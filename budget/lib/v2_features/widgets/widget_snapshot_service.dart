import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/budgetPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'widget_localization.dart';
import 'widget_snapshot_models.dart';

typedef WidgetMoneyFormatter = String Function(
  AllWallets allWallets,
  double amount, {
  bool compact,
});

/// Computes a consistent snapshot for all 14 Android home-screen widgets and
/// the in-app Widgets Gallery using the app's exact Drift queries & formatting.
class WidgetSnapshotBuilder {
  static String defaultFormatMoney(
    AllWallets allWallets,
    double amount, {
    bool compact = false,
  }) {
    return convertToMoney(
      allWallets,
      amount,
      forceCompactNumberFormatter: compact,
    );
  }

  static Future<WidgetSnapshot> build(
    FinanceDatabase db, {
    required AllWallets allWallets,
    Map<String, dynamic>? settings,
    DateTime? now,
    String? systemLocaleCode,
    String? currencySymbolOverride,
    WidgetMoneyFormatter? moneyFormatter,
  }) async {
    final DateTime currentNow = now ?? DateTime.now();
    final Map<String, dynamic> resolvedSettings =
        settings ?? _safeReadAppSettings();
    final String lang = WidgetLocalization.resolveAppLanguage(
      settings: resolvedSettings,
      systemLocaleCode: systemLocaleCode,
    );
    final String symbol = currencySymbolOverride ??
        (allWallets.list.isNotEmpty ? getCurrencyString(allWallets) : '₫');
    final WidgetMoneyFormatter fmt = moneyFormatter ?? defaultFormatMoney;

    String money(double value, {bool compact = false}) =>
        fmt(allWallets, value, compact: compact);

    // 1) Net Worth (exact match with HomePageNetWorth & RenderHomePageWidgets)
    double netWorthTotal = 0;
    int netWorthCount = 0;
    List<String>? netWorthWalletPks;
    if (allWallets.list.isNotEmpty) {
      final List<TransactionWallet> pinnedNetWorth =
          await db.getAllPinnedWallets(HomePageWidgetDisplay.NetWorth).$2;
      final List<String> pks =
          pinnedNetWorth.map((w) => w.walletPk).toList(growable: false);
      if (pks.isNotEmpty && resolvedSettings['netWorthAllWallets'] != true) {
        netWorthWalletPks = pks;
      }
      final TotalWithCount? nw = await db
          .watchTotalWithCountOfWallet(
            isIncome: null,
            allWallets: allWallets,
            followCustomPeriodCycle: true,
            cycleSettingsExtension: 'NetWorth',
            searchFilters: SearchFilters(walletPks: netWorthWalletPks ?? []),
          )
          .first;
      netWorthTotal = nw?.total ?? 0;
      netWorthCount = nw?.count ?? 0;

      // Include non-cash securities value (stock market value - margin debt)
      // so Android Home-screen Net Worth widget matches HomePageNetWorth 100%.
      final stockConfigs = await db.getActiveSecuritiesConfigs();
      if (stockConfigs.isNotEmpty) {
        final stockTradesRows = await db.getAllActiveStockTrades();
        final quoteRows = await db.getStockQuotesMap();
        final quoteSnaps = {
          for (final e in quoteRows.entries)
            e.key: StockDatabaseDao.quoteEntryToSnapshot(e.value),
        };
        final vndToPrimary = amountRatioToPrimaryCurrency(
          allWallets,
          'vnd',
          appStateSettingsPassed: resolvedSettings,
        );
        for (final cfg in stockConfigs) {
          if (netWorthWalletPks != null &&
              !netWorthWalletPks.contains(cfg.walletPk)) {
            continue;
          }
          final walletTrades = stockTradesRows
              .where((t) => t.walletFk == cfg.walletPk)
              .map(StockDatabaseDao.tradeEntryToRecord)
              .toList(growable: false);
          final summary = StockAccountingEngine.computeWalletSummary(
            config: StockDatabaseDao.configEntryToModel(cfg),
            cashVnd: 0,
            trades: walletTrades,
            quotesBySymbol: quoteSnaps,
          );
          netWorthTotal +=
              summary.netWorthNonCashDeltaVnd.toDouble() * vndToPrimary;
        }
      }
    }

    // 2) Saved Transactions tab filters (same rule as TransactionsListPage)
    final SearchFilters txFilters = SearchFilters();
    final dynamic savedFilterStr =
        resolvedSettings['transactionsListPageSetFiltersString'];
    if (savedFilterStr is String && savedFilterStr.trim().isNotEmpty) {
      txFilters.loadFilterString(
        savedFilterStr,
        skipDateTimeRange: true,
        skipSearchQuery: true,
      );
    }

    final DateTime monthStart =
        DateTime(currentNow.year, currentNow.month, 1);
    final DateTime monthEnd =
        DateTime(currentNow.year, currentNow.month + 1, 0, 23, 59, 59, 999);

    final List<TransactionWithCategory> monthRows = await db
        .getTransactionCategoryWithDay(
          monthStart,
          monthEnd,
          budgetTransactionFilters: null,
          memberTransactionFilters: null,
          searchFilters: txFilters,
          limit: 5000,
        )
        .first;

    double monthIncome = 0;
    double monthExpense = 0; // negative
    double todayExpense = 0; // negative
    final DateTime todayDay = currentNow.justDay();

    for (final row in monthRows) {
      final tx = row.transaction;
      if (!tx.paid || tx.categoryFk == '0') continue;
      final double converted = tx.amount *
          amountRatioToPrimaryCurrencyGivenPk(
            allWallets,
            tx.walletFk,
            appStateSettingsPassed: resolvedSettings,
          );
      if (converted > 0) {
        monthIncome += converted;
      } else if (converted < 0) {
        monthExpense += converted;
      }
      if (tx.dateCreated.justDay() == todayDay && converted < 0) {
        todayExpense += converted;
      }
    }
    final double monthBalance = monthIncome + monthExpense;

    // Net worth change % this month relative to net worth at start of month
    double monthAllCashflow = 0;
    for (final row in monthRows) {
      final tx = row.transaction;
      if (!tx.paid) continue;
      if (netWorthWalletPks != null &&
          !netWorthWalletPks.contains(tx.walletFk)) {
        continue;
      }
      monthAllCashflow += tx.amount *
          amountRatioToPrimaryCurrencyGivenPk(
            allWallets,
            tx.walletFk,
            appStateSettingsPassed: resolvedSettings,
          );
    }
    final double startOfMonthNetWorth = netWorthTotal - monthAllCashflow;
    double? netWorthChangePct;
    String? netWorthDeltaLabel;
    if (startOfMonthNetWorth.abs() > 1e-6 && monthAllCashflow.abs() > 1e-6) {
      netWorthChangePct =
          (monthAllCashflow / startOfMonthNetWorth.abs()) * 100.0;
      final String sign = netWorthChangePct >= 0 ? '+' : '';
      netWorthDeltaLabel =
          '$sign${netWorthChangePct.toStringAsFixed(1)}% ${WidgetLocalization.text(lang, 'w_this_month')}';
    }

    // 3) Weekly spending (Mon..Sun of current week, expenses only)
    final int daysSinceMon = currentNow.weekday - DateTime.monday;
    final DateTime weekStart = DateTime(
      currentNow.year,
      currentNow.month,
      currentNow.day,
    ).subtract(Duration(days: daysSinceMon));
    final DateTime weekEnd = weekStart
        .add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));

    final List<TransactionWithCategory> weekRows = await db
        .getTransactionCategoryWithDay(
          weekStart,
          weekEnd,
          budgetTransactionFilters: null,
          memberTransactionFilters: null,
          searchFilters: txFilters,
          limit: 2000,
        )
        .first;

    final List<double> dailyExpense = List<double>.filled(7, 0);
    for (final row in weekRows) {
      final tx = row.transaction;
      if (!tx.paid || tx.categoryFk == '0') continue;
      final double converted = tx.amount *
          amountRatioToPrimaryCurrencyGivenPk(
            allWallets,
            tx.walletFk,
            appStateSettingsPassed: resolvedSettings,
          );
      if (converted >= 0) continue;
      final int dayIdx = tx.dateCreated.justDay().difference(weekStart).inDays;
      if (dayIdx >= 0 && dayIdx < 7) {
        dailyExpense[dayIdx] += converted.abs();
      }
    }
    final double weeklyTotal =
        dailyExpense.fold<double>(0, (acc, v) => acc + v);
    final double weeklyAvg = weeklyTotal / 7.0;
    final double maxDayExpense = dailyExpense.reduce(math.max);
    final List<String> weekdayLabels = WidgetLocalization.weekdayLabels(lang);
    final List<WidgetDayBar> weekDays = [
      for (int i = 0; i < 7; i++)
        WidgetDayBar(
          label: weekdayLabels[i],
          amountRaw: dailyExpense[i],
          amountFormatted: money(dailyExpense[i], compact: true),
          isPeak: maxDayExpense > 0 && dailyExpense[i] == maxDayExpense,
          isToday: weekStart.add(Duration(days: i)) == todayDay,
        ),
    ];

    // 4) 12-month trend (supports 3/6/12m config slicing cleanly)
    final DateTime trendStart =
        DateTime(currentNow.year, currentNow.month - 11, 1);
    final List<TransactionWithCategory> trendRows = await db
        .getTransactionCategoryWithDay(
          trendStart,
          monthEnd,
          budgetTransactionFilters: null,
          memberTransactionFilters: null,
          searchFilters: txFilters,
          limit: 15000,
        )
        .first;

    final Map<String, double> monthIncomeMap = {};
    final Map<String, double> monthExpenseMap = {};
    for (final row in trendRows) {
      final tx = row.transaction;
      if (!tx.paid || tx.categoryFk == '0') continue;
      final double converted = tx.amount *
          amountRatioToPrimaryCurrencyGivenPk(
            allWallets,
            tx.walletFk,
            appStateSettingsPassed: resolvedSettings,
          );
      final String ymKey = '${tx.dateCreated.year}-${tx.dateCreated.month}';
      if (converted > 0) {
        monthIncomeMap[ymKey] = (monthIncomeMap[ymKey] ?? 0) + converted;
      } else if (converted < 0) {
        monthExpenseMap[ymKey] =
            (monthExpenseMap[ymKey] ?? 0) + converted.abs();
      }
    }

    final List<WidgetTrendPoint> months12 = <WidgetTrendPoint>[];
    // Reconstruct running end-of-month net worth backwards from current net worth
    double runningNw = netWorthTotal;
    final List<double> monthNetWorthEnds = List<double>.filled(12, netWorthTotal);
    for (int idx = 11; idx >= 0; idx--) {
      monthNetWorthEnds[idx] = runningNw;
      final DateTime mDate =
          DateTime(currentNow.year, currentNow.month - (11 - idx), 1);
      final String ymKey = '${mDate.year}-${mDate.month}';
      final double netFlow =
          (monthIncomeMap[ymKey] ?? 0) - (monthExpenseMap[ymKey] ?? 0);
      runningNw -= netFlow;
    }
    for (int idx = 0; idx < 12; idx++) {
      final DateTime mDate =
          DateTime(currentNow.year, currentNow.month - (11 - idx), 1);
      final String ymKey = '${mDate.year}-${mDate.month}';
      months12.add(
        WidgetTrendPoint(
          shortLabel: WidgetLocalization.shortMonthLabel(lang, mDate),
          incomeRaw: monthIncomeMap[ymKey] ?? 0,
          expenseRaw: monthExpenseMap[ymKey] ?? 0,
          netWorthRaw: monthNetWorthEnds[idx],
        ),
      );
    }

    double peakForLast(int count) {
      final Iterable<WidgetTrendPoint> slice =
          months12.skip(math.max(0, months12.length - count));
      double maxVal = 0;
      for (final p in slice) {
        maxVal = math.max(maxVal, math.max(p.incomeRaw, p.expenseRaw));
      }
      return maxVal;
    }

    // 5) Spending categories (current month, top 4 + Other)
    WidgetCategoriesData categoriesData = WidgetCategoriesData(
      hasData: false,
      totalRaw: 0,
      totalFormatted: money(0),
      slices: const [],
    );
    if (allWallets.list.isNotEmpty) {
      final List<CategoryWithTotal> catTotals = await db
          .watchTotalSpentInEachCategoryInTimeRangeFromCategories(
            allWallets: allWallets,
            start: monthStart,
            end: monthEnd,
            categoryFks: null,
            categoryFksExclude: null,
            budgetTransactionFilters: null,
            memberTransactionFilters: null,
            isIncome: false,
          )
          .first;

      final List<CategoryWithTotal> nonZero = catTotals
          .where((c) => c.total.abs() > 0 && c.category.categoryPk != '0')
          .toList()
        ..sort((a, b) => b.total.abs().compareTo(a.total.abs()));

      if (nonZero.isNotEmpty) {
        final double sumTotal =
            nonZero.fold<double>(0, (acc, c) => acc + c.total.abs());
        final List<WidgetCategorySlice> slices = <WidgetCategorySlice>[];
        final topCount = math.min(4, nonZero.length);
        double shownSum = 0;
        for (int i = 0; i < topCount; i++) {
          final item = nonZero[i];
          final double val = item.total.abs();
          shownSum += val;
          final double pct = sumTotal > 0 ? (val / sumTotal) * 100.0 : 0;
          slices.add(
            WidgetCategorySlice(
              categoryPk: item.category.categoryPk,
              name: item.category.name,
              amountRaw: val,
              amountFormatted: money(val),
              percent: pct,
              colorHex: item.category.colour ?? '#4D96FF',
              iconName: item.category.iconName ?? '',
              isOther: false,
            ),
          );
        }
        if (nonZero.length > 4) {
          final double otherVal = math.max(0, sumTotal - shownSum);
          if (otherVal > 0) {
            slices.add(
              WidgetCategorySlice(
                categoryPk: '__other__',
                name: WidgetLocalization.text(lang, 'w_other'),
                amountRaw: otherVal,
                amountFormatted: money(otherVal),
                percent: sumTotal > 0 ? (otherVal / sumTotal) * 100.0 : 0,
                colorHex: '#94A3B8',
                iconName: 'mi:more_horiz',
                isOther: true,
              ),
            );
          }
        }
        categoriesData = WidgetCategoriesData(
          hasData: true,
          totalRaw: sumTotal,
          totalFormatted: money(sumTotal),
          slices: slices,
        );
      }
    }

    // 6) Active Monthly Budget
    WidgetBudgetData budgetData = WidgetBudgetData(
      hasBudget: false,
      budgetPk: null,
      name: '',
      title: WidgetLocalization.formatBudgetMonthTitle(lang, currentNow),
      usedRaw: 0,
      leftRaw: 0,
      limitRaw: 0,
      usedFormatted: money(0),
      leftFormatted: money(0),
      limitFormatted: money(0),
      percentUsed: 0,
      isOverBudget: false,
    );
    final List<Budget> allBudgets = await db.getAllBudgets();
    final List<Budget> activeBudgets =
        allBudgets.where((b) => !b.archived).toList();
    if (activeBudgets.isNotEmpty) {
      // Prefer pinned budget or monthly budget active for currentNow
      Budget chosen = activeBudgets.first;
      for (final b in activeBudgets) {
        final DateTimeRange range = getBudgetDate(b, currentNow);
        final bool inRange = !currentNow.isBefore(range.start) &&
            !currentNow.isAfter(range.end);
        if (inRange && b.pinned) {
          chosen = b;
          break;
        }
        if (inRange && chosen == activeBudgets.first) {
          chosen = b;
        }
      }
      final double limitAmt = budgetAmountToPrimaryCurrency(allWallets, chosen);
      final DateTimeRange budgetRange = getBudgetDate(chosen, currentNow);
      double totalSpent = 0;
      if (allWallets.list.isNotEmpty) {
        final List<CategoryWithTotal> spentList = await db
            .watchTotalSpentInEachCategoryInTimeRangeFromCategories(
              allWallets: allWallets,
              start: budgetRange.start,
              end: budgetRange.end,
              categoryFks: chosen.categoryFks,
              categoryFksExclude: chosen.categoryFksExclude,
              budgetTransactionFilters: chosen.budgetTransactionFilters,
              memberTransactionFilters: chosen.memberTransactionFilters,
              onlyShowTransactionsBelongingToBudgetPk:
                  chosen.sharedKey != null || chosen.addedTransactionsOnly
                      ? chosen.budgetPk
                      : null,
              budget: chosen,
            )
            .first;
        for (final c in spentList) {
          totalSpent += c.total;
        }
      }
      totalSpent = totalSpent * determineBudgetPolarity(chosen);
      final double leftAmt = limitAmt - totalSpent;
      final double pctUsed =
          limitAmt > 0 ? ((totalSpent / limitAmt) * 100.0).clamp(0, 999) : 0;
      budgetData = WidgetBudgetData(
        hasBudget: true,
        budgetPk: chosen.budgetPk,
        name: chosen.name,
        title: WidgetLocalization.formatBudgetMonthTitle(lang, currentNow),
        usedRaw: totalSpent,
        leftRaw: leftAmt,
        limitRaw: limitAmt,
        usedFormatted: money(totalSpent),
        leftFormatted: money(leftAmt),
        limitFormatted: money(limitAmt),
        percentUsed: pctUsed,
        isOverBudget: leftAmt < 0,
      );
    }

    // 7) Loans (Owed to you / You owe matching CreditDebtTransactions)
    double owedToYou = 0;
    double youOwe = 0;
    int loansCount = 0;
    if (allWallets.list.isNotEmpty) {
      final TotalWithCount? lentSnap = await db
          .watchTotalWithCountOfCreditDebt(
            allWallets: allWallets,
            isCredit: true,
            selectedTab: null,
          )
          .first;
      final TotalWithCount? lentOffsetSnap = await db
          .watchTotalWithCountOfCreditDebtLongTermLoansOffset(
            allWallets: allWallets,
            isCredit: true,
            selectedTab: null,
          )
          .first;
      final TotalWithCount? borrowedSnap = await db
          .watchTotalWithCountOfCreditDebt(
            allWallets: allWallets,
            isCredit: false,
            selectedTab: null,
          )
          .first;
      final TotalWithCount? borrowedOffsetSnap = await db
          .watchTotalWithCountOfCreditDebtLongTermLoansOffset(
            allWallets: allWallets,
            isCredit: false,
            selectedTab: null,
          )
          .first;

      final double lentRaw =
          -((lentSnap?.total ?? 0) + (lentOffsetSnap?.total ?? 0));
      final double borrowedRaw =
          (borrowedSnap?.total ?? 0) + (borrowedOffsetSnap?.total ?? 0);
      owedToYou = lentRaw > 0 ? lentRaw : 0;
      youOwe = borrowedRaw > 0 ? borrowedRaw : 0;
      loansCount = (lentSnap?.count ?? 0) + (borrowedSnap?.count ?? 0);
    }

    final List<Objective> longTermLoans = await db.getAllObjectives(
      objectiveType: ObjectiveType.loan,
      isArchived: false,
    );
    DateTime? nextLoanDue;
    double totalLoanPrincipal = 0;
    double totalLoanPaid = 0;
    for (final loan in longTermLoans) {
      if (loan.endDate != null &&
          (nextLoanDue == null || loan.endDate!.isBefore(nextLoanDue))) {
        nextLoanDue = loan.endDate;
      }
      final double objAmt = objectiveAmountToPrimaryCurrency(allWallets, loan);
      if (allWallets.list.isNotEmpty && objAmt > 0) {
        final double txSum =
            await db.watchTotalTowardsObjective(allWallets, loan).first ?? 0;
        final double paidAmt = txSum.abs();
        totalLoanPrincipal += objAmt;
        totalLoanPaid += math.min(paidAmt, objAmt);
      }
    }
    final double loanPaidPct = totalLoanPrincipal > 0
        ? ((totalLoanPaid / totalLoanPrincipal) * 100.0).clamp(0, 100)
        : 0;

    final WidgetLoansData loansData = WidgetLoansData(
      hasLoans: owedToYou > 0 || youOwe > 0 || loansCount > 0 || longTermLoans.isNotEmpty,
      owedToYouRaw: owedToYou,
      youOweRaw: youOwe,
      owedToYouFormatted: money(owedToYou),
      youOweFormatted: money(youOwe),
      paidPercent: loanPaidPct,
      remainingFormatted: money(youOwe > 0 ? youOwe : owedToYou),
      nextDueLabel: nextLoanDue != null
          ? WidgetLocalization.text(lang, 'w_next_due', {
              'date': WidgetLocalization.shortDayMonth(lang, nextLoanDue),
            })
          : null,
      count: loansCount,
    );

    // 8) Savings Goals (ObjectiveType.goal, !archived)
    final List<Objective> goalRows = await db.getAllObjectives(
      objectiveType: ObjectiveType.goal,
      isArchived: false,
    );
    final List<WidgetGoalItem> goalsList = <WidgetGoalItem>[];
    for (final goal in goalRows) {
      final double target =
          objectiveAmountToPrimaryCurrency(allWallets, goal);
      double progress = 0;
      if (allWallets.list.isNotEmpty) {
        progress =
            await db.watchTotalTowardsObjective(allWallets, goal).first ?? 0;
        if (!goal.income) progress = progress * -1;
      }
      final double clampedProgress = math.max(0, progress);
      final double pct = target > 0
          ? ((clampedProgress / target) * 100.0).clamp(0, 999)
          : 0;
      goalsList.add(
        WidgetGoalItem(
          objectivePk: goal.objectivePk,
          name: goal.name,
          currentRaw: clampedProgress,
          targetRaw: target,
          currentFormatted: money(clampedProgress),
          targetFormatted: money(target),
          percent: pct,
          colorHex: goal.colour ?? '#0075DE',
          isPinned: goal.pinned,
        ),
      );
    }

    // 9) Subscriptions & Scheduled (next 3-4 due/upcoming items)
    final List<TransactionCategory> allCats =
        await db.getAllCategories(includeSubCategories: true);
    final Map<String, TransactionCategory> catByPk = {
      for (final c in allCats) c.categoryPk: c,
    };

    final Map<String, Transaction> upcomingByPk = {};
    for (final t in await db.getAllSubscriptions().$2) {
      upcomingByPk[t.transactionPk] = t;
    }
    for (final t in await db.getAllOverdueUpcomingTransactions().$2) {
      upcomingByPk[t.transactionPk] = t;
    }
    for (final t in await db.getAllUpcomingTransactions()) {
      upcomingByPk[t.transactionPk] = t;
    }

    final List<Transaction> upcomingSorted = upcomingByPk.values
        .where((t) => !t.paid && !t.skipPaid)
        .toList()
      ..sort((a, b) => a.dateCreated.compareTo(b.dateCreated));

    final List<WidgetUpcomingItem> upcomingList = <WidgetUpcomingItem>[];
    for (final tx in upcomingSorted.take(4)) {
      final cat = catByPk[tx.categoryFk];
      final double amt = tx.amount.abs() *
          amountRatioToPrimaryCurrencyGivenPk(
            allWallets,
            tx.walletFk,
            appStateSettingsPassed: resolvedSettings,
          );
      final bool isOverdue = tx.dateCreated.isBefore(todayDay);
      upcomingList.add(
        WidgetUpcomingItem(
          transactionPk: tx.transactionPk,
          name: tx.name.isNotEmpty
              ? tx.name
              : (cat?.name ?? WidgetLocalization.text(lang, 'w_subs')),
          dateLabel: WidgetLocalization.shortDayMonth(lang, tx.dateCreated),
          amountRaw: amt,
          amountFormatted: money(amt),
          isOverdue: isOverdue,
          isSubscription: tx.type == TransactionSpecialType.subscription,
          colorHex: cat?.colour ?? '#0075DE',
          iconName: cat?.iconName ?? '',
          badgeLabel: WidgetLocalization.text(
            lang,
            isOverdue ? 'w_overdue_badge' : 'w_due_badge',
          ),
        ),
      );
    }

    // 10) Recent transactions (last 3 paid non-balance-adjustment)
    final List<TransactionWithCategory> recentRows = await db
        .getTransactionCategoryWithDay(
          null,
          currentNow.add(const Duration(days: 1)),
          budgetTransactionFilters: null,
          memberTransactionFilters: null,
          limit: 20,
        )
        .first;
    final List<WidgetRecentTxItem> recentItems = <WidgetRecentTxItem>[];
    for (final row in recentRows) {
      final tx = row.transaction;
      if (!tx.paid || tx.categoryFk == '0') continue;
      if (tx.dateCreated.isAfter(currentNow.add(const Duration(days: 1)))) {
        continue;
      }
      final double converted = tx.amount *
          amountRatioToPrimaryCurrencyGivenPk(
            allWallets,
            tx.walletFk,
            appStateSettingsPassed: resolvedSettings,
          );
      recentItems.add(
        WidgetRecentTxItem(
          transactionPk: tx.transactionPk,
          name: tx.name.isNotEmpty ? tx.name : row.category.name,
          categoryName: row.category.name,
          amountRaw: converted,
          amountFormatted: money(converted.abs()),
          isIncome: converted > 0,
          colorHex: row.category.colour ?? '#0075DE',
          iconName: row.category.iconName ?? '',
        ),
      );
      if (recentItems.length >= 3) break;
    }

    return WidgetSnapshot(
      generatedAtMs: currentNow.millisecondsSinceEpoch,
      languageCode: lang,
      currencySymbol: symbol,
      netWorthRaw: netWorthTotal,
      netWorthFormatted: money(netWorthTotal),
      netWorthCount: netWorthCount,
      netWorthCountLabel:
          WidgetLocalization.formatTxCount(lang, netWorthCount),
      netWorthMonthChangePct: netWorthChangePct,
      netWorthDeltaLabel: netWorthDeltaLabel,
      todaySpentRaw: todayExpense,
      todaySpentFormatted:
          todayExpense < 0 ? money(todayExpense) : money(0),
      monthIncomeRaw: monthIncome,
      monthExpenseRaw: monthExpense,
      monthBalanceRaw: monthBalance,
      monthIncomeFormatted: money(monthIncome.abs()),
      monthExpenseFormatted: money(monthExpense.abs()),
      monthBalanceFormatted: money(monthBalance),
      budget: budgetData,
      categories: categoriesData,
      loans: loansData,
      goals: goalsList,
      weekly: WidgetWeeklyData(
        totalRaw: weeklyTotal,
        avgRaw: weeklyAvg,
        totalFormatted: money(weeklyTotal),
        avgFormatted: money(weeklyAvg, compact: true),
        days: weekDays,
      ),
      trend: WidgetTrendData(
        months12: months12,
        peak3Formatted: WidgetLocalization.text(
          lang,
          'w_peak',
          {'amount': money(peakForLast(3), compact: true)},
        ),
        peak6Formatted: WidgetLocalization.text(
          lang,
          'w_peak',
          {'amount': money(peakForLast(6), compact: true)},
        ),
        peak12Formatted: WidgetLocalization.text(
          lang,
          'w_peak',
          {'amount': money(peakForLast(12), compact: true)},
        ),
      ),
      upcoming: upcomingList,
      recentTransactions: recentItems,
      aiBrief: await DailyBriefService.buildWidgetAiBriefData(
        db,
        allWallets,
        settings: resolvedSettings,
        now: currentNow,
        moneyFormatter: fmt,
      ),
      strings: WidgetLocalization.allForLanguage(lang),
    );
  }

  static Map<String, dynamic> _safeReadAppSettings() {
    try {
      return appStateSettings;
    } catch (_) {
      return const <String, dynamic>{};
    }
  }
}

/// Global debounced bridge keeping SharedPreferences `widget_snapshot_v1` and
/// all Android home-screen widgets up-to-date within ~400ms of any DB write,
/// settings change (language/currency/theme/cycle), or sync pull.
class WidgetSyncCoordinator {
  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/v2_widgets');
  static const String snapshotPrefsKey = 'widget_snapshot_v1';

  static Timer? _debounceTimer;
  static bool _isRefreshing = false;
  static bool _pendingAgain = false;

  static void scheduleRefresh({
    Duration delay = const Duration(milliseconds: 500),
  }) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      refreshAndBroadcast();
    });
  }

  static Future<WidgetSnapshot?> refreshAndBroadcast({
    FinanceDatabase? dbOverride,
    Map<String, dynamic>? settingsOverride,
  }) async {
    if (kIsWeb) return null;
    if (_isRefreshing) {
      _pendingAgain = true;
      return null;
    }
    _isRefreshing = true;
    try {
      final FinanceDatabase db = dbOverride ?? database;
      final List<TransactionWallet> walletList = await db.getAllWallets();
      final AllWallets allWallets = AllWallets(
        list: walletList,
        indexedByPk: {for (final w in walletList) w.walletPk: w},
      );
      final WidgetSnapshot snapshot = await WidgetSnapshotBuilder.build(
        db,
        allWallets: allWallets,
        settings: settingsOverride,
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final String jsonPayload = jsonEncode(snapshot.toJson());
        await HomeWidget.setAppGroupId('WIDGET_GROUP_ID');
        await HomeWidget.saveWidgetData<String>(snapshotPrefsKey, jsonPayload);
        // Also keep legacy keys updated for smooth transitions
        await HomeWidget.saveWidgetData<String>(
          'netWorthTitle',
          snapshot.strings['w_net_worth'] ?? 'Net worth',
        );
        await HomeWidget.saveWidgetData<String>(
          'netWorthAmount',
          snapshot.netWorthFormatted,
        );
        await HomeWidget.saveWidgetData<String>(
          'netWorthTransactionsNumber',
          snapshot.netWorthCountLabel,
        );

        try {
          await _channel.invokeMethod<bool>('refreshAllWidgets');
        } catch (_) {
          for (final type in EzWidgetType.values) {
            await HomeWidget.updateWidget(name: type.providerClass);
          }
        }
      }
      return snapshot;
    } catch (e) {
      debugPrint('WidgetSyncCoordinator error: $e');
      return null;
    } finally {
      _isRefreshing = false;
      if (_pendingAgain) {
        _pendingAgain = false;
        scheduleRefresh(delay: const Duration(milliseconds: 200));
      }
    }
  }

  /// Renders a live bitmap PNG via the single shared Android renderer so the
  /// in-app Widgets Gallery always matches home-screen widgets 1:1.
  static Future<Uint8List?> renderPreviewBytes({
    required EzWidgetType widgetType,
    required EzWidgetTheme theme,
    required int widthDp,
    required int heightDp,
    bool hideAmounts = false,
    String? goalPk,
    int trendMonths = 6,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('renderWidgetPreview', {
        'widgetType': widgetType.id,
        'theme': theme.id,
        'widthDp': widthDp,
        'heightDp': heightDp,
        'hideAmounts': hideAmounts,
        'goalPk': goalPk,
        'trendMonths': trendMonths,
      });
    } catch (e) {
      debugPrint('renderWidgetPreview error: $e');
      return null;
    }
  }

  static Future<bool> requestPinWidget({
    required EzWidgetType widgetType,
    required EzWidgetTheme theme,
    bool hideAmounts = false,
    String? goalPk,
    int trendMonths = 6,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final bool? supported = await _channel.invokeMethod<bool>('requestPinWidget', {
        'widgetType': widgetType.id,
        'providerClass': widgetType.providerClass,
        'theme': theme.id,
        'hideAmounts': hideAmounts,
        'goalPk': goalPk,
        'trendMonths': trendMonths,
      });
      return supported ?? false;
    } catch (e) {
      debugPrint('requestPinWidget error: $e');
      return false;
    }
  }
}

/// Background entrypoint invoked by Android WorkManager / midnight rollover /
/// system boot when the UI process is not running. Recomputes the snapshot
/// from the app's real Drift DB & queries, stores it, and triggers widget redraw.
@pragma('vm:entry-point')
Future<void> ezwalletWidgetBackgroundSyncImpl() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    sharedPreferences = await SharedPreferences.getInstance();
    await loadCurrencyJSON();
    final Map<String, dynamic> settings = await getDefaultPreferences();
    final String? stored = sharedPreferences.getString('userSettings');
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = jsonDecode(stored);
        if (decoded is Map<String, dynamic>) {
          settings.addAll(decoded);
        }
      } catch (_) {}
    }
    appStateSettings = settings;
    database = await constructDb('db');
    await WidgetSyncCoordinator.refreshAndBroadcast(
      dbOverride: database,
      settingsOverride: settings,
    );
    await database.close();
  } catch (e) {
    debugPrint('ezwalletWidgetBackgroundSync failed: $e');
  }
}

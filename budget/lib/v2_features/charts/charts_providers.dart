import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/tables.dart';
import '../../v2_core/stocks/vn_trading_calendar.dart';
import '../../v2_data/db/v2_db_provider.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../stocks/stock_providers.dart';
import 'v2_accounting_engine.dart';

class RawChartsBundle {
  final List<LedgerEntryView> entries;
  final List<WalletSummaryView> wallets;
  final Map<String, String> categoryNames;
  final List<BudgetConfigView> budgets;

  const RawChartsBundle({
    this.entries = const [],
    this.wallets = const [],
    this.categoryNames = const {},
    this.budgets = const [],
  });
}

final v2ChartsFilterProvider = StateProvider<ChartsFilterState>(
  (ref) => ChartsFilterState(anchorDate: DateTime.now()),
);

final v2ChartsRawStreamProvider =
    StreamProvider.autoDispose<RawChartsBundle>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) {
    return Stream.value(const RawChartsBundle());
  }

  final controller = StreamController<RawChartsBundle>();
  List<Transaction>? latestTxs;
  List<TransactionWallet>? latestWallets;
  List<TransactionCategory>? latestCategories;
  List<Budget>? latestBudgets;

  void emitIfReady() {
    if (latestTxs == null ||
        latestWallets == null ||
        latestCategories == null ||
        latestBudgets == null ||
        controller.isClosed) {
      return;
    }

    final walletMap = {
      for (final w in latestWallets!)
        w.walletPk: WalletSummaryView(
          walletId: w.walletPk,
          name: w.name,
          balanceMinor: 0,
        ),
    };
    final catMap = {
      for (final c in latestCategories!) c.categoryPk: c.name,
    };

    final String mainWalletLabel = 'v2.common.main_wallet_vnd'.tr();
    final String internalTransferLabel = 'v2.shell.internal_transfer'.tr();
    final String refundLabel = 'v2.shell.refund'.tr();

    final entries = latestTxs!.map((tx) {
      final isTransfer = V2AccountingEngine.classifyIsTransfer(
        pairedTransactionFk: tx.pairedTransactionFk,
        budgetFksExclude: tx.budgetFksExclude,
      );
      final isRefund = V2AccountingEngine.classifyIsRefund(
        isTransfer: isTransfer,
        isIncome: tx.income,
        categoryFk: tx.categoryFk,
        note: tx.note,
        budgetFksExclude: tx.budgetFksExclude,
      );
      return LedgerEntryView(
        id: tx.transactionPk,
        title: tx.name,
        amountMinor: VndAmountMapper.fromCashewDouble(tx.amount),
        isIncome: tx.income,
        isTransfer: isTransfer,
        isRefund: isRefund,
        walletId: tx.walletFk,
        walletName: walletMap[tx.walletFk]?.name ??
            (tx.walletFk == '0' ? mainWalletLabel : tx.walletFk),
        categoryId: tx.categoryFk,
        categoryName: isTransfer
            ? internalTransferLabel
            : (isRefund
                ? refundLabel
                : (catMap[tx.categoryFk] ?? tx.categoryFk)),
        occurredAt: tx.dateCreated,
        note: tx.note,
      );
    }).toList(growable: false);

    final budgetViews = latestBudgets!
        .map(
          (b) => BudgetConfigView(
            budgetId: b.budgetPk,
            name: b.name,
            limitMinor: VndAmountMapper.toMinorInt(b.amount),
            startDate: b.startDate,
            endDate: b.endDate,
            walletFks: b.walletFks ?? const [],
            categoryFks: b.categoryFks ?? const [],
            categoryFksExclude: b.categoryFksExclude ?? const [],
            isIncomeBudget: b.income,
            archived: b.archived,
          ),
        )
        .toList(growable: false);

    controller.add(
      RawChartsBundle(
        entries: entries,
        wallets: walletMap.values.toList(growable: false),
        categoryNames: catMap,
        budgets: budgetViews,
      ),
    );
  }

  bool emitScheduled = false;
  void scheduleEmit() {
    if (latestTxs == null ||
        latestWallets == null ||
        latestCategories == null ||
        latestBudgets == null ||
        controller.isClosed ||
        emitScheduled) {
      return;
    }
    emitScheduled = true;
    scheduleMicrotask(() {
      emitScheduled = false;
      emitIfReady();
    });
  }

  // Also ensure categories/wallets from joined transactions are watched cleanly
  final subs = <StreamSubscription<dynamic>>[
    (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .watch()
        .listen((rows) {
      latestTxs = rows;
      scheduleEmit();
    }),
    (db.select(db.wallets)..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .watch()
        .listen((rows) {
      latestWallets = rows;
      scheduleEmit();
    }),
    (db.select(db.categories)..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .watch()
        .listen((rows) {
      latestCategories = rows;
      scheduleEmit();
    }),
    (db.select(db.budgets)..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .watch()
        .listen((rows) {
      latestBudgets = rows;
      scheduleEmit();
    }),
  ];

  // unused leftOuterJoin import silencer if removed: let's remove unused import!
  ref.onDispose(() async {
    for (final s in subs) {
      await s.cancel();
    }
    await controller.close();
  });

  return controller.stream;
});

final portfolioSnapshotsStreamProvider =
    StreamProvider.autoDispose<List<PortfolioDailySnapshotEntry>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return Stream.value(const []);
  return (db.select(db.portfolioDailySnapshots)
        ..orderBy([(t) => OrderingTerm.asc(t.dateIso)]))
      .watch();
});

final v2ChartsDataProvider = Provider.autoDispose<ChartsDashboardData>((ref) {
  final filter = ref.watch(v2ChartsFilterProvider);
  final bundle =
      ref.watch(v2ChartsRawStreamProvider).valueOrNull ?? const RawChartsBundle();
  final base = V2AccountingEngine.compute(
    entries: bundle.entries,
    wallets: bundle.wallets,
    categoryNames: bundle.categoryNames,
    budgets: bundle.budgets,
    filter: filter,
  );

  final valuation = ref.watch(portfolioValuationProvider);
  if (!valuation.hasSecuritiesWallets) return base;

  // Enrich live wallet balances with non-cash securities value (stocks - margin)
  final enrichedWallets = base.walletBalances.map((w) {
    final stock = valuation.byWalletPk[w.walletId];
    if (stock == null) return w;
    return WalletSummaryView(
      walletId: w.walletId,
      name: w.name,
      balanceMinor: w.balanceMinor + stock.netWorthNonCashDeltaVnd,
    );
  }).toList(growable: false);

  // When filtering by a specific spending category, leave netWorthSeries untouched.
  if (filter.categoryId != null || base.netWorthSeries.isEmpty) {
    return ChartsDashboardData(
      grossIncomeMinor: base.grossIncomeMinor,
      grossExpenseMinor: base.grossExpenseMinor,
      totalRefundMinor: base.totalRefundMinor,
      netExpenseMinor: base.netExpenseMinor,
      netSavingsMinor: base.netSavingsMinor,
      unattributedRefundMinor: base.unattributedRefundMinor,
      walletBalances: enrichedWallets,
      cashflow: base.cashflow,
      categorySlices: base.categorySlices,
      budgets: base.budgets,
      heatmapDays: base.heatmapDays,
      netWorthSeries: base.netWorthSeries,
      availableWallets: base.availableWallets,
      availableCategories: base.availableCategories,
    );
  }

  final scope = filter.walletId != null ? <String>{filter.walletId!} : null;
  final liveDelta = valuation.nonCashDeltaForWallets(scope).round();
  final snapshots =
      ref.watch(portfolioSnapshotsStreamProvider).valueOrNull ?? const [];

  final snapshotsByWallet = <String, List<PortfolioDailySnapshotEntry>>{};
  for (final s in snapshots) {
    if (scope != null && !scope.contains(s.walletPk)) continue;
    if (!valuation.configs.containsKey(s.walletPk)) continue;
    snapshotsByWallet.putIfAbsent(s.walletPk, () => []).add(s);
  }

  int historicalDeltaAt(DateTime bucketEnd) {
    final key = VnTradingCalendar.dateKeyIct(bucketEnd);
    var delta = 0;
    for (final list in snapshotsByWallet.values) {
      PortfolioDailySnapshotEntry? latest;
      for (final s in list) {
        if (s.dateIso.compareTo(key) <= 0) {
          latest = s;
        } else {
          break;
        }
      }
      if (latest != null) {
        delta += latest.stockMarketValueVnd - latest.marginDebtVnd;
      }
    }
    return delta;
  }

  final enrichedSeries = <NetWorthPoint>[
    for (var i = 0; i < base.netWorthSeries.length; i++)
      NetWorthPoint(
        date: base.netWorthSeries[i].date,
        label: base.netWorthSeries[i].label,
        balanceMinor: base.netWorthSeries[i].balanceMinor +
            (i == base.netWorthSeries.length - 1
                ? liveDelta
                : historicalDeltaAt(base.netWorthSeries[i].date)),
      ),
  ];

  return ChartsDashboardData(
    grossIncomeMinor: base.grossIncomeMinor,
    grossExpenseMinor: base.grossExpenseMinor,
    totalRefundMinor: base.totalRefundMinor,
    netExpenseMinor: base.netExpenseMinor,
    netSavingsMinor: base.netSavingsMinor,
    unattributedRefundMinor: base.unattributedRefundMinor,
    walletBalances: enrichedWallets,
    cashflow: base.cashflow,
    categorySlices: base.categorySlices,
    budgets: base.budgets,
    heatmapDays: base.heatmapDays,
    netWorthSeries: enrichedSeries,
    availableWallets: base.availableWallets,
    availableCategories: base.availableCategories,
  );
});

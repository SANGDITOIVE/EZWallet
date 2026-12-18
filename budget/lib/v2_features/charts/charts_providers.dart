import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/tables.dart';
import '../../v2_data/db/v2_db_provider.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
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
            (tx.walletFk == '0' ? 'v2.common.main_wallet_vnd'.tr() : tx.walletFk),
        categoryId: tx.categoryFk,
        categoryName: isTransfer
            ? 'v2.shell.internal_transfer'.tr()
            : (isRefund
                ? 'v2.shell.refund'.tr()
                : (catMap[tx.categoryFk] ?? tx.categoryFk)),
        occurredAt: tx.dateCreated,
        note: tx.note,
      );
    }).toList();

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
        .toList();

    controller.add(
      RawChartsBundle(
        entries: entries,
        wallets: walletMap.values.toList(),
        categoryNames: catMap,
        budgets: budgetViews,
      ),
    );
  }

  // Also ensure categories/wallets from joined transactions are watched cleanly
  final subs = <StreamSubscription<dynamic>>[
    (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .watch()
        .listen((rows) {
      latestTxs = rows;
      emitIfReady();
    }),
    (db.select(db.wallets)..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .watch()
        .listen((rows) {
      latestWallets = rows;
      emitIfReady();
    }),
    (db.select(db.categories)..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .watch()
        .listen((rows) {
      latestCategories = rows;
      emitIfReady();
    }),
    (db.select(db.budgets)..orderBy([(b) => OrderingTerm.asc(b.order)]))
        .watch()
        .listen((rows) {
      latestBudgets = rows;
      emitIfReady();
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

final v2ChartsDataProvider = Provider.autoDispose<ChartsDashboardData>((ref) {
  final filter = ref.watch(v2ChartsFilterProvider);
  final bundle =
      ref.watch(v2ChartsRawStreamProvider).valueOrNull ?? const RawChartsBundle();
  return V2AccountingEngine.compute(
    entries: bundle.entries,
    wallets: bundle.wallets,
    categoryNames: bundle.categoryNames,
    budgets: bundle.budgets,
    filter: filter,
  );
});

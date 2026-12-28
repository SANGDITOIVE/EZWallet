import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_financial_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finamap_test_helpers.dart';

Transaction _tx({
  required String pk,
  required double amount,
  required bool income,
  String walletFk = 'w_vnd',
  String categoryFk = 'food',
  bool paid = true,
  bool skipPaid = false,
  String? pairedTransactionFk,
  TransactionSpecialType? type,
}) {
  return Transaction(
    transactionPk: pk,
    name: pk,
    amount: amount,
    note: '',
    categoryFk: categoryFk,
    walletFk: walletFk,
    dateCreated: DateTime.utc(2026, 12, 10),
    dateTimeModified: DateTime.utc(2026, 12, 10),
    income: income,
    paid: paid,
    skipPaid: skipPaid,
    pairedTransactionFk: pairedTransactionFk,
    type: type,
    upcomingTransactionNotification: false,
    createdAnotherFutureTransaction: false,
  );
}

TransactionWallet _wallet(String pk, String currency) {
  return TransactionWallet(
    walletPk: pk,
    name: pk,
    currency: currency,
    dateCreated: DateTime.utc(2026, 1, 1),
    dateTimeModified: DateTime.utc(2026, 1, 1),
    order: 0,
    decimals: 0,
    homePageWidgetDisplay: const [],
  );
}

FinaMapTxLink _link(String txPk, String placeId) => FinaMapTxLink(
      transactionPk: txPk,
      placeId: placeId,
      linkedAt: DateTime.utc(2026, 12, 10),
      updatedAt: DateTime.utc(2026, 12, 10),
    );

void main() {
  setUpAll(setupWindowsSqliteForTests);

  setUp(() {
    FinaMapSyncPolicy.setTestOverride(false);
  });
  tearDown(() {
    FinaMapSyncPolicy.setTestOverride(null);
  });

  group('Gate C — Financial Correctness & Place Cleanup', () {
    test('C1: Only confirmed non-transfer, non-loan, non-adjustment expenses count; refunds not auto-deducted',
        () {
      final txs = [
        _tx(pk: 'exp_vnd', amount: -50000, income: false), // COUNT: 50,000
        _tx(pk: 'exp_usd', amount: -10, income: false, walletFk: 'w_usd'), // COUNT: 250,000
        _tx(pk: 'transfer', amount: -200000, income: false, pairedTransactionFk: 'pair_2'), // SKIP
        _tx(pk: 'inc', amount: 100000, income: true), // SKIP (also partial refund not deducted)
        _tx(pk: 'adj', amount: -99000, income: false, categoryFk: '0'), // SKIP
        _tx(pk: 'unpaid', amount: -70000, income: false, paid: false, type: TransactionSpecialType.upcoming), // SKIP
        _tx(pk: 'skip_paid', amount: -40000, income: false, skipPaid: true), // SKIP
        _tx(pk: 'loan', amount: -300000, income: false, type: TransactionSpecialType.credit), // SKIP
        _tx(pk: 'debt', amount: -150000, income: false, type: TransactionSpecialType.debt), // SKIP
      ];
      final links = [
        for (final t in txs) _link(t.transactionPk, 'cafe_1'),
        _link('deleted_tx', 'cafe_1'), // absent from txs -> SKIP
      ];
      final wallets = {
        'w_vnd': _wallet('w_vnd', 'vnd'),
        'w_usd': _wallet('w_usd', 'usd'),
      };

      final summary = FinaMapFinancialService.computeSpendingForPlace(
        placeId: 'cafe_1',
        allTransactions: txs,
        links: links,
        walletsByPk: wallets,
        primaryCurrency: 'vnd',
        exchangeRates: {'usd': 1.0, 'vnd': 25000.0},
      );

      expect(summary.grossExpensePrimary, 300000);
      expect(summary.transactionCount, 2);
      expect(summary.includesRefundDeduction, isFalse);

      // Rate change updates converted total deterministically.
      final updatedRate = FinaMapFinancialService.computeSpendingForPlace(
        placeId: 'cafe_1',
        allTransactions: txs,
        links: links,
        walletsByPk: wallets,
        primaryCurrency: 'vnd',
        exchangeRates: {'usd': 1.0, 'vnd': 26000.0},
      );
      expect(updatedRate.grossExpensePrimary, 310000);
    });

    test('C2: Deleting final linked transaction auto-removes the place', () async {
      SharedPreferences.setMockInitialValues({});
      sharedPreferences = await SharedPreferences.getInstance();
      final db = FinanceDatabase(NativeDatabase.memory());
      database = db;
      final repo = FinaMapStorageRepository(db);
      FinanceDatabase.onTransactionsDeleted = (d, pks) async {
        await FinaMapStorageRepository(d).deleteTransactionsCleanup(pks);
      };

      await repo.savePlace(FinaMapPlace(
        placeId: 'p_auto',
        name: 'Bún bò',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));
      await db.into(db.transactions).insert(_tx(pk: 'tx1', amount: -45000, income: false));
      await repo.linkTransactionToPlace(transactionPk: 'tx1', placeId: 'p_auto');

      expect(await repo.getPlace('p_auto'), isNotNull);
      await db.deleteTransaction('tx1');

      expect(await repo.getLinkForTransaction('tx1'), isNull);
      expect(await repo.getPlace('p_auto'), isNull);

      FinanceDatabase.onTransactionsDeleted = null;
      await db.close();
    });
  });
}

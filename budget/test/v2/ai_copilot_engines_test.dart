import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_purchase_simulator_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../plugins/finamap_test_helpers.dart';

Future<void> _seedWallet(
  FinanceDatabase db, {
  required String pk,
  required String name,
  String currency = 'vnd',
}) async {
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: Value(pk),
          name: name,
          colour: const Value('#0075DE'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
          currency: Value(currency),
          decimals: const Value(0),
        ),
      );
}

Future<void> _seedCat(
  FinanceDatabase db, {
  required String pk,
  required String name,
  bool income = false,
}) async {
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: Value(pk),
          name: name,
          colour: const Value('#0075DE'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
          income: Value(income),
        ),
      );
}

Future<void> _seedTx(
  FinanceDatabase db, {
  required String pk,
  required String walletFk,
  required String categoryFk,
  required double amount,
  required DateTime date,
  String name = '',
  String note = '',
  bool paid = true,
  String? pairedTransactionFk,
  TransactionSpecialType? type,
}) async {
  await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          transactionPk: Value(pk),
          name: name,
          amount: amount,
          note: note,
          categoryFk: categoryFk,
          walletFk: Value(walletFk),
          dateCreated: Value(date),
          dateTimeModified: const Value(null),
          income: Value(amount > 0),
          paid: Value(paid),
          pairedTransactionFk: Value(pairedTransactionFk),
          type: Value(type),
        ),
      );
}

Future<AllWallets> _allWallets(FinanceDatabase db) async {
  final list = await db.getAllWallets();
  return AllWallets(
    list: list,
    indexedByPk: {for (final w in list) w.walletPk: w},
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupWindowsSqliteForTests();
  });

  group('AiLedgerFactEngine', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedWallet(db, pk: 'w1', name: 'Tiền mặt');
      await _seedCat(db, pk: '0', name: 'Điều chỉnh');
      await _seedCat(db, pk: 'food', name: 'Ăn uống');
      await _seedCat(db, pk: 'sal', name: 'Lương', income: true);
    });

    tearDown(() => db.close());

    test('computes DailyBriefFacts excluding balance adjustments and honoring cap',
        () async {
      final now = DateTime(2027, 1, 11, 10, 0);
      await _seedTx(
        db,
        pk: 'adj1',
        walletFk: 'w1',
        categoryFk: '0',
        amount: -999999,
        date: now,
        name: 'Adjust',
      );
      await _seedTx(
        db,
        pk: 't1',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -500000,
        date: DateTime(2027, 1, 2),
        name: 'Ăn trưa',
      );
      await _seedTx(
        db,
        pk: 't2',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -100000,
        date: now,
        name: 'Cà phê',
      );
      await _seedTx(
        db,
        pk: 'inc1',
        walletFk: 'w1',
        categoryFk: 'sal',
        amount: 10000000,
        date: DateTime(2027, 1, 1),
        name: 'Lương T1',
      );

      final aw = await _allWallets(db);
      final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
        db,
        aw,
        profile: AiFinancialProfile(
          monthlySpendingCap: 6900000,
          updatedAt: now,
        ),
        settings: const {'customCurrencies': [], 'selectedCurrency': 'vnd'},
        now: now,
      );

      expect(facts.hasBudget, isTrue);
      expect(facts.monthSpent, 600000);
      expect(facts.monthIncome, 10000000);
      expect(facts.todaySpent, 100000);
      expect(facts.budgetRemaining, 6300000);
      expect(facts.daysLeftInPeriod, 21); // Jan 11..31 inclusive
      expect(facts.safeDailyAllowance, closeTo((6300000 + 100000) / 21, 1));
      expect(facts.validTxIds, contains('t1'));
      expect(facts.validTxIds, isNot(contains('adj1')));
    });

    test('executes read-only tools and enforces allowedModules', () async {
      final now = DateTime(2027, 1, 15);
      await _seedTx(
        db,
        pk: 'tx_cf',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -55000,
        date: now,
        name: 'Highlands Coffee',
      );
      final aw = await _allWallets(db);

      final ok = await AiLedgerFactEngine.executeLocalTool(
        db,
        aw,
        toolName: 'search_transactions',
        args: {'query': 'highlands'},
        allowedModules: const {'transactions'},
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(ok.data['count'], 1);
      expect(ok.validTxIds, contains('tx_cf'));

      final blocked = await AiLedgerFactEngine.executeLocalTool(
        db,
        aw,
        toolName: 'search_transactions',
        args: {'query': 'highlands'},
        allowedModules: const {'budgets'},
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(blocked.data['error'], isNotNull);
    });
  });

  group('AiTransactionAuditorEngine (all 6 anomaly types)', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedWallet(db, pk: 'w1', name: 'VCB');
      await _seedWallet(db, pk: 'w2', name: 'MoMo');
      await _seedCat(db, pk: '0', name: 'Adj');
      await _seedCat(db, pk: 'food', name: 'Ăn uống');
      await _seedCat(db, pk: 'shop', name: 'Mua sắm');
      await _seedCat(db, pk: 'sal', name: 'Lương', income: true);
    });

    tearDown(() => db.close());

    test('detects all 6 anomalies and skips paired transfers', () async {
      final now = DateTime(2027, 1, 20, 14, 0);

      // 1. Duplicate (same wallet, amount, 5 min apart)
      await _seedTx(db,
          pk: 'd1',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -45000,
          date: now.subtract(const Duration(minutes: 5)),
          name: 'Phở');
      await _seedTx(db,
          pk: 'd2',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -45000,
          date: now,
          name: 'Phở');

      // 2. Unlinked transfer (opposite signs, diff wallets, unpaired)
      await _seedTx(db,
          pk: 'u1',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -500000,
          date: now.subtract(const Duration(hours: 2)),
          name: 'Topup');
      await _seedTx(db,
          pk: 'u2',
          walletFk: 'w2',
          categoryFk: 'food',
          amount: 500000,
          date: now.subtract(const Duration(hours: 1)),
          name: 'Topup');

      // Paired transfer (must NOT be flagged as unlinkedTransfer)
      await _seedTx(db,
          pk: 'p1',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -300000,
          date: now.subtract(const Duration(days: 2)),
          name: 'Transfer OK',
          pairedTransactionFk: 'p2');
      await _seedTx(db,
          pk: 'p2',
          walletFk: 'w2',
          categoryFk: 'food',
          amount: 300000,
          date: now.subtract(const Duration(days: 2)),
          name: 'Transfer OK',
          pairedTransactionFk: 'p1');

      // 3. Wrong sign (Grab positive in expense category)
      await _seedTx(db,
          pk: 'ws1',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: 85000,
          date: now.subtract(const Duration(days: 1)),
          name: 'Grab bike');

      // 4. Category mismatch (3 in food, 1 in shop)
      for (var i = 1; i <= 3; i++) {
        await _seedTx(db,
            pk: 'cm_ok_$i',
            walletFk: 'w1',
            categoryFk: 'food',
            amount: -60000,
            date: now.subtract(Duration(days: 10 + i)),
            name: 'Katinat');
      }
      await _seedTx(db,
          pk: 'cm_bad',
          walletFk: 'w1',
          categoryFk: 'shop',
          amount: -60000,
          date: now.subtract(const Duration(days: 1)),
          name: 'Katinat');

      // 5. Amount outlier (extra zero vs median ~50k)
      await _seedTx(db,
          pk: 'out1',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -500000,
          date: now.subtract(const Duration(days: 3)),
          name: 'Bún bò');

      // 6. Abnormal recurring (prior 2 months 100k, this month 150k -> +50%)
      await _seedTx(db,
          pk: 'rec_m1',
          walletFk: 'w1',
          categoryFk: 'shop',
          amount: -100000,
          date: DateTime(2026, 11, 5),
          name: 'Netflix');
      await _seedTx(db,
          pk: 'rec_m2',
          walletFk: 'w1',
          categoryFk: 'shop',
          amount: -100000,
          date: DateTime(2026, 12, 5),
          name: 'Netflix');
      await _seedTx(db,
          pk: 'rec_m3',
          walletFk: 'w1',
          categoryFk: 'shop',
          amount: -150000,
          date: DateTime(2027, 1, 5),
          name: 'Netflix');

      final report = await AiTransactionAuditorEngine.auditTransactions(
        db,
        await _allWallets(db),
        lookbackDays: 30,
        now: now,
      );

      expect(report.countByType(AiAuditAnomalyType.duplicate), greaterThanOrEqualTo(1));
      expect(report.countByType(AiAuditAnomalyType.unlinkedTransfer), 1);
      expect(report.countByType(AiAuditAnomalyType.wrongSign), greaterThanOrEqualTo(1));
      expect(report.countByType(AiAuditAnomalyType.categoryMismatch), greaterThanOrEqualTo(1));
      expect(report.countByType(AiAuditAnomalyType.amountOutlier), greaterThanOrEqualTo(1));
      expect(report.countByType(AiAuditAnomalyType.abnormalRecurring), greaterThanOrEqualTo(1));
    });
  });

  group('AiReconciliationEngine', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedWallet(db, pk: 'w1', name: 'VCB');
      await _seedCat(db, pk: 'food', name: 'Ăn uống');
    });

    tearDown(() => db.close());

    test('detects wrong-sign delta/2 and 2-tx/3-tx subset sums quickly', () async {
      final now = DateTime(2027, 1, 20);
      await _seedTx(db, pk: 'a', walletFk: 'w1', categoryFk: 'food', amount: 1000000, date: now);
      await _seedTx(db, pk: 'b', walletFk: 'w1', categoryFk: 'food', amount: 100000, date: now); // wrong sign: should be -100k -> delta = -200k
      await _seedTx(db, pk: 'c', walletFk: 'w1', categoryFk: 'food', amount: -30000, date: now);
      await _seedTx(db, pk: 'd', walletFk: 'w1', categoryFk: 'food', amount: -20000, date: now);
      await _seedTx(db, pk: 'e', walletFk: 'w1', categoryFk: 'food', amount: -15000, date: now);

      final aw = await _allWallets(db);
      final sw = Stopwatch()..start();
      // Ledger = 1,035,000; if 'b' were -100k instead of +100k -> actual = 835,000 (delta = -200,000)
      final wrongSignRes = await AiReconciliationEngine.reconcileWallet(
        db,
        aw,
        walletPk: 'w1',
        actualBalance: 835000,
        now: now,
      );
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(100));
      expect(wrongSignRes.delta, -200000);
      expect(
        wrongSignRes.hypotheses.any((h) => h.kind == 'wrong_sign' && h.involvedTxPks.contains('b')),
        isTrue,
      );

      // Missing 2 txs (c + d = -50k removed => actual = 1,085,000, delta = +50k)
      final subset2 = await AiReconciliationEngine.reconcileWallet(
        db,
        aw,
        walletPk: 'w1',
        actualBalance: 1085000,
        now: now,
      );
      expect(subset2.hypotheses.any((h) => h.kind == 'subset_2'), isTrue);

      // Missing 3 txs (c + d + e = -65k removed => actual = 1,100,000, delta = +65k)
      final subset3 = await AiReconciliationEngine.reconcileWallet(
        db,
        aw,
        walletPk: 'w1',
        actualBalance: 1100000,
        now: now,
      );
      expect(subset3.hypotheses.any((h) => h.kind == 'subset_3'), isTrue);
    });
  });

  group('AiPurchaseSimulatorEngine', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedWallet(db, pk: 'w1', name: 'VCB');
      await _seedCat(db, pk: 'food', name: 'Ăn uống');
      await _seedCat(db, pk: 'sal', name: 'Lương', income: true);
    });

    tearDown(() => db.close());

    test('classifies safe vs risky lump-sum and installment purchases', () async {
      final now = DateTime(2027, 1, 15);
      await _seedTx(db, pk: 'bal', walletFk: 'w1', categoryFk: 'sal', amount: 20000000, date: DateTime(2026, 12, 1));
      await _seedTx(db, pk: 'exp_prev', walletFk: 'w1', categoryFk: 'food', amount: -8000000, date: DateTime(2026, 12, 10));
      await _seedTx(db, pk: 'exp_now', walletFk: 'w1', categoryFk: 'food', amount: -2000000, date: now);
      await _seedTx(db, pk: 'bill', walletFk: 'w1', categoryFk: 'food', amount: -3000000, date: now.add(const Duration(days: 10)), paid: false);

      final aw = await _allWallets(db);
      final safe = await AiPurchaseSimulatorEngine.simulatePurchase(
        db,
        aw,
        itemName: 'Tai nghe',
        price: 500000,
        profile: AiFinancialProfile(monthlySpendingCap: 10000000, updatedAt: now),
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(safe.verdict, PurchaseVerdict.safe);

      final risky = await AiPurchaseSimulatorEngine.simulatePurchase(
        db,
        aw,
        itemName: 'Xe máy',
        price: 40000000,
        isInstallment: false,
        profile: AiFinancialProfile(monthlySpendingCap: 10000000, updatedAt: now),
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(risky.verdict, PurchaseVerdict.risky);

      final inst = await AiPurchaseSimulatorEngine.simulatePurchase(
        db,
        aw,
        itemName: 'Laptop',
        price: 18000000,
        isInstallment: true,
        installmentMonths: 6,
        installmentFeePercent: 8,
        profile: AiFinancialProfile(monthlySpendingCap: 10000000, updatedAt: now),
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(inst.totalCost, closeTo(19440000, 1));
      expect(inst.monthlyPayment, closeTo(3240000, 1));
      expect(inst.verdict, isNot(PurchaseVerdict.safe));
    });
  });
}

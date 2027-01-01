import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_data/sync/drive_sync_gateway.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_purchase_simulator_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:drift/drift.dart'
    show BooleanExpressionOperators, OrderingTerm, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    test('splits overdue and upcoming bills with dd/MM dates and flags duplicate YouTube bills without deleting',
        () async {
      final now = DateTime(2027, 12, 16, 10, 0);
      await _seedTx(
        db,
        pk: 'yt_old',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -79000,
        date: DateTime(2027, 12, 15, 9, 0),
        name: 'YouTube Premium',
        paid: false,
        type: TransactionSpecialType.subscription,
      );
      await _seedTx(
        db,
        pk: 'yt_next',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -79000,
        date: DateTime(2027, 12, 18, 9, 0),
        name: 'YouTube Premium',
        paid: false,
        type: TransactionSpecialType.subscription,
      );
      await _seedTx(
        db,
        pk: 'net_up',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -245000,
        date: DateTime(2027, 12, 20, 9, 0),
        name: 'Internet',
        paid: false,
        type: TransactionSpecialType.upcoming,
      );

      final aw = await _allWallets(db);
      final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
        db,
        aw,
        profile: AiFinancialProfile.empty(),
        settings: const {'customCurrencies': [], 'selectedCurrency': 'vnd'},
        now: now,
      );

      expect(facts.overdueBills.length, 1);
      expect(facts.overdueBills.first['txId'], 'yt_old');
      expect(facts.overdueBills.first['displayDate'], '15/12');
      expect(facts.upcomingBills7Days.length, 2);
      expect(
        facts.upcomingBills7Days.map((b) => b['txId']).toList(),
        containsAll(['yt_next', 'net_up']),
      );
      expect(facts.upcomingBills7Days.any((b) => b['overdue'] == true), isFalse);
      expect(facts.duplicateBillGroups.length, 1);
      expect((facts.duplicateBillGroups.first['items'] as List).length, 2);

      // Must never auto-delete suspected duplicates
      final rows = await db.select(db.transactions).get();
      expect(rows.where((t) => t.name == 'YouTube Premium').length, 2);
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

    test('excludes transfers to own wallets and initial balances from wrongSign while catching "chuyển tiền cho mẹ"',
        () async {
      final now = DateTime(2027, 1, 20, 14, 0);
      await _seedWallet(db, pk: 'w3', name: 'Viettel Money');

      // Transfer via pairedTransactionFk / transfer_excluded (categoryFk != '0')
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tr_in'),
              name: 'Viettel Money',
              amount: 500000,
              note: '[Transfer In] Chuyen tien',
              categoryFk: 'food',
              walletFk: const Value('w3'),
              dateCreated: Value(now.subtract(const Duration(days: 1))),
              dateTimeModified: const Value(null),
              income: const Value(true),
              paid: const Value(true),
              pairedTransactionFk: const Value('tr_out'),
              budgetFksExclude: const Value(['transfer_excluded']),
            ),
          );
      // Unlinked opposite-sign cross-wallet pair within 24h (must NOT trigger wrongSign)
      await _seedTx(
        db,
        pk: 'pair_out',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: -350000,
        date: now.subtract(const Duration(hours: 3)),
        name: 'Chuyển tiền',
      );
      await _seedTx(
        db,
        pk: 'pair_in',
        walletFk: 'w2',
        categoryFk: 'food',
        amount: 350000,
        date: now.subtract(const Duration(hours: 2)),
        name: 'Chuyển tiền',
      );
      // Transfer explicitly targeting one of the user's own wallets ("MoMo", "Viettel Money")
      await _seedTx(
        db,
        pk: 'tr_own_momo',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: 2000000,
        date: now.subtract(const Duration(days: 2)),
        name: 'Chuyển tiền sang MoMo',
      );
      await _seedTx(
        db,
        pk: 'tr_own_vt',
        walletFk: 'w1',
        categoryFk: 'sal',
        amount: -1000000,
        date: now.subtract(const Duration(days: 2)),
        name: 'Chuyển khoản Viettel Money',
      );
      // Initial balance with non-zero categoryFk
      await _seedTx(
        db,
        pk: 'init_bal',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: 10000000,
        date: now.subtract(const Duration(days: 3)),
        name: 'Số dư ban đầu',
      );
      // Ambiguous phrase "Tài khoản thanh toán" without transfer keyword
      await _seedTx(
        db,
        pk: 'acct_phrase',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: 1500000,
        date: now.subtract(const Duration(days: 1)),
        name: 'Tài khoản thanh toán',
      );
      // Incoming transfer from someone else must NOT be falsely flagged
      await _seedTx(
        db,
        pk: 'inc_from_mom_1',
        walletFk: 'w1',
        categoryFk: 'sal',
        amount: 1000000,
        date: now.subtract(const Duration(days: 1)),
        name: 'Mẹ chuyển tiền',
      );
      await _seedTx(
        db,
        pk: 'inc_from_mom_2',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: 1000000,
        date: now.subtract(const Duration(days: 1)),
        name: 'Nhận chuyển khoản từ mẹ',
      );
      // Keyword alone ("chuyển tiền cho mẹ") recorded as income MUST be flagged as wrongSign
      // in BOTH expense and income categories.
      await _seedTx(
        db,
        pk: 'mom_exp_cat',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: 1000000,
        date: now.subtract(const Duration(days: 1)),
        name: 'Chuyển tiền cho mẹ',
      );
      await _seedTx(
        db,
        pk: 'mom_inc_cat',
        walletFk: 'w1',
        categoryFk: 'sal',
        amount: 1000000,
        date: now.subtract(const Duration(days: 1)),
        name: 'chuyển tiền cho mẹ',
      );
      // True wrong-sign expense must still be caught
      await _seedTx(
        db,
        pk: 'real_ws',
        walletFk: 'w1',
        categoryFk: 'food',
        amount: 85000,
        date: now.subtract(const Duration(days: 1)),
        name: 'Grab bike',
      );

      final report = await AiTransactionAuditorEngine.auditTransactions(
        db,
        await _allWallets(db),
        lookbackDays: 30,
        now: now,
      );

      final wrongSigns = report.findings
          .where((f) => f.type == AiAuditAnomalyType.wrongSign)
          .map((f) => f.primaryTxPk)
          .toSet();
      expect(wrongSigns, containsAll(['real_ws', 'mom_exp_cat', 'mom_inc_cat']));
      expect(
        wrongSigns,
        isNot(anyOf([
          'tr_in',
          'pair_out',
          'pair_in',
          'tr_own_momo',
          'tr_own_vt',
          'init_bal',
          'acct_phrase',
          'inc_from_mom_1',
          'inc_from_mom_2',
        ])),
      );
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

  group('AiFixProposalExecutor duplicate bill delete + Undo + Drive sync', () {
    test('restores paid balance, recurring schedule, deleteLogs, and Drive sync state after undo',
        () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      SharedPreferences.setMockInitialValues({});
      sharedPreferences = await SharedPreferences.getInstance();
      appStateSettings = {
        'sharedBudgets': false,
        'selectedWalletPk': 'w1',
      };
      clientID = 'device_a';

      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      final clockA =
          HlcClock(deviceId: 'device_a', nowMs: () => 1767000000000);
      final clockB =
          HlcClock(deviceId: 'device_b', nowMs: () => 1767000001000);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        Future<double> paidBalance(FinanceDatabase targetDb) async {
          final txs = await targetDb.select(targetDb.transactions).get();
          return txs
              .where((t) => t.paid && t.walletFk == 'w1')
              .fold<double>(0.0, (s, t) => s + t.amount);
        }

        await _seedWallet(dbA, pk: 'w1', name: 'VCB');
        await _seedCat(dbA, pk: 'sub', name: 'Đăng ký');
        await _seedTx(
          dbA,
          pk: 'init_w1',
          walletFk: 'w1',
          categoryFk: 'sub',
          amount: 5000000,
          date: DateTime.utc(2027, 1, 1),
          name: 'Số dư ban đầu',
        );

        final endDate = DateTime.utc(2028, 12, 15);
        final originalDue = DateTime.utc(2027, 12, 15);
        await dbA.into(dbA.transactions).insert(
              TransactionsCompanion.insert(
                transactionPk: const Value('yt_paid'),
                name: 'YouTube Premium',
                amount: -79000,
                note: 'Gói gia đình',
                categoryFk: 'sub',
                walletFk: const Value('w1'),
                dateCreated: Value(DateTime.utc(2027, 12, 15)),
                dateTimeModified: Value(DateTime.utc(2027, 12, 15)),
                originalDateDue: Value(originalDue),
                income: const Value(false),
                paid: const Value(true),
                type: const Value(TransactionSpecialType.subscription),
                reoccurrence: const Value(BudgetReoccurence.monthly),
                periodLength: const Value(1),
                endDate: Value(endDate),
                upcomingTransactionNotification: const Value(true),
                createdAnotherFutureTransaction: const Value(false),
              ),
            );
        await dbA.into(dbA.transactions).insert(
              TransactionsCompanion.insert(
                transactionPk: const Value('yt_unpaid'),
                name: 'YouTube Premium',
                amount: -79000,
                note: 'Kỳ tới',
                categoryFk: 'sub',
                walletFk: const Value('w1'),
                dateCreated: Value(DateTime.utc(2027, 12, 18)),
                dateTimeModified: Value(DateTime.utc(2027, 12, 18)),
                originalDateDue: Value(originalDue),
                income: const Value(false),
                paid: const Value(false),
                type: const Value(TransactionSpecialType.subscription),
                reoccurrence: const Value(BudgetReoccurence.monthly),
                periodLength: const Value(1),
                endDate: Value(endDate),
                upcomingTransactionNotification: const Value(true),
                createdAnotherFutureTransaction: const Value(false),
              ),
            );

        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        // Initial sync baseline
        final baselineRes = await engineA.syncNow();
        expect(await paidBalance(dbA), 4921000);
        expect(await gateway.listChangelogFiles(), isNotEmpty);
        expect(baselineRes.snapshot.entities['transaction:yt_paid']?.deleted, isFalse);
        expect(baselineRes.snapshot.entities['transaction:yt_unpaid']?.deleted, isFalse);

        final executor = AiFixProposalExecutor(dbA);

        // 1. Delete paid duplicate recurring bill -> verify balance/deleteLogs/changelog -> Undo
        final resPaid = await executor.execute(
          const AiFixProposal(
            proposalId: 'bill_del_yt_paid',
            actionType: AiFixActionType.deleteDuplicate,
            title: 'Xóa bản trùng',
            description: 'YouTube Premium',
            primaryTxPk: 'yt_paid',
          ),
        );
        expect(resPaid.ok, isTrue);
        expect(resPaid.undo, isNotNull);
        expect(await paidBalance(dbA), 5000000);
        expect(
          await (dbA.select(dbA.deleteLogs)
                ..where((d) => d.entryPk.equals('yt_paid')))
              .get(),
          isNotEmpty,
        );
        final paidDeleteOps = await (dbA.select(dbA.syncChangelog)
              ..where((c) =>
                  c.entityType.equals('transaction') &
                  c.entityId.equals('yt_paid') &
                  c.opType.equals('delete') &
                  c.syncedAt.isNull()))
            .get();
        expect(paidDeleteOps, isNotEmpty);

        await resPaid.undo!();
        expect(await paidBalance(dbA), 4921000);
        final restoredPaid = await dbA.getTransactionFromPk('yt_paid');
        expect(restoredPaid.amount, -79000);
        expect(restoredPaid.paid, isTrue);
        expect(restoredPaid.type, TransactionSpecialType.subscription);
        expect(restoredPaid.reoccurrence, BudgetReoccurence.monthly);
        expect(restoredPaid.periodLength, 1);
        expect(restoredPaid.endDate?.toUtc(), endDate);
        expect(restoredPaid.originalDateDue?.toUtc(), originalDue);
        expect(restoredPaid.upcomingTransactionNotification, isTrue);
        expect(
          await (dbA.select(dbA.deleteLogs)
                ..where((d) => d.entryPk.equals('yt_paid')))
              .get(),
          isEmpty,
        );
        final paidHistory = await (dbA.select(dbA.syncChangelog)
              ..where((c) =>
                  c.entityType.equals('transaction') &
                  c.entityId.equals('yt_paid'))
              ..orderBy([(c) => OrderingTerm.asc(c.hlcTimestamp)]))
            .get();
        expect(paidHistory.last.opType, 'upsert');
        expect(
          paidHistory.last.hlcTimestamp
              .compareTo(paidDeleteOps.last.hlcTimestamp),
          greaterThan(0),
        );

        // 2. Delete unpaid duplicate recurring bill -> verify -> Undo
        final resUnpaid = await executor.execute(
          const AiFixProposal(
            proposalId: 'bill_del_yt_unpaid',
            actionType: AiFixActionType.deleteDuplicate,
            title: 'Xóa bản trùng',
            description: 'YouTube Premium kỳ tới',
            primaryTxPk: 'yt_unpaid',
          ),
        );
        expect(resUnpaid.ok, isTrue);
        expect(resUnpaid.undo, isNotNull);
        expect(await paidBalance(dbA), 4921000); // unpaid doesn't alter paid balance
        expect(
          await (dbA.select(dbA.deleteLogs)
                ..where((d) => d.entryPk.equals('yt_unpaid')))
              .get(),
          isNotEmpty,
        );

        await resUnpaid.undo!();
        final restoredUnpaid = await dbA.getTransactionFromPk('yt_unpaid');
        expect(restoredUnpaid.amount, -79000);
        expect(restoredUnpaid.paid, isFalse);
        expect(restoredUnpaid.type, TransactionSpecialType.subscription);
        expect(restoredUnpaid.reoccurrence, BudgetReoccurence.monthly);
        expect(restoredUnpaid.periodLength, 1);
        expect(restoredUnpaid.endDate?.toUtc(), endDate);
        expect(restoredUnpaid.originalDateDue?.toUtc(), originalDue);
        expect(restoredUnpaid.upcomingTransactionNotification, isTrue);
        expect(
          await (dbA.select(dbA.deleteLogs)
                ..where((d) => d.entryPk.equals('yt_unpaid')))
              .get(),
          isEmpty,
        );

        // 3. Sync Device A -> Drive -> Device B and verify state matches
        final afterRes = await engineA.syncNow();
        expect(await storeA.getUnsyncedOps(), isEmpty);
        expect(afterRes.snapshot.entities['transaction:yt_paid']?.deleted, isFalse);
        expect(afterRes.snapshot.entities['transaction:yt_unpaid']?.deleted, isFalse);

        await engineB.syncNow();
        expect(await paidBalance(dbB), 4921000);
        final bPaid = await dbB.getTransactionFromPk('yt_paid');
        final bUnpaid = await dbB.getTransactionFromPk('yt_unpaid');
        expect(bPaid.type, TransactionSpecialType.subscription);
        expect(bPaid.reoccurrence, BudgetReoccurence.monthly);
        expect(bPaid.periodLength, 1);
        expect(bPaid.endDate?.toUtc(), endDate);
        expect(bPaid.originalDateDue?.toUtc(), originalDue);
        expect(bPaid.paid, isTrue);
        expect(bUnpaid.type, TransactionSpecialType.subscription);
        expect(bUnpaid.reoccurrence, BudgetReoccurence.monthly);
        expect(bUnpaid.periodLength, 1);
        expect(bUnpaid.endDate?.toUtc(), endDate);
        expect(bUnpaid.originalDateDue?.toUtc(), originalDue);
        expect(bUnpaid.paid, isFalse);
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    test('buildLedgerCoverageContext, extractPeriodFromQuestion and flexible executeLocalTool handle historical Dec 2026',
        () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      try {
        await _seedWallet(db, pk: 'w1', name: 'VCB');
        await _seedCat(db, pk: 'food', name: 'Ăn uống');
        await _seedTx(
          db,
          pk: 'dec_1',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -250000,
          date: DateTime(2026, 12, 12),
          name: 'Cơm trưa T12',
        );
        await _seedTx(
          db,
          pk: 'dec_2',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: -150000,
          date: DateTime(2026, 12, 20),
          name: 'Cà phê T12',
        );
        final aw = await _allWallets(db);
        final now = DateTime(2027, 1, 1);

        final p1 = AiLedgerFactEngine.extractPeriodFromQuestion('tháng 12/2026', now);
        expect(p1?.label, '12/2026');
        final p2 = AiLedgerFactEngine.extractPeriodFromQuestion('tháng trước tiêu gì', now);
        expect(p2?.label, '12/2026');
        final p3 = AiLedgerFactEngine.extractPeriodFromQuestion('so sánh tháng 11', now);
        expect(p3?.label, '11/2026');

        final coverage = await AiLedgerFactEngine.buildLedgerCoverageContext(
          db,
          aw,
          settings: const {'customCurrencies': []},
          now: now,
        );
        expect(coverage['totalPaidTxCount'], 2);
        final months = coverage['recentActiveMonths'] as List;
        expect(months.length, 1);
        expect((months.first as Map)['month'], '2026-12');
        expect((months.first as Map)['expense'], 400000);

        final toolOut = await AiLedgerFactEngine.executeLocalTool(
          db,
          aw,
          toolName: 'get_period_summary',
          args: const {'month': '12/2026'},
          allowedModules: const {'summary', 'transactions'},
          settings: const {'customCurrencies': []},
          now: now,
        );
        expect(toolOut.data['expense'], 400000);
        expect(toolOut.validTxIds, containsAll(['dec_1', 'dec_2']));

        final availOut = await AiLedgerFactEngine.executeLocalTool(
          db,
          aw,
          toolName: 'get_available_months',
          args: const {},
          allowedModules: const {'summary'},
          settings: const {'customCurrencies': []},
          now: now,
        );
        expect(availOut.data['totalTxCount'], 2);
      } finally {
        await db.close();
      }
    });

    test('English locale parses English period phrases and localizes engine outputs',
        () async {
      appStateSettings['locale'] = 'en';
      addTearDown(() => appStateSettings.remove('locale'));

      final now = DateTime(2027, 1, 15, 10, 0);
      final dec = AiLedgerFactEngine.extractPeriodFromQuestion(
        'How much did I spend in December 2026?',
        now,
      );
      expect(dec, isNotNull);
      expect(dec!.label, '12/2026');

      final lastMonth = AiLedgerFactEngine.extractPeriodFromQuestion(
        'Compare last month spending',
        now,
      );
      expect(lastMonth, isNotNull);
      expect(lastMonth!.label, '12/2026');

      final thisYear = AiLedgerFactEngine.extractPeriodFromQuestion(
        'Show this year summary',
        now,
      );
      expect(thisYear, isNotNull);
      expect(thisYear!.label, 'Year 2027');

      final db = FinanceDatabase(NativeDatabase.memory());
      try {
        await _seedWallet(db, pk: 'w1', name: 'Cash');
        await _seedCat(db, pk: 'food', name: 'Food');
        await _seedTx(
          db,
          pk: 'ws_en',
          walletFk: 'w1',
          categoryFk: 'food',
          amount: 50000,
          date: now.subtract(const Duration(days: 1)),
          name: 'Coffee',
        );
        final aw = await _allWallets(db);
        final report = await AiTransactionAuditorEngine.auditTransactions(
          db,
          aw,
          lookbackDays: 30,
          now: now,
        );
        final ws = report.findings.firstWhere(
          (f) => f.type == AiAuditAnomalyType.wrongSign,
        );
        expect(ws.reason, 'Looks like an expense recorded as income.');
        expect(ws.proposal?.title, 'Change to expense');

        final sim = await AiPurchaseSimulatorEngine.simulatePurchase(
          db,
          aw,
          itemName: 'Headphones',
          price: 5000000,
          profile: AiFinancialProfile.empty(),
          settings: const {'customCurrencies': []},
          now: now,
        );
        expect(
          sim.reasons.any((r) => r.contains('Cash after 30-day bills')),
          isTrue,
        );
      } finally {
        await db.close();
      }
    });
  });
}

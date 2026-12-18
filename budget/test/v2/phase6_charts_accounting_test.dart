import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_features/charts/category_drilldown_sheet.dart';
import 'package:budget/v2_features/charts/charts_dashboard_page.dart';
import 'package:budget/v2_features/charts/charts_providers.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  group('Phase 6 — Accounting-Correct 5 Charts & Drill-Down', () {
    final anchor = DateTime(2026, 12, 17, 12, 0);

    final wallets = [
      const WalletSummaryView(
        walletId: 'bidv',
        name: 'BIDV',
        balanceMinor: 0,
      ),
      const WalletSummaryView(
        walletId: 'momo',
        name: 'MoMo',
        balanceMinor: 0,
      ),
    ];
    final catNames = {
      'salary': 'Lương',
      'food': 'Ăn uống',
      'coffee': 'Cà phê',
      'refund': 'Hoàn tiền',
    };

    test(
        'Transfer 500k BIDV->MoMo updates both wallet balances & NetWorth stays flat while Donut/Cashflow exclude transfer',
        () {
      final entries = [
        LedgerEntryView(
          id: 'inc_1',
          title: 'Lương BIDV',
          amountMinor: 1000000,
          isIncome: true,
          isTransfer: false,
          isRefund: false,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'salary',
          categoryName: 'Lương',
          occurredAt: DateTime(2026, 12, 1, 9, 0),
        ),
        LedgerEntryView(
          id: 'inc_2',
          title: 'Thưởng MoMo',
          amountMinor: 200000,
          isIncome: true,
          isTransfer: false,
          isRefund: false,
          walletId: 'momo',
          walletName: 'MoMo',
          categoryId: 'salary',
          categoryName: 'Lương',
          occurredAt: DateTime(2026, 12, 2, 9, 0),
        ),
        LedgerEntryView(
          id: 'tr_out',
          title: 'Nạp MoMo',
          amountMinor: 500000,
          isIncome: false,
          isTransfer: true,
          isRefund: false,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'other',
          categoryName: 'Chuyển khoản nội bộ',
          occurredAt: DateTime(2026, 12, 5, 10, 0),
        ),
        LedgerEntryView(
          id: 'tr_in',
          title: 'Nạp MoMo',
          amountMinor: 500000,
          isIncome: true,
          isTransfer: true,
          isRefund: false,
          walletId: 'momo',
          walletName: 'MoMo',
          categoryId: 'other',
          categoryName: 'Chuyển khoản nội bộ',
          occurredAt: DateTime(2026, 12, 5, 10, 0),
        ),
        LedgerEntryView(
          id: 'exp_food',
          title: 'Cơm trưa',
          amountMinor: 150000,
          isIncome: false,
          isTransfer: false,
          isRefund: false,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'food',
          categoryName: 'Ăn uống',
          occurredAt: DateTime(2026, 12, 10, 12, 0),
        ),
      ];

      final data = V2AccountingEngine.compute(
        entries: entries,
        wallets: wallets,
        categoryNames: catNames,
        budgets: const [],
        filter: ChartsFilterState(anchorDate: anchor),
      );

      expect(data.grossIncomeMinor, 1200000);
      expect(data.netExpenseMinor, 150000);
      expect(data.categorySlices.length, 1);
      expect(data.categorySlices.single.netExpenseMinor, 150000);

      final bidvBal = data.walletBalances
          .firstWhere((w) => w.walletId == 'bidv')
          .balanceMinor;
      final momoBal = data.walletBalances
          .firstWhere((w) => w.walletId == 'momo')
          .balanceMinor;
      expect(bidvBal, 350000);
      expect(momoBal, 700000);
      expect(data.netWorthSeries.last.balanceMinor, 1050000);
    });

    test('Refunds deduct accurately from matching category slice & net total',
        () {
      final entries = [
        LedgerEntryView(
          id: 'f1',
          title: 'Bữa tối',
          amountMinor: 200000,
          isIncome: false,
          isTransfer: false,
          isRefund: false,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'food',
          categoryName: 'Ăn uống',
          occurredAt: DateTime(2026, 12, 11, 19, 0),
        ),
        LedgerEntryView(
          id: 'f_ref',
          title: 'Hoàn đơn GrabFood',
          amountMinor: 50000,
          isIncome: true,
          isTransfer: false,
          isRefund: true,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'food',
          categoryName: 'Hoàn tiền',
          occurredAt: DateTime(2026, 12, 12, 9, 0),
        ),
        LedgerEntryView(
          id: 'gen_ref',
          title: 'Hoàn tiền chung',
          amountMinor: 20000,
          isIncome: true,
          isTransfer: false,
          isRefund: true,
          walletId: 'momo',
          walletName: 'MoMo',
          categoryId: 'refund',
          categoryName: 'Hoàn tiền',
          occurredAt: DateTime(2026, 12, 13, 9, 0),
        ),
      ];

      final data = V2AccountingEngine.compute(
        entries: entries,
        wallets: wallets,
        categoryNames: catNames,
        budgets: const [],
        filter: ChartsFilterState(anchorDate: anchor),
      );

      expect(data.grossExpenseMinor, 200000);
      expect(data.totalRefundMinor, 70000);
      expect(data.netExpenseMinor, 130000);
      expect(data.unattributedRefundMinor, 20000);
      expect(data.categorySlices.single.categoryId, 'food');
      expect(data.categorySlices.single.netExpenseMinor, 150000);
      expect(data.categorySlices.single.transactions.length, 2);
    });

    test('Budget burn rate & safe daily allowance calculate exact daily pace',
        () {
      final entries = [
        LedgerEntryView(
          id: 'e1',
          title: 'Ăn uống tuần 1',
          amountMinor: 600000,
          isIncome: false,
          isTransfer: false,
          isRefund: false,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'food',
          categoryName: 'Ăn uống',
          occurredAt: DateTime(2026, 12, 3, 12, 0),
        ),
        LedgerEntryView(
          id: 'e2',
          title: 'Ăn uống tuần 2',
          amountMinor: 400000,
          isIncome: false,
          isTransfer: false,
          isRefund: false,
          walletId: 'bidv',
          walletName: 'BIDV',
          categoryId: 'food',
          categoryName: 'Ăn uống',
          occurredAt: DateTime(2026, 12, 9, 12, 0),
        ),
      ];

      final budgets = [
        BudgetConfigView(
          budgetId: 'b_food',
          name: 'Ngân sách Ăn uống',
          limitMinor: 3000000,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 30),
          categoryFks: const ['food'],
        ),
      ];

      final data = V2AccountingEngine.compute(
        entries: entries,
        wallets: wallets,
        categoryNames: catNames,
        budgets: budgets,
        filter: ChartsFilterState(anchorDate: DateTime(2026, 12, 10)),
      );

      final b = data.budgets.single;
      expect(b.totalDays, 30);
      expect(b.elapsedDays, 10);
      expect(b.remainingDays, 20);
      expect(b.spentMinor, 1000000);
      expect(b.remainingMinor, 2000000);
      expect(b.burnRatePerDayMinor, 100000);
      expect(b.safeDailyAllowanceMinor, 100000);
    });

    testWidgets(
        'Widget drill-down matches chart total & renders zero overflow on 320px phone & 1280px desktop',
        (tester) async {
      final db = FinanceDatabase(NativeDatabase.memory());

      await db.into(db.wallets).insert(
            WalletsCompanion.insert(
              walletPk: const Value('bidv'),
              name: 'BIDV',
              order: 0,
              currency: const Value('vnd'),
              decimals: const Value(0),
            ),
          );
      await db.into(db.wallets).insert(
            WalletsCompanion.insert(
              walletPk: const Value('momo'),
              name: 'MoMo',
              order: 1,
              currency: const Value('vnd'),
              decimals: const Value(0),
            ),
          );
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              categoryPk: const Value('food'),
              name: 'Ăn uống',
              order: 0,
            ),
          );
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              categoryPk: const Value('salary'),
              name: 'Lương',
              order: 1,
              income: const Value(true),
            ),
          );
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              categoryPk: const Value('other'),
              name: 'Khác',
              order: 2,
            ),
          );

      // Seed salary, internal transfer (paired), food expense + food refund
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_sal'),
              name: 'Lương tháng 12',
              amount: 1000000.0,
              note: '',
              categoryFk: 'salary',
              walletFk: const Value('bidv'),
              dateCreated: Value(DateTime(2026, 12, 1, 9, 0)),
              income: const Value(true),
              paid: const Value(true),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_momo_inc'),
              name: 'Thưởng MoMo',
              amount: 200000.0,
              note: '',
              categoryFk: 'salary',
              walletFk: const Value('momo'),
              dateCreated: Value(DateTime(2026, 12, 2, 9, 0)),
              income: const Value(true),
              paid: const Value(true),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_tr_out'),
              name: 'Chuyển MoMo',
              amount: -500000.0,
              note: '',
              categoryFk: 'other',
              walletFk: const Value('bidv'),
              dateCreated: Value(DateTime(2026, 12, 5, 10, 0)),
              income: const Value(false),
              paid: const Value(true),
              budgetFksExclude: const Value(['transfer_excluded']),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_tr_in'),
              pairedTransactionFk: const Value('tx_tr_out'),
              name: 'Chuyển MoMo',
              amount: 500000.0,
              note: '',
              categoryFk: 'other',
              walletFk: const Value('momo'),
              dateCreated: Value(DateTime(2026, 12, 5, 10, 0)),
              income: const Value(true),
              paid: const Value(true),
              budgetFksExclude: const Value(['transfer_excluded']),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_food'),
              name: 'Bún bò Huế',
              amount: -200000.0,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('bidv'),
              dateCreated: Value(DateTime(2026, 12, 10, 12, 0)),
              income: const Value(false),
              paid: const Value(true),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_food_ref'),
              name: 'Hoàn quán Bún bò',
              amount: 50000.0,
              note: '[Hoàn tiền] Giảm sai món',
              categoryFk: 'food',
              walletFk: const Value('bidv'),
              dateCreated: Value(DateTime(2026, 12, 11, 12, 0)),
              income: const Value(true),
              paid: const Value(true),
              budgetFksExclude: const Value(['refund_credit']),
            ),
          );
      await db.into(db.budgets).insert(
            BudgetsCompanion.insert(
              budgetPk: const Value('b1'),
              name: 'Ngân sách Ăn uống',
              amount: 1000000.0,
              startDate: DateTime(2026, 12, 1),
              endDate: DateTime(2026, 12, 31),
              periodLength: 31,
              order: 0,
              categoryFks: const Value(['food']),
            ),
          );

      // Verify narrow 320px phone layout & drill-down
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            v2DatabaseProvider.overrideWithValue(db),
            v2ChartsFilterProvider.overrideWith(
              (ref) => ChartsFilterState(anchorDate: anchor),
            ),
          ],
          child: MaterialApp(
            theme: V2Theme.light(),
            home: const Scaffold(body: ChartsDashboardPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Verify BIDV balance = 1,000,000 - 500,000 - 200,000 + 50,000 = 350,000 ₫
      // and MoMo balance = 200,000 + 500,000 = 700,000 ₫
      expect(find.text('350.000 ₫'), findsOneWidget);
      expect(find.text('700.000 ₫'), findsOneWidget);

      // Tap Donut legend item for 'Ăn uống' and check exact drill-down total (150.000 ₫)
      final sliceFinder = find.byKey(const ValueKey('donut_slice_food'));
      await tester.ensureVisible(sliceFinder);
      await tester.tap(sliceFinder);
      await tester.pumpAndSettle();

      expect(find.text('Tổng khớp biểu đồ (2 GD)'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CategoryDrilldownSheet),
          matching: find.text('150.000 ₫'),
        ),
        findsNWidgets(2),
      );
      expect(find.text('Bún bò Huế'), findsOneWidget);
      expect(find.text('Hoàn quán Bún bò'), findsOneWidget);

      // Close sheet and verify 1280x800 desktop layout
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Safe Drift StreamProvider teardown
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      final closeFuture = db.close();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => closeFuture);
    });
  });
}

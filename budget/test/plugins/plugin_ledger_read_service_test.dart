import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/plugins/services/plugin_ledger_read_service.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    if (Platform.isWindows) {
      final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
      if (winSqlite.existsSync()) {
        open.overrideFor(
          OperatingSystem.windows,
          () => DynamicLibrary.open(winSqlite.path),
        );
      }
    }
  });

  late FinanceDatabase db;
  late PluginLedgerReadService service;

  setUp(() async {
    db = FinanceDatabase(NativeDatabase.memory());
    service = PluginLedgerReadService(db);

    await db.into(db.wallets).insert(
          WalletsCompanion.insert(
            walletPk: const Value('w_main'),
            name: 'Ví chính',
            order: 0,
            currency: const Value('vnd'),
            decimals: const Value(0),
          ),
        );
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: const Value('c_food'),
            name: 'Ăn uống',
            order: 0,
            income: const Value(false),
          ),
        );
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: const Value('c_salary'),
            name: 'Lương',
            order: 1,
            income: const Value(true),
          ),
        );
    await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            budgetPk: const Value('b_food'),
            name: 'Ngân sách ăn uống',
            amount: 2000000,
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31, 23, 59, 59),
            periodLength: 1,
            order: 0,
            categoryFks: const Value(['c_food']),
          ),
        );
    await db.into(db.objectives).insert(
          ObjectivesCompanion.insert(
            objectivePk: const Value('g_laptop'),
            type: const Value(ObjectiveType.goal),
            name: 'Mua laptop',
            amount: 20000000,
            order: 0,
            income: const Value(true),
          ),
        );
    await db.into(db.objectives).insert(
          ObjectivesCompanion.insert(
            objectivePk: const Value('l_minh'),
            type: const Value(ObjectiveType.loan),
            name: 'Cho Minh mượn',
            amount: 1000000,
            order: 1,
            income: const Value(true),
          ),
        );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('tx_salary'),
            name: 'Lương tháng 12',
            amount: 10000000,
            note: 'cty',
            categoryFk: 'c_salary',
            walletFk: const Value('w_main'),
            dateCreated: Value(DateTime(2026, 12, 5)),
            income: const Value(true),
            paid: const Value(true),
            skipPaid: const Value(false),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('tx_food'),
            name: 'Cà phê sáng',
            amount: -50000,
            note: 'quan quen',
            categoryFk: 'c_food',
            walletFk: const Value('w_main'),
            dateCreated: Value(DateTime(2026, 12, 10)),
            income: const Value(false),
            paid: const Value(true),
            skipPaid: const Value(false),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('tx_sub'),
            name: 'Netflix',
            amount: -260000,
            note: '',
            categoryFk: 'c_food',
            walletFk: const Value('w_main'),
            dateCreated: Value(DateTime(2026, 12, 12)),
            income: const Value(false),
            paid: const Value(true),
            skipPaid: const Value(false),
            type: const Value(TransactionSpecialType.subscription),
            periodLength: const Value(1),
            reoccurrence: const Value(BudgetReoccurence.monthly),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('tx_goal'),
            name: 'Góp laptop',
            amount: 5000000,
            note: '',
            categoryFk: 'c_salary',
            walletFk: const Value('w_main'),
            dateCreated: Value(DateTime(2026, 12, 15)),
            income: const Value(true),
            paid: const Value(true),
            skipPaid: const Value(false),
            objectiveFk: const Value('g_laptop'),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  test('getSummary and list* endpoints aggregate accurately', () async {
    final summary = await service.getSummary(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31, 23, 59, 59),
    );
    final totals = summary['totals'] as Map<String, dynamic>;
    expect(totals['incomeMinor'], 15000000);
    expect(totals['expenseMinor'], 310000);
    expect(totals['netMinor'], 14690000);
    expect(totals['transactionCount'], 4);
    expect(summary['totalBalanceMinor'], 14690000);
    expect(summary['activeBudgetCount'], 1);
    expect(summary['goalCount'], 1);
    expect(summary['loanCount'], 1);
    expect(summary['subscriptionCount'], 1);

    final wallets = (await service.listWallets())['wallets'] as List;
    expect(wallets.length, 1);

    final cats = (await service.listCategories())['categories'] as List;
    expect(cats.length, 2);

    final budgets = (await service.listBudgets())['budgets'] as List;
    expect(budgets.single['spentMinor'], 310000);
    expect(budgets.single['remainingMinor'], 1690000);

    final goals = (await service.listGoals())['goals'] as List;
    expect(goals.single['currentMinor'], 5000000);
    expect(goals.single['progressPct'], 25.0);

    final loans = await service.listLoans();
    expect((loans['loanObjectives'] as List).length, 1);
    expect(loans['creditTotalMinor'], 1000000);

    final subs = (await service.listSubscriptions())['subscriptions'] as List;
    expect(subs.single['name'], 'Netflix');
  });

  test('queryTransactions supports filters, clamping, and 120 KB payload cap', () async {
    final bySearch = await service.queryTransactions(search: 'cà phê');
    expect(bySearch['totalCount'], 1);
    expect((bySearch['items'] as List).single['transactionPk'], 'tx_food');

    final byDir = await service.queryTransactions(direction: 'income');
    expect(byDir['totalCount'], 2);

    // Insert 400 heavy transactions to verify UTF-8 byte cap <= 120 KB.
    final longNote = 'x' * 450;
    await db.batch((b) {
      for (int i = 0; i < 400; i++) {
        b.insert(
          db.transactions,
          TransactionsCompanion.insert(
            transactionPk: Value('bulk_$i'),
            name: 'Giao dịch dài số $i ' + ('a' * 120),
            amount: -1000,
            note: longNote,
            categoryFk: 'c_food',
            walletFk: const Value('w_main'),
            dateCreated: Value(DateTime(2026, 11, 1).add(Duration(minutes: i))),
            income: const Value(false),
            paid: const Value(true),
            skipPaid: const Value(false),
          ),
        );
      }
    });

    final capped = await service.queryTransactions(limit: 999);
    expect(capped['limit'], kMaxPluginTransactionsQueryLimit);
    expect(capped['truncated'], isTrue);
    expect(capped['hasMore'], isTrue);
    expect(
      utf8.encode(jsonEncode(capped)).length,
      lessThanOrEqualTo(kMaxPluginLedgerResponseBytes),
    );
  });
}

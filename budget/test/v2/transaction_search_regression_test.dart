import 'dart:async';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/transactionsSearchPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/util/debouncer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_localization_helper.dart';

class _FakeSearchDatabase extends Fake implements FinanceDatabase {
  final List<TransactionWithCategory> allItems;
  final List<String?> capturedQueries = [];
  final List<DateTimeRange?> capturedRanges = [];
  int queryCalls = 0;

  _FakeSearchDatabase(this.allItems);

  @override
  Stream<double?> watchTotalSpentGivenList(
    AllWallets allWallets,
    List<String> transactionPks,
  ) {
    return Stream<double?>.value(0);
  }

  @override
  Stream<List<Objective>> watchAllObjectives({
    String? searchFor,
    int? limit,
    int? offset,
    bool? isIncome,
    bool hideArchived = false,
    bool archivedLast = false,
    required ObjectiveType objectiveType,
    bool? showDifferenceLoans,
  }) {
    return Stream<List<Objective>>.value(const <Objective>[]);
  }

  @override
  Stream<List<Budget>> watchAllAddableBudgets({bool archivedLast = true}) {
    return Stream<List<Budget>>.value(const <Budget>[]);
  }

  @override
  Stream<List<TransactionWithCategory>> getTransactionCategoryWithDay(
    DateTime? start,
    DateTime? end, {
    String search = '',
    List<String>? categoryFks,
    List<String>? categoryFksExclude,
    List<String> walletFks = const [],
    required List<BudgetTransactionFilters>? budgetTransactionFilters,
    required List<String>? memberTransactionFilters,
    String? member,
    String? onlyShowTransactionsBelongingToBudgetPk,
    SearchFilters? searchFilters,
    int? limit,
    Budget? budget,
  }) {
    queryCalls++;
    final String? q = searchFilters?.searchQuery;
    final DateTimeRange? range = searchFilters?.dateTimeRange;
    capturedQueries.add(q);
    capturedRanges.add(range);

    final List<TransactionWithCategory> filtered = allItems.where((item) {
      if (q != null && q.isNotEmpty) {
        final String lowerQ = q.toLowerCase();
        final bool matchName = item.transaction.name.toLowerCase().contains(lowerQ);
        final bool matchNote = item.transaction.note.toLowerCase().contains(lowerQ);
        final bool matchCat = item.category.name.toLowerCase().contains(lowerQ);
        if (!matchName && !matchNote && !matchCat) return false;
      }
      if (range != null) {
        final DateTime d = item.transaction.dateCreated;
        if (d.isBefore(range.start) || d.isAfter(range.end)) return false;
      }
      return true;
    }).toList();

    return Stream<List<TransactionWithCategory>>.value(filtered);
  }
}

TransactionWithCategory _makeTx({
  required String id,
  required String name,
  required double amount,
  required DateTime date,
  String note = '',
  String categoryName = 'Food',
}) {
  final category = TransactionCategory(
    categoryPk: 'cat_$categoryName',
    name: categoryName,
    dateCreated: date,
    order: 0,
    income: amount > 0,
  );
  final tx = Transaction(
    transactionPk: id,
    name: name,
    amount: amount,
    note: note,
    categoryFk: category.categoryPk,
    walletFk: 'w_main',
    dateCreated: date,
    income: amount > 0,
    paid: true,
    skipPaid: false,
  );
  return TransactionWithCategory(
    category: category,
    transaction: tx,
    objectiveLoan: null,
  );
}

Widget _wrapApp({
  required AllWallets wallets,
  required Widget child,
}) {
  final ProTokens tokens = ProTokens.resolve(ProStyle.okx, Brightness.dark);
  return ProExperienceScope(
    motion: const MotionSettings(enabled: false),
    haptics: HapticService(settings: const HapticSettings(enabled: false)),
    child: Provider<AllWallets>.value(
      value: wallets,
      child: MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[tokens],
        ),
        themeAnimationDuration: Duration.zero,
        home: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  late Map<String, dynamic> settingsBackup;
  late AllWallets wallets;
  late List<TransactionWithCategory> sampleItems;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sharedPreferences = await SharedPreferences.getInstance();
    await loadViTranslationsForTest();
    appStateSettings = await getDefaultPreferences();
  });

  setUp(() {
    settingsBackup = Map<String, dynamic>.from(appStateSettings);
    appStateSettings['netSpendingDayTotal'] = false;
    appStateSettings['restrictAmountOfInitiallyLoadedTransactions'] = false;
    appStateSettings['batterySaver'] = false;
    appStateSettings['appAnimations'] = 0;
    appStateSettings['font'] = 'Inter';
    appStateSettings['materialYou'] = false;
    appStateSettings['disableShadows'] = true;
    appStateSettings['incognitoKeyboard'] = false;
    appStateSettings['searchTransactionsSetFiltersString'] = null;
    appStateSettings['selectedWalletPk'] = 'w_main';
    appStateSettings['showTotalCashFlow'] = false;

    final wallet = TransactionWallet(
      walletPk: 'w_main',
      name: 'Main',
      dateCreated: DateTime(2026, 1, 1),
      order: 0,
      currency: 'vnd',
      decimals: 0,
    );
    wallets = AllWallets(
      list: <TransactionWallet>[wallet],
      indexedByPk: <String, TransactionWallet>{wallet.walletPk: wallet},
    );

    sampleItems = <TransactionWithCategory>[
      _makeTx(
        id: 'tx_1',
        name: 'Cafe sua da',
        amount: -35000,
        date: DateTime(2026, 12, 10, 9, 0),
        categoryName: 'Drinks',
      ),
      _makeTx(
        id: 'tx_2',
        name: 'An sang pho',
        amount: -50000,
        date: DateTime(2026, 12, 12, 8, 0),
        categoryName: 'Food',
      ),
      _makeTx(
        id: 'tx_3',
        name: 'Luong thang 12',
        amount: 15000000,
        date: DateTime(2026, 11, 25, 10, 0),
        categoryName: 'Salary',
      ),
    ];
  });

  tearDown(() {
    appStateSettings
      ..clear()
      ..addAll(settingsBackup);
  });

  group('TransactionEntries in-place SearchFilters invalidation', () {
    testWidgets(
      're-queries on in-place searchQuery, dateTimeRange, and clearSearchFilters, '
      'and preserves stream cache when filter contents are unchanged',
      (tester) async {
        final fakeDb = _FakeSearchDatabase(sampleItems);
        database = fakeDb;

        final SearchFilters sharedFilters = SearchFilters();
        late StateSetter triggerRebuild;
        SearchFilters currentFilters = sharedFilters;

        await tester.pumpWidget(
          _wrapApp(
            wallets: wallets,
            child: StatefulBuilder(
              builder: (context, setState) {
                triggerRebuild = setState;
                return SingleChildScrollView(
                  child: TransactionEntries(
                    null,
                    null,
                    renderType: TransactionEntriesRenderType.nonSlivers,
                    listID: 'TestSearchList',
                    searchFilters: currentFilters,
                    showNoResults: true,
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(fakeDb.queryCalls, 1);
        expect(fakeDb.capturedQueries.last, isNull);
        expect(find.text('Cafe sua da'), findsOneWidget);
        expect(find.text('An sang pho'), findsOneWidget);
        expect(find.text('Luong thang 12'), findsOneWidget);

        // 1. Mutate searchQuery in place on the SAME SearchFilters instance
        triggerRebuild(() {
          sharedFilters.searchQuery = 'cafe';
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(fakeDb.queryCalls, 2);
        expect(fakeDb.capturedQueries.last, 'cafe');
        expect(find.text('Cafe sua da'), findsOneWidget);
        expect(find.text('An sang pho'), findsNothing);
        expect(find.text('Luong thang 12'), findsNothing);

        // 2. Rebuild parent WITHOUT changing filters -> must reuse cached stream
        triggerRebuild(() {});
        await tester.pump();
        expect(fakeDb.queryCalls, 2);

        // 3. Replace with a NEW SearchFilters instance with identical contents -> must reuse cached stream
        triggerRebuild(() {
          currentFilters = SearchFilters(searchQuery: 'cafe');
        });
        await tester.pump();
        expect(fakeDb.queryCalls, 2);

        // 4. Mutate dateTimeRange in place -> must re-query
        final DateTimeRange novRange = DateTimeRange(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30, 23, 59, 59),
        );
        triggerRebuild(() {
          currentFilters.searchQuery = null;
          currentFilters.dateTimeRange = novRange;
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(fakeDb.queryCalls, 3);
        expect(fakeDb.capturedRanges.last, novRange);
        expect(find.text('Luong thang 12'), findsOneWidget);
        expect(find.text('Cafe sua da'), findsNothing);

        // 5. clearSearchFilters in place -> must re-query and show all items
        triggerRebuild(() {
          currentFilters.clearSearchFilters();
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(fakeDb.queryCalls, 4);
        expect(fakeDb.capturedQueries.last, isNull);
        expect(fakeDb.capturedRanges.last, isNull);
        expect(find.text('Cafe sua da'), findsOneWidget);
        expect(find.text('An sang pho'), findsOneWidget);
        expect(find.text('Luong thang 12'), findsOneWidget);
      },
    );
  });

  group('TransactionsSearchPage search bar end-to-end', () {
    testWidgets(
      'debounces trimmed typing, submits immediately, clears to null, and disposes safely mid-debounce',
      (tester) async {
        final fakeDb = _FakeSearchDatabase(sampleItems);
        database = fakeDb;

        await tester.pumpWidget(
          _wrapApp(
            wallets: wallets,
            child: const TransactionsSearchPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final int initialCalls = fakeDb.queryCalls;
        expect(initialCalls, greaterThanOrEqualTo(1));

        final Finder inputFinder = find.byType(TextFormField);
        expect(inputFinder, findsOneWidget);

        // Type with surrounding spaces -> should debounce 500ms then query trimmed "cafe"
        await tester.enterText(inputFinder, '  cafe  ');
        await tester.pump(const Duration(milliseconds: 200));
        expect(fakeDb.queryCalls, initialCalls);

        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 50));
        expect(fakeDb.queryCalls, initialCalls + 1);
        expect(fakeDb.capturedQueries.last, 'cafe');
        expect(find.text('Cafe sua da'), findsOneWidget);
        expect(find.text('An sang pho'), findsNothing);

        // Submit immediately should cancel pending debounce and only fire once
        await tester.enterText(inputFinder, '  pho ');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(fakeDb.queryCalls, initialCalls + 2);
        expect(fakeDb.capturedQueries.last, 'pho');
        expect(find.text('An sang pho'), findsOneWidget);
        expect(find.text('Cafe sua da'), findsNothing);

        // Wait past debounce window to ensure cancelled debounce doesn't fire again
        await tester.pump(const Duration(milliseconds: 600));
        expect(fakeDb.queryCalls, initialCalls + 2);

        // Clear text -> resets searchQuery to null
        await tester.enterText(inputFinder, '   ');
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 50));
        expect(fakeDb.queryCalls, initialCalls + 3);
        expect(fakeDb.capturedQueries.last, isNull);
        expect(find.text('Cafe sua da'), findsOneWidget);
        expect(find.text('An sang pho'), findsOneWidget);

        // Dispose mid-debounce must not throw
        await tester.enterText(inputFinder, 'luong');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(_wrapApp(wallets: wallets, child: const SizedBox()));
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('parseSearchQueryForAmountText safety', () {
    test('returns null for NaN, Infinity, and non-numeric strings', () {
      expect(parseSearchQueryForAmountText('nan'), isNull);
      expect(parseSearchQueryForAmountText('NaN'), isNull);
      expect(parseSearchQueryForAmountText('infinity'), isNull);
      expect(parseSearchQueryForAmountText('-Infinity'), isNull);
      expect(parseSearchQueryForAmountText('abc'), isNull);
    });

    test('computes bounds for integer and decimal queries', () {
      expect(parseSearchQueryForAmountText('50000'), (50000.0, 50001.0));
      final (double low, double high) = parseSearchQueryForAmountText('50.25')!;
      expect(low, closeTo(50.25, 1e-9));
      expect(high, closeTo(50.26, 1e-9));
    });
  });

  group('searchQueryVariantsForLike & Debouncer.cancel', () {
    test('returns single trimmed token for ASCII and case variants for Vietnamese', () {
      expect(searchQueryVariantsForLike('  coffee  '), <String>['coffee']);
      expect(searchQueryVariantsForLike('   '), isEmpty);

      final variants = searchQueryVariantsForLike('ăn sáng');
      expect(variants, contains('ăn sáng'));
      expect(variants, contains('Ăn sáng'));
      expect(variants, contains('ĂN SÁNG'));
      expect(variants, contains('Ăn Sáng'));
    });

    test('Debouncer.cancel prevents scheduled callback from executing', () async {
      final debouncer = Debouncer(milliseconds: 40);
      bool fired = false;
      debouncer.run(() {
        fired = true;
      });
      debouncer.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(fired, isFalse);
    });
  });
}

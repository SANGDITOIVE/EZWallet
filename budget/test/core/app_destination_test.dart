import 'package:budget/core/navigation/app_destination.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const defaultPinned = <String>['home', 'transactions', 'allSpending'];

  group('AppDestinations registry', () {
    test('registers all former sidebar destinations uniquely', () {
      final ids = AppDestinations.all.map((d) => d.id).toSet();
      expect(ids.length, AppDestinations.all.length);

      for (final required in <String>[
        AppDestinations.home,
        AppDestinations.transactions,
        AppDestinations.budgets,
        AppDestinations.goals,
        AppDestinations.subscriptions,
        AppDestinations.scheduled,
        AppDestinations.loans,
        AppDestinations.allSpending,
        AppDestinations.accountDetails,
        AppDestinations.budgetDetails,
        AppDestinations.categoriesDetails,
        AppDestinations.titlesDetails,
        AppDestinations.goalsDetails,
        AppDestinations.autoSync,
        AppDestinations.settings,
        AppDestinations.about,
        AppDestinations.more,
      ]) {
        expect(AppDestinations.findById(required), isNotNull,
            reason: 'Missing destination $required');
      }
    });

    test('contains all 5 Edit Data sub-destinations', () {
      final dataIds =
          AppDestinations.editDataDestinations.map((d) => d.id).toSet();
      expect(
        dataIds,
        containsAll(<String>[
          'accountDetails',
          'budgetDetails',
          'categoriesDetails',
          'titlesDetails',
          'goalsDetails',
        ]),
      );
    });
  });

  group('NavPrefs', () {
    test('reads valid customNavBarShortcut0..2 and appends more', () {
      final prefs = NavPrefs.fromSettings(const <String, dynamic>{
        'customNavBarShortcut0': 'home',
        'customNavBarShortcut1': 'budgets',
        'customNavBarShortcut2': 'loans',
      });
      expect(prefs.pinnedTabIds, <String>['home', 'budgets', 'loans']);
      expect(prefs.barSlotIds, <String>['home', 'budgets', 'loans', 'more']);
      expect(prefs.isPinned('budgets'), isTrue);
      expect(prefs.isPinned('transactions'), isFalse);
    });

    test('falls back to default tabs when empty or invalid', () {
      final prefs = NavPrefs.fromSettings(const <String, dynamic>{
        'customNavBarShortcut0': '',
        'customNavBarShortcut1': 'invalid',
        'customNavBarShortcut2': null,
      });
      expect(prefs.pinnedTabIds, <String>['home', 'transactions', 'allSpending']);
    });

    test('deduplicates repeated shortcuts', () {
      final prefs = NavPrefs.fromSettings(const <String, dynamic>{
        'customNavBarShortcut0': 'home',
        'customNavBarShortcut1': 'home',
        'customNavBarShortcut2': 'goals',
      });
      expect(prefs.pinnedTabIds, <String>['home', 'goals']);
    });
  });

  group('destinationForRoute', () {
    test('maps every stackedIndex properly with default pinned tabs', () {
      final cases = <int, String>{
        0: 'home',
        1: 'transactions',
        2: 'more', // budgets not pinned
        3: 'more',
        4: 'more',
        5: 'more', // subscriptions not pinned
        6: 'more',
        7: 'allSpending',
        8: 'more',
        9: 'more',
        10: 'more',
        11: 'more',
        12: 'more',
        13: 'more',
        14: 'more', // goals not pinned
        15: 'more',
        16: 'more', // scheduled not pinned
        17: 'more', // loans not pinned
        19: 'more',
      };

      cases.forEach((index, expected) {
        expect(
          destinationForRoute(
            stackedIndex: index,
            pinnedTabIds: defaultPinned,
          ),
          expected,
          reason: 'stackedIndex $index should resolve to $expected',
        );
      });
    });

    test('highlights pinned planning tabs when user customizes bar', () {
      const customPinned = <String>['budgets', 'goals', 'loans'];
      expect(
        destinationForRoute(stackedIndex: 2, pinnedTabIds: customPinned),
        'budgets',
      );
      expect(
        destinationForRoute(stackedIndex: 14, pinnedTabIds: customPinned),
        'goals',
      );
      expect(
        destinationForRoute(stackedIndex: 17, pinnedTabIds: customPinned),
        'loans',
      );
      expect(
        destinationForRoute(stackedIndex: 0, pinnedTabIds: customPinned),
        'more',
      );
    });

    test('T3: Automation & Sync always resolves to more even over All Spending',
        () {
      expect(
        destinationForRoute(
          stackedIndex: 7,
          routeName: '/auto-sync',
          pinnedTabIds: defaultPinned,
        ),
        'more',
      );
      expect(
        destinationForRoute(
          stackedIndex: 7,
          routeName: 'EZwalletAutoSyncPage',
          pinnedTabIds: defaultPinned,
        ),
        'more',
      );
    });

    test('Add/Edit Transaction preserves caller tab', () {
      expect(
        destinationForRoute(
          stackedIndex: 1,
          routeName: '/add-transaction',
          pinnedTabIds: defaultPinned,
          callerTabId: 'transactions',
        ),
        'transactions',
      );
      expect(
        destinationForRoute(
          stackedIndex: 0,
          routeName: 'EditTransactionPage',
          pinnedTabIds: defaultPinned,
          callerTabId: 'home',
        ),
        'home',
      );
    });

    test('pushed Edit Data, Settings, and About routes resolve to more', () {
      for (final route in <String>[
        '/settings',
        '/about',
        '/edit-wallets',
        '/edit-budgets',
        '/edit-categories',
        '/edit-titles',
        '/edit-goals',
        '/customize-nav-bar',
        '/widgets-gallery',
      ]) {
        expect(
          destinationForRoute(
            stackedIndex: 0,
            routeName: route,
            pinnedTabIds: defaultPinned,
          ),
          'more',
          reason: '$route should highlight more',
        );
      }
    });

    test('slotIndexForDestination returns index or trailing more slot', () {
      expect(
        slotIndexForDestination(
          destinationId: 'home',
          pinnedTabIds: defaultPinned,
        ),
        0,
      );
      expect(
        slotIndexForDestination(
          destinationId: 'allSpending',
          pinnedTabIds: defaultPinned,
        ),
        2,
      );
      expect(
        slotIndexForDestination(
          destinationId: 'more',
          pinnedTabIds: defaultPinned,
        ),
        3,
      );
      expect(
        slotIndexForDestination(
          destinationId: 'budgets',
          pinnedTabIds: defaultPinned,
        ),
        3,
      );
    });
  });
}

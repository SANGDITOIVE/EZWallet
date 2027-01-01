// Path: lib/core/navigation/app_destination.dart
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/settings_auto/customize_nav_bar_page.dart';
import 'package:flutter/foundation.dart';

/// Logical grouping of destinations used across tablet navigation,
/// More hub shortcuts, Customize Menu Bar, and Settings search.
enum AppDestinationGroup {
  primary,
  planning,
  data,
  system,
}

/// Single source of truth describing a navigable destination in EZwallet.
@immutable
class AppDestination {
  const AppDestination({
    required this.id,
    required this.labelKey,
    required this.iconKey,
    required this.group,
    this.routeName,
    this.stackedIndex,
    this.customizable = false,
  });

  /// Canonical key aligned with [navBarIconsData] when applicable.
  final String id;

  /// Localization key (matching `navBarIconsData[id].label` or v2 key).
  final String labelKey;

  /// Key used by icon resolvers (`CategoryIconResolver`, `lucideNavIconForKey`).
  final String iconKey;

  /// Logical navigation group.
  final AppDestinationGroup group;

  /// Named/logical route identifier for pushed pages (null for root tabs).
  final String? routeName;

  /// Index inside `PageNavigationFrameworkState`'s combined IndexedStack.
  final int? stackedIndex;

  /// Whether this destination can be pinned onto the 3 customizable nav slots.
  final bool customizable;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppDestination &&
          other.id == id &&
          other.labelKey == labelKey &&
          other.iconKey == iconKey &&
          other.group == group &&
          other.routeName == routeName &&
          other.stackedIndex == stackedIndex &&
          other.customizable == customizable;

  @override
  int get hashCode => Object.hash(
        id,
        labelKey,
        iconKey,
        group,
        routeName,
        stackedIndex,
        customizable,
      );
}

/// Canonical registry of all app destinations (replaces ad-hoc lists across
/// sidebar, bottom nav, and More hub).
class AppDestinations {
  AppDestinations._();

  static const String home = 'home';
  static const String transactions = 'transactions';
  static const String allSpending = 'allSpending';
  static const String budgets = 'budgets';
  static const String goals = 'goals';
  static const String subscriptions = 'subscriptions';
  static const String scheduled = 'scheduled';
  static const String loans = 'loans';
  static const String more = 'more';
  static const String settings = 'settings';
  static const String about = 'about';
  static const String notifications = 'notifications';
  static const String accounts = 'accounts';
  static const String accountDetails = 'accountDetails';
  static const String budgetDetails = 'budgetDetails';
  static const String categoriesDetails = 'categoriesDetails';
  static const String titlesDetails = 'titlesDetails';
  static const String goalsDetails = 'goalsDetails';
  static const String analytics = 'analytics';
  static const String aiCopilot = 'aiCopilot';
  static const String autoSync = 'autoSync';
  static const String customizeNavBar = 'customizeNavBar';
  static const String widgetsGallery = 'widgetsGallery';

  static const List<AppDestination> all = <AppDestination>[
    AppDestination(
      id: home,
      labelKey: 'home',
      iconKey: 'home',
      group: AppDestinationGroup.primary,
      stackedIndex: 0,
      customizable: true,
    ),
    AppDestination(
      id: transactions,
      labelKey: 'transactions',
      iconKey: 'transactions',
      group: AppDestinationGroup.primary,
      stackedIndex: 1,
      customizable: true,
    ),
    AppDestination(
      id: budgets,
      labelKey: 'budgets',
      iconKey: 'budgets',
      group: AppDestinationGroup.planning,
      stackedIndex: 2,
      customizable: true,
    ),
    AppDestination(
      id: more,
      labelKey: 'more',
      iconKey: 'more',
      group: AppDestinationGroup.system,
      stackedIndex: 3,
    ),
    AppDestination(
      id: settings,
      labelKey: 'settings',
      iconKey: 'settings',
      group: AppDestinationGroup.system,
      routeName: '/settings',
      stackedIndex: 4,
    ),
    AppDestination(
      id: subscriptions,
      labelKey: 'subscriptions',
      iconKey: 'subscriptions',
      group: AppDestinationGroup.planning,
      stackedIndex: 5,
      customizable: true,
    ),
    AppDestination(
      id: notifications,
      labelKey: 'notifications',
      iconKey: 'notifications',
      group: AppDestinationGroup.system,
      routeName: '/notifications',
      stackedIndex: 6,
    ),
    AppDestination(
      id: allSpending,
      labelKey: 'all-spending',
      iconKey: 'allSpending',
      group: AppDestinationGroup.primary,
      stackedIndex: 7,
      customizable: true,
    ),
    AppDestination(
      id: accounts,
      labelKey: 'accounts',
      iconKey: 'accountDetails',
      group: AppDestinationGroup.system,
      routeName: '/accounts',
      stackedIndex: 8,
    ),
    AppDestination(
      id: accountDetails,
      labelKey: 'accounts',
      iconKey: 'accountDetails',
      group: AppDestinationGroup.data,
      routeName: '/edit-wallets',
      stackedIndex: 9,
    ),
    AppDestination(
      id: budgetDetails,
      labelKey: 'budgets',
      iconKey: 'budgetDetails',
      group: AppDestinationGroup.data,
      routeName: '/edit-budgets',
      stackedIndex: 10,
    ),
    AppDestination(
      id: categoriesDetails,
      labelKey: 'categories',
      iconKey: 'categoriesDetails',
      group: AppDestinationGroup.data,
      routeName: '/edit-categories',
      stackedIndex: 11,
    ),
    AppDestination(
      id: titlesDetails,
      labelKey: 'titles',
      iconKey: 'titlesDetails',
      group: AppDestinationGroup.data,
      routeName: '/edit-titles',
      stackedIndex: 12,
    ),
    AppDestination(
      id: about,
      labelKey: 'about',
      iconKey: 'about',
      group: AppDestinationGroup.system,
      routeName: '/about',
      stackedIndex: 13,
    ),
    AppDestination(
      id: goals,
      labelKey: 'goals',
      iconKey: 'goals',
      group: AppDestinationGroup.planning,
      stackedIndex: 14,
      customizable: true,
    ),
    AppDestination(
      id: goalsDetails,
      labelKey: 'goals',
      iconKey: 'goalsDetails',
      group: AppDestinationGroup.data,
      routeName: '/edit-goals',
      stackedIndex: 15,
    ),
    AppDestination(
      id: scheduled,
      labelKey: 'scheduled',
      iconKey: 'scheduled',
      group: AppDestinationGroup.planning,
      stackedIndex: 16,
      customizable: true,
    ),
    AppDestination(
      id: loans,
      labelKey: 'loans',
      iconKey: 'loans',
      group: AppDestinationGroup.planning,
      stackedIndex: 17,
      customizable: true,
    ),
    AppDestination(
      id: analytics,
      labelKey: 'analytics',
      iconKey: 'analytics',
      group: AppDestinationGroup.planning,
      stackedIndex: 19,
    ),
    AppDestination(
      id: aiCopilot,
      labelKey: 'AI Copilot',
      iconKey: 'aiCopilot',
      group: AppDestinationGroup.planning,
      stackedIndex: 21,
      customizable: true,
    ),
    AppDestination(
      id: autoSync,
      labelKey: 'hc.auto-and-sync',
      iconKey: 'sync',
      group: AppDestinationGroup.system,
      routeName: '/auto-sync',
    ),
    AppDestination(
      id: customizeNavBar,
      labelKey: 'customize-nav-bar',
      iconKey: 'settings',
      group: AppDestinationGroup.system,
      routeName: '/customize-nav-bar',
    ),
    AppDestination(
      id: widgetsGallery,
      labelKey: 'w_gallery_title',
      iconKey: 'widgets',
      group: AppDestinationGroup.system,
      routeName: '/widgets-gallery',
    ),
  ];

  static final Map<String, AppDestination> byId = <String, AppDestination>{
    for (final d in all) d.id: d,
  };

  static final Map<int, AppDestination> byStackedIndex = <int, AppDestination>{
    for (final d in all)
      if (d.stackedIndex != null) d.stackedIndex!: d,
  };

  static final Map<String, AppDestination> byRouteName = <String, AppDestination>{
    for (final d in all)
      if (d.routeName != null) d.routeName!: d,
  };

  /// All destinations that can appear in the 3 customizable slots.
  static List<AppDestination> get customizableDestinations =>
      all.where((d) => d.customizable).toList(growable: false);

  /// Destinations that belong to the former "Edit Data" sidebar group.
  static List<AppDestination> get editDataDestinations =>
      all.where((d) => d.group == AppDestinationGroup.data).toList(growable: false);

  static AppDestination? findById(String id) => byId[id];

  static AppDestination? findByStackedIndex(int index) => byStackedIndex[index];

  static NavBarIconData? iconDataFor(String id) => navBarIconsData[id];
}

/// Pure representation of the user's pinned navigation preferences (1..3 tabs
/// plus fixed "more" as the trailing destination).
@immutable
class NavPrefs {
  const NavPrefs({required this.pinnedTabIds});

  final List<String> pinnedTabIds;

  /// Reads the current shared preferences backing both mobile and tablet bars.
  factory NavPrefs.fromSettings([Map<String, dynamic>? settings]) {
    if (settings == null) {
      return NavPrefs(pinnedTabIds: getActiveNavBarTabKeys());
    }
    final List<String> active = <String>[];
    for (int i = 0; i < 3; i++) {
      final dynamic raw = settings['customNavBarShortcut$i'];
      if (raw is String &&
          raw.isNotEmpty &&
          kAllCustomizableNavBarTabs.contains(raw) &&
          !active.contains(raw)) {
        active.add(raw);
      }
    }
    if (active.isEmpty) {
      return NavPrefs(pinnedTabIds: List<String>.from(kDefaultNavBarTabs));
    }
    return NavPrefs(pinnedTabIds: active);
  }

  /// Writes updated pinned tab ids using the existing preference keys.
  Future<void> save() => saveCustomNavBarTabs(pinnedTabIds);

  /// Ordered slots rendered by the navigation bar (pinned tabs + fixed `more`).
  List<String> get barSlotIds => <String>[...pinnedTabIds, AppDestinations.more];

  bool isPinned(String destinationId) => pinnedTabIds.contains(destinationId);

  /// Convenience check matching existing `appStateSettings` keys.
  static Map<String, dynamic> get rawSettings => appStateSettings;
}

/// Route names that should preserve the tab that opened them rather than
/// moving the active selection indicator to "More".
const Set<String> kCallerTabPreservingRoutes = <String>{
  '/add-transaction',
  '/edit-transaction',
  'AddTransactionPage',
  'EditTransactionPage',
};

/// Pure function computing which navigation bar slot should be highlighted.
///
/// The active selection is strictly derived from the current route / stacked
/// index — never stored as separate mutable sidebar state (fixes T3).
String destinationForRoute({
  int? stackedIndex,
  String? routeName,
  required List<String> pinnedTabIds,
  String? callerTabId,
}) {
  // 1. Pushed sub-routes override the underlying stacked index.
  if (routeName != null && routeName.isNotEmpty) {
    if (kCallerTabPreservingRoutes.contains(routeName)) {
      if (callerTabId != null &&
          (pinnedTabIds.contains(callerTabId) ||
              callerTabId == AppDestinations.more)) {
        return callerTabId;
      }
    }

    // Exact match against registered pushed route names (e.g. '/auto-sync').
    final AppDestination? byRoute = AppDestinations.byRouteName[routeName];
    if (byRoute != null) {
      return pinnedTabIds.contains(byRoute.id)
          ? byRoute.id
          : AppDestinations.more;
    }

    // Match by destination id or common page class names.
    final String normalized = routeName.toLowerCase();
    if (normalized.contains('autosync') ||
        normalized.contains('auto-sync') ||
        normalized.contains('androidpermissions')) {
      return AppDestinations.more;
    }
    if (normalized.contains('settings') ||
        normalized.contains('customizenavbar') ||
        normalized.contains('widgetsgallery') ||
        normalized.contains('about') ||
        normalized.contains('editwallets') ||
        normalized.contains('editbudget') ||
        normalized.contains('editcategories') ||
        normalized.contains('editassociatedtitles') ||
        normalized.contains('editobjectives')) {
      return AppDestinations.more;
    }
    if (normalized.contains('transaction') &&
        (normalized.contains('add') || normalized.contains('edit'))) {
      if (callerTabId != null && pinnedTabIds.contains(callerTabId)) {
        return callerTabId;
      }
    }
  }

  // 2. Map current stacked page index to its canonical destination.
  if (stackedIndex != null) {
    final AppDestination? dest = AppDestinations.findByStackedIndex(stackedIndex);
    if (dest != null) {
      if (dest.id == AppDestinations.more) return AppDestinations.more;
      if (pinnedTabIds.contains(dest.id)) return dest.id;
      return AppDestinations.more;
    }
  }

  return AppDestinations.more;
}

/// Returns the slot index (0..pinnedTabIds.length) matching [destinationId].
int slotIndexForDestination({
  required String destinationId,
  required List<String> pinnedTabIds,
}) {
  final int idx = pinnedTabIds.indexOf(destinationId);
  if (idx >= 0) return idx;
  return pinnedTabIds.length; // "more" slot
}

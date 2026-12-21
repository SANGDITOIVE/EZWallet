// Path: lib/widgets/adaptive_nav/tablet_floating_nav_shell.dart
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/app_insets.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/navigation/app_destination.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/home/quick_add_bar.dart';
import 'package:budget/v2_features/inbox_swipe/review_popup.dart';
import 'package:budget/widgets/adaptive_nav/action_orb.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Current root stacked index mirrored for the tablet floating nav bar so
/// selection is always derived from navigation state rather than sidebar memory.
final ValueNotifier<int> tabletNavCurrentPageNotifier = ValueNotifier<int>(0);

/// Incremented whenever `CustomizeNavBarPage` saves or refreshes shortcuts.
final ValueNotifier<int> tabletNavPrefsRevision = ValueNotifier<int>(0);

/// Tracks the top-most route pushed on `navigatorKey` so pushed pages like
/// `EZwalletAutoSyncPage` highlight `More` instead of stale tabs (fixes T3).
class TabletNavRouteObserver extends NavigatorObserver {
  final List<Route<dynamic>> _stack = <Route<dynamic>>[];
  final ValueNotifier<String?> topRouteName = ValueNotifier<String?>(null);

  void _syncTop() {
    if (_stack.isEmpty) {
      topRouteName.value = null;
      return;
    }
    // Only report pushed sub-routes above the root page framework.
    if (_stack.length <= 1) {
      topRouteName.value = null;
      return;
    }
    final Route<dynamic> top = _stack.last;
    topRouteName.value = top.settings.name;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _syncTop();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _syncTop();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _syncTop();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final int idx = oldRoute != null ? _stack.indexOf(oldRoute) : -1;
    if (idx >= 0 && newRoute != null) {
      _stack[idx] = newRoute;
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _syncTop();
  }
}

final TabletNavRouteObserver tabletNavRouteObserver = TabletNavRouteObserver();

/// Adaptive shell wrapping the app's Navigator + snackbar layer.
///
/// - **Compact (`< 600dp`, phone):** renders [child] directly with ZERO wrapper
///   padding or overlays — mobile's horizontal U-notch `BottomNavBar` stays
///   100% untouched.
/// - **Medium / Expanded (`>= 600dp`, tablet):** reserves a left gutter and
///   floats a detached `+` [TabletActionOrb] above a vertical
///   [TabletFloatingNavPill], vertically centered within safe/taskbar insets
///   resolved via [AppInsetsBridge].
class AdaptiveNavShell extends StatefulWidget {
  const AdaptiveNavShell({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<AdaptiveNavShell> createState() => _AdaptiveNavShellState();
}

class _AdaptiveNavShellState extends State<AdaptiveNavShell>
    with WidgetsBindingObserver {
  String _lastCallerTabId = AppDestinations.home;
  NativeWindowInsetsSnapshot? _nativeInsets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshNativeInsets();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    _refreshNativeInsets();
  }

  Future<void> _refreshNativeInsets() async {
    final snap = await AppInsetsBridge.fetch();
    if (!mounted) return;
    if (snap != null) {
      setState(() {
        _nativeInsets = snap;
      });
    }
  }

  void _scrollToTopForStackedIndex(int index) {
    if (index == 0) homePageStateKey.currentState?.scrollToTop();
    if (index == 1) transactionsListPageStateKey.currentState?.scrollToTop();
    if (index == 2) budgetsListPageStateKey.currentState?.scrollToTop();
    if (index == 3) settingsPageStateKey.currentState?.scrollToTop();
    if (index == 5) subscriptionsPageStateKey.currentState?.scrollToTop();
    if (index == 7) {
      walletDetailsAllSpendingPageStateKey.currentState?.scrollToTop();
    }
    if (index == 14) objectivesListPageStateKey.currentState?.scrollToTop();
    if (index == 16) {
      upcomingOverdueTransactionsStateKey.currentState?.scrollToTop();
    }
    if (index == 17) creditDebtTransactionsKey.currentState?.scrollToTop();
  }

  void _onSelectDestination(
    String destinationId,
    List<String> pinnedTabIds,
  ) {
    final NavigatorState? nav = navigatorKey.currentState;
    final bool hasSubRoute = nav != null && nav.canPop();
    final NavBarIconData? iconData = navBarIconsData[destinationId];
    final int targetStackedIndex = destinationId == AppDestinations.more
        ? 3
        : (iconData?.navigationIndexedStackIndex ?? 0);

    final int currentStacked = tabletNavCurrentPageNotifier.value;
    if (!hasSubRoute && currentStacked == targetStackedIndex) {
      _scrollToTopForStackedIndex(targetStackedIndex);
      return;
    }

    if (hasSubRoute) {
      nav.popUntil((route) => route.isFirst);
    }
    if (pinnedTabIds.contains(destinationId) ||
        destinationId == AppDestinations.more) {
      _lastCallerTabId = destinationId;
    }
    pageNavigationFrameworkKey.currentState?.changePage(
      targetStackedIndex,
      switchNavbar: false,
    );
    HapticService.instance.play(Haptic.select);
  }

  void _onQuickAdd() {
    final BuildContext? ctx = navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    showQuickAddFromBottomBar(
      ctx,
      onScanCompleted: () => showPendingReviewPopup(ctx),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Subscribe to locale changes so labels/tooltips update immediately.
    EasyLocalization.of(context)?.locale;

    final bool isTablet = context.isTabletWindow;
    final bool hasOnboarded = appStateSettings['hasOnboarded'] == true;
    final bool showTabletNav = isTablet && hasOnboarded;

    // Phone (< 600dp): zero wrapper padding, zero overlay — 100% untouched.
    if (!isTablet) {
      return widget.child;
    }

    final mq = MediaQuery.of(context);
    final AppInsets insets = resolveAppInsets(
      padding: mq.padding,
      viewPadding: mq.viewPadding,
      viewInsets: mq.viewInsets,
      systemGestureInsets: mq.systemGestureInsets,
      native: _nativeInsets ?? AppInsetsBridge.cached,
    );

    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);
    final double leftGutter =
        showTabletNav ? (NavTokens.tabletContentLeftGutter + insets.left) : 0.0;
    final bool isVi =
        (EasyLocalization.of(context)?.locale.languageCode ?? 'vi') == 'vi';
    final String navGroupLabel =
        isVi ? 'Điều hướng chính' : 'Main navigation';
    final String addTooltip = 'add-transaction'.tr();

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Main app content shifted past the floating left nav pill & orb.
        AnimatedPadding(
          duration: shouldAnimate ? NavTokens.morphDuration : Duration.zero,
          curve: NavTokens.morphCurve,
          padding: EdgeInsets.only(left: leftGutter),
          child: widget.child,
        ),

        // Floating vertical menu pill + detached '+' ActionOrb (tablet only).
        if (showTabletNav)
          Positioned(
            left: insets.left + NavTokens.navEdgeMargin,
            top: math.max(12.0, insets.top + 8.0),
            bottom: math.max(12.0, insets.bottom + 8.0),
            child: IgnorePointer(
              ignoring: lockAppWaitForRestart == true,
              child: AnimatedOpacity(
                duration: shouldAnimate
                    ? NavTokens.morphDuration
                    : Duration.zero,
                curve: NavTokens.morphCurve,
                opacity: lockAppWaitForRestart == true ? 0.3 : 1.0,
                child: ValueListenableBuilder<int>(
                  valueListenable: tabletNavPrefsRevision,
                  builder: (context, _, __) {
                    final NavPrefs prefs = NavPrefs.fromSettings();
                    final List<String> pinnedIds = prefs.pinnedTabIds;
                    final List<String> slotIds = prefs.barSlotIds;

                    final List<TabletNavItem> items = slotIds.map((id) {
                      final NavBarIconData data =
                          navBarIconsData[id] ?? navBarIconsData['more']!;
                      return TabletNavItem.fromNavKey(
                        id,
                        label: (data.labelShort ?? data.label).tr(),
                        tooltip: data.label.tr(),
                      );
                    }).toList(growable: false);

                    return ValueListenableBuilder<int>(
                      valueListenable: tabletNavCurrentPageNotifier,
                      builder: (context, currentPage, _) {
                        return ValueListenableBuilder<String?>(
                          valueListenable: tabletNavRouteObserver.topRouteName,
                          builder: (context, topRoute, _) {
                            final String selectedId = destinationForRoute(
                              stackedIndex: currentPage,
                              routeName: topRoute,
                              pinnedTabIds: pinnedIds,
                              callerTabId: _lastCallerTabId,
                            );
                            if (topRoute == null) {
                              _lastCallerTabId = selectedId;
                            }

                            return Center(
                              child: SingleChildScrollView(
                                physics: const ClampingScrollPhysics(),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    TabletActionOrb(
                                      tooltip: addTooltip,
                                      onPressed: _onQuickAdd,
                                    ),
                                    const SizedBox(
                                      height: NavTokens.actionOrbGapToPill,
                                    ),
                                    TabletFloatingNavPill(
                                      items: items,
                                      selectedId: selectedId,
                                      semanticGroupLabel: navGroupLabel,
                                      positionLabelBuilder: (index, total) =>
                                          isVi
                                              ? '$index trên $total'
                                              : '$index of $total',
                                      onSelect: (id) =>
                                          _onSelectDestination(id, pinnedIds),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

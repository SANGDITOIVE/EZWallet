// Path: lib/widgets/adaptive_nav/tablet_floating_nav_shell.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/app_insets.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/navigation/app_destination.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/home/quick_add_bar.dart';
import 'package:budget/v2_features/home/quick_categories_service.dart';
import 'package:budget/v2_features/home/voice_recording_block.dart';
import 'package:budget/v2_features/inbox_swipe/review_popup.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:budget/widgets/adaptive_nav/dock/tablet_dock.dart';
import 'package:budget/widgets/adaptive_nav/dock/tablet_voice_controller.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:budget/widgets/adaptive_nav/tablet_nav_skin.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Current root stacked index mirrored for the tablet Dock so selection is
/// always derived from navigation state rather than separate sidebar memory.
final ValueNotifier<int> tabletNavCurrentPageNotifier = ValueNotifier<int>(0);

/// Incremented whenever `CustomizeNavBarPage` saves or refreshes shortcuts.
final ValueNotifier<int> tabletNavPrefsRevision = ValueNotifier<int>(0);

/// Incremented whenever tablet Dock settings change (side, mode, auto-dim,
/// list fallback, reset position) so `AdaptiveNavShell` rebuilds instantly.
final ValueNotifier<int> tabletDockSettingsRevision = ValueNotifier<int>(0);

/// Tracks active full-screen/modal overlays outside the navigator that should
/// temporarily hide the tablet Dock.
final ValueNotifier<int> tabletDockSuppressionCount = ValueNotifier<int>(0);

/// Tracks the top-most route pushed on `navigatorKey` so pushed pages like
/// `EZwalletAutoSyncPage` highlight `More` (fixes T3) AND detects open popup
/// routes (bottom sheets, dialogs, Review Panel) so the tablet Dock hides cleanly.
class TabletNavRouteObserver extends NavigatorObserver {
  final List<Route<dynamic>> _stack = <Route<dynamic>>[];
  final ValueNotifier<String?> topRouteName = ValueNotifier<String?>(null);
  final ValueNotifier<bool> hasPopupOpen = ValueNotifier<bool>(false);

  void _syncTop() {
    hasPopupOpen.value = _stack.any((Route<dynamic> r) => r is PopupRoute<dynamic>);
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
///   100% untouched (0px diff).
/// - **Medium / Expanded (`>= 600dp`, tablet):** keeps [child] **full-width
///   edge-to-edge** (fixes E4/E9 — zero blank white strip, full-window scrims),
///   injects resolved Android taskbar `AppInsets` into `MediaQuery` (fixes E5),
///   and floats the unified [TabletDock] (`NavOrb` + `AddOrb`, or fixed pill
///   rail in Rail mode).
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
  bool _isTablet = false;
  final ValueNotifier<bool> _isScrollingNotifier = ValueNotifier<bool>(false);
  final TabletVoiceBubbleController _voiceController =
      TabletVoiceBubbleController();
  final ValueNotifier<int> _dismissMenuRevision = ValueNotifier<int>(0);
  Timer? _scrollEndTimer;
  List<TransactionCategory> _quickCategories = const <TransactionCategory>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    quickCategoriesRevision.addListener(_onQuickCategoriesChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isTablet) return;
      _refreshNativeInsets();
      _loadQuickCategories();
      unawaited(
        _voiceController.loadDefaultLangAndPrewarm().catchError((Object e) {
          debugPrint('Tablet voice prewarm skipped: $e');
        }),
      );
    });
  }

  @override
  void dispose() {
    quickCategoriesRevision.removeListener(_onQuickCategoriesChanged);
    _scrollEndTimer?.cancel();
    _isScrollingNotifier.dispose();
    _dismissMenuRevision.dispose();
    _voiceController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onQuickCategoriesChanged() {
    unawaited(_loadQuickCategories());
  }

  @override
  void didChangeMetrics() {
    _refreshNativeInsets();
  }

  Future<void> _refreshNativeInsets() async {
    if (!mounted || !_isTablet) return;
    final NativeWindowInsetsSnapshot? snap = await AppInsetsBridge.fetch();
    if (!mounted || !_isTablet) return;
    if (snap != null && snap != _nativeInsets) {
      setState(() {
        _nativeInsets = snap;
      });
    }
  }

  Future<void> _loadQuickCategories() async {
    try {
      final List<TransactionCategory> cats =
          await loadSmartQuickCategories(limit: 12);
      if (!mounted) return;
      setState(() {
        _quickCategories = cats;
      });
    } catch (e) {
      debugPrint('AdaptiveNavShell _loadQuickCategories non-fatal: $e');
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      if (!_isScrollingNotifier.value) {
        _isScrollingNotifier.value = true;
      }
      _scrollEndTimer?.cancel();
      _scrollEndTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted && _isScrollingNotifier.value) {
          _isScrollingNotifier.value = false;
        }
      });
    } else if (notification is ScrollEndNotification) {
      _scrollEndTimer?.cancel();
      _scrollEndTimer = Timer(const Duration(milliseconds: 180), () {
        if (mounted && _isScrollingNotifier.value) {
          _isScrollingNotifier.value = false;
        }
      });
    }
    return false;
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
      nav.popUntil((Route<dynamic> route) => route.isFirst);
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

  void _saveDockNormalizedY(
    Orientation orientation,
    DockSide side,
    double normalizedY,
  ) {
    final DockSettings current = DockSettings.fromSettings(appStateSettings);
    final Map<String, double> nextMap =
        current.withNormalizedY(orientation, side, normalizedY);
    updateSettings(
      DockSettingKeys.offsetYMap,
      nextMap,
      updateGlobalState: false,
    );
    tabletDockSettingsRevision.value++;
  }

  List<BubbleItemData> _buildAddPrimaryItems(BuildContext context, bool isVi) {
    final ProTokens? pro = context.maybePro;
    final Color expenseColor =
        pro?.expense ?? Theme.of(context).colorScheme.error;
    final Color incomeColor =
        pro?.income ?? const Color(0xFF1A7F37);
    final Color transferColor =
        pro?.info ?? Theme.of(context).colorScheme.primary;

    BuildContext? navCtx() {
      final BuildContext? c = navigatorKey.currentContext;
      return (c != null && c.mounted) ? c : null;
    }

    return <BubbleItemData>[
      BubbleItemData(
        id: 'add_expense',
        label: 'expense'.tr(),
        icon: pro != null ? LucideIcons.trendingDown : Icons.trending_down_rounded,
        accentColor: expenseColor,
        onTap: () {
          final BuildContext? ctx = navCtx();
          if (ctx == null) return;
          showCategoryFirstPickerAndForm(ctx, isIncome: false);
        },
      ),
      BubbleItemData(
        id: 'add_income',
        label: 'income'.tr(),
        icon: pro != null ? LucideIcons.trendingUp : Icons.trending_up_rounded,
        accentColor: incomeColor,
        onTap: () {
          final BuildContext? ctx = navCtx();
          if (ctx == null) return;
          showCategoryFirstPickerAndForm(ctx, isIncome: true);
        },
      ),
      BubbleItemData(
        id: 'add_transfer',
        label: 'transfer'.tr(),
        icon: pro != null ? LucideIcons.arrowLeftRight : Icons.swap_horiz_rounded,
        accentColor: transferColor,
        onTap: () {
          final BuildContext? ctx = navCtx();
          if (ctx == null) return;
          openQuickTransferSheet(ctx);
        },
      ),
      BubbleItemData(
        id: 'add_scan',
        label: isVi ? 'Quét HĐ' : 'Scan',
        icon: pro != null ? LucideIcons.camera : Icons.camera_alt_rounded,
        onTap: () {
          final BuildContext? ctx = navCtx();
          if (ctx == null) return;
          runQuickReceiptScan(
            ctx,
            onScanCompleted: () => showPendingReviewPopup(ctx),
          );
        },
      ),
      BubbleItemData(
        id: 'add_voice',
        label: isVi ? 'Giọng nói' : 'Voice',
        icon: pro != null ? LucideIcons.mic : Icons.mic_rounded,
        accentColor: const Color(0xFFDC2626),
        dismissOnTap: false,
        isActive: _voiceController.isActive,
        morphToStopSquare: _voiceController.isRecording,
        activeBgColor: _voiceController.isRecording
            ? VoiceRecordingBlock.swiftMemoRed
            : (_voiceController.isProcessing
                ? VoiceRecordingBlock.swiftMemoRed.withOpacity(0.88)
                : Theme.of(context).colorScheme.primary),
        activeFgColor: Colors.white,
        activeGlyph: _voiceController.isRecording
            ? const Icon(
                Icons.stop_rounded,
                size: 28,
                color: Colors.white,
              )
            : const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
        activeInlinePanelBuilder: (BuildContext ctx, double maxW, bool _) {
          return TabletInlineVoicePill(
            controller: _voiceController,
            skin: DockSkin.of(ctx),
            maxWidth: maxW,
            isVi: isVi,
          );
        },
        onTap: () {
          if (_voiceController.isRecording) {
            _voiceController.requestStopAndProcess(
              getParentContext: navCtx,
              dismissMenu: () => _dismissMenuRevision.value++,
              onScanCompleted: () {
                final BuildContext? ctx = navCtx();
                if (ctx != null) showPendingReviewPopup(ctx);
              },
              isVi: isVi,
            );
            return;
          }
          unawaited(_voiceController.startRecording(isVi: isVi));
        },
        onHoldStart: () {
          unawaited(_voiceController.startRecording(isVi: isVi));
        },
        onHoldEnd: () {
          _voiceController.requestStopAndProcess(
            getParentContext: navCtx,
            dismissMenu: () => _dismissMenuRevision.value++,
            onScanCompleted: () {
              final BuildContext? ctx = navCtx();
              if (ctx != null) showPendingReviewPopup(ctx);
            },
            isVi: isVi,
          );
        },
        onHoldCancel: () {
          _voiceController.cancelIfActive();
        },
      ),
    ];
  }

  List<BubbleItemData> _buildQuickCategoryItems() {
    if (_quickCategories.isEmpty) return const <BubbleItemData>[];
    return _quickCategories.map((TransactionCategory cat) {
      return BubbleItemData(
        id: 'cat_${cat.categoryPk}',
        label: cat.name,
        icon: cat.income ? Icons.south_west_rounded : Icons.label_outline_rounded,
        isSecondary: true,
        onTap: () {
          final BuildContext? ctx = navigatorKey.currentContext;
          if (ctx == null || !ctx.mounted) return;
          showCategoryFirstTransactionForm(
            ctx,
            initialCategory: cat,
            initialIsIncome: cat.income,
          );
        },
      );
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    // Subscribe to locale changes so labels/tooltips update immediately.
    EasyLocalization.of(context)?.locale;

    final bool isTablet = context.isTabletWindow;
    _isTablet = isTablet;

    // Phone (< 600dp): zero wrapper padding, zero overlay — 100% untouched.
    if (!isTablet) {
      return widget.child;
    }

    final MediaQueryData mq = MediaQuery.of(context);
    final AppInsets insets = resolveAppInsets(
      padding: mq.padding,
      viewPadding: mq.viewPadding,
      viewInsets: mq.viewInsets,
      systemGestureInsets: mq.systemGestureInsets,
      native: _nativeInsets ?? AppInsetsBridge.cached,
    );

    // E5: Upgrade tablet subtree MediaQuery padding/viewPadding with native
    // taskbar/cutout insets so EVERY sheet, Review Panel, and list clears it.
    final MediaQueryData upgradedMq = mq.copyWith(
      padding: EdgeInsets.fromLTRB(
        math.max(mq.padding.left, insets.left),
        math.max(mq.padding.top, insets.top),
        math.max(mq.padding.right, insets.right),
        math.max(mq.padding.bottom, insets.bottom),
      ),
      viewPadding: EdgeInsets.fromLTRB(
        math.max(mq.viewPadding.left, insets.left),
        math.max(mq.viewPadding.top, insets.top),
        math.max(mq.viewPadding.right, insets.right),
        math.max(mq.viewPadding.bottom, insets.bottom),
      ),
    );

    final bool isVi = isVietnameseLocale(context);
    final String navGroupLabel = isVi ? 'Điều hướng chính' : 'Main navigation';
    final String addGroupLabel = isVi ? 'Nhập giao dịch nhanh' : 'Quick add';
    final String navTooltip = isVi ? 'Menu điều hướng' : 'Navigation menu';
    final String addTooltip = 'add-transaction'.tr();

    // E4 & E9: ZERO blank gutter around widget.child. Content + scrims span 100%.
    return MediaQuery(
      data: upgradedMq,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: widget.child,
          ),

          AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[
              DemoModeManager.activeNotifier,
              hasOnboardedNotifier,
            ]),
            builder: (BuildContext context, _) {
              final bool showTabletNav = isTablet &&
                  (appStateSettings['hasOnboarded'] == true ||
                      hasOnboardedNotifier.value ||
                      DemoModeManager.activeNotifier.value);
              if (!showTabletNav) {
                return const SizedBox.shrink();
              }
              return ValueListenableBuilder<int>(
                valueListenable: tabletDockSettingsRevision,
                builder: (BuildContext context, _, __) {
                final DockSettings dockSettings =
                    DockSettings.fromSettings(appStateSettings);

                return ValueListenableBuilder<int>(
                  valueListenable: tabletNavPrefsRevision,
                  builder: (BuildContext context, _, __) {
                    final NavPrefs prefs = NavPrefs.fromSettings();
                    final List<String> pinnedIds = prefs.pinnedTabIds;
                    final List<String> slotIds = prefs.barSlotIds;

                    final List<TabletNavItem> items = slotIds.map((String id) {
                      final NavBarIconData data =
                          navBarIconsData[id] ?? navBarIconsData['more']!;
                      return TabletNavItem.fromNavKey(
                        id,
                        label: (data.labelShort ?? data.label).tr(),
                        tooltip: data.label.tr(),
                      );
                    }).toList(growable: false);
                    if (items.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    return ValueListenableBuilder<int>(
                      valueListenable: tabletNavCurrentPageNotifier,
                      builder: (BuildContext context, int currentPage, _) {
                        return ValueListenableBuilder<String?>(
                          valueListenable: tabletNavRouteObserver.topRouteName,
                          builder: (BuildContext context, String? topRoute, _) {
                            final String selectedId = destinationForRoute(
                              stackedIndex: currentPage,
                              routeName: topRoute,
                              pinnedTabIds: pinnedIds,
                              callerTabId: _lastCallerTabId,
                            );
                            if (topRoute == null) {
                              _lastCallerTabId = selectedId;
                            }

                            final TabletNavItem activeNavItem = items.firstWhere(
                              (TabletNavItem it) => it.id == selectedId,
                              orElse: () => items.last,
                            );
                            final TabletNavSkin navSkin =
                                TabletNavSkin.of(context);
                            final IconData currentIcon =
                                activeNavItem.resolveIcon(navSkin);

                            return ValueListenableBuilder<bool>(
                              valueListenable:
                                  tabletNavRouteObserver.hasPopupOpen,
                              builder:
                                  (BuildContext context, bool popupOpen, _) {
                                return ValueListenableBuilder<int>(
                                  valueListenable: tabletDockSuppressionCount,
                                  builder: (BuildContext context, int supCount,
                                      _) {
                                    final bool suppressed =
                                        lockAppWaitForRestart == true ||
                                            popupOpen ||
                                            supCount > 0;
                                    return AnimatedBuilder(
                                      animation: _voiceController,
                                      builder: (BuildContext ctx, _) {
                                        return TabletDock(
                                          settings: dockSettings,
                                          insets: insets.toEdgeInsets(),
                                          navItems: items,
                                          selectedNavId: selectedId,
                                          currentNavIcon: currentIcon,
                                          onSelectNav: (String id) =>
                                              _onSelectDestination(
                                                  id, pinnedIds),
                                          addPrimaryItems:
                                              _buildAddPrimaryItems(ctx, isVi),
                                          addSecondaryItems:
                                              _buildQuickCategoryItems(),
                                          addBottomStripBuilder:
                                              _quickCategories.isEmpty
                                                  ? null
                                                  : (VoidCallback dismiss) =>
                                                      TabletCurvedCategoryStrip(
                                                        categories:
                                                            _quickCategories,
                                                        isDark: Theme.of(ctx)
                                                                .brightness ==
                                                            Brightness.dark,
                                                        onSelect:
                                                            (TransactionCategory
                                                                cat) {
                                                          HapticService.instance
                                                              .play(
                                                                  Haptic.select);
                                                          dismiss();
                                                          final BuildContext?
                                                              nCtx =
                                                              navigatorKey
                                                                  .currentContext;
                                                          if (nCtx == null ||
                                                              !nCtx.mounted) {
                                                            return;
                                                          }
                                                          showCategoryFirstTransactionForm(
                                                            nCtx,
                                                            initialCategory:
                                                                cat,
                                                            initialIsIncome:
                                                                cat.income,
                                                          );
                                                        },
                                                      ),
                                          navTooltip: navTooltip,
                                          addTooltip: addTooltip,
                                          navGroupLabel: navGroupLabel,
                                          addGroupLabel: addGroupLabel,
                                          positionLabelBuilder:
                                              (int index, int total) => isVi
                                                  ? '$index trên $total'
                                                  : '$index of $total',
                                          onSaveNormalizedY:
                                              _saveDockNormalizedY,
                                          isScrollingNotifier:
                                              _isScrollingNotifier,
                                          isSuppressed: suppressed,
                                          blockDismiss:
                                              _voiceController.isProcessing,
                                          dismissMenuRevision:
                                              _dismissMenuRevision,
                                          onAddMenuDismissed: () =>
                                              _voiceController.cancelIfActive(),
                                          isVi: isVi,
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            );
            },
          ),
        ],
      ),
    );
  }
}

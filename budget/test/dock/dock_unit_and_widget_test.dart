// Comprehensive unit, widget, contrast, accessibility & adversarial tests
// for Tablet Dock (E1-E9), Review Queue Panel, Settings migration & gating.
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/app_insets.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/tablet_review_panel.dart';
import 'package:budget/widgets/adaptive_nav/dock/bubble_menu.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_avoidance.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_layout.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_orb.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:budget/widgets/adaptive_nav/dock/tablet_dock.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../v2/test_localization_helper.dart';

double _contrastRatio(Color a, Color b) {
  final double l1 = math.max(a.computeLuminance(), b.computeLuminance());
  final double l2 = math.min(a.computeLuminance(), b.computeLuminance());
  return (l1 + 0.05) / (l2 + 0.05);
}

InboxCardItem _fakePending(int i, {String direction = 'expense'}) {
  return InboxCardItem(
    primary: PendingTransactionEntry(
      id: 'pending_$i',
      source: 'notification',
      rawAppPkg: 'com.vnpay.bidv',
      merchantOrTitle: 'Merchant $i',
      amountMinor: 50000 + i * 10000,
      direction: direction,
      suggestedWalletId: 'Main Wallet',
      suggestedCategoryId: 'Dining',
      sanitizedSnippet: 'Payment $i at store',
      confidence: 0.92,
      dedupeHash: 'dedupe_$i',
      occurredAt: DateTime(2026, 12, 22, 10, i % 60),
      createdAt: DateTime(2026, 12, 22, 10, i % 60),
      status: 'pending',
    ),
  );
}

ThemeData _themeFor(ProTokens? pro, Brightness brightness) {
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: pro?.accent ?? const Color(0xFF0075DE),
      brightness: brightness,
    ),
    extensions: <ThemeExtension<dynamic>>[if (pro != null) pro],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    appStateSettings['hasOnboarded'] = true;
    appStateSettings['tabletDockSide'] = 'right';
    appStateSettings['tabletDockMode'] = 'bubble';
    appStateSettings['tabletDockAutoDim'] = true;
    appStateSettings['tabletDockListMode'] = false;
    appStateSettings['tabletDockOffsetYMap'] = <String, double>{};
  });

  group('layoutArc & layoutSecondaryBubbles pure geometry', () {
    const List<Size> viewports = <Size>[
      Size(600, 960), // split tablet
      Size(800, 1280), // portrait tablet
      Size(1280, 800), // landscape tablet
      Size(1512, 960), // large landscape tablet
    ];

    for (final Size vp in viewports) {
      for (final DockSide side in DockSide.values) {
        for (final int count in <int>[1, 3, 5, 6, 8]) {
          test(
              'clamps inside safe bounds & no overlap (${vp.width}x${vp.height}, $side, $count items)',
              () {
            const EdgeInsets safe = EdgeInsets.only(top: 28, bottom: 56);
            final Rect bounds = Rect.fromLTWH(0, 0, vp.width, vp.height);
            final List<double> anchorYs = <double>[
              safe.top + 40, // near top edge
              vp.height * 0.55, // middle
              vp.height - safe.bottom - 40, // near bottom edge / taskbar
            ];

            for (final double ay in anchorYs) {
              final double ax = side == DockSide.right
                  ? vp.width - DockTokens.edgeMargin - DockTokens.orbDiameter / 2
                  : DockTokens.edgeMargin + DockTokens.orbDiameter / 2;
              final List<BubblePlacement> placements = layoutArc(
                anchor: Offset(ax, ay),
                side: side,
                itemCount: count,
                bounds: bounds,
                safeInsets: safe,
              );

              expect(placements.length, count);
              for (int i = 0; i < placements.length; i++) {
                final BubblePlacement p = placements[i];
                expect(p.bubbleRect.left, greaterThanOrEqualTo(safe.left - 0.5));
                expect(p.bubbleRect.right,
                    lessThanOrEqualTo(vp.width - safe.right + 0.5));
                expect(p.bubbleRect.top, greaterThanOrEqualTo(safe.top - 0.5));
                expect(p.bubbleRect.bottom,
                    lessThanOrEqualTo(vp.height - safe.bottom + 0.5));
                expect(p.labelOnLeft, side == DockSide.right);
                expect(p.labelMaxWidth, greaterThanOrEqualTo(48.0));

                for (int j = i + 1; j < placements.length; j++) {
                  final double dist = (p.center - placements[j].center).distance;
                  expect(
                    dist,
                    greaterThanOrEqualTo(DockTokens.bubbleDiameter - 1.0),
                    reason:
                        'bubbles $i and $j overlapped at anchor ($ax,$ay) on $vp',
                  );
                }
              }
            }
          });
        }
      }
    }

    test('falls back to vertical column on narrow height', () {
      const Rect tight = Rect.fromLTWH(0, 0, 620, 420);
      final List<BubblePlacement> res = layoutArc(
        anchor: const Offset(576, 210),
        side: DockSide.right,
        itemCount: 8,
        bounds: tight,
      );
      expect(res.length, 8);
      expect(res.first.isVerticalFallback, isTrue);
      for (final BubblePlacement p in res) {
        expect(p.bubbleRect.top, greaterThanOrEqualTo(-0.5));
        expect(p.bubbleRect.bottom, lessThanOrEqualTo(420.5));
      }
    });

    test('secondary quick categories stay inside bounds', () {
      const Rect bounds = Rect.fromLTWH(0, 0, 1280, 800);
      const EdgeInsets safe = EdgeInsets.only(top: 24, bottom: 56);
      final List<BubblePlacement> primary = layoutArc(
        anchor: const Offset(1236, 480),
        side: DockSide.right,
        itemCount: 5,
        bounds: bounds,
        safeInsets: safe,
      );
      final List<BubblePlacement> secondary = layoutSecondaryBubbles(
        primaryPlacements: primary,
        side: DockSide.right,
        count: 4,
        bounds: bounds,
        safeInsets: safe,
      );
      expect(secondary.length, 4);
      for (final BubblePlacement p in secondary) {
        expect(p.bubbleRect.left, greaterThanOrEqualTo(safe.left - 0.5));
        expect(p.bubbleRect.right,
            lessThanOrEqualTo(bounds.right - safe.right + 0.5));
        expect(p.bubbleRect.top, greaterThanOrEqualTo(safe.top - 0.5));
        expect(p.bubbleRect.bottom,
            lessThanOrEqualTo(bounds.bottom - safe.bottom + 0.5));
      }
    });
  });

  group('DockSettings migration & DockAvoidance', () {
    test('migrates legacy quickAddSide without overwriting explicit setting', () {
      final Map<String, dynamic> legacy = <String, dynamic>{
        'quickAddSide': 'left',
      };
      expect(DockSettings.migrateLegacySide(legacy), isTrue);
      expect(legacy[DockSettingKeys.side], 'left');
      // Legacy key kept untouched for phone safety.
      expect(legacy['quickAddSide'], 'left');

      final Map<String, dynamic> explicit = <String, dynamic>{
        'quickAddSide': 'left',
        DockSettingKeys.side: 'right',
      };
      expect(DockSettings.migrateLegacySide(explicit), isFalse);
      expect(explicit[DockSettingKeys.side], 'right');
    });

    test('persists Y independently per orientation × side', () {
      const DockSettings s = DockSettings();
      final Map<String, double> m1 =
          s.withNormalizedY(Orientation.landscape, DockSide.right, 0.25);
      final DockSettings s2 = s.copyWith(offsetYMap: m1);
      final Map<String, double> m2 =
          s2.withNormalizedY(Orientation.portrait, DockSide.left, 0.80);
      final DockSettings s3 = s2.copyWith(offsetYMap: m2);
      expect(s3.resolveNormalizedY(Orientation.landscape, DockSide.right), 0.25);
      expect(s3.resolveNormalizedY(Orientation.portrait, DockSide.left), 0.80);
      expect(
        s3.resolveNormalizedY(Orientation.landscape, DockSide.left),
        DockTokens.defaultNormalizedY,
      );
    });

    test('AppInsets includes Android captionBar (taskbar)', () {
      final AppInsets resolved = resolveAppInsets(
        padding: EdgeInsets.zero,
        viewPadding: EdgeInsets.zero,
        viewInsets: EdgeInsets.zero,
        native: const NativeWindowInsetsSnapshot(captionBottom: 72),
      );
      expect(resolved.bottom, 72);
    });

    test('resolveDockTopY shifts Dock away from registered obstacle', () {
      final double y = resolveDockTopY(
        desiredTopY: 100,
        clusterHeight: 124,
        dockLeft: 1208,
        dockWidth: 56,
        minY: 24,
        maxY: 640,
        obstacles: const <Rect>[Rect.fromLTWH(1180, 90, 90, 60)],
      );
      expect(y, greaterThanOrEqualTo(150));
      expect(y, lessThanOrEqualTo(640));
    });
  });

  group('DockSkin contrast & E2 verification', () {
    final List<({String name, ProTokens? pro, Brightness brightness})> skins =
        <({String name, ProTokens? pro, Brightness brightness})>[
      (name: 'classic_light', pro: null, brightness: Brightness.light),
      (name: 'classic_dark', pro: null, brightness: Brightness.dark),
      (name: 'okx_light', pro: ProTokens.okxLight, brightness: Brightness.light),
      (name: 'okx_dark', pro: ProTokens.okxDark, brightness: Brightness.dark),
      (
        name: 'pocket_light',
        pro: ProTokens.pocketLight,
        brightness: Brightness.light
      ),
      (
        name: 'pocket_dark',
        pro: ProTokens.pocketDark,
        brightness: Brightness.dark
      ),
    ];

    for (final s in skins) {
      testWidgets('${s.name}: WCAG contrast >= 4.5:1 text & >= 3:1 icons',
          (tester) async {
        late DockSkin skin;
        await tester.pumpWidget(
          MaterialApp(
            theme: _themeFor(s.pro, s.brightness),
            home: Builder(
              builder: (context) {
                skin = DockSkin.of(context, allowBlur: false);
                return const SizedBox();
              },
            ),
          ),
        );

        expect(
          _contrastRatio(skin.addOrbBg, skin.addOrbFg),
          greaterThanOrEqualTo(4.5),
          reason: '${s.name} addOrb contrast failed (E2)',
        );
        expect(
          _contrastRatio(skin.navOrbBg, skin.navOrbFg),
          greaterThanOrEqualTo(3.0),
          reason: '${s.name} navOrb contrast failed',
        );
        expect(
          _contrastRatio(skin.chipBg, skin.chipFg),
          greaterThanOrEqualTo(4.5),
          reason: '${s.name} chip text contrast failed',
        );
        expect(
          _contrastRatio(skin.bubbleSelectedBg, skin.bubbleSelectedFg),
          greaterThanOrEqualTo(4.5),
          reason: '${s.name} selected bubble contrast failed',
        );
      });
    }

    test('E2: Pocket Light Spend circle uses white arrow on dark fill', () {
      expect(
        DockSkin.contrastFgFor(ProTokens.pocketLight.brandLime),
        const Color(0xFFFFFFFF),
      );
      expect(
        DockSkin.contrastFgFor(ProTokens.okxDark.brandLime),
        const Color(0xFF0A0B0D),
      );
    });
  });

  group('SettingsRegistry phone vs tablet gating', () {
    test('Dock settings hidden on compact/phone, visible on tablet', () {
      const SettingVisibilityContext phoneCtx = SettingVisibilityContext(
        isPro: true,
        isWeb: false,
        isIOS: false,
        isAndroid: true,
        isFullScreen: false,
      );
      const SettingVisibilityContext tabletCtx = SettingVisibilityContext(
        isPro: true,
        isWeb: false,
        isIOS: false,
        isAndroid: true,
        isFullScreen: true,
      );

      final List<SettingDescriptor> dockDescs = SettingsRegistry.all
          .where((SettingDescriptor d) => d.id.startsWith('appearance.tablet_dock_'))
          .toList();
      expect(dockDescs.length, 5);
      for (final SettingDescriptor d in dockDescs) {
        expect(d.isVisible(phoneCtx), isFalse, reason: '${d.id} leaked to phone');
        expect(d.isVisible(tabletCtx), isTrue, reason: '${d.id} hidden on tablet');
      }
    });
  });

  group('TabletDock interaction & accessibility', () {
    final List<TabletNavItem> navItems = const <TabletNavItem>[
      TabletNavItem(
        id: 'home',
        label: 'Home',
        tooltip: 'Home',
        fallbackIcon: Icons.home_rounded,
      ),
      TabletNavItem(
        id: 'transactions',
        label: 'Transactions',
        tooltip: 'Transactions',
        fallbackIcon: Icons.payments_rounded,
      ),
      TabletNavItem(
        id: 'more',
        label: 'More',
        tooltip: 'More',
        fallbackIcon: Icons.more_horiz_rounded,
      ),
    ];

    testWidgets('NavOrb & AddOrb mutually exclusive, Esc closes, zero yellow underline',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: _themeFor(ProTokens.pocketLight, Brightness.light),
          home: ProExperienceScope(
            haptics: HapticService(),
            motion: const MotionSettings(enabled: false),
            child: TabletDock(
              settings: const DockSettings(side: DockSide.right, mode: DockMode.bubble),
              insets: const EdgeInsets.only(top: 24, bottom: 48),
              navItems: navItems,
              selectedNavId: 'home',
              currentNavIcon: Icons.home_rounded,
              onSelectNav: (_) {},
              addPrimaryItems: <BubbleItemData>[
                BubbleItemData(
                  id: 'exp',
                  label: 'Expense',
                  icon: Icons.trending_down_rounded,
                  onTap: () {},
                ),
                BubbleItemData(
                  id: 'inc',
                  label: 'Income',
                  icon: Icons.trending_up_rounded,
                  onTap: () {},
                ),
              ],
              addSecondaryItems: <BubbleItemData>[
                BubbleItemData(
                  id: 'dining',
                  label: 'Dining',
                  icon: Icons.restaurant_rounded,
                  isSecondary: true,
                  onTap: () {},
                ),
              ],
              navTooltip: 'Nav',
              addTooltip: 'Add',
              navGroupLabel: 'Main nav',
              addGroupLabel: 'Quick add',
              positionLabelBuilder: (i, t) => '$i/$t',
              onSaveNormalizedY: (_, __, ___) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DockOrb), findsNWidgets(2));
      expect(find.byType(BubbleMenu), findsNothing);

      // Open Nav menu
      await tester.tap(find.byKey(const ValueKey<String>('dock_nav_orb')));
      await tester.pumpAndSettle();
      expect(find.text('Transactions'), findsOneWidget);

      // E1 check: zero yellow double underline decoration
      final Text txLabel = tester.widget<Text>(find.text('Transactions'));
      expect(txLabel.style?.decoration, isNot(TextDecoration.underline));

      // Opening Add automatically closes Nav
      await tester.tap(find.byKey(const ValueKey<String>('dock_add_orb')));
      await tester.pumpAndSettle();
      expect(find.text('Transactions'), findsNothing);
      expect(find.text('Expense'), findsOneWidget);
      expect(find.text('Dining'), findsOneWidget);

      // Escape dismisses
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(BubbleMenu), findsNothing);
    });

    testWidgets('listMode renders vertical accessible panel & Rail shows pill without underline',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: _themeFor(ProTokens.okxDark, Brightness.dark),
          home: ProExperienceScope(
            haptics: HapticService(),
            motion: const MotionSettings(enabled: false),
            child: TabletDock(
              settings: const DockSettings(
                side: DockSide.left,
                mode: DockMode.rail,
                listMode: true,
              ),
              insets: const EdgeInsets.only(top: 24, bottom: 48),
              navItems: navItems,
              selectedNavId: 'home',
              currentNavIcon: Icons.home_rounded,
              onSelectNav: (_) {},
              addPrimaryItems: <BubbleItemData>[
                BubbleItemData(
                  id: 'exp',
                  label: 'Expense',
                  icon: Icons.trending_down_rounded,
                  onTap: () {},
                ),
              ],
              navTooltip: 'Nav',
              addTooltip: 'Add',
              navGroupLabel: 'Main nav',
              addGroupLabel: 'Quick add',
              positionLabelBuilder: (i, t) => '$i/$t',
              onSaveNormalizedY: (_, __, ___) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TabletFloatingNavPill), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('dock_add_orb')));
      await tester.pumpAndSettle();
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('Expense'), findsOneWidget);
    });
  });

  group('TabletReviewQueuePanel (E8)', () {
    testWidgets('0 items collapses compactly; 2 & 50 items show 2 cards side-by-side',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 0 items — compact height
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: _themeFor(ProTokens.okxDark, Brightness.dark),
            home: ProExperienceScope(
              haptics: HapticService(),
              motion: const MotionSettings(enabled: false),
              child: const Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: TabletReviewQueuePanel(
                    itemsOverride: <InboxCardItem>[],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Size emptySize =
          tester.getSize(find.byType(TabletReviewQueuePanel));
      expect(emptySize.width, 1280);
      expect(emptySize.height, lessThanOrEqualTo(240));

      // 5 items — max 2 cards side-by-side, approve/dismiss order preserved
      final List<String> dismissed = <String>[];
      final List<InboxCardItem> five =
          List<InboxCardItem>.generate(5, (i) => _fakePending(i));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: _themeFor(ProTokens.okxDark, Brightness.dark),
            home: ProExperienceScope(
              haptics: HapticService(),
              motion: const MotionSettings(enabled: false),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: TabletReviewQueuePanel(
                    itemsOverride: five,
                    viewModeOverride: InboxViewMode.tinderDeck,
                    onDismissOverride: (item) => dismissed.add(item.primary.id),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      final Size fullSize =
          tester.getSize(find.byType(TabletReviewQueuePanel));
      expect(fullSize.width, 1280);
      expect(fullSize.height, closeTo(800 * DockTokens.reviewPanelMaxHeightRatio, 1.0));
      expect(find.text('Merchant 0'), findsOneWidget);
      expect(find.text('Merchant 1'), findsOneWidget);
      expect(find.text('Merchant 2'), findsNothing); // max 2 cards!

      // 50 items — list mode shows 2-column GridView cleanly
      final List<InboxCardItem> fifty =
          List<InboxCardItem>.generate(50, (i) => _fakePending(i));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: _themeFor(ProTokens.pocketLight, Brightness.light),
            home: ProExperienceScope(
              haptics: HapticService(),
              motion: const MotionSettings(enabled: false),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: TabletReviewQueuePanel(
                    itemsOverride: fifty,
                    viewModeOverride: InboxViewMode.compactList,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TabletNavRouteObserver flags popup open so Dock hides',
        (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      final observer = TabletNavRouteObserver();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          navigatorObservers: <NavigatorObserver>[observer],
          home: const Scaffold(body: Text('ROOT')),
        ),
      );
      expect(observer.hasPopupOpen.value, isFalse);

      navKey.currentState!.push<void>(
        DialogRoute<void>(
          context: navKey.currentContext!,
          builder: (_) => const AlertDialog(title: Text('TEST')),
        ),
      );
      await tester.pumpAndSettle();
      expect(observer.hasPopupOpen.value, isTrue);

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(observer.hasPopupOpen.value, isFalse);
    });
  });
}

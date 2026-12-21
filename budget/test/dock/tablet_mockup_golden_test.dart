// Captures visual verification PNGs of the new Tablet Dock + Review Queue Panel
// into docs/qa/tablet_after/ across Classic / OKX / Pocket Glass × Light / Dark.
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/tablet_review_panel.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/tablet_dock.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../v2/test_localization_helper.dart';

ThemeData _theme(ProTokens? pro, Brightness brightness) {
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

InboxCardItem _sampleItem(int i, String title, int amt, String dir) {
  return InboxCardItem(
    primary: PendingTransactionEntry(
      id: 'sample_$i',
      source: 'notification',
      rawAppPkg: 'com.vnpay.bidv',
      merchantOrTitle: title,
      amountMinor: amt,
      direction: dir,
      suggestedWalletId: 'VCB Checking',
      suggestedCategoryId: i.isEven ? 'Dining' : 'Shopping',
      sanitizedSnippet: 'GD tai $title luc 12:30',
      confidence: 0.95,
      dedupeHash: 'sample_hash_$i',
      occurredAt: DateTime(2026, 12, 22, 12, 30 + i),
      createdAt: DateTime(2026, 12, 22, 12, 30 + i),
      status: 'pending',
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  const List<TabletNavItem> navItems = <TabletNavItem>[
    TabletNavItem(
      id: 'home',
      label: 'Trang chủ',
      tooltip: 'Trang chủ',
      fallbackIcon: Icons.home_rounded,
    ),
    TabletNavItem(
      id: 'transactions',
      label: 'Giao dịch',
      tooltip: 'Giao dịch',
      fallbackIcon: Icons.payments_rounded,
    ),
    TabletNavItem(
      id: 'allSpending',
      label: 'Tổng quan',
      tooltip: 'Tổng quan chi tiêu',
      fallbackIcon: Icons.pie_chart_outline_rounded,
    ),
    TabletNavItem(
      id: 'more',
      label: 'Thêm',
      tooltip: 'Thêm',
      fallbackIcon: Icons.more_horiz_rounded,
    ),
  ];

  final List<BubbleItemData> addPrimary = <BubbleItemData>[
    BubbleItemData(
      id: 'exp',
      label: 'Chi tiêu',
      icon: Icons.trending_down_rounded,
      accentColor: const Color(0xFFDC2626),
      onTap: () {},
    ),
    BubbleItemData(
      id: 'inc',
      label: 'Thu nhập',
      icon: Icons.trending_up_rounded,
      accentColor: const Color(0xFF16A34A),
      onTap: () {},
    ),
    BubbleItemData(
      id: 'trf',
      label: 'Chuyển khoản',
      icon: Icons.swap_horiz_rounded,
      accentColor: const Color(0xFF0284C7),
      onTap: () {},
    ),
    BubbleItemData(
      id: 'scan',
      label: 'Quét HĐ',
      icon: Icons.camera_alt_rounded,
      onTap: () {},
    ),
    BubbleItemData(
      id: 'voice',
      label: 'Giọng nói',
      icon: Icons.mic_rounded,
      accentColor: const Color(0xFFDC2626),
      onTap: () {},
    ),
  ];

  final List<BubbleItemData> addSecondary = <BubbleItemData>[
    BubbleItemData(
      id: 'cat1',
      label: 'Ăn uống',
      icon: Icons.restaurant_rounded,
      isSecondary: true,
      onTap: () {},
    ),
    BubbleItemData(
      id: 'cat2',
      label: 'Cho vay',
      icon: Icons.handshake_outlined,
      isSecondary: true,
      onTap: () {},
    ),
    BubbleItemData(
      id: 'cat3',
      label: 'Di chuyển',
      icon: Icons.directions_car_outlined,
      isSecondary: true,
      onTap: () {},
    ),
    BubbleItemData(
      id: 'cat4',
      label: 'Tài chính',
      icon: Icons.account_balance_outlined,
      isSecondary: true,
      onTap: () {},
    ),
  ];

  Widget buildCanvas({
    required ProTokens? pro,
    required Brightness brightness,
    required Widget overlay,
    required String subtitle,
  }) {
    final ThemeData theme = _theme(pro, brightness);
    final Color bg = pro?.bgBase ??
        (brightness == Brightness.dark
            ? const Color(0xFF0E0E12)
            : const Color(0xFFF6F5F4));
    final Color card = pro?.surface ??
        (brightness == Brightness.dark
            ? const Color(0xFF1A1A20)
            : const Color(0xFFFFFFFF));
    final Color border = pro?.borderSubtle ??
        (brightness == Brightness.dark
            ? Colors.white.withOpacity(0.10)
            : Colors.black.withOpacity(0.08));
    final Color fg = pro?.textPrimary ??
        (brightness == Brightness.dark ? Colors.white : Colors.black);

    return ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: ProExperienceScope(
          haptics: HapticService(),
          motion: const MotionSettings(enabled: false),
          child: Scaffold(
            backgroundColor: bg,
            body: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 36, 24, 68),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'EZWallet Tablet',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: fg.withOpacity(0.65),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              flex: 3,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: card,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: border),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 2,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: card,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: border),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                overlay,
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('capture tablet Dock + Review Queue mockups', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1. Pocket Light — AddOrb open (full-window scrim + 5 actions + 4 categories)
    await tester.pumpWidget(
      buildCanvas(
        pro: ProTokens.pocketLight,
        brightness: Brightness.light,
        subtitle: 'Pocket Light · Bubble Dock (Right) · AddOrb Open',
        overlay: TabletDock(
          settings: const DockSettings(side: DockSide.right, mode: DockMode.bubble),
          insets: const EdgeInsets.only(top: 24, bottom: 48),
          navItems: navItems,
          selectedNavId: 'home',
          currentNavIcon: Icons.home_rounded,
          onSelectNav: (_) {},
          addPrimaryItems: addPrimary,
          addSecondaryItems: addSecondary,
          navTooltip: 'Nav',
          addTooltip: 'Add',
          navGroupLabel: 'Main',
          addGroupLabel: 'Add',
          positionLabelBuilder: (i, t) => '$i/$t',
          onSaveNormalizedY: (_, __, ___) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('dock_add_orb')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/qa/tablet_after/pocket_light_add_open.png'),
    );

    // 2. OKX Dark — NavOrb open (full-window scrim)
    await tester.pumpWidget(
      buildCanvas(
        pro: ProTokens.okxDark,
        brightness: Brightness.dark,
        subtitle: 'OKX Dark · Bubble Dock (Right) · NavOrb Open',
        overlay: TabletDock(
          settings: const DockSettings(side: DockSide.right, mode: DockMode.bubble),
          insets: const EdgeInsets.only(top: 24, bottom: 48),
          navItems: navItems,
          selectedNavId: 'home',
          currentNavIcon: Icons.home_rounded,
          onSelectNav: (_) {},
          addPrimaryItems: addPrimary,
          addSecondaryItems: addSecondary,
          navTooltip: 'Nav',
          addTooltip: 'Add',
          navGroupLabel: 'Main',
          addGroupLabel: 'Add',
          positionLabelBuilder: (i, t) => '$i/$t',
          onSaveNormalizedY: (_, __, ___) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('dock_nav_orb')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/qa/tablet_after/okx_dark_nav_open.png'),
    );

    // 3. Classic Light — Rail mode Left (no white gutter, crisp labels!)
    await tester.pumpWidget(
      buildCanvas(
        pro: null,
        brightness: Brightness.light,
        subtitle: 'Classic Light · Rail Mode (Left) · Zero blank gutter',
        overlay: TabletDock(
          key: const ValueKey<String>('mock_rail_left'),
          settings: const DockSettings(side: DockSide.left, mode: DockMode.rail),
          insets: const EdgeInsets.only(top: 24, bottom: 48),
          navItems: navItems,
          selectedNavId: 'transactions',
          currentNavIcon: Icons.payments_rounded,
          onSelectNav: (_) {},
          addPrimaryItems: addPrimary,
          addSecondaryItems: addSecondary,
          navTooltip: 'Nav',
          addTooltip: 'Add',
          navGroupLabel: 'Main',
          addGroupLabel: 'Add',
          positionLabelBuilder: (i, t) => '$i/$t',
          onSaveNormalizedY: (_, __, ___) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/qa/tablet_after/classic_light_rail_left.png'),
    );

    // 4. OKX Dark — Review Queue 2 cards side-by-side (edge-to-edge)
    await tester.pumpWidget(
      buildCanvas(
        pro: ProTokens.okxDark,
        brightness: Brightness.dark,
        subtitle: 'OKX Dark · Edge-to-Edge Review Panel (2 cards)',
        overlay: Align(
          alignment: Alignment.bottomCenter,
          child: TabletReviewQueuePanel(
            itemsOverride: <InboxCardItem>[
              _sampleItem(1, 'Highlands Coffee', 59000, 'expense'),
              _sampleItem(2, 'Shopee Refund', 240000, 'income'),
              _sampleItem(3, 'GrabFood', 112000, 'expense'),
            ],
            viewModeOverride: InboxViewMode.tinderDeck,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/qa/tablet_after/review_panel_2cards.png'),
    );

    // 5. Pocket Light — Review Queue Empty (compact ~224dp)
    await tester.pumpWidget(
      buildCanvas(
        pro: ProTokens.pocketLight,
        brightness: Brightness.light,
        subtitle: 'Pocket Light · Compact Empty Review Panel',
        overlay: const Align(
          alignment: Alignment.bottomCenter,
          child: TabletReviewQueuePanel(
            itemsOverride: <InboxCardItem>[],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/qa/tablet_after/review_panel_empty.png'),
    );
  });
}

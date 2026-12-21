// Phone baseline golden capture — captured BEFORE any Dock changes.
// Proves compact (< 600dp) UI remains pixel-identical (0px diff) across
// Classic / Pro OKX / Pro Pocket Glass × Light / Dark at 1080×2340.
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/features/settings/components/health_ring.dart';
import 'package:budget/features/settings/components/live_preview_card.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/inbox_swipe/tinder_card_swiper.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../v2/test_localization_helper.dart';

ThemeData _buildTheme({
  required ProTokens? pro,
  required Brightness brightness,
}) {
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: pro?.accent ?? const Color(0xFF0075DE),
      brightness: brightness,
    ),
    extensions: <ThemeExtension<dynamic>>[
      if (pro != null) pro,
    ],
  );
}

Widget _phoneFrame({
  required ThemeData theme,
  required ProTokens? pro,
  required Widget body,
  Widget? bottomNav,
}) {
  final Color bg = pro?.bgBase ??
      (theme.brightness == Brightness.dark
          ? const Color(0xFF101014)
          : const Color(0xFFF6F5F4));
  return ProExperienceScope(
    haptics: HapticService(),
    motion: const MotionSettings(enabled: false),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: AdaptiveNavShell(
        child: Scaffold(
          backgroundColor: bg,
          extendBody: true,
          body: body,
          bottomNavigationBar: bottomNav,
        ),
      ),
    ),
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
    appStateSettings['outlinedIcons'] = false;
    appStateSettings['materialYou'] = false;
    appStateSettings['batterySaver'] = false;
    appStateSettings['customNavBarShortcut0'] = 'home';
    appStateSettings['customNavBarShortcut1'] = 'transactions';
    appStateSettings['customNavBarShortcut2'] = 'allSpending';
    appStateSettings['appStyle'] = 'classic';
    appStateSettings['proStyle'] = 'okx';
    appStateSettings['proLightGlass'] = false;
    appStateSettings['font'] = 'Inter';
    navBarIconsData = getNavBarIconsData();
  });

  final cases = <({
    String key,
    ProTokens? pro,
    Brightness brightness,
    ProStyle proStyle,
  })>[
    (
      key: 'classic_light',
      pro: null,
      brightness: Brightness.light,
      proStyle: ProStyle.okx,
    ),
    (
      key: 'classic_dark',
      pro: null,
      brightness: Brightness.dark,
      proStyle: ProStyle.okx,
    ),
    (
      key: 'okx_light',
      pro: ProTokens.okxLight,
      brightness: Brightness.light,
      proStyle: ProStyle.okx,
    ),
    (
      key: 'okx_dark',
      pro: ProTokens.okxDark,
      brightness: Brightness.dark,
      proStyle: ProStyle.okx,
    ),
    (
      key: 'pocket_light',
      pro: ProTokens.pocketLight,
      brightness: Brightness.light,
      proStyle: ProStyle.pocketGlass,
    ),
    (
      key: 'pocket_dark',
      pro: ProTokens.pocketDark,
      brightness: Brightness.dark,
      proStyle: ProStyle.pocketGlass,
    ),
  ];

  for (final c in cases) {
    testWidgets('phone 1080x2340 baseline: shell + bottomNav [${c.key}]',
        (tester) async {
      // Exact 1080x2340 px with phone logical width (~392.7dp < 600dp).
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      appStateSettings['appStyle'] = c.pro != null ? 'pro' : 'classic';
      appStateSettings['proStyle'] = c.proStyle.storageKey;
      final theme = _buildTheme(pro: c.pro, brightness: c.brightness);
      final hubs = SettingHub.values;

      await tester.pumpWidget(
        _phoneFrame(
          theme: theme,
          pro: c.pro,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              children: <Widget>[
                LivePreviewCard(
                  isPro: c.pro != null,
                  proStyle: c.proStyle,
                  isDark: c.brightness == Brightness.dark,
                  lightGlass: false,
                  onSwipeProStyle: (_) {},
                ),
                const SizedBox(height: 12),
                HealthStripCard(
                  subsystems: const <HealthSubsystem>[
                    HealthSubsystem(
                      id: 'auto',
                      label: 'Auto',
                      statusText: 'OK',
                      status: HealthStatus.healthy,
                      icon: Icons.notifications_active_outlined,
                    ),
                    HealthSubsystem(
                      id: 'sync',
                      label: 'Sync',
                      statusText: 'OK',
                      status: HealthStatus.healthy,
                      icon: Icons.cloud_sync_outlined,
                    ),
                  ],
                  onOpenSheet: () {},
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(
                        child: HubTile(
                          icon: hubs[0].icon,
                          title: 'Appearance',
                          liveStatus: c.key,
                          onTap: () {},
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: HubTile(
                          icon: hubs[1].icon,
                          title: 'Automation',
                          liveStatus: 'Ready',
                          onTap: () {},
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ReviewCardActionButtons(
                  onDismiss: () {},
                  onApprove: () {},
                ),
              ],
            ),
          ),
          bottomNav: BottomNavBar(
            currentNavigationStackedIndex: 0,
            onChanged: (_) {},
            onQuickAddPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../../docs/qa/phone_baseline/${c.key}.png'),
      );
    });
  }
}

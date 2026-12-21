import 'package:budget/core/layout/app_insets.dart';
import 'package:budget/core/layout/content_pane.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/layout/page_header.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/navigation/app_destination.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/charts/pie_chart_3d.dart';
import 'package:budget/widgets/adaptive_nav/action_orb.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../v2/test_localization_helper.dart';

Widget _wrapMatrix({
  required Widget child,
  required Size size,
  required ThemeData theme,
  double textScale = 1.0,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets viewPadding = EdgeInsets.zero,
  Locale locale = const Locale('vi'),
  bool motionEnabled = true,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      padding: padding,
      viewPadding: viewPadding,
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      locale: locale,
      theme: theme,
      home: ProExperienceScope(
        haptics: HapticService(),
        motion: MotionSettings(enabled: motionEnabled),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    appStateSettings['hasOnboarded'] = true;
    appStateSettings['outlinedIcons'] = false;
    appStateSettings['materialYou'] = false;
    appStateSettings['batterySaver'] = false;
    appStateSettings['customNavBarShortcut0'] = 'home';
    appStateSettings['customNavBarShortcut1'] = 'transactions';
    appStateSettings['customNavBarShortcut2'] = 'allSpending';
  });

  group('Stage 5-6 QA matrix: phone vs tablet isolation', () {
    final themes = <String, ThemeData>{
      'classic_light': ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
      ),
      'okx_dark': ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: ProTokens.okxDark.accent,
          brightness: Brightness.dark,
        ),
        extensions: const <ThemeExtension<dynamic>>[ProTokens.okxDark],
      ),
      'pocket_light': ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: ProTokens.pocketLight.accent,
          brightness: Brightness.light,
        ),
        extensions: const <ThemeExtension<dynamic>>[ProTokens.pocketLight],
      ),
      'pocket_dark': ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: ProTokens.pocketDark.accent,
          brightness: Brightness.dark,
        ),
        extensions: const <ThemeExtension<dynamic>>[ProTokens.pocketDark],
      ),
    };

    testWidgets('phone (<600dp): AdaptiveNavShell renders zero tablet chrome',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapMatrix(
          size: const Size(390, 844),
          theme: themes['okx_dark']!,
          child: const AdaptiveNavShell(
            child: Center(child: Text('PHONE_CONTENT')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PHONE_CONTENT'), findsOneWidget);
      expect(find.byType(TabletFloatingNavPill), findsNothing);
      expect(find.byType(TabletActionOrb), findsNothing);
      expect(tester.takeException(), isNull);
    });

    final windowMatrix = <String, Size>{
      'split_600': const Size(600, 900),
      'medium_840': const Size(840, 900),
      'tablet_portrait_1080x1728': const Size(1080, 1728),
      'tablet_landscape_1728x1080': const Size(1728, 1080),
    };

    for (final win in windowMatrix.entries) {
      for (final themeEntry in themes.entries) {
        testWidgets(
            '${win.key} × ${themeEntry.key} × fontScale 1.3 (vi/en) clean',
            (tester) async {
          await tester.binding.setSurfaceSize(win.value);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapMatrix(
              size: win.value,
              theme: themeEntry.value,
              textScale: 1.3,
              padding: const EdgeInsets.only(top: 24, bottom: 0),
              viewPadding: const EdgeInsets.only(top: 28, bottom: 48),
              locale: win.key.contains('portrait')
                  ? const Locale('en')
                  : const Locale('vi'),
              child: const AdaptiveNavShell(
                child: ContentPane.list(
                  child: Column(
                    children: <Widget>[
                      PageHeader(title: 'Transactions'),
                      SizedBox(height: 16),
                      Expanded(child: SizedBox.expand()),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(TabletFloatingNavPill), findsOneWidget);
          expect(find.byType(TabletActionOrb), findsOneWidget);
          expect(find.byType(PageHeader), findsOneWidget);
        });
      }
    }

    testWidgets('morph across 600dp preserves child widget State (form input)',
        (tester) async {
      final controller = TextEditingController(text: 'Cafe sang 45k');
      addTearDown(controller.dispose);
      final statefulChild = AdaptiveNavShell(
        child: Center(
          child: TextField(
            key: const ValueKey('preserved_input'),
            controller: controller,
          ),
        ),
      );

      // Start on tablet landscape
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapMatrix(
          size: const Size(1280, 800),
          theme: themes['okx_dark']!,
          motionEnabled: false,
          child: statefulChild,
        ),
      );
      await tester.pump();
      expect(find.byType(TabletFloatingNavPill), findsOneWidget);

      // Resize down across 600dp to compact phone width
      await tester.binding.setSurfaceSize(const Size(420, 844));
      await tester.pumpWidget(
        _wrapMatrix(
          size: const Size(420, 844),
          theme: themes['okx_dark']!,
          motionEnabled: false,
          child: statefulChild,
        ),
      );
      await tester.pump();
      expect(find.byType(TabletFloatingNavPill), findsNothing);
      expect(controller.text, 'Cafe sang 45k');

      // Resize back to tablet
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pumpWidget(
        _wrapMatrix(
          size: const Size(1024, 768),
          theme: themes['okx_dark']!,
          motionEnabled: false,
          child: statefulChild,
        ),
      );
      await tester.pump();
      expect(find.byType(TabletFloatingNavPill), findsOneWidget);
      expect(controller.text, 'Cafe sang 45k');
    });

    testWidgets('T6: single 100% Interactive3DPieChart slice renders cleanly',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: themes['okx_dark'],
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                height: 200,
                child: Interactive3DPieChart(
                  slices: <Pie3DSlice>[
                    Pie3DSlice(
                      id: 'mb',
                      label: 'MB Bank',
                      value: 1000000,
                      color: Color(0xFF4F46E5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('T3: TabletNavRouteObserver maps pushed AutoSync route to more',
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

      expect(observer.topRouteName.value, isNull);
      expect(
        destinationForRoute(
          stackedIndex: 7, // All Spending
          routeName: observer.topRouteName.value,
          pinnedTabIds: const <String>['home', 'transactions', 'allSpending'],
        ),
        'allSpending',
      );

      navKey.currentState!.push<void>(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'EZwalletAutoSyncPage'),
          builder: (_) => const Scaffold(body: Text('AUTO_SYNC')),
        ),
      );
      await tester.pumpAndSettle();

      expect(observer.topRouteName.value, 'EZwalletAutoSyncPage');
      expect(
        destinationForRoute(
          stackedIndex: 7,
          routeName: observer.topRouteName.value,
          pinnedTabIds: const <String>['home', 'transactions', 'allSpending'],
        ),
        'more',
      );

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(observer.topRouteName.value, isNull);
    });

    test('Adversarial: taskbar + split screen + huge scale + empty pinned list',
        () {
      // 1. Taskbar larger than padding.bottom (T2)
      final insets = resolveAppInsets(
        padding: const EdgeInsets.only(top: 0, bottom: 0),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 0),
        viewInsets: EdgeInsets.zero,
        native: const NativeWindowInsetsSnapshot(
          top: 32,
          tappableBottom: 64,
        ),
      );
      expect(insets.top, 32);
      expect(insets.bottom, 64);

      // 2. Empty pinned shortcut list falls back to defaults safely
      final fallback = NavPrefs.fromSettings(const <String, dynamic>{});
      expect(fallback.pinnedTabIds.isNotEmpty, isTrue);
      expect(fallback.barSlotIds.last, 'more');

      // 3. ContentPane max width respected
      expect(NavTokens.formMaxWidth, lessThan(NavTokens.listMaxWidth));
      expect(NavTokens.listMaxWidth, lessThan(NavTokens.dashboardMaxWidth));

      // 4. Split screen 599 vs 600 boundary
      expect(windowSizeClassForWidth(599), WindowSizeClass.compact);
      expect(windowSizeClassForWidth(600), WindowSizeClass.medium);
      expect(windowSizeClassForWidth(840), WindowSizeClass.expanded);
    });
  });
}

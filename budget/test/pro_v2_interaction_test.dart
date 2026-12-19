import 'dart:io';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _LifecycleProbe extends StatefulWidget {
  const _LifecycleProbe({
    required this.onInit,
    required this.onDispose,
    required this.child,
  });

  final VoidCallback onInit;
  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_LifecycleProbe> createState() => _LifecycleProbeState();
}

class _LifecycleProbeState extends State<_LifecycleProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 regression: SpringPressFeedback & Tappable', () {
    testWidgets(
      'SpringPressFeedback never unmounts or remounts child on press/release',
      (WidgetTester tester) async {
        int initCount = 0;
        int disposeCount = 0;
        final Key targetKey = const ValueKey<String>('probe-target');

        await tester.pumpWidget(
          MaterialApp(
            home: ProExperienceScope(
              haptics: HapticService(
                settings: const HapticSettings(enabled: false),
              ),
              motion: const MotionSettings(enabled: true),
              child: Scaffold(
                body: Center(
                  child: SpringPressFeedback(
                    pressedScale: 0.96,
                    child: _LifecycleProbe(
                      onInit: () => initCount++,
                      onDispose: () => disposeCount++,
                      child: SizedBox(
                        key: targetKey,
                        width: 180,
                        height: 60,
                        child: const Text('tx row'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(initCount, 1);
        expect(disposeCount, 0);

        final TestGesture gesture =
            await tester.startGesture(tester.getCenter(find.byKey(targetKey)));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 60));
        expect(initCount, 1, reason: 'PointerDown must not remount child');
        expect(disposeCount, 0, reason: 'PointerDown must not unmount child');

        await gesture.up();
        await tester.pumpAndSettle();
        expect(initCount, 1, reason: 'PointerUp must not remount child');
        expect(disposeCount, 0, reason: 'PointerUp must not unmount child');
      },
    );

    testWidgets(
      'Tappable fires onTap reliably on 5 consecutive taps with spring enabled',
      (WidgetTester tester) async {
        int tapCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: ProExperienceScope(
              haptics: HapticService(
                settings: const HapticSettings(enabled: false),
              ),
              motion: const MotionSettings(enabled: true),
              child: Scaffold(
                body: Center(
                  child: Tappable(
                    onTap: () => tapCount++,
                    borderRadius: 12,
                    color: Colors.transparent,
                    child: const SizedBox(
                      width: 220,
                      height: 64,
                      child: Center(child: Text('Open tx')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        for (int i = 0; i < 5; i++) {
          await tester.tap(find.text('Open tx'));
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.pumpAndSettle();
        expect(tapCount, 5);
      },
    );
  });

  group('Phase 1 & 2 regression: ProPageRoute opaque transition', () {
    testWidgets('ProPageRoute is opaque and wraps child in bgBase ColoredBox',
        (WidgetTester tester) async {
      final ProPageRoute<void> route = ProPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Detail Page')),
      );
      expect(route.opaque, isTrue);

      final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          theme: ThemeData.dark().copyWith(
            extensions: const <ThemeExtension<dynamic>>[ProTokens.dark],
          ),
          home: ProExperienceScope(
            haptics: HapticService(
              settings: const HapticSettings(enabled: false),
            ),
            motion: const MotionSettings(enabled: true),
            child: const Scaffold(body: Text('Home')),
          ),
        ),
      );

      navKey.currentState!.push(route);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final bool hasOpaqueBg = find.byWidgetPredicate(
        (Widget w) => w is ColoredBox && w.color == ProTokens.dark.bgBase,
      ).evaluate().isNotEmpty;
      expect(hasOpaqueBg, isTrue);

      await tester.pumpAndSettle();
      expect(find.text('Detail Page'), findsOneWidget);
    });

    testWidgets(
      'ProPageRoute does not shift page sideways when a modal bottom sheet opens',
      (WidgetTester tester) async {
        final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            theme: ThemeData.dark().copyWith(
              extensions: const <ThemeExtension<dynamic>>[ProTokens.dark],
            ),
            home: ProExperienceScope(
              haptics: HapticService(
                settings: const HapticSettings(enabled: false),
              ),
              motion: const MotionSettings(enabled: true),
              child: const Scaffold(body: Text('Root')),
            ),
          ),
        );

        navKey.currentState!.push(
          ProPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Form Page')),
          ),
        );
        await tester.pumpAndSettle();

        final Offset beforeSheet =
            tester.getTopLeft(find.text('Form Page'));

        showModalBottomSheet<void>(
          context: navKey.currentContext!,
          builder: (_) => const SizedBox(height: 220, child: Text('Sheet')),
        );
        await tester.pumpAndSettle();

        final Offset duringSheet =
            tester.getTopLeft(find.text('Form Page'));
        expect(duringSheet.dx, equals(beforeSheet.dx),
            reason: 'Modal bottom sheet must not shift underlying page left');
        expect(find.text('Sheet'), findsOneWidget);
      },
    );
  });

  group('Phase 3 regression: ProAssets disk existence', () {
    test('All 18 bundled WebP assets exist on disk and are non-empty', () {
      for (final String path in ProAssets.allBundledPaths) {
        final File f = File(path);
        expect(f.existsSync(), isTrue, reason: 'Missing asset: $path');
        expect(f.lengthSync(), greaterThan(500), reason: 'Asset too small: $path');
      }
      expect(const ProAssets(isDark: true).headerDiscs,
          'assets/pro_3d/header_discs_dark.webp');
      expect(const ProAssets(isDark: false).heroNetWorth,
          'assets/pro_3d/hero_networth_light.webp');
    });
  });

  group('Phase 5 regression: Android native haptics intensity payload', () {
    test('HapticService sends exact {type, intensity} including select & strong',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];
      const MethodChannel channel =
          MethodChannel('com.sangditoive.ezwallet/haptics');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'play') {
          sent.add(Map<String, dynamic>.from(call.arguments as Map));
          return true;
        }
        return false;
      });

      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      expect(ProSettingKeys.parseIntensity('strong'), HapticIntensity.strong);
      expect(ProSettingKeys.intensityStorageKey(HapticIntensity.strong), 'strong');

      final HapticService svc = HapticService(
        settings: const HapticSettings(
          enabled: true,
          intensity: HapticIntensity.off,
        ),
        throttle: Duration.zero,
      );
      await svc.play(Haptic.tap);
      expect(sent, isEmpty);

      for (final HapticIntensity level in <HapticIntensity>[
        HapticIntensity.light,
        HapticIntensity.normal,
        HapticIntensity.strong,
      ]) {
        svc.updateSettings(HapticSettings(enabled: true, intensity: level));
        await svc.play(Haptic.select);
        await svc.play(Haptic.press);
      }

      expect(sent, <Map<String, dynamic>>[
        <String, dynamic>{'type': 'select', 'intensity': 'light'},
        <String, dynamic>{'type': 'press', 'intensity': 'light'},
        <String, dynamic>{'type': 'select', 'intensity': 'normal'},
        <String, dynamic>{'type': 'press', 'intensity': 'normal'},
        <String, dynamic>{'type': 'select', 'intensity': 'strong'},
        <String, dynamic>{'type': 'press', 'intensity': 'strong'},
      ]);
    });
  });
}

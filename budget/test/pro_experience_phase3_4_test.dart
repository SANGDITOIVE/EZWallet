import 'dart:io';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_controls.dart';
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 3: HapticService centralization', () {
    test('Zero active direct HapticFeedback calls remain outside lib/core/haptics/',
        () {
      final Directory libDir = Directory('lib');
      expect(libDir.existsSync(), true);
      final List<String> violations = <String>[];

      for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
        if (entity is! File) continue;
        final String path = entity.path.replaceAll('\\', '/');
        if (!path.endsWith('.dart') || path.endsWith('.g.dart')) continue;
        if (path.contains('lib/core/haptics/')) continue;

        final List<String> lines = entity.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final String trimmed = lines[i].trimLeft();
          if (trimmed.startsWith('//')) continue;
          if (lines[i].contains('HapticFeedback.')) {
            violations.add('$path:${i + 1}: $trimmed');
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('HapticService respects enabled, intensity downgrade, and throttle',
        () async {
      final List<String> calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform,
              (MethodCall call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments?.toString() ?? 'null');
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final HapticService svc = HapticService(
        settings: const HapticSettings(enabled: false),
        throttle: const Duration(milliseconds: 50),
      );
      await svc.play(Haptic.tap);
      expect(calls, isEmpty);

      svc.updateSettings(
        const HapticSettings(enabled: true, intensity: HapticIntensity.light),
      );
      await svc.play(Haptic.tap);
      await svc.play(Haptic.press); // throttled within 50ms
      expect(calls, <String>['HapticFeedbackType.selectionClick']);

      await Future<void>.delayed(const Duration(milliseconds: 65));
      await svc.play(Haptic.press);
      expect(calls, <String>[
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.lightImpact',
      ]);

      await Future<void>.delayed(const Duration(milliseconds: 65));
      svc.updateSettings(
        const HapticSettings(enabled: true, intensity: HapticIntensity.normal),
      );
      await svc.play(Haptic.press);
      expect(calls.last, 'HapticFeedbackType.mediumImpact');
    });
  });

  group('Phase 4: Motion primitives & lifecycle safety', () {
    testWidgets('SpringPressFeedback preserves exact child layout size',
        (WidgetTester tester) async {
      final GlobalKey childKey = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ProExperienceScope(
            haptics: HapticService(
              settings: const HapticSettings(enabled: false),
            ),
            motion: const MotionSettings(enabled: true),
            child: Center(
              child: SpringPressFeedback(
                pressedScale: 0.95,
                child: SizedBox(
                  key: childKey,
                  width: 30,
                  height: 24,
                ),
              ),
            ),
          ),
        ),
      );

      final RenderBox box =
          childKey.currentContext!.findRenderObject()! as RenderBox;
      expect(box.size, const Size(30, 24));
    });

    testWidgets('ProTransactionTransition and ProPageRoute dispose cleanly',
        (WidgetTester tester) async {
      final AnimationController ctrl = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(milliseconds: 200),
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ProExperienceScope(
            haptics: HapticService(
              settings: const HapticSettings(enabled: false),
            ),
            motion: const MotionSettings(enabled: true),
            child: Scaffold(
              body: ProTransactionTransition(
                animation: ctrl,
                child: const Text('row'),
              ),
            ),
          ),
        ),
      );
      ctrl.value = 0.5;
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);

      final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          home: ProExperienceScope(
            haptics: HapticService(
              settings: const HapticSettings(enabled: false),
            ),
            motion: const MotionSettings(enabled: true),
            child: const Scaffold(body: Text('home')),
          ),
        ),
      );
      navKey.currentState!.push(
        ProPageRoute<void>(builder: (_) => const Scaffold(body: Text('next'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('next'), findsOneWidget);
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('AnimatedAmountText renders final formatted VND instantly when motion off',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ProExperienceScope(
            haptics: HapticService(
              settings: const HapticSettings(enabled: false),
            ),
            motion: const MotionSettings(enabled: false),
            child: AnimatedAmountText(
              amount: 1250000,
              formatter: (double v) => '${v.round()} ₫',
            ),
          ),
        ),
      );
      expect(find.text('1250000 ₫'), findsOneWidget);
    });
  });
}

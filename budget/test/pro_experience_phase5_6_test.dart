import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_controls.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithStyle({
  required bool isPro,
  required Brightness brightness,
  required Widget child,
  bool motionEnabled = true,
}) {
  final ThemeData theme =
      brightness == Brightness.dark ? getDarkTheme() : getLightTheme();
  return ProExperienceScope(
    motion: MotionSettings(enabled: motionEnabled),
    haptics: HapticService(settings: const HapticSettings(enabled: false)),
    child: MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  late Map<String, dynamic> backup;

  setUp(() {
    backup = Map<String, dynamic>.from(appStateSettings);
    appStateSettings['appStyle'] = 'pro';
    appStateSettings['batterySaver'] = false;
    appStateSettings['disableShadows'] = false;
    appStateSettings['materialYou'] = false;
    appStateSettings['outlinedIcons'] = false;
    appStateSettings['appAnimations'] = 0;
    appStateSettings['accentColor'] = '0xff0075de';
    appStateSettings['font'] = 'Inter';
  });

  tearDown(() {
    appStateSettings
      ..clear()
      ..addAll(backup);
  });

  group('Phase 5: Pro blur & shadow gating', () {
    test('allowProBackdropBlur respects batterySaver and proLightGlass', () {
      appStateSettings['batterySaver'] = false;
      appStateSettings['proLightGlass'] = false;
      expect(allowProBackdropBlur(), isTrue);

      appStateSettings['batterySaver'] = true;
      expect(allowProBackdropBlur(), isFalse);
    });

    testWidgets('boxShadowGeneral returns 2 Pro layers in Light & Dark',
        (tester) async {
      late List<BoxShadow> proLightShadows;
      late List<BoxShadow> proDarkShadows;

      await tester.pumpWidget(_wrapWithStyle(
        isPro: true,
        brightness: Brightness.light,
        child: Builder(builder: (ctx) {
          proLightShadows = boxShadowGeneral(ctx);
          return const SizedBox();
        }),
      ));
      expect(proLightShadows, [ProTokens.light.shadowAmbient, ProTokens.light.shadowKey]);

      await tester.pumpWidget(_wrapWithStyle(
        isPro: true,
        brightness: Brightness.dark,
        child: Builder(builder: (ctx) {
          proDarkShadows = boxShadowGeneral(ctx);
          return const SizedBox();
        }),
      ));
      expect(proDarkShadows, [ProTokens.dark.shadowAmbient, ProTokens.dark.shadowKey]);
    });
  });

  group('Phase 5-6: Core components Pro behavior', () {
    testWidgets('PlatformSwitch renders ProSwitch in Pro mode',
        (tester) async {
      await tester.pumpWidget(_wrapWithStyle(
        isPro: true,
        brightness: Brightness.dark,
        child: PlatformSwitch(value: true, onTap: () {}),
      ));
      expect(find.byType(ProSwitch), findsOneWidget);
    });

    testWidgets('PopupFramework uses transparent background inside ProBlurSheetMarker',
        (tester) async {
      appStateSettings['appStyle'] = 'pro';
      await tester.pumpWidget(_wrapWithStyle(
        isPro: true,
        brightness: Brightness.dark,
        child: ProBlurSheetMarker(
          useBlur: true,
          child: PopupFramework(
            child: const Text('Sheet body'),
          ),
        ),
      ));
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(PopupFramework),
          matching: find.byType(Container),
        ).first,
      );
      expect(container.color, Colors.transparent);
    });

    testWidgets('Button & OutlinedContainer render cleanly in Pro Dark & Light',
        (tester) async {
      appStateSettings['appStyle'] = 'pro';
      for (final b in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(_wrapWithStyle(
          isPro: true,
          brightness: b,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProElevatedSurface(
                isHero: true,
                enableFocalGlow: true,
                padding: const EdgeInsets.all(12),
                child: Button(label: 'Lưu', onTap: () {}),
              ),
              const SizedBox(height: 8),
              const OutlinedContainer(
                filled: true,
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Outlined'),
                ),
              ),
            ],
          ),
        ));
        expect(find.text('Lưu'), findsOneWidget);
        expect(find.text('Outlined'), findsOneWidget);
      }
    });

    testWidgets('NoResults wraps empty state in EmptyStateBreathing in Pro mode',
        (tester) async {
      await tester.pumpWidget(_wrapWithStyle(
        isPro: true,
        brightness: Brightness.dark,
        motionEnabled: false,
        child: const NoResults(message: 'Empty'),
      ));
      expect(find.byType(EmptyStateBreathing), findsOneWidget);
    });
  });
}

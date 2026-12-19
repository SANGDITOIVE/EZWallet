import 'dart:math' as math;

import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _relativeLuminance(Color c) {
  double ch(int v) {
    final double s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch(c.red) + 0.7152 * ch(c.green) + 0.0722 * ch(c.blue);
}

double _contrastRatio(Color a, Color b) {
  final double l1 = _relativeLuminance(a);
  final double l2 = _relativeLuminance(b);
  final double hi = math.max(l1, l2);
  final double lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('ProTokens WCAG AA (>= 4.5:1 for normal text)', () {
    void checkPalette(ProTokens t, String label) {
      final List<MapEntry<String, Color>> surfaces = <MapEntry<String, Color>>[
        MapEntry<String, Color>('bgBase', t.bgBase),
        MapEntry<String, Color>('bgElevated', t.bgElevated),
        MapEntry<String, Color>('surface', t.surface),
        MapEntry<String, Color>('surfaceHigh', t.surfaceHigh),
        MapEntry<String, Color>('surfacePressed', t.surfacePressed),
      ];
      final List<MapEntry<String, Color>> fgTokens = <MapEntry<String, Color>>[
        MapEntry<String, Color>('textPrimary', t.textPrimary),
        MapEntry<String, Color>('textSecondary', t.textSecondary),
        MapEntry<String, Color>('textTertiary', t.textTertiary),
        MapEntry<String, Color>('brandLimeText', t.brandLimeText),
        MapEntry<String, Color>('income', t.income),
        MapEntry<String, Color>('expense', t.expense),
        MapEntry<String, Color>('warning', t.warning),
        MapEntry<String, Color>('info', t.info),
      ];

      for (final fg in fgTokens) {
        for (final bg in surfaces) {
          final double cr = _contrastRatio(fg.value, bg.value);
          expect(
            cr,
            greaterThanOrEqualTo(4.5),
            reason: '$label ${fg.key} on ${bg.key} contrast=$cr (< 4.5)',
          );
        }
      }
      expect(
        _contrastRatio(t.textOnAccent, t.accent),
        greaterThanOrEqualTo(4.5),
        reason: '$label textOnAccent on accent',
      );
      expect(
        _contrastRatio(const Color(0xFF0A0B0D), t.brandLime),
        greaterThanOrEqualTo(4.5),
        reason: '$label black text on brandLime',
      );
      expect(
        _contrastRatio(
          t.brandLimeText,
          Color.alphaBlend(t.brandLimeSoft, t.surface),
        ),
        greaterThanOrEqualTo(4.5),
        reason: '$label brandLimeText on brandLimeSoft badge',
      );
      expect(
        _contrastRatio(t.income, Color.alphaBlend(t.incomeSoft, t.surface)),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(t.expense, Color.alphaBlend(t.expenseSoft, t.surface)),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(t.warning, Color.alphaBlend(t.warningSoft, t.surface)),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(t.info, Color.alphaBlend(t.infoSoft, t.surface)),
        greaterThanOrEqualTo(4.5),
      );
    }

    test('ProTokens.dark passes >= 4.5:1 on all surfaces and soft badges', () {
      checkPalette(ProTokens.dark, 'Dark');
    });

    test('ProTokens.light passes >= 4.5:1 on all surfaces and soft badges', () {
      checkPalette(ProTokens.light, 'Light');
    });

    test('ProTokens.lerp interpolates smoothly between dark and light', () {
      final ProTokens mid = ProTokens.dark.lerp(ProTokens.light, 0.5);
      expect(mid.bgBase, isNot(ProTokens.dark.bgBase));
      expect(mid.bgBase, isNot(ProTokens.light.bgBase));
      expect(mid.categoryPalette.length, ProTokens.dark.categoryPalette.length);
      expect(mid.categoryColor(-3), mid.categoryPalette[3]);
    });
  });

  group('AppStyle, AppBrightness, migration & theme bridge', () {
    late Map<String, dynamic> backupSettings;

    setUp(() {
      backupSettings = Map<String, dynamic>.from(appStateSettings);
      appStateSettings
        ..clear()
        ..addAll(<String, dynamic>{
          'theme': 'system',
          'appBackgroundTheme': 'aurora',
          'accentColor': '0xFF0075DE',
          'forceFullDarkBackground': false,
          'batterySaver': false,
          'materialYou': false,
        });
    });

    tearDown(() {
      appStateSettings
        ..clear()
        ..addAll(backupSettings);
    });

    test('AppStyle and AppBrightness parse safely with classic/system defaults', () {
      expect(AppStyle.parse(null), AppStyle.classic);
      expect(AppStyle.parse('unknown'), AppStyle.classic);
      expect(AppStyle.parse('pro'), AppStyle.pro);

      expect(AppBrightness.parse(null), AppBrightness.system);
      expect(AppBrightness.parse('light'), AppBrightness.light);
      expect(AppBrightness.parse('dark'), AppBrightness.dark);
      expect(AppBrightness.dark.toThemeMode(), ThemeMode.dark);
    });

    test('Migration preserves off default when no legacy haptic flag enabled', () {
      attemptToMigrateProExperienceSettings();
      expect(appStateSettings[ProSettingKeys.appStyle], 'classic');
      expect(appStateSettings[ProSettingKeys.hapticsEnabled], false);
      expect(appStateSettings[ProSettingKeys.hapticIntensity], 'normal');
      expect(appStateSettings[ProSettingKeys.hapticsMigratedV1], true);
    });

    test('Migration enables light haptics when any legacy haptic flag was true', () {
      appStateSettings['numberPadHapticFeedback'] = true;
      attemptToMigrateProExperienceSettings();
      expect(appStateSettings[ProSettingKeys.hapticsEnabled], true);
      expect(appStateSettings[ProSettingKeys.hapticIntensity], 'light');
      expect(appStateSettings[ProSettingKeys.hapticsMigratedV1], true);
    });

    test('Pro ignores Classic background theme for effective ThemeMode & tokens', () {
      // Classic + aurora forces dark
      expect(isProStyleActive(), false);
      expect(getEffectiveThemeMode(), ThemeMode.dark);
      expect(
        getLightTheme().extension<ProTokens>(),
        isNull,
        reason: 'Classic theme must not attach ProTokens',
      );

      // Switch to Pro + light while aurora remains saved in appBackgroundTheme
      appStateSettings[ProSettingKeys.appStyle] = 'pro';
      appStateSettings[ProSettingKeys.appBrightness] = 'light';
      expect(isProStyleActive(), true);
      expect(getEffectiveThemeMode(), ThemeMode.light);
      expect(appStateSettings['appBackgroundTheme'], 'aurora');

      final ThemeData proLight = getLightTheme();
      final ProTokens? proExt = proLight.extension<ProTokens>();
      expect(proExt, isNotNull);
      expect(proExt!.bgBase, ProTokens.light.bgBase);
      expect(proLight.colorScheme.primary, ProTokens.light.accent);
      expect(proLight.colorScheme.onPrimary, ProTokens.light.textOnAccent);

      final ThemeData proDark = getDarkTheme();
      expect(proDark.inputDecorationTheme.filled, true);
      expect(proDark.extension<ProTokens>()!.bgBase, ProTokens.dark.bgBase);
      expect(allowProBackdropBlur(), true);

      appStateSettings['batterySaver'] = true;
      expect(allowProBackdropBlur(), false);
    });
  });

  group('MotionSettings & HapticSettings independence', () {
    testWidgets('MotionSettings respects disableAnimations while HapticSettings does not',
        (WidgetTester tester) async {
      const MotionSettings motion = MotionSettings(enabled: true);
      const HapticSettings haptics =
          HapticSettings(enabled: true, intensity: HapticIntensity.light);

      late bool canAnimate;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (BuildContext context) {
              canAnimate = motion.shouldAnimate(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(canAnimate, false);
      expect(haptics.isActive, true);
    });
  });
}

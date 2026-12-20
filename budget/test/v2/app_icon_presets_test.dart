import 'dart:io';

import 'package:budget/v2_core/theme/app_icon_presets.dart';
import 'package:budget/v2_core/widgets/splash_config.dart';
import 'package:budget/v2_core/widgets/splash_intro_overlay.dart';
import 'package:budget/v2_core/widgets/splash_painters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SplashConfig baseConfig;

  setUpAll(() async {
    final jsonPath = File('assets/config/splash.config.json');
    baseConfig = SplashConfig.fromJsonString(await jsonPath.readAsString());
  });

  setUp(() {
    SplashIntroOverlay.resetColdStartFlagForTest();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AppIconPresets & themed SplashConfig', () {
    test('defines exactly 4 icons and all preview PNG assets exist', () {
      expect(AppIconPresets.all.length, 4);
      for (final preset in AppIconPresets.all) {
        expect(
          File(preset.assetPath).existsSync(),
          isTrue,
          reason: 'Missing asset: ${preset.assetPath}',
        );
      }
      expect(File('assets/icon/icon.png').existsSync(), isTrue);
      expect(File('assets/icon/icon-small.png').existsSync(), isTrue);
    });

    test('resolveSplashConfig applies each preset without mutating baseConfig', () {
      final originalBg = baseConfig.colors.bgBase;
      for (final preset in AppIconPresets.all) {
        final themed = AppIconService.resolveSplashConfig(baseConfig, preset);
        expect(themed.colors.bgBase, preset.splashColors.bgBase);
        expect(themed.colors.appBg, preset.splashColors.appBg);
        expect(themed.cardLayers.length, baseConfig.cardLayers.length);
        for (var i = 0; i < themed.cardLayers.length; i++) {
          expect(themed.cardLayers[i].color, preset.splashColors.cards[i]);
        }
        final s0 = SplashFrameSnapshot.evaluate(
          config: themed,
          elapsedMs: 0,
          reducedMotion: false,
        );
        expect(s0.backgroundColor, preset.splashColors.bgBase);
        final sEnd = SplashFrameSnapshot.evaluate(
          config: themed,
          elapsedMs: 1483,
          reducedMotion: false,
        );
        expect(sEnd.backgroundColor, preset.splashColors.appBg);
      }
      expect(baseConfig.colors.bgBase, originalBg);
    });

    test('AppIconId.parse falls back safely to classicBlue', () {
      expect(AppIconId.parse(null), AppIconId.classicBlue);
      expect(AppIconId.parse('unknown'), AppIconId.classicBlue);
      expect(AppIconId.parse('obsidian_lime'), AppIconId.obsidianLime);
      expect(AppIconId.parse('frosted_pastel'), AppIconId.frostedPastel);
      expect(AppIconId.parse('midnight_neon'), AppIconId.midnightNeon);
    });

    test('AndroidManifest declares 4 activity-aliases and AppIconManager channel', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:name=".MainActivityAliasDefault"'));
      expect(manifest, contains('android:name=".MainActivityAliasObsidian"'));
      expect(manifest, contains('android:name=".MainActivityAliasPastel"'));
      expect(manifest, contains('android:name=".MainActivityAliasNeon"'));

      final mainActivity = File(
        'android/app/src/main/kotlin/com/sangditoive/ezwallet/MainActivity.kt',
      ).readAsStringSync();
      expect(mainActivity, contains('com.sangditoive.ezwallet/v2_app_icon'));
      expect(mainActivity, contains('AppIconManager'));
    });

    testWidgets('SplashIntroOverlay renders all 4 presets at 400ms in preview mode',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      for (final preset in AppIconPresets.all) {
        final themed = AppIconService.resolveSplashConfig(baseConfig, preset);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Stack(
              fit: StackFit.expand,
              children: [
                SplashIntroOverlay(
                  key: ValueKey('preview_${preset.id.storageKey}'),
                  config: themed,
                  enabledOverride: true,
                  isPreview: true,
                  debugElapsedMsOverride: 400,
                ),
              ],
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Failed for ${preset.id}');
      }
    });

    testWidgets('isPreview bypasses cold-start lock and completes', (tester) async {
      var completed = false;
      final themed = AppIconService.resolveSplashConfig(
        baseConfig,
        AppIconPresets.midnightNeon,
      );

      // First run sets cold-start lock
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            fit: StackFit.expand,
            children: [
              SplashIntroOverlay(
                key: const ValueKey('cold_start'),
                config: themed,
                enabledOverride: true,
                reducedMotionOverride: true,
              ),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Preview still plays and completes even after cold-start lock
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            fit: StackFit.expand,
            children: [
              SplashIntroOverlay(
                key: const ValueKey('preview_after_cold_start'),
                config: themed,
                enabledOverride: true,
                isPreview: true,
                reducedMotionOverride: true,
                onCompleted: () => completed = true,
              ),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(completed, isTrue);
    });
  });
}

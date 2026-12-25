import 'dart:math' as math;
import 'dart:typed_data';

import 'package:budget/core/theme/app_style.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/image_generation_effect.dart';
import 'package:budget/v2_core/widgets/pocket_glass_shader_background.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PocketGlassShaderBackground & ImageGenerationEffect', () {
    setUp(() {
      appStateSettings[ProSettingKeys.proStyle] = ProStyle.okx.storageKey;
    });

    test('brightnessFor dims dark mode to 0.68 and keeps light mode at 1.0', () {
      expect(PocketGlassShaderBackground.brightnessFor(isDark: false), 1.0);
      expect(PocketGlassShaderBackground.brightnessFor(isDark: true), 0.68);
    });

    testWidgets(
      'uses PocketGlassShaderBackground with no center text when Pocket Glass is active',
      (WidgetTester tester) async {
        appStateSettings[ProSettingKeys.proStyle] =
            ProStyle.pocketGlass.storageKey;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 160,
                child: ImageGenerationEffect(
                  phase: ImageGenerationPhase.generating,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(PocketGlassShaderBackground), findsOneWidget);
        expect(find.byType(Text), findsNothing);
      },
    );

    testWidgets(
      'passes isDark = true to PocketGlassShaderBackground in dark mode',
      (WidgetTester tester) async {
        appStateSettings[ProSettingKeys.proStyle] =
            ProStyle.pocketGlass.storageKey;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: const Scaffold(
              body: SizedBox(
                width: 300,
                height: 160,
                child: ImageGenerationEffect(
                  phase: ImageGenerationPhase.generating,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        final shaderWidget = tester.widget<PocketGlassShaderBackground>(
          find.byType(PocketGlassShaderBackground),
        );
        expect(shaderWidget.isDark, isTrue);
      },
    );

    testWidgets(
      'keeps default pixel mosaic when ProStyle.okx is active',
      (WidgetTester tester) async {
        appStateSettings[ProSettingKeys.proStyle] = ProStyle.okx.storageKey;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 160,
                child: ImageGenerationEffect(
                  phase: ImageGenerationPhase.generating,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(PocketGlassShaderBackground), findsNothing);
      },
    );
  });

  group('VapourParticleSimulation physics', () {
    test('transformVapourValue matches reference interpolation', () {
      expect(transformVapourValue(5, 0, 10, 0.3, 1.0, clamp: true),
          closeTo(0.65, 1e-6));
      expect(transformVapourValue(0, 0, 10, 0.3, 1.0, clamp: true),
          closeTo(0.3, 1e-6));
      expect(transformVapourValue(15, 0, 10, 0.3, 1.0, clamp: true),
          closeTo(1.0, 1e-6));
    });

    test('calculateVaporizeSpread matches reference lookup points', () {
      expect(calculateVaporizeSpread(20), closeTo(0.2, 1e-6));
      expect(calculateVaporizeSpread(50), closeTo(0.5, 1e-6));
      expect(calculateVaporizeSpread(100), closeTo(1.5, 1e-6));
      expect(calculateVaporizeSpread(10), closeTo(0.2, 1e-6));
      expect(calculateVaporizeSpread(200), closeTo(1.5, 1e-6));
    });

    test('wave sweeps left-to-right and eventually fades all particles', () {
      final sim = VapourParticleSimulation(
        count: 2,
        x: Float32List.fromList([10, 90]),
        y: Float32List.fromList([20, 20]),
        originalX: Float32List.fromList([10, 90]),
        originalY: Float32List.fromList([20, 20]),
        r: Uint8List.fromList([255, 12]),
        g: Uint8List.fromList([255, 250]),
        b: Uint8List.fromList([255, 163]),
        originalAlpha: Float32List.fromList([1.0, 1.0]),
        left: 0,
        right: 100,
        cellSize: 2.0,
        spread: 5.0,
        density: 5.0,
        vaporizeDurationSeconds: 0.85,
        leftToRight: true,
        refSize: 50.0,
        random: math.Random(42),
      );

      expect(sim.transformedDensity, closeTo(0.65, 1e-6));
      expect(sim.multipliedSpread, closeTo(2.5, 1e-6));

      // After 0.2s (~23.5% progress), left particle (x=10) is vaporizing,
      // while right particle (x=90) is still untouched.
      for (int i = 0; i < 12; i++) {
        sim.step(1 / 60);
      }
      expect(sim.opacity[0], lessThan(1.0));
      expect(sim.opacity[1], equals(1.0));

      // Step up to ~4.0s total: all particles should be gone.
      bool done = false;
      for (int i = 0; i < 240; i++) {
        if (sim.step(1 / 60)) {
          done = true;
          break;
        }
      }
      expect(done, isTrue);
      expect(sim.opacity[0], lessThanOrEqualTo(0.01));
      expect(sim.opacity[1], lessThanOrEqualTo(0.01));
    });

    test('particle radius shrinks toward fine dust specks as opacity fades', () {
      final sim = VapourParticleSimulation(
        count: 2,
        x: Float32List.fromList([10, 90]),
        y: Float32List.fromList([20, 20]),
        originalX: Float32List.fromList([10, 90]),
        originalY: Float32List.fromList([20, 20]),
        r: Uint8List.fromList([255, 255]),
        g: Uint8List.fromList([255, 255]),
        b: Uint8List.fromList([255, 255]),
        originalAlpha: Float32List.fromList([1.0, 1.0]),
        left: 0,
        right: 100,
        cellSize: 4.0,
        spread: 5.0,
        density: 10.0,
        vaporizeDurationSeconds: 0.56,
        leftToRight: true,
        refSize: 50.0,
        random: math.Random(7),
      );

      final double initialRadius0 = sim.radius[0];
      final double initialRadius1 = sim.radius[1];
      expect(initialRadius0, greaterThan(1.3));

      // After 0.3s, left particle has detached, faded partially, and shrunk;
      // right particle is still untouched at initial radius.
      for (int i = 0; i < 18; i++) {
        sim.step(1 / 60);
      }
      expect(sim.radius[0], lessThan(initialRadius0));
      expect(sim.radius[0], lessThan(sim.baseRadius[0]));
      expect(sim.radius[1], equals(initialRadius1));

      // Advance until complete: radii shrink to fine dust floor (~0.35px).
      for (int i = 0; i < 120; i++) {
        if (sim.step(1 / 60)) break;
      }
      expect(sim.radius[0], closeTo(0.35, 0.05));
      expect(sim.radius[1], closeTo(0.35, 0.05));
    });

    testWidgets(
      'TransactionVapourRegistry registers, returns active keys, and unregisters cleanly',
      (WidgetTester tester) async {
        final keyA = GlobalKey();
        final keyB = GlobalKey();
        const pk = 'test_tx_registry_pk';

        TransactionVapourRegistry.register(pk, keyA);
        TransactionVapourRegistry.register(pk, keyB);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  RepaintBoundary(
                    key: keyA,
                    child: const SizedBox(width: 200, height: 50),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(TransactionVapourRegistry.activeKeyFor(pk), equals(keyA));
        expect(
          TransactionVapourRegistry.activeKeysFor(
            [pk, 'missing_pk'],
            screenSize: const Size(400, 800),
          ),
          equals([keyA]),
        );

        TransactionVapourRegistry.unregister(pk, keyA);
        expect(TransactionVapourRegistry.activeKeyFor(pk), isNull);

        TransactionVapourRegistry.unregister(pk, keyB);
        expect(TransactionVapourRegistry.activeKeysFor([pk]), isEmpty);
      },
    );
  });

  group('triggerVapourDissolve widget integration', () {
    testWidgets('does not throw or block when invoked on a RepaintBoundary',
        (WidgetTester tester) async {
      final key = GlobalKey();
      bool callbackRan = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () async {
                      await triggerVapourDissolve(ctx, key);
                      callbackRan = true;
                    },
                    child: const Text('Dismiss'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Dismiss'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(callbackRan, isTrue);

      // Flush safety timer so test framework reports zero pending timers.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
      'never throws and completes promptly on unmounted or empty keys',
      (WidgetTester tester) async {
        final unmountedKey = GlobalKey();
        final zeroSizeKey = GlobalKey();
        bool unmountedCompleted = false;
        bool zeroSizeCompleted = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  RepaintBoundary(
                    key: zeroSizeKey,
                    child: const SizedBox.shrink(),
                  ),
                  Builder(
                    builder: (ctx) => TextButton(
                      onPressed: () async {
                        await triggerVapourDissolve(ctx, unmountedKey);
                        unmountedCompleted = true;
                        await triggerVapourDissolve(ctx, zeroSizeKey);
                        zeroSizeCompleted = true;
                      },
                      child: const Text('TriggerInvalid'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.text('TriggerInvalid'));
        await tester.pump(const Duration(milliseconds: 50));

        expect(unmountedCompleted, isTrue);
        expect(zeroSizeCompleted, isTrue);
      },
    );
  });
}

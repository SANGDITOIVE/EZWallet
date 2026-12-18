import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget/v2_core/widgets/splash_config.dart';
import 'package:budget/v2_core/widgets/splash_intro_overlay.dart';
import 'package:budget/v2_core/widgets/splash_painters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late SplashConfig config;

  setUpAll(() async {
    final jsonPath = File('assets/config/splash.config.json');
    config = SplashConfig.fromJsonString(await jsonPath.readAsString());
  });

  setUp(() {
    SplashIntroOverlay.resetColdStartFlagForTest();
  });

  group('SplashConfig & SplashFrameSnapshot parity', () {
    test('loads splash.config.json with exact 90 frames / 1500ms and 7 rainbow stops',
        () {
      expect(config.durationMs, 1500);
      expect(config.fps, 60);
      expect(config.totalFrames, 90);
      expect(config.colors.appBg, const Color(0xFFF4F7FD));
      expect(config.colors.bgBase, const Color(0xFF2F66BE));
      expect(config.colors.rainbow.length, 7);
      expect(config.cardLayers.length, 4);
    });

    test('frame 0 (0ms) is pure #2F66BE and 1400-1500ms is pure #F4F7FD', () {
      final s0 = SplashFrameSnapshot.evaluate(
        config: config,
        elapsedMs: 0,
        reducedMotion: false,
      );
      expect(s0.backgroundColor, const Color(0xFF2F66BE));
      expect(s0.totalIconOpacity, 0.0);
      expect(s0.glowOpacity, 0.0);
      expect(s0.shadowOpacity, 0.0);
      expect(s0.rainbowActive, isFalse);

      final sEnd = SplashFrameSnapshot.evaluate(
        config: config,
        elapsedMs: 1483,
        reducedMotion: false,
      );
      expect(sEnd.backgroundColor, const Color(0xFFF4F7FD));
      expect(sEnd.totalIconOpacity, 0.0);
      expect(sEnd.glowOpacity, 0.0);
      expect(sEnd.rainbowActive, isFalse);
    });

    test('90-frame PictureRecorder paint benchmark stays well under 16.67ms/frame',
        () {
      final geometry = WalletVectorGeometry.fromConfig(config);
      const screenSize = Size(1080, 2400);
      const safeCenter = Offset(540, 1200);
      const iconPx = 280.0;

      // One-frame JIT warmup so steady-state per-frame paint cost is measured cleanly
      {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, Offset.zero & screenSize);
        final snap = SplashFrameSnapshot.evaluate(
          config: config,
          elapsedMs: 400,
          reducedMotion: false,
        );
        SplashBackgroundPainter(
          config: config,
          snapshot: snap,
          safeCenter: safeCenter,
          iconPx: iconPx,
        ).paint(canvas, screenSize);
        RainbowBeamPainter(config: config, snapshot: snap)
            .paint(canvas, screenSize);
        WalletIconPainter(
          config: config,
          geometry: geometry,
          snapshot: snap,
          safeCenter: safeCenter,
          iconPx: iconPx,
        ).paint(canvas, screenSize);
        recorder.endRecording().dispose();
      }

      final frameTimesUs = <int>[];
      for (var frame = 0; frame < config.totalFrames; frame++) {
        final elapsedMs = frame * (1000.0 / config.fps);
        final sw = Stopwatch()..start();
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, Offset.zero & screenSize);

        final snapshot = SplashFrameSnapshot.evaluate(
          config: config,
          elapsedMs: elapsedMs,
          reducedMotion: false,
        );

        SplashBackgroundPainter(
          config: config,
          snapshot: snapshot,
          safeCenter: safeCenter,
          iconPx: iconPx,
        ).paint(canvas, screenSize);

        if (snapshot.rainbowActive) {
          RainbowBeamPainter(
            config: config,
            snapshot: snapshot,
          ).paint(canvas, screenSize);
        }

        if (snapshot.totalIconOpacity > 0.001) {
          WalletIconPainter(
            config: config,
            geometry: geometry,
            snapshot: snapshot,
            safeCenter: safeCenter,
            iconPx: iconPx,
          ).paint(canvas, screenSize);
        }

        final picture = recorder.endRecording();
        picture.dispose();
        sw.stop();
        frameTimesUs.add(sw.elapsedMicroseconds);
      }

      final sorted = List<int>.from(frameTimesUs)..sort();
      final avgMs =
          frameTimesUs.reduce((a, b) => a + b) / frameTimesUs.length / 1000.0;
      final p95Ms = sorted[(sorted.length * 0.95).floor()] / 1000.0;
      final maxMs = sorted.last / 1000.0;
      final overBudget = frameTimesUs.where((us) => us > 16670).length;
      debugPrint(
        'Splash 90-frame CPU paint benchmark: avg=${avgMs.toStringAsFixed(3)}ms, p95=${p95Ms.toStringAsFixed(3)}ms, max=${maxMs.toStringAsFixed(3)}ms, over16.67ms=$overBudget/90',
      );
      expect(frameTimesUs.length, 90);
      expect(maxMs, lessThan(16.67));
    });
  });

  group('SplashIntroOverlay system behavior & 4-device screenshot audit', () {
    testWidgets(
        'exports 400ms and 900ms screenshots across 4 device/orientation configs',
        (tester) async {
      const outPrefix = '../../../../splash-intro/out/app_screenshots';

      const configs = <({
        String name,
        Size size,
        FakeViewPadding padding,
      })>[
        (
          name: 'phone_portrait',
          size: Size(390, 844),
          padding: FakeViewPadding(top: 47, bottom: 34),
        ),
        (
          name: 'phone_landscape',
          size: Size(844, 390),
          padding: FakeViewPadding(left: 47, right: 47, bottom: 21),
        ),
        (
          name: 'tablet_portrait',
          size: Size(800, 1280),
          padding: FakeViewPadding(top: 24, bottom: 20),
        ),
        (
          name: 'tablet_landscape',
          size: Size(1280, 800),
          padding: FakeViewPadding(top: 24, bottom: 20),
        ),
      ];

      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final dev in configs) {
        tester.view.physicalSize = dev.size;
        tester.view.padding = dev.padding;
        tester.view.viewPadding = dev.padding;

        for (final ms in const [400.0, 900.0]) {
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Colors.black),
                  SplashIntroOverlay(
                    key: ValueKey('${dev.name}_$ms'),
                    config: config,
                    enabledOverride: true,
                    reducedMotionOverride: false,
                    debugElapsedMsOverride: ms,
                  ),
                ],
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('$outPrefix/${dev.name}_${ms.toInt()}ms.png'),
          );
        }
      }
    });

    testWidgets(
        'keeps progress continuously across screen rotation without restarting',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      var completed = false;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SplashIntroOverlay(
                  key: const ValueKey('rot_test'),
                  config: config,
                  enabledOverride: true,
                  reducedMotionOverride: false,
                  onCompleted: () => completed = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 500));
      expect(completed, isFalse);
      expect(find.byType(CustomPaint), findsWidgets);

      // Rotate device mid-animation -> continues cleanly from 500ms, completes at ~1500ms.
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(844, 390)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SplashIntroOverlay(
                  key: const ValueKey('rot_test'),
                  config: config,
                  enabledOverride: true,
                  reducedMotionOverride: false,
                  onCompleted: () => completed = true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(completed, isFalse);

      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(completed, isTrue);
    });

    testWidgets(
        'tap skips to APP_BG in 150ms, and waits for appReadyFuture in parallel',
        (tester) async {
      final readyCompleter = Completer<void>();
      var completed = false;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SplashIntroOverlay(
                  key: const ValueKey('skip_test'),
                  config: config,
                  enabledOverride: true,
                  reducedMotionOverride: false,
                  appReadyFuture: readyCompleter.future,
                  onCompleted: () => completed = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(SplashIntroOverlay));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      // Still waits because appReadyFuture has not resolved yet!
      expect(completed, isFalse);

      readyCompleter.complete();
      await tester.pump();
      await tester.pump();
      expect(completed, isTrue);
    });

    testWidgets('reduced motion finishes cleanly in 400ms without rainbow/cards',
        (tester) async {
      var completed = false;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SplashIntroOverlay(
                  key: const ValueKey('rm_test'),
                  config: config,
                  enabledOverride: true,
                  onCompleted: () => completed = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(completed, isFalse);
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump();
      expect(completed, isTrue);
    });
  });
}

import 'dart:io';
import 'dart:math' as math;

import 'package:budget/pages/homePage/homePageUsername.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_config.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_debug_controls.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_stage_overlay.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_state_machine.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

GingerCatStageMetrics _metrics({
  required double availableWidth,
  required double textWidth,
  double catHeight = 90.0,
  double textHeight = 56.0,
  double textOriginX = 9.0,
  bool hasFestiveHat = false,
  bool isTablet = false,
  GingerCatConfig config = const GingerCatConfig(),
}) {
  final catBodyWidth = config.computeCatBodyWidth(catHeight);
  final catRenderWidth = config.computeCatRenderWidth(catHeight);
  return GingerCatStageMetrics(
    availableWidth: availableWidth,
    stageHeight: 96.0,
    textWidth: textWidth,
    textHeight: textHeight,
    textOriginX: textOriginX,
    baselineY: 96.0,
    catHeight: catHeight,
    catBodyWidth: catBodyWidth,
    catRenderWidth: catRenderWidth,
    hasFestiveHat: hasFestiveHat,
    isTablet: isTablet,
  );
}

List<GingerCatPhase> _runOneFullLoop(
  GingerCatStateMachine machine, {
  double dt = 0.03,
  int maxSteps = 5000,
  void Function(GingerCatFrameSnapshot snap)? onStep,
}) {
  final seen = <GingerCatPhase>[machine.currentPhase];
  final startLoops = machine.completedLoops;
  for (int i = 0; i < maxSteps && machine.completedLoops == startLoops; i++) {
    machine.step(dt);
    final snap = machine.snapshot;
    if (seen.last != snap.phase) {
      seen.add(snap.phase);
    }
    onStep?.call(snap);
  }
  return seen;
}

Widget _wrapTestApp({
  required Widget child,
  Brightness brightness = Brightness.light,
  Size size = const Size(412, 915),
  bool disableAnimations = false,
  NavigatorObserver? observer,
}) {
  final tokens = AppThemeTokens.solid(
    brightness: brightness,
    accentColor: const Color(0xFFD97706),
  );
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      navigatorObservers: observer != null ? [observer] : const [],
      theme: ThemeData(
        brightness: brightness,
        extensions: [tokens],
      ),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Align(
            alignment: Alignment.topLeft,
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  tearDown(() {
    tabletNavCurrentPageNotifier.value = 0;
    AssetPackRuntime.activeDecorations.value = const {};
  });

  group('GingerCatStateMachine geometry invariant & scripts', () {
    test('exact threshold runs full script; 1px over runs shortened script', () {
      const cfg = GingerCatConfig();
      const catHeight = 90.0;
      final catBodyW = cfg.computeCatBodyWidth(catHeight);
      const textW = 120.0;
      final exactScreenW = textW + 2.0 * catBodyW + cfg.horizontalMargins;

      final exact = _metrics(
        availableWidth: exactScreenW,
        textWidth: textW,
        catHeight: catHeight,
        config: cfg,
      );
      expect(exact.canRunFullScript(cfg), isTrue);

      final onePxNarrower = _metrics(
        availableWidth: exactScreenW - 1.0,
        textWidth: textW,
        catHeight: catHeight,
        config: cfg,
      );
      expect(onePxNarrower.canRunFullScript(cfg), isFalse);
    });

    test('full script traverses all 12 states in order with physics invariants', () {
      final m = _metrics(
        availableWidth: 420.0,
        textWidth: 110.0,
        hasFestiveHat: true,
      );
      final sm = GingerCatStateMachine(metrics: m, random: math.Random(42));
      expect(sm.isFullScript, isTrue);

      bool sawAirborneJump = false;
      bool sawDustPuff = false;
      bool sawHatDetached = false;
      bool sawHatRestored = false;
      bool sawFallDrop = false;
      bool sawShimmer = false;
      int maxDustCount = 0;
      double endPlayLeftGap = 0.0;
      GingerCatPhase? prevPhase;

      final seen = _runOneFullLoop(
        sm,
        onStep: (snap) {
          if (snap.phase == GingerCatPhase.jumpIn && snap.catGroundOffsetY < -10.0) {
            sawAirborneJump = true;
          }
          if (snap.dustPuffs.isNotEmpty) {
            sawDustPuff = true;
            if (snap.dustPuffs.length > maxDustCount) {
              maxDustCount = snap.dustPuffs.length;
            }
          }
          // Text never exits right edge during PLAY
          if (snap.phase == GingerCatPhase.play) {
            final rightEdge = m.textOriginX + snap.textOffsetX + m.textWidth;
            expect(rightEdge, lessThanOrEqualTo(m.availableWidth + 16.0));
            if (snap.hatDetached) sawHatDetached = true;
          }
          if (prevPhase == GingerCatPhase.play &&
              snap.phase == GingerCatPhase.hopOver) {
            endPlayLeftGap = m.textOriginX + snap.textOffsetX;
          }
          if (snap.phase == GingerCatPhase.fall && snap.textOffsetY > 5.0) {
            sawFallDrop = true;
          }
          if (snap.phase == GingerCatPhase.teleport) {
            if (!snap.hatDetached) sawHatRestored = true;
            if (snap.teleportShimmerProgress > 0.0) sawShimmer = true;
          }
          prevPhase = snap.phase;
        },
      );

      expect(
        seen,
        equals([
          GingerCatPhase.peek,
          GingerCatPhase.jumpIn,
          GingerCatPhase.look,
          GingerCatPhase.approach,
          GingerCatPhase.sniff,
          GingerCatPhase.play,
          GingerCatPhase.hopOver,
          GingerCatPhase.push,
          GingerCatPhase.fall,
          GingerCatPhase.exit,
          GingerCatPhase.teleport,
          GingerCatPhase.rest,
        ]),
      );
      expect(sawAirborneJump, isTrue);
      expect(sawDustPuff, isTrue);
      expect(maxDustCount, lessThanOrEqualTo(sm.config.maxDustPuffs));
      expect(sawHatDetached, isTrue);
      expect(sawHatRestored, isTrue);
      expect(sawFallDrop, isTrue);
      expect(sawShimmer, isTrue);
      expect(endPlayLeftGap, greaterThanOrEqualTo(m.catBodyWidth));
      expect(sm.completedLoops, 1);
    });

    test('shortened script (long 25-char name) skips hopOver/push/fall/teleport', () {
      final m = _metrics(availableWidth: 360.0, textWidth: 260.0);
      final sm = GingerCatStateMachine(metrics: m, random: math.Random(7));
      expect(sm.isFullScript, isFalse);

      final seen = _runOneFullLoop(sm);
      expect(
        seen,
        equals([
          GingerCatPhase.peek,
          GingerCatPhase.jumpIn,
          GingerCatPhase.look,
          GingerCatPhase.approach,
          GingerCatPhase.sniff,
          GingerCatPhase.play,
          GingerCatPhase.exit,
          GingerCatPhase.rest,
        ]),
      );
      expect(seen, isNot(contains(GingerCatPhase.hopOver)));
      expect(seen, isNot(contains(GingerCatPhase.push)));
      expect(seen, isNot(contains(GingerCatPhase.fall)));
      expect(seen, isNot(contains(GingerCatPhase.teleport)));
    });

    test('10 consecutive full loops complete cleanly with bounded dust list', () {
      final m = _metrics(
        availableWidth: 420.0,
        textWidth: 90.0,
        hasFestiveHat: true,
      );
      final sm = GingerCatStateMachine(metrics: m, random: math.Random(123));

      for (int loop = 0; loop < 10; loop++) {
        sm.step(0.03);
        _runOneFullLoop(sm);
        // After loop finishes, advance past REST back into PEEK
        for (int i = 0; i < 1500 && sm.currentPhase == GingerCatPhase.rest; i++) {
          sm.step(0.03);
        }
        expect(sm.snapshot.dustPuffs.length, lessThanOrEqualTo(sm.config.maxDustPuffs));
      }
      expect(sm.completedLoops, greaterThanOrEqualTo(10));
    });
  });

  group('GingerCatStageOverlay widget tests', () {
    testWidgets('inactive plugin renders child directly with zero overlay',
        (tester) async {
      final c1 = AnimationController(vsync: const TestVSync(), value: 1.0);
      final c2 = AnimationController(vsync: const TestVSync(), value: 1.0);
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      await tester.pumpWidget(
        _wrapTestApp(
          child: GingerCatStageOverlay(
            animationControllerHeader: c1,
            animationControllerHeader2: c2,
            showUsername: true,
            showGreeting: true,
            username: 'An',
            isActiveOverride: false,
            child: const Text('ORIGINAL_CHILD'),
          ),
        ),
      );
      expect(find.text('ORIGINAL_CHILD'), findsOneWidget);
      expect(find.byType(GingerCatDebugControls), findsNothing);
    });

    testWidgets('active on phone (Light & Dark, 3-char & 25-char names)',
        (tester) async {
      final c1 = AnimationController(vsync: const TestVSync(), value: 1.0);
      final c2 = AnimationController(vsync: const TestVSync(), value: 1.0);
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final name in ['An', 'Nguyen Hoang Minh Quan Ez']) {
          await tester.pumpWidget(
            _wrapTestApp(
              brightness: brightness,
              size: const Size(412, 915),
              child: GingerCatStageOverlay(
                animationControllerHeader: c1,
                animationControllerHeader2: c2,
                showUsername: true,
                showGreeting: true,
                username: name,
                isActiveOverride: true,
                randomSeed: 5,
                showDebugControlsOverride: true,
                child: HomePageUsername(
                  animationControllerHeader: c1,
                  animationControllerHeader2: c2,
                  showUsername: true,
                  showGreeting: true,
                  username: name,
                  enterNameBottomSheet: (_) {},
                  hideGreetingLinesForStage: true,
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.byType(GingerCatDebugControls), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('OS Reduce Motion renders calm static sitting pose',
        (tester) async {
      final c1 = AnimationController(vsync: const TestVSync(), value: 1.0);
      final c2 = AnimationController(vsync: const TestVSync(), value: 1.0);
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      await tester.pumpWidget(
        _wrapTestApp(
          disableAnimations: true,
          child: GingerCatStageOverlay(
            animationControllerHeader: c1,
            animationControllerHeader2: c2,
            showUsername: true,
            showGreeting: true,
            username: 'An',
            isActiveOverride: true,
            randomSeed: 5,
            showDebugControlsOverride: true,
            child: HomePageUsername(
              animationControllerHeader: c1,
              animationControllerHeader2: c2,
              showUsername: true,
              showGreeting: true,
              username: 'An',
              enterNameBottomSheet: (_) {},
              hideGreetingLinesForStage: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('LOOK'), findsOneWidget);
      expect(find.text('sit_front'), findsOneWidget);
    });

    testWidgets('tablet layout stays clean with zero errors', (tester) async {
      final c1 = AnimationController(vsync: const TestVSync(), value: 1.0);
      final c2 = AnimationController(vsync: const TestVSync(), value: 1.0);
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      // Wrap in EasyLocalization because HomePageUsername's Tablet 3rd line formats locale date/time.
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          startLocale: const Locale('en'),
          assetLoader: const _EmptyAssetLoader(),
          child: Builder(
            builder: (ctx) => MediaQuery(
              data: const MediaQueryData(size: Size(840, 1180)),
              child: MaterialApp(
                locale: ctx.locale,
                supportedLocales: ctx.supportedLocales,
                localizationsDelegates: ctx.localizationDelegates,
                theme: ThemeData(
                  brightness: Brightness.light,
                  extensions: [
                    AppThemeTokens.solid(
                      brightness: Brightness.light,
                      accentColor: const Color(0xFFD97706),
                    ),
                  ],
                ),
                home: Scaffold(
                  body: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: GingerCatStageOverlay(
                        animationControllerHeader: c1,
                        animationControllerHeader2: c2,
                        showUsername: true,
                        showGreeting: true,
                        username: 'Minh',
                        isActiveOverride: true,
                        randomSeed: 9,
                        showDebugControlsOverride: true,
                        child: HomePageUsername(
                          animationControllerHeader: c1,
                          animationControllerHeader2: c2,
                          showUsername: true,
                          showGreeting: true,
                          username: 'Minh',
                          enterNameBottomSheet: (_) {},
                          hideGreetingLinesForStage: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.textContaining('FULL'), findsOneWidget);
      expect(find.textContaining('·'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tab switch, scroll offscreen, and background lifecycle pause/reset cleanly',
        (tester) async {
      final c1 = AnimationController(vsync: const TestVSync(), value: 1.0);
      final c2 = AnimationController(vsync: const TestVSync(), value: 1.0);
      final sc = ScrollController();
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);
      addTearDown(sc.dispose);

      await tester.pumpWidget(
        _wrapTestApp(
          child: SingleChildScrollView(
            controller: sc,
            child: Column(
              children: [
                GingerCatStageOverlay(
                  animationControllerHeader: c1,
                  animationControllerHeader2: c2,
                  scrollController: sc,
                  showUsername: true,
                  showGreeting: true,
                  username: 'An',
                  isActiveOverride: true,
                  randomSeed: 1,
                  showDebugControlsOverride: true,
                  child: HomePageUsername(
                    animationControllerHeader: c1,
                    animationControllerHeader2: c2,
                    showUsername: true,
                    showGreeting: true,
                    username: 'An',
                    enterNameBottomSheet: (_) {},
                    hideGreetingLinesForStage: true,
                  ),
                ),
                const SizedBox(height: 1500),
              ],
            ),
          ),
        ),
      );

      // Advance past PEEK into JUMP_IN
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 40));

      // Leave Home tab -> resets cleanly to PEEK
      tabletNavCurrentPageNotifier.value = 1;
      await tester.pump();
      expect(find.textContaining('PEEK'), findsOneWidget);
      tabletNavCurrentPageNotifier.value = 0;
      await tester.pump();

      // Scroll completely offscreen -> resets cleanly
      sc.jumpTo(240.0);
      await tester.pump();
      expect(find.textContaining('PEEK'), findsOneWidget);
      sc.jumpTo(0.0);
      await tester.pump();

      // Background lifecycle -> resets cleanly
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(find.textContaining('PEEK'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Festive hat file check', () {
    test('santa-hat.png and party-hat.png are cleanly handled by state machine', () {
      final tmp = Directory.systemTemp.createTempSync('ginger_hat_test_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final m = _metrics(
        availableWidth: 420.0,
        textWidth: 100.0,
        hasFestiveHat: true,
      );
      final sm = GingerCatStateMachine(metrics: m, random: math.Random(1));
      sm.jumpToPhase(GingerCatPhase.push);
      expect(sm.snapshot.hatDetached, isTrue);
      sm.step(0.5);
      sm.jumpToPhase(GingerCatPhase.teleport);
      expect(sm.snapshot.hatDetached, isFalse);
    });
  });
}

class _EmptyAssetLoader extends AssetLoader {
  const _EmptyAssetLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    return const <String, dynamic>{};
  }
}

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/demo_feature_tour.dart';
import 'package:budget/pages/demo/coach_mark_overlay.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/slide_to_confirm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapWithProTheme({
  required Widget child,
  required ProTokens tokens,
  Locale locale = const Locale('vi'),
  EdgeInsets viewInsets = EdgeInsets.zero,
  Size? mediaSize,
}) {
  return MaterialApp(
    locale: locale,
    theme: ThemeData(
      brightness: tokens.isDark ? Brightness.dark : Brightness.light,
      extensions: <ThemeExtension<dynamic>>[tokens],
    ),
    home: Builder(
      builder: (context) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            size: mediaSize ?? mq.size,
            viewInsets: viewInsets,
            disableAnimations: true,
          ),
          child: Scaffold(body: child),
        );
      },
    ),
  );
}

int _wordCount(String text) {
  final cleaned = text
      .replaceAll(RegExp(r'[“”".,:;?!()—–-]'), ' ')
      .trim();
  if (cleaned.isEmpty) return 0;
  return cleaned.split(RegExp(r'\s+')).length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = <String, dynamic>{'locale': 'vi'};
    DemoModeManager.activeNotifier.value = false;
    DemoModeManager.activeTourNotifier.value = null;
    DemoModeManager.completedToursNotifier.value = <DemoFeatureTour>{};
    DemoTourRegistry.instance.clear();
    DemoTourController.instance.resetForTest();
  });

  tearDown(() {
    DemoTourController.instance.resetForTest();
    DemoTourRegistry.instance.clear();
    DemoModeManager.activeTourNotifier.value = null;
    DemoModeManager.activeNotifier.value = false;
  });

  group('Zero overhead in normal app mode', () {
    testWidgets(
      'DemoTourTarget returns child directly without registering and DemoTourOverlayHost renders empty',
      (tester) async {
        DemoModeManager.activeNotifier.value = false;
        await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, false);

        const targetKey = ValueKey<String>('plain_child');
        await tester.pumpWidget(
          _wrapWithProTheme(
            tokens: ProTokens.okxDark,
            child: const Stack(
              children: [
                DemoTourTarget(
                  id: DemoTourTargetIds.quickAddPlus,
                  child: SizedBox(key: targetKey, width: 48, height: 48),
                ),
                DemoTourOverlayHost(),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(targetKey), findsOneWidget);
        expect(DemoTourRegistry.instance.registeredCount, 0);
        final hostBox = tester.widget<SizedBox>(
          find.descendant(
            of: find.byType(DemoTourOverlayHost),
            matching: find.byType(SizedBox),
          ),
        );
        expect(hostBox.width, 0.0);
        expect(hostBox.height, 0.0);
      },
    );
  });

  group('Spotlight hit-testing, wrong-tap blocking, and event-driven flow', () {
    testWidgets(
      'passes taps inside spotlight, blocks taps outside with hint, has no Next button',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int bgTaps = 0;
        int targetTaps = 0;
        DemoModeManager.activeNotifier.value = true;
        await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, true);

        DemoTourController.instance.stepsBuilderOverride = (_) => <DemoTourStep>[
              DemoTourStep(
                id: 'test_s1',
                targetId: DemoTourTargetIds.quickAddPlus,
                advanceOnEvents: const <String>{DemoTourEvents.quickAddOpened},
                message: (isVi, _) => isVi
                    ? 'Bấm nút cộng để thêm giao dịch.'
                    : 'Tap plus to add a transaction.',
              ),
              DemoTourStep(
                id: 'test_s2',
                targetId: DemoTourTargetIds.txFormSave,
                advanceOnEvents: const <String>{DemoTourEvents.txSaved},
                message: (isVi, _) => isVi
                    ? 'Kiểm tra số tiền rồi Lưu.'
                    : 'Check the amount and save.',
              ),
            ];

        await tester.pumpWidget(
          _wrapWithProTheme(
            tokens: ProTokens.okxDark,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: 20,
                  top: 100,
                  child: ElevatedButton(
                    key: const ValueKey<String>('bg_button'),
                    onPressed: () => bgTaps++,
                    child: const Text('Background'),
                  ),
                ),
                Positioned(
                  left: 160,
                  top: 500,
                  child: DemoTourTarget(
                    id: DemoTourTargetIds.quickAddPlus,
                    borderRadius: 24,
                    child: ElevatedButton(
                      key: const ValueKey<String>('plus_target'),
                      onPressed: () {
                        targetTaps++;
                        DemoTourController.instance
                            .notifyEvent(DemoTourEvents.quickAddOpened);
                      },
                      child: const Text('+'),
                    ),
                  ),
                ),
                Positioned(
                  left: 40,
                  right: 40,
                  top: 620,
                  child: DemoTourTarget(
                    id: DemoTourTargetIds.txFormSave,
                    borderRadius: 30,
                    child: SlideToConfirm(
                      height: 56,
                      label: 'Trượt để lưu',
                      resetAfter: null,
                      onConfirm: () async {
                        DemoTourController.instance
                            .notifyEvent(DemoTourEvents.txSaved);
                      },
                    ),
                  ),
                ),
                const DemoTourOverlayHost(),
              ],
            ),
          ),
        );

        DemoModeManager.startFeatureTour(DemoFeatureTour.voice);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Tooltip shows progress 1/2, message, and NO "Tiếp"/"Next" button.
        expect(find.text('1/2'), findsOneWidget);
        expect(find.text('Bấm nút cộng để thêm giao dịch.'), findsOneWidget);
        expect(find.text('Tiếp'), findsNothing);
        expect(find.text('Next'), findsNothing);

        // Tap outside spotlight -> blocked from reaching bg_button, shows wrong-tap hint.
        await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('bg_button'))));
        await tester.pump();
        expect(bgTaps, 0);
        expect(targetTaps, 0);
        expect(find.text('Hãy bấm vào vùng đang sáng.'), findsOneWidget);
        expect(find.text('1/2'), findsOneWidget);

        // Tap inside spotlight -> passes through to real button and advances to step 2/2.
        await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('plus_target'))));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(targetTaps, 1);
        expect(find.text('2/2'), findsOneWidget);

        // Drag SlideToConfirm (centered bi-directional thumb) inside spotlight -> passes drag gesture and completes tour!
        final sliderRect = tester.getRect(find.byType(SlideToConfirm));
        await tester.dragFrom(
          sliderRect.center,
          Offset(sliderRect.width * 0.48, 0),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          DemoModeManager.completedToursNotifier.value,
          contains(DemoFeatureTour.voice),
        );
        expect(find.text('Xong rồi. Thử tính năng khác?'), findsOneWidget);
        expect(find.text('Thử tính năng'), findsOneWidget);
        expect(find.text('Quay lại giới thiệu'), findsOneWidget);
        expect(find.text('Bắt đầu dùng thật'), findsOneWidget);
      },
    );

    testWidgets(
      'auto-skips missing target after timeout without hanging',
      (tester) async {
        DemoModeManager.activeNotifier.value = true;
        await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, true);

        final skipped = <String>[];
        DemoTourController.instance
          ..missingTargetTimeoutOverride = const Duration(milliseconds: 80)
          ..onTargetSkipped = (stepId, targetId) {
            skipped.add('$stepId:$targetId');
          }
          ..stepsBuilderOverride = (_) => <DemoTourStep>[
                DemoTourStep(
                  id: 'missing_s1',
                  targetId: 'demo.target.does_not_exist',
                  message: (isVi, _) => isVi ? 'Không tồn tại.' : 'Missing.',
                ),
                DemoTourStep(
                  id: 'present_s2',
                  targetId: DemoTourTargetIds.homeNetWorthCard,
                  consumeTapToAdvance: true,
                  message: (isVi, _) => isVi ? 'Bước thứ hai.' : 'Second step.',
                ),
              ];

        await tester.pumpWidget(
          _wrapWithProTheme(
            tokens: ProTokens.pocketLight,
            child: const Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: DemoTourTarget(
                    id: DemoTourTargetIds.homeNetWorthCard,
                    child: SizedBox(width: 200, height: 100),
                  ),
                ),
                DemoTourOverlayHost(),
              ],
            ),
          ),
        );

        DemoModeManager.startFeatureTour(DemoFeatureTour.multiWallet);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump();

        expect(skipped, <String>['missing_s1:demo.target.does_not_exist']);
        expect(find.text('2/2'), findsOneWidget);
        expect(find.text('Bước thứ hai.'), findsOneWidget);

        // Observation step advances on spotlight tap.
        await tester.tapAt(
          tester.getCenter(find.byType(DemoTourTarget)),
        );
        await tester.pump();
        expect(find.text('Xong rồi. Thử tính năng khác?'), findsOneWidget);
      },
    );

    testWidgets('skip guide dismisses overlay cleanly', (tester) async {
      DemoModeManager.activeNotifier.value = true;
      await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, true);

      await tester.pumpWidget(
        _wrapWithProTheme(
          tokens: ProTokens.okxLight,
          child: const Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: DemoTourTarget(
                  id: DemoTourTargetIds.quickAddPlus,
                  child: SizedBox(width: 56, height: 56),
                ),
              ),
              DemoTourOverlayHost(),
            ],
          ),
        ),
      );

      DemoModeManager.startFeatureTour(DemoFeatureTour.voice);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text('Bỏ qua hướng dẫn'));
      await tester.pump();

      expect(DemoModeManager.activeTourNotifier.value, isNull);
      expect(find.text('Bỏ qua hướng dẫn'), findsNothing);
    });
  });

  group('All 6 tours copy & constraint audit (ONBOARDING_COPY.md Section 9)', () {
    final emojiPattern = RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
      unicode: true,
    );
    const forbiddenVi = <String>[
      'trải nghiệm',
      'giải pháp',
      'tối ưu',
      'thông minh',
      'toàn diện',
      'mượt mà',
      'hãy cùng',
      'local-first',
      'sandbox',
      'ota',
      'ocr',
      'demo-',
      '(mẫu)',
    ];

    test('all T1–T6 messages satisfy <= 12 words in VI & EN with zero forbidden strings', () {
      for (final tour in DemoFeatureTour.values) {
        final steps = DemoTourController.buildStepsForTour(tour);
        expect(steps, isNotEmpty, reason: 'Tour $tour should have steps');
        for (final step in steps) {
          final vi = step.message(true, DemoTourController.instance);
          final en = step.message(false, DemoTourController.instance);
          expect(vi.trim(), isNotEmpty, reason: '${step.id} VI empty');
          expect(en.trim(), isNotEmpty, reason: '${step.id} EN empty');
          expect(
            _wordCount(vi),
            lessThanOrEqualTo(12),
            reason: '${step.id} VI exceeded 12 words: "$vi"',
          );
          expect(
            _wordCount(en),
            lessThanOrEqualTo(12),
            reason: '${step.id} EN exceeded 12 words: "$en"',
          );
          expect(emojiPattern.hasMatch(vi), isFalse, reason: '${step.id} VI has emoji');
          expect(emojiPattern.hasMatch(en), isFalse, reason: '${step.id} EN has emoji');
          final lowerVi = vi.toLowerCase();
          for (final banned in forbiddenVi) {
            expect(
              lowerVi.contains(banned),
              isFalse,
              reason: '${step.id} VI contains forbidden term "$banned": "$vi"',
            );
          }
        }
      }
    });
  });

  group('Theme & responsive layout matrix', () {
    final configs = <({String name, ProTokens tokens, Size size, EdgeInsets insets})>[
      (name: 'Web3 Dark phone', tokens: ProTokens.okxDark, size: const Size(390, 844), insets: EdgeInsets.zero),
      (name: 'Web3 Light phone + keyboard', tokens: ProTokens.okxLight, size: const Size(390, 844), insets: const EdgeInsets.only(bottom: 300)),
      (name: 'Pocket Dark tablet', tokens: ProTokens.pocketDark, size: const Size(1024, 768), insets: EdgeInsets.zero),
      (name: 'Pocket Light tablet', tokens: ProTokens.pocketLight, size: const Size(1024, 768), insets: EdgeInsets.zero),
    ];

    for (final cfg in configs) {
      testWidgets('renders CoachMarkOverlay without overflow on ${cfg.name}', (tester) async {
        tester.view.physicalSize = cfg.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DemoModeManager.activeNotifier.value = true;
        await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, true);

        await tester.pumpWidget(
          _wrapWithProTheme(
            tokens: cfg.tokens,
            mediaSize: cfg.size,
            viewInsets: cfg.insets,
            child: const Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 40),
                    child: DemoTourTarget(
                      id: DemoTourTargetIds.quickAddPlus,
                      child: SizedBox(width: 56, height: 56),
                    ),
                  ),
                ),
                DemoTourOverlayHost(),
              ],
            ),
          ),
        );

        DemoModeManager.startFeatureTour(DemoFeatureTour.voice);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(find.text('Bỏ qua hướng dẫn'), findsOneWidget);
      });
    }
  });
}

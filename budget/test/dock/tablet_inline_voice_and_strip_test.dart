import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/home/quick_categories_service.dart';
import 'package:budget/v2_features/home/voice_recording_block.dart';
import 'package:budget/widgets/adaptive_nav/dock/bubble_menu.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:budget/widgets/adaptive_nav/dock/tablet_voice_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Tablet Voice bubble morphs in-place to red Stop square with inline pill and NO X button',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool dismissed = false;
      bool voiceActive = false;
      bool holdStarted = false;
      bool holdEnded = false;
      final ValueNotifier<double> amp = ValueNotifier<double>(0.4);
      final ValueNotifier<String> partial = ValueNotifier<String>('');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                final DockSkin skin = DockSkin.of(context);
                final List<BubbleItemData> items = <BubbleItemData>[
                  BubbleItemData(
                    id: 'add_expense',
                    label: 'Expense',
                    icon: Icons.trending_down_rounded,
                    onTap: () {},
                  ),
                  BubbleItemData(
                    id: 'add_income',
                    label: 'Income',
                    icon: Icons.trending_up_rounded,
                    onTap: () {},
                  ),
                  BubbleItemData(
                    id: 'add_voice',
                    label: 'Voice',
                    icon: Icons.mic_rounded,
                    accentColor: VoiceRecordingBlock.swiftMemoRed,
                    dismissOnTap: false,
                    isActive: voiceActive,
                    morphToStopSquare: voiceActive,
                    activeBgColor: VoiceRecordingBlock.swiftMemoRed,
                    activeFgColor: Colors.white,
                    activeGlyph: const Icon(
                      Icons.stop_rounded,
                      size: 28,
                      color: Colors.white,
                    ),
                    activeInlinePanelBuilder: (BuildContext _, double maxW, bool __) {
                      return Container(
                        key: const ValueKey<String>('inline_voice_panel'),
                        width: maxW.clamp(160.0, 260.0),
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: VoiceInlineWaveformStrip(
                          amplitude: amp,
                          partialTranscript: partial,
                          elapsed: const Duration(seconds: 1, milliseconds: 100),
                        ),
                      );
                    },
                    onTap: () {
                      setState(() => voiceActive = !voiceActive);
                    },
                    onHoldStart: () {
                      holdStarted = true;
                      setState(() => voiceActive = true);
                    },
                    onHoldEnd: () {
                      holdEnded = true;
                      setState(() => voiceActive = false);
                    },
                  ),
                ];

                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    BubbleMenu(
                      anchor: const Offset(1220, 480),
                      side: DockSide.right,
                      items: items,
                      bounds: const Rect.fromLTWH(0, 0, 1280, 800),
                      safeInsets: EdgeInsets.zero,
                      skin: skin,
                      semanticGroupLabel: 'Quick add',
                      positionLabelBuilder: (int i, int n) => '$i of $n',
                      onDismiss: () => dismissed = true,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder voiceIconIdle = find.byIcon(Icons.mic_rounded);
      expect(voiceIconIdle, findsOneWidget);
      final Offset idleCenter = tester.getCenter(voiceIconIdle);

      // Hold Voice bubble (> 240ms) -> morphs in place, keeps BubbleMenu open
      final TestGesture gesture = await tester.startGesture(idleCenter);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 250));

      expect(holdStarted, isTrue);
      expect(dismissed, isFalse);
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('inline_voice_panel')), findsOneWidget);
      // Verify NO close/X icon inside the recording pill.
      expect(find.byIcon(Icons.close_rounded), findsNothing);

      // Verify Stop button center matches the original Voice bubble center!
      final Offset stopCenter = tester.getCenter(find.byIcon(Icons.stop_rounded));
      expect((stopCenter.dx - idleCenter.dx).abs(), lessThanOrEqualTo(1.0));
      expect((stopCenter.dy - idleCenter.dy).abs(), lessThanOrEqualTo(1.0));

      // Release finger -> triggers onHoldEnd cleanly on the exact same Listener!
      await gesture.up();
      await tester.pumpAndSettle();

      expect(holdEnded, isTrue);
      expect(dismissed, isFalse);
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
      expect(find.byIcon(Icons.stop_rounded), findsNothing);

      amp.dispose();
      partial.dispose();
    },
  );

  testWidgets(
    'TabletInlineVoicePill renders recording waveform without close button',
    (WidgetTester tester) async {
      final TabletVoiceBubbleController controller =
          TabletVoiceBubbleController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (BuildContext context) {
                  return TabletInlineVoicePill(
                    controller: controller,
                    skin: DockSkin.of(context),
                    maxWidth: 280,
                    isVi: true,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
    },
  );

  testWidgets(
    'TabletCurvedCategoryStrip renders, scrolls smoothly, and fires onSelect',
    (WidgetTester tester) async {
      TransactionCategory? selected;
      final DateTime now = DateTime(2026, 12, 22);
      final List<TransactionCategory> cats = List<TransactionCategory>.generate(
        8,
        (int i) => TransactionCategory(
          categoryPk: 'cat_$i',
          name: 'Category $i',
          colour: '#2563EB',
          iconName: 'fork.png',
          emojiIconName: '🍜',
          dateCreated: now,
          dateTimeModified: now,
          order: i,
          income: false,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 440,
                child: TabletCurvedCategoryStrip(
                  categories: cats,
                  isDark: false,
                  onSelect: (TransactionCategory c) => selected = c,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Category 0'), findsOneWidget);
      await tester.tap(find.text('Category 0'));
      await tester.pump();
      expect(selected?.categoryPk, 'cat_0');

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-280, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Category 5'), findsOneWidget);
    },
  );
}

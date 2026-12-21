// Path: test/pocket_glass_and_string_cut_test.dart
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pocket_components.dart';
import 'package:budget/core/theme/pro_style_spec.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/features/subscriptions/string_cut/cut_gesture_detector.dart';
import 'package:budget/features/subscriptions/string_cut/fall_simulation.dart';
import 'package:budget/features/subscriptions/string_cut/subscription_cancel_controller.dart';
import 'package:budget/features/subscriptions/string_cut/subscription_string_screen.dart';
import 'package:budget/features/subscriptions/string_cut/subscription_vm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProStyle, ProStyleSpec & ProTokens', () {
    test('ProStyle defaults safely to OKX for existing users', () {
      expect(ProStyle.parse(null), ProStyle.okx);
      expect(ProStyle.parse(''), ProStyle.okx);
      expect(ProStyle.parse('unknown'), ProStyle.okx);
      expect(ProStyle.parse('pocketGlass'), ProStyle.pocketGlass);
    });

    test('ProTokens.resolve maps all 4 Pro variants cleanly without altering OKX', () {
      expect(ProTokens.resolve(ProStyle.okx, Brightness.dark), ProTokens.okxDark);
      expect(ProTokens.resolve(ProStyle.okx, Brightness.light), ProTokens.okxLight);
      expect(
        ProTokens.resolve(ProStyle.pocketGlass, Brightness.light),
        ProTokens.pocketLight,
      );
      expect(
        ProTokens.resolve(ProStyle.pocketGlass, Brightness.dark),
        ProTokens.pocketDark,
      );
      expect(ProTokens.okxDark.brandLime, const Color(0xFFC3FF26));
      expect(ProTokens.pocketLight.isPocket, isTrue);
      expect(ProTokens.pocketDark.isPocket, isTrue);
      expect(ProTokens.pocketLight.bgGradientBottom, isNotNull);
    });

    test('ProTokens.lerp interpolates smoothly between OKX and Pocket Glass', () {
      final ProTokens mid =
          ProTokens.okxLight.lerp(ProTokens.pocketLight, 0.5);
      expect(mid.cardRadius, closeTo(22.0, 0.01));
      expect(mid.bgBase, isNot(equals(ProTokens.okxLight.bgBase)));
    });

    test('ProStyleSpec exposes distinct shapes & skins for OKX vs Pocket Glass', () {
      expect(ProStyleSpec.okx.iconChipShape, ProIconChipShape.roundedSquare);
      expect(ProStyleSpec.pocketGlass.iconChipShape, ProIconChipShape.circle);
      expect(ProStyleSpec.pocketGlass.glassEnabled, isTrue);
      expect(ProStyleSpec.okx.glassEnabled, isFalse);
      expect(ProStyleSpec.pocketGlass.stringCutSkin, ProStringCutSkin.pocketGlass);
    });

    test('Pocket Glass text contrast meets WCAG AA (>= 4.5:1)', () {
      double contrast(Color a, Color b) {
        final double l1 = a.computeLuminance();
        final double l2 = b.computeLuminance();
        final double bright = l1 > l2 ? l1 : l2;
        final double dark = l1 > l2 ? l2 : l1;
        return (bright + 0.05) / (dark + 0.05);
      }

      expect(
        contrast(ProTokens.pocketLight.textPrimary, ProTokens.pocketLight.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(ProTokens.pocketLight.textSecondary, ProTokens.pocketLight.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(ProTokens.pocketDark.textPrimary, ProTokens.pocketDark.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(ProTokens.pocketDark.textSecondary, ProTokens.pocketDark.surface),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('CategoryIconResolver', () {
    test('always returns a non-blank icon for known and unknown keys', () {
      final workOkx = CategoryIconResolver.resolve(
        style: ProStyle.okx,
        iconName: 'business_center',
        categoryName: 'Work',
      );
      final workPocket = CategoryIconResolver.resolve(
        style: ProStyle.pocketGlass,
        iconName: 'business_center',
        categoryName: 'Work',
      );
      final unknownPocket = CategoryIconResolver.resolve(
        style: ProStyle.pocketGlass,
        iconName: 'totally_unknown_icon_xyz',
        categoryName: 'Custom Thing',
      );

      expect(workOkx.fill, 0.0);
      expect(workPocket.fill, 1.0);
      expect(unknownPocket.fallbackInitial, 'C');
      expect(unknownPocket.icon, isNotNull);
    });
  });

  group('String-cut geometry, physics & controller', () {
    test('segmentsIntersect detects crossing and non-crossing swipes', () {
      expect(
        segmentsIntersect(
          const Offset(0, 40),
          const Offset(60, 40),
          const Offset(30, 0),
          const Offset(30, 80),
        ),
        isTrue,
      );
      expect(
        segmentsIntersect(
          const Offset(0, 40),
          const Offset(20, 40),
          const Offset(30, 0),
          const Offset(30, 80),
        ),
        isFalse,
      );
    });

    test('FallSimulation evaluates monotonically down then bounces', () {
      const sim = FallSimulation(dropDistance: 300);
      final start = sim.evaluate(0.0);
      final mid = sim.evaluate(0.5);
      final impact = sim.evaluate(0.74);
      final rebound = sim.evaluate(0.87);
      final end = sim.evaluate(1.0);

      expect(start.offsetY, 0.0);
      expect(mid.offsetY, greaterThan(start.offsetY));
      expect(impact.offsetY, closeTo(300.0, 0.1));
      expect(rebound.offsetY, lessThan(impact.offsetY));
      expect(end.offsetY, closeTo(300.0, 1.0));
    });

    test('SubscriptionCancelController never calls onConfirm on cut/restore, only confirmCancel', () async {
      final items = SubscriptionVM.sampleData().take(3).toList();
      int confirmCalls = 0;
      CancelTiming? confirmedTiming;
      final controller = SubscriptionCancelController(
        initialItems: items,
        onConfirm: (list, timing) async {
          confirmCalls++;
          confirmedTiming = timing;
        },
        onUndo: (_, __) async {},
      );

      expect(controller.hangingItems.length, 3);
      controller.markForCancel(items.first);
      expect(controller.hangingItems.length, 2);
      expect(controller.basketItems.length, 1);
      expect(confirmCalls, 0);

      controller.restoreFromBasket(items.first.id);
      expect(controller.hangingItems.length, 3);
      expect(controller.basketItems, isEmpty);
      expect(confirmCalls, 0);

      controller.markForCancel(items[0]);
      controller.markForCancel(items[1]);
      controller.setTiming(CancelTiming.today);
      final expectedSavings =
          items[0].yearlyEquivalent + items[1].yearlyEquivalent;
      expect(controller.basketYearlySavings, closeTo(expectedSavings, 0.01));

      final res = await controller.confirmCancel();
      expect(confirmCalls, 1);
      expect(confirmedTiming, CancelTiming.today);
      expect(res?.items.length, 2);
      expect(controller.hangingItems.length, 1);

      final undone = await controller.undoLastConfirm();
      expect(undone, isTrue);
      expect(controller.hangingItems.length, 3);
    });
  });

  group('Widget smoke tests', () {
    testWidgets('Pocket components render cleanly in Light & Dark', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: const [ProTokens.pocketLight],
          ),
          home: Scaffold(
            body: Column(
              children: [
                ProPillTabs<String>(
                  selected: 'm',
                  onSelected: (_) {},
                  items: const [
                    (value: 'd', label: 'Day'),
                    (value: 'm', label: 'Month'),
                  ],
                ),
                const ProHatchedProgressBar(progress: 0.65),
                const ProDonutChart(
                  centerValueText: '5.230.000 ₫',
                  segments: [
                    ProDonutSegment(value: 40),
                    ProDonutSegment(value: 35),
                  ],
                ),
                const ProBarChart(
                  labels: ['T1', 'T2'],
                  seriesValues: [
                    [10, 20],
                    [15, 12],
                    [8, 16],
                  ],
                ),
                const ProAmountText(amountText: '5.230.000 ₫'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('5.230.000 ₫'), findsNWidgets(2));
    });

    testWidgets('SubscriptionStringScreen renders hanging cards and basket', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: const [ProTokens.pocketLight],
          ),
          home: Scaffold(
            body: SubscriptionStringScreen(
              items: SubscriptionVM.sampleData().take(4).toList(),
              formatMoney: (v) => '${v.round()} ₫',
              isVi: true,
              accountBalanceText: '12.500.000 ₫',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Gói đăng ký'), findsOneWidget);
      expect(find.text('Netflix'), findsOneWidget);
      expect(find.text('Giỏ huỷ'), findsOneWidget);
    });

    testWidgets(
        'Swiping across a string cuts the card instead of scrolling when 2+ subscriptions exist',
        (WidgetTester tester) async {
      final items = SubscriptionVM.sampleData().take(4).toList();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: const [ProTokens.okxDark],
            brightness: Brightness.dark,
          ),
          home: Scaffold(
            body: SubscriptionStringScreen(
              items: items,
              formatMoney: (v) => '${v.round()} ₫',
              isVi: true,
              accountBalanceText: '12.500.000 ₫',
            ),
          ),
        ),
      );
      await tester.pump();

      final listFinder = find.byType(ListView);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: listFinder, matching: find.byType(Scrollable)).first,
      );
      final double initialScroll = scrollable.position.pixels;

      // Locate the first card's string cut area and swipe horizontally across it
      final cutFinder = find.byType(CutGestureDetector).first;
      final Rect cutRect = tester.getRect(cutFinder);
      final Offset start = Offset(cutRect.left + 8, cutRect.center.dy);
      final Offset end = Offset(cutRect.right - 8, cutRect.center.dy);

      final gesture = await tester.startGesture(start);
      await gesture.moveTo(Offset(cutRect.center.dx, cutRect.center.dy));
      await tester.pump();
      await gesture.moveTo(end);
      await tester.pump();
      await gesture.up();

      // Rack must NOT scroll while cutting the string
      expect(scrollable.position.pixels, equals(initialScroll));

      // Wait for cut animation to drop card into cancel basket
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('3 đang hoạt động'), findsOneWidget);
    });
  });
}

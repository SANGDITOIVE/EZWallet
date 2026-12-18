import 'package:budget/pages/addButton.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:budget/widgets/fab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appStateSettings = {
      'outlinedIcons': false,
      'customNavBarShortcut0': 'home',
      'customNavBarShortcut1': 'transactions',
      'customNavBarShortcut2': 'allSpending',
      'iOSEmulate': false,
      'increaseTextContrast': false,
      'materialYou': false,
      'accentSystemColor': false,
      'batterySaver': false,
      'font': 'Inter',
    };
    navBarIconsData = getNavBarIconsData();
  });

  test('inboxReview is completely removed and 4-tab symmetrical keys exist', () {
    final icons = getNavBarIconsData();
    expect(icons.containsKey('inboxReview'), isFalse);
    expect(icons['home']?.navigationIndexedStackIndex, 0);
    expect(icons['transactions']?.navigationIndexedStackIndex, 1);
    expect(icons['allSpending']?.navigationIndexedStackIndex, 7);
    expect(icons['more']?.labelShort, 'more-short');
  });

  for (final size in const [Size(320, 700), Size(360, 780), Size(390, 844)]) {
    for (final brightness in const [Brightness.light, Brightness.dark]) {
      testWidgets(
        'Liquid Glass BottomNavBar renders cleanly at ${size.width.toInt()}x${size.height.toInt()} ($brightness) and dispatches 4 tabs + center + (no Loans tab)',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final List<int> tappedPages = [];
          int quickAddCount = 0;

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness, useMaterial3: true),
              home: Scaffold(
                body: const SizedBox.expand(),
                bottomNavigationBar: BottomNavBar(
                  currentNavigationStackedIndex: 0,
                  onChanged: tappedPages.add,
                  onQuickAddPressed: () => quickAddCount++,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Center '+' button
          final plusFinder = find.byIcon(Icons.add_rounded);
          expect(plusFinder, findsOneWidget);
          await tester.tap(plusFinder);
          await tester.pumpAndSettle();
          expect(quickAddCount, 1);

          // Loans tab is NOT on the bottom bar
          expect(find.byIcon(navBarIconsData['loans']!.iconData), findsNothing);

          // Tap the other 3 tabs in order: transactions (1), allSpending (7), more (3)
          await tester.tap(find.byIcon(navBarIconsData['transactions']!.iconData));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(navBarIconsData['allSpending']!.iconData));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(navBarIconsData['more']!.iconData));
          await tester.pumpAndSettle();

          expect(tappedPages, [1, 7, 3]);
          expect(find.byType(LiquidGlassCircle), findsOneWidget);
          expect(find.byType(LiquidGlassOpticalBackdrop), findsNWidgets(2));
          expect(find.byType(BackdropFilter), findsWidgets);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final brightness in const [Brightness.light, Brightness.dark]) {
    testWidgets(
      'Liquid Glass AddFAB, FAB, and AddButton render cleanly and respond to taps ($brightness)',
      (tester) async {
        int addFabTaps = 0;
        int fabTaps = 0;
        int addButtonTaps = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness, useMaterial3: true),
            home: Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AddFAB(
                    hideOnMainNavBar: false,
                    tooltip: 'Add',
                    onTap: () => addFabTaps++,
                  ),
                  const SizedBox(height: 16),
                  FAB(
                    iconData: Icons.add_rounded,
                    tooltip: 'Custom FAB',
                    onTap: () => fabTaps++,
                  ),
                  const SizedBox(height: 16),
                  AddButton(
                    onTap: () => addButtonTaps++,
                    width: 140,
                    height: 60,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LiquidGlassCircle), findsOneWidget);
        expect(find.byType(LiquidGlassSurface), findsNWidgets(2));
        expect(find.byType(BackdropFilter), findsNWidgets(3));

        await tester.tap(find.byType(AddFAB));
        await tester.tap(find.byType(FAB));
        await tester.tap(find.byType(AddButton));
        await tester.pumpAndSettle();

        expect(addFabTaps, 1);
        expect(fabTaps, 1);
        expect(addButtonTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

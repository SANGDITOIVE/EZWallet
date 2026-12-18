import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appStateSettings = {
      'outlinedIcons': false,
      'customNavBarShortcut0': 'home',
      'customNavBarShortcut1': 'transactions',
      'customNavBarShortcut2': 'loans',
      'customNavBarShortcut3': 'allSpending',
      'iOSEmulate': false,
      'increaseTextContrast': false,
      'materialYou': false,
      'accentSystemColor': false,
      'batterySaver': false,
      'font': 'Inter',
    };
    navBarIconsData = getNavBarIconsData();
  });

  test('inboxReview is completely removed and 5-tab keys exist', () {
    final icons = getNavBarIconsData();
    expect(icons.containsKey('inboxReview'), isFalse);
    expect(icons['home']?.navigationIndexedStackIndex, 0);
    expect(icons['transactions']?.navigationIndexedStackIndex, 1);
    expect(icons['loans']?.navigationIndexedStackIndex, 17);
    expect(icons['allSpending']?.navigationIndexedStackIndex, 7);
    expect(icons['more']?.labelShort, 'more-short');
  });

  for (final size in const [Size(320, 700), Size(360, 780), Size(390, 844)]) {
    for (final brightness in const [Brightness.light, Brightness.dark]) {
      testWidgets(
        'Liquid Glass BottomNavBar renders cleanly at ${size.width.toInt()}x${size.height.toInt()} ($brightness) and dispatches 5 tabs + center +',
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

          // Tap the other 4 tabs in order: transactions (1), loans (17), allSpending (7), more (3)
          await tester.tap(find.byIcon(navBarIconsData['transactions']!.iconData));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(navBarIconsData['loans']!.iconData));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(navBarIconsData['allSpending']!.iconData));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(navBarIconsData['more']!.iconData));
          await tester.pumpAndSettle();

          expect(tappedPages, [1, 17, 7, 3]);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

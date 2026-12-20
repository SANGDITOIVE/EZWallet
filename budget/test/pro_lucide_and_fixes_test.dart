import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    appStateSettings['disableShadows'] = false;
    appStateSettings['colorTintCategoryIcon'] = false;
    appStateSettings['outlinedIcons'] = false;
    appStateSettings['materialYou'] = false;
  });

  group('Pro Lucide icons', () {
    test('All category vector icon IDs and groups map to Lucide icons', () {
      for (final CategoryVectorIconGroup g in kCategoryVectorIconGroups) {
        expect(
          kLucideCategoryIcons.containsKey(g.id),
          isTrue,
          reason: 'Missing Lucide mapping for group "${g.id}"',
        );
      }
      for (final CategoryVectorIcon icon in kCategoryVectorIcons) {
        expect(
          kLucideCategoryIcons.containsKey(icon.id),
          isTrue,
          reason: 'Missing Lucide mapping for category icon "${icon.id}"',
        );
      }
      expect(lucideNavIconForKey('home'), LucideIcons.house);
      expect(lucideNavIconForKey('transactions'), LucideIcons.walletCards);
      expect(lucideNavIconForKey('loans'), LucideIcons.handCoins);
      expect(lucideNavIconForKey('more'), LucideIcons.ellipsis);
    });

    testWidgets(
      'CategoryIcon renders Electric Lime Lucide icon in Pro Dark and Carbon Black in Pro Light',
      (WidgetTester tester) async {
        final TransactionCategory foodEmptyEmoji = TransactionCategory(
          categoryPk: 'cat_food',
          name: 'Food',
          colour: '#FF5722',
          iconName: 'mi:restaurant',
          emojiIconName: '', // empty string regression check
          dateCreated: DateTime(2026, 1, 1),
          order: 0,
          income: false,
        );

        // Pro Dark -> Electric Lime #C3FF26
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const <ThemeExtension<dynamic>>[ProTokens.dark],
            ),
            home: Scaffold(
              body: ListTile(
                leading: CategoryIcon(
                  category: foodEmptyEmoji,
                  size: 22,
                  sizePadding: 14,
                  margin: EdgeInsetsDirectional.zero,
                  noBackground: true,
                  canEditByLongPress: false,
                ),
                title: const Text('Food'),
              ),
            ),
          ),
        );
        await tester.pump();

        final Icon darkIcon = tester.widget<Icon>(find.byType(Icon));
        expect(darkIcon.icon, LucideIcons.utensils);
        expect(darkIcon.color, ProTokens.dark.brandLime);

        // Ensure ListTile title is NOT crushed to 1-char vertical wrap
        final Size titleSize = tester.getSize(find.text('Food'));
        expect(titleSize.width, greaterThan(40));

        // Pro Light -> Carbon Black #0D0E12
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light().copyWith(
              extensions: const <ThemeExtension<dynamic>>[ProTokens.light],
            ),
            home: Scaffold(
              body: ListTile(
                leading: CategoryIcon(
                  category: foodEmptyEmoji,
                  size: 22,
                  sizePadding: 14,
                  margin: EdgeInsetsDirectional.zero,
                  noBackground: true,
                  canEditByLongPress: false,
                ),
                title: const Text('Food'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Icon lightIcon = tester.widget<Icon>(find.byType(Icon));
        expect(lightIcon.icon, LucideIcons.utensils);
        expect(lightIcon.color, ProTokens.light.textPrimary);
      },
    );
  });

  group('Pro Light chart palette distinctiveness', () {
    test('All 10 Pro Light category palette colors are distinct', () {
      final List<Color> palette = ProTokens.light.categoryPalette;
      expect(palette.length, 10);
      expect(palette.toSet().length, 10);
      // Verify first 4 primary slices have clear visual separation
      for (int i = 0; i < 4; i++) {
        for (int j = i + 1; j < 4; j++) {
          final HSLColor a = HSLColor.fromColor(palette[i]);
          final HSLColor b = HSLColor.fromColor(palette[j]);
          final double hueDiff = (a.hue - b.hue).abs();
          final double minHueDiff = hueDiff > 180 ? 360 - hueDiff : hueDiff;
          final double lumDiff = (palette[i].computeLuminance() -
                  palette[j].computeLuminance())
              .abs();
          expect(
            minHueDiff >= 35 || lumDiff >= 0.15,
            isTrue,
            reason: 'Colors at index $i and $j are too similar',
          );
        }
      }
    });
  });

  group('HapticService sanity', () {
    test('Haptic.select and Haptic.snap are valid distinct moments', () {
      expect(Haptic.select, isNot(equals(Haptic.snap)));
    });
  });
}

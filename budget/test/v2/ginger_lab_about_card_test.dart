import 'dart:io';

import 'package:budget/pages/aboutPage.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appStateSettings['font'] = 'Inter';
    appStateSettings['fontSize'] = 1.0;
    appStateSettings['materialYou'] = false;
    appStateSettings['outlinedIcons'] = false;
    appStateSettings['hapticFeedback'] = false;
  });

  group('GingerLabAuthorCard', () {
    test('required Light, Dark, and cat PNG assets exist on disk', () {
      expect(File(GingerLabAuthorCard.wordmarkLightAsset).existsSync(), isTrue);
      expect(File(GingerLabAuthorCard.wordmarkDarkAsset).existsSync(), isTrue);
      expect(File(GingerLabAuthorCard.catAsset).existsSync(), isTrue);
    });

    testWidgets('uses light wordmark in light mode and dark wordmark in dark mode',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: const Scaffold(
            body: GingerLabAuthorCard(
              containerColor: Color(0xFFF2F2F0),
              isVi: true,
            ),
          ),
        ),
      );

      final lightImages = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(lightImages.length, 2);
      expect(
        (lightImages[0].image as AssetImage).assetName,
        GingerLabAuthorCard.wordmarkLightAsset,
      );
      expect(
        (lightImages[1].image as AssetImage).assetName,
        GingerLabAuthorCard.catAsset,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const Scaffold(
            body: GingerLabAuthorCard(
              containerColor: Color(0xFF1C1E22),
              isVi: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkImages = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(
        (darkImages[0].image as AssetImage).assetName,
        GingerLabAuthorCard.wordmarkDarkAsset,
      );
    });

    testWidgets('tapping pets the cat and reveals a playful whisper, then auto-hides',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: const Scaffold(
            body: GingerLabAuthorCard(
              containerColor: Color(0xFFF2F2F0),
              isVi: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.pets_rounded), findsNothing);

      await tester.tap(find.byType(GingerLabAuthorCard));
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byIcon(Icons.pets_rounded), findsOneWidget);
      expect(find.textContaining('Meow~'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 4000));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.pets_rounded), findsNothing);
    });

    testWidgets('long-pressing triggers studio info callback', (tester) async {
      bool opened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: GingerLabAuthorCard(
              containerColor: const Color(0xFFF2F2F0),
              isVi: false,
              onLongPressOverride: () => opened = true,
            ),
          ),
        ),
      );

      await tester.longPress(find.byType(GingerLabAuthorCard));
      await tester.pump();

      expect(opened, isTrue);
    });
  });
}

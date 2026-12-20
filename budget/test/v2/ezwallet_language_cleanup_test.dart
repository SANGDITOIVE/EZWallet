import 'dart:io';

import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EZwallet Language Cleanup (vi & en only)', () {
    test('supportedLocales contains only vi and en', () {
      expect(supportedLocales.keys.toList(), equals(['vi', 'en']));
      expect(supportedLocales['vi'], equals(const Locale('vi')));
      expect(supportedLocales['en'], equals(const Locale('en')));
    });

    test('supportedLanguageNames and languageDisplayFilter return vi & en labels',
        () {
      expect(supportedLanguageNames.keys.toList(), equals(['vi', 'en']));
      expect(languageDisplayFilter('vi'), equals('Tiếng Việt'));
      expect(languageDisplayFilter('en'), equals('English'));
    });

    test('assets/translations/generated contains only en.json and vi.json', () {
      final dir = Directory('assets/translations/generated');
      final files = dir
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toList()
        ..sort();
      expect(files, equals(['en.json', 'vi.json']));
      expect(File('assets/static/language-names.json').existsSync(), isFalse);
      expect(File('assets/translations/translations.csv').existsSync(), isFalse);
    });

    test('fallbackFontLocales contains only vi', () {
      expect(fallbackFontLocales, equals({'vi'}));
    });

    test('iOS Info.plist CFBundleLocalizations lists only vi and en', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      final match = RegExp(
        r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(plist);
      expect(match, isNotNull);
      final locales = RegExp(r'<string>(.*?)</string>')
          .allMatches(match!.group(1)!)
          .map((m) => m.group(1))
          .toList();
      expect(locales, equals(['vi', 'en']));
    });
  });
}

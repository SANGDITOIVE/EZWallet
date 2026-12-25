import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PluginThemeBridge', () {
    test('maps all 4 Pro variants to CSS variables and base UI kit', () {
      final variants = <String, ProTokens>{
        'okxDark': ProTokens.okxDark,
        'okxLight': ProTokens.okxLight,
        'pocketLight': ProTokens.pocketLight,
        'pocketDark': ProTokens.pocketDark,
      };

      for (final entry in variants.entries) {
        final snap = PluginThemeBridge.fromProTokens(entry.value);
        final css = snap.buildInjectedCss();
        final ctx = snap.toContextMap();

        expect(snap.isPro, isTrue, reason: entry.key);
        expect(snap.isDark, equals(entry.value.isDark), reason: entry.key);
        expect(snap.bgColorArgb, equals(entry.value.bgBase.value),
            reason: entry.key);
        expect(ctx['isPro'], isTrue, reason: entry.key);
        expect(ctx['proStyle'], equals(entry.value.style.storageKey),
            reason: entry.key);
        expect(ctx['themeMode'], equals(entry.value.isDark ? 'dark' : 'light'),
            reason: entry.key);
        expect(ctx['tokens'], isA<Map<String, String>>(), reason: entry.key);

        expect(css, contains('--ez-bg:'), reason: entry.key);
        expect(css, contains('--ez-surface:'), reason: entry.key);
        expect(css, contains('--ez-pill-bg:'), reason: entry.key);
        expect(css, contains('--ez-income:'), reason: entry.key);
        expect(css, contains('--ez-expense:'), reason: entry.key);
        expect(css, contains('.ez-hero'), reason: entry.key);
        expect(css, contains('.ez-list'), reason: entry.key);
        expect(css, contains('.ez-num'), reason: entry.key);
        expect(css, contains('tabular-nums'), reason: entry.key);
        expect(css, contains('.ez-segmented'), reason: entry.key);
        expect(css, contains('.ez-btn-primary'), reason: entry.key);
      }
    });

    test('falls back cleanly for Classic AppThemeTokens', () {
      final classic = AppThemeTokens.solid(
        brightness: Brightness.dark,
        accentColor: const Color(0xFF4F46E5),
      );
      final theme = ThemeData.dark().copyWith(
        extensions: <ThemeExtension<dynamic>>[classic],
      );
      final snap = PluginThemeBridge.fromTheme(theme);

      expect(snap.isPro, isFalse);
      expect(snap.proStyle, equals('classic'));
      expect(snap.isDark, isTrue);
      expect(snap.bgColorArgb, equals(classic.bgBase.value));
      expect(snap.buildInjectedCss(), contains('--ez-accent:'));
    });

    test('falls back cleanly for plain ColorScheme without extensions', () {
      final theme = ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      );
      final snap = PluginThemeBridge.fromTheme(theme);
      expect(snap.isPro, isFalse);
      expect(snap.isDark, isFalse);
      expect(snap.buildInjectedCss(), contains('--ez-bg:'));
    });

    test('escapes closing style tags defensively', () {
      final escaped =
          PluginThemeSnapshot.sanitizeCss('body{content:"</STYLE>"}');
      expect(escaped.toLowerCase().contains('</style'), isFalse);
      expect(escaped, contains(r'<\/style'));
    });
  });
}

import 'package:budget/colors.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appStateSettings = {
      'theme': 'system',
      'accentColor': toHexString(const Color(0xFF0075DE)),
      'accentSystemColor': false,
      'materialYou': false,
      'forceFullDarkBackground': false,
      'appBackgroundTheme': 'none',
    };
  });

  test('Gallery exposes all 5 SenUI themes with unique keys and shaders', () {
    expect(AppBackgroundThemes.gallery.length, 5);
    final keys = AppBackgroundThemes.gallery.map((e) => e.storageKey).toSet();
    final shaders =
        AppBackgroundThemes.gallery.map((e) => e.shaderAsset).toSet();
    expect(keys, {
      'aurora',
      'lightRays',
      'grainGradient',
      'ditherGradient',
      'leafShade',
    });
    expect(shaders.length, 5);
  });

  test('Solid color mode updates light and dark color schemes synchronously',
      () {
    const customGreen = Color(0xFF16A34A);
    appStateSettings['appBackgroundTheme'] = 'none';
    appStateSettings['accentColor'] = toHexString(customGreen);

    expect(AppBackgroundThemes.hasActiveBackground, isFalse);
    final lightScheme = getColorScheme(Brightness.light);
    expect(lightScheme.primary.value, customGreen.value);
    expect(getEffectiveAccentColor(Brightness.light).value, customGreen.value);
    expect(getEffectiveAccentColor(Brightness.dark).value, customGreen.value);
  });

  test('Selecting a background theme overrides solid color with theme tone',
      () {
    const customRed = Color(0xFFE11D48);
    appStateSettings['accentColor'] = toHexString(customRed);

    for (final spec in AppBackgroundThemes.gallery) {
      appStateSettings['appBackgroundTheme'] = spec.storageKey;
      expect(AppBackgroundThemes.hasActiveBackground, isTrue);
      expect(AppBackgroundThemes.activeId, spec.id);

      final lightScheme = getColorScheme(Brightness.light);
      expect(lightScheme.primary.value, spec.accentLight.value);
      expect(
        getEffectiveAccentColor(Brightness.dark).value,
        spec.accentDark.value,
      );
    }
  });
}

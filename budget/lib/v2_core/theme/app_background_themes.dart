import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';

/// Identifies the active app background theme.
/// [none] represents Solid Color mode (no shader background).
enum AppBackgroundThemeId {
  none,
  aurora,
  lightRays,
  grainGradient,
  ditherGradient,
  leafShade,
}

@immutable
class AppBackgroundThemeSpec {
  final AppBackgroundThemeId id;
  final String storageKey;
  final String nameVi;
  final String nameEn;
  final String shaderAsset;
  final Color accentLight;
  final Color accentDark;
  final double loopSeconds;
  final double darkModeDimOpacity;
  final List<Color> fallbackColors;

  const AppBackgroundThemeSpec({
    required this.id,
    required this.storageKey,
    required this.nameVi,
    required this.nameEn,
    required this.shaderAsset,
    required this.accentLight,
    required this.accentDark,
    required this.loopSeconds,
    required this.darkModeDimOpacity,
    required this.fallbackColors,
  });

  String displayName({required bool isVi}) => isVi ? nameVi : nameEn;

  Color accentForBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? accentDark : accentLight;
}

class AppBackgroundThemes {
  const AppBackgroundThemes._();

  static const String settingKey = 'appBackgroundTheme';

  static const AppBackgroundThemeSpec aurora = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.aurora,
    storageKey: 'aurora',
    nameVi: 'Cực quang',
    nameEn: 'Aurora Glow',
    shaderAsset: 'shaders/sen_aurora.frag',
    accentLight: Color(0xFF129A85),
    accentDark: Color(0xFF3CF0A0),
    loopSeconds: 12.0,
    darkModeDimOpacity: 0.16,
    fallbackColors: [
      Color(0xFF05080F),
      Color(0xFF6B4DFF),
      Color(0xFF1FB8C9),
      Color(0xFF3CF0A0),
    ],
  );

  static const AppBackgroundThemeSpec lightRays = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.lightRays,
    storageKey: 'lightRays',
    nameVi: 'Tia nắng',
    nameEn: 'Light Rays',
    shaderAsset: 'shaders/sen_light_rays.frag',
    accentLight: Color(0xFFC27B24),
    accentDark: Color(0xFFFFB86C),
    loopSeconds: 14.0,
    darkModeDimOpacity: 0.34,
    fallbackColors: [
      Color(0xFFFFF6E0),
      Color(0xFFFFD9A0),
      Color(0xFFFF9F6E),
      Color(0xFF0B1220),
    ],
  );

  static const AppBackgroundThemeSpec grainGradient = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.grainGradient,
    storageKey: 'grainGradient',
    nameVi: 'Hoàng hôn',
    nameEn: 'Grainy Gradient',
    shaderAsset: 'shaders/sen_grain_gradient.frag',
    accentLight: Color(0xFF7B5EA7),
    accentDark: Color(0xFFF8A46B),
    loopSeconds: 12.0,
    darkModeDimOpacity: 0.32,
    fallbackColors: [
      Color(0xFFFDE2C4),
      Color(0xFFF8A46B),
      Color(0xFF7B5EA7),
      Color(0xFF1D2B64),
    ],
  );

  static const AppBackgroundThemeSpec ditherGradient = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.ditherGradient,
    storageKey: 'ditherGradient',
    nameVi: 'Retro Dither',
    nameEn: 'Dither Gradient',
    shaderAsset: 'shaders/sen_dither_gradient.frag',
    accentLight: Color(0xFFD63B82),
    accentDark: Color(0xFFFF6FA5),
    loopSeconds: 14.0,
    darkModeDimOpacity: 0.34,
    fallbackColors: [
      Color(0xFF4B2FD1),
      Color(0xFFFF6FA5),
      Color(0xFFFFE7C2),
      Color(0xFF14102A),
    ],
  );

  static const AppBackgroundThemeSpec leafShade = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.leafShade,
    storageKey: 'leafShade',
    nameVi: 'Bóng lá',
    nameEn: 'Leaf Wall',
    shaderAsset: 'shaders/sen_leaf_shade.frag',
    accentLight: Color(0xFF9C7228),
    accentDark: Color(0xFFEFC66B),
    loopSeconds: 10.0,
    darkModeDimOpacity: 0.36,
    fallbackColors: [
      Color(0xFFEFC66B),
      Color(0xFFB58A48),
      Color(0xFF8A6544),
    ],
  );

  static const List<AppBackgroundThemeSpec> gallery = [
    aurora,
    lightRays,
    grainGradient,
    ditherGradient,
    leafShade,
  ];

  static AppBackgroundThemeId parseId(dynamic raw) {
    final String key = (raw ?? 'none').toString().trim();
    for (final spec in gallery) {
      if (spec.storageKey == key) return spec.id;
    }
    return AppBackgroundThemeId.none;
  }

  static AppBackgroundThemeSpec? specForId(AppBackgroundThemeId id) {
    for (final spec in gallery) {
      if (spec.id == id) return spec;
    }
    return null;
  }

  static AppBackgroundThemeId get activeId =>
      parseId(appStateSettings[settingKey]);

  static AppBackgroundThemeSpec? get activeSpec => specForId(activeId);

  static bool get hasActiveBackground => activeId != AppBackgroundThemeId.none;

  /// Resolves the effective native accent color for the app.
  /// - When a gallery background theme is active, its signature tone overrides
  ///   any solid color choice so all native UI stays in harmony with the theme.
  /// - When in solid color mode (`none`), uses the user's chosen `accentColor`.
  static Color resolveEffectiveAccentColor({
    required Brightness brightness,
    required Color fallbackSolidColor,
  }) {
    final spec = activeSpec;
    if (spec != null) {
      return spec.accentForBrightness(brightness);
    }
    return fallbackSolidColor;
  }
}

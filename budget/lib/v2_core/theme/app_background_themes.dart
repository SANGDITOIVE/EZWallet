import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:flutter/material.dart';

/// Identifies the active app background theme.
/// [none] represents Solid Color mode (no ambient blobs/gradient).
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
  final AppThemeTokens tokens;

  const AppBackgroundThemeSpec({
    required this.id,
    required this.storageKey,
    required this.nameVi,
    required this.nameEn,
    required this.tokens,
  });

  String displayName({required bool isVi}) => isVi ? nameVi : nameEn;

  Brightness get brightness => tokens.statusBarBrightness;
}

class AppBackgroundThemes {
  const AppBackgroundThemes._();

  static const String settingKey = 'appBackgroundTheme';

  /// 1. Cực quang (Aurora) — Deep Navy Dark (`#0E1424 -> #161C2E`)
  static const AppBackgroundThemeSpec aurora = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.aurora,
    storageKey: 'aurora',
    nameVi: 'Cực quang',
    nameEn: 'Aurora',
    tokens: AppThemeTokens(
      bgBase: Color(0xFF0E1424),
      bgGradientStops: [
        Color(0xFF0E1424),
        Color(0xFF12182A),
        Color(0xFF161C2E),
      ],
      blobColors: [
        Color(0x281FB8C9), // top-right aurora cyan (opacity ~0.16)
        Color(0x213CF0A0), // bottom-left aurora mint (opacity ~0.13)
      ],
      surface: Color(0xE61A2033), // #1A2033 @ 0.90
      surfaceAlt: Color(0xFF222940),
      textPrimary: Color(0xFFF3F6FC),
      textSecondary: Color(0xFFA5B1C8),
      accent: Color(0xFF3CE3B4),
      income: Color(0xFF34D399),
      expense: Color(0xFFFB7185),
      divider: Color(0x14FFFFFF),
      statusBarBrightness: Brightness.dark,
    ),
  );

  /// 2. Tia nắng (Warm Champagne / Sand) — Calm warm ivory/sand without sunbeams
  static const AppBackgroundThemeSpec lightRays = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.lightRays,
    storageKey: 'lightRays',
    nameVi: 'Tia nắng',
    nameEn: 'Champagne',
    tokens: AppThemeTokens(
      bgBase: Color(0xFFFAF6ED),
      bgGradientStops: [
        Color(0xFFFCF9F2),
        Color(0xFFF7F1E2),
        Color(0xFFF2E9D6),
      ],
      blobColors: [
        Color(0x33E7C475), // top-right warm champagne (opacity 0.20)
        Color(0x24DDAE5A), // bottom-left soft sand gold (opacity 0.14)
      ],
      surface: Color(0xEBFFFDF8), // warm ivory @ 0.92
      surfaceAlt: Color(0xFFF3ECDC),
      textPrimary: Color(0xFF1C1913),
      textSecondary: Color(0xFF5D5547),
      accent: Color(0xFF965D00),
      income: Color(0xFF157A3D),
      expense: Color(0xFFC82323),
      divider: Color(0x141C1913),
      statusBarBrightness: Brightness.light,
    ),
  );

  /// 3. Bóng lá (Mint / Sage Teal) — Calm botanical mint paper
  static const AppBackgroundThemeSpec leafShade = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.leafShade,
    storageKey: 'leafShade',
    nameVi: 'Bóng lá',
    nameEn: 'Mint Sage',
    tokens: AppThemeTokens(
      bgBase: Color(0xFFF2F8F5),
      bgGradientStops: [
        Color(0xFFF5FBF8),
        Color(0xFFECF5F0),
        Color(0xFFE4EFEA),
      ],
      blobColors: [
        Color(0x2B4BB596), // top-right soft teal (opacity ~0.17)
        Color(0x2172C9AF), // bottom-left mint sage (opacity ~0.13)
      ],
      surface: Color(0xEBFCFFFE), // @ 0.92
      surfaceAlt: Color(0xFFE6F1EC),
      textPrimary: Color(0xFF11211B),
      textSecondary: Color(0xFF476057),
      accent: Color(0xFF0C755B),
      income: Color(0xFF14783B),
      expense: Color(0xFFC62828),
      divider: Color(0x1411211B),
      statusBarBrightness: Brightness.light,
    ),
  );

  /// 4. Hoàng hôn (Warm Apricot / Sunset Linen) — Gentle warm coral-blush paper
  static const AppBackgroundThemeSpec grainGradient = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.grainGradient,
    storageKey: 'grainGradient',
    nameVi: 'Hoàng hôn',
    nameEn: 'Warm Sunset',
    tokens: AppThemeTokens(
      bgBase: Color(0xFFFAF4F0),
      bgGradientStops: [
        Color(0xFFFCF8F5),
        Color(0xFFF7EEE8),
        Color(0xFFF2E5DD),
      ],
      blobColors: [
        Color(0x2EE69473), // top-right soft apricot (opacity ~0.18)
        Color(0x24BE92D4), // bottom-left dusk mauve (opacity ~0.14)
      ],
      surface: Color(0xEBFFFDFB), // @ 0.92
      surfaceAlt: Color(0xFFF4E9E2),
      textPrimary: Color(0xFF211714),
      textSecondary: Color(0xFF66534D),
      accent: Color(0xFFB34729),
      income: Color(0xFF157A3D),
      expense: Color(0xFFC42020),
      divider: Color(0x14211714),
      statusBarBrightness: Brightness.light,
    ),
  );

  /// 5. Retro Dither (Soft Lavender Mist) — Quiet pastel indigo-lavender paper
  static const AppBackgroundThemeSpec ditherGradient = AppBackgroundThemeSpec(
    id: AppBackgroundThemeId.ditherGradient,
    storageKey: 'ditherGradient',
    nameVi: 'Retro Dither',
    nameEn: 'Lavender Mist',
    tokens: AppThemeTokens(
      bgBase: Color(0xFFF5F4FA),
      bgGradientStops: [
        Color(0xFFF8F7FC),
        Color(0xFFEFEDF7),
        Color(0xFFE8E4F3),
      ],
      blobColors: [
        Color(0x298C7AE6), // top-right soft indigo-lavender (opacity ~0.16)
        Color(0x21DF82B5), // bottom-left muted rose mist (opacity ~0.13)
      ],
      surface: Color(0xEBFDFCFF), // @ 0.92
      surfaceAlt: Color(0xFFECE9F6),
      textPrimary: Color(0xFF191625),
      textSecondary: Color(0xFF58526C),
      accent: Color(0xFF5E3FD9),
      income: Color(0xFF157A3D),
      expense: Color(0xFFC62222),
      divider: Color(0x14191625),
      statusBarBrightness: Brightness.light,
    ),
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

  /// Resolves the active [AppThemeTokens] for the given [brightness] and
  /// user solid [fallbackSolidColor].
  static AppThemeTokens resolveTokens({
    required Brightness brightness,
    required Color fallbackSolidColor,
    bool forceFullDark = false,
  }) {
    final spec = activeSpec;
    if (spec != null) {
      return spec.tokens;
    }
    return AppThemeTokens.solid(
      brightness: brightness,
      accentColor: fallbackSolidColor,
      forceFullDark: forceFullDark,
    );
  }

  /// Resolves the effective native accent color for the app.
  static Color resolveEffectiveAccentColor({
    required Brightness brightness,
    required Color fallbackSolidColor,
  }) {
    final spec = activeSpec;
    if (spec != null) {
      return spec.tokens.accent;
    }
    return fallbackSolidColor;
  }
}

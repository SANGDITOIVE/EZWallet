import 'package:budget/core/theme/app_style.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/splash_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppIconId {
  classicBlue('classic_blue'),
  obsidianLime('obsidian_lime'),
  frostedPastel('frosted_pastel'),
  midnightNeon('midnight_neon');

  final String storageKey;
  const AppIconId(this.storageKey);

  static AppIconId parse(Object? raw) {
    final value = raw?.toString();
    for (final id in AppIconId.values) {
      if (id.storageKey == value) return id;
    }
    return AppIconId.classicBlue;
  }
}

class AppIconPreset {
  final AppIconId id;
  final String assetPath;
  final String titleVi;
  final String titleEn;
  final String subtitleVi;
  final String subtitleEn;
  final Color primaryColor;
  final Color previewBgColor;
  final bool isLightIntro;
  final SplashColorsConfig splashColors;
  final SplashVisualAccent? visualAccent;

  const AppIconPreset({
    required this.id,
    required this.assetPath,
    required this.titleVi,
    required this.titleEn,
    required this.subtitleVi,
    required this.subtitleEn,
    required this.primaryColor,
    required this.previewBgColor,
    required this.isLightIntro,
    required this.splashColors,
    this.visualAccent,
  });

  String title({required bool isVi}) => isVi ? titleVi : titleEn;
  String subtitle({required bool isVi}) => isVi ? subtitleVi : subtitleEn;
}

abstract final class AppIconPresets {
  static const AppIconPreset classicBlue = AppIconPreset(
    id: AppIconId.classicBlue,
    assetPath: 'assets/icon/icon_classic_blue.png',
    titleVi: 'Xanh Classic',
    titleEn: 'Classic Blue',
    subtitleVi: 'Bản làm lại 3D',
    subtitleEn: '3D remake',
    primaryColor: Color(0xFF4F8FF5),
    previewBgColor: Color(0xFF93B6FB),
    isLightIntro: false,
    splashColors: SplashColorsConfig(
      appBg: Color(0xFFF4F7FD),
      bgBase: Color(0xFF2F66BE),
      bgGlow: Color(0xFF6CA7F3),
      bgAfterglow: Color(0xFFFFFFFF),
      dropShadow: Color(0xFF0F2F66),
      iconBg: Color(0xFF96BEF4),
      walletBody: Color(0xFFBFD8FA),
      walletCavity: Color(0xFF5683C0),
      layerShadow: Color(0xFF4E7BB8),
      walletBottomHighlight: Color(0xFFE5F0FF),
      frontPocket: Color(0xFFC2D9F8),
      frontPocketTopRim: Color(0xFFE5F0FF),
      cards: <Color>[
        Color(0xFF4587E5),
        Color(0xFF5A96EE),
        Color(0xFF74ABF5),
        Color(0xFF9AC2F9),
      ],
      rainbow: <Color>[
        Color(0xFF7B61FF),
        Color(0xFF3D8BFF),
        Color(0xFF3DDCFF),
        Color(0xFF5CF2B0),
        Color(0xFFFFE27A),
        Color(0xFFFF9F6B),
        Color(0xFFFF6FA8),
      ],
      beamLeadingHighlight: Color(0xFFFFFFFF),
    ),
    visualAccent: SplashVisualAccent(
      iconBgGradient: <Color>[Color(0xFFAACAFD), Color(0xFF7AA0F6)],
      pocketGradient: <Color>[Color(0xFFD5E6FF), Color(0xFFB5D0F8)],
      lightSystemIcons: false,
      rainbowBlendMode: BlendMode.screen,
    ),
  );

  static const AppIconPreset obsidianLime = AppIconPreset(
    id: AppIconId.obsidianLime,
    assetPath: 'assets/icon/icon_obsidian_lime.png',
    titleVi: 'Obsidian Lime',
    titleEn: 'Obsidian Lime',
    subtitleVi: 'Đen · Neon chanh',
    subtitleEn: 'Dark · Acid lime',
    primaryColor: Color(0xFFC7FE29),
    previewBgColor: Color(0xFF14161A),
    isLightIntro: false,
    splashColors: SplashColorsConfig(
      appBg: Color(0xFF0A0B0D),
      bgBase: Color(0xFF0D0E12),
      bgGlow: Color(0xFF7FA61B),
      bgAfterglow: Color(0xFFC7FE29),
      dropShadow: Color(0xFF000000),
      iconBg: Color(0xFF191B20),
      walletBody: Color(0xFF282B31),
      walletCavity: Color(0xFF111316),
      layerShadow: Color(0xFF050608),
      walletBottomHighlight: Color(0xFF525864),
      frontPocket: Color(0xFF1E2127),
      frontPocketTopRim: Color(0xFF666D7A),
      cards: <Color>[
        Color(0xFF3A4414),
        Color(0xFF5D6E1C),
        Color(0xFF8FB822),
        Color(0xFFC7FE29),
      ],
      rainbow: <Color>[
        Color(0xFF1E3A08),
        Color(0xFF4D7C0F),
        Color(0xFF84CC16),
        Color(0xFFC7FE29),
        Color(0xFFE6FF70),
        Color(0xFFA3E635),
        Color(0xFF4ADE80),
      ],
      beamLeadingHighlight: Color(0xFFF2FFD1),
    ),
    visualAccent: SplashVisualAccent(
      iconBgGradient: <Color>[Color(0xFF2D2E32), Color(0xFF0A0B0D)],
      pocketGradient: <Color>[Color(0xFF2A2E2E), Color(0xFF121417)],
      frontCardGlowColor: Color(0xFFC7FE29),
      frontCardGlowIndex: 3,
      lightSystemIcons: false,
      rainbowBlendMode: BlendMode.screen,
      rainbowMaxOpacity: 0.42,
    ),
  );

  static const AppIconPreset frostedPastel = AppIconPreset(
    id: AppIconId.frostedPastel,
    assetPath: 'assets/icon/icon_frosted_pastel.png',
    titleVi: 'Pocket Glass',
    titleEn: 'Pocket Glass',
    subtitleVi: 'Kính mờ · Pastel',
    subtitleEn: 'Frosted · Pastel',
    primaryColor: Color(0xFFD99BCC),
    previewBgColor: Color(0xFFEFE9ED),
    isLightIntro: true,
    splashColors: SplashColorsConfig(
      appBg: Color(0xFFF7F2F7),
      bgBase: Color(0xFFEDE4EC),
      bgGlow: Color(0xFFE5B8DF),
      bgAfterglow: Color(0xFFFFFFFF),
      dropShadow: Color(0xFFA48BAC),
      iconBg: Color(0xFFF3ECF1),
      walletBody: Color(0xFFE8DFE8),
      walletCavity: Color(0xFFCBBFD0),
      layerShadow: Color(0xFFBDACC5),
      walletBottomHighlight: Color(0xFFFFFFFF),
      frontPocket: Color(0xFFEDE2EC),
      frontPocketTopRim: Color(0xFFFFFFFF),
      cards: <Color>[
        Color(0xFFB598FF),
        Color(0xFF8CCBF4),
        Color(0xFFDF99D0),
        Color(0xFFFF9A8B),
      ],
      rainbow: <Color>[
        Color(0xFFA78BFA),
        Color(0xFF81C6F8),
        Color(0xFFC4B5FD),
        Color(0xFFF0A6D4),
        Color(0xFFFFAF9C),
        Color(0xFFFDA4AF),
        Color(0xFFC084FC),
      ],
      beamLeadingHighlight: Color(0xFFFFFFFF),
    ),
    visualAccent: SplashVisualAccent(
      iconBgGradient: <Color>[Color(0xFFF4EFF3), Color(0xFFE3DCE3)],
      pocketGradient: <Color>[Color(0xFFE7DAF3), Color(0xFFF4CFD1)],
      cardGradients: <List<Color>>[
        <Color>[Color(0xFFA993FF), Color(0xFFFF9B8D)],
        <Color>[Color(0xFF87CCF6), Color(0xFF98D4FA)],
        <Color>[Color(0xFFB395FF), Color(0xFFFF9589)],
        <Color>[Color(0xFFB293FF), Color(0xFFFFA096)],
      ],
      lightSystemIcons: true,
      rainbowBlendMode: BlendMode.srcOver,
      rainbowMaxOpacity: 0.28,
    ),
  );

  static const AppIconPreset midnightNeon = AppIconPreset(
    id: AppIconId.midnightNeon,
    assetPath: 'assets/icon/icon_midnight_neon.png',
    titleVi: 'Midnight Neon',
    titleEn: 'Midnight Neon',
    subtitleVi: 'Kính đêm · Đa sắc',
    subtitleEn: 'Midnight · Neon',
    primaryColor: Color(0xFF28E0FF),
    previewBgColor: Color(0xFF0A0C26),
    isLightIntro: false,
    splashColors: SplashColorsConfig(
      appBg: Color(0xFF06081D),
      bgBase: Color(0xFF05071B),
      bgGlow: Color(0xFF311B6B),
      bgAfterglow: Color(0xFF2CE3FF),
      dropShadow: Color(0xFF000000),
      iconBg: Color(0xFF090C28),
      walletBody: Color(0xFF10132C),
      walletCavity: Color(0xFF040510),
      layerShadow: Color(0xFF000000),
      walletBottomHighlight: Color(0xFF7D6EB8),
      frontPocket: Color(0xFF070912),
      frontPocketTopRim: Color(0xFF9AEBFF),
      cards: <Color>[
        Color(0xFF0D1426),
        Color(0xFF160B24),
        Color(0xFF081829),
        Color(0xFF0B1424),
      ],
      rainbow: <Color>[
        Color(0xFF4F46E5),
        Color(0xFF22D3EE),
        Color(0xFF38BDF8),
        Color(0xFFC2FF66),
        Color(0xFFFF45C6),
        Color(0xFFE879F9),
        Color(0xFF8B5CF6),
      ],
      beamLeadingHighlight: Color(0xFFE0FAFF),
    ),
    visualAccent: SplashVisualAccent(
      iconBgGradient: <Color>[Color(0xFF040A24), Color(0xFF170E3B)],
      pocketGradient: <Color>[Color(0xFF131524), Color(0xFF02030A)],
      cardRimColors: <Color>[
        Color(0xFFC2FF66),
        Color(0xFFFF45C6),
        Color(0xFF28E0FF),
        Color(0xFF5CE1FF),
      ],
      cardRimWidth: 1.7,
      frontCardGlowColor: Color(0xFF28E0FF),
      frontCardGlowIndex: 2,
      lightSystemIcons: false,
      rainbowBlendMode: BlendMode.screen,
      rainbowMaxOpacity: 0.48,
    ),
  );

  static const List<AppIconPreset> all = <AppIconPreset>[
    classicBlue,
    obsidianLime,
    frostedPastel,
    midnightNeon,
  ];

  static AppIconPreset forId(AppIconId id) {
    for (final preset in all) {
      if (preset.id == id) return preset;
    }
    return classicBlue;
  }

  static AppIconPreset parse(Object? raw) => forId(AppIconId.parse(raw));
}

class AppIconService {
  static const String settingKey = ProSettingKeys.appIcon;
  static const String fastPrefsKey = 'ezwallet_app_icon_id';
  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/v2_app_icon');

  static bool get supportsDynamicNativeSwitch =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static AppIconId activeIdFromPrefs(SharedPreferences? prefs) {
    if (prefs == null) return AppIconId.classicBlue;
    final fast = prefs.getString(fastPrefsKey);
    if (fast != null && fast.isNotEmpty) {
      return AppIconId.parse(fast);
    }
    return AppIconId.parse(appStateSettings[settingKey]);
  }

  static AppIconId get activeId =>
      AppIconId.parse(appStateSettings[settingKey]);

  static AppIconPreset get activePreset => AppIconPresets.forId(activeId);

  /// Applies the chosen icon's palette and visual effects onto [base].
  static SplashConfig resolveSplashConfig(
    SplashConfig base,
    AppIconPreset preset,
  ) {
    final palette = preset.splashColors;
    final updatedLayers = <SplashCardLayerConfig>[
      for (var i = 0; i < base.cardLayers.length; i++)
        base.cardLayers[i].copyWith(
          color: i < palette.cards.length
              ? palette.cards[i]
              : base.cardLayers[i].color,
        ),
    ];
    return base.copyWith(
      colors: palette,
      cardLayers: updatedLayers,
      visualAccent: preset.visualAccent,
    );
  }

  /// Persists the chosen icon and swaps the Android launcher alias safely.
  /// Returns `true` if the native launcher icon switch succeeded (or is N/A).
  static Future<bool> applyAppIcon(AppIconId id) async {
    try {
      await sharedPreferences.setString(fastPrefsKey, id.storageKey);
    } catch (_) {
      // Ignore in unit tests before sharedPreferences is initialized.
    }

    await updateSettings(
      settingKey,
      id.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );

    if (!supportsDynamicNativeSwitch) {
      return true;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'setAppIcon',
        <String, dynamic>{'iconId': id.storageKey},
      );
      return result ?? false;
    } catch (e) {
      debugPrint('Failed to switch Android app icon: $e');
      return false;
    }
  }
}

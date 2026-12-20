// Path: lib/core/theme/app_style.dart
import 'package:flutter/material.dart';

import '../haptics/haptic_service.dart';

/// Hai phong cách giao diện độc lập của EZWallet.
/// - [classic]: giữ nguyên toàn bộ 5 theme nền + màu tĩnh hiện có.
/// - [pro]: diện mạo Pro (OKX hoặc Pocket Glass), tách biệt khỏi 5 nền Classic.
enum AppStyle {
  classic('classic'),
  pro('pro');

  const AppStyle(this.storageKey);
  final String storageKey;

  static AppStyle parse(Object? raw) {
    final String value = raw?.toString() ?? '';
    return value == pro.storageKey ? AppStyle.pro : AppStyle.classic;
  }
}

/// Phong cách con bên trong Pro Theme.
/// - [okx]: mặc định hiện hành (đen sâu + Electric Lime).
/// - [pocketGlass]: phong cách kính mờ pastel ấm + điểm nhấn đen pill.
enum ProStyle {
  okx('okx'),
  pocketGlass('pocketGlass');

  const ProStyle(this.storageKey);
  final String storageKey;

  static ProStyle parse(Object? raw) {
    final String value = raw?.toString() ?? '';
    return value == pocketGlass.storageKey
        ? ProStyle.pocketGlass
        : ProStyle.okx;
  }
}

/// Chế độ sáng/tối dành cho Pro Theme (Hệ thống / Sáng / Tối).
enum AppBrightness {
  system('system'),
  light('light'),
  dark('dark');

  const AppBrightness(this.storageKey);
  final String storageKey;

  ThemeMode toThemeMode() {
    switch (this) {
      case AppBrightness.light:
        return ThemeMode.light;
      case AppBrightness.dark:
        return ThemeMode.dark;
      case AppBrightness.system:
        return ThemeMode.system;
    }
  }

  static AppBrightness parse(Object? raw) {
    switch (raw?.toString()) {
      case 'light':
        return AppBrightness.light;
      case 'dark':
        return AppBrightness.dark;
      default:
        return AppBrightness.system;
    }
  }
}

/// Các khóa lưu bền vững trong `appStateSettings` / `SharedPreferences`.
/// Không đụng schema Drift DB chính.
abstract final class ProSettingKeys {
  static const String appStyle = 'appStyle';
  static const String proStyle = 'proStyle';
  static const String appBrightness = 'appBrightness';
  static const String proLightGlass = 'proLightGlass';
  static const String subscriptionsStringCut = 'subscriptionsStringCut';
  static const String appIcon = 'appIcon';
  static const String motionEnabled = 'proMotionEnabled';
  static const String hapticsEnabled = 'proHapticsEnabled';
  static const String hapticIntensity = 'proHapticIntensity';
  static const String hapticsPromptDismissed = 'proHapticsPromptDismissed';
  static const String hapticsMigratedV1 = 'proHapticsMigratedV1';

  /// 4 khóa rung cũ dùng để migrate một lần cho người dùng hiện tại.
  static const List<String> legacyHapticKeys = <String>[
    'numberPadHapticFeedback',
    'savingHapticFeedback',
    'closeNavigationHapticFeedback',
    'tabNavigationHapticFeedback',
  ];

  static HapticIntensity parseIntensity(Object? raw) {
    switch (raw?.toString()) {
      case 'off':
        return HapticIntensity.off;
      case 'light':
        return HapticIntensity.light;
      case 'strong':
        return HapticIntensity.strong;
      default:
        return HapticIntensity.normal;
    }
  }

  static String intensityStorageKey(HapticIntensity intensity) {
    switch (intensity) {
      case HapticIntensity.off:
        return 'off';
      case HapticIntensity.light:
        return 'light';
      case HapticIntensity.normal:
        return 'normal';
      case HapticIntensity.strong:
        return 'strong';
    }
  }
}

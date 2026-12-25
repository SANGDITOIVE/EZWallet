// Path: lib/core/theme/app_style.dart
import 'package:flutter/material.dart';

import '../haptics/haptic_service.dart';

/// Chế độ giao diện của EZWallet (chỉ còn Pro sau khi gỡ bỏ Classic).
enum AppStyle {
  pro('pro');

  const AppStyle(this.storageKey);
  final String storageKey;

  /// Mọi giá trị null / `'classic'` / không nhận ra đều fallback an toàn về [AppStyle.pro].
  static AppStyle parse(Object? raw) => AppStyle.pro;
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
  static const String classicRemovedMigratedV1 = 'classicRemovedMigratedV1';
  static const String classicRemovedNoticePending =
      'classicRemovedNoticePending';
  static const String classicRemovedNoticeDismissed =
      'classicRemovedNoticeDismissed';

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
      case 'normal':
        return HapticIntensity.normal;
      case 'strong':
        return HapticIntensity.strong;
      case 'light':
      default:
        return HapticIntensity.light;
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

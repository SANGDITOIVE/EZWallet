// Path: lib/core/haptics/haptic_service.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Mức cường độ rung trong Settings.
enum HapticIntensity {
  off,
  light,
  normal,
  strong,
}

/// Danh mục khoảnh khắc rung chuẩn toàn app.
/// Widget chỉ gọi qua HapticService, tuyệt đối không gọi HapticFeedback trực tiếp.
enum Haptic {
  tap,
  select,
  toggle,
  press,
  success,
  warning,
  error,
  drag,
  snap,
}

@immutable
class HapticSettings {
  const HapticSettings({
    this.enabled = true,
    this.intensity = HapticIntensity.light,
  });

  final bool enabled;
  final HapticIntensity intensity;

  bool get isActive => enabled && intensity != HapticIntensity.off;

  HapticSettings copyWith({
    bool? enabled,
    HapticIntensity? intensity,
  }) {
    return HapticSettings(
      enabled: enabled ?? this.enabled,
      intensity: intensity ?? this.intensity,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HapticSettings &&
            other.enabled == enabled &&
            other.intensity == intensity);
  }

  @override
  int get hashCode => Object.hash(enabled, intensity);
}

/// Cổng mở rộng cho native Android `VibrationEffect` (hoặc fake trong test).
abstract interface class CustomVibrationAdapter {
  Future<bool> playSuccess({required bool light});
  Future<bool> playError({required bool light});
}

/// Adapter bản địa Android dùng MethodChannel `com.sangditoive.ezwallet/haptics`
/// với `VibrationEffect` + quyền `VIBRATE` (không cần package bên ngoài).
class AndroidNativeHapticAdapter {
  const AndroidNativeHapticAdapter({
    this.channel = const MethodChannel('com.sangditoive.ezwallet/haptics'),
  });

  final MethodChannel channel;

  Future<bool> play(Haptic haptic, HapticIntensity intensity) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final bool? handled = await channel.invokeMethod<bool>(
        'play',
        <String, dynamic>{
          'type': haptic.name,
          'intensity': intensity.name,
        },
      );
      return handled == true;
    } catch (_) {
      return false;
    }
  }
}

/// Service rung duy nhất toàn app:
/// - Chống spam rung (throttle >= 40ms).
/// - Trên Android, ưu tiên `VibrationEffect` bản địa phân tách rõ Nhẹ / Chuẩn / Mạnh.
/// - Fallback `HapticFeedback.*` đầy đủ cường độ trên iOS / desktop / thiết bị thiếu vibrator.
/// - Độc lập hoàn toàn với cờ Reduce Motion.
class HapticService {
  HapticService({
    HapticSettings settings = const HapticSettings(),
    this.customVibrationAdapter,
    this.nativeAdapter = const AndroidNativeHapticAdapter(),
    this.throttle = const Duration(milliseconds: 40),
  }) : _settings = settings;

  HapticSettings _settings;
  final CustomVibrationAdapter? customVibrationAdapter;
  final AndroidNativeHapticAdapter? nativeAdapter;
  final Duration throttle;

  static HapticService instance = HapticService(
    settings: const HapticSettings(
      enabled: true,
      intensity: HapticIntensity.light,
    ),
  );

  DateTime _lastPlayed = DateTime.fromMillisecondsSinceEpoch(0);
  int _patternToken = 0;

  HapticSettings get settings => _settings;

  void updateSettings(HapticSettings next) {
    _settings = next;
  }

  /// Phát mẫu rung theo đúng bảng quy chuẩn.
  /// Độc lập với cờ Reduce Motion (chỉ kiểm tra [HapticSettings]).
  Future<void> play(Haptic haptic) async {
    if (kIsWeb || !_settings.isActive) return;

    final DateTime now = DateTime.now();
    if (now.difference(_lastPlayed) < throttle) return;
    _lastPlayed = now;

    final HapticIntensity intensity = _settings.intensity;
    final bool isLight = intensity == HapticIntensity.light;
    final bool isStrong = intensity == HapticIntensity.strong;
    final int token = ++_patternToken;

    try {
      // 1) Try native Android VibrationEffect first so light/normal/strong feel distinct.
      if (nativeAdapter != null &&
          await nativeAdapter!.play(haptic, intensity)) {
        return;
      }

      // 2) Fallback HapticFeedback / legacy custom adapter.
      switch (haptic) {
        case Haptic.select:
        case Haptic.drag:
          if (isLight) {
            await HapticFeedback.selectionClick();
          } else if (isStrong) {
            await HapticFeedback.mediumImpact();
          } else {
            await HapticFeedback.lightImpact();
          }

        case Haptic.tap:
        case Haptic.toggle:
          if (isLight) {
            await HapticFeedback.selectionClick();
          } else if (isStrong) {
            await HapticFeedback.mediumImpact();
          } else {
            await HapticFeedback.lightImpact();
          }

        case Haptic.press:
        case Haptic.snap:
        case Haptic.warning:
          if (isLight) {
            await HapticFeedback.lightImpact();
          } else if (isStrong) {
            await HapticFeedback.heavyImpact();
          } else {
            await HapticFeedback.mediumImpact();
          }

        case Haptic.success:
          if (customVibrationAdapter != null &&
              await customVibrationAdapter!.playSuccess(light: isLight)) {
            return;
          }
          await (isLight
              ? HapticFeedback.selectionClick()
              : isStrong
                  ? HapticFeedback.mediumImpact()
                  : HapticFeedback.lightImpact());
          await Future<void>.delayed(const Duration(milliseconds: 70));
          if (token != _patternToken || !_settings.isActive) return;
          await (isLight
              ? HapticFeedback.lightImpact()
              : isStrong
                  ? HapticFeedback.heavyImpact()
                  : HapticFeedback.mediumImpact());

        case Haptic.error:
          if (customVibrationAdapter != null &&
              await customVibrationAdapter!.playError(light: isLight)) {
            return;
          }
          await (isLight
              ? HapticFeedback.mediumImpact()
              : HapticFeedback.heavyImpact());
          await Future<void>.delayed(const Duration(milliseconds: 90));
          if (token != _patternToken || !_settings.isActive) return;
          await (isLight
              ? HapticFeedback.mediumImpact()
              : HapticFeedback.heavyImpact());
      }
    } catch (_) {
      // Bỏ qua lỗi platform channel trên thiết bị không có motor rung.
    }
  }
}

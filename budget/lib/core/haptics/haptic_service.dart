// Path: lib/core/haptics/haptic_service.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Mức cường độ rung trong Settings.
enum HapticIntensity {
  off,
  light,
  normal,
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
    this.intensity = HapticIntensity.normal,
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

/// Cổng mở rộng tuỳ chọn (nếu sau này tích hợp gói `vibration` cho Android
/// có custom waveform ở mẫu success/error). Mặc định fallback về HapticFeedback.
abstract interface class CustomVibrationAdapter {
  Future<bool> playSuccess({required bool light});
  Future<bool> playError({required bool light});
}

/// Service rung duy nhất toàn app:
/// - Chống spam rung (throttle >= 40ms).
/// - Tự hạ 1 bậc khi chọn cường độ Nhẹ (light).
/// - Chỉ phụ thuộc công tắc Haptics trong Settings (độc lập với Reduce Motion).
class HapticService {
  HapticService({
    HapticSettings settings = const HapticSettings(),
    this.customVibrationAdapter,
    this.throttle = const Duration(milliseconds: 40),
  }) : _settings = settings;

  HapticSettings _settings;
  final CustomVibrationAdapter? customVibrationAdapter;
  final Duration throttle;

  static HapticService instance = HapticService(
    settings: const HapticSettings(enabled: false),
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

    final bool isLight = _settings.intensity == HapticIntensity.light;
    final int token = ++_patternToken;

    try {
      switch (haptic) {
        case Haptic.select:
        case Haptic.drag:
          await HapticFeedback.selectionClick();

        case Haptic.tap:
        case Haptic.toggle:
          if (isLight) {
            await HapticFeedback.selectionClick();
          } else {
            await HapticFeedback.lightImpact();
          }

        case Haptic.press:
        case Haptic.snap:
        case Haptic.warning:
          if (isLight) {
            await HapticFeedback.lightImpact();
          } else {
            await HapticFeedback.mediumImpact();
          }

        case Haptic.success:
          if (customVibrationAdapter != null &&
              await customVibrationAdapter!.playSuccess(light: isLight)) {
            return;
          }
          // 2 nhịp: nhẹ -> vừa (hoặc click -> nhẹ ở chế độ light)
          await (isLight
              ? HapticFeedback.selectionClick()
              : HapticFeedback.lightImpact());
          await Future<void>.delayed(const Duration(milliseconds: 70));
          if (token != _patternToken || !_settings.isActive) return;
          await (isLight
              ? HapticFeedback.lightImpact()
              : HapticFeedback.mediumImpact());

        case Haptic.error:
          if (customVibrationAdapter != null &&
              await customVibrationAdapter!.playError(light: isLight)) {
            return;
          }
          // 2 nhịp nặng (hạ xuống 2 nhịp vừa ở chế độ light)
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

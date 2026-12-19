// Path: lib/core/motion/motion_tokens.dart
import 'package:flutter/widgets.dart';

import '../haptics/haptic_service.dart';

/// Thời lượng, đường cong và thông số lò xo dùng chung toàn app.
/// Không hard-code Duration / Curve trực tiếp trong màn hình.
abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 120); // phản hồi chạm
  static const Duration base = Duration(milliseconds: 220); // chuyển trạng thái
  static const Duration slow = Duration(milliseconds: 360); // route, sheet
  static const Duration route = Duration(milliseconds: 260); // chuyển màn hình
  static const Duration countUp = Duration(milliseconds: 500); // số tiền lăn
  static const Duration chart = Duration(milliseconds: 600); // biểu đồ vào màn
  static const Duration successCheck = Duration(milliseconds: 650);
  static const Duration staggerStep = Duration(milliseconds: 40);
  static const Duration emptyBreath = Duration(milliseconds: 3000);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeInOut = Curves.easeInOutCubic;

  /// Nảy nhẹ, dứt khoát, tối đa 1 lần vượt nhẹ.
  static const SpringDescription spring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 26,
  );

  /// Mềm hơn cho bottom sheet, dialog, thanh trượt lớn.
  static const SpringDescription springSoft = SpringDescription(
    mass: 1,
    stiffness: 220,
    damping: 24,
  );

  /// Gọn, nhanh cho switch và tab pill.
  static const SpringDescription springSnappy = SpringDescription(
    mass: 1,
    stiffness: 460,
    damping: 30,
  );
}

@immutable
class MotionSettings {
  const MotionSettings({
    this.enabled = true,
    this.respectSystemReduceMotion = true,
  });

  final bool enabled;
  final bool respectSystemReduceMotion;

  /// Trả về false nếu người dùng tắt Motion hoặc bật Reduce Motion của OS.
  bool shouldAnimate(BuildContext context) {
    if (!enabled) return false;
    if (respectSystemReduceMotion && MediaQuery.disableAnimationsOf(context)) {
      return false;
    }
    return true;
  }

  Duration resolveDuration(BuildContext context, Duration normal) {
    return shouldAnimate(context) ? normal : Duration.zero;
  }

  MotionSettings copyWith({
    bool? enabled,
    bool? respectSystemReduceMotion,
  }) {
    return MotionSettings(
      enabled: enabled ?? this.enabled,
      respectSystemReduceMotion:
          respectSystemReduceMotion ?? this.respectSystemReduceMotion,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MotionSettings &&
            other.enabled == enabled &&
            other.respectSystemReduceMotion == respectSystemReduceMotion);
  }

  @override
  int get hashCode => Object.hash(enabled, respectSystemReduceMotion);
}

/// Scope nhẹ (không phụ thuộc Provider/Riverpod/Bloc) để mọi widget Motion
/// truy cập HapticService và MotionSettings đồng bộ.
class ProExperienceScope extends InheritedWidget {
  const ProExperienceScope({
    super.key,
    required this.haptics,
    required this.motion,
    required super.child,
  });

  final HapticService haptics;
  final MotionSettings motion;

  static final HapticService _fallbackHaptics = HapticService();
  static const MotionSettings _fallbackMotion = MotionSettings();

  static ProExperienceScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ProExperienceScope>();
  }

  static HapticService hapticsOf(BuildContext context) {
    return maybeOf(context)?.haptics ?? _fallbackHaptics;
  }

  static MotionSettings motionOf(BuildContext context) {
    return maybeOf(context)?.motion ?? _fallbackMotion;
  }

  static bool shouldAnimate(BuildContext context) {
    return motionOf(context).shouldAnimate(context);
  }

  @override
  bool updateShouldNotify(ProExperienceScope oldWidget) {
    return oldWidget.haptics != haptics || oldWidget.motion != motion;
  }
}

// Path: lib/features/subscriptions/string_cut/fall_simulation.dart
import 'dart:math' as math;

/// Thông số vật lý đơn giản cho hoạt ảnh rơi thẻ vào giỏ huỷ:
/// - Trọng lực ~2500 dp/s²
/// - Xoay nhẹ ±12°
/// - Nảy 1 lần khi chạm đáy giỏ
class FallSimulation {
  const FallSimulation({
    this.gravity = 2500.0,
    this.dropDistance = 320.0,
    this.targetRotationRad = 0.16,
  });

  final double gravity;
  final double dropDistance;
  final double targetRotationRad;

  /// Tổng thời gian rơi (chưa tính nảy).
  double get fallDurationSec =>
      math.sqrt((2.0 * dropDistance) / gravity).clamp(0.28, 0.72);

  /// Tính `(offsetY, rotationRad, scale)` tại tiến độ chuẩn hoá `t ∈ [0, 1]`.
  ({double offsetY, double rotationRad, double scale}) evaluate(double t) {
    final double clamped = t.clamp(0.0, 1.0);
    // 0.0 -> 0.74: rơi tự do tăng tốc trọng lực
    // 0.74 -> 1.0: nảy nhẹ 1 lần (hồi ~14% độ cao) rồi nằm yên trong giỏ
    const double impactT = 0.74;
    if (clamped <= impactT) {
      final double u = clamped / impactT;
      final double y = dropDistance * (u * u);
      final double rot = targetRotationRad * u;
      final double scale = 1.0 - 0.56 * u;
      return (offsetY: y, rotationRad: rot, scale: scale);
    } else {
      final double b = (clamped - impactT) / (1.0 - impactT);
      final double bounce = math.sin(b * math.pi) * (1.0 - b * 0.35);
      final double y = dropDistance - bounce * 26.0;
      final double rot = targetRotationRad * (1.0 + 0.08 * math.sin(b * math.pi));
      final double scale = 0.44 + bounce * 0.03;
      return (offsetY: y, rotationRad: rot, scale: scale);
    }
  }
}

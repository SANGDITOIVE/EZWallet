// Path: lib/features/subscriptions/string_cut/string_painter.dart
import 'package:flutter/material.dart';

/// Vẽ sợi dây treo mảnh từ mép trên vùng thẻ xuống vòng khuyên ở đỉnh thẻ.
/// Khi dây bị cắt (`cutProgress > 0`):
/// - Đoạn trên co lại về điểm treo.
/// - Đoạn dưới rời ra và vẽ nét lóe cắt ngắn tại điểm giao.
class StringPainter extends CustomPainter {
  const StringPainter({
    required this.color,
    required this.ringColor,
    this.strokeWidth = 1.25,
    this.cutProgress = 0.0,
    this.cutYRatio = 0.55,
    this.slashStart,
    this.slashEnd,
  });

  final Color color;
  final Color ringColor;
  final double strokeWidth;
  final double cutProgress; // 0 = nguyên vẹn, 0..1 = đang co lại sau khi đứt
  final double cutYRatio;
  final Offset? slashStart;
  final Offset? slashEnd;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    const double ringRadius = 4.2;
    final double ringCenterY = size.height - ringRadius;
    final double stringEndY = ringCenterY - ringRadius;

    final Paint linePaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Đinh treo nhỏ trên ray
    canvas.drawCircle(
      Offset(cx, 1.5),
      2.2,
      Paint()..color = color.withOpacity(0.85),
    );

    if (cutProgress <= 0.001) {
      // Sợi dây nguyên vẹn hơi mềm
      final Path p = Path()
        ..moveTo(cx, 1.5)
        ..lineTo(cx, stringEndY);
      canvas.drawPath(p, linePaint);

      // Vòng khuyên đỉnh thẻ
      canvas.drawCircle(
        Offset(cx, ringCenterY),
        ringRadius,
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    } else {
      // Dây đã đứt: đoạn trên co ngược lên trên
      final double cutY = (stringEndY * cutYRatio).clamp(8.0, stringEndY - 6.0);
      final double upperEndY = cutY * (1.0 - cutProgress * 0.72);
      canvas.drawLine(
        Offset(cx, 1.5),
        Offset(cx + cutProgress * 4.0, upperEndY),
        linePaint,
      );

      // Nét lóe cắt tại điểm đứt (mờ dần nhanh)
      if (cutProgress < 0.45) {
        final double flashAlpha = (1.0 - cutProgress / 0.45).clamp(0.0, 1.0);
        canvas.drawLine(
          Offset(cx - 14.0, cutY - 6.0),
          Offset(cx + 14.0, cutY + 6.0),
          Paint()
            ..color = color.withOpacity(flashAlpha)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Vệt kéo tay mảnh khi người dùng đang quẹt cắt
    if (slashStart != null && slashEnd != null && cutProgress <= 0.001) {
      canvas.drawLine(
        slashStart!,
        slashEnd!,
        Paint()
          ..color = color.withOpacity(0.45)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(StringPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.cutProgress != cutProgress ||
        oldDelegate.cutYRatio != cutYRatio ||
        oldDelegate.slashStart != slashStart ||
        oldDelegate.slashEnd != slashEnd;
  }
}

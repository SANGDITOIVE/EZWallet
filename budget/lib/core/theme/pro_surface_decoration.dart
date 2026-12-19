// Path: lib/core/theme/pro_surface_decoration.dart
import 'package:flutter/material.dart';

import 'pro_tokens.dart';

/// Công thức bề mặt "3D nhẹ" chuẩn Pro Theme:
/// 1. Gradient nhẹ ~160 độ (surfaceHigh -> surface).
/// 2. Viền 1dp sáng hơn ở mép trên (không làm đổi padding/kích thước).
/// 3. Bóng ngoài 2 lớp (ambient + key).
/// 4. Dark mode: tuỳ chọn glow rất mờ chỉ dành cho tiêu điểm (Net Worth / CTA).
class ProElevatedSurface extends StatelessWidget {
  const ProElevatedSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.padding,
    this.margin,
    this.isHero = false,
    this.enableFocalGlow = false,
    this.pressed = false,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool isHero;

  /// Chỉ bật cho các điểm nhấn chính (Net Worth, nút chính, tab đang chọn).
  final bool enableFocalGlow;

  /// Khi đang nhấn (kết hợp với Pressable), bóng giảm nhẹ để tạo cảm giác lún.
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final List<BoxShadow> shadows = <BoxShadow>[
      t.shadowAmbient,
      if (!pressed) t.shadowKey,
      if (enableFocalGlow && t.isDark)
        BoxShadow(
          color: t.accentGlow,
          blurRadius: 20,
          spreadRadius: -6,
        ),
    ];

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        gradient: pressed ? null : (isHero ? t.gradHero : t.gradCard),
        color: pressed ? t.surfacePressed : null,
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: CustomPaint(
        foregroundPainter: _TopEdgeBorderPainter(
          borderRadius: borderRadius,
          topColor: t.borderGlow,
          baseColor: t.borderSubtle,
          strokeWidth: 1.0,
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: child,
        ),
      ),
    );
  }
}

/// Hàng giao dịch phẳng cho danh sách dài (1000+ mục) để giữ >= 55/90 FPS:
/// không bóng, không gradient, chỉ đường kẻ mảnh.
class ProFlatRowDecoration {
  const ProFlatRowDecoration._();

  static BoxDecoration dividerBottom(ProTokens t) => BoxDecoration(
        color: Colors.transparent,
        border: Border(
          bottom: BorderSide(color: t.borderSubtle, width: 0.75),
        ),
      );

  /// Track chìm nhẹ dùng cho Segmented Control, Progress Track và ô nhập liệu.
  static BoxDecoration sunkenTrack(
    ProTokens t, {
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(12)),
    bool focused = false,
  }) =>
      BoxDecoration(
        color: t.bgElevated,
        borderRadius: borderRadius,
        border: Border.all(
          color: focused ? t.accent : t.borderSubtle,
          width: focused ? 1.25 : 1.0,
        ),
      );
}

class _TopEdgeBorderPainter extends CustomPainter {
  const _TopEdgeBorderPainter({
    required this.borderRadius,
    required this.topColor,
    required this.baseColor,
    required this.strokeWidth,
  });

  final BorderRadius borderRadius;
  final Color topColor;
  final Color baseColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect rrect = borderRadius.toRRect(rect).deflate(strokeWidth / 2);

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.35, 1.0],
        colors: <Color>[topColor, baseColor, baseColor],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_TopEdgeBorderPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.topColor != topColor ||
        oldDelegate.baseColor != baseColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

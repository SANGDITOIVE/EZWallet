// Path: lib/core/theme/pro_surface_decoration.dart
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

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
    this.backgroundArtwork,
    this.artworkAlignment = AlignmentDirectional.centerEnd,
    this.artworkOpacity = 0.65,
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

  /// Hình họa 3D chìm phía sau card (được clip theo [borderRadius] và blend mờ
  /// để giữ độ tương phản chữ >= 7:1).
  final Widget? backgroundArtwork;
  final AlignmentGeometry artworkAlignment;
  final double artworkOpacity;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final BorderRadius effectiveRadius = t.isPocket &&
            borderRadius == const BorderRadius.all(Radius.circular(16))
        ? BorderRadius.all(Radius.circular(isHero ? t.cardRadius : t.smallCardRadius))
        : borderRadius;
    final List<BoxShadow> shadows = <BoxShadow>[
      t.shadowAmbient,
      if (!pressed) t.shadowKey,
      if (enableFocalGlow && t.isDark && !t.isPocket)
        BoxShadow(
          color: t.accentGlow,
          blurRadius: 22,
          spreadRadius: -8,
        ),
    ];

    Widget content = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: child,
    );

    if (backgroundArtwork != null) {
      content = ClipRRect(
        borderRadius: effectiveRadius,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment: artworkAlignment,
                  child: Opacity(
                    opacity: artworkOpacity,
                    child: backgroundArtwork,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      stops: const <double>[0.0, 0.55, 1.0],
                      colors: <Color>[
                        t.surface.withOpacity(t.isDark ? 0.90 : 0.94),
                        t.surface.withOpacity(t.isDark ? 0.52 : 0.65),
                        t.surface.withOpacity(t.isDark ? 0.14 : 0.25),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            content,
          ],
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        gradient: pressed ? null : (isHero ? t.gradHero : t.gradCard),
        color: pressed ? t.surfacePressed : null,
        borderRadius: effectiveRadius,
        boxShadow: shadows,
      ),
      child: CustomPaint(
        foregroundPainter: _TopEdgeBorderPainter(
          borderRadius: effectiveRadius,
          topColor: t.isPocket ? t.glassHighlight : t.borderGlow,
          baseColor: t.isPocket ? t.glassBorder : t.borderSubtle,
          strokeWidth: 1.0,
        ),
        child: content,
      ),
    );
  }
}

/// Nền ambient radial lime glow + ảnh đĩa kim loại 3D mờ góc trên phải
/// (lấy cảm hứng từ header OKX Boost / Portfolio).
/// Dùng mặt nạ 2 lớp (ngang + dọc) để xóa hoàn toàn mọi đường cắt cứng ở cạnh ảnh.
class ProAmbientHeaderBackdrop extends StatelessWidget {
  const ProAmbientHeaderBackdrop({
    super.key,
    this.artwork,
    this.height = 240,
    this.artworkOpacity = 0.34,
    this.glowAlignment = const Alignment(0.85, -0.75),
  });

  final Widget? artwork;
  final double height;
  final double artworkOpacity;
  final Alignment glowAlignment;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: glowAlignment,
                  radius: 1.15,
                  colors: <Color>[
                    t.ambientGlowColor,
                    t.bgBase.withOpacity(0.0),
                  ],
                  stops: const <double>[0.0, 1.0],
                ),
              ),
            ),
            if (artwork != null)
              Align(
                alignment: Alignment.topRight,
                child: ShaderMask(
                  shaderCallback: (Rect bounds) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[
                      Colors.transparent,
                      Colors.white,
                      Colors.white,
                    ],
                    stops: <double>[0.0, 0.52, 1.0],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: ShaderMask(
                    shaderCallback: (Rect bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: <double>[0.0, 0.14, 0.42, 1.0],
                    ).createShader(bounds),
                    blendMode: BlendMode.dstIn,
                    child: Opacity(
                      opacity:
                          t.isDark ? artworkOpacity : artworkOpacity * 0.72,
                      child: artwork,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Skeleton shimmer đồng bộ bảng màu Pro (`surface -> surfaceHigh`).
class ProSkeletonShimmer extends StatelessWidget {
  const ProSkeletonShimmer({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    if (!enabled) return child;
    return Shimmer.fromColors(
      baseColor: t.surface,
      highlightColor: t.isDark ? const Color(0xFF282830) : t.bgElevated,
      period: const Duration(milliseconds: 1200),
      child: child,
    );
  }
}

/// Khối chữ/card giả đơn giản đặt trong [ProSkeletonShimmer].
class ProSkeletonBox extends StatelessWidget {
  const ProSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 8,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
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

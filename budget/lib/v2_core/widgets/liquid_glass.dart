import 'dart:ui';

import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:flutter/material.dart';

/// Optical material style for Liquid Glass surfaces.
enum LiquidGlassMaterial {
  /// Translucent clear refractive glass for bars, lenses, and neutral cards.
  clear,

  /// Saturated translucent glass tinted with an accent color (e.g. primary '+').
  tinted,
}

/// Reusable Liquid Glass surface with backdrop blur refraction, translucent
/// multi-stop gradient, inner top meniscus sheen, and diagonal specular rim.
///
/// Preserves the exact layout bounds and [borderRadius] of its [child].
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = NotionMetrics.radiusCard,
    this.material = LiquidGlassMaterial.clear,
    this.tintColor,
    this.blurSigma = 18.0,
    this.width,
    this.height,
    this.padding,
    this.showShadow = true,
  });

  final Widget child;
  final double borderRadius;
  final LiquidGlassMaterial material;
  final Color? tintColor;
  final double blurSigma;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final BorderRadius radius = BorderRadius.circular(borderRadius);
    final Color effectiveTint = tintColor ?? NotionColors.notionBlue;

    final List<Color> bodyColors;
    final List<Color> rimColors;
    final Color hairlineColor;
    final List<BoxShadow> shadows;

    if (material == LiquidGlassMaterial.tinted) {
      bodyColors = [
        Color.lerp(effectiveTint, Colors.white, isDark ? 0.20 : 0.24)!
            .withOpacity(isDark ? 0.78 : 0.80),
        effectiveTint.withOpacity(isDark ? 0.64 : 0.68),
        Color.lerp(effectiveTint, Colors.black, 0.14)!
            .withOpacity(isDark ? 0.74 : 0.78),
      ];
      rimColors = isDark
          ? [
              Colors.white.withOpacity(0.62),
              Colors.white.withOpacity(0.14),
              Colors.white.withOpacity(0.42),
            ]
          : [
              Colors.white.withOpacity(0.88),
              Colors.white.withOpacity(0.24),
              Colors.white.withOpacity(0.62),
            ];
      hairlineColor = isDark
          ? Colors.white.withOpacity(0.10)
          : effectiveTint.withOpacity(0.22);
      shadows = showShadow
          ? [
              BoxShadow(
                color: effectiveTint.withOpacity(isDark ? 0.34 : 0.24),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ]
          : const [];
    } else {
      bodyColors = isDark
          ? const [
              Color(0x28FFFFFF),
              Color(0x12FFFFFF),
              Color(0x1FFFFFFF),
            ]
          : const [
              Color(0x88FFFFFF),
              Color(0x52F4F8FF),
              Color(0x70FFFFFF),
            ];
      rimColors = isDark
          ? [
              Colors.white.withOpacity(0.36),
              Colors.white.withOpacity(0.10),
              Colors.white.withOpacity(0.24),
            ]
          : [
              Colors.white.withOpacity(0.95),
              Colors.white.withOpacity(0.45),
              Colors.white.withOpacity(0.85),
            ];
      hairlineColor = isDark
          ? Colors.white.withOpacity(0.08)
          : Colors.black.withOpacity(0.07);
      shadows = showShadow
          ? [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.24 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ]
          : const [];
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              // Translucent tinted/clear glass fill + inner top specular highlight
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: bodyColors,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                        colors: [
                          Colors.white.withOpacity(
                            material == LiquidGlassMaterial.tinted
                                ? (isDark ? 0.22 : 0.30)
                                : (isDark ? 0.14 : 0.42),
                          ),
                          Colors.white.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: width,
                height: height,
                padding: padding,
                child: child,
              ),
              // Subtle outer hairline + diagonal specular rim
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RoundedRectRimPainter(
                      borderRadius: borderRadius,
                      rimColors: rimColors,
                      hairlineColor: hairlineColor,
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

/// Circular Liquid Glass jewel button (used for the centered '+' CTA on the
/// menu bar and circular '+' FABs across tabs and detail pages).
class LiquidGlassCircle extends StatelessWidget {
  const LiquidGlassCircle({
    super.key,
    required this.diameter,
    required this.child,
    this.tintColor = NotionColors.notionBlue,
    this.blurSigma = 18.0,
    this.isDarkOverride,
  });

  final double diameter;
  final Widget child;
  final Color tintColor;
  final double blurSigma;
  final bool? isDarkOverride;

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        isDarkOverride ?? (Theme.of(context).brightness == Brightness.dark);

    final List<Color> bodyColors = [
      Color.lerp(tintColor, Colors.white, isDark ? 0.24 : 0.28)!
          .withOpacity(isDark ? 0.80 : 0.82),
      tintColor.withOpacity(isDark ? 0.64 : 0.68),
      Color.lerp(tintColor, Colors.black, 0.16)!
          .withOpacity(isDark ? 0.76 : 0.78),
    ];

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: tintColor.withOpacity(isDark ? 0.36 : 0.26),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.28 : 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Translucent tinted glass body
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: bodyColors,
                  ),
                ),
              ),
              // Top curved specular lens highlight
              IgnorePointer(
                child: CustomPaint(
                  painter: _CircularGlassSpecularPainter(
                    isDark: isDark,
                    tintColor: tintColor,
                  ),
                ),
              ),
              Center(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundedRectRimPainter extends CustomPainter {
  const _RoundedRectRimPainter({
    required this.borderRadius,
    required this.rimColors,
    required this.hairlineColor,
  });

  final double borderRadius;
  final List<Color> rimColors;
  final Color hairlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(borderRadius),
    );
    final Paint hairlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = hairlineColor;
    canvas.drawRRect(rrect, hairlinePaint);

    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: rimColors,
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rrect.deflate(0.55), rimPaint);
  }

  @override
  bool shouldRepaint(covariant _RoundedRectRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.hairlineColor != hairlineColor ||
      oldDelegate.rimColors != rimColors;
}

class _CircularGlassSpecularPainter extends CustomPainter {
  const _CircularGlassSpecularPainter({
    required this.isDark,
    required this.tintColor,
  });

  final bool isDark;
  final Color tintColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;

    // Soft top-center glass gloss dome
    final Rect glossRect = Rect.fromLTWH(
      size.width * 0.14,
      size.height * 0.05,
      size.width * 0.72,
      size.height * 0.44,
    );
    final Paint glossPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withOpacity(isDark ? 0.34 : 0.46),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(glossRect);
    canvas.drawOval(glossRect, glossPaint);

    // Subtle outer definition hairline so light backgrounds don't swallow the rim
    final Paint outerHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = isDark
          ? Colors.white.withOpacity(0.14)
          : tintColor.withOpacity(0.24);
    canvas.drawCircle(rect.center, (size.shortestSide / 2) - 0.5, outerHairline);

    // Specular rim stroke (bright top-left catchlight + bottom-right caustic bounce)
    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withOpacity(0.70),
                Colors.white.withOpacity(0.16),
                Colors.white.withOpacity(0.46),
              ]
            : [
                Colors.white.withOpacity(0.92),
                Colors.white.withOpacity(0.28),
                Colors.white.withOpacity(0.70),
              ],
      ).createShader(rect);
    canvas.drawCircle(rect.center, (size.shortestSide / 2) - 0.7, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _CircularGlassSpecularPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.tintColor != tintColor;
}

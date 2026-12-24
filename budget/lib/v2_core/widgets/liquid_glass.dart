import 'dart:math' as math;
import 'dart:ui';

import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:flutter/material.dart';

/// Optical material style for crystal-clear Liquid Glass surfaces.
enum LiquidGlassMaterial {
  /// Crystal-clear transparent glass with subtle edge refraction and low blur
  /// so scrolling content behind remains vividly visible.
  clear,

  /// Transparent tinted glass (14%–28% tint) that lets background movement
  /// refract through while preserving accent identity.
  tinted,
}

/// Backdrop filter that combines low crystal blur (`2.0..4.0`) with an
/// optional convex optical lens magnification (`ImageFilter.matrix`) centered
/// on the widget's global coordinates, so content moving behind the glass
/// visibly bends and glides through the lens.
class LiquidGlassOpticalBackdrop extends StatefulWidget {
  const LiquidGlassOpticalBackdrop({
    super.key,
    required this.child,
    this.blurSigma = 3.0,
    this.lensMagnification = 1.06,
    this.enableLensMagnification = true,
  });

  final Widget child;
  final double blurSigma;
  final double lensMagnification;
  final bool enableLensMagnification;

  @override
  State<LiquidGlassOpticalBackdrop> createState() =>
      _LiquidGlassOpticalBackdropState();
}

class _LiquidGlassOpticalBackdropState
    extends State<LiquidGlassOpticalBackdrop> {
  Offset? _globalCenter;
  Size? _lastScreenSize;
  bool _measurePending = false;

  @override
  void initState() {
    super.initState();
    _scheduleMeasure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Size screenSize = MediaQuery.sizeOf(context);
    if (_lastScreenSize != screenSize) {
      _lastScreenSize = screenSize;
      _scheduleMeasure();
    }
  }

  @override
  void didUpdateWidget(covariant LiquidGlassOpticalBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enableLensMagnification != oldWidget.enableLensMagnification) {
      _scheduleMeasure();
    }
  }

  void _scheduleMeasure() {
    if (!widget.enableLensMagnification || _measurePending) return;
    _measurePending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measurePending = false;
      if (!mounted) return;
      final RenderObject? ro = context.findRenderObject();
      if (ro is RenderBox && ro.hasSize) {
        final Offset center = ro.localToGlobal(ro.size.center(Offset.zero));
        if (_globalCenter == null ||
            (center - _globalCenter!).distanceSquared > 1.0) {
          setState(() {
            _globalCenter = center;
          });
        }
      }
    });
  }

  ImageFilter _buildFilter() {
    final ImageFilter blur = ImageFilter.blur(
      sigmaX: widget.blurSigma,
      sigmaY: widget.blurSigma,
      tileMode: TileMode.clamp,
    );
    if (!widget.enableLensMagnification ||
        _globalCenter == null ||
        (widget.lensMagnification - 1.0).abs() < 0.001) {
      return blur;
    }

    final double cx = _globalCenter!.dx;
    final double cy = _globalCenter!.dy;
    final double s = widget.lensMagnification;

    final Matrix4 matrix = Matrix4.identity()
      ..translate(cx, cy)
      ..scale(s, s, 1.0)
      ..translate(-cx, -cy);

    return ImageFilter.compose(
      outer: blur,
      inner: ImageFilter.matrix(
        matrix.storage,
        filterQuality: FilterQuality.medium,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: _buildFilter(),
      child: widget.child,
    );
  }
}

/// Reusable crystal-clear Liquid Glass surface with low-blur optical
/// refraction, near-transparent glass tint, thin top bevel catchlight, and
/// prismatic Fresnel rim.
///
/// Preserves the exact layout bounds and [borderRadius] of its [child].
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = NotionMetrics.radiusCard,
    this.customBorderRadius,
    this.material = LiquidGlassMaterial.clear,
    this.tintColor,
    this.blurSigma = 3.2,
    this.lensMagnification = 1.045,
    this.enableLensMagnification = false,
    this.width,
    this.height,
    this.padding,
    this.showShadow = true,
  });

  final Widget child;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final LiquidGlassMaterial material;
  final Color? tintColor;
  final double blurSigma;
  final double lensMagnification;
  final bool enableLensMagnification;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final BorderRadius radius =
        customBorderRadius ?? BorderRadius.circular(borderRadius);
    final Color effectiveTint = tintColor ?? NotionColors.notionBlue;

    final List<Color> bodyColors;
    final List<Color> rimColors;
    final Color hairlineColor;
    final List<BoxShadow> shadows;

    if (material == LiquidGlassMaterial.tinted) {
      // Crystal transparent tinted glass (14%–26% opacity) so underlying motion
      // remains clearly visible through the glass.
      bodyColors = [
        Color.lerp(effectiveTint, Colors.white, 0.25)!
            .withOpacity(isDark ? 0.24 : 0.20),
        effectiveTint.withOpacity(isDark ? 0.12 : 0.09),
        effectiveTint.withOpacity(isDark ? 0.26 : 0.22),
      ];
      rimColors = isDark
          ? [
              Colors.white.withOpacity(0.72),
              Color.lerp(effectiveTint, Colors.cyanAccent, 0.35)!
                  .withOpacity(0.45),
              Colors.white.withOpacity(0.18),
              Colors.white.withOpacity(0.54),
            ]
          : [
              Colors.white.withOpacity(0.95),
              effectiveTint.withOpacity(0.42),
              Colors.white.withOpacity(0.32),
              Colors.white.withOpacity(0.84),
            ];
      hairlineColor = isDark
          ? Colors.white.withOpacity(0.12)
          : effectiveTint.withOpacity(0.24);
      shadows = showShadow
          ? [
              BoxShadow(
                color: effectiveTint.withOpacity(isDark ? 0.20 : 0.12),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.22 : 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ]
          : const [];
    } else {
      // Crystal-clear transparent glass (5%–15% opacity)
      bodyColors = isDark
          ? const [
              Color(0x1EFFFFFF),
              Color(0x0AFFFFFF),
              Color(0x16FFFFFF),
            ]
          : const [
              Color(0x28FFFFFF),
              Color(0x0EEBF5FF),
              Color(0x1EFFFFFF),
            ];
      rimColors = isDark
          ? [
              Colors.white.withOpacity(0.52),
              const Color(0x4D78CCFF),
              Colors.white.withOpacity(0.12),
              const Color(0x38B794F4),
              Colors.white.withOpacity(0.38),
            ]
          : [
              Colors.white.withOpacity(0.96),
              const Color(0x5575C8FF),
              Colors.white.withOpacity(0.30),
              const Color(0x33A78BFA),
              Colors.white.withOpacity(0.86),
            ];
      hairlineColor = isDark
          ? Colors.white.withOpacity(0.12)
          : Colors.black.withOpacity(0.10);
      shadows = showShadow
          ? [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.26 : 0.08),
                blurRadius: 14,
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
        child: LiquidGlassOpticalBackdrop(
          blurSigma: blurSigma,
          lensMagnification: lensMagnification,
          enableLensMagnification: enableLensMagnification,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              // Ultra-transparent glass wash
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
              // Thin top optical edge catchlight (no milky haze)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 6,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withOpacity(isDark ? 0.26 : 0.55),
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
              // Prismatic Fresnel rim + crisp contour hairline
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RoundedRectPrismaticRimPainter(
                      borderRadius: radius,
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

/// Crystal-clear transparent Liquid Glass droplet button (used for the
/// centered '+' CTA on the Menu bar and circular '+' FABs across all tabs).
///
/// Uses low blur (`2.2`) + convex optical lens magnification (`1.12x` idle,
/// `1.18x` when pressed) and ultra-transparent glass fill so underlying
/// elements visibly refract and glide through the circle.
class LiquidGlassCircle extends StatelessWidget {
  const LiquidGlassCircle({
    super.key,
    required this.diameter,
    required this.child,
    this.tintColor = NotionColors.notionBlue,
    this.blurSigma = 2.2,
    this.isPressed = false,
    this.isDarkOverride,
  });

  final double diameter;
  final Widget child;
  final Color tintColor;
  final double blurSigma;
  final bool isPressed;
  final bool? isDarkOverride;

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        isDarkOverride ?? (Theme.of(context).brightness == Brightness.dark);

    // Crystal transparent glass droplet: center is nearly clear (~6%–10%)
    // while edges carry delicate refractive tint (~18%–26%).
    final List<Color> bodyColors = [
      Color.lerp(tintColor, Colors.white, 0.35)!
          .withOpacity(isDark ? 0.24 : 0.20),
      tintColor.withOpacity(isDark ? 0.08 : 0.05),
      tintColor.withOpacity(isDark ? 0.26 : 0.20),
    ];

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: tintColor.withOpacity(isDark ? 0.24 : 0.16),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.30 : 0.10),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: LiquidGlassOpticalBackdrop(
          blurSigma: blurSigma,
          lensMagnification: isPressed ? 1.18 : 1.12,
          enableLensMagnification: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Transparent refractive glass wash
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.25, -0.25),
                    radius: 0.95,
                    colors: [
                      Colors.white.withOpacity(isDark ? 0.16 : 0.26),
                      bodyColors[1],
                      bodyColors[2],
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
              // Thin Fresnel specular edge arc + prismatic circular rim
              IgnorePointer(
                child: CustomPaint(
                  painter: _CircularLiquidGlassPainter(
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

class _RoundedRectPrismaticRimPainter extends CustomPainter {
  const _RoundedRectPrismaticRimPainter({
    required this.borderRadius,
    required this.rimColors,
    required this.hairlineColor,
  });

  final BorderRadius borderRadius;
  final List<Color> rimColors;
  final Color hairlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect rrect = borderRadius.toRRect(Offset.zero & size);

    final Paint hairlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = hairlineColor;
    canvas.drawRRect(rrect, hairlinePaint);

    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: rimColors,
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rrect.deflate(0.6), rimPaint);
  }

  @override
  bool shouldRepaint(covariant _RoundedRectPrismaticRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.hairlineColor != hairlineColor ||
      oldDelegate.rimColors != rimColors;
}

class _CircularLiquidGlassPainter extends CustomPainter {
  const _CircularLiquidGlassPainter({
    required this.isDark,
    required this.tintColor,
  });

  final bool isDark;
  final Color tintColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final double radius = size.shortestSide / 2;

    // 1. Crisp outer contour so the transparent droplet stays sharp over white
    final Paint outerHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = isDark
          ? Colors.white.withOpacity(0.18)
          : Colors.black.withOpacity(0.11);
    canvas.drawCircle(rect.center, radius - 0.5, outerHairline);

    // 2. Prismatic Fresnel rim (white top-left -> cyan tint -> violet micro-shift -> caustic white bottom-right)
    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withOpacity(0.86),
                Color.lerp(tintColor, Colors.cyanAccent, 0.45)!
                    .withOpacity(0.55),
                Colors.white.withOpacity(0.14),
                const Color(0x55B794F4),
                Colors.white.withOpacity(0.65),
              ]
            : [
                Colors.white.withOpacity(0.98),
                Color.lerp(tintColor, const Color(0xFF55C2FF), 0.5)!
                    .withOpacity(0.58),
                Colors.white.withOpacity(0.24),
                const Color(0x449B7BFF),
                Colors.white.withOpacity(0.88),
              ],
      ).createShader(rect);
    canvas.drawCircle(rect.center, radius - 0.8, rimPaint);

    // 3. Razor-thin Fresnel specular crescent along top-left rim (real glass catchlight)
    final Paint specularArc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.center,
        colors: [
          Colors.white.withOpacity(isDark ? 0.72 : 0.92),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawArc(
      Rect.fromCircle(center: rect.center, radius: radius - 2.6),
      -math.pi * 0.88,
      math.pi * 0.46,
      false,
      specularArc,
    );

    // 4. Subtle bottom-right inner caustic arc
    final Paint causticArc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(tintColor, Colors.white, 0.55)!
          .withOpacity(isDark ? 0.36 : 0.52);
    canvas.drawArc(
      Rect.fromCircle(center: rect.center, radius: radius - 2.4),
      math.pi * 0.14,
      math.pi * 0.28,
      false,
      causticArc,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularLiquidGlassPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.tintColor != tintColor;
}

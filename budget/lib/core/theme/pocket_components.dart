// Path: lib/core/theme/pocket_components.dart
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

/// Segmented pill selector (Day / Week / Month / Year, Today / At renewal...).
/// Đang chọn = pill đen chữ trắng (Dark: đảo màu trắng chữ đen); còn lại viền mảnh.
class ProPillTabs<T> extends StatelessWidget {
  const ProPillTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.height = 38,
    this.spacing = 8,
    this.expand = false,
  });

  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final double height;
  final double spacing;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 220));

    final List<Widget> pills = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final bool isSelected = item.value == selected;
      final Widget pill = Semantics(
        button: true,
        selected: isSelected,
        label: item.label,
        child: Pressable(
          onTap: () {
            if (!isSelected) {
              HapticService.instance.play(Haptic.select);
              onSelected(item.value);
            }
          },
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? t.pillSelectedBg : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isSelected ? t.pillSelectedBg : t.pillUnselectedBorder,
                width: 1.0,
              ),
            ),
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? t.pillSelectedFg : t.textSecondary,
              ),
            ),
          ),
        ),
      );
      pills.add(expand ? Expanded(child: pill) : pill);
      if (i < items.length - 1) {
        pills.add(SizedBox(width: spacing));
      }
    }

    return Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: pills,
    );
  }
}

/// Tab dạng "thư mục có góc vát" (Expenses / Income) theo ảnh tham chiếu Pocket.
class ProNotchedTab extends StatelessWidget {
  const ProNotchedTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount,
    this.height = 42,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? badgeCount;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Color bg = selected ? t.surface : Colors.transparent;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Pressable(
        onTap: () {
          HapticService.instance.play(Haptic.select);
          onTap();
        },
        child: CustomPaint(
          painter: _NotchedTabPainter(
            fill: bg,
            border: selected ? t.borderSubtle : Colors.transparent,
            topRadius: 16,
            notchWidth: 16,
          ),
          child: Container(
            height: height,
            padding: const EdgeInsets.only(left: 16, right: 24),
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? t.textPrimary : t.textSecondary,
                  ),
                ),
                if (badgeCount != null && badgeCount! > 0) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? t.pillSelectedBg : t.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeCount.toString(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? t.pillSelectedFg : t.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotchedTabPainter extends CustomPainter {
  const _NotchedTabPainter({
    required this.fill,
    required this.border,
    required this.topRadius,
    required this.notchWidth,
  });

  final Color fill;
  final Color border;
  final double topRadius;
  final double notchWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, topRadius)
      ..quadraticBezierTo(0, 0, topRadius, 0)
      ..lineTo(size.width - notchWidth - topRadius * 0.5, 0)
      ..quadraticBezierTo(
        size.width - notchWidth * 0.7,
        0,
        size.width - notchWidth * 0.45,
        size.height * 0.45,
      )
      ..lineTo(size.width, size.height)
      ..close();

    if (fill.opacity > 0) {
      canvas.drawPath(path, Paint()..color = fill);
    }
    if (border.opacity > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
  }

  @override
  bool shouldRepaint(_NotchedTabPainter oldDelegate) {
    return oldDelegate.fill != fill || oldDelegate.border != border;
  }
}

/// Thanh tiến độ đặc trưng Pocket Glass:
/// - Phần đầy: gradient `gradProgress` (tím oải hương → san hô), vượt 80% ngả đỏ-cam mượt.
/// - Phần còn lại: track nhạt + hoạ tiết gạch chéo mảnh.
class ProHatchedProgressBar extends StatelessWidget {
  const ProHatchedProgressBar({
    super.key,
    required this.progress,
    this.height = 14,
    this.enableHatch = true,
  });

  /// Giá trị từ 0.0 đến 1.0 (tự kẹp an toàn).
  final double progress;
  final double height;
  final bool enableHatch;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final double clamped = progress.clamp(0.0, 1.0);
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 520));
    final LinearGradient fillGrad = clamped > 0.8
        ? LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              Color.lerp(
                t.gradProgress.colors.first,
                t.warning,
                ((clamped - 0.8) / 0.2).clamp(0.0, 1.0),
              )!,
              Color.lerp(
                t.gradProgress.colors.last,
                t.expense,
                ((clamped - 0.8) / 0.2).clamp(0.0, 1.0),
              )!,
            ],
          )
        : t.gradProgress;

    return Semantics(
      value: '${(clamped * 100).round()}%',
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: clamped),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double value, Widget? _) {
            return SizedBox(
              height: height,
              width: double.infinity,
              child: CustomPaint(
                painter: _HatchedProgressPainter(
                  value: value,
                  trackColor: t.hatchTrackColor,
                  hatchColor: enableHatch ? t.hatchColor : Colors.transparent,
                  fillGradient: fillGrad,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HatchedProgressPainter extends CustomPainter {
  const _HatchedProgressPainter({
    required this.value,
    required this.trackColor,
    required this.hatchColor,
    required this.fillGradient,
  });

  final double value;
  final Color trackColor;
  final Color hatchColor;
  final LinearGradient fillGradient;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );

    canvas.save();
    canvas.clipRRect(track);
    canvas.drawRect(Offset.zero & size, Paint()..color = trackColor);

    if (hatchColor.opacity > 0) {
      final Paint hatchPaint = Paint()
        ..color = hatchColor
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round;
      const double step = 7.0;
      for (double x = -size.height; x < size.width + size.height; x += step) {
        canvas.drawLine(
          Offset(x, size.height),
          Offset(x + size.height, 0),
          hatchPaint,
        );
      }
    }

    if (value > 0.001) {
      final double fillW = math.max(size.height, size.width * value);
      final Rect fillRect = Rect.fromLTWH(0, 0, fillW, size.height);
      final RRect fillRRect = RRect.fromRectAndRadius(
        fillRect,
        Radius.circular(size.height / 2),
      );
      canvas.drawRRect(
        fillRRect,
        Paint()..shader = fillGradient.createShader(fillRect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HatchedProgressPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.hatchColor != hatchColor ||
        oldDelegate.fillGradient != fillGradient;
  }
}

/// Dữ liệu 1 đoạn của [ProDonutChart].
@immutable
class ProDonutSegment {
  const ProDonutSegment({
    required this.value,
    this.color,
    this.label,
  });

  final double value;
  final Color? color;
  final String? label;
}

/// Biểu đồ Donut chuẩn Pocket Glass:
/// đoạn bo tròn đầu, khe hở ~2.5°, vòng nền gạch chéo cho phần còn lại,
/// nhãn giữa "Total" + số lớn.
class ProDonutChart extends StatelessWidget {
  const ProDonutChart({
    super.key,
    required this.segments,
    required this.centerValueText,
    this.centerLabel = 'Total',
    this.size = 180,
    this.strokeWidth = 22,
    this.totalCapacity,
  });

  final List<ProDonutSegment> segments;
  final String centerValueText;
  final String centerLabel;
  final double size;
  final double strokeWidth;
  final double? totalCapacity;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 620));

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double sweepFactor, Widget? child) {
            return Stack(
              alignment: Alignment.center,
              children: <Widget>[
                CustomPaint(
                  size: Size.square(size),
                  painter: _ProDonutPainter(
                    segments: segments,
                    palette: t.donutPalette,
                    trackColor: t.hatchTrackColor,
                    hatchColor: t.hatchColor,
                    strokeWidth: strokeWidth,
                    sweepFactor: sweepFactor,
                    totalCapacity: totalCapacity,
                  ),
                ),
                child!,
              ],
            );
          },
          child: Padding(
            padding: EdgeInsets.all(strokeWidth + 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  centerLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    centerValueText,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: t.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProDonutPainter extends CustomPainter {
  const _ProDonutPainter({
    required this.segments,
    required this.palette,
    required this.trackColor,
    required this.hatchColor,
    required this.strokeWidth,
    required this.sweepFactor,
    this.totalCapacity,
  });

  final List<ProDonutSegment> segments;
  final List<Color> palette;
  final Color trackColor;
  final Color hatchColor;
  final double strokeWidth;
  final double sweepFactor;
  final double? totalCapacity;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = (size.shortestSide - strokeWidth) / 2;
    final Rect oval = Rect.fromCircle(center: center, radius: radius);

    // Track nền + hoạ tiết gạch chéo mảnh
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
    if (hatchColor.opacity > 0) {
      final Paint tickPaint = Paint()
        ..color = hatchColor
        ..strokeWidth = 1.15
        ..strokeCap = StrokeCap.round;
      const int tickCount = 48;
      for (int i = 0; i < tickCount; i++) {
        final double a = (i / tickCount) * math.pi * 2;
        final Offset p1 = Offset(
          center.dx + math.cos(a) * (radius - strokeWidth * 0.42),
          center.dy + math.sin(a) * (radius - strokeWidth * 0.42),
        );
        final Offset p2 = Offset(
          center.dx + math.cos(a + 0.08) * (radius + strokeWidth * 0.42),
          center.dy + math.sin(a + 0.08) * (radius + strokeWidth * 0.42),
        );
        canvas.drawLine(p1, p2, tickPaint);
      }
    }

    final double sumValues =
        segments.fold<double>(0, (double acc, s) => acc + math.max(0, s.value));
    final double denominator = math.max(
      sumValues,
      totalCapacity ?? sumValues,
    );
    if (denominator <= 0) return;

    const double gapRad = 0.06; // ~3.4° khe hở nhỏ
    double startAngle = -math.pi / 2;
    final double totalArc = math.pi * 2 * sweepFactor;

    for (int i = 0; i < segments.length; i++) {
      final double v = math.max(0, segments[i].value);
      if (v <= 0) continue;
      final double rawSweep = (v / denominator) * totalArc;
      final double drawSweep = math.max(0.0, rawSweep - gapRad);
      if (drawSweep > 0.01) {
        final Color color =
            segments[i].color ?? palette[i % palette.length];
        canvas.drawArc(
          oval,
          startAngle + gapRad / 2,
          drawSweep,
          false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round,
        );
      }
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(_ProDonutPainter oldDelegate) {
    return oldDelegate.sweepFactor != sweepFactor ||
        oldDelegate.segments != segments ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Biểu đồ cột 3 chuỗi chuẩn Pocket Glass (đỏ rượu / xanh nhạt / đào), cột bo đầu,
/// lưới nét đứt rất nhạt.
class ProBarChart extends StatelessWidget {
  const ProBarChart({
    super.key,
    required this.labels,
    required this.seriesValues,
    this.height = 156,
  });

  final List<String> labels;

  /// Tối đa 3 chuỗi số liệu; mỗi chuỗi có cùng độ dài với [labels].
  final List<List<double>> seriesValues;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 520));

    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double factor, Widget? _) {
            return CustomPaint(
              painter: _ProBarChartPainter(
                labels: labels,
                seriesValues: seriesValues,
                palette: t.barPalette,
                gridColor: t.borderSubtle,
                labelColor: t.textTertiary,
                factor: factor,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ProBarChartPainter extends CustomPainter {
  const _ProBarChartPainter({
    required this.labels,
    required this.seriesValues,
    required this.palette,
    required this.gridColor,
    required this.labelColor,
    required this.factor,
  });

  final List<String> labels;
  final List<List<double>> seriesValues;
  final List<Color> palette;
  final Color gridColor;
  final Color labelColor;
  final double factor;

  @override
  void paint(Canvas canvas, Size size) {
    const double bottomLabelSpace = 22.0;
    final double chartH = math.max(10.0, size.height - bottomLabelSpace);

    // 4 đường lưới ngang nét đứt rất nhạt
    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;
    for (int i = 0; i <= 3; i++) {
      final double y = chartH * (i / 3);
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(size.width, x + 4), y),
          gridPaint,
        );
      }
    }

    if (labels.isEmpty || seriesValues.isEmpty) return;

    double maxVal = 0;
    for (final series in seriesValues) {
      for (final v in series) {
        if (v > maxVal) maxVal = v;
      }
    }
    if (maxVal <= 0) maxVal = 1;

    final int groups = labels.length;
    final int seriesCount = seriesValues.length;
    final double groupWidth = size.width / groups;
    const double barGap = 3.0;
    final double maxGroupInner = groupWidth * 0.68;
    final double barWidth = math.max(
      4.0,
      math.min(12.0, (maxGroupInner - barGap * (seriesCount - 1)) / seriesCount),
    );
    final double clusterW =
        barWidth * seriesCount + barGap * (seriesCount - 1);

    for (int g = 0; g < groups; g++) {
      final double startX = g * groupWidth + (groupWidth - clusterW) / 2;
      for (int s = 0; s < seriesCount; s++) {
        final double raw = g < seriesValues[s].length ? seriesValues[s][g] : 0;
        final double barH = (math.max(0, raw) / maxVal) * chartH * factor;
        if (barH > 0.5) {
          final Rect rect = Rect.fromLTWH(
            startX + s * (barWidth + barGap),
            chartH - barH,
            barWidth,
            barH,
          );
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              rect,
              topLeft: const Radius.circular(6),
              topRight: const Radius.circular(6),
              bottomLeft: const Radius.circular(3),
              bottomRight: const Radius.circular(3),
            ),
            Paint()..color = palette[s % palette.length],
          );
        }
      }

      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: labels[g],
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: groupWidth);
      tp.paint(
        canvas,
        Offset(
          g * groupWidth + (groupWidth - tp.width) / 2,
          chartH + 6,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_ProBarChartPainter oldDelegate) {
    return oldDelegate.factor != factor ||
        oldDelegate.labels != labels ||
        oldDelegate.seriesValues != seriesValues;
  }
}

/// Hiển thị số tiền chuẩn Pocket Glass: phần nguyên to đậm, phần thập phân hoặc
/// hậu tố đơn vị `"₫"` nhỏ và nhạt hơn; hỗ trợ đếm lăn khi giá trị đổi.
class ProAmountText extends StatelessWidget {
  const ProAmountText({
    super.key,
    required this.amountText,
    this.fontSize = 28,
    this.fontWeight = FontWeight.w700,
    this.color,
    this.suffixColor,
  });

  final String amountText;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;
  final Color? suffixColor;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Color mainColor = color ?? t.textPrimary;
    final Color mutedColor = suffixColor ?? t.textTertiary;

    String mainPart = amountText;
    String tailPart = '';

    final int dongIdx = amountText.indexOf('₫');
    if (dongIdx > 0) {
      mainPart = amountText.substring(0, dongIdx).trimRight();
      tailPart = amountText.substring(dongIdx);
    } else {
      final Match? decMatch =
          RegExp(r'([.,]\d{1,2})\s*$').firstMatch(amountText);
      if (decMatch != null) {
        mainPart = amountText.substring(0, decMatch.start);
        tailPart = amountText.substring(decMatch.start);
      }
    }

    return Text.rich(
      TextSpan(
        text: mainPart,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: -0.6,
          color: mainColor,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
        children: tailPart.isNotEmpty
            ? <InlineSpan>[
                TextSpan(
                  text: tailPart.startsWith('₫') ? ' $tailPart' : tailPart,
                  style: TextStyle(
                    fontSize: fontSize * 0.62,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                    color: mutedColor,
                  ),
                ),
              ]
            : null,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Khối orb thuỷ tinh ánh ngọc trai rất dịu (tối đa 2 chỗ/màn, bọc `RepaintBoundary`).
/// Tránh vòng torus giả — dùng nhiều lớp ánh sáng xuyên tâm mềm để tạo độ sâu kính.
class ProIridescentOrb extends StatelessWidget {
  const ProIridescentOrb({
    super.key,
    this.size = 180,
    this.parallaxOffset = 0,
  });

  final double size;
  final double parallaxOffset;

  @override
  Widget build(BuildContext context) {
    final bool isDark = context.pro.isDark;
    final double clampedOffset = parallaxOffset.clamp(-8.0, 8.0);
    return IgnorePointer(
      child: RepaintBoundary(
        child: Transform.translate(
          offset: Offset(0, clampedOffset),
          child: SizedBox(
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.3, -0.35),
                  radius: 0.9,
                  colors: isDark
                      ? const <Color>[
                          Color(0x36FFFFFF),
                          Color(0x30C4ACFF),
                          Color(0x28FF9F94),
                          Color(0x000E0D12),
                        ]
                      : const <Color>[
                          Color(0xCCFFFFFF),
                          Color(0x5EB79CFF),
                          Color(0x4AFF8F85),
                          Color(0x00F1EDEE),
                        ],
                  stops: const <double>[0.0, 0.36, 0.68, 1.0],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ô nhập pill trắng + icon tròn đen cho form thêm/sửa giao dịch ở Pocket Glass.
class ProFieldPill extends StatelessWidget {
  const ProFieldPill({
    super.key,
    required this.icon,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  });

  final IconData icon;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: t.borderSubtle, width: 1.0),
        boxShadow: <BoxShadow>[t.shadowAmbient],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: t.pillSelectedBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: t.pillSelectedFg),
          ),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap!, child: body);
  }
}

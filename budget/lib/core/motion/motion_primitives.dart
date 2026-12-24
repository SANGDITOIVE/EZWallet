// Path: lib/core/motion/motion_primitives.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../haptics/haptic_service.dart';
import '../theme/pro_tokens.dart';
import 'motion_tokens.dart';

/// 1) Số tiền đếm lăn (Net Worth, tổng ngày, Net savings).
/// Chỉ chạy lần đầu vào màn và khi [amount] thay đổi, giữ nguyên formatter VND.
class AnimatedAmountText extends StatefulWidget {
  const AnimatedAmountText({
    super.key,
    required this.amount,
    required this.formatter,
    this.style,
    this.textAlign,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.duration = Motion.countUp,
    this.animateOnFirstBuild = true,
  });

  final double amount;
  final String Function(double value) formatter;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final Duration duration;
  final bool animateOnFirstBuild;

  @override
  State<AnimatedAmountText> createState() => _AnimatedAmountTextState();
}

class _AnimatedAmountTextState extends State<AnimatedAmountText> {
  late double _previous;
  late double _currentValue;

  @override
  void initState() {
    super.initState();
    _previous = widget.animateOnFirstBuild ? 0.0 : widget.amount;
    _currentValue = _previous;
  }

  @override
  void didUpdateWidget(AnimatedAmountText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount != widget.amount) {
      _previous = _currentValue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool animate = ProExperienceScope.shouldAnimate(context);
    if (!animate) {
      _previous = widget.amount;
      _currentValue = widget.amount;
      return Text(
        widget.formatter(widget.amount),
        style: widget.style,
        textAlign: widget.textAlign,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: _previous, end: widget.amount),
      duration: widget.duration,
      curve: Motion.easeOut,
      onEnd: () {
        _previous = widget.amount;
        _currentValue = widget.amount;
      },
      builder: (BuildContext context, double value, Widget? _) {
        _currentValue = value;
        return Text(
          widget.formatter(value),
          style: widget.style,
          textAlign: widget.textAlign,
          maxLines: widget.maxLines,
          overflow: widget.overflow,
        );
      },
    );
  }
}

/// 2) Stagger vào màn hình cho các thẻ Home (fade + trượt lên 10dp).
/// Chỉ chạy đúng 1 lần theo [onceKey], không bao giờ lặp lại khi cuộn.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    required this.index,
    this.onceKey,
    this.offsetY = 10.0,
    this.stepDelay = Motion.staggerStep,
    this.duration = Motion.base,
  });

  final Widget child;
  final int index;

  /// Truyền key ổn định (vd: `'home_net_worth'`) để chặn lặp lại khi ListView recycle.
  final Object? onceKey;
  final double offsetY;
  final Duration stepDelay;
  final Duration duration;

  static final Set<Object> _playedKeys = <Object>{};

  /// Gọi khi reset session hoặc đổi màn hình gốc nếu cần.
  static void clearCache() => _playedKeys.clear();

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _alreadyPlayed = false;

  @override
  void initState() {
    super.initState();
    _alreadyPlayed = widget.onceKey != null &&
        StaggeredEntrance._playedKeys.contains(widget.onceKey);

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: _alreadyPlayed ? 1.0 : 0.0,
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Motion.easeOut);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Motion.easeOut));

    if (!_alreadyPlayed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _start() async {
    if (!mounted) return;
    if (!ProExperienceScope.shouldAnimate(context)) {
      _controller.value = 1.0;
      if (widget.onceKey != null) {
        StaggeredEntrance._playedKeys.add(widget.onceKey!);
      }
      return;
    }

    final int clampedIndex = widget.index.clamp(0, 8);
    if (clampedIndex > 0) {
      await Future<void>.delayed(widget.stepDelay * clampedIndex);
    }
    if (!mounted) return;
    if (widget.onceKey != null) {
      StaggeredEntrance._playedKeys.add(widget.onceKey!);
    }
    await _controller.forward();
    if (mounted && !_alreadyPlayed) {
      setState(() {
        _alreadyPlayed = true;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_alreadyPlayed || !ProExperienceScope.shouldAnimate(context)) {
      return widget.child;
    }

    return FadeTransition(
      opacity: _opacity,
      child: AnimatedBuilder(
        animation: _slide,
        builder: (BuildContext context, Widget? child) {
          return Transform.translate(
            offset: _slide.value,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// 3) Controller kích hoạt hiệu ứng lắc ngang 2 nhịp (~6dp) + rung lỗi cho ô nhập liệu.
class ShakeErrorController extends ChangeNotifier {
  int _triggerCount = 0;
  int get triggerCount => _triggerCount;

  void shake() {
    _triggerCount++;
    notifyListeners();
  }
}

class ShakeError extends StatefulWidget {
  const ShakeError({
    super.key,
    required this.controller,
    required this.child,
    this.amplitude = 6.0,
    this.duration = const Duration(milliseconds: 280),
    this.enableHaptic = true,
  });

  final ShakeErrorController controller;
  final Widget child;
  final double amplitude;
  final Duration duration;
  final bool enableHaptic;

  @override
  State<ShakeError> createState() => _ShakeErrorState();
}

class _ShakeErrorState extends State<ShakeError>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: widget.duration);
    widget.controller.addListener(_onTrigger);
  }

  @override
  void didUpdateWidget(ShakeError oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTrigger);
      widget.controller.addListener(_onTrigger);
    }
  }

  void _onTrigger() {
    if (!mounted) return;
    if (widget.enableHaptic) {
      ProExperienceScope.hapticsOf(context).play(Haptic.error);
    }
    if (ProExperienceScope.shouldAnimate(context)) {
      _anim.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTrigger);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (BuildContext context, Widget? child) {
        // 2 nhịp lắc tắt dần (2 * 2π = 4π)
        final double decay = 1.0 - _anim.value;
        final double dx =
            math.sin(_anim.value * math.pi * 4) * widget.amplitude * decay;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// 4) Hiệu ứng thở chậm cho Empty State (1.0 <-> 1.02, 3s).
/// Tự động dừng khi app background, rời màn hình hoặc bật Reduce Motion.
class EmptyStateBreathing extends StatefulWidget {
  const EmptyStateBreathing({
    super.key,
    required this.child,
    this.maxScale = 1.02,
    this.period = Motion.emptyBreath,
  });

  final Widget child;
  final double maxScale;
  final Duration period;

  @override
  State<EmptyStateBreathing> createState() => _EmptyStateBreathingState();
}

class _EmptyStateBreathingState extends State<EmptyStateBreathing>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: widget.period,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncPlayback();
    } else {
      _controller.stop();
    }
  }

  void _syncPlayback() {
    final bool canRun = ProExperienceScope.shouldAnimate(context) &&
        TickerMode.of(context);
    if (canRun) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double eased = Curves.easeInOutSine.transform(_controller.value);
        final double scale = 1.0 + (widget.maxScale - 1.0) * eased;
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}

/// 5) Progress bar cho Budgets / Loans:
/// Đầy dần lúc vào màn; vượt ngưỡng 80% đổi màu mượt sang `warning`, >= 100% sang `expense`.
class ProAnimatedProgressBar extends StatelessWidget {
  const ProAnimatedProgressBar({
    super.key,
    required this.progress,
    this.height = 8.0,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.warningThreshold = 0.80,
    this.normalColor,
    this.duration = Motion.chart,
  });

  final double progress;
  final double height;
  final BorderRadius borderRadius;
  final double warningThreshold;
  final Color? normalColor;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final double clamped = progress.clamp(0.0, 1.0);
    final Duration resolved =
        ProExperienceScope.motionOf(context).resolveDuration(context, duration);

    final Color targetColor = progress >= 1.0
        ? t.expense
        : (progress >= warningThreshold
            ? t.warning
            : (normalColor ?? t.income));

    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        height: height,
        width: double.infinity,
        color: t.bgElevated,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: clamped),
          duration: resolved,
          curve: Motion.easeOut,
          builder: (BuildContext context, double value, Widget? _) {
            return TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: targetColor),
              duration: ProExperienceScope.motionOf(context)
                  .resolveDuration(context, Motion.base),
              curve: Motion.easeOut,
              builder: (BuildContext context, Color? color, Widget? _) {
                final Color fill = color ?? targetColor;
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      gradient: LinearGradient(
                        colors: <Color>[
                          fill.withAlpha(210),
                          fill,
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// 6) Dấu tick lưu giao dịch thành công (vẽ vector <= 650ms + success haptic).
/// Không cần thêm file Lottie; vẫn gọn nhẹ và chạy đúng 1 lần.
class ProSuccessCheck extends StatefulWidget {
  const ProSuccessCheck({
    super.key,
    this.size = 56,
    this.color,
    this.playHaptic = true,
    this.onCompleted,
  });

  final double size;
  final Color? color;
  final bool playHaptic;
  final VoidCallback? onCompleted;

  @override
  State<ProSuccessCheck> createState() => _ProSuccessCheckState();
}

class _ProSuccessCheckState extends State<ProSuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Motion.successCheck,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  Future<void> _play() async {
    if (!mounted) return;
    if (widget.playHaptic) {
      ProExperienceScope.hapticsOf(context).play(Haptic.success);
    }
    if (!ProExperienceScope.shouldAnimate(context)) {
      _controller.value = 1.0;
      widget.onCompleted?.call();
      return;
    }
    await _controller.forward();
    if (mounted) widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final Color strokeColor = widget.color ?? t.income;

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, Widget? _) {
            return CustomPaint(
              painter: _SuccessCheckPainter(
                progress: _controller.value,
                color: strokeColor,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SuccessCheckPainter extends CustomPainter {
  const _SuccessCheckPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide * 0.44;

    // 0.0 -> 0.45: vẽ vòng tròn + nền mờ
    final double circleT =
        Curves.easeOutCubic.transform((progress / 0.45).clamp(0.0, 1.0));
    final Paint bgPaint = Paint()
      ..color = color.withAlpha((32 * circleT).round());
    canvas.drawCircle(center, radius * (0.85 + 0.15 * circleT), bgPaint);

    final Paint ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.06
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * circleT,
      false,
      ringPaint,
    );

    // 0.40 -> 1.0: vẽ nét tick
    if (progress > 0.40) {
      final double checkT = Curves.easeOutCubic
          .transform(((progress - 0.40) / 0.60).clamp(0.0, 1.0));
      final Offset p1 = Offset(size.width * 0.30, size.height * 0.52);
      final Offset p2 = Offset(size.width * 0.44, size.height * 0.66);
      final Offset p3 = Offset(size.width * 0.72, size.height * 0.36);

      final Path path = Path()..moveTo(p1.dx, p1.dy);
      if (checkT <= 0.45) {
        final double seg = checkT / 0.45;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * seg,
          p1.dy + (p2.dy - p1.dy) * seg,
        );
      } else {
        final double seg = (checkT - 0.45) / 0.55;
        path.lineTo(p2.dx, p2.dy);
        path.lineTo(
          p2.dx + (p3.dx - p2.dx) * seg,
          p2.dy + (p3.dy - p2.dy) * seg,
        );
      }

      canvas.drawPath(path, ringPaint);
    }
  }

  @override
  bool shouldRepaint(_SuccessCheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

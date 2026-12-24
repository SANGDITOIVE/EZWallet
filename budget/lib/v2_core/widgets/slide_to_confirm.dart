import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Bi-directional center-thumb Slide to Confirm button.
///
/// - The circular thumb starts at the **center** so both left-handed and
///   right-handed users can confirm effortlessly.
/// - Dragging either **left OR right** past the threshold (or flicking) commits.
/// - As soon as the thumb reaches the commit threshold (armed / confirming /
///   done), the **entire track turns emerald green** without verbose text.
/// - Subtle `<<` and `>>` chevron hints sit on the left and right sides.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirm,
    this.confirmingLabel = 'Đang lưu...',
    this.doneLabel = 'Đã lưu',
    this.height = 64,
    this.resetAfter = const Duration(milliseconds: 2200),
    this.disabled = false,
  });

  /// Used for accessibility semantics; the visual track relies on clean
  /// directional `<<` / `>>` chevrons and green armed state rather than long text.
  final String label;
  final String confirmingLabel;
  final String doneLabel;
  final Future<void> Function() onConfirm;
  final double height;
  final Duration? resetAfter;
  final bool disabled;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

enum _SlidePhase { idle, dragging, confirming, done }

class _SlideToConfirmState extends State<SlideToConfirm>
    with TickerProviderStateMixin {
  static const double _inset = 4.0;
  static const double _commitAt = 0.80;
  static const double _flickSpeed = 850.0;
  static const double _flickFrom = 0.35;
  static const double _overdrag = 8.0;
  static const int _dragTickSteps = 8;

  late final AnimationController _offsetCtrl;
  late final AnimationController _spinCtrl;

  _SlidePhase _phase = _SlidePhase.idle;
  bool _armed = false;
  // Signed displacement from center: -maxOffset (left) ... 0 (center) ... +maxOffset (right)
  double get _offset => _offsetCtrl.value;
  double _trackWidth = 0.0;
  int _lastTickStep = 0;
  int _runId = 0;

  double get _thumbSize => math.max(0.0, widget.height - _inset * 2);
  double get _maxOffset => math.max(0.0, (_trackWidth - _thumbSize - _inset * 2) / 2.0);

  @override
  void initState() {
    super.initState();
    _offsetCtrl = AnimationController.unbounded(vsync: this);
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void dispose() {
    _runId += 1;
    _offsetCtrl.dispose();
    _spinCtrl.dispose();
    super.dispose();
  }

  double _band(double raw, double maxOffset) {
    if (raw > maxOffset) {
      return maxOffset + _overdrag * (1.0 - math.exp(-(raw - maxOffset) / 40.0));
    }
    if (raw < -maxOffset) {
      return -maxOffset -
          _overdrag * (1.0 - math.exp(-(-raw - maxOffset) / 40.0));
    }
    return raw;
  }

  void _settleBack() {
    if (!mounted) return;
    setState(() {
      _armed = false;
      _phase = _SlidePhase.idle;
      _lastTickStep = 0;
    });
    _offsetCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    _spinCtrl.stop();
  }

  void _rewind() {
    if (!mounted) return;
    setState(() {
      _armed = false;
      _phase = _SlidePhase.idle;
      _lastTickStep = 0;
    });
    _offsetCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
    _spinCtrl.stop();
  }

  Future<void> _commit(int direction) async {
    final maxOffset = _maxOffset;
    final target = direction * maxOffset;
    final run = ++_runId;
    if (!mounted) return;
    setState(() {
      _armed = true;
      _phase = _SlidePhase.confirming;
    });
    _spinCtrl.repeat();
    HapticFeedback.heavyImpact();

    _offsetCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );

    try {
      await widget.onConfirm();
    } catch (_) {
      if (run != _runId || !mounted) return;
      _settleBack();
      return;
    }

    if (run != _runId || !mounted) return;
    _spinCtrl.stop();
    HapticFeedback.mediumImpact();
    setState(() {
      _armed = true;
      _phase = _SlidePhase.done;
    });

    if (widget.resetAfter != null) {
      await Future<void>.delayed(widget.resetAfter!);
      if (run != _runId || !mounted) return;
      _rewind();
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (widget.disabled || _phase != _SlidePhase.idle) return;
    _offsetCtrl.stop();
    setState(() {
      _phase = _SlidePhase.dragging;
      _lastTickStep = 0;
    });
    HapticFeedback.selectionClick();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_phase != _SlidePhase.dragging) return;
    final maxOffset = _maxOffset;
    if (maxOffset <= 0) return;

    final nextRaw = _offset + details.delta.dx;
    final banded = _band(nextRaw, maxOffset);
    _offsetCtrl.value = banded;

    final progress = (banded.abs() / maxOffset).clamp(0.0, 1.0);
    final step = (progress * _dragTickSteps).floor();
    if (step != _lastTickStep && step > 0 && step < _dragTickSteps) {
      _lastTickStep = step;
      HapticFeedback.selectionClick();
    }

    final shouldArm = progress >= _commitAt;
    if (shouldArm && !_armed) {
      setState(() {
        _armed = true;
      });
      HapticFeedback.heavyImpact();
    } else if (!shouldArm && _armed && progress < _commitAt - 0.05) {
      setState(() => _armed = false);
      HapticFeedback.selectionClick();
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_phase != _SlidePhase.dragging) return;
    final maxOffset = _maxOffset;
    final progress = maxOffset > 0 ? (_offset.abs() / maxOffset) : 0.0;
    final vx = details.velocity.pixelsPerSecond.dx;
    final int dir = _offset != 0
        ? (_offset >= 0 ? 1 : -1)
        : (vx >= 0 ? 1 : -1);
    final bool flickMatch =
        vx.abs() >= _flickSpeed && progress >= _flickFrom && (vx * dir > 0);
    final bool shouldCommit = progress >= _commitAt || flickMatch;

    if (shouldCommit) {
      _commit(dir);
    } else {
      _settleBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool busy = _phase == _SlidePhase.confirming;
    final bool done = _phase == _SlidePhase.done;
    final bool isGreen = _armed || busy || done;

    final Color emerald =
        isDark ? const Color(0xFF10B981) : const Color(0xFF16A34A);
    final Color trackBg = isGreen
        ? emerald
        : (isDark ? const Color(0xFF18181B) : const Color(0xFFF4F4F5));
    final Color trackBorder = isGreen
        ? emerald
        : (isDark ? const Color(0xFF3F3F46) : const Color(0xFFD4D4D8));
    final Color chevronColor = isGreen
        ? Colors.white.withOpacity(0.92)
        : (isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A));
    final Color thumbBg = isGreen
        ? Colors.white
        : (isDark ? const Color(0xFF27272A) : Colors.white);
    final Color thumbFg = isGreen
        ? emerald
        : (isDark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B));

    final String semanticLabel = busy
        ? widget.confirmingLabel
        : (done ? widget.doneLabel : widget.label);

    return RepaintBoundary(
      child: Semantics(
      label: semanticLabel,
      button: true,
      enabled: !widget.disabled,
      child: Opacity(
        opacity: widget.disabled ? 0.55 : 1.0,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _trackWidth = constraints.maxWidth;
            final double maxOffset = _maxOffset;
            final double thumbSize = _thumbSize;
            final double centerLeft = (_trackWidth - thumbSize) / 2.0;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              height: widget.height,
              decoration: BoxDecoration(
                color: trackBg,
                borderRadius: BorderRadius.circular(widget.height),
                border: Border.all(color: trackBorder, width: 1.2),
                boxShadow: isGreen
                    ? [
                        BoxShadow(
                          color: emerald.withOpacity(isDark ? 0.38 : 0.28),
                          blurRadius: 14,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.height),
                child: AnimatedBuilder(
                  animation: _offsetCtrl,
                  builder: (context, _) {
                    final double offset = _offsetCtrl.value;
                    final double clampedProgress = maxOffset > 0
                        ? (offset.abs() / maxOffset).clamp(0.0, 1.0)
                        : 0.0;
                    final double leftChevronOpacity = isGreen
                        ? 0.0
                        : (1.0 - (clampedProgress * 0.7)).clamp(0.25, 1.0);
                    final double rightChevronOpacity = isGreen
                        ? 0.0
                        : (1.0 - (clampedProgress * 0.7)).clamp(0.25, 1.0);
                    return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Left directional chevrons: <<
                    Positioned(
                      left: 18,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: leftChevronOpacity,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.keyboard_double_arrow_left_rounded,
                                size: 22,
                                color: chevronColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Right directional chevrons: >>
                    Positioned(
                      right: 18,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: rightChevronOpacity,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.keyboard_double_arrow_right_rounded,
                                size: 22,
                                color: chevronColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Centered draggable thumb (left OR right to confirm)
                    Positioned(
                      left: centerLeft - 1.2,
                      top: _inset - 1.2,
                      width: thumbSize,
                      height: thumbSize,
                      child: Transform.translate(
                        offset: Offset(offset, 0),
                        child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: _handleDragStart,
                        onHorizontalDragUpdate: _handleDragUpdate,
                        onHorizontalDragEnd: _handleDragEnd,
                        onHorizontalDragCancel: _settleBack,
                        child: Container(
                          decoration: BoxDecoration(
                            color: thumbBg,
                            shape: BoxShape.circle,
                            boxShadow: isDark
                                ? const [
                                    BoxShadow(
                                      color: Color(0x80000000),
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                    BoxShadow(
                                      color: Color(0x18FFFFFF),
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : const [
                                    BoxShadow(
                                      color: Color(0x24000000),
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                    BoxShadow(
                                      color: Color(0x10000000),
                                      spreadRadius: 1,
                                    ),
                                  ],
                          ),
                          child: Center(
                            child: SizedBox(
                              width: 26,
                              height: 26,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AnimatedOpacity(
                                    duration: const Duration(milliseconds: 140),
                                    opacity: (busy || done) ? 0.0 : 1.0,
                                    child: Icon(
                                      _armed
                                          ? Icons.check_rounded
                                          : (offset < -8
                                              ? Icons.arrow_back_rounded
                                              : (offset > 8
                                                  ? Icons.arrow_forward_rounded
                                                  : Icons.swap_horiz_rounded)),
                                      size: 24,
                                      color: thumbFg,
                                    ),
                                  ),
                                  AnimatedOpacity(
                                    duration: const Duration(milliseconds: 160),
                                    opacity: busy ? 1.0 : 0.0,
                                    child: RotationTransition(
                                      turns: _spinCtrl,
                                      child: CustomPaint(
                                        size: const Size(22, 22),
                                        painter: _SpinnerArcPainter(
                                          trackColor: emerald.withOpacity(0.25),
                                          arcColor: thumbFg,
                                        ),
                                      ),
                                    ),
                                  ),
                                  AnimatedScale(
                                    duration: const Duration(milliseconds: 180),
                                    scale: done ? 1.0 : 0.5,
                                    child: AnimatedOpacity(
                                      duration: const Duration(milliseconds: 160),
                                      opacity: done ? 1.0 : 0.0,
                                      child: Icon(
                                        Icons.check_rounded,
                                        size: 26,
                                        color: thumbFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      ),
                    ),
                  ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
      ),
    );
  }
}

class _SpinnerArcPainter extends CustomPainter {
  const _SpinnerArcPainter({
    required this.trackColor,
    required this.arcColor,
  });

  final Color trackColor;
  final Color arcColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final arcPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 0.55,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_SpinnerArcPainter oldDelegate) =>
      oldDelegate.trackColor != trackColor || oldDelegate.arcColor != arcColor;
}

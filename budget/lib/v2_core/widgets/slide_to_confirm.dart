import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Flutter port of KokonutUI's Slide to Confirm button
/// (https://kokonutui.com/docs/buttons/slide-to-confirm)
/// with elastic overdrag, inverted ink wipe, spinner/check morphing,
/// and tactile drag + commit haptic feedback.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirm,
    this.confirmingLabel = 'Đang lưu...',
    this.doneLabel = 'Đã lưu',
    this.height = 56,
    this.resetAfter = const Duration(milliseconds: 2200),
    this.disabled = false,
  });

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
  static const double _commitAt = 0.90;
  static const double _flickSpeed = 900.0;
  static const double _flickFrom = 0.45;
  static const double _overdrag = 8.0;
  static const int _dragTickSteps = 10;

  late final AnimationController _xCtrl;
  late final AnimationController _coverCtrl;
  late final AnimationController _spinCtrl;

  _SlidePhase _phase = _SlidePhase.idle;
  bool _armed = false;
  double _x = 0.0;
  double _trackWidth = 0.0;
  int _lastTickStep = 0;
  int _runId = 0;

  double get _thumbSize => widget.height - _inset * 2;
  double get _maxX => math.max(0.0, _trackWidth - _thumbSize - _inset * 2);

  @override
  void initState() {
    super.initState();
    _xCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (!mounted) return;
        setState(() => _x = _xCtrl.value);
      });
    _coverCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        if (!mounted) return;
        setState(() {});
      });
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void dispose() {
    _runId += 1;
    _xCtrl.dispose();
    _coverCtrl.dispose();
    _spinCtrl.dispose();
    super.dispose();
  }

  double _band(double raw, double max) {
    if (raw > max) {
      return max + _overdrag * (1.0 - math.exp(-(raw - max) / 40.0));
    }
    if (raw < 0) {
      return -_overdrag * (1.0 - math.exp(raw / 40.0));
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
    _coverCtrl.animateTo(0.0, curve: Curves.easeOutCubic);
    _xCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 280),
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
    _coverCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
    _xCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
    );
    _spinCtrl.stop();
  }

  Future<void> _commit() async {
    final max = _maxX;
    final run = ++_runId;
    if (!mounted) return;
    setState(() {
      _armed = false;
      _phase = _SlidePhase.confirming;
    });
    _spinCtrl.repeat();
    HapticFeedback.heavyImpact();

    _xCtrl.animateTo(
      max,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
    _coverCtrl.animateTo(
      1.0,
      duration: const Duration(milliseconds: 280),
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
    setState(() => _phase = _SlidePhase.done);

    if (widget.resetAfter != null) {
      await Future<void>.delayed(widget.resetAfter!);
      if (run != _runId || !mounted) return;
      _rewind();
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (widget.disabled || _phase != _SlidePhase.idle) return;
    _xCtrl.stop();
    _coverCtrl.stop();
    setState(() {
      _phase = _SlidePhase.dragging;
      _lastTickStep = 0;
    });
    HapticFeedback.selectionClick();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_phase != _SlidePhase.dragging) return;
    final max = _maxX;
    if (max <= 0) return;

    final nextRaw = _x + details.delta.dx;
    final banded = _band(nextRaw, max);
    _xCtrl.value = banded;

    final progress = (banded / max).clamp(0.0, 1.0);
    final step = (progress * _dragTickSteps).floor();
    if (step != _lastTickStep && step > 0 && step < _dragTickSteps) {
      _lastTickStep = step;
      HapticFeedback.selectionClick();
    }

    final shouldArm = progress >= _commitAt;
    if (shouldArm && !_armed) {
      _armed = true;
      HapticFeedback.heavyImpact();
    } else if (!shouldArm && _armed && progress < _commitAt - 0.05) {
      _armed = false;
      HapticFeedback.selectionClick();
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_phase != _SlidePhase.dragging) return;
    final max = _maxX;
    final progress = max > 0 ? (_x / max) : 0.0;
    final vx = details.velocity.pixelsPerSecond.dx;
    final shouldCommit =
        progress >= _commitAt || (vx >= _flickSpeed && progress >= _flickFrom);

    if (shouldCommit) {
      _commit();
    } else {
      _settleBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool busy = _phase == _SlidePhase.confirming;
    final bool done = _phase == _SlidePhase.done;

    // Exact KokonutUI zinc + emerald palette
    final Color trackBg =
        isDark ? const Color(0xFF18181B) : const Color(0xFFF4F4F5);
    final Color trackBorder =
        isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
    final Color idleText =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final Color inkBg = done
        ? (isDark ? const Color(0xFF10B981) : const Color(0xFF059669))
        : (isDark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B));
    final Color inkText = done
        ? (isDark ? const Color(0xFF022C22) : Colors.white)
        : (isDark ? const Color(0xFF18181B) : Colors.white);
    final Color thumbBg = isDark ? const Color(0xFF27272A) : Colors.white;
    final Color thumbFg = isDark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B);
    final Color doneCheckFg =
        isDark ? const Color(0xFF34D399) : const Color(0xFF059669);

    final String activeStageLabel = busy
        ? widget.confirmingLabel
        : (done ? widget.doneLabel : widget.label);

    return Opacity(
      opacity: widget.disabled ? 0.55 : 1.0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _trackWidth = constraints.maxWidth;
          final double max = _maxX;
          final double thumbSize = _thumbSize;
          final double clampedProgress =
              max > 0 ? (_x / max).clamp(0.0, 1.0) : 0.0;
          final double fillOpacity = (_x / 20.0).clamp(0.0, 1.0);
          final double labelOpacity =
              (1.0 - clampedProgress * 0.55).clamp(0.0, 1.0);
          final double cover = _coverCtrl.value;
          final double fillRightEdge =
              (_x + _inset + thumbSize / 2.0).clamp(0.0, _trackWidth);
          final double effectiveFillWidth =
              fillRightEdge + (_trackWidth - fillRightEdge) * cover;

          return Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: trackBg,
              borderRadius: BorderRadius.circular(widget.height),
              border: Border.all(color: trackBorder, width: 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.height),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Base muted label
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: labelOpacity,
                        child: Padding(
                          padding: EdgeInsets.only(left: thumbSize * 0.55),
                          child: Center(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: idleText,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Clipped ink wipe layer with inverted label
                  if (fillOpacity > 0.001 || cover > 0.001)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: cover > 0.001 ? 1.0 : fillOpacity,
                          child: ClipRect(
                            clipper: _WidthClipper(effectiveFillWidth),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut,
                              color: inkBg,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: (_phase == _SlidePhase.idle ||
                                          _phase == _SlidePhase.dragging)
                                      ? thumbSize * 0.55
                                      : 0,
                                  right: (busy || done) ? thumbSize * 0.55 : 0,
                                ),
                                child: Center(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    child: Text(
                                      activeStageLabel,
                                      key: ValueKey(activeStageLabel),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: inkText,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Draggable thumb
                  Positioned(
                    left: _inset - 1 + _x,
                    top: _inset - 1,
                    width: thumbSize,
                    height: thumbSize,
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
                                    blurRadius: 3,
                                    offset: Offset(0, 1),
                                  ),
                                  BoxShadow(
                                    color: Color(0x14FFFFFF),
                                    spreadRadius: 1,
                                  ),
                                ]
                              : const [
                                  BoxShadow(
                                    color: Color(0x1F000000),
                                    blurRadius: 3,
                                    offset: Offset(0, 1),
                                  ),
                                  BoxShadow(
                                    color: Color(0x0F000000),
                                    spreadRadius: 1,
                                  ),
                                ],
                        ),
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                AnimatedOpacity(
                                  duration: const Duration(milliseconds: 180),
                                  opacity: (busy || done) ? 0.0 : 1.0,
                                  child: AnimatedSlide(
                                    duration: const Duration(milliseconds: 180),
                                    offset: _armed
                                        ? const Offset(0.12, 0)
                                        : Offset.zero,
                                    child: Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 20,
                                      color: thumbFg,
                                    ),
                                  ),
                                ),
                                AnimatedOpacity(
                                  duration: const Duration(milliseconds: 180),
                                  opacity: busy ? 1.0 : 0.0,
                                  child: RotationTransition(
                                    turns: _spinCtrl,
                                    child: CustomPaint(
                                      size: const Size(20, 20),
                                      painter: _SpinnerArcPainter(
                                        trackColor: isDark
                                            ? const Color(0xFF3F3F46)
                                            : const Color(0xFFE4E4E7),
                                        arcColor: thumbFg,
                                      ),
                                    ),
                                  ),
                                ),
                                AnimatedScale(
                                  duration: const Duration(milliseconds: 200),
                                  scale: done ? 1.0 : 0.5,
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 180),
                                    opacity: done ? 1.0 : 0.0,
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: 20,
                                      color: doneCheckFg,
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
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WidthClipper extends CustomClipper<Rect> {
  _WidthClipper(this.width);
  final double width;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width.clamp(0.0, size.width), size.height);

  @override
  bool shouldReclip(_WidthClipper oldClipper) => oldClipper.width != width;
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
      ..strokeWidth = 2.4;
    final arcPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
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

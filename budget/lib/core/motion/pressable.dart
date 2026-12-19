// Path: lib/core/motion/pressable.dart
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../haptics/haptic_service.dart';
import 'motion_tokens.dart';

enum PressableScale {
  card(0.97),
  button(0.97),
  icon(0.92);

  const PressableScale(this.value);
  final double value;
}

typedef PressableBuilder = Widget Function(
  BuildContext context,
  bool isPressed,
  double scale,
);

/// Widget nền tảng bọc mọi phần tử tương tác chạm:
/// - Nhấn xuống: scale theo spring (0.97 thẻ/nút, 0.92 icon nhỏ).
/// - Nhả ra: nảy về 1.0 bằng SpringSimulation (tối đa 1 lần vượt nhẹ).
/// - Tự gọi HapticService đúng khoảnh khắc.
/// - Đảm bảo Semantics và vùng chạm tối thiểu 48dp.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.scalePreset = PressableScale.button,
    this.pressedScale,
    this.haptic = Haptic.tap,
    this.longPressHaptic = Haptic.press,
    this.enableHaptic = true,
    this.ensureMinTouchTarget = true,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.semanticsLabel,
    this.semanticsHint,
    this.excludeFromSemantics = false,
  }) : assert(
          child != null || builder != null,
          'Cần truyền child hoặc builder cho Pressable.',
        );

  final Widget? child;
  final PressableBuilder? builder;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final PressableScale scalePreset;
  final double? pressedScale;
  final Haptic haptic;
  final Haptic longPressHaptic;
  final bool enableHaptic;
  final bool ensureMinTouchTarget;
  final HitTestBehavior hitTestBehavior;
  final String? semanticsLabel;
  final String? semanticsHint;
  final bool excludeFromSemantics;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isPressed = false;

  double get _targetPressedScale =>
      widget.pressedScale ?? widget.scalePreset.value;

  bool get _interactive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateScale(double target) {
    if (!ProExperienceScope.shouldAnimate(context)) {
      _controller.value = 1.0;
      return;
    }
    final SpringSimulation sim = SpringSimulation(
      Motion.spring,
      _controller.value,
      target,
      _controller.velocity,
    );
    _controller.animateWith(sim);
  }

  void _handleTapDown(TapDownDetails _) {
    if (!_interactive) return;
    setState(() => _isPressed = true);
    _animateScale(_targetPressedScale);
  }

  void _handleTapUp(TapUpDetails _) {
    if (!_interactive) return;
    setState(() => _isPressed = false);
    _animateScale(1.0);
    if (widget.enableHaptic) {
      ProExperienceScope.hapticsOf(context).play(widget.haptic);
    }
    widget.onTap?.call();
  }

  void _handleTapCancel() {
    if (!_isPressed) return;
    setState(() => _isPressed = false);
    _animateScale(1.0);
  }

  void _handleLongPress() {
    if (!_interactive || widget.onLongPress == null) return;
    if (widget.enableHaptic) {
      ProExperienceScope.hapticsOf(context).play(widget.longPressHaptic);
    }
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? staticChild) {
        final double scale =
            ProExperienceScope.shouldAnimate(context) ? _controller.value : 1.0;
        final Widget inner = widget.builder != null
            ? widget.builder!(context, _isPressed, scale)
            : staticChild!;
        return Transform.scale(
          scale: scale,
          alignment: Alignment.center,
          child: inner,
        );
      },
      child: widget.child,
    );

    if (widget.ensureMinTouchTarget) {
      content = ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: content,
      );
    }

    content = GestureDetector(
      behavior: widget.hitTestBehavior,
      onTapDown: _interactive ? _handleTapDown : null,
      onTapUp: _interactive && widget.onTap != null ? _handleTapUp : null,
      onTapCancel: _interactive ? _handleTapCancel : null,
      onLongPress: _interactive && widget.onLongPress != null
          ? _handleLongPress
          : null,
      child: content,
    );

    if (widget.excludeFromSemantics) return content;

    return Semantics(
      button: true,
      enabled: _interactive,
      label: widget.semanticsLabel,
      hint: widget.semanticsHint,
      onTap: _interactive ? widget.onTap : null,
      onLongPress: _interactive ? widget.onLongPress : null,
      child: content,
    );
  }
}

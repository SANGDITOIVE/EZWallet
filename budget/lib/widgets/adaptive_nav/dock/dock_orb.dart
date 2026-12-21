// Path: lib/widgets/adaptive_nav/dock/dock_orb.dart
import 'dart:ui';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared circular floating orb powering both `NavOrb` and `AddOrb` in the
/// tablet Dock so navigation and quick transaction entry visibly belong to the
/// same design family.
class DockOrb extends StatefulWidget {
  const DockOrb({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.focusRingColor,
    this.shadows = const <BoxShadow>[],
    this.enableBlur = false,
    this.blurSigma = 0.0,
    this.isExpanded = false,
    this.rotateIconWhenExpanded = false,
    this.diameter = DockTokens.orbDiameter,
    this.iconSize = DockTokens.orbIconSize,
    this.badgeCount = 0,
    this.onLongPressStart,
    this.onLongPressMoveUpdate,
    this.onLongPressEnd,
    this.semanticLabel,
    this.focusNode,
    this.isDragging = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final Color? focusRingColor;
  final List<BoxShadow> shadows;
  final bool enableBlur;
  final double blurSigma;
  final bool isExpanded;
  final bool rotateIconWhenExpanded;
  final double diameter;
  final double iconSize;
  final int badgeCount;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;
  final GestureLongPressEndCallback? onLongPressEnd;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool isDragging;

  @override
  State<DockOrb> createState() => _DockOrbState();
}

class _DockOrbState extends State<DockOrb> {
  bool _hovered = false;
  bool _focused = false;

  void _handleActivate() {
    HapticService.instance.play(Haptic.press);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);
    final Color effectiveBg = _hovered
        ? Color.alphaBlend(
            widget.foregroundColor.withOpacity(0.10),
            widget.backgroundColor,
          )
        : widget.backgroundColor;

    final Widget innerIcon = AnimatedRotation(
      turns: (widget.rotateIconWhenExpanded && widget.isExpanded) ? 0.125 : 0.0,
      duration: shouldAnimate
          ? const Duration(milliseconds: 220)
          : Duration.zero,
      curve: Curves.easeOutCubic,
      child: Icon(
        widget.isExpanded && !widget.rotateIconWhenExpanded
            ? Icons.close_rounded
            : widget.icon,
        size: widget.iconSize,
        color: widget.foregroundColor,
      ),
    );

    final Widget circleCore = AnimatedContainer(
      duration:
          shouldAnimate ? const Duration(milliseconds: 160) : Duration.zero,
      curve: Curves.easeOutCubic,
      width: widget.diameter,
      height: widget.diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: effectiveBg,
        border: _focused
            ? Border.all(
                color: widget.focusRingColor ?? widget.foregroundColor,
                width: 2.5,
              )
            : (widget.borderColor != null
                ? Border.all(color: widget.borderColor!, width: 1.0)
                : null),
        boxShadow: widget.isDragging
            ? <BoxShadow>[
                ...widget.shadows,
                BoxShadow(
                  color: Colors.black.withOpacity(0.20),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ]
            : widget.shadows,
      ),
      child: Center(child: innerIcon),
    );

    final Widget surface = widget.enableBlur && widget.blurSigma > 0
        ? ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: widget.blurSigma,
                sigmaY: widget.blurSigma,
              ),
              child: circleCore,
            ),
          )
        : circleCore;

    final Widget badged = widget.badgeCount > 0
        ? Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              surface,
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Center(
                    child: Text(
                      widget.badgeCount > 99 ? '99+' : '${widget.badgeCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          )
        : surface;

    return Semantics(
      button: true,
      expanded: widget.isExpanded,
      label: widget.semanticLabel ?? widget.tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.tooltip,
        preferBelow: false,
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          mouseCursor: widget.isDragging
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.click,
          onShowHoverHighlight: (bool v) {
            if (_hovered != v) setState(() => _hovered = v);
          },
          onShowFocusHighlight: (bool v) {
            if (_focused != v) setState(() => _focused = v);
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _handleActivate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleActivate,
            onLongPressStart: widget.onLongPressStart,
            onLongPressMoveUpdate: widget.onLongPressMoveUpdate,
            onLongPressEnd: widget.onLongPressEnd,
            child: AnimatedScale(
              scale: widget.isDragging ? 1.08 : 1.0,
              duration: shouldAnimate
                  ? const Duration(milliseconds: 140)
                  : Duration.zero,
              curve: Curves.easeOutCubic,
              child: SpringPressFeedback(
                pressedScale: 0.92,
                child: badged,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

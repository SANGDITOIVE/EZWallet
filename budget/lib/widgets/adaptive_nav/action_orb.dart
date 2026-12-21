// Path: lib/widgets/adaptive_nav/action_orb.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/widgets/adaptive_nav/tablet_nav_skin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Detached circular `+` action orb rendered exclusively on tablet windows
/// (`>= 600dp`), floating at the exact same left-edge position on every screen
/// (fixes T14 while leaving mobile's docked U-notch `+` button untouched).
class TabletActionOrb extends StatefulWidget {
  const TabletActionOrb({
    super.key,
    required this.onPressed,
    required this.tooltip,
    this.isExpanded = false,
    this.skinOverride,
    this.diameter = NavTokens.actionOrbDiameter,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final bool isExpanded;
  final TabletNavSkin? skinOverride;
  final double diameter;

  @override
  State<TabletActionOrb> createState() => _TabletActionOrbState();
}

class _TabletActionOrbState extends State<TabletActionOrb> {
  bool _focused = false;
  bool _hovered = false;

  void _trigger() {
    HapticService.instance.play(Haptic.press);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final TabletNavSkin skin = widget.skinOverride ?? TabletNavSkin.of(context);
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);

    final Widget icon = AnimatedRotation(
      turns: widget.isExpanded ? 0.125 : 0.0,
      duration: shouldAnimate ? NavTokens.indicatorDuration : Duration.zero,
      curve: NavTokens.indicatorCurve,
      child: Icon(
        Icons.add_rounded,
        size: NavTokens.actionOrbIconSize,
        color: skin.orbForeground,
      ),
    );

    final Widget orb = AnimatedContainer(
      duration: shouldAnimate ? const Duration(milliseconds: 160) : Duration.zero,
      width: widget.diameter,
      height: widget.diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _hovered
            ? Color.alphaBlend(
                skin.orbForeground.withOpacity(0.08),
                skin.orbBackground,
              )
            : skin.orbBackground,
        border: _focused
            ? Border.all(color: skin.focusRingColor, width: 2.5)
            : (skin.orbBorder != null
                ? Border.all(color: skin.orbBorder!, width: 1.0)
                : null),
        boxShadow: skin.orbShadow,
      ),
      child: Center(child: icon),
    );

    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        preferBelow: false,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowFocusHighlight: (v) {
            if (_focused != v) setState(() => _focused = v);
          },
          onShowHoverHighlight: (v) {
            if (_hovered != v) setState(() => _hovered = v);
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _trigger();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _trigger,
            child: SpringPressFeedback(
              pressedScale: 0.92,
              child: orb,
            ),
          ),
        ),
      ),
    );
  }
}

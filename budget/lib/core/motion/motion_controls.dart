// Path: lib/core/motion/motion_controls.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../haptics/haptic_service.dart';
import '../theme/pro_surface_decoration.dart';
import '../theme/pro_tokens.dart';
import 'motion_tokens.dart';
import 'pressable.dart';

/// 1) Bottom Navigation Pill với nền `accentSoft` trượt theo spring
/// và icon nảy 1 -> 1.1 -> 1.
@immutable
class ProBottomNavItem {
  const ProBottomNavItem({
    required this.icon,
    this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData? activeIcon;
  final String label;
}

class ProBottomNavPill extends StatefulWidget {
  const ProBottomNavPill({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onChanged,
    this.height = 64,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.padding = const EdgeInsets.all(6),
  }) : assert(items.length >= 2);

  final List<ProBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final BorderRadius borderRadius;
  final EdgeInsets padding;

  @override
  State<ProBottomNavPill> createState() => _ProBottomNavPillState();
}

class _ProBottomNavPillState extends State<ProBottomNavPill>
    with TickerProviderStateMixin {
  late final AnimationController _pillIndexController;
  late final AnimationController _iconBounceController;

  @override
  void initState() {
    super.initState();
    _pillIndexController = AnimationController.unbounded(
      vsync: this,
      value: widget.currentIndex.toDouble(),
    );
    _iconBounceController = AnimationController(
      vsync: this,
      duration: Motion.base,
    );
  }

  @override
  void didUpdateWidget(ProBottomNavPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      if (ProExperienceScope.shouldAnimate(context)) {
        _pillIndexController.animateWith(
          SpringSimulation(
            Motion.springSnappy,
            _pillIndexController.value,
            widget.currentIndex.toDouble(),
            _pillIndexController.velocity,
          ),
        );
        _iconBounceController.forward(from: 0.0);
      } else {
        _pillIndexController.value = widget.currentIndex.toDouble();
      }
    }
  }

  @override
  void dispose() {
    _pillIndexController.dispose();
    _iconBounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;

    return RepaintBoundary(
      child: ProElevatedSurface(
        borderRadius: widget.borderRadius,
        padding: widget.padding,
        child: SizedBox(
          height: widget.height - widget.padding.vertical,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double itemWidth =
                  constraints.maxWidth / widget.items.length;

              return Stack(
                children: <Widget>[
                  // Nền accentSoft trượt bằng spring
                  AnimatedBuilder(
                    animation: _pillIndexController,
                    builder: (BuildContext context, Widget? _) {
                      final double left = _pillIndexController.value
                              .clamp(0.0, (widget.items.length - 1).toDouble()) *
                          itemWidth;
                      return Positioned(
                        left: left,
                        top: 0,
                        bottom: 0,
                        width: itemWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: t.borderGlow,
                              width: 0.75,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Row(
                    children: List<Widget>.generate(widget.items.length, (int i) {
                      final bool selected = i == widget.currentIndex;
                      final ProBottomNavItem item = widget.items[i];

                      return Expanded(
                        child: Pressable(
                          haptic: Haptic.select,
                          scalePreset: PressableScale.icon,
                          semanticsLabel: item.label,
                          onTap: () {
                            if (i != widget.currentIndex) {
                              widget.onChanged(i);
                            }
                          },
                          child: AnimatedBuilder(
                            animation: _iconBounceController,
                            builder: (BuildContext context, Widget? _) {
                              // 1.0 -> 1.1 -> 1.0 cho tab vừa chọn
                              final double bounce = selected
                                  ? 1.0 +
                                      0.1 *
                                          math.sin(
                                            _iconBounceController.value *
                                                math.pi,
                                          )
                                  : 1.0;

                              return Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Transform.scale(
                                    scale: bounce,
                                    child: Icon(
                                      selected
                                          ? (item.activeIcon ?? item.icon)
                                          : item.icon,
                                      size: 22,
                                      color: selected
                                          ? t.textPrimary
                                          : t.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  AnimatedContainer(
                                    duration: ProExperienceScope.motionOf(context)
                                        .resolveDuration(context, Motion.fast),
                                    width: selected ? 4 : 0,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: t.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 2) FAB "+" Speed-Dial: xoay "+" thành "×" bằng spring, các nút con bung stagger 40ms,
/// scrim mờ dần dùng OverlayPortal (không ảnh hưởng bố cục Scaffold).
@immutable
class ProSpeedDialAction {
  const ProSpeedDialAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
}

class ProSpeedDialFab extends StatefulWidget {
  const ProSpeedDialFab({
    super.key,
    required this.actions,
    this.size = 56,
    this.semanticLabel = 'Thêm giao dịch',
  });

  final List<ProSpeedDialAction> actions;
  final double size;
  final String semanticLabel;

  @override
  State<ProSpeedDialFab> createState() => _ProSpeedDialFabState();
}

class _ProSpeedDialFabState extends State<ProSpeedDialFab>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _overlayController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();
  late final AnimationController _controller;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Motion.base,
      reverseDuration: Motion.fast,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_open) {
      _close();
    } else {
      _openDial();
    }
  }

  void _openDial() {
    setState(() => _open = true);
    _overlayController.show();
    if (ProExperienceScope.shouldAnimate(context)) {
      _controller.animateWith(
        SpringSimulation(Motion.spring, _controller.value, 1.0, 0),
      );
    } else {
      _controller.value = 1.0;
    }
  }

  Future<void> _close() async {
    if (!_open) return;
    setState(() => _open = false);
    if (ProExperienceScope.shouldAnimate(context)) {
      await _controller.reverse();
    } else {
      _controller.value = 0.0;
    }
    if (mounted && !_open) {
      _overlayController.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;

    return OverlayPortal(
      controller: _overlayController,
      overlayChildBuilder: (BuildContext context) {
        return Stack(
          children: <Widget>[
            // Scrim mờ dần
            Positioned.fill(
              child: GestureDetector(
                onTap: _close,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (BuildContext context, Widget? _) {
                    final double opacity =
                        (_controller.value.clamp(0.0, 1.0)) * 0.45;
                    return ColoredBox(
                      color: Colors.black.withAlpha((opacity * 255).round()),
                    );
                  },
                ),
              ),
            ),
            // Các nút con bung stagger 40ms ngay phía trên FAB
            CompositedTransformFollower(
              link: _layerLink,
              targetAnchor: Alignment.topRight,
              followerAnchor: Alignment.bottomRight,
              offset: const Offset(0, -14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List<Widget>.generate(widget.actions.length, (int i) {
                  // Nút gần FAB nhất xuất hiện trước
                  final int reverseIndex = widget.actions.length - 1 - i;
                  final ProSpeedDialAction action = widget.actions[i];
                  final double start = (reverseIndex * 0.14).clamp(0.0, 0.55);
                  final double end = (start + 0.45).clamp(0.0, 1.0);

                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (BuildContext context, Widget? child) {
                      final double raw = _controller.value.clamp(0.0, 1.0);
                      final double progress = ((raw - start) / (end - start))
                          .clamp(0.0, 1.0);
                      final double curved = Motion.easeOut.transform(progress);

                      return Opacity(
                        opacity: curved,
                        child: Transform.translate(
                          offset: Offset(0, (1 - curved) * 14),
                          child: Transform.scale(
                            scale: 0.9 + 0.1 * curved,
                            alignment: Alignment.centerRight,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Pressable(
                        haptic: Haptic.tap,
                        scalePreset: PressableScale.button,
                        semanticsLabel: action.label,
                        onTap: () {
                          _close();
                          action.onTap();
                        },
                        child: ProElevatedSurface(
                          borderRadius: BorderRadius.circular(14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                action.label,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(
                                action.icon,
                                size: 20,
                                color: action.color ?? t.textPrimary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        );
      },
      child: CompositedTransformTarget(
        link: _layerLink,
        child: Pressable(
          haptic: Haptic.press,
          scalePreset: PressableScale.icon,
          semanticsLabel: widget.semanticLabel,
          onTap: _toggle,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              gradient: t.gradButton,
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                t.shadowAmbient,
                t.shadowKey,
                if (t.isDark)
                  BoxShadow(
                    color: t.accentGlow,
                    blurRadius: 18,
                    spreadRadius: -4,
                  ),
              ],
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) {
                final double angle =
                    (_controller.value.clamp(0.0, 1.2)) * (math.pi / 4);
                return Transform.rotate(
                  angle: angle,
                  child: Icon(
                    Icons.add_rounded,
                    color: t.textOnAccent,
                    size: 28,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 3) Switch với thumb chuyển động bằng spring, track đổi màu mượt + Haptic.toggle.
class ProSwitch extends StatefulWidget {
  const ProSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 50,
    this.height = 30,
    this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double width;
  final double height;
  final String? semanticsLabel;

  @override
  State<ProSwitch> createState() => _ProSwitchState();
}

class _ProSwitchState extends State<ProSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _thumbController;

  @override
  void initState() {
    super.initState();
    _thumbController = AnimationController.unbounded(
      vsync: this,
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(ProSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final double target = widget.value ? 1.0 : 0.0;
      if (ProExperienceScope.shouldAnimate(context)) {
        _thumbController.animateWith(
          SpringSimulation(
            Motion.springSnappy,
            _thumbController.value,
            target,
            _thumbController.velocity,
          ),
        );
      } else {
        _thumbController.value = target;
      }
    }
  }

  @override
  void dispose() {
    _thumbController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final bool enabled = widget.onChanged != null;
    final double thumbSize = widget.height - 6;
    final double travel = widget.width - thumbSize - 6;

    return Semantics(
      toggled: widget.value,
      enabled: enabled,
      label: widget.semanticsLabel,
      child: Pressable(
        enabled: enabled,
        haptic: Haptic.toggle,
        scalePreset: PressableScale.button,
        excludeFromSemantics: true,
        onTap: enabled ? () => widget.onChanged!(!widget.value) : null,
        child: Center(
          child: AnimatedBuilder(
            animation: _thumbController,
            builder: (BuildContext context, Widget? _) {
              final double progress = _thumbController.value.clamp(0.0, 1.0);
              final Color trackColor = Color.lerp(
                    t.borderStrong,
                    t.accent,
                    progress,
                  ) ??
                  t.borderStrong;

              return Container(
                width: widget.width,
                height: widget.height,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: enabled ? trackColor : trackColor.withAlpha(110),
                  borderRadius: BorderRadius.circular(widget.height / 2),
                ),
                child: Stack(
                  children: <Widget>[
                    Positioned(
                      left: _thumbController.value.clamp(-0.08, 1.08) * travel,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: thumbSize,
                        height: thumbSize,
                        decoration: BoxDecoration(
                          color: widget.value ? t.textOnAccent : t.surface,
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[t.shadowAmbient],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 4) Segmented Control / Tab với track chìm và thumb nổi trượt bằng spring.
class ProSegmentedControl<T> extends StatefulWidget {
  const ProSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
    this.height = 40,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  }) : assert(values.length >= 2);

  final List<T> values;
  final T selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onChanged;
  final double height;
  final BorderRadius borderRadius;

  @override
  State<ProSegmentedControl<T>> createState() => _ProSegmentedControlState<T>();
}

class _ProSegmentedControlState<T> extends State<ProSegmentedControl<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _indexController;

  int get _selectedIndex {
    final int idx = widget.values.indexOf(widget.selected);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    _indexController = AnimationController.unbounded(
      vsync: this,
      value: _selectedIndex.toDouble(),
    );
  }

  @override
  void didUpdateWidget(ProSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      final double target = _selectedIndex.toDouble();
      if (ProExperienceScope.shouldAnimate(context)) {
        _indexController.animateWith(
          SpringSimulation(
            Motion.springSnappy,
            _indexController.value,
            target,
            _indexController.velocity,
          ),
        );
      } else {
        _indexController.value = target;
      }
    }
  }

  @override
  void dispose() {
    _indexController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;

    return Container(
      height: widget.height,
      padding: const EdgeInsets.all(3),
      decoration: ProFlatRowDecoration.sunkenTrack(
        t,
        borderRadius: widget.borderRadius,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double tabWidth = constraints.maxWidth / widget.values.length;

          return Stack(
            children: <Widget>[
              AnimatedBuilder(
                animation: _indexController,
                builder: (BuildContext context, Widget? _) {
                  final double left = _indexController.value
                          .clamp(0.0, (widget.values.length - 1).toDouble()) *
                      tabWidth;
                  return Positioned(
                    left: left,
                    top: 0,
                    bottom: 0,
                    width: tabWidth,
                    child: ProElevatedSurface(
                      borderRadius: BorderRadius.circular(9),
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
              Row(
                children: List<Widget>.generate(widget.values.length, (int i) {
                  final T val = widget.values[i];
                  final bool isSelected = val == widget.selected;
                  final String label = widget.labelBuilder(val);

                  return Expanded(
                    child: Pressable(
                      haptic: Haptic.select,
                      ensureMinTouchTarget: false,
                      scalePreset: PressableScale.button,
                      semanticsLabel: label,
                      onTap: () {
                        if (!isSelected) widget.onChanged(val);
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: ProExperienceScope.motionOf(context)
                              .resolveDuration(context, Motion.fast),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            color:
                                isSelected ? t.textPrimary : t.textSecondary,
                          ),
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 5) Transition riêng cho thao tác THÊM và XOÁ hàng giao dịch (AnimatedList).
/// Hàng khi cuộn thông thường hoàn toàn tĩnh để đảm bảo 55–90+ FPS.
class ProTransactionTransition extends StatefulWidget {
  const ProTransactionTransition({
    super.key,
    required this.animation,
    required this.child,
    this.isRemoval = false,
  });

  final Animation<double> animation;
  final Widget child;
  final bool isRemoval;

  @override
  State<ProTransactionTransition> createState() =>
      _ProTransactionTransitionState();
}

class _ProTransactionTransitionState extends State<ProTransactionTransition> {
  late CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    _curved = CurvedAnimation(
      parent: widget.animation,
      curve: Motion.easeOut,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant ProTransactionTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _curved.dispose();
      _curved = CurvedAnimation(
        parent: widget.animation,
        curve: Motion.easeOut,
        reverseCurve: Curves.easeInCubic,
      );
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ProExperienceScope.shouldAnimate(context)) return widget.child;

    if (widget.isRemoval) {
      return SizeTransition(
        sizeFactor: _curved,
        axisAlignment: -1.0,
        child: FadeTransition(
          opacity: _curved,
          child: widget.child,
        ),
      );
    }

    return FadeTransition(
      opacity: _curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -0.15),
          end: Offset.zero,
        ).animate(_curved),
        child: widget.child,
      ),
    );
  }
}

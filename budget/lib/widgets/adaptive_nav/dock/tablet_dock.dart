// Path: lib/widgets/adaptive_nav/dock/tablet_dock.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/widgets/adaptive_nav/dock/bubble_menu.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_avoidance.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_orb.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _OpenMenu { none, nav, add }

/// Unified floating tablet **Dock** housing both navigation (`NavOrb` or fixed
/// `TabletFloatingNavPill` in Rail mode) and quick transaction entry (`AddOrb`).
///
/// Strictly tablet-only (`width >= 600dp`). Never instantiated on phone windows.
class TabletDock extends StatefulWidget {
  const TabletDock({
    super.key,
    required this.settings,
    required this.insets,
    required this.navItems,
    required this.selectedNavId,
    required this.currentNavIcon,
    required this.onSelectNav,
    required this.addPrimaryItems,
    this.addSecondaryItems = const <BubbleItemData>[],
    this.addBottomStrip,
    this.addBottomStripBuilder,
    required this.navTooltip,
    required this.addTooltip,
    required this.navGroupLabel,
    required this.addGroupLabel,
    required this.positionLabelBuilder,
    required this.onSaveNormalizedY,
    this.isScrollingNotifier,
    this.isSuppressed = false,
    this.isHoldOverlayActive = false,
    this.blockDismiss = false,
    this.onAddMenuDismissed,
    this.dismissMenuRevision,
    this.isVi = true,
    this.skinOverride,
    this.avoidanceRegistry,
    this.pendingReviewCount = 0,
  });

  final DockSettings settings;
  final EdgeInsets insets;
  final List<TabletNavItem> navItems;
  final String selectedNavId;
  final IconData currentNavIcon;
  final ValueChanged<String> onSelectNav;
  final List<BubbleItemData> addPrimaryItems;
  final List<BubbleItemData> addSecondaryItems;
  final Widget? addBottomStrip;
  final Widget Function(VoidCallback dismiss)? addBottomStripBuilder;
  final String navTooltip;
  final String addTooltip;
  final String navGroupLabel;
  final String addGroupLabel;
  final String Function(int index, int total) positionLabelBuilder;
  final void Function(Orientation orientation, DockSide side, double normalizedY)
      onSaveNormalizedY;
  final ValueNotifier<bool>? isScrollingNotifier;
  final bool isSuppressed;
  final bool isHoldOverlayActive;
  final bool blockDismiss;
  final VoidCallback? onAddMenuDismissed;
  final ValueNotifier<int>? dismissMenuRevision;
  final bool isVi;
  final DockSkin? skinOverride;
  final DockAvoidanceRegistry? avoidanceRegistry;
  final int pendingReviewCount;

  @override
  State<TabletDock> createState() => _TabletDockState();
}

class _TabletDockState extends State<TabletDock> {
  _OpenMenu _openMenu = _OpenMenu.none;
  bool _isIdleDimmed = false;
  bool _isScrolling = false;
  bool _isDragging = false;
  bool _isHovered = false;
  double? _dragTopY;
  double _dragStartFingerY = 0.0;
  double _dragStartTopY = 0.0;
  Timer? _idleTimer;

  DockAvoidanceRegistry get _avoidance =>
      widget.avoidanceRegistry ?? DockAvoidanceRegistry.instance;

  @override
  void initState() {
    super.initState();
    _avoidance.addListener(_onAvoidanceChanged);
    widget.isScrollingNotifier?.addListener(_onScrollChanged);
    widget.dismissMenuRevision?.addListener(_onExternalDismissRequested);
    _scheduleIdleDim();
  }

  void _onExternalDismissRequested() {
    if (mounted) {
      _closeMenu(fromUser: false);
    }
  }

  @override
  void didUpdateWidget(covariant TabletDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avoidanceRegistry != widget.avoidanceRegistry) {
      (oldWidget.avoidanceRegistry ?? DockAvoidanceRegistry.instance)
          .removeListener(_onAvoidanceChanged);
      _avoidance.addListener(_onAvoidanceChanged);
    }
    if (oldWidget.isScrollingNotifier != widget.isScrollingNotifier) {
      oldWidget.isScrollingNotifier?.removeListener(_onScrollChanged);
      widget.isScrollingNotifier?.addListener(_onScrollChanged);
    }
    if (oldWidget.dismissMenuRevision != widget.dismissMenuRevision) {
      oldWidget.dismissMenuRevision?.removeListener(_onExternalDismissRequested);
      widget.dismissMenuRevision?.addListener(_onExternalDismissRequested);
    }
    if ((widget.isSuppressed && !widget.isHoldOverlayActive ||
            oldWidget.settings.mode != widget.settings.mode ||
            oldWidget.settings.side != widget.settings.side) &&
        _openMenu != _OpenMenu.none) {
      _openMenu = _OpenMenu.none;
    }
    if (oldWidget.settings.autoDim != widget.settings.autoDim) {
      if (!widget.settings.autoDim) {
        _idleTimer?.cancel();
        _isIdleDimmed = false;
      } else {
        _scheduleIdleDim();
      }
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _avoidance.removeListener(_onAvoidanceChanged);
    widget.isScrollingNotifier?.removeListener(_onScrollChanged);
    widget.dismissMenuRevision?.removeListener(_onExternalDismissRequested);
    super.dispose();
  }

  void _onAvoidanceChanged() {
    if (mounted) setState(() {});
  }

  void _onScrollChanged() {
    final bool scrolling = widget.isScrollingNotifier?.value ?? false;
    if (scrolling != _isScrolling && mounted) {
      setState(() {
        _isScrolling = scrolling;
        if (scrolling) {
          _idleTimer?.cancel();
        } else {
          _scheduleIdleDim();
        }
      });
    }
  }

  void _markActive() {
    if (_isIdleDimmed) {
      setState(() => _isIdleDimmed = false);
    }
    _scheduleIdleDim();
  }

  void _scheduleIdleDim() {
    _idleTimer?.cancel();
    if (!widget.settings.autoDim || _openMenu != _OpenMenu.none || _isHovered) {
      return;
    }
    _idleTimer = Timer(DockTokens.idleDimDelay, () {
      if (!mounted ||
          !widget.settings.autoDim ||
          _openMenu != _OpenMenu.none ||
          _isDragging ||
          _isHovered) {
        return;
      }
      setState(() => _isIdleDimmed = true);
    });
  }

  void _toggleMenu(_OpenMenu target) {
    _markActive();
    setState(() {
      _openMenu = _openMenu == target ? _OpenMenu.none : target;
      if (_openMenu != _OpenMenu.none) {
        _idleTimer?.cancel();
        _isIdleDimmed = false;
      } else {
        _scheduleIdleDim();
      }
    });
  }

  void _closeMenu({bool fromUser = false}) {
    if (_openMenu == _OpenMenu.none) return;
    if (fromUser && widget.blockDismiss) return;
    final bool wasAdd = _openMenu == _OpenMenu.add;
    setState(() => _openMenu = _OpenMenu.none);
    if (wasAdd) {
      widget.onAddMenuDismissed?.call();
    }
    _scheduleIdleDim();
  }

  double _clusterHeight() {
    if (widget.settings.mode == DockMode.rail) {
      final double pillH =
          widget.navItems.length * NavTokens.verticalItemHeight +
              NavTokens.verticalPillVerticalPadding * 2 +
              2.0; // matches FloatingNavPill
      return DockTokens.orbDiameter + DockTokens.orbGap + pillH;
    }
    return DockTokens.verticalClusterHeight;
  }

  double _clusterWidth() {
    if (widget.settings.mode == DockMode.rail) {
      return NavTokens.verticalPillWidth;
    }
    return DockTokens.orbDiameter;
  }

  @override
  Widget build(BuildContext context) {
    final Size windowSize = MediaQuery.sizeOf(context);
    final Orientation orientation = windowSize.width >= windowSize.height
        ? Orientation.landscape
        : Orientation.portrait;
    final DockSkin skin = widget.skinOverride ?? DockSkin.of(context);
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);
    final bool accessibleNav =
        widget.settings.listMode || MediaQuery.accessibleNavigationOf(context);
    final DockSide side = widget.settings.side;

    final double clusterW = _clusterWidth();
    final double clusterH = _clusterHeight();
    final Rect bounds = Rect.fromLTWH(0, 0, windowSize.width, windowSize.height);
    final double minY = math.max(
      DockTokens.safeAreaEdgeMin,
      widget.insets.top + 8.0,
    );
    final double maxY = math.max(
      minY,
      windowSize.height -
          math.max(DockTokens.safeAreaEdgeMin, widget.insets.bottom + 8.0) -
          clusterH,
    );

    final double normalizedY =
        widget.settings.resolveNormalizedY(orientation, side);
    final double rawTopY =
        _dragTopY ?? (minY + (maxY - minY) * normalizedY);
    final double dockLeft = side == DockSide.left
        ? (widget.insets.left + DockTokens.edgeMargin)
        : (windowSize.width - widget.insets.right - DockTokens.edgeMargin - clusterW);

    final double resolvedTopY = _isDragging
        ? rawTopY.clamp(minY, maxY)
        : resolveDockTopY(
            desiredTopY: rawTopY,
            clusterHeight: clusterH,
            dockLeft: dockLeft,
            dockWidth: clusterW,
            minY: minY,
            maxY: maxY,
            obstacles: _avoidance.rects,
          );

    // Effective opacity & scroll nudge (never disappears completely while idle).
    double targetOpacity = DockTokens.activeOpacity;
    double nudgeX = 0.0;
    if (widget.isSuppressed) {
      targetOpacity = 0.0;
    } else if (_openMenu == _OpenMenu.none && !_isDragging && !_isHovered) {
      if (_isScrolling && widget.settings.autoDim) {
        targetOpacity = DockTokens.scrollDimOpacity;
        if (shouldAnimate) {
          nudgeX = side == DockSide.right
              ? DockTokens.scrollNudgePx
              : -DockTokens.scrollNudgePx;
        }
      } else if (_isIdleDimmed && widget.settings.autoDim) {
        targetOpacity = DockTokens.idleDimOpacity;
      }
    }

    // Build Nav bubble items from NavPrefs / TabletNavItem descriptors.
    final List<BubbleItemData> navBubbleItems = widget.navItems
        .map(
          (TabletNavItem item) => BubbleItemData(
            id: item.id,
            label: item.label,
            tooltip: item.tooltip,
            icon: item.fallbackIcon,
            iconScale: item.iconScale,
            isSelected: item.id == widget.selectedNavId,
            onTap: () => widget.onSelectNav(item.id),
          ),
        )
        .toList(growable: false);

    // Compute orb anchor centers inside window coordinates.
    final double orbCenterX = dockLeft + clusterW / 2.0 + nudgeX;
    final double navOrbCenterY = resolvedTopY + DockTokens.orbDiameter / 2.0;
    final double addOrbCenterY = widget.settings.mode == DockMode.rail
        ? (resolvedTopY + DockTokens.orbDiameter / 2.0)
        : (resolvedTopY +
            DockTokens.orbDiameter +
            DockTokens.orbGap +
            DockTokens.orbDiameter / 2.0);

    void onDragStart(LongPressStartDetails d) {
      HapticService.instance.play(Haptic.snap);
      _closeMenu();
      setState(() {
        _isDragging = true;
        _isIdleDimmed = false;
        _dragStartFingerY = d.globalPosition.dy;
        _dragStartTopY = resolvedTopY;
        _dragTopY = resolvedTopY;
      });
    }

    void onDragUpdate(LongPressMoveUpdateDetails d) {
      if (!_isDragging) return;
      final double nextY =
          (_dragStartTopY + (d.globalPosition.dy - _dragStartFingerY))
              .clamp(minY, maxY);
      setState(() => _dragTopY = nextY);
    }

    void onDragEnd(LongPressEndDetails _) {
      if (!_isDragging) return;
      final double finalY = (_dragTopY ?? resolvedTopY).clamp(minY, maxY);
      final double norm = maxY <= minY
          ? DockTokens.defaultNormalizedY
          : ((finalY - minY) / (maxY - minY)).clamp(0.0, 1.0);
      HapticService.instance.play(Haptic.snap);
      setState(() {
        _isDragging = false;
        _dragTopY = null;
      });
      widget.onSaveNormalizedY(orientation, side, norm);
      _scheduleIdleDim();
    }

    final Widget navOrb = DockOrb(
      key: const ValueKey<String>('dock_nav_orb'),
      icon: widget.currentNavIcon,
      tooltip: widget.navTooltip,
      backgroundColor: skin.navOrbBg,
      foregroundColor: skin.navOrbFg,
      borderColor: skin.navOrbBorder,
      focusRingColor: skin.focusRingColor,
      shadows: skin.shadow,
      enableBlur: skin.enableBlur,
      blurSigma: skin.blurSigma,
      isExpanded: _openMenu == _OpenMenu.nav,
      badgeCount: widget.pendingReviewCount,
      isDragging: _isDragging,
      onPressed: () => _toggleMenu(_OpenMenu.nav),
      onLongPressStart: onDragStart,
      onLongPressMoveUpdate: onDragUpdate,
      onLongPressEnd: onDragEnd,
    );

    final Widget addOrb = DemoTourTarget(
      id: DemoTourTargetIds.quickAddPlus,
      borderRadius: 28,
      child: DockOrb(
        key: const ValueKey<String>('dock_add_orb'),
        icon: Icons.add_rounded,
        tooltip: widget.addTooltip,
        backgroundColor: skin.addOrbBg,
        foregroundColor: skin.addOrbFg,
        borderColor: skin.addOrbBorder,
        focusRingColor: skin.focusRingColor,
        shadows: skin.shadow,
        isExpanded: _openMenu == _OpenMenu.add,
        rotateIconWhenExpanded: true,
        isDragging: _isDragging,
        onPressed: () => _toggleMenu(_OpenMenu.add),
        onLongPressStart: onDragStart,
        onLongPressMoveUpdate: onDragUpdate,
        onLongPressEnd: onDragEnd,
      ),
    );

    final Widget cluster = widget.settings.mode == DockMode.rail
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              addOrb,
              const SizedBox(height: DockTokens.orbGap),
              GestureDetector(
                onLongPressStart: onDragStart,
                onLongPressMoveUpdate: onDragUpdate,
                onLongPressEnd: onDragEnd,
                child: TabletFloatingNavPill(
                  items: widget.navItems,
                  selectedId: widget.selectedNavId,
                  semanticGroupLabel: widget.navGroupLabel,
                  positionLabelBuilder: widget.positionLabelBuilder,
                  indicatorOnLeft: side == DockSide.left,
                  onSelect: (String id) {
                    _markActive();
                    widget.onSelectNav(id);
                  },
                ),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              navOrb,
              const SizedBox(height: DockTokens.orbGap),
              addOrb,
            ],
          );

    final TextStyle baseTextStyle =
        Theme.of(context).textTheme.labelMedium ??
            TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: skin.chipFg,
            );

    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: baseTextStyle.copyWith(
          decoration: TextDecoration.none,
        ),
        child: CallbackShortcuts(
          bindings: _openMenu != _OpenMenu.none
              ? <ShortcutActivator, VoidCallback>{
                  const SingleActivator(LogicalKeyboardKey.escape): () =>
                      _closeMenu(fromUser: true),
                }
              : const <ShortcutActivator, VoidCallback>{},
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // 1. Full-window scrim (covers status bar + entire content + edge area)
              DockScrim(
                visible: _openMenu != _OpenMenu.none &&
                    !widget.isSuppressed &&
                    !widget.isHoldOverlayActive,
                color: skin.scrimColor,
                onDismiss: () => _closeMenu(fromUser: true),
              ),

              // 2. Expanded BubbleMenu (Nav OR Add — strictly one open at a time)
              if (_openMenu == _OpenMenu.nav &&
                  !widget.isSuppressed &&
                  !widget.isHoldOverlayActive)
                BubbleMenu(
                  key: ValueKey<String>('bubble_nav_${side.storageKey}'),
                  anchor: Offset(orbCenterX, navOrbCenterY),
                  side: side,
                  items: navBubbleItems,
                  bounds: bounds,
                  safeInsets: widget.insets,
                  skin: skin,
                  semanticGroupLabel: widget.navGroupLabel,
                  positionLabelBuilder: widget.positionLabelBuilder,
                  useListFallback: accessibleNav,
                  isVi: widget.isVi,
                  onDismiss: _closeMenu,
                ),

              if (_openMenu == _OpenMenu.add &&
                  (!widget.isSuppressed || widget.isHoldOverlayActive))
                () {
                  // Reserve space for the Fixed rail pill + AddOrb in Rail mode so
                  // neither the arc bubbles nor the curved quick-category strip overlap it.
                  final double railClearance =
                      widget.settings.mode == DockMode.rail
                          ? (clusterW + DockTokens.edgeMargin + 14.0)
                          : 0.0;
                  final EdgeInsets addSafeInsets = widget.settings.mode == DockMode.rail
                      ? EdgeInsets.fromLTRB(
                          widget.insets.left +
                              (side == DockSide.left ? railClearance : 0.0),
                          widget.insets.top,
                          widget.insets.right +
                              (side == DockSide.right ? railClearance : 0.0),
                          widget.insets.bottom,
                        )
                      : widget.insets;
                  final Offset addAnchor = widget.settings.mode == DockMode.rail
                      ? Offset(
                          side == DockSide.left
                              ? (widget.insets.left + railClearance + 28.0)
                              : (windowSize.width -
                                  widget.insets.right -
                                  railClearance -
                                  28.0),
                          addOrbCenterY,
                        )
                      : Offset(orbCenterX, addOrbCenterY);
                  return BubbleMenu(
                    key: ValueKey<String>('bubble_add_${side.storageKey}'),
                    anchor: addAnchor,
                    side: side,
                    items: widget.addPrimaryItems,
                    secondaryItems: widget.addSecondaryItems,
                    bottomStrip: accessibleNav ? null : widget.addBottomStrip,
                    bottomStripBuilder:
                        accessibleNav ? null : widget.addBottomStripBuilder,
                    bounds: bounds,
                    safeInsets: addSafeInsets,
                    skin: skin,
                    semanticGroupLabel: widget.addGroupLabel,
                    positionLabelBuilder: widget.positionLabelBuilder,
                    useListFallback: accessibleNav,
                    isVi: widget.isVi,
                    suppressVisuals: widget.isHoldOverlayActive,
                    onDismiss: () => _closeMenu(fromUser: false),
                  );
                }(),

              // 3. Dock anchor orbs (or Rail pill + AddOrb)
              AnimatedPositioned(
                duration: _isDragging || !shouldAnimate
                    ? Duration.zero
                    : DockTokens.snapDuration,
                curve: Curves.easeOutCubic,
                left: dockLeft,
                top: resolvedTopY,
                child: IgnorePointer(
                  ignoring: widget.isSuppressed,
                  child: AnimatedOpacity(
                    duration: shouldAnimate
                        ? (widget.isSuppressed
                            ? DockTokens.hideFadeDuration
                            : DockTokens.dimTransitionDuration)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    opacity: targetOpacity,
                    child: AnimatedSlide(
                      duration: shouldAnimate
                          ? DockTokens.dimTransitionDuration
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      offset: Offset(
                        clusterW > 0 ? nudgeX / clusterW : 0.0,
                        0.0,
                      ),
                      child: MouseRegion(
                        onEnter: (_) {
                          _isHovered = true;
                          _markActive();
                        },
                        onExit: (_) {
                          _isHovered = false;
                          _scheduleIdleDim();
                        },
                        child: cluster,
                      ),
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

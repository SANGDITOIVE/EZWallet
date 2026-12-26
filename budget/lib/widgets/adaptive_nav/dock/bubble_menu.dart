// Path: lib/widgets/adaptive_nav/dock/bubble_menu.dart
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_layout.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full-window translucent scrim rendered inside the root `AdaptiveNavShell`
/// stack so it covers 100% of the window including the status bar and Dock area.
class DockScrim extends StatelessWidget {
  const DockScrim({
    super.key,
    required this.visible,
    required this.color,
    required this.onDismiss,
  });

  final bool visible;
  final Color color;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: shouldAnimate
            ? DockTokens.bubbleCloseDuration
            : Duration.zero,
        curve: Curves.easeOutCubic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onDismiss,
          child: ColoredBox(color: color),
        ),
      ),
    );
  }
}

/// Interactive circular menu item paired with an optional inward-facing label
/// chip so every destination/action is immediately legible without clipping.
class BubbleItem extends StatefulWidget {
  const BubbleItem({
    super.key,
    required this.data,
    required this.skin,
    required this.diameter,
    required this.labelOnLeft,
    required this.labelMaxWidth,
    required this.semanticPositionLabel,
    required this.onSelect,
    this.focusNode,
    this.circleTopOffset,
    this.chipTopOffset,
  });

  final BubbleItemData data;
  final DockSkin skin;
  final double diameter;
  final bool labelOnLeft;
  final double labelMaxWidth;
  final String semanticPositionLabel;
  final VoidCallback onSelect;
  final FocusNode? focusNode;
  final double? circleTopOffset;
  final double? chipTopOffset;

  @override
  State<BubbleItem> createState() => _BubbleItemState();
}

class _BubbleItemState extends State<BubbleItem> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;
  Timer? _holdTimer;
  int? _holdPointerId;
  bool _holdTriggered = false;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _trigger() {
    HapticService.instance.play(Haptic.select);
    widget.onSelect();
  }

  void _onHoldPointerDown(PointerDownEvent event) {
    if (widget.data.onHoldStart == null || _holdPointerId != null) return;
    _holdPointerId = event.pointer;
    _holdTriggered = false;
    if (!_pressed) setState(() => _pressed = true);
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 240), () {
      if (!mounted || _holdPointerId == null) return;
      _holdTriggered = true;
      HapticService.instance.play(Haptic.snap);
      widget.data.onHoldStart?.call();
    });
  }

  void _onHoldPointerUp(PointerUpEvent event) {
    if (event.pointer != _holdPointerId) return;
    _holdTimer?.cancel();
    _holdTimer = null;
    final bool wasHold = _holdTriggered;
    _holdPointerId = null;
    _holdTriggered = false;
    if (mounted && _pressed) setState(() => _pressed = false);
    if (wasHold) {
      widget.data.onHoldEnd?.call();
    } else {
      _trigger();
    }
  }

  void _onHoldPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _holdPointerId) return;
    _holdTimer?.cancel();
    _holdTimer = null;
    final bool wasHold = _holdTriggered;
    _holdPointerId = null;
    _holdTriggered = false;
    if (mounted && _pressed) setState(() => _pressed = false);
    if (wasHold) {
      widget.data.onHoldCancel?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isSelected = widget.data.isSelected;
    final bool isMorphStop =
        widget.data.isActive && widget.data.morphToStopSquare;
    final Color bg = widget.data.isActive && widget.data.activeBgColor != null
        ? widget.data.activeBgColor!
        : (isSelected
            ? widget.skin.bubbleSelectedBg
            : (_hovered
                ? Color.alphaBlend(
                    widget.skin.hoverOverlay,
                    widget.skin.bubbleBg,
                  )
                : widget.skin.bubbleBg));
    final Color fg = widget.data.isActive && widget.data.activeFgColor != null
        ? widget.data.activeFgColor!
        : (isSelected
            ? widget.skin.bubbleSelectedFg
            : (widget.data.accentColor ?? widget.skin.bubbleFg));
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);

    final Widget circle = AnimatedScale(
      scale: _pressed ? 0.90 : (_hovered ? 1.05 : 1.0),
      duration:
          shouldAnimate ? const Duration(milliseconds: 120) : Duration.zero,
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration:
            shouldAnimate ? const Duration(milliseconds: 180) : Duration.zero,
        curve: Curves.easeOutCubic,
        width: widget.diameter,
        height: widget.diameter,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            isMorphStop ? 18.0 : widget.diameter / 2.0,
          ),
          color: bg,
          border: Border.all(
            color: _focused
                ? widget.skin.focusRingColor
                : (isMorphStop
                    ? bg
                    : (isSelected
                        ? widget.skin.bubbleSelectedBg
                        : widget.skin.bubbleBorder)),
            width: _focused ? 2.5 : 1.0,
          ),
          boxShadow: isMorphStop
              ? <BoxShadow>[
                  BoxShadow(
                    color: bg.withOpacity(0.42),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ]
              : widget.skin.shadow,
        ),
        child: Center(
          child: (widget.data.isActive && widget.data.activeGlyph != null)
              ? widget.data.activeGlyph!
              : (widget.data.customGlyph ??
                  Transform.scale(
                    scale: widget.data.iconScale,
                    child: Icon(
                      widget.data.icon,
                      size: widget.diameter >= DockTokens.bubbleDiameter
                          ? DockTokens.bubbleIconSize
                          : DockTokens.subBubbleIconSize,
                      color: fg,
                    ),
                  )),
        ),
      ),
    );

    final Widget chip = (widget.data.isActive &&
            widget.data.activeInlinePanelBuilder != null)
        ? widget.data.activeInlinePanelBuilder!(
            context,
            widget.labelMaxWidth,
            widget.labelOnLeft,
          )
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.labelMaxWidth),
            child: Container(
              height: DockTokens.labelChipHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: DockTokens.labelChipHorizontalPadding,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? widget.skin.bubbleSelectedBg
                    : widget.skin.chipBg,
                borderRadius: BorderRadius.circular(DockTokens.labelChipRadius),
                border: Border.all(
                  color: _focused
                      ? widget.skin.focusRingColor
                      : (isSelected
                          ? widget.skin.bubbleSelectedBg
                          : widget.skin.chipBorder),
                  width: _focused ? 2.0 : 1.0,
                ),
                boxShadow: widget.skin.shadow.isNotEmpty
                    ? <BoxShadow>[widget.skin.shadow.first]
                    : const <BoxShadow>[],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      widget.data.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w600,
                        height: 1.15,
                        color: isSelected
                            ? widget.skin.bubbleSelectedFg
                            : widget.skin.chipFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

    final Widget row = widget.data.isSecondary
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              circle,
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widget.labelMaxWidth),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: widget.skin.chipBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: widget.skin.chipBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    widget.data.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w600,
                      color: widget.skin.chipFg,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ],
          )
        : (widget.circleTopOffset != null && widget.chipTopOffset != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widget.labelOnLeft
                    ? <Widget>[
                        Padding(
                          padding: EdgeInsets.only(top: widget.chipTopOffset!),
                          child: chip,
                        ),
                        const SizedBox(width: DockTokens.labelChipGap),
                        Padding(
                          padding: EdgeInsets.only(top: widget.circleTopOffset!),
                          child: circle,
                        ),
                      ]
                    : <Widget>[
                        Padding(
                          padding: EdgeInsets.only(top: widget.circleTopOffset!),
                          child: circle,
                        ),
                        const SizedBox(width: DockTokens.labelChipGap),
                        Padding(
                          padding: EdgeInsets.only(top: widget.chipTopOffset!),
                          child: chip,
                        ),
                      ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: widget.labelOnLeft
                    ? <Widget>[
                        chip,
                        const SizedBox(width: DockTokens.labelChipGap),
                        circle,
                      ]
                    : <Widget>[
                        circle,
                        const SizedBox(width: DockTokens.labelChipGap),
                        chip,
                      ],
              ));

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${widget.data.tooltip ?? widget.data.label}, ${widget.semanticPositionLabel}',
      excludeSemantics: true,
      child: Tooltip(
        message: widget.data.tooltip ?? widget.data.label,
        preferBelow: false,
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          mouseCursor: SystemMouseCursors.click,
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
                _trigger();
                return null;
              },
            ),
          },
          child: widget.data.onHoldStart != null
              ? Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _onHoldPointerDown,
                  onPointerUp: _onHoldPointerUp,
                  onPointerCancel: _onHoldPointerCancel,
                  child: row,
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) {
                    if (!_pressed) setState(() => _pressed = true);
                  },
                  onTapUp: (_) {
                    if (_pressed) setState(() => _pressed = false);
                  },
                  onTapCancel: () {
                    if (_pressed) setState(() => _pressed = false);
                  },
                  onTap: _trigger,
                  onLongPress: widget.data.onLongPress,
                  child: row,
                ),
        ),
      ),
    );
  }
}

/// Renders either a staggered inward **arc** of bubbles (`layoutArc`) or an
/// accessible vertical **list panel** (when TalkBack / Switch Access or the
/// "Menu dạng danh sách" toggle is active).
class BubbleMenu extends StatefulWidget {
  const BubbleMenu({
    super.key,
    required this.anchor,
    required this.side,
    required this.items,
    this.secondaryItems = const <BubbleItemData>[],
    this.bottomStrip,
    this.bottomStripBuilder,
    this.bottomStripMaxWidth = 460.0,
    required this.bounds,
    this.safeInsets = EdgeInsets.zero,
    required this.skin,
    required this.semanticGroupLabel,
    required this.positionLabelBuilder,
    required this.onDismiss,
    this.useListFallback = false,
    this.isVi = true,
    this.suppressVisuals = false,
  });

  final Offset anchor;
  final DockSide side;
  final List<BubbleItemData> items;
  final List<BubbleItemData> secondaryItems;
  final Widget? bottomStrip;
  final Widget Function(VoidCallback dismiss)? bottomStripBuilder;
  final double bottomStripMaxWidth;
  final Rect bounds;
  final EdgeInsets safeInsets;
  final DockSkin skin;
  final String semanticGroupLabel;
  final String Function(int index, int total) positionLabelBuilder;
  final VoidCallback onDismiss;
  final bool useListFallback;
  final bool isVi;
  final bool suppressVisuals;

  @override
  State<BubbleMenu> createState() => _BubbleMenuState();
}

class _BubbleMenuState extends State<BubbleMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final List<FocusNode> _focusNodes = <FocusNode>[];
  Widget? _cachedBottomStrip;

  int get _totalCount => widget.items.length + widget.secondaryItems.length;

  void _rebuildCachedBottomStrip() {
    if (widget.bottomStripBuilder != null) {
      _cachedBottomStrip = widget.bottomStripBuilder!(widget.onDismiss);
    } else {
      _cachedBottomStrip = widget.bottomStrip;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncFocusNodes();
    _rebuildCachedBottomStrip();
    _ctrl = AnimationController(
      vsync: this,
      duration: _computeTotalDuration(),
      reverseDuration: DockTokens.bubbleCloseDuration,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);
      if (shouldAnimate) {
        _ctrl.forward();
      } else {
        _ctrl.value = 1.0;
      }
      if (_focusNodes.isNotEmpty) {
        _focusNodes.first.requestFocus();
      }
    });
  }

  Duration _computeTotalDuration() {
    final int staggerMs =
        (_totalCount > 1 ? _totalCount - 1 : 0) * DockTokens.bubbleStagger.inMilliseconds;
    return Duration(
      milliseconds: DockTokens.bubbleOpenDuration.inMilliseconds + staggerMs,
    );
  }

  void _syncFocusNodes() {
    while (_focusNodes.length < _totalCount) {
      _focusNodes.add(FocusNode());
    }
    while (_focusNodes.length > _totalCount) {
      _focusNodes.removeLast().dispose();
    }
  }

  @override
  void didUpdateWidget(covariant BubbleMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length + oldWidget.secondaryItems.length !=
        _totalCount) {
      _syncFocusNodes();
      _ctrl.duration = _computeTotalDuration();
    }
    if (oldWidget.bottomStrip != widget.bottomStrip ||
        oldWidget.bottomStripBuilder != widget.bottomStripBuilder ||
        oldWidget.onDismiss != widget.onDismiss) {
      _rebuildCachedBottomStrip();
    }
  }

  @override
  void dispose() {
    for (final FocusNode fn in _focusNodes) {
      fn.dispose();
    }
    _ctrl.dispose();
    super.dispose();
  }

  void _moveFocus(int delta) {
    if (_focusNodes.isEmpty) return;
    int current = _focusNodes.indexWhere((FocusNode n) => n.hasFocus);
    if (current < 0) current = 0;
    final int next = (current + delta + _focusNodes.length) % _focusNodes.length;
    _focusNodes[next].requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);

    final Widget content = widget.useListFallback
        ? _buildAccessibleListPanel(context, shouldAnimate)
        : _buildArcBubbles(context, shouldAnimate);

    return FocusScope(
      autofocus: true,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): widget.onDismiss,
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _moveFocus(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _moveFocus(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _moveFocus(widget.side == DockSide.left ? 1 : -1),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _moveFocus(widget.side == DockSide.right ? 1 : -1),
        },
        child: Semantics(
          container: true,
          scopesRoute: true,
          explicitChildNodes: true,
          label: widget.semanticGroupLabel,
          child: content,
        ),
      ),
    );
  }

  Widget _buildArcBubbles(BuildContext context, bool shouldAnimate) {
    final bool hasBottomStrip = _cachedBottomStrip != null;
    final double bottomReserve = hasBottomStrip ? 72.0 : 0.0;
    final EdgeInsets arcSafeInsets = EdgeInsets.fromLTRB(
      widget.safeInsets.left,
      widget.safeInsets.top,
      widget.safeInsets.right,
      widget.safeInsets.bottom + bottomReserve,
    );
    final List<BubblePlacement> primaryPlacements = layoutArc(
      anchor: widget.anchor,
      side: widget.side,
      itemCount: widget.items.length,
      bounds: widget.bounds,
      safeInsets: arcSafeInsets,
    );
    final List<BubblePlacement> secondaryPlacements = hasBottomStrip
        ? const <BubblePlacement>[]
        : layoutSecondaryBubbles(
            primaryPlacements: primaryPlacements,
            side: widget.side,
            count: widget.secondaryItems.length,
            bounds: widget.bounds,
            safeInsets: widget.safeInsets,
          );

    final Rect safe = Rect.fromLTRB(
      widget.bounds.left + widget.safeInsets.left,
      widget.bounds.top + widget.safeInsets.top,
      math.max(
        widget.bounds.left + widget.safeInsets.left + 140.0,
        widget.bounds.right - widget.safeInsets.right,
      ),
      math.max(
        widget.bounds.top + widget.safeInsets.top + 80.0,
        widget.bounds.bottom - widget.safeInsets.bottom,
      ),
    );
    final bool hasActiveItem = widget.items.any((BubbleItemData it) => it.isActive);

    final double totalMs = math.max(1.0, _ctrl.duration!.inMilliseconds.toDouble());
    final int itemMs = DockTokens.bubbleOpenDuration.inMilliseconds;
    final int staggerMs = DockTokens.bubbleStagger.inMilliseconds;
    final int totalSemantic = _totalCount;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (BuildContext context, _) {
        final List<Widget> children = <Widget>[];

        for (int i = 0; i < widget.items.length; i++) {
          final BubbleItemData data = widget.items[i];
          final BubblePlacement p = primaryPlacements[i];
          final double startT = (i * staggerMs) / totalMs;
          final double endT = math.min(1.0, (i * staggerMs + itemMs) / totalMs);
          final double raw = shouldAnimate
              ? ((_ctrl.value - startT) / math.max(0.01, endT - startT))
                  .clamp(0.0, 1.0)
              : 1.0;
          final double curved =
              shouldAnimate ? DockTokens.openCurve.transform(raw) : 1.0;
          final double dx = (p.center.dx - widget.anchor.dx) * curved;
          final double dy = (p.center.dy - widget.anchor.dy) * curved;
          final double curX = widget.anchor.dx + dx;
          final double curY = widget.anchor.dy + dy;

          final double half = p.diameter / 2.0;
          final bool isActiveInline =
              data.isActive && data.activeInlinePanelBuilder != null;
          final double availInlineW = p.labelOnLeft
              ? (curX - half - DockTokens.labelChipGap - safe.left - 8.0)
              : (safe.right - 8.0 - (curX + half + DockTokens.labelChipGap));
          final double inlinePanelMaxW =
              math.max(120.0, math.min(312.0, availInlineW));
          final double effectiveLabelMaxW =
              isActiveInline ? inlinePanelMaxW : p.labelMaxWidth;
          final double estimatedChipW =
              effectiveLabelMaxW + DockTokens.labelChipGap;
          final double pillHeight = isActiveInline
              ? (data.morphToStopSquare ? 120.0 : 76.0)
              : p.diameter;
          final double minPillTop = safe.top + 8.0;
          final double maxPillTop =
              math.max(minPillTop, safe.bottom - 8.0 - pillHeight);
          final double pillTop = isActiveInline
              ? (curY - pillHeight / 2.0).clamp(minPillTop, maxPillTop)
              : (curY - half);
          final double boxTop = isActiveInline
              ? math.min(curY - half, pillTop)
              : (curY - half);
          final double boxBottom = isActiveInline
              ? math.max(curY + half, pillTop + pillHeight)
              : (curY + half);
          final double boxHeight = boxBottom - boxTop;
          final double? circleTopOffset =
              isActiveInline ? ((curY - half) - boxTop) : null;
          final double? chipTopOffset =
              isActiveInline ? (pillTop - boxTop) : null;
          final double left = p.labelOnLeft
              ? (curX - half - estimatedChipW)
              : (curX - half);
          final bool dimThis = hasActiveItem && !data.isActive;

          children.add(
            Positioned(
              key: ValueKey<String>('bubble_pos_${data.id}'),
              left: left,
              top: boxTop,
              width: p.diameter + estimatedChipW,
              height: boxHeight,
              child: IgnorePointer(
                ignoring: dimThis,
                child: AnimatedOpacity(
                  duration: shouldAnimate
                      ? const Duration(milliseconds: 140)
                      : Duration.zero,
                  opacity: widget.suppressVisuals
                      ? 0.0
                      : (raw.clamp(0.0, 1.0) * (dimThis ? 0.14 : 1.0)),
                  child: Align(
                    alignment: isActiveInline
                        ? (p.labelOnLeft
                            ? Alignment.topRight
                            : Alignment.topLeft)
                        : (p.labelOnLeft
                            ? Alignment.centerRight
                            : Alignment.centerLeft),
                    child: BubbleItem(
                      key: ValueKey<String>('bubble_item_${data.id}'),
                      data: data,
                      skin: widget.skin,
                      diameter: p.diameter,
                      labelOnLeft: p.labelOnLeft,
                      labelMaxWidth: effectiveLabelMaxW,
                      circleTopOffset: circleTopOffset,
                      chipTopOffset: chipTopOffset,
                      semanticPositionLabel:
                          widget.positionLabelBuilder(i + 1, totalSemantic),
                      focusNode: _focusNodes[i],
                      onSelect: () {
                        if (data.dismissOnTap) {
                          widget.onDismiss();
                        }
                        data.onTap();
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        // Secondary quick category bubbles (independent from txn type)
        if (!hasBottomStrip)
          for (int j = 0; j < widget.secondaryItems.length; j++) {
          final int idx = widget.items.length + j;
          final BubbleItemData data = widget.secondaryItems[j];
          final BubblePlacement p = secondaryPlacements[j];
          final double startT = (idx * staggerMs) / totalMs;
          final double endT =
              math.min(1.0, (idx * staggerMs + itemMs) / totalMs);
          final double raw = shouldAnimate
              ? ((_ctrl.value - startT) / math.max(0.01, endT - startT))
                  .clamp(0.0, 1.0)
              : 1.0;
          final double curved =
              shouldAnimate ? DockTokens.openCurve.transform(raw) : 1.0;
          final double curX =
              widget.anchor.dx + (p.center.dx - widget.anchor.dx) * curved;
          final double curY =
              widget.anchor.dy + (p.center.dy - widget.anchor.dy) * curved;
          final double boxW = math.max(p.diameter, math.min(72.0, p.labelMaxWidth));

          children.add(
            Positioned(
              left: (curX - boxW / 2.0).clamp(
                widget.bounds.left + widget.safeInsets.left,
                math.max(
                  widget.bounds.left + widget.safeInsets.left,
                  widget.bounds.right - widget.safeInsets.right - boxW,
                ),
              ),
              top: (curY - p.diameter / 2.0).clamp(
                widget.bounds.top + widget.safeInsets.top,
                math.max(
                  widget.bounds.top + widget.safeInsets.top,
                  widget.bounds.bottom - widget.safeInsets.bottom - (p.diameter + 24.0),
                ),
              ),
              width: boxW,
              child: Opacity(
                opacity: raw.clamp(0.0, 1.0),
                child: BubbleItem(
                  data: data,
                  skin: widget.skin,
                  diameter: p.diameter,
                  labelOnLeft: p.labelOnLeft,
                  labelMaxWidth: boxW,
                  semanticPositionLabel:
                      widget.positionLabelBuilder(idx + 1, totalSemantic),
                  focusNode: _focusNodes[idx],
                  onSelect: () {
                    widget.onDismiss();
                    data.onTap();
                  },
                ),
              ),
            ),
          );
        }

        if (hasBottomStrip && primaryPlacements.isNotEmpty) {
          double minPrimaryX = double.infinity;
          double maxPrimaryX = double.negativeInfinity;
          double maxPrimaryY = double.negativeInfinity;
          for (final BubblePlacement p in primaryPlacements) {
            minPrimaryX = math.min(minPrimaryX, p.bubbleRect.left);
            maxPrimaryX = math.max(maxPrimaryX, p.bubbleRect.right);
            maxPrimaryY = math.max(maxPrimaryY, p.bubbleRect.bottom);
          }
          const double stripH = 58.0;
          final double stripW = math.min(
            widget.bottomStripMaxWidth,
            math.max(140.0, safe.width - 16.0),
          );
          final double centerX = (minPrimaryX + maxPrimaryX) / 2.0;
          final double left = (centerX - stripW / 2.0).clamp(
            safe.left + 8.0,
            math.max(safe.left + 8.0, safe.right - 8.0 - stripW),
          );
          final double desiredTop = maxPrimaryY + 12.0;
          final double top = desiredTop.clamp(
            safe.top + 8.0,
            math.max(safe.top + 8.0, safe.bottom - stripH - 8.0),
          );
          children.add(
            Positioned(
              left: left,
              top: top,
              width: stripW,
              height: stripH,
              child: IgnorePointer(
                ignoring: widget.suppressVisuals || hasActiveItem,
                child: AnimatedOpacity(
                  duration: shouldAnimate
                      ? const Duration(milliseconds: 140)
                      : Duration.zero,
                  opacity: widget.suppressVisuals
                      ? 0.0
                      : (_ctrl.value.clamp(0.0, 1.0) *
                          (hasActiveItem ? 0.12 : 1.0)),
                  child: _cachedBottomStrip!,
                ),
              ),
            ),
          );
        }

        return Stack(children: children);
      },
    );
  }

  Widget _buildAccessibleListPanel(BuildContext context, bool shouldAnimate) {
    final Rect safe = Rect.fromLTRB(
      widget.bounds.left + widget.safeInsets.left,
      widget.bounds.top + widget.safeInsets.top,
      math.max(
        widget.bounds.left + widget.safeInsets.left + 120,
        widget.bounds.right - widget.safeInsets.right,
      ),
      math.max(
        widget.bounds.top + widget.safeInsets.top + 120,
        widget.bounds.bottom - widget.safeInsets.bottom,
      ),
    );
    final double panelW = math.min(DockTokens.listPanelWidth, safe.width);
    final double left = widget.side == DockSide.right
        ? (widget.anchor.dx - DockTokens.orbDiameter / 2.0 - 12.0 - panelW)
            .clamp(safe.left, safe.right - panelW)
        : (widget.anchor.dx + DockTokens.orbDiameter / 2.0 + 12.0)
            .clamp(safe.left, safe.right - panelW);
    final double maxH = math.max(160.0, safe.height - 16.0);
    // Align vertically near anchor within strict safe top..bottom bounds so
    // the panel can NEVER overflow into the bottom taskbar regardless of item count.
    final double normalizedAnchorY = safe.height <= 0
        ? 0.5
        : ((widget.anchor.dy - safe.top) / safe.height).clamp(0.0, 1.0);
    final Alignment panelAlign = Alignment(0.0, (normalizedAnchorY * 2.0 - 1.0).clamp(-1.0, 1.0));

    final List<BubbleItemData> allItems = <BubbleItemData>[
      ...widget.items,
      ...widget.secondaryItems,
    ];

    final Widget panelBody = Container(
      width: panelW,
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: BoxDecoration(
        color: widget.skin.bubbleBg,
        borderRadius: BorderRadius.circular(DockTokens.listPanelRadius),
        border: Border.all(color: widget.skin.bubbleBorder, width: 1.0),
        boxShadow: widget.skin.shadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DockTokens.listPanelRadius),
        child: widget.skin.enableBlur && widget.skin.blurSigma > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: widget.skin.blurSigma,
                  sigmaY: widget.skin.blurSigma,
                ),
                child: _buildListView(allItems),
              )
            : _buildListView(allItems),
      ),
    );

    return Stack(
      children: <Widget>[
        Positioned(
          left: left,
          top: safe.top + 8.0,
          bottom: math.max(0.0, widget.bounds.bottom - safe.bottom) + 8.0,
          width: panelW,
          child: Align(
            alignment: panelAlign,
            child: IgnorePointer(
              ignoring: widget.suppressVisuals,
              child: Opacity(
                opacity: widget.suppressVisuals ? 0.0 : 1.0,
                child: shouldAnimate
                    ? AnimatedBuilder(
                        animation: _ctrl,
                        builder: (_, Widget? child) {
                          final double t =
                              Curves.easeOutCubic.transform(_ctrl.value.clamp(0.0, 1.0));
                          return Opacity(
                            opacity: t,
                            child: Transform.scale(
                              scale: 0.94 + 0.06 * t,
                              alignment: widget.side == DockSide.right
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: child,
                            ),
                          );
                        },
                        child: panelBody,
                      )
                    : panelBody,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildListView(List<BubbleItemData> allItems) {
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.all(8.0),
      itemCount: allItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 4.0),
      itemBuilder: (BuildContext context, int i) {
        final BubbleItemData data = allItems[i];
        return _AccessibleListRow(
          key: ValueKey<String>('list_row_${data.id}'),
          data: data,
          skin: widget.skin,
          focusNode: _focusNodes[i],
          semanticLabel:
              '${data.tooltip ?? data.label}, ${widget.positionLabelBuilder(i + 1, allItems.length)}',
          onSelect: () {
            HapticService.instance.play(Haptic.select);
            if (data.dismissOnTap) {
              widget.onDismiss();
            }
            data.onTap();
          },
        );
      },
    );
  }
}

class _AccessibleListRow extends StatefulWidget {
  const _AccessibleListRow({
    super.key,
    required this.data,
    required this.skin,
    required this.focusNode,
    required this.semanticLabel,
    required this.onSelect,
  });

  final BubbleItemData data;
  final DockSkin skin;
  final FocusNode focusNode;
  final String semanticLabel;
  final VoidCallback onSelect;

  @override
  State<_AccessibleListRow> createState() => _AccessibleListRowState();
}

class _AccessibleListRowState extends State<_AccessibleListRow> {
  Timer? _holdTimer;
  int? _holdPointerId;
  bool _holdTriggered = false;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _onHoldDown(PointerDownEvent event) {
    if (widget.data.onHoldStart == null || _holdPointerId != null) return;
    _holdPointerId = event.pointer;
    _holdTriggered = false;
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 240), () {
      if (!mounted || _holdPointerId == null) return;
      _holdTriggered = true;
      HapticService.instance.play(Haptic.snap);
      widget.data.onHoldStart?.call();
    });
  }

  void _onHoldUp(PointerUpEvent event) {
    if (event.pointer != _holdPointerId) return;
    _holdTimer?.cancel();
    _holdTimer = null;
    final bool wasHold = _holdTriggered;
    _holdPointerId = null;
    _holdTriggered = false;
    if (wasHold) {
      widget.data.onHoldEnd?.call();
    } else {
      widget.onSelect();
    }
  }

  void _onHoldCancel(PointerCancelEvent event) {
    if (event.pointer != _holdPointerId) return;
    _holdTimer?.cancel();
    _holdTimer = null;
    final bool wasHold = _holdTriggered;
    _holdPointerId = null;
    _holdTriggered = false;
    if (wasHold) {
      widget.data.onHoldCancel?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final BubbleItemData data = widget.data;
    final bool isSelected = data.isSelected;
    final bool isMorphStop = data.isActive && data.morphToStopSquare;
    final Widget rowContent = Container(
      constraints: const BoxConstraints(
        minHeight: DockTokens.listItemMinHeight,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected ? widget.skin.bubbleSelectedBg : Colors.transparent,
        borderRadius: BorderRadius.circular(14.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (data.isActive && data.activeGlyph != null)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: data.activeBgColor ?? widget.skin.bubbleSelectedBg,
                    borderRadius: BorderRadius.circular(isMorphStop ? 10 : 17),
                  ),
                  child: Center(child: data.activeGlyph!),
                )
              else
                data.customGlyph ??
                    Icon(
                      data.icon,
                      size: 22,
                      color: isSelected
                          ? widget.skin.bubbleSelectedFg
                          : (data.accentColor ?? widget.skin.bubbleFg),
                    ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? widget.skin.bubbleSelectedFg
                        : widget.skin.bubbleFg,
                  ),
                ),
              ),
            ],
          ),
          if (data.isActive && data.activeInlinePanelBuilder != null) ...<Widget>[
            const SizedBox(height: 8),
            data.activeInlinePanelBuilder!(
              context,
              DockTokens.listPanelWidth - 32.0,
              false,
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: data.onHoldStart != null
          ? Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onHoldDown,
              onPointerUp: _onHoldUp,
              onPointerCancel: _onHoldCancel,
              child: Focus(
                focusNode: widget.focusNode,
                child: rowContent,
              ),
            )
          : InkWell(
              focusNode: widget.focusNode,
              borderRadius: BorderRadius.circular(14.0),
              onTap: widget.onSelect,
              child: rowContent,
            ),
    );
  }
}

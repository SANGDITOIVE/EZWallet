// Path: lib/widgets/adaptive_nav/floating_nav_pill.dart
import 'dart:ui';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/widgets/adaptive_nav/tablet_nav_skin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Descriptor for one item rendered inside [TabletFloatingNavPill].
@immutable
class TabletNavItem {
  const TabletNavItem({
    required this.id,
    required this.label,
    required this.tooltip,
    required this.fallbackIcon,
    this.iconScale = 1.0,
  });

  final String id;
  final String label;
  final String tooltip;
  final IconData fallbackIcon;
  final double iconScale;

  /// Resolves the best icon matching the active Classic/OKX/Pocket theme.
  IconData resolveIcon(TabletNavSkin skin) {
    if (skin.proStyle != null) {
      return CategoryIconResolver.navIconForKey(id, style: skin.proStyle!) ??
          lucideNavIconForKey(id) ??
          fallbackIcon;
    }
    return fallbackIcon;
  }

  factory TabletNavItem.fromNavKey(
    String key, {
    required String label,
    String? tooltip,
  }) {
    final NavBarIconData data =
        navBarIconsData[key] ?? navBarIconsData['more']!;
    return TabletNavItem(
      id: key,
      label: label,
      tooltip: tooltip ?? label,
      fallbackIcon: data.iconData,
      iconScale: data.iconScale,
    );
  }
}

/// Vertical floating pill menu bar rendered exclusively on tablet windows
/// (`>= 600dp`), matching EZwallet's mobile floating navigation language while
/// keeping mobile's horizontal U-notch `BottomNavBar` 100% untouched.
class TabletFloatingNavPill extends StatelessWidget {
  const TabletFloatingNavPill({
    super.key,
    required this.items,
    required this.selectedId,
    required this.onSelect,
    required this.semanticGroupLabel,
    this.positionLabelBuilder,
    this.skinOverride,
    this.width = NavTokens.verticalPillWidth,
    this.itemHeight = NavTokens.verticalItemHeight,
    this.indicatorOnLeft = true,
  });

  final List<TabletNavItem> items;
  final String selectedId;
  final ValueChanged<String> onSelect;
  final String semanticGroupLabel;
  final String Function(int index, int total)? positionLabelBuilder;
  final TabletNavSkin? skinOverride;
  final double width;
  final double itemHeight;
  final bool indicatorOnLeft;

  @override
  Widget build(BuildContext context) {
    final TabletNavSkin skin = skinOverride ?? TabletNavSkin.of(context);
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);
    final int selectedIndex = items
        .indexWhere((item) => item.id == selectedId)
        .clamp(0, items.isEmpty ? 0 : items.length - 1);

    final double innerHeight = items.length * itemHeight;
    // Account for top & bottom 1px border so the Column never overflows by 2px.
    final double totalHeight =
        innerHeight + NavTokens.verticalPillVerticalPadding * 2 + 2.0;

    final Widget pillContent = Stack(
      children: <Widget>[
        // Animated sliding selection capsule (NavIndicator)
        if (items.isNotEmpty)
          AnimatedPositioned(
            duration: shouldAnimate ? NavTokens.indicatorDuration : Duration.zero,
            curve: NavTokens.indicatorCurve,
            left: NavTokens.verticalIndicatorInset,
            right: NavTokens.verticalIndicatorInset,
            top: NavTokens.verticalPillVerticalPadding +
                selectedIndex * itemHeight +
                2.0,
            height: itemHeight - 4.0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: skin.selectedBg,
                  borderRadius:
                      BorderRadius.circular(NavTokens.verticalIndicatorRadius),
                  border: skin.showSelectedChipBorder
                      ? Border.all(
                          color: skin.selectedChipBorderColor,
                          width: 1.0,
                        )
                      : null,
                ),
                child: skin.showIndicatorBar
                    ? Align(
                        alignment: indicatorOnLeft
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Container(
                          margin: EdgeInsets.only(
                            left: indicatorOnLeft ? 2.0 : 0.0,
                            right: indicatorOnLeft ? 0.0 : 2.0,
                          ),
                          width: NavTokens.verticalIndicatorBarWidth,
                          height: NavTokens.verticalIndicatorBarHeight,
                          decoration: BoxDecoration(
                            color: skin.selectedIndicatorColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ),

        // Interactive vertical tab items
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: NavTokens.verticalPillVerticalPadding,
            horizontal: NavTokens.verticalPillHorizontalPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(items.length, (index) {
              final TabletNavItem item = items[index];
              final bool isSelected = item.id == selectedId;
              final String posSuffix = positionLabelBuilder != null
                  ? positionLabelBuilder!(index + 1, items.length)
                  : '${index + 1} / ${items.length}';
              return _TabletNavPillItemTile(
                item: item,
                isSelected: isSelected,
                skin: skin,
                height: itemHeight,
                semanticLabel: '${item.tooltip}, $posSuffix',
                shouldAnimate: shouldAnimate,
                onTap: () {
                  HapticService.instance.play(Haptic.select);
                  onSelect(item.id);
                },
              );
            }),
          ),
        ),
      ],
    );

    final Widget surface = Container(
      width: width,
      height: totalHeight,
      decoration: BoxDecoration(
        color: skin.pillBackground,
        borderRadius: BorderRadius.circular(NavTokens.verticalPillCornerRadius),
        border: Border.all(color: skin.pillBorder, width: 1.0),
        boxShadow: skin.pillShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(NavTokens.verticalPillCornerRadius),
        child: skin.enableBlur && skin.blurSigma > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: skin.blurSigma,
                  sigmaY: skin.blurSigma,
                ),
                child: pillContent,
              )
            : pillContent,
      ),
    );

    // E1: Always provide a Material + clean DefaultTextStyle ancestor so
    // labels never fall back to Flutter's monospace/yellow-underline style.
    final TextStyle fallbackLabelStyle =
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle()).copyWith(
      fontSize: NavTokens.verticalLabelFontSize,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.none,
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticGroupLabel,
      child: RepaintBoundary(
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: fallbackLabelStyle,
            child: surface,
          ),
        ),
      ),
    );
  }
}

class _TabletNavPillItemTile extends StatefulWidget {
  const _TabletNavPillItemTile({
    required this.item,
    required this.isSelected,
    required this.skin,
    required this.height,
    required this.semanticLabel,
    required this.shouldAnimate,
    required this.onTap,
  });

  final TabletNavItem item;
  final bool isSelected;
  final TabletNavSkin skin;
  final double height;
  final String semanticLabel;
  final bool shouldAnimate;
  final VoidCallback onTap;

  @override
  State<_TabletNavPillItemTile> createState() => _TabletNavPillItemTileState();
}

class _TabletNavPillItemTileState extends State<_TabletNavPillItemTile> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final Color fg =
        widget.isSelected ? widget.skin.selectedFg : widget.skin.inactiveFg;
    final IconData resolvedIcon = widget.item.resolveIcon(widget.skin);

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.item.tooltip,
        preferBelow: false,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (v) {
            if (_hovered != v) setState(() => _hovered = v);
          },
          onShowFocusHighlight: (v) {
            if (_focused != v) setState(() => _focused = v);
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: widget.shouldAnimate
                  ? const Duration(milliseconds: 140)
                  : Duration.zero,
              height: widget.height,
              decoration: BoxDecoration(
                color: (_hovered && !widget.isSelected)
                    ? widget.skin.hoverBg
                    : Colors.transparent,
                borderRadius:
                    BorderRadius.circular(NavTokens.verticalIndicatorRadius),
                border: _focused
                    ? Border.all(color: widget.skin.focusRingColor, width: 2.0)
                    : null,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedScale(
                    scale: widget.isSelected ? 1.06 : 1.0,
                    duration: widget.shouldAnimate
                        ? const Duration(milliseconds: 180)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    child: Transform.scale(
                      scale: widget.item.iconScale,
                      child: Icon(
                        resolvedIcon,
                        size: NavTokens.verticalIconSize,
                        color: fg,
                      ),
                    ),
                  ),
                  const SizedBox(height: NavTokens.verticalLabelSpacing),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: NavTokens.verticalLabelFontSize,
                        fontWeight: widget.isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        height: 1.15,
                        letterSpacing: -0.1,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class AddFAB extends StatefulWidget {
  const AddFAB({
    this.openPage,
    this.onTap,
    this.tooltip,
    this.enableLongPress = false,
    this.color,
    this.colorIcon,
    this.hideOnMainNavBar = true,
    super.key,
  });
  final Widget? openPage;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool enableLongPress;
  final Color? color;
  final Color? colorIcon;

  /// When true (default), hides the floating '+' button on root tabs hosted
  /// inside the bottom navigation bar (which already has the centered blue '+')
  /// so it never overlaps or duplicates the menu bar CTA.
  final bool hideOnMainNavBar;

  @override
  State<AddFAB> createState() => _AddFABState();
}

class _AddFABState extends State<AddFAB> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.hideOnMainNavBar &&
        !getIsFullScreen(context) &&
        !Navigator.of(context).canPop()) {
      return const SizedBox.shrink();
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ProTokens? pro = context.maybePro;
    final double diameter = getIsFullScreen(context) == false ? 56.0 : 62.0;
    final Color bgColor =
        widget.color ?? pro?.accent ?? Theme.of(context).colorScheme.primary;
    final Color iconColor = widget.colorIcon ??
        (pro != null && widget.color == null
            ? pro.textOnAccent
            : (isDark ? NotionColors.pureWhite : bgColor));

    return Tooltip(
      message: widget.tooltip ?? "",
      child: Semantics(
        button: true,
        label: widget.tooltip ?? "",
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapCancel: () => setState(() => _isPressed = false),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTap: () {
            HapticService.instance.play(Haptic.press);
            if (widget.onTap != null) {
              widget.onTap!();
            } else if (widget.openPage != null) {
              pushRoute(context, widget.openPage!);
            }
          },
          onLongPress: widget.enableLongPress
              ? () {
                  HapticService.instance.play(Haptic.press);
                  openBottomSheet(
                    context,
                    PopupFramework(
                      child: AddMoreThingsPopup(),
                    ),
                  );
                }
              : null,
          child: SpringPressFeedback(
            pressedScale: 0.92,
            child: pro != null && widget.color == null
                ? Container(
                    width: diameter,
                    height: diameter,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: pro.gradButton,
                      boxShadow: [
                        pro.shadowAmbient,
                        if (!_isPressed) pro.shadowKey,
                        if (pro.isDark)
                          BoxShadow(
                            color: pro.accentGlow,
                            blurRadius: 18,
                            spreadRadius: -4,
                          ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.add_outlined
                            : Icons.add_rounded,
                        size: 28,
                        color: iconColor,
                      ),
                    ),
                  )
                : LiquidGlassCircle(
                    diameter: diameter,
                    tintColor: bgColor,
                    isPressed: _isPressed,
                    isDarkOverride: isDark,
                    child: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.add_outlined
                          : Icons.add_rounded,
                      size: 28,
                      color: iconColor,
                      shadows: [
                        Shadow(
                          color: isDark
                              ? Colors.black.withOpacity(0.45)
                              : Colors.white.withOpacity(0.85),
                          blurRadius: 5,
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

class FAB extends StatelessWidget {
  const FAB({
    Key? key,
    this.openPage,
    this.onTap,
    this.onLongPress,
    this.tooltip,
    this.color,
    this.colorIcon,
    this.iconData,
    this.fabSize = 60,
    this.borderRadius = 18,
    this.label,
    this.labelSize = 18,
    this.isOutlined = false,
  }) : super(key: key);

  final Widget? openPage;
  final String? tooltip;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Color? colorIcon;
  final IconData? iconData;
  final double fabSize;
  final double borderRadius;
  final String? label;
  final double labelSize;
  final bool isOutlined;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ProTokens? pro = context.maybePro;
    final bool useProPrimary = pro != null && color == null && !isOutlined;
    final bool useProOutlined = pro != null && color == null && isOutlined;
    Color? containerColor = color != null
        ? color
        : isOutlined
            ? Theme.of(context).colorScheme.onSecondary
            : Theme.of(context).colorScheme.secondary;
    Color? iconColor = color != null
        ? (colorIcon ?? (isDark ? Colors.white : color))
        : useProPrimary
            ? pro.textOnAccent
            : useProOutlined
                ? pro.textPrimary
                : isOutlined
                    ? Theme.of(context).colorScheme.secondary
                    : (isDark
                        ? ((containerColor ?? Theme.of(context).colorScheme.secondary)
                                    .computeLuminance() >
                                0.5
                            ? const Color(0xFF0A0B0D)
                            : Colors.white)
                        : Theme.of(context).colorScheme.secondary);

    // Experiment with more vibrant FAB colors
    // Color? containerColor = color != null
    //     ? color
    //     : isOutlined
    //         ? Theme.of(context).colorScheme.onSecondary
    //         : blend(Theme.of(context).colorScheme.secondary,
    //             Theme.of(context).colorScheme.primary,
    //             amount: 0.35);
    // Color? iconColor = color != null
    //     ? colorIcon
    //     : isOutlined
    //         ? Theme.of(context).colorScheme.secondary
    //         : blend(Theme.of(context).colorScheme.onSecondary,
    //             Theme.of(context).colorScheme.onPrimary,
    //             amount: 0.35);
    return OpenContainerNavigation(
      closedElevation: 0,
      borderRadius: borderRadius,
      closedColor: Colors.transparent,
      button: (openContainer) {
        return Tooltip(
          message: tooltip ?? "",
          child: (useProPrimary || useProOutlined)
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(borderRadius),
                    gradient: useProPrimary ? pro.gradButton : null,
                    color: useProOutlined ? Colors.transparent : null,
                    border: useProOutlined
                        ? Border.all(color: pro.borderStrong, width: 1.0)
                        : null,
                    boxShadow: useProPrimary
                        ? [
                            pro.shadowAmbient,
                            pro.shadowKey,
                            if (pro.isDark)
                              BoxShadow(
                                color: pro.accentGlow,
                                blurRadius: 16,
                                spreadRadius: -4,
                              ),
                          ]
                        : null,
                  ),
                  child: Tappable(
                    color: Colors.transparent,
                    type: MaterialType.transparency,
                    borderRadius: borderRadius,
                    onTap: () {
                      if (onTap != null)
                        onTap!();
                      else
                        openContainer();
                    },
                    onLongPress: onLongPress,
                    child: Builder(builder: (context) {
                      Widget fabIcon = SizedBox(
                        height: fabSize,
                        width: fabSize,
                        child: Center(
                          child: Icon(
                            iconData,
                            color: iconColor,
                          ),
                        ),
                      );
                      if (label != null)
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            fabIcon,
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                  top: 5, bottom: 5, end: 20),
                              child: TextFont(
                                text: label ?? "",
                                fontSize: labelSize,
                                textColor: iconColor,
                              ),
                            ),
                          ],
                        );
                      return fabIcon;
                    }),
                  ),
                )
              : LiquidGlassSurface(
                  borderRadius: borderRadius,
                  material: isOutlined
                      ? LiquidGlassMaterial.clear
                      : LiquidGlassMaterial.tinted,
                  tintColor:
                      containerColor ?? Theme.of(context).colorScheme.secondary,
                  blurSigma: 2.8,
                  lensMagnification: 1.08,
                  enableLensMagnification: true,
                  child: Tappable(
                    color: Colors.transparent,
                    type: MaterialType.transparency,
                    borderRadius: borderRadius,
                    onTap: () {
                      if (onTap != null)
                        onTap!();
                      else
                        openContainer();
                    },
                    onLongPress: onLongPress,
                    child: Builder(builder: (context) {
                      Widget fabIcon = SizedBox(
                        height: fabSize,
                        width: fabSize,
                        child: Center(
                          child: Icon(
                            iconData,
                            color: iconColor,
                          ),
                        ),
                      );
                      if (label != null)
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            fabIcon,
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                  top: 5, bottom: 5, end: 20),
                              child: TextFont(
                                text: label ?? "",
                                fontSize: labelSize,
                                textColor: iconColor,
                              ),
                            ),
                          ],
                        );
                      return fabIcon;
                    }),
                  ),
                ),
        );
      },
      openPage: openPage ?? Container(),
    );
  }
}

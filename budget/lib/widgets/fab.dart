import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    final double diameter = getIsFullScreen(context) == false ? 56.0 : 62.0;
    final Color bgColor = widget.color ?? NotionColors.notionBlue;
    final Color iconColor = widget.colorIcon ?? NotionColors.pureWhite;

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
            HapticFeedback.mediumImpact();
            if (widget.onTap != null) {
              widget.onTap!();
            } else if (widget.openPage != null) {
              pushRoute(context, widget.openPage!);
            }
          },
          onLongPress: widget.enableLongPress
              ? () {
                  HapticFeedback.heavyImpact();
                  openBottomSheet(
                    context,
                    PopupFramework(
                      child: AddMoreThingsPopup(),
                    ),
                  );
                }
              : null,
          child: AnimatedScale(
            scale: _isPressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bgColor,
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.28)
                      : NotionColors.pureWhite,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: bgColor.withOpacity(isDark ? 0.36 : 0.26),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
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
    Color? containerColor = color != null
        ? color
        : isOutlined
            ? Theme.of(context).colorScheme.onSecondary
            : Theme.of(context).colorScheme.secondary;
    Color? iconColor = color != null
        ? colorIcon
        : isOutlined
            ? Theme.of(context).colorScheme.secondary
            : Theme.of(context).colorScheme.onSecondary;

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
      closedElevation: 10,
      borderRadius: borderRadius,
      closedColor: containerColor,
      button: (openContainer) {
        return Tooltip(
          message: tooltip ?? "",
          child: Tappable(
            color: containerColor,
            onTap: () {
              if (onTap != null)
                onTap!();
              else
                openContainer();
            },
            onLongPress: onLongPress,
            child: OutlinedContainer(
              enabled: isOutlined,
              borderRadius: borderRadius,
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

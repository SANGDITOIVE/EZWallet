import 'package:budget/colors.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class AddButton extends StatelessWidget {
  const AddButton({
    Key? key,
    required this.onTap,
    this.margin = EdgeInsetsDirectional.zero,
    this.padding = EdgeInsetsDirectional.zero,
    this.width = 110,
    this.height = 52,
    this.openPage,
    this.borderRadius = NotionMetrics.radiusCard,
    this.icon,
    this.afterOpenPage,
    this.onOpenPage,
    this.labelUnder,
  }) : super(key: key);

  final VoidCallback onTap;
  final EdgeInsetsDirectional margin;
  final EdgeInsetsDirectional padding;
  final double? width;
  final double? height;
  final double borderRadius;
  final Widget? openPage;
  final IconData? icon;
  final Function? afterOpenPage;
  final Function? onOpenPage;
  final String? labelUnder;

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final Color iconColor = isLight
        ? NotionColors.graphite
        : (appStateSettings["materialYou"]
            ? Theme.of(context).colorScheme.onSurface.withOpacity(0.85)
            : Colors.white.withOpacity(0.84));
    Widget getButton(onTap) {
      return LiquidGlassSurface(
        borderRadius: borderRadius,
        material: LiquidGlassMaterial.clear,
        blurSigma: 3.0,
        width: width,
        height: height,
        showShadow: false,
        child: Tappable(
          color: Colors.transparent,
          type: MaterialType.transparency,
          borderRadius: borderRadius,
          onTap: () {
            onTap();
          },
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(
                  child: Icon(
                    icon ??
                        (appStateSettings["outlinedIcons"]
                            ? Icons.add_outlined
                            : Icons.add_rounded),
                    size: 22,
                    color: iconColor,
                  ),
                ),
                if (labelUnder != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 2),
                    child: TextFont(
                      text: labelUnder ?? "",
                      fontSize: 14,
                      textColor: getColor(context, "textLight"),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    if (openPage != null) {
      return Padding(
        padding: margin,
        child: OpenContainerNavigation(
          openPage: openPage!,
          closedColor: Colors.transparent,
          closedElevation: 0,
          button: (openPage) {
            return getButton(openPage);
          },
          borderRadius: borderRadius,
          onClosed: () {
            if (afterOpenPage != null) afterOpenPage!();
          },
          onOpen: () {
            if (onOpenPage != null) onOpenPage!();
          },
        ),
      );
    }
    Widget button = getButton(onTap);
    return Padding(
      padding: margin,
      child: button,
    );
  }
}

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';

class ViewAllTransactionsButton extends StatelessWidget {
  const ViewAllTransactionsButton({this.onPress, super.key});
  final Function? onPress;

  @override
  Widget build(BuildContext context) {
    return LowKeyButton(
      onTap: () {
        if (onPress != null)
          onPress!();
        else
          PageNavigationFramework.changePage(
            context,
            1,
            switchNavbar:
                appStateSettings["customNavBarShortcut1"] == "transactions",
          );
      },
      text: "view-all-transactions".tr(),
    );
  }
}

class LowKeyButton extends StatelessWidget {
  const LowKeyButton({
    super.key,
    required this.onTap,
    required this.text,
    this.extraWidget,
    this.extraWidgetAtBeginning = false,
    this.color,
    this.textColor,
  });
  final VoidCallback onTap;
  final String text;
  final Widget? extraWidget;
  final bool extraWidgetAtBeginning;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      child: Tappable(
        color: color ??
            (isLight
                ? Theme.of(context).colorScheme.secondaryContainer
                : (appStateSettings["materialYou"]
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
                    : ProTokens.of(context).bgElevated)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: NotionMetrics.minTapTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (extraWidgetAtBeginning) extraWidget ?? SizedBox.shrink(),
                Flexible(
                  child: TextFont(
                    text: text,
                    textAlign: TextAlign.center,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    textColor: textColor ??
                        (isLight
                            ? Theme.of(context).colorScheme.primary
                            : ProTokens.of(context).textPrimary.withOpacity(0.5)),
                    maxLines: 5,
                  ),
                ),
                if (extraWidgetAtBeginning == false)
                  extraWidget ?? SizedBox.shrink(),
              ],
            ),
          ),
        ),
        onTap: onTap,
        borderRadius: NotionMetrics.radiusButton,
      ),
    );
  }
}

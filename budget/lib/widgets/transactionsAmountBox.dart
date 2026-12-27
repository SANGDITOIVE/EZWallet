import 'package:budget/colors.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:provider/provider.dart';

// If you just added an upcoming transaction and mark it as paid, it will not show up here
// This is because the query transactionsAmountStream needs to be updated to have the new DateTime.now(),
// as it won't catch the new transaction amount!

class TransactionsAmountBox extends StatelessWidget {
  const TransactionsAmountBox({
    this.openPage,
    this.onLongPress,
    required this.label,
    required this.totalWithCountStream,
    this.totalWithCountStream2,
    required this.textColor,
    this.absolute = true,
    this.invertSign = false,
    this.getTextColor,
    this.currencyKey,
    this.titleIcon,
    super.key,
  });
  final Widget? openPage;
  final Function? onLongPress;
  final String label;
  final Stream<TotalWithCount?> totalWithCountStream;
  final Stream<TotalWithCount?>? totalWithCountStream2;
  final Color textColor;
  final bool absolute;
  final bool invertSign;
  final String? currencyKey;
  final IconData? titleIcon;
  final Function(double)? getTextColor;

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final ProTokens? pro = context.maybePro;
    final Widget innerCard = OpenContainerNavigation(
        closedColor: pro != null
            ? Colors.transparent
            : ProTokens.of(context).surface,
        openPage: openPage ?? SizedBox.shrink(),
        borderRadius: NotionMetrics.radiusCard,
        button: (openContainer) {
          return Tappable(
            color: pro != null
                ? Colors.transparent
                : ProTokens.of(context).surface,
            borderRadius: NotionMetrics.radiusCard,
            onTap: () {
              if (openPage != null) openContainer();
            },
            onLongPress: () {
              if (onLongPress != null) onLongPress!();
            },
            child: Container(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(
                    NotionMetrics.cardPadding),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (titleIcon != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          HomeWidgetTitleIcon(
                            icon: titleIcon!,
                            boxSize: 22,
                            iconSize: 13,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: TextFont(
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              text: label,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              textColor: pro?.textSecondary ??
                                  (isLight
                                      ? ProTokens.light.textSecondary
                                      : ProTokens.of(context).textPrimary),
                            ),
                          ),
                        ],
                      )
                    else
                      TextFont(
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        text: label,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        textColor: pro?.textSecondary ??
                            (isLight
                                ? ProTokens.light.textSecondary
                                : ProTokens.of(context).textPrimary),
                      ),
                    const SizedBox(height: 6),
                    DoubleTotalWithCountStreamBuilder(
                      totalWithCountStream: totalWithCountStream,
                      totalWithCountStream2: totalWithCountStream2,
                      builder: (context, snapshot) {
                        double totalSpent = snapshot.data?.total ?? 0;
                        int totalCount = snapshot.data?.count ?? 0;
                        double finalAmount = snapshot.hasData == false ||
                                snapshot.data == null
                            ? 0
                            : absolute == true
                                ? (totalSpent).abs()
                                : totalSpent * (invertSign == true ? -1 : 1);
                        final Color resolvedAmountColor = getTextColor != null
                            ? getTextColor!(totalSpent)
                            : textColor;
                        return Column(
                          children: [
                            if (pro != null)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AnimatedAmountText(
                                  amount: finalAmount,
                                  formatter: (number) => convertToMoney(
                                    Provider.of<AllWallets>(context),
                                    number,
                                    currencyKey: currencyKey,
                                    addCurrencyName: currencyKey != null,
                                    finalNumber: finalAmount,
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: resolvedAmountColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 20,
                                    fontFamily: getResolvedFontFamily(),
                                    fontFamilyFallback: const ['Inter'],
                                  ),
                                ),
                              )
                            else
                              CountNumber(
                                count: finalAmount,
                                duration: Duration(milliseconds: 1000),
                                initialCount: (0),
                                textBuilder: (number) {
                                  return TextFont(
                                    text: convertToMoney(
                                        Provider.of<AllWallets>(context),
                                        number,
                                        currencyKey: currencyKey,
                                        addCurrencyName: currencyKey != null,
                                        finalNumber: finalAmount),
                                    textColor: resolvedAmountColor,
                                    fontWeight: FontWeight.w700,
                                    textAlign: TextAlign.center,
                                    autoSizeText: true,
                                    fontSize: 20,
                                    maxFontSize: 20,
                                    minFontSize: 12,
                                    maxLines: 1,
                                  );
                                },
                              ),
                            const SizedBox(height: 6),
                            TextFont(
                              maxLines: 2,
                              text: totalCount.toString() +
                                  " " +
                                  (totalCount == 1
                                      ? "transaction".tr().toLowerCase()
                                      : "transactions".tr().toLowerCase()),
                              fontSize: 12,
                              textAlign: TextAlign.center,
                              textColor: ProTokens.of(context).textSecondary,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    if (pro != null) {
      return ProElevatedSurface(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
        child: innerCard,
      );
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
        border: Border.all(
          color: isLight
              ? ProTokens.light.borderSubtle
              : Colors.white.withOpacity(0.08),
          width: 1,
        ),
        boxShadow: boxShadowCheck(boxShadowGeneral(context)),
      ),
      child: innerCard,
    );
  }
}

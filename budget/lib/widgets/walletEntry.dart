import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/homePage/homePageWalletSwitcher.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_features/stocks/pages/securities_wallet_detail_page.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as riverpod;
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/countNumber.dart';

class WalletEntry extends StatelessWidget {
  const WalletEntry(
      {super.key, required this.walletWithDetails, required this.selected});
  final WalletWithDetails walletWithDetails;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final ProTokens? pro = context.maybePro;
    final Color selectedAccent = pro != null
        ? pro.borderStrong
        : isLight
            ? Theme.of(context).colorScheme.primary
            : HexColor(walletWithDetails.wallet.colour,
                    defaultColor: Theme.of(context).colorScheme.primary)
                .withOpacity(0.7);
    return riverpod.Consumer(
      builder: (context, ref, _) {
        final valuation = ref.watch(portfolioValuationProvider);
        final stockSummary =
            valuation.byWalletPk[walletWithDetails.wallet.walletPk];
        final isSecurities = stockSummary != null;
        double deltaInWalletCurrency = 0;
        if (isSecurities) {
          final deltaVnd = stockSummary.netWorthNonCashDeltaVnd.toDouble();
          final walletCurrency =
              (walletWithDetails.wallet.currency ?? 'vnd').toLowerCase();
          if (walletCurrency == 'vnd' || deltaVnd == 0) {
            deltaInWalletCurrency = deltaVnd;
          } else {
            final allWallets = Provider.of<AllWallets>(context, listen: false);
            final vndToPrimary =
                amountRatioToPrimaryCurrency(allWallets, 'vnd');
            final walletToPrimary =
                amountRatioToPrimaryCurrency(allWallets, walletCurrency);
            deltaInWalletCurrency = walletToPrimary > 0
                ? deltaVnd * (vndToPrimary / walletToPrimary)
                : deltaVnd;
          }
        }
        final double? overrideAmount = isSecurities
            ? (walletWithDetails.totalSpent ?? 0) + deltaInWalletCurrency
            : null;
        final bool isVi = isVietnameseLocale(context);
        final String subtitleText = isSecurities
            ? "${isVi ? 'Tiền' : 'Cash'} ${VndAmountMapper.formatCompactVnd((walletWithDetails.totalSpent ?? 0).round())} · ${isVi ? 'CP' : 'Stocks'} ${VndAmountMapper.formatCompactVnd(stockSummary.stockMarketValueVnd)}"
            : walletWithDetails.numberTransactions.toString() +
                " " +
                (walletWithDetails.numberTransactions == 1
                    ? "transaction".tr().toLowerCase()
                    : "transactions".tr().toLowerCase());

        return DemoTourTarget(
          id: DemoTourTargetIds.walletCardStocks,
          enabled: walletWithDetails.wallet.walletPk == 'demo-wallet-stocks',
          borderRadius: NotionMetrics.radiusCard,
          child: Container(
            padding: const EdgeInsetsDirectional.only(start: 6, end: 6),
          decoration: BoxDecoration(
            borderRadius:
                BorderRadiusDirectional.circular(NotionMetrics.radiusCard),
            boxShadow: boxShadowCheck(boxShadowGeneral(context)),
          ),
          child: OpenContainerNavigation(
            borderRadius: NotionMetrics.radiusCard,
            openPage: isSecurities
                ? SecuritiesWalletDetailPage(
                    walletPk: walletWithDetails.wallet.walletPk)
                : WatchedWalletDetailsPage(
                    walletPk: walletWithDetails.wallet.walletPk),
            button: (openContainer) {
              return Tappable(
                color: pro != null
                    ? Colors.transparent
                    : getColor(context, "lightDarkAccentHeavyLight"),
                borderRadius: NotionMetrics.radiusCard,
                child: AnimatedContainer(
                  decoration: BoxDecoration(
                    gradient: pro?.gradCard,
                    borderRadius: BorderRadiusDirectional.circular(
                        NotionMetrics.radiusCard),
                    border: Border.all(
                      width: selected ? 1.5 : 1.0,
                      color: selected
                          ? selectedAccent
                          : (pro != null
                              ? pro.borderSubtle
                              : (isLight
                                  ? NotionColors.hairlineBorder
                                  : Colors.white.withOpacity(0.08))),
                    ),
                  ),
                  duration: NotionMetrics.motionFast,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(
                        NotionMetrics.cardPadding),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PositionedDirectional(
                          end: -6,
                          top: -4,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadiusDirectional.circular(
                                  NotionMetrics.radiusPill),
                              color: HexColor(walletWithDetails.wallet.colour,
                                      defaultColor:
                                          Theme.of(context).colorScheme.primary)
                                  .withOpacity(0.85),
                            ),
                            width: 12,
                            height: 12,
                          ),
                        ),
                        Container(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(end: 17),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (BrandTagCodec.decodeWalletIcon(
                                            walletWithDetails
                                                .wallet.iconName) !=
                                        null) ...[
                                      BrandIconWidget(
                                        brandId: BrandTagCodec.decodeWalletIcon(
                                            walletWithDetails.wallet.iconName)!,
                                        size: 20,
                                        borderRadius: 6,
                                        padding: 2,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: TextFont(
                                        text: walletWithDetails.wallet.name,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (isSecurities) ...[
                                      const SizedBox(width: 5),
                                      const _SecuritiesBadgePill(),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              AmountAccount(
                                walletWithDetails: walletWithDetails,
                                textAlign: TextAlign.start,
                                fontSize: 18,
                                overrideAmount: overrideAmount,
                              ),
                              const SizedBox(height: 2),
                              TextFont(
                                textAlign: TextAlign.start,
                                text: subtitleText,
                                fontSize: isSecurities ? 11 : 12,
                                textColor: getColor(context, "textLight"),
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                onTap: () async {
                  if (DemoModeManager.isActive &&
                      walletWithDetails.wallet.walletPk ==
                          'demo-wallet-stocks') {
                    final stepId = DemoTourController.instance.currentStepId;
                    if (stepId == 't4_s2') {
                      setPrimaryWallet(walletWithDetails.wallet.walletPk,
                          allWallets:
                              Provider.of<AllWallets>(context, listen: false));
                      pushRoute(
                        context,
                        WalletDetailsPage(wallet: walletWithDetails.wallet),
                      );
                      DemoTourController.instance
                          .notifyEvent(DemoTourEvents.walletStocksSelected);
                      return;
                    }
                    if (stepId == 't5_s1') {
                      setPrimaryWallet(walletWithDetails.wallet.walletPk,
                          allWallets:
                              Provider.of<AllWallets>(context, listen: false));
                      openContainer();
                      return;
                    }
                  }
                  if (selected) {
                    openContainer();
                  } else {
                    setPrimaryWallet(walletWithDetails.wallet.walletPk,
                        allWallets:
                            Provider.of<AllWallets>(context, listen: false));
                  }
                },
                onLongPress: () {
                  pushRoute(
                    context,
                    AddWalletPage(
                      wallet: walletWithDetails.wallet,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.All,
                    ),
                  );
                },
              );
            },
          ),
        ),
        );
      },
    );
  }
}

class WalletEntryRow extends StatelessWidget {
  const WalletEntryRow({
    super.key,
    required this.walletWithDetails,
    required this.selected,
    this.isCurrencyRow = false,
    this.percent,
  });
  final WalletWithDetails walletWithDetails;
  final bool selected;
  final bool isCurrencyRow;
  final double? percent;

  @override
  Widget build(BuildContext context) {
    return riverpod.Consumer(
      builder: (context, ref, _) {
        final valuation = ref.watch(portfolioValuationProvider);
        final stockSummary = !isCurrencyRow
            ? valuation.byWalletPk[walletWithDetails.wallet.walletPk]
            : null;
        final isSecurities = stockSummary != null;
        double deltaInWalletCurrency = 0;
        if (isSecurities) {
          final deltaVnd = stockSummary.netWorthNonCashDeltaVnd.toDouble();
          final walletCurrency =
              (walletWithDetails.wallet.currency ?? 'vnd').toLowerCase();
          if (walletCurrency == 'vnd' || deltaVnd == 0) {
            deltaInWalletCurrency = deltaVnd;
          } else {
            final allWallets = Provider.of<AllWallets>(context, listen: false);
            final vndToPrimary =
                amountRatioToPrimaryCurrency(allWallets, 'vnd');
            final walletToPrimary =
                amountRatioToPrimaryCurrency(allWallets, walletCurrency);
            deltaInWalletCurrency = walletToPrimary > 0
                ? deltaVnd * (vndToPrimary / walletToPrimary)
                : deltaVnd;
          }
        }
        final double? overrideAmount = isSecurities
            ? (walletWithDetails.totalSpent ?? 0) + deltaInWalletCurrency
            : null;

        return OpenContainerNavigation(
          borderRadius: 0,
          openPage: isCurrencyRow
              ? WalletDetailsPage(
                  wallet: null,
                  initialSearchFilters: SearchFilters(
                    walletPks: Provider.of<AllWallets>(context)
                        .list
                        .where((wallet) =>
                            wallet.currency ==
                            walletWithDetails.wallet.currency)
                        .map((e) => e.walletPk)
                        .toList(),
                  ),
                )
              : (isSecurities
                  ? SecuritiesWalletDetailPage(
                      walletPk: walletWithDetails.wallet.walletPk)
                  : WatchedWalletDetailsPage(
                      walletPk: walletWithDetails.wallet.walletPk)),
          closedColor: getColor(context, "lightDarkAccentHeavyLight"),
          button: (openContainer) {
            return Tappable(
              color: Colors.transparent,
              borderRadius: 0,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 18, vertical: 8),
                child: Container(
                  child: Row(
                    mainAxisSize: MainAxisSize.max,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            if (!isCurrencyRow &&
                                BrandTagCodec.decodeWalletIcon(
                                        walletWithDetails.wallet.iconName) !=
                                    null)
                              Container(
                                padding: const EdgeInsets.all(1.5),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: selected
                                      ? Border.all(
                                          width: 2,
                                          color: HexColor(
                                            walletWithDetails.wallet.colour,
                                            defaultColor: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ).withOpacity(0.85),
                                        )
                                      : null,
                                ),
                                child: BrandIconWidget(
                                  brandId: BrandTagCodec.decodeWalletIcon(
                                      walletWithDetails.wallet.iconName)!,
                                  size: 22,
                                  borderRadius: 6,
                                  padding: 2,
                                ),
                              )
                            else
                              ScaledAnimatedSwitcher(
                                keyToWatch: selected.toString(),
                                child: selected
                                    ? Container(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadiusDirectional.circular(
                                                  100),
                                          color: HexColor(
                                            walletWithDetails.wallet.colour,
                                            defaultColor: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ).withOpacity(0.7),
                                        ),
                                        width: 20,
                                        height: 20,
                                      )
                                    : Transform.scale(
                                        scale: 0.9,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadiusDirectional
                                                    .circular(100),
                                            border: Border.all(
                                              width: 2,
                                              color: HexColor(
                                                walletWithDetails.wallet.colour,
                                                defaultColor: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              ).withOpacity(0.7),
                                            ),
                                          ),
                                          width: 20,
                                          height: 20,
                                        ),
                                      ),
                              ),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 17,
                                  start: 10,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: TextFont(
                                        textAlign: TextAlign.start,
                                        text: "",
                                        maxLines: 1,
                                        richTextSpan: [
                                          TextSpan(
                                            text: isCurrencyRow
                                                ? (walletWithDetails
                                                            .wallet.currency ??
                                                        "")
                                                    .toString()
                                                    .allCaps
                                                : walletWithDetails.wallet.name,
                                            style: TextStyle(
                                              fontSize: 18,
                                              color: getColor(context, "black"),
                                              fontFamily:
                                                  getResolvedFontFamily(),
                                              fontFamilyFallback: ['Inter'],
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          if (percent != null)
                                            TextSpan(
                                              text: "  " +
                                                  "(" +
                                                  convertToPercent(percent ?? 0,
                                                      useLessThanZero: true) +
                                                  ")",
                                              style: TextStyle(
                                                fontSize: 15,
                                                color: getColor(
                                                    context, "textLight"),
                                                fontFamily:
                                                    getResolvedFontFamily(),
                                                fontFamilyFallback: ['Inter'],
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (isSecurities) ...[
                                      const SizedBox(width: 6),
                                      const _SecuritiesBadgePill(),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      AmountAccount(
                        walletWithDetails: walletWithDetails,
                        textAlign: TextAlign.end,
                        fontSize: 18,
                        overrideAmount: overrideAmount,
                      )
                    ],
                  ),
                ),
              ),
              onTap: () async {
                if (selected || isCurrencyRow) {
                  openContainer();
                } else {
                  setPrimaryWallet(walletWithDetails.wallet.walletPk,
                      allWallets:
                          Provider.of<AllWallets>(context, listen: false));
                }
              },
              onLongPress: () async {
                if (isCurrencyRow) {
                  await openBottomSheet(
                    context,
                    EditHomePagePinnedWalletsPopup(
                      homePageWidgetDisplay: HomePageWidgetDisplay.WalletList,
                      showCyclePicker: true,
                    ),
                    useCustomController: true,
                  );
                  homePageStateKey.currentState?.refreshState();
                } else {
                  pushRoute(
                    context,
                    AddWalletPage(
                      wallet: walletWithDetails.wallet,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.All,
                    ),
                  );
                }
              },
            );
          },
        );
      },
    );
  }
}

class _SecuritiesBadgePill extends StatelessWidget {
  const _SecuritiesBadgePill();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isVietnameseLocale(context) ? 'CK' : 'Stock',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: primary,
        ),
      ),
    );
  }
}

class AmountAccount extends StatelessWidget {
  const AmountAccount({
    required this.walletWithDetails,
    required this.textAlign,
    required this.fontSize,
    this.overrideAmount,
    super.key,
  });

  final WalletWithDetails walletWithDetails;
  final TextAlign textAlign;
  final double fontSize;
  final double? overrideAmount;

  @override
  Widget build(BuildContext context) {
    final double rawTotal =
        overrideAmount ?? (walletWithDetails.totalSpent ?? 0);
    double? roundedWalletWithTotal = (double.tryParse(
        absoluteZero(rawTotal)
            .toStringAsFixed(walletWithDetails.wallet.decimals)));
    Color textColor =
        appStateSettings["accountColorfulAmountsWithArrows"] == true
            ? roundedWalletWithTotal == 0
                ? getColor(context, "black")
                : rawTotal > 0
                    ? getColor(context, "incomeAmount")
                    : getColor(context, "expenseAmount")
            : getColor(context, "black");
    double finalTotal =
        appStateSettings["accountColorfulAmountsWithArrows"] == true
            ? rawTotal.abs()
            : (absoluteZero(rawTotal));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (appStateSettings["accountColorfulAmountsWithArrows"] == true)
          AnimatedSizeSwitcher(
            child: roundedWalletWithTotal == 0
                ? Container(
                    key: ValueKey(1),
                  )
                : IncomeOutcomeArrow(
                    key: ValueKey(2),
                    isIncome: rawTotal > 0,
                    iconSize: 24,
                    width: 14,
                    height: 10,
                  ),
          ),
        CountNumber(
          lazyFirstRender: false,
          count: finalTotal,
          duration: Duration(milliseconds: 1000),
          decimals: walletWithDetails.wallet.decimals,
          initialCount: 0,
          textBuilder: (number) {
            return TextFont(
              textAlign: textAlign,
              text: convertToMoney(
                Provider.of<AllWallets>(context),
                number,
                finalNumber: finalTotal,
                currencyKey: walletWithDetails.wallet.currency,
                decimals: walletWithDetails.wallet.decimals,
                addCurrencyName:
                    Provider.of<AllWallets>(context).allContainSameCurrency() ==
                        false,
              ),
              textColor: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
            );
          },
        ),
      ],
    );
  }
}

// set selectedWallet, update selectedWallet
Future<bool> setPrimaryWallet(String walletPk, {AllWallets? allWallets}) async {
  if (allWallets != null &&
      allWallets.indexedByPk[appStateSettings["selectedWalletPk"]]?.currency !=
          null &&
      allWallets.indexedByPk[walletPk]?.currency != null &&
      allWallets.indexedByPk[appStateSettings["selectedWalletPk"]]?.currency ==
          allWallets.indexedByPk[walletPk]?.currency &&
      allWallets.indexedByPk[appStateSettings["selectedWalletPk"]]?.decimals !=
          null &&
      allWallets.indexedByPk[walletPk]?.decimals != null &&
      allWallets.indexedByPk[appStateSettings["selectedWalletPk"]]?.decimals ==
          allWallets.indexedByPk[walletPk]?.decimals) {
    // The currency has not changed, we do not need to refresh the global state!
    await updateSettings("selectedWalletPk", walletPk,
        updateGlobalState: false);
  } else {
    // The currency has changed, or we do not have access to allWallets, so we need to refresh the global state
    await updateSettings("selectedWalletPk", walletPk, updateGlobalState: true);
  }
  selectedWalletPkController.add(SelectedWalletPk(selectedWalletPk: walletPk));
  return true;
}

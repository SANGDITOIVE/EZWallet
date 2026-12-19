import 'package:budget/colors.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/homePage/homePageWalletSwitcher.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_features/charts/pie_chart_3d.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/util/keepAliveClientMixin.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/periodCyclePicker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class HomePageNetWorth extends StatefulWidget {
  const HomePageNetWorth({super.key});

  @override
  State<HomePageNetWorth> createState() => _HomePageNetWorthState();
}

Color _walletFallbackColor(int index, {ProTokens? pro}) {
  if (pro != null) {
    return pro.categoryColor(index);
  }
  const palette = <Color>[
    Color(0xFF4F46E5),
    Color(0xFF06B6D4),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFFEF4444),
  ];
  return palette[index % palette.length];
}

class _HomePageNetWorthState extends State<HomePageNetWorth> {
  int? _selectedSliceIndex;

  @override
  Widget build(BuildContext context) {
    final allWallets = Provider.of<AllWallets>(context);
    final bool useAllWallets = appStateSettings["netWorthAllWallets"] == true;

    return KeepAliveClientMixin(
      child: StreamBuilder<List<TransactionWallet>>(
        stream: database.getAllPinnedWallets(HomePageWidgetDisplay.NetWorth).$1,
        builder: (context, pinnedSnapshot) {
          final List<String>? walletPks =
              useAllWallets || (pinnedSnapshot.data ?? []).isEmpty
                  ? null
                  : pinnedSnapshot.data!.map((w) => w.walletPk).toList();

          return StreamBuilder<List<WalletWithDetails>>(
            stream: database.watchAllWalletsWithDetails(
              homePageWidgetDisplay:
                  useAllWallets ? null : HomePageWidgetDisplay.NetWorth,
            ),
            builder: (context, walletsDetailSnap) {
              final allDetails = walletsDetailSnap.data ?? const <WalletWithDetails>[];
              final filteredDetails = walletPks == null
                  ? allDetails
                  : allDetails
                      .where((d) => walletPks.contains(d.wallet.walletPk))
                      .toList();

              final positiveWallets = filteredDetails
                  .where((d) => (d.totalSpent ?? 0) > 0)
                  .toList();

              final double totalPositive = positiveWallets.fold<double>(
                0,
                (acc, d) => acc + (d.totalSpent ?? 0),
              );

              final ProTokens? pro = context.maybePro;
              final List<Pie3DSlice> pieSlices = [
                for (int i = 0; i < positiveWallets.length; i++)
                  Pie3DSlice(
                    id: positiveWallets[i].wallet.walletPk,
                    label: positiveWallets[i].wallet.name,
                    value: (positiveWallets[i].totalSpent ?? 0),
                    color: positiveWallets[i].wallet.colour != null
                        ? HexColor(positiveWallets[i].wallet.colour!)
                        : _walletFallbackColor(i, pro: pro),
                  ),
              ];

              final int? safeSelectedIndex = (_selectedSliceIndex != null &&
                      _selectedSliceIndex! >= 0 &&
                      _selectedSliceIndex! < positiveWallets.length)
                  ? _selectedSliceIndex
                  : null;
              final WalletWithDetails? selectedWalletDetail =
                  safeSelectedIndex != null
                      ? positiveWallets[safeSelectedIndex]
                      : null;

              final bool isLight =
                  Theme.of(context).brightness == Brightness.light;
              final Widget cardContent = Tappable(
                    borderRadius: NotionMetrics.radiusCard,
                    color: Colors.transparent,
                    onLongPress: () async {
                      await openNetWorthSettings(context);
                      homePageStateKey.currentState?.refreshState();
                    },
                    onTap: () {
                      pushRoute(
                        context,
                        WalletDetailsPage(
                          wallet: selectedWalletDetail?.wallet,
                          initialSearchFilters: SearchFilters(
                            dateTimeRange: getDateTimeRangeForPassedSearchFilters(
                              cycleSettingsExtension: "NetWorth",
                            ),
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                          12, 16, 16, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Left: Interactive 3D Pie Chart of Wallet Allocation
                          Expanded(
                            flex: 5,
                            child: SizedBox(
                              height: 142,
                              child: Interactive3DPieChart(
                                depth: 16,
                                tilt: 0.60,
                                slices: pieSlices,
                                selectedIndex: safeSelectedIndex,
                                onSelectSlice: (idx) {
                                  setState(() => _selectedSliceIndex = idx);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Right: Total Net Worth or Selected Wallet Details
                          Expanded(
                            flex: 6,
                            child: StreamBuilder<TotalWithCount?>(
                              stream: database.watchTotalWithCountOfWallet(
                                isIncome: null,
                                allWallets: allWallets,
                                followCustomPeriodCycle: true,
                                cycleSettingsExtension: "NetWorth",
                                searchFilters:
                                    SearchFilters(walletPks: walletPks ?? []),
                              ),
                              builder: (context, totalSnap) {
                                final double netWorthAmount =
                                    totalSnap.data?.total ?? 0;
                                final int txCount =
                                    totalSnap.data?.count ?? 0;
                                final String? currencyKey = allWallets
                                    .indexedByPk[
                                        appStateSettings["selectedWalletPk"]]
                                    ?.currency;

                                final bool isWalletSelected =
                                    selectedWalletDetail != null;
                                final double displayAmount = isWalletSelected
                                    ? (selectedWalletDetail.totalSpent ?? 0)
                                    : netWorthAmount;
                                final String title = isWalletSelected
                                    ? selectedWalletDetail.wallet.name
                                    : "net-worth".tr();

                                final double sharePct =
                                    isWalletSelected && totalPositive > 0
                                        ? ((selectedWalletDetail.totalSpent ??
                                                    0) /
                                                totalPositive) *
                                            100
                                        : 100;
                                final Color amountColor =
                                    appStateSettings["netTotalsColorful"] ==
                                            true
                                        ? (displayAmount >= 0
                                            ? getColor(context, "incomeAmount")
                                            : getColor(
                                                context, "expenseAmount"))
                                        : getColor(context, "black");

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        if (isWalletSelected)
                                          Container(
                                            width: 10,
                                            height: 10,
                                            margin: const EdgeInsetsDirectional.only(
                                                end: 6),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: pieSlices[safeSelectedIndex!]
                                                  .color,
                                            ),
                                          ),
                                        Expanded(
                                          child: TextFont(
                                            text: title,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            textColor:
                                                getColor(context, "textLight"),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: AlignmentDirectional.centerStart,
                                      child: pro != null
                                          ? AnimatedAmountText(
                                              amount: displayAmount,
                                              formatter: (val) =>
                                                  convertToMoney(
                                                allWallets,
                                                val,
                                                currencyKey: isWalletSelected
                                                    ? selectedWalletDetail
                                                        .wallet.currency
                                                    : currencyKey,
                                                finalNumber: displayAmount,
                                              ),
                                              style: TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.bold,
                                                color: amountColor,
                                                fontFamily:
                                                    getResolvedFontFamily(),
                                                fontFamilyFallback: const [
                                                  'Inter'
                                                ],
                                              ),
                                            )
                                          : TextFont(
                                              text: convertToMoney(
                                                allWallets,
                                                displayAmount,
                                                currencyKey: isWalletSelected
                                                    ? selectedWalletDetail
                                                        .wallet.currency
                                                    : currencyKey,
                                              ),
                                              fontSize: 22,
                                              fontWeight: FontWeight.bold,
                                              textColor: amountColor,
                                            ),
                                    ),
                                    const SizedBox(height: 8),
                                    if (isWalletSelected) ...[
                                      TextFont(
                                        text:
                                            "${sharePct.toStringAsFixed(1)}% • ${(selectedWalletDetail.wallet.currency ?? 'vnd').toUpperCase()}",
                                        fontSize: 12.5,
                                        textColor:
                                            getColor(context, "textLight"),
                                      ),
                                      const SizedBox(height: 8),
                                      GestureDetector(
                                        onTap: () => setState(
                                            () => _selectedSliceIndex = null),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            color: pro != null
                                                ? pro.accentSoft
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .primary
                                                    .withOpacity(0.14),
                                          ),
                                          child: TextFont(
                                            text: context.locale.languageCode ==
                                                    'vi'
                                                ? "Xem tổng tài sản"
                                                : "Show total",
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            textColor: pro?.textPrimary ??
                                                Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                          ),
                                        ),
                                      ),
                                    ] else ...[
                                      TextFont(
                                        text:
                                            "$txCount ${"transactions".tr().toLowerCase()}",
                                        fontSize: 12.5,
                                        textColor:
                                            getColor(context, "textLight"),
                                      ),
                                      const SizedBox(height: 4),
                                      TextFont(
                                        text: context.locale.languageCode ==
                                                'vi'
                                            ? "Chạm biểu đồ để xem ví"
                                            : "Tap chart to inspect wallet",
                                        fontSize: 11.5,
                                        textColor: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withOpacity(0.85),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
              return Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: NotionMetrics.cardGap,
                  start: NotionMetrics.screenPadding,
                  end: NotionMetrics.screenPadding,
                ),
                child: pro != null
                    ? ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 174),
                        child: ProElevatedSurface(
                          isHero: true,
                          enableFocalGlow: true,
                          borderRadius:
                              BorderRadius.circular(NotionMetrics.radiusCard),
                          child: cardContent,
                        ),
                      )
                    : Container(
                        constraints: const BoxConstraints(minHeight: 174),
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(NotionMetrics.radiusCard),
                          color: getColor(context, "lightDarkAccentHeavyLight"),
                          border: Border.all(
                            color: isLight
                                ? NotionColors.hairlineBorder
                                : Colors.white.withOpacity(0.08),
                            width: 1,
                          ),
                          boxShadow: boxShadowCheck(boxShadowGeneral(context)),
                        ),
                        child: cardContent,
                      ),
              );
            },
          );
        },
      ),
    );
  }
}

class WalletPickerPeriodCycle extends StatefulWidget {
  const WalletPickerPeriodCycle({
    required this.allWalletsSettingKey,
    required this.cycleSettingsExtension,
    required this.homePageWidgetDisplay,
    this.onlyShowCycleOption = false,
    super.key,
  });
  final String? allWalletsSettingKey;
  final String cycleSettingsExtension;
  final HomePageWidgetDisplay? homePageWidgetDisplay;
  final bool onlyShowCycleOption;

  @override
  State<WalletPickerPeriodCycle> createState() =>
      _WalletPickerPeriodCycleState();
}

class _WalletPickerPeriodCycleState extends State<WalletPickerPeriodCycle> {
  late bool allWalletsSelected =
      appStateSettings[widget.allWalletsSettingKey] == true;

  @override
  Widget build(BuildContext context) {
    // We can hide the all wallets selection if only one wallet
    // If no wallets selected, all of them are by default, so even if user removes one
    // and we didn't have any selected, we are okay!
    bool showAllWalletsSelection = widget.homePageWidgetDisplay != null &&
        widget.allWalletsSettingKey != null &&
        Provider.of<AllWallets>(context).list.length > 1;
    return Column(
      children: [
        if (showAllWalletsSelection)
          Row(
            children: [
              Expanded(
                child: AnimatedOpacity(
                  duration: Duration(milliseconds: 500),
                  opacity: allWalletsSelected ? 1 : 0.5,
                  child: OutlinedButtonStacked(
                    filled: allWalletsSelected,
                    alignStart: true,
                    alignBeside: true,
                    padding: EdgeInsetsDirectional.only(
                        start: 20, end: 15, top: 15, bottom: 15),
                    showToggleSwitch: true,
                    text: "all-accounts".tr(),
                    iconData: appStateSettings["outlinedIcons"]
                        ? Icons.account_balance_wallet_outlined
                        : Icons.account_balance_wallet_rounded,
                    onTap: () {
                      updateSettings(
                          widget.allWalletsSettingKey!, !allWalletsSelected,
                          updateGlobalState: false);
                      setState(() {
                        allWalletsSelected = !allWalletsSelected;
                      });
                    },
                  ),
                ),
              ),
            ],
          ),
        if (showAllWalletsSelection) SizedBox(height: 10),
        // CheckItems(
        //   triggerInitialOnChanged: false,
        //   minVerticalPadding: 0,
        //   allSelected: allWalletsSelected,
        //   initial: (appStateSettings["netWorthSelectedWalletPks"] ?? [])
        //       .cast<String>(),
        //   items: [
        //     for (String walletPk
        //         in Provider.of<AllWallets>(context, listen: false)
        //             .indexedByPk
        //             .keys)
        //       walletPk
        //   ],
        //   onChanged: (currentValues) {
        //     updateSettings("netWorthAllWallets", false,
        //         updateGlobalState: false);
        //     setState(() {
        //       allWalletsSelected = false;
        //     });
        //   },
        //   displayFilter: (item, itemIndex) {
        //     return Provider.of<AllWallets>(context, listen: false)
        //         .indexedByPk[item]!
        //         .name;
        //   },
        //   colorFilter: (item) {
        //     return dynamicPastel(
        //       context,
        //       lightenPastel(
        //         HexColor(
        //             Provider.of<AllWallets>(context, listen: false)
        //                 .indexedByPk[item]!
        //                 .colour,
        //             defaultColor: Theme.of(context).colorScheme.primary),
        //         amount: 0.2,
        //       ),
        //       amount: 0.1,
        //     );
        //   },
        // ),
        if (showAllWalletsSelection)
          AnimatedExpanded(
            axis: Axis.vertical,
            expand: allWalletsSelected == false,
            child: EditHomePagePinnedWalletsPopup(
              includeFramework: false,
              homePageWidgetDisplay: widget.homePageWidgetDisplay!,
              highlightSelected: true,
              useCheckMarks: true,
              onAnySelected: () {
                updateSettings(widget.allWalletsSettingKey!, false,
                    updateGlobalState: false);
                setState(() {
                  allWalletsSelected = false;
                });
              },
              allSelected: allWalletsSelected,
            ),
          ),
        Padding(
          padding: showAllWalletsSelection
              ? EdgeInsetsDirectional.zero
              : const EdgeInsetsDirectional.only(top: 8.0),
          child: HorizontalBreakAbove(
            enabled: showAllWalletsSelection,
            child: PeriodCyclePicker(
              cycleSettingsExtension: widget.cycleSettingsExtension,
              onlyShowCycleOption: widget.onlyShowCycleOption,
            ),
          ),
        ),
      ],
    );
  }
}

Future openNetWorthSettings(BuildContext context) {
  return openBottomSheet(
    context,
    PopupFramework(
      title: "net-worth".tr(),
      subtitle: "applies-to-homepage".tr() +
          (getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid
              ? " " + "and-applies-to-widget".tr()
              : ""),
      child: WalletPickerPeriodCycle(
        allWalletsSettingKey: "netWorthAllWallets",
        cycleSettingsExtension: "NetWorth",
        homePageWidgetDisplay: HomePageWidgetDisplay.NetWorth,
      ),
    ),
  );
}

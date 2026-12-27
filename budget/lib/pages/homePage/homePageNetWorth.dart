import 'package:budget/colors.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/v2_features/home/quick_add_bar.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/homePage/homePageWalletSwitcher.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_features/charts/pie_chart_3d.dart';
import 'package:budget/v2_features/stocks/pages/securities_wallet_detail_page.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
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
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ConsumerState, ConsumerStatefulWidget;

class HomePageNetWorth extends ConsumerStatefulWidget {
  const HomePageNetWorth({super.key});

  @override
  ConsumerState<HomePageNetWorth> createState() => _HomePageNetWorthState();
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

class _HomePageNetWorthState extends ConsumerState<HomePageNetWorth> {
  int? _selectedSliceIndex;

  Stream<List<TransactionWallet>>? _pinnedWalletsStream;
  Stream<List<WalletWithDetails>>? _walletsDetailStream;
  bool? _cachedDetailUseAllWallets;
  Stream<TotalWithCount?>? _totalNetWorthStream;
  String? _cachedTotalWalletKey;
  AllWallets? _cachedAllWallets;
  bool? _cachedTotalUseAllWallets;

  List<TransactionWallet>? _lastPinnedWallets;
  List<WalletWithDetails>? _lastWalletDetails;
  double? _lastKnownNetWorth;
  int? _lastKnownTxCount;
  int _lastSyncRevision = -1;

  void _invalidateStreamsForSyncIfNeeded(int syncRevision) {
    if (_lastSyncRevision == -1) {
      _lastSyncRevision = syncRevision;
      return;
    }
    if (_lastSyncRevision != syncRevision) {
      _lastSyncRevision = syncRevision;
      _walletsDetailStream = null;
      _totalNetWorthStream = null;
      _cachedAllWallets = null;
      _cachedTotalWalletKey = null;
      _lastKnownNetWorth = null;
      _lastKnownTxCount = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _pinnedWalletsStream =
        database.getAllPinnedWallets(HomePageWidgetDisplay.NetWorth).$1;
  }

  Stream<List<WalletWithDetails>> _getWalletsDetailStream(bool useAllWallets) {
    if (_walletsDetailStream == null ||
        _cachedDetailUseAllWallets != useAllWallets) {
      _cachedDetailUseAllWallets = useAllWallets;
      _walletsDetailStream = database.watchAllWalletsWithDetails(
        homePageWidgetDisplay:
            useAllWallets ? null : HomePageWidgetDisplay.NetWorth,
      );
    }
    return _walletsDetailStream!;
  }

  Stream<TotalWithCount?> _getTotalStream({
    required AllWallets allWallets,
    required bool useAllWallets,
    required List<String>? walletPks,
  }) {
    final String walletKey = (walletPks ?? const <String>[]).join(',');
    if (_totalNetWorthStream == null ||
        !identical(_cachedAllWallets, allWallets) ||
        _cachedTotalUseAllWallets != useAllWallets ||
        _cachedTotalWalletKey != walletKey) {
      _cachedAllWallets = allWallets;
      _cachedTotalUseAllWallets = useAllWallets;
      _cachedTotalWalletKey = walletKey;
      _totalNetWorthStream = database.watchTotalWithCountOfWallet(
        isIncome: null,
        allWallets: allWallets,
        followCustomPeriodCycle: true,
        cycleSettingsExtension: "NetWorth",
        searchFilters: SearchFilters(walletPks: walletPks ?? []),
      );
    }
    return _totalNetWorthStream!;
  }

  @override
  Widget build(BuildContext context) {
    final allWallets = ref.watch(allWalletsOrEmptyProvider);
    final bool useAllWallets = appStateSettings["netWorthAllWallets"] == true;
    final stockValuation = ref.watch(portfolioValuationProvider);
    final int syncRevision =
        ref.watch(syncControllerProvider.select((s) => s.syncRevision));
    _invalidateStreamsForSyncIfNeeded(syncRevision);

    return KeepAliveClientMixin(
      child: StreamBuilder<List<TransactionWallet>>(
        stream: _pinnedWalletsStream,
        builder: (context, pinnedSnapshot) {
          if (pinnedSnapshot.hasData) {
            _lastPinnedWallets = pinnedSnapshot.data;
          }
          final List<TransactionWallet> pinnedWallets =
              pinnedSnapshot.data ?? _lastPinnedWallets ?? const [];
          final List<String>? walletPks =
              useAllWallets || pinnedWallets.isEmpty
                  ? null
                  : pinnedWallets.map((w) => w.walletPk).toList();

          return StreamBuilder<List<WalletWithDetails>>(
            stream: _getWalletsDetailStream(useAllWallets),
            builder: (context, walletsDetailSnap) {
              if (walletsDetailSnap.hasData) {
                _lastWalletDetails = walletsDetailSnap.data;
              }
              final allDetails = walletsDetailSnap.data ??
                  _lastWalletDetails ??
                  const <WalletWithDetails>[];
              final filteredDetails = walletPks == null
                  ? allDetails
                  : allDetails
                      .where((d) => walletPks.contains(d.wallet.walletPk))
                      .toList();

              final double vndToPrimary =
                  amountRatioToPrimaryCurrency(allWallets, 'vnd');
              double nonCashDeltaForPrimary = 0;
              for (final entry in stockValuation.byWalletPk.entries) {
                if (walletPks != null && !walletPks.contains(entry.key)) {
                  continue;
                }
                nonCashDeltaForPrimary +=
                    entry.value.netWorthNonCashDeltaVnd.toDouble() *
                        vndToPrimary;
              }

              double effectiveWalletTotal(WalletWithDetails d) {
                final stock = stockValuation.byWalletPk[d.wallet.walletPk];
                final deltaVnd = stock?.netWorthNonCashDeltaVnd.toDouble() ?? 0;
                if (deltaVnd == 0) return d.totalSpent ?? 0;
                final currency = (d.wallet.currency ?? 'vnd').toLowerCase();
                if (currency == 'vnd') return (d.totalSpent ?? 0) + deltaVnd;
                final walletToPrimary =
                    amountRatioToPrimaryCurrency(allWallets, currency);
                final deltaInWallet = walletToPrimary > 0
                    ? deltaVnd * (vndToPrimary / walletToPrimary)
                    : deltaVnd;
                return (d.totalSpent ?? 0) + deltaInWallet;
              }

              final positiveWallets = filteredDetails
                  .where((d) => effectiveWalletTotal(d) > 0)
                  .toList();

              final double totalPositive = positiveWallets.fold<double>(
                0,
                (acc, d) => acc + effectiveWalletTotal(d),
              );

              final ProTokens? pro = context.maybePro;
              final List<Pie3DSlice> pieSlices = [
                for (int i = 0; i < positiveWallets.length; i++)
                  Pie3DSlice(
                    id: positiveWallets[i].wallet.walletPk,
                    label: positiveWallets[i].wallet.name,
                    value: effectiveWalletTotal(positiveWallets[i]),
                    color: pro != null
                        ? pro.categoryColor(i)
                        : (positiveWallets[i].wallet.colour != null
                            ? HexColor(positiveWallets[i].wallet.colour!)
                            : _walletFallbackColor(i)),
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
              final bool isVi = isVietnameseLocale(context);
              final Widget cardContent = Tappable(
                    borderRadius: NotionMetrics.radiusCard,
                    color: Colors.transparent,
                    onLongPress: () async {
                      await openNetWorthSettings(context);
                      homePageStateKey.currentState?.refreshState();
                    },
                    onTap: () {
                      final selectedPk = selectedWalletDetail?.wallet.walletPk;
                      if (selectedPk != null &&
                          stockValuation.configs.containsKey(selectedPk)) {
                        pushRoute(
                          context,
                          SecuritiesWalletDetailPage(walletPk: selectedPk),
                        );
                        return;
                      }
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
                      padding: EdgeInsetsDirectional.fromSTEB(
                        pro != null ? 18 : 12,
                        pro != null ? 18 : 16,
                        pro != null ? 16 : 16,
                        pro != null ? 14 : 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: pro != null
                                ? [
                                    // Pro OKX Portfolio Hero: big Net Worth left + compact 3D pie right
                                    Expanded(
                                      flex: 7,
                                      child: StreamBuilder<TotalWithCount?>(
                                        stream: _getTotalStream(
                                          allWallets: allWallets,
                                          useAllWallets: useAllWallets,
                                          walletPks: walletPks,
                                        ),
                                        builder: (context, totalSnap) {
                                          if (totalSnap.hasData &&
                                              totalSnap.data != null) {
                                            _lastKnownNetWorth =
                                                totalSnap.data!.total;
                                            _lastKnownTxCount =
                                                totalSnap.data!.count;
                                          }
                                          final bool waitingFirst =
                                              !totalSnap.hasData &&
                                                  _lastKnownNetWorth == null;
                                          final double netWorthAmount =
                                              (totalSnap.data?.total ??
                                                      _lastKnownNetWorth ??
                                                      0) +
                                                  nonCashDeltaForPrimary;
                                          final int txCount =
                                              totalSnap.data?.count ??
                                                  _lastKnownTxCount ??
                                                  0;
                                          final String? currencyKey = allWallets
                                              .indexedByPk[appStateSettings[
                                                  "selectedWalletPk"]]
                                              ?.currency;
                                          final bool isWalletSelected =
                                              selectedWalletDetail != null;
                                          final double displayAmount =
                                              isWalletSelected
                                                  ? effectiveWalletTotal(
                                                      selectedWalletDetail)
                                                  : netWorthAmount;
                                          final String title = isWalletSelected
                                              ? selectedWalletDetail.wallet.name
                                              : "net-worth".tr();
                                          final double sharePct =
                                              isWalletSelected &&
                                                      totalPositive > 0
                                                  ? (effectiveWalletTotal(
                                                              selectedWalletDetail) /
                                                          totalPositive) *
                                                      100
                                                  : 100;
                                          final Color amountColor =
                                              pro.textPrimary;

                                          return Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                children: [
                                                  if (isWalletSelected)
                                                    Container(
                                                      width: 8,
                                                      height: 8,
                                                      margin:
                                                          const EdgeInsetsDirectional
                                                              .only(end: 6),
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: pieSlices[
                                                                safeSelectedIndex!]
                                                            .color,
                                                      ),
                                                    )
                                                  else ...[
                                                    const HomeWidgetTitleIcon(
                                                      icon: EzLucide.wallet,
                                                      boxSize: 24,
                                                      iconSize: 13,
                                                    ),
                                                    const SizedBox(width: 7),
                                                  ],
                                                  Flexible(
                                                    child: TextFont(
                                                      text: title,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      textColor:
                                                          pro.textSecondary,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Icon(
                                                    Icons.chevron_right_rounded,
                                                    size: 16,
                                                    color: pro.textTertiary,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              if (waitingFirst)
                                                const ProSkeletonShimmer(
                                                  child: ProSkeletonBox(
                                                    width: 170,
                                                    height: 32,
                                                    borderRadius: 8,
                                                  ),
                                                )
                                              else
                                                FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  alignment:
                                                      AlignmentDirectional
                                                          .centerStart,
                                                  child: AnimatedAmountText(
                                                    amount: displayAmount,
                                                    animateOnFirstBuild: false,
                                                    formatter: (val) =>
                                                        convertToMoney(
                                                      allWallets,
                                                      val,
                                                      currencyKey:
                                                          isWalletSelected
                                                              ? selectedWalletDetail
                                                                  .wallet
                                                                  .currency
                                                              : currencyKey,
                                                      finalNumber:
                                                          displayAmount,
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 32,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      letterSpacing: -0.9,
                                                      color: amountColor,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                      fontFamily:
                                                          getResolvedFontFamily(),
                                                      fontFamilyFallback: const [
                                                        'Inter'
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              const SizedBox(height: 8),
                                              if (isWalletSelected)
                                                GestureDetector(
                                                  onTap: () => setState(() =>
                                                      _selectedSliceIndex =
                                                          null),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              999),
                                                      color: pro.brandLimeSoft,
                                                    ),
                                                    child: TextFont(
                                                      text:
                                                          "${sharePct.toStringAsFixed(1)}% • ${isVi ? "Xem tổng" : "Show total"}",
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      textColor:
                                                          pro.brandLimeText,
                                                    ),
                                                  ),
                                                )
                                              else
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 9,
                                                    vertical: 3.5,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                    color: pro.brandLimeSoft,
                                                  ),
                                                  child: TextFont(
                                                    text:
                                                        "$txCount ${"transactions".tr().toLowerCase()}",
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    textColor:
                                                        pro.brandLimeText,
                                                  ),
                                                ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 104,
                                      height: 104,
                                      child: Interactive3DPieChart(
                                        depth: 12,
                                        tilt: 0.60,
                                        slices: pieSlices,
                                        selectedIndex: safeSelectedIndex,
                                        onSelectSlice: (idx) {
                                          setState(
                                              () => _selectedSliceIndex = idx);
                                        },
                                      ),
                                    ),
                                  ]
                                : [
                                    // Classic layout preserved identically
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
                                            setState(() =>
                                                _selectedSliceIndex = idx);
                                          },
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 6,
                                      child: StreamBuilder<TotalWithCount?>(
                                        stream: _getTotalStream(
                                          allWallets: allWallets,
                                          useAllWallets: useAllWallets,
                                          walletPks: walletPks,
                                        ),
                                        builder: (context, totalSnap) {
                                          if (totalSnap.hasData &&
                                              totalSnap.data != null) {
                                            _lastKnownNetWorth =
                                                totalSnap.data!.total;
                                            _lastKnownTxCount =
                                                totalSnap.data!.count;
                                          }
                                          final double netWorthAmount =
                                              (totalSnap.data?.total ??
                                                      _lastKnownNetWorth ??
                                                      0) +
                                                  nonCashDeltaForPrimary;
                                          final int txCount =
                                              totalSnap.data?.count ??
                                                  _lastKnownTxCount ??
                                                  0;
                                          final String? currencyKey = allWallets
                                              .indexedByPk[appStateSettings[
                                                  "selectedWalletPk"]]
                                              ?.currency;
                                          final bool isWalletSelected =
                                              selectedWalletDetail != null;
                                          final double displayAmount =
                                              isWalletSelected
                                                  ? effectiveWalletTotal(
                                                      selectedWalletDetail)
                                                  : netWorthAmount;
                                          final String title = isWalletSelected
                                              ? selectedWalletDetail.wallet.name
                                              : "net-worth".tr();
                                          final double sharePct =
                                              isWalletSelected &&
                                                      totalPositive > 0
                                                  ? (effectiveWalletTotal(
                                                              selectedWalletDetail) /
                                                          totalPositive) *
                                                      100
                                                  : 100;
                                          final Color amountColor = appStateSettings[
                                                      "netTotalsColorful"] ==
                                                  true
                                              ? (displayAmount >= 0
                                                  ? ProTokens.of(context).income
                                                  : ProTokens.of(context).expense)
                                              : ProTokens.of(context).textPrimary;

                                          return Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                children: [
                                                  if (isWalletSelected)
                                                    Container(
                                                      width: 10,
                                                      height: 10,
                                                      margin:
                                                          const EdgeInsetsDirectional
                                                              .only(end: 6),
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: pieSlices[
                                                                safeSelectedIndex!]
                                                            .color,
                                                      ),
                                                    )
                                                  else ...[
                                                    const HomeWidgetTitleIcon(
                                                      icon: EzLucide.wallet,
                                                      boxSize: 24,
                                                      iconSize: 13,
                                                    ),
                                                    const SizedBox(width: 7),
                                                  ],
                                                  Expanded(
                                                    child: TextFont(
                                                      text: title,
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      textColor: ProTokens.of(context).textSecondary,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment: AlignmentDirectional
                                                    .centerStart,
                                                child: TextFont(
                                                  text: convertToMoney(
                                                    allWallets,
                                                    displayAmount,
                                                    currencyKey:
                                                        isWalletSelected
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
                                                  textColor: ProTokens.of(context).textSecondary,
                                                ),
                                                const SizedBox(height: 8),
                                                GestureDetector(
                                                  onTap: () => setState(() =>
                                                      _selectedSliceIndex =
                                                          null),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12),
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .primary
                                                          .withOpacity(0.14),
                                                    ),
                                                    child: TextFont(
                                                      text: isVi
                                                          ? "Xem tổng tài sản"
                                                          : "Show total",
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      textColor:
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
                                                  textColor: ProTokens.of(context).textSecondary,
                                                ),
                                                const SizedBox(height: 4),
                                                TextFont(
                                                  text: isVi
                                                      ? "Chạm biểu đồ để xem ví"
                                                      : "Tap chart to inspect wallet",
                                                  fontSize: 11.5,
                                                  textColor: Theme.of(context)
                                                      .colorScheme
                                                      .primary
                                                      .withOpacity(0.85),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                          ),
                          if (pro != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              height: 0.75,
                              color: pro.borderSubtle,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _HeroQuickAction(
                                  icon: Icons.arrow_upward_rounded,
                                  label: isVi ? 'Chi' : 'Spend',
                                  highlight: true,
                                  pro: pro,
                                  onTap: () => showCategoryFirstPickerAndForm(
                                    context,
                                    isIncome: false,
                                    initialWalletPk:
                                        selectedWalletDetail?.wallet.walletPk,
                                  ),
                                ),
                                _HeroQuickAction(
                                  icon: Icons.arrow_downward_rounded,
                                  label: isVi ? 'Thu' : 'Income',
                                  pro: pro,
                                  onTap: () => showCategoryFirstPickerAndForm(
                                    context,
                                    isIncome: true,
                                    initialWalletPk:
                                        selectedWalletDetail?.wallet.walletPk,
                                  ),
                                ),
                                _HeroQuickAction(
                                  icon: Icons.swap_horiz_rounded,
                                  label: isVi ? 'Chuyển' : 'Transfer',
                                  pro: pro,
                                  onTap: () => openQuickTransferSheet(context),
                                ),
                                _HeroQuickAction(
                                  icon: Icons.document_scanner_rounded,
                                  label: isVi ? 'Quét' : 'Scan',
                                  pro: pro,
                                  onTap: () => runQuickReceiptScan(context),
                                ),
                              ],
                            ),
                          ],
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
                child: DemoTourTarget(
                  id: DemoTourTargetIds.homeNetWorthCard,
                  borderRadius: NotionMetrics.radiusCard,
                  child: pro != null
                      ? ProElevatedSurface(
                          isHero: true,
                          enableFocalGlow: true,
                          borderRadius:
                              BorderRadius.circular(NotionMetrics.radiusCard),
                          child: cardContent,
                        )
                      : Container(
                          constraints: const BoxConstraints(minHeight: 174),
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(NotionMetrics.radiusCard),
                            color: ProTokens.of(context).surface,
                            border: Border.all(
                              color: isLight
                                  ? ProTokens.light.borderSubtle
                                  : Colors.white.withOpacity(0.08),
                              width: 1,
                            ),
                            boxShadow: boxShadowCheck(boxShadowGeneral(context)),
                          ),
                          child: cardContent,
                        ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _HeroQuickAction extends StatelessWidget {
  const _HeroQuickAction({
    required this.icon,
    required this.label,
    required this.pro,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final ProTokens pro;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final Color bg = highlight
        ? pro.brandLime
        : (pro.isDark ? pro.surfaceHigh : pro.bgElevated);
    // E2: Derive icon contrast from resolved fill luminance so Pocket Light's
    // dark accent (#0F0F12) renders a crisp white arrow instead of black-on-black,
    // while OKX electric lime (#C3FF26) keeps high-contrast dark ink.
    final Color fg = highlight
        ? (bg.computeLuminance() > 0.5
            ? const Color(0xFF0A0B0D)
            : const Color(0xFFFFFFFF))
        : pro.textPrimary;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tappable(
            borderRadius: 999,
            color: bg,
            onTap: onTap,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: highlight
                    ? null
                    : Border.all(color: pro.borderSubtle, width: 0.9),
              ),
              child: Icon(icon, size: 20, color: fg),
            ),
          ),
          const SizedBox(height: 6),
          TextFont(
            text: label,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            textColor: pro.textSecondary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class WalletPickerPeriodCycle extends ConsumerStatefulWidget {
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
  ConsumerState<WalletPickerPeriodCycle> createState() =>
      _WalletPickerPeriodCycleState();
}

class _WalletPickerPeriodCycleState
    extends ConsumerState<WalletPickerPeriodCycle> {
  late bool allWalletsSelected =
      appStateSettings[widget.allWalletsSettingKey] == true;

  @override
  Widget build(BuildContext context) {
    // We can hide the all wallets selection if only one wallet
    // If no wallets selected, all of them are by default, so even if user removes one
    // and we didn't have any selected, we are okay!
    bool showAllWalletsSelection = widget.homePageWidgetDisplay != null &&
        widget.allWalletsSettingKey != null &&
        ref.watch(allWalletsOrEmptyProvider).list.length > 1;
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
                    iconData: Icons.account_balance_wallet_rounded,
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

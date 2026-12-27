import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_board_colors.dart';
import 'package:budget/v2_core/stocks/vn_stocks_i18n.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_features/stocks/pages/securities_wallet_detail_page.dart';
import 'package:budget/v2_features/stocks/pages/stock_ticker_detail_page.dart';
import 'package:budget/v2_features/stocks/sheets/add_stock_trade_sheet.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/util/keepAliveClientMixin.dart';

/// Separate Home Card #2: **Danh mục cổ phiếu đang sở hữu**
/// Consolidated across all securities wallets with broker filter chips and
/// mini sparkline per held symbol.
class HomeStockPortfolioCard extends ConsumerStatefulWidget {
  const HomeStockPortfolioCard({super.key});

  @override
  ConsumerState<HomeStockPortfolioCard> createState() =>
      _HomeStockPortfolioCardState();
}

class _HomeStockPortfolioCardState
    extends ConsumerState<HomeStockPortfolioCard> {
  String? _selectedWalletPk; // null => consolidated all securities wallets

  @override
  Widget build(BuildContext context) {
    final valuation = ref.watch(portfolioValuationProvider);
    final allWallets =
        ref.watch(allWalletsStreamForStocksProvider).valueOrNull ?? const [];
    final walletNameByPk = {for (final w in allWallets) w.walletPk: w.name};

    final isVi = isVietnameseLocale(context);
    final brightness = Theme.of(context).brightness;
    final ProTokens? pro = context.maybePro;
    final isDark = brightness == Brightness.dark;
    final textPrimary =
        pro?.textPrimary ?? (isDark ? Colors.white : const Color(0xFF0F172A));
    final textSecondary = pro?.textSecondary ??
        (isDark ? Colors.white70 : const Color(0xFF64748B));
    final accent = pro?.brandLimeText ?? Theme.of(context).colorScheme.primary;

    final configKeys = valuation.configs.keys.toList();
    final effectiveFilter =
        (_selectedWalletPk != null && valuation.byWalletPk.containsKey(_selectedWalletPk))
            ? _selectedWalletPk
            : null;
    final summary = effectiveFilter != null
        ? valuation.byWalletPk[effectiveFilter]!
        : valuation.consolidated;

    final unrealColor =
        VnBoardColors.colorForDelta(summary.unrealizedPnlVnd.toDouble(), brightness);
    final todayColor =
        VnBoardColors.colorForDelta(summary.todayPnlVnd.toDouble(), brightness);

    return KeepAliveClientMixin(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: 13,
          end: 13,
          bottom: NotionMetrics.cardGap,
        ),
        child: Container(
          decoration: pro != null
              ? BoxDecoration(
                  gradient: pro.gradCard,
                  borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
                  border: Border.all(color: pro.borderSubtle),
                  boxShadow: [pro.shadowAmbient, pro.shadowKey],
                )
              : BoxDecoration(
                  color: isDark ? const Color(0xFF1A1D24) : Colors.white,
                  borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withOpacity(0.08)
                        : ProTokens.light.borderSubtle,
                  ),
                ),
          child: Tappable(
            color: Colors.transparent,
            borderRadius: NotionMetrics.radiusCard,
            onTap: valuation.hasSecuritiesWallets
                ? () {
                    pushRoute(
                      context,
                      SecuritiesWalletDetailPage(walletPk: effectiveFilter),
                    );
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
              child: !valuation.hasSecuritiesWallets
                  ? _buildEmptyOnboarding(context, textPrimary, textSecondary, accent)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header row
                        Row(
                          children: [
                            const HomeWidgetTitleIcon(
                              icon: EzLucide.briefcase,
                              boxSize: 26,
                              iconSize: 14,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              stockTr(
                                context,
                                'v2.stocks.portfolio_title',
                                vi: 'Danh mục cổ phiếu',
                                en: 'Stock Portfolio',
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: textSecondary,
                            ),
                          ],
                        ),
                        if (configKeys.length > 1) ...[
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _FilterChip(
                                  label: stockTr(
                                    context,
                                    'v2.stocks.all_wallets',
                                    vi: 'Tất cả',
                                    en: 'All',
                                  ),
                                  selected: effectiveFilter == null,
                                  accent: accent,
                                  onTap: () => setState(() => _selectedWalletPk = null),
                                ),
                                for (final pk in configKeys) ...[
                                  const SizedBox(width: 6),
                                  _FilterChip(
                                    label: walletNameByPk[pk] ??
                                        (isVi ? 'Ví CK' : 'Securities'),
                                    brandId: valuation.configs[pk]?.brokerBrandId,
                                    selected: effectiveFilter == pk,
                                    accent: accent,
                                    onTap: () => setState(() => _selectedWalletPk = pk),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),

                        // Total market value + P&L summary
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      VndAmountMapper.formatVnd(summary.stockMarketValueVnd),
                                      style: TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${isVi ? 'Tiền' : 'Cash'}: ${VndAmountMapper.formatVnd(summary.cashVnd)}'
                                    '${summary.marginDebtVnd > 0 ? ' · Margin: -${VndAmountMapper.formatVnd(summary.marginDebtVnd)}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: textSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${summary.unrealizedPnlVnd >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(summary.unrealizedPnlVnd)}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: unrealColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                Text(
                                  '${summary.unrealizedPnlPct >= 0 ? '+' : ''}${summary.unrealizedPnlPct.toStringAsFixed(2)}% ${isVi ? 'tổng' : 'total'} · ${isVi ? 'Hôm nay' : 'Today'} ${summary.todayPnlVnd >= 0 ? '+' : ''}${_compactVnd(summary.todayPnlVnd, isVi: isVi)}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: todayColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        if (summary.holdings.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stockTr(
                                    context,
                                    'v2.stocks.empty_holdings_msg',
                                    vi: 'Chưa có mã cổ phiếu nào trong danh mục.',
                                    en: 'No stock holdings yet in this portfolio.',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FilledButton.tonalIcon(
                                  onPressed: () => showAddStockTradeSheet(
                                    context,
                                    walletPk: effectiveFilter,
                                    initialSide: StockTradeSide.buy,
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: Text(
                                    stockTr(
                                      context,
                                      'v2.stocks.add_first_stock',
                                      vi: 'Thêm cổ phiếu đầu tiên',
                                      en: 'Add first stock',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          const Divider(height: 10),
                          for (final h in summary.holdings.take(5))
                            _HoldingSparklineRow(
                              holding: h,
                              onTap: () => pushRoute(
                                context,
                                StockTickerDetailPage(
                                  symbol: h.symbol,
                                  walletPk: effectiveFilter,
                                ),
                              ),
                            ),
                          if (summary.holdings.length > 5)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Center(
                                child: Text(
                                  isVi
                                      ? 'Xem tất cả ${summary.holdings.length} mã →'
                                      : 'View all ${summary.holdings.length} tickers →',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyOnboarding(
    BuildContext context,
    Color textPrimary,
    Color textSecondary,
    Color accent,
  ) {
    final pro = context.pro;
    return FeatureSceneMedia(
      scene: OnboardingMediaScene.stocks,
      height: 132,
      borderRadius: BorderRadius.circular(16),
      showBottomScrim: true,
      scrimOpacity: pro.isDark ? 0.90 : 0.92,
      alignment: const Alignment(0, -0.1),
      overlayChild: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const HomeWidgetTitleIcon(
                        icon: EzLucide.briefcase,
                        boxSize: 24,
                        iconSize: 13,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          stockTr(
                            context,
                            'v2.stocks.empty_onboarding_title',
                            vi: 'Theo dõi cổ phiếu VN',
                            en: 'Track VN stocks',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stockTr(
                      context,
                      'v2.stocks.empty_onboarding_desc',
                      vi: 'Tạo ví chứng khoán để tách riêng tiền mặt & cổ phiếu.',
                      en: 'Create a securities wallet to separate cash & stocks.',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: textSecondary,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: pro.pillSelectedBg,
                foregroundColor: pro.pillSelectedFg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                minimumSize: const Size(0, 36),
                shape: const StadiumBorder(),
              ),
              onPressed: () => pushRoute(
                context,
                AddWalletPage(
                  routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                  initialIsSecurities: true,
                ),
              ),
              child: Text(
                stockTr(
                  context,
                  'v2.stocks.create_wallet_cta',
                  vi: 'Tạo ví',
                  en: 'Create wallet',
                ),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _compactVnd(int vnd, {required bool isVi}) {
    final abs = vnd.abs();
    final sign = vnd < 0 ? '-' : '';
    if (abs >= 1000000) {
      return '$sign${(abs / 1000000).toStringAsFixed(1)}${isVi ? 'tr' : 'M'}';
    }
    if (abs >= 1000) return '$sign${(abs / 1000).toStringAsFixed(0)}k';
    return '$sign$abs₫';
  }
}

class _HoldingSparklineRow extends ConsumerWidget {
  final HoldingPosition holding;
  final VoidCallback onTap;

  const _HoldingSparklineRow({required this.holding, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final textPrimary = brightness == Brightness.dark
        ? Colors.white
        : const Color(0xFF0F172A);
    final textSecondary = brightness == Brightness.dark
        ? Colors.white60
        : const Color(0xFF64748B);
    final priceColor = VnBoardColors.colorForPrice(
      price: holding.marketPriceVnd,
      refPrice: holding.refPriceVnd,
      ceilingPrice: holding.ceilingPriceVnd,
      floorPrice: holding.floorPriceVnd,
      brightness: brightness,
    );
    final candlesAsync = ref.watch(
      stockCandlesProvider((
        symbol: holding.symbol,
        isIndex: false,
        range: StockChartRange.m1,
      )),
    );
    final candles = candlesAsync.valueOrNull?.candles ?? const <StockCandle>[];

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.5, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        holding.symbol,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      if (holding.pendingQty > 0) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'T+2.5',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.amber,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${holding.totalQty} ${isVietnameseLocale(context) ? 'cp' : 'sh'}',
                    style: TextStyle(fontSize: 10.5, color: textSecondary),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 68,
              height: 26,
              child: candles.length >= 2
                  ? _MiniSparkline(candles: candles, color: priceColor)
                  : const SizedBox.shrink(),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    VndAmountMapper.formatVnd(holding.marketPriceVnd.round(), suffix: '₫'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: priceColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    '${holding.todayChangePct >= 0 ? '+' : ''}${holding.todayChangePct.toStringAsFixed(2)}%',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: priceColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniSparkline extends StatelessWidget {
  final List<StockCandle> candles;
  final Color color;

  const _MiniSparkline({required this.candles, required this.color});

  @override
  Widget build(BuildContext context) {
    final minY = candles.map((c) => c.close).reduce(math.min);
    final maxY = candles.map((c) => c.close).reduce(math.max);
    final pad = math.max(100.0, (maxY - minY) * 0.1);
    return LineChart(
      LineChartData(
        minY: minY - pad,
        maxY: maxY + pad,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < candles.length; i++)
                FlSpot(i.toDouble(), candles[i].close),
            ],
            isCurved: true,
            color: color,
            barWidth: 1.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: color.withOpacity(0.10),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final String? brandId;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    this.brandId,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? accent.withOpacity(0.16)
              : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accent.withOpacity(0.55)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if ((brandId ?? '').isNotEmpty) ...[
              BrandIconWidget(
                brandId: brandId!,
                size: 14,
                borderRadius: 4,
                padding: 1,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? accent : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

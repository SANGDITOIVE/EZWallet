import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/vn_board_colors.dart';
import 'package:budget/v2_core/stocks/vn_stocks_i18n.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/util/keepAliveClientMixin.dart';

/// Separate Home Card #1: **VN-Index** (with user-toggleable `VN30`, `HNX`, `UPCOM`).
/// Default enabled index: **`VNINDEX` only** (per user preference).
class HomeMarketIndexCard extends ConsumerStatefulWidget {
  const HomeMarketIndexCard({super.key});

  @override
  ConsumerState<HomeMarketIndexCard> createState() => _HomeMarketIndexCardState();
}

class _HomeMarketIndexCardState extends ConsumerState<HomeMarketIndexCard> {
  MarketIndexCode _selectedIndex = MarketIndexCode.vnindex;
  StockChartRange _selectedRange = StockChartRange.d1;

  List<MarketIndexCode> _getEnabledIndices() {
    final raw = appStateSettings['enabledMarketIndices'];
    if (raw is List && raw.isNotEmpty) {
      final list = raw
          .map((e) => MarketIndexCode.fromCacheSymbol(e.toString()))
          .whereType<MarketIndexCode>()
          .toList(growable: false);
      if (list.isNotEmpty) return list;
    }
    return const [MarketIndexCode.vnindex];
  }

  Future<void> _openIndicesConfigSheet() async {
    final current = _getEnabledIndices().map((e) => e.cacheSymbol).toSet();
    await openBottomSheet(
      context,
      StatefulBuilder(
        builder: (ctx, setSheetState) {
          return PopupFramework(
            title: stockTr(
              context,
              'v2.stocks.choose_indices_title',
              vi: 'Chọn chỉ số thị trường',
              en: 'Choose market indices',
            ),
            subtitle: stockTr(
              context,
              'v2.stocks.choose_indices_subtitle',
              vi: 'Mặc định chỉ bật VN-Index; bật thêm chỉ số bạn muốn theo dõi',
              en: 'VN-Index is enabled by default; toggle more indices to track',
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final code in MarketIndexCode.values)
                  SwitchListTile(
                    title: Text(code.displayLabel),
                    subtitle: Text(code.cacheSymbol),
                    value: current.contains(code.cacheSymbol),
                    onChanged: (enabled) async {
                      if (!enabled && current.length <= 1) return;
                      setSheetState(() {
                        if (enabled) {
                          current.add(code.cacheSymbol);
                        } else {
                          current.remove(code.cacheSymbol);
                        }
                      });
                      await updateSettings(
                        'enabledMarketIndices',
                        current.toList(),
                        updateGlobalState: false,
                      );
                      if (mounted) {
                        setState(() {
                          if (!current.contains(_selectedIndex.cacheSymbol)) {
                            _selectedIndex =
                                MarketIndexCode.fromCacheSymbol(current.first) ??
                                    MarketIndexCode.vnindex;
                          }
                        });
                        unawaited(ref
                            .read(stockMarketSyncControllerProvider.notifier)
                            .refreshAll(force: true));
                        ref.invalidate(
                          stockCandlesProvider((
                            symbol: _selectedIndex.cacheSymbol,
                            isIndex: true,
                            range: _selectedRange,
                          )),
                        );
                      }
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatVolume(int vol, {required bool isVi}) {
    if (vol >= 1000000000) {
      return '${(vol / 1000000000).toStringAsFixed(2)}${isVi ? ' tỷ' : 'B'}';
    }
    if (vol >= 1000000) return '${(vol / 1000000).toStringAsFixed(1)}M';
    if (vol >= 1000) return '${(vol / 1000).toStringAsFixed(1)}K';
    return vol.toString();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _getEnabledIndices();
    final activeIndex = enabled.contains(_selectedIndex)
        ? _selectedIndex
        : enabled.first;

    final quotesMap = ref.watch(stockQuotesMapProvider).valueOrNull ?? const {};
    final quote = quotesMap[activeIndex.cacheSymbol];
    final syncState = ref.watch(stockMarketSyncControllerProvider);
    final candlesAsync = ref.watch(
      stockCandlesProvider((
        symbol: activeIndex.cacheSymbol,
        isIndex: true,
        range: _selectedRange,
      )),
    );

    final brightness = Theme.of(context).brightness;
    final ProTokens? pro = context.maybePro;
    final isDark = brightness == Brightness.dark;
    final textPrimary = pro?.textPrimary ??
        (isDark ? Colors.white : const Color(0xFF0F172A));
    final textSecondary = pro?.textSecondary ??
        (isDark ? Colors.white70 : const Color(0xFF64748B));

    final candles = candlesAsync.valueOrNull?.candles ?? const <StockCandle>[];
    final latestPrice = (quote?.price ?? 0) > 0
        ? quote!.price
        : (candles.isNotEmpty ? candles.last.close : 0.0);
    final firstCandleClose =
        candles.isNotEmpty ? candles.first.open : latestPrice;
    final refPrice = _selectedRange == StockChartRange.d1
        ? ((quote?.refPrice ?? 0) > 0 ? quote!.refPrice : firstCandleClose)
        : firstCandleClose;
    final delta = latestPrice > 0 && refPrice > 0 ? latestPrice - refPrice : 0.0;
    final deltaPct = refPrice > 0 ? (delta / refPrice) * 100.0 : 0.0;
    final color = VnBoardColors.colorForDelta(delta, brightness);
    final bool isVi = isVietnameseLocale(context);
    final sessionBadge = VnTradingCalendar.formatSessionBadge(
      quote?.session,
      DateTime.now(),
      isVietnamese: isVi,
    );
    final updatedTime = quote?.fetchedAt ?? candlesAsync.valueOrNull?.fetchedAt;
    final isStale = updatedTime != null &&
        VnTradingCalendar.isQuoteStale(updatedTime, DateTime.now());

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
            onLongPress: _openIndicesConfigSheet,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header row: index title/tabs + session badge + config icon
                  Row(
                    children: [
                      const HomeWidgetTitleIcon(
                        icon: EzLucide.activity,
                        boxSize: 26,
                        iconSize: 14,
                      ),
                      const SizedBox(width: 8),
                      if (enabled.length == 1)
                        Text(
                          activeIndex.displayLabel,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      else
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final code in enabled)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: GestureDetector(
                                      onTap: () => setState(() => _selectedIndex = code),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: code == activeIndex
                                              ? color.withOpacity(0.16)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(
                                            color: code == activeIndex
                                                ? color.withOpacity(0.5)
                                                : textSecondary.withOpacity(0.2),
                                          ),
                                        ),
                                        child: Text(
                                          code.displayLabel,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: code == activeIndex
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: code == activeIndex
                                                ? color
                                                : textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (enabled.length == 1) const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: (VnTradingCalendar.isPollingActive(DateTime.now())
                                  ? VnBoardColors.gain(brightness)
                                  : textSecondary)
                              .withOpacity(0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          sessionBadge,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: VnTradingCalendar.isPollingActive(DateTime.now())
                                ? VnBoardColors.gain(brightness)
                                : textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () {
                          unawaited(ref
                              .read(stockMarketSyncControllerProvider.notifier)
                              .refreshAll(force: true));
                          ref.invalidate(
                            stockCandlesProvider((
                              symbol: activeIndex.cacheSymbol,
                              isIndex: true,
                              range: _selectedRange,
                            )),
                          );
                        },
                        borderRadius: BorderRadius.circular(999),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.refresh_rounded,
                            size: 16,
                            color: textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      InkWell(
                        onTap: _openIndicesConfigSheet,
                        borderRadius: BorderRadius.circular(999),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Value & delta row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        latestPrice > 0 ? latestPrice.toStringAsFixed(2) : '—',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: latestPrice > 0 ? color : textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (latestPrice > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(2)} (${delta >= 0 ? '+' : ''}${deltaPct.toStringAsFixed(2)}%)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: color,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      const Spacer(),
                      if ((quote?.volume ?? 0) > 0)
                        Text(
                          '${isVi ? 'KL' : 'Vol'} ${_formatVolume(quote!.volume, isVi: isVi)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Line/Area Chart
                  SizedBox(
                    height: 92,
                    child: candles.length >= 2
                        ? _buildLineChart(candles, color, refPrice)
                        : Center(
                            child: syncState.isRefreshing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Text(
                                    stockTr(
                                      context,
                                      'v2.stocks.no_chart_data',
                                      vi: 'Chưa có dữ liệu biểu đồ (kiểm tra mạng)',
                                      en: 'No chart data yet (check network)',
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: textSecondary,
                                    ),
                                  ),
                          ),
                  ),
                  const SizedBox(height: 8),

                  // Timeframe pills + updated timestamp
                  Row(
                    children: [
                      for (final range in const [
                        StockChartRange.d1,
                        StockChartRange.w1,
                        StockChartRange.m1,
                        StockChartRange.m3,
                        StockChartRange.y1,
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedRange = range),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: range == _selectedRange
                                    ? color.withOpacity(0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                range.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: range == _selectedRange
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: range == _selectedRange
                                      ? color
                                      : textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (updatedTime != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isStale) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  stockTr(
                                    context,
                                    'v2.stocks.stale_data',
                                    vi: 'Dữ liệu cũ',
                                    en: 'Stale data',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.amber,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Text(
                              DateFormat('HH:mm dd/MM').format(
                                VnTradingCalendar.toIctWallClock(updatedTime),
                              ),
                              style: TextStyle(
                                fontSize: 10,
                                color: textSecondary.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLineChart(
    List<StockCandle> candles,
    Color color,
    double refPrice,
  ) {
    final spots = <FlSpot>[
      for (var i = 0; i < candles.length; i++)
        FlSpot(i.toDouble(), candles[i].close),
    ];
    final minY = candles.map((c) => c.close).reduce(math.min);
    final maxY = candles.map((c) => c.close).reduce(math.max);
    final pad = math.max(1.0, (maxY - minY) * 0.12);

    return RepaintBoundary(
      child: LineChart(
        LineChartData(
          minY: minY - pad,
          maxY: maxY + pad,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          extraLinesData: refPrice > 0 && refPrice >= minY - pad && refPrice <= maxY + pad
              ? ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: refPrice,
                      color: color.withOpacity(0.32),
                      strokeWidth: 0.9,
                      dashArray: [4, 4],
                    ),
                  ],
                )
              : null,
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (touchedSpots) => touchedSpots
                  .map(
                    (s) => LineTooltipItem(
                      s.y.toStringAsFixed(2),
                      const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 2.0,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withOpacity(0.24),
                    color.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

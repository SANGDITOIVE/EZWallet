import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_board_colors.dart';
import 'package:budget/v2_core/stocks/vn_stocks_i18n.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_features/stocks/sheets/add_stock_trade_sheet.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
import 'package:budget/v2_features/stocks/widgets/vn_candlestick_chart.dart';

/// Detail view for a single VN ticker: live quote metrics, Line <-> Candlestick
/// toggle with Volume & MA20 + avg cost line, and user's holding position.
class StockTickerDetailPage extends ConsumerStatefulWidget {
  final String symbol;
  final String? walletPk;

  const StockTickerDetailPage({
    super.key,
    required this.symbol,
    this.walletPk,
  });

  @override
  ConsumerState<StockTickerDetailPage> createState() =>
      _StockTickerDetailPageState();
}

class _StockTickerDetailPageState extends ConsumerState<StockTickerDetailPage> {
  StockChartRange _range = StockChartRange.m3;
  bool _useCandlestick = true;
  bool _showMa20 = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref
          .read(stockMarketSyncControllerProvider.notifier)
          .refreshAll(force: false, extraSymbols: [widget.symbol]));
    });
  }

  String _fmtVol(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(2)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = isVietnameseLocale(context);
    final sym = widget.symbol.toUpperCase();
    final quotes = ref.watch(stockQuotesMapProvider).valueOrNull ?? const {};
    final quote = quotes[sym];
    final valuation = ref.watch(portfolioValuationProvider);
    final allWallets =
        ref.watch(allWalletsStreamForStocksProvider).valueOrNull ?? const [];
    final walletNames = {for (final w in allWallets) w.walletPk: w.name};
    final summary = (widget.walletPk != null &&
            valuation.byWalletPk.containsKey(widget.walletPk))
        ? valuation.byWalletPk[widget.walletPk]!
        : valuation.consolidated;
    HoldingPosition? holding;
    for (final h in summary.holdings) {
      if (h.symbol == sym) {
        holding = h;
        break;
      }
    }
    final perWalletHoldings = <({String name, HoldingPosition pos})>[];
    if (widget.walletPk == null) {
      for (final entry in valuation.byWalletPk.entries) {
        for (final h in entry.value.holdings) {
          if (h.symbol == sym) {
            perWalletHoldings.add(
              (name: walletNames[entry.key] ?? (isVi ? 'Ví CK' : 'Securities'), pos: h),
            );
          }
        }
      }
    }

    final candlesAsync = ref.watch(
      stockCandlesProvider((symbol: sym, isIndex: false, range: _range)),
    );
    final candles = candlesAsync.valueOrNull?.candles ?? const <StockCandle>[];

    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? Colors.white70 : const Color(0xFF64748B);

    final livePrice = quote?.price ?? holding?.marketPriceVnd ?? 0.0;
    final refPrice = quote?.refPrice ?? holding?.refPriceVnd ?? livePrice;
    final ceilPrice = quote?.ceilingPrice ?? 0.0;
    final floorPrice = quote?.floorPrice ?? 0.0;
    final priceColor = VnBoardColors.colorForPrice(
      price: livePrice,
      refPrice: refPrice,
      ceilingPrice: ceilPrice,
      floorPrice: floorPrice,
      brightness: brightness,
    );
    final delta = refPrice > 0 ? livePrice - refPrice : 0.0;
    final pct = refPrice > 0 ? (delta / refPrice) * 100.0 : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          sym,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: isVi ? 'Làm mới' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref
                .read(stockMarketSyncControllerProvider.notifier)
                .refreshAll(force: true, extraSymbols: [sym]),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref
              .read(stockMarketSyncControllerProvider.notifier)
              .refreshAll(force: true, extraSymbols: [sym]);
          ref.invalidate(
            stockCandlesProvider((symbol: sym, isIndex: false, range: _range)),
          );
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            // Live quote banner
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  livePrice > 0
                      ? VndAmountMapper.formatVnd(livePrice.round(), suffix: '₫')
                      : '—',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: livePrice > 0 ? priceColor : textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                if (livePrice > 0 && refPrice > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      '${delta >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(delta.round(), suffix: '')} (${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(2)}%)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: priceColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            if (quote != null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${isVi ? 'Nguồn' : 'Source'}: ${quote.source.toUpperCase()} · ${DateFormat('HH:mm dd/MM').format(VnTradingCalendar.toIctWallClock(quote.fetchedAt))} · ${stockTr(context, 'v2.stocks.reference_disclaimer', vi: 'Dữ liệu tham khảo, có thể trễ vài giây', en: 'Reference data, may be delayed a few seconds')}',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                  if (VnTradingCalendar.isQuoteStale(quote.fetchedAt, DateTime.now()))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        stockTr(context, 'v2.stocks.stale_data', vi: 'Dữ liệu cũ', en: 'Stale data'),
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              // Quick board metrics strip (incl. foreign buy/sell/net flow)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetricPill(isVi ? 'Trần' : 'Ceil', VndAmountMapper.formatVnd(ceilPrice.round(), suffix: ''), VnBoardColors.ceiling(brightness)),
                  _MetricPill(isVi ? 'TC' : 'Ref', VndAmountMapper.formatVnd(refPrice.round(), suffix: ''), VnBoardColors.reference(brightness)),
                  _MetricPill(isVi ? 'Sàn' : 'Floor', VndAmountMapper.formatVnd(floorPrice.round(), suffix: ''), VnBoardColors.floor(brightness)),
                  _MetricPill(isVi ? 'Mở' : 'Open', VndAmountMapper.formatVnd(quote.openPrice.round(), suffix: ''), textPrimary),
                  _MetricPill(isVi ? 'Cao' : 'High', VndAmountMapper.formatVnd(quote.highPrice.round(), suffix: ''), VnBoardColors.gain(brightness)),
                  _MetricPill(isVi ? 'Thấp' : 'Low', VndAmountMapper.formatVnd(quote.lowPrice.round(), suffix: ''), VnBoardColors.loss(brightness)),
                  _MetricPill(isVi ? 'KL' : 'Vol', _fmtVol(quote.volume), textPrimary),
                  if (quote.foreignBuyVolume > 0 || quote.foreignSellVolume > 0) ...[
                    _MetricPill(
                      stockTr(context, 'v2.stocks.foreign_buy', vi: 'NN Mua', en: 'Foreign Buy'),
                      _fmtVol(quote.foreignBuyVolume.round()),
                      VnBoardColors.gain(brightness),
                    ),
                    _MetricPill(
                      stockTr(context, 'v2.stocks.foreign_sell', vi: 'NN Bán', en: 'Foreign Sell'),
                      _fmtVol(quote.foreignSellVolume.round()),
                      VnBoardColors.loss(brightness),
                    ),
                    Builder(
                      builder: (_) {
                        final net =
                            (quote.foreignBuyVolume - quote.foreignSellVolume).round();
                        return _MetricPill(
                          stockTr(context, 'v2.stocks.foreign_net', vi: 'NN Ròng', en: 'Foreign Net'),
                          '${net > 0 ? '+' : ''}${_fmtVol(net)}',
                          VnBoardColors.colorForDelta(net.toDouble(), brightness),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 16),

            // Chart controls: Line <-> Candle toggle + MA20 toggle
            Row(
              children: [
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.show_chart_rounded, size: 16),
                      label: Text(isVi ? 'Đường' : 'Line'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.candlestick_chart_rounded, size: 16),
                      label: Text(isVi ? 'Nến' : 'Candle'),
                    ),
                  ],
                  selected: {_useCandlestick},
                  onSelectionChanged: (s) =>
                      setState(() => _useCandlestick = s.first),
                ),
                const Spacer(),
                if (_useCandlestick)
                  FilterChip(
                    label: const Text('MA20', style: TextStyle(fontSize: 11.5)),
                    selected: _showMa20,
                    onSelected: (v) => setState(() => _showMa20 = v),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Chart area
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1D24) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.black12,
                ),
              ),
              child: Column(
                children: [
                  if (candlesAsync.isLoading && candles.isEmpty)
                    const SizedBox(
                      height: 240,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_useCandlestick)
                    VnCandlestickChart(
                      candles: candles,
                      referencePrice: _range == StockChartRange.d1 ? refPrice : null,
                      avgCostPrice: holding?.avgCostVnd,
                      showMa20: _showMa20,
                      isIndex: false,
                      isIntraday:
                          _range == StockChartRange.d1 || _range == StockChartRange.w1,
                      height: 250,
                    )
                  else
                    _buildAreaChart(candles, priceColor, holding?.avgCostVnd),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final r in StockChartRange.values)
                        GestureDetector(
                          onTap: () => setState(() => _range = r),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: r == _range
                                  ? priceColor.withOpacity(0.18)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              r.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: r == _range ? FontWeight.w800 : FontWeight.w500,
                                color: r == _range ? priceColor : textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Current holding summary card
            if (holding != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1A1D24) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? Colors.white12 : Colors.black12,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          isVi ? 'Vị thế của bạn' : 'Your position',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        if (holding.isOddLot) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isVi ? 'Lô lẻ' : 'Odd lot',
                              style: const TextStyle(fontSize: 10, color: Colors.amber, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    _KvRow(
                      isVi ? 'Số lượng' : 'Quantity',
                      isVi
                          ? '${holding.totalQty} cp (khả dụng ${holding.availableQty} · chờ ${holding.pendingQty})'
                          : '${holding.totalQty} sh (avail ${holding.availableQty} · pend ${holding.pendingQty})',
                    ),
                    _KvRow(isVi ? 'Giá vốn TB' : 'Avg cost', VndAmountMapper.formatVnd(holding.avgCostVnd.round())),
                    _KvRow(isVi ? 'Giá hòa vốn ước tính' : 'Est. breakeven', VndAmountMapper.formatVnd(holding.breakevenPriceVnd.round())),
                    _KvRow(isVi ? 'Giá trị thị trường' : 'Market value', VndAmountMapper.formatVnd(holding.marketValueVnd)),
                    _KvRow(
                      isVi ? 'Lãi / Lỗ tạm tính' : 'Unrealized P&L',
                      '${holding.unrealizedPnlVnd >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(holding.unrealizedPnlVnd)} (${holding.unrealizedPnlPct >= 0 ? '+' : ''}${holding.unrealizedPnlPct.toStringAsFixed(2)}%)',
                      valueColor: VnBoardColors.colorForDelta(
                        holding.unrealizedPnlVnd.toDouble(),
                        brightness,
                      ),
                    ),
                    if (holding.realizedPnlVnd != 0)
                      _KvRow(
                        isVi ? 'Lãi / Lỗ đã chốt' : 'Realized P&L',
                        '${holding.realizedPnlVnd >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(holding.realizedPnlVnd)}',
                        valueColor: VnBoardColors.colorForDelta(
                          holding.realizedPnlVnd.toDouble(),
                          brightness,
                        ),
                      ),
                    if (holding.cashDividendsNetVnd > 0)
                      _KvRow(
                        stockTr(context, 'v2.stocks.net_dividends', vi: 'Cổ tức tiền ròng', en: 'Net cash dividends'),
                        '+${VndAmountMapper.formatVnd(holding.cashDividendsNetVnd)}',
                        valueColor: VnBoardColors.gain(brightness),
                      ),
                    if (perWalletHoldings.length > 1) ...[
                      const Divider(height: 18),
                      Text(
                        stockTr(
                          context,
                          'v2.stocks.by_wallet_breakdown',
                          vi: 'Chi tiết theo từng ví CK',
                          en: 'Breakdown by wallet',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final item in perWalletHoldings)
                        _KvRow(
                          '${item.name} (${item.pos.totalQty} ${isVi ? 'cp' : 'sh'})',
                          '${item.pos.unrealizedPnlVnd >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(item.pos.unrealizedPnlVnd)}',
                          valueColor: VnBoardColors.colorForDelta(
                            item.pos.unrealizedPnlVnd.toDouble(),
                            brightness,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: VnBoardColors.gain(brightness),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () => showAddStockTradeSheet(
                    context,
                    walletPk: widget.walletPk,
                    initialSide: StockTradeSide.buy,
                    initialSymbol: sym,
                  ),
                  child: Text(
                    stockTr(context, 'v2.stocks.buy_more', vi: 'Mua thêm', en: 'Buy more'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: VnBoardColors.loss(brightness),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () => showAddStockTradeSheet(
                    context,
                    walletPk: widget.walletPk,
                    initialSide: StockTradeSide.sell,
                    initialSymbol: sym,
                  ),
                  child: Text(
                    stockTr(context, 'v2.stocks.sell', vi: 'Bán', en: 'Sell'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () => showAddStockTradeSheet(
                    context,
                    walletPk: widget.walletPk,
                    initialSide: StockTradeSide.cashDividend,
                    initialSymbol: sym,
                  ),
                  child: Text(
                    stockTr(context, 'v2.stocks.dividend', vi: 'Cổ tức', en: 'Dividend'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAreaChart(
    List<StockCandle> candles,
    Color color,
    double? avgCost,
  ) {
    if (candles.length < 2) {
      return SizedBox(
        height: 250,
        child: Center(
          child: Text(
            isVietnameseLocale(context)
                ? 'Chưa có đủ dữ liệu biểu đồ'
                : 'Not enough chart data yet',
          ),
        ),
      );
    }
    var minY = candles.map((c) => c.close).reduce(math.min);
    var maxY = candles.map((c) => c.close).reduce(math.max);
    if (avgCost != null && avgCost > 0) {
      minY = math.min(minY, avgCost);
      maxY = math.max(maxY, avgCost);
    }
    final pad = math.max(200.0, (maxY - minY) * 0.1);
    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          minY: minY - pad,
          maxY: maxY + pad,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          extraLinesData: (avgCost != null && avgCost > 0)
              ? ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: avgCost,
                      color: const Color(0xFF38BDF8),
                      strokeWidth: 1.2,
                      dashArray: [4, 4],
                    ),
                  ],
                )
              : null,
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < candles.length; i++)
                  FlSpot(i.toDouble(), candles[i].close),
              ],
              isCurved: true,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 2.1,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [color.withOpacity(0.24), color.withOpacity(0.0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricPill(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white70 : Colors.black54),
          children: [
            TextSpan(text: '$label '),
            TextSpan(
              text: value,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KvRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _KvRow(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: isDark ? Colors.white70 : const Color(0xFF64748B),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: valueColor ?? (isDark ? Colors.white : const Color(0xFF0F172A)),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

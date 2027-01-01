import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/v2_core/ai/ai_receipt_scanner.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_board_colors.dart';
import 'package:budget/v2_core/stocks/vn_stocks_i18n.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_features/charts/charts_providers.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:budget/v2_features/stocks/pages/stock_ticker_detail_page.dart';
import 'package:budget/v2_features/stocks/sheets/add_stock_trade_sheet.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';

/// Full management page for a single securities wallet (`walletPk != null`)
/// or consolidated view across all securities wallets (`walletPk == null`).
class SecuritiesWalletDetailPage extends ConsumerStatefulWidget {
  final String? walletPk;

  const SecuritiesWalletDetailPage({super.key, this.walletPk});

  @override
  ConsumerState<SecuritiesWalletDetailPage> createState() =>
      _SecuritiesWalletDetailPageState();
}

class _SecuritiesWalletDetailPageState
    extends ConsumerState<SecuritiesWalletDetailPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl = TabController(length: 3, vsync: this);
  final Map<String, GlobalKey> _tradeRowKeys = <String, GlobalKey>{};

  GlobalKey _keyForTrade(String id) =>
      _tradeRowKeys.putIfAbsent(id, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    if (DemoModeManager.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        DemoTourController.instance
            .notifyEvent(DemoTourEvents.stocksDetailOpened);
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await ref
        .read(stockMarketSyncControllerProvider.notifier)
        .refreshAll(force: true);
  }

  Future<void> _openScannerForOrder() async {
    final outcome = await OcrScannerPage.open(
      context,
      returnParsedOnly: true,
      initialHint: ReceiptScanHint.stockTradeOrder,
    );
    if (!mounted || outcome == null) return;
    final order = outcome.scanResult.stockOrder;
    await showAddStockTradeSheet(
      context,
      walletPk: widget.walletPk,
      prefillOrder: order,
    );
  }

  @override
  Widget build(BuildContext context) {
    final valuation = ref.watch(portfolioValuationProvider);
    final allWallets =
        ref.watch(allWalletsStreamForStocksProvider).valueOrNull ?? const [];
    final allTrades = ref.watch(allStockTradesProvider).valueOrNull ?? const [];
    final hiddenTradeIds = ref.watch(hiddenStockTradeIdsProvider);
    final syncState = ref.watch(stockMarketSyncControllerProvider);

    TransactionWallet? wallet;
    if (widget.walletPk != null) {
      for (final w in allWallets) {
        if (w.walletPk == widget.walletPk) {
          wallet = w;
          break;
        }
      }
    }

    final config = widget.walletPk != null
        ? valuation.configs[widget.walletPk]
        : null;
    final summary = (widget.walletPk != null &&
            valuation.byWalletPk.containsKey(widget.walletPk))
        ? valuation.byWalletPk[widget.walletPk]!
        : valuation.consolidated;

    final filteredTrades = allTrades.where((t) {
      if (t.deleted) return false;
      if (hiddenTradeIds.contains(t.id)) return false;
      if (widget.walletPk != null) return t.walletFk == widget.walletPk;
      return valuation.configs.containsKey(t.walletFk);
    }).toList(growable: false);

    final isVi = isVietnameseLocale(context);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? Colors.white70 : const Color(0xFF64748B);

    final totalReturn = summary.totalReturnVnd;
    final returnColor = VnBoardColors.colorForDelta(totalReturn.toDouble(), brightness);
    final hasStaleQuote = summary.holdings.any(
      (h) => VnTradingCalendar.isQuoteStale(h.quoteFetchedAt, DateTime.now()),
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if ((config?.brokerBrandId ?? '').isNotEmpty) ...[
              BrandIconWidget(
                brandId: config!.brokerBrandId!,
                size: 24,
                borderRadius: 6,
                padding: 2,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                wallet?.name ?? (isVi ? 'Danh mục chứng khoán' : 'Stock Portfolio'),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<AiCopilotRuntimeState>(
            valueListenable: AiCopilotRuntime.instance.state,
            builder: (context, copilot, _) {
              if (!copilot.isTabVisible) return const SizedBox.shrink();
              return IconButton(
                tooltip: isVi ? 'Phân tích danh mục AI' : 'AI Portfolio review',
                icon: const Icon(Icons.auto_awesome_outlined),
                onPressed: () => pushRoute(
                  context,
                  const AiCopilotHubPage(
                    showBackButton: true,
                    initialTab: 1,
                    initialAgentId: 'portfolio_goals_analyst',
                    initialPrompt: 'Phân tích danh mục cổ phiếu hiện tại',
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: isVi ? 'Quét lệnh đã khớp' : 'Scan order receipt',
            icon: const Icon(Icons.document_scanner_rounded),
            onPressed: _openScannerForOrder,
          ),
          if (wallet != null)
            IconButton(
              tooltip: isVi ? 'Cấu hình ví CK' : 'Securities wallet settings',
              icon: const Icon(Icons.settings_rounded),
              onPressed: () => pushRoute(
                context,
                AddWalletPage(
                  wallet: wallet,
                  routesToPopAfterDelete: RoutesToPopAfterDelete.All,
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddStockTradeSheet(
          context,
          walletPk: widget.walletPk,
        ),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          stockTr(
            context,
            'v2.stocks.add_trade',
            vi: 'Thêm lệnh',
            en: 'Add order',
          ),
        ),
      ),
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero Net Asset Value card
                  DemoTourTarget(
                    id: DemoTourTargetIds.stocksPortfolioHeader,
                    borderRadius: 20,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1A1D24) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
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
                              stockTr(
                                context,
                                'v2.stocks.net_worth_total',
                                vi: 'Tổng tài sản ròng',
                                en: 'Net asset value',
                              ),
                              style: TextStyle(fontSize: 12.5, color: textSecondary),
                            ),
                            if (hasStaleQuote) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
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
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.amber,
                                  ),
                                ),
                              ),
                            ],
                            const Spacer(),
                            if (syncState.isRefreshing)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else if (syncState.lastSuccessAt != null)
                              Text(
                                '${isVi ? 'Cập nhật' : 'Updated'} ${DateFormat('HH:mm').format(VnTradingCalendar.toIctWallClock(syncState.lastSuccessAt!))}',
                                style: TextStyle(fontSize: 10.5, color: textSecondary),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            VndAmountMapper.formatVnd(summary.netValueVnd),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isVi
                              ? 'Tổng lợi nhuận: ${totalReturn >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(totalReturn)} (${summary.unrealizedPnlPct >= 0 ? '+' : ''}${summary.unrealizedPnlPct.toStringAsFixed(2)}% tạm tính)'
                              : 'Total return: ${totalReturn >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(totalReturn)} (${summary.unrealizedPnlPct >= 0 ? '+' : ''}${summary.unrealizedPnlPct.toStringAsFixed(2)}% unrealized)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: returnColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Visual 3-part allocation bar: Cash | Stocks | Margin Debt
                        _AllocationBar(
                          cashVnd: summary.cashVnd,
                          stocksVnd: summary.stockMarketValueVnd,
                          marginDebtVnd: summary.marginDebtVnd,
                          brightness: brightness,
                        ),
                        const SizedBox(height: 10),
                        // 3-part breakdown: Cash | Stocks | Margin Debt
                        Row(
                          children: [
                            Expanded(
                              child: _BreakdownBox(
                                stockTr(
                                  context,
                                  'v2.stocks.cash_available',
                                  vi: 'Tiền khả dụng',
                                  en: 'Available cash',
                                ),
                                VndAmountMapper.formatVnd(summary.cashVnd),
                                Colors.blue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _BreakdownBox(
                                stockTr(
                                  context,
                                  'v2.stocks.stocks_value',
                                  vi: 'Cổ phiếu',
                                  en: 'Stocks',
                                ),
                                VndAmountMapper.formatVnd(summary.stockMarketValueVnd),
                                VnBoardColors.gain(brightness),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _BreakdownBox(
                                stockTr(
                                  context,
                                  'v2.stocks.margin_debt',
                                  vi: 'Dư nợ Margin',
                                  en: 'Margin debt',
                                ),
                                summary.marginDebtVnd > 0
                                    ? '-${VndAmountMapper.formatVnd(summary.marginDebtVnd)}'
                                    : '0 ₫',
                                VnBoardColors.loss(brightness),
                              ),
                            ),
                          ],
                        ),
                        if (summary.marginDebtVnd > 0 &&
                            summary.estimatedDailyMarginInterestVnd > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            isVi
                                ? '${stockTr(context, 'v2.stocks.margin_est_daily', vi: 'Ước tính lãi Margin', en: 'Est. margin interest')}: ~${VndAmountMapper.formatVnd(summary.estimatedDailyMarginInterestVnd)}/ngày (ghi nhận thực tế bằng lệnh "Lãi Margin").'
                                : '${stockTr(context, 'v2.stocks.margin_est_daily', vi: 'Ước tính lãi Margin', en: 'Est. margin interest')}: ~${VndAmountMapper.formatVnd(summary.estimatedDailyMarginInterestVnd)}/day (record actual via "Margin interest").',
                            style: TextStyle(fontSize: 10.5, color: textSecondary),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Tooltip(
                              message: stockTr(
                                context,
                                'v2.stocks.refresh_prices',
                                vi: 'Cập nhật giá',
                                en: 'Refresh prices',
                              ),
                              child: OutlinedButton(
                                onPressed: _refresh,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(44, 42),
                                  maximumSize: const Size(44, 42),
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: syncState.isRefreshing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 18),
                              ),
                            ),
                            if (wallet != null) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => openBottomSheet(
                                    context,
                                    fullSnap: true,
                                    TransferBalancePopup(
                                      wallet: wallet,
                                      allowEditWallet: false,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 42),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.compare_arrows_rounded,
                                    size: 16,
                                  ),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      stockTr(
                                        context,
                                        'v2.stocks.transfer_cash',
                                        vi: 'Nạp / Rút',
                                        en: 'Transfer',
                                      ),
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => pushRoute(
                                    context,
                                    WalletDetailsPage(wallet: wallet),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 42),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.account_balance_wallet_rounded,
                                    size: 16,
                                  ),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      stockTr(
                                        context,
                                        'v2.stocks.cash_ledger',
                                        vi: 'Sổ tiền mặt',
                                        en: 'Cash ledger',
                                      ),
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  ),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _TabHeaderDelegate(
              TabBar(
                controller: _tabCtrl,
                tabs: [
                  Tab(
                    text:
                        '${stockTr(context, 'v2.stocks.tab_holdings', vi: 'Nắm giữ', en: 'Holdings')} (${summary.holdings.length})',
                  ),
                  Tab(
                    text:
                        '${stockTr(context, 'v2.stocks.tab_trades', vi: 'Sổ lệnh', en: 'Orders')} (${filteredTrades.length})',
                  ),
                  Tab(
                    text: stockTr(
                      context,
                      'v2.stocks.tab_charts',
                      vi: 'Biểu đồ',
                      en: 'Charts',
                    ),
                  ),
                ],
              ),
              isDark ? const Color(0xFF0E1015) : const Color(0xFFF8FAFC),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabCtrl,
          children: [
            _buildHoldingsTab(summary, brightness),
            _buildTradesTab(filteredTrades, brightness),
            _buildChartsTab(summary, brightness),
          ],
        ),
      ),
    );
  }

  Widget _buildHoldingsTab(WalletPortfolioSummary summary, Brightness brightness) {
    final isVi = isVietnameseLocale(context);
    final isDark = brightness == Brightness.dark;
    if (summary.holdings.isEmpty) {
      final pro = context.pro;
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 96),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FeatureSceneMedia(
                  scene: OnboardingMediaScene.stocks,
                  height: 176,
                  borderRadius: BorderRadius.circular(20),
                  showBottomScrim: true,
                  alignment: const Alignment(0, -0.1),
                  borderColor: pro.borderSubtle,
                ),
                const SizedBox(height: 16),
                Text(
                  isVi
                      ? 'Chưa có mã cổ phiếu đang nắm giữ.\nBấm "Thêm lệnh" hoặc quét ảnh để nhập lệnh khớp.'
                      : 'No holdings yet.\nTap "Add order" or scan a screenshot to record a trade.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: isDark ? Colors.white70 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: pro.pillSelectedBg,
                        foregroundColor: pro.pillSelectedFg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => showAddStockTradeSheet(
                        context,
                        walletPk: widget.walletPk,
                      ),
                      child: Text(
                        isVi ? 'Thêm lệnh' : 'Add order',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: pro.textPrimary,
                        side: BorderSide(color: pro.borderSubtle),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _openScannerForOrder,
                      child: Text(
                        isVi ? 'Quét ảnh lệnh' : 'Scan order',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: summary.holdings.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, idx) {
          final h = summary.holdings[idx];
          final priceColor = VnBoardColors.colorForPrice(
            price: h.marketPriceVnd,
            refPrice: h.refPriceVnd,
            ceilingPrice: h.ceilingPriceVnd,
            floorPrice: h.floorPriceVnd,
            brightness: brightness,
          );
          final pnlColor =
              VnBoardColors.colorForDelta(h.unrealizedPnlVnd.toDouble(), brightness);
          final weightPct = summary.stockMarketValueVnd > 0
              ? (h.marketValueVnd / summary.stockMarketValueVnd) * 100
              : 0.0;

          return DemoTourTarget(
            id: DemoTourTargetIds.stocksFirstHolding,
            enabled: idx == 0,
            borderRadius: 16,
            child: InkWell(
              onTap: () {
                if (DemoModeManager.isActive) {
                  DemoTourController.instance
                      .notifyEvent(DemoTourEvents.stockTickerOpened);
                }
                pushRoute(
                  context,
                  StockTickerDetailPage(
                      symbol: h.symbol, walletPk: widget.walletPk),
                );
              },
              borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1D24) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        h.symbol,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${weightPct.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                      if (h.pendingQty > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isVi
                                ? 'Chờ T+2.5: ${h.pendingQty}'
                                : 'T+2.5 pend: ${h.pendingQty}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.amber,
                            ),
                          ),
                        ),
                      ],
                      if (h.isOddLot) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.purple.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isVi ? 'Lô lẻ' : 'Odd lot',
                            style: const TextStyle(fontSize: 10, color: Colors.purpleAccent, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        VndAmountMapper.formatVnd(h.marketPriceVnd.round(), suffix: '₫'),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: priceColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        isVi
                            ? 'SL: ${h.totalQty} · TB: ${VndAmountMapper.formatVnd(h.avgCostVnd.round(), suffix: '')} · HV: ${VndAmountMapper.formatVnd(h.breakevenPriceVnd.round(), suffix: '')}'
                            : 'Qty: ${h.totalQty} · Avg: ${VndAmountMapper.formatVnd(h.avgCostVnd.round(), suffix: '')} · BE: ${VndAmountMapper.formatVnd(h.breakevenPriceVnd.round(), suffix: '')}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${h.todayChangePct >= 0 ? '+' : ''}${h.todayChangePct.toStringAsFixed(2)}%',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: priceColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${isVi ? 'GT' : 'Val'}: ${VndAmountMapper.formatVnd(h.marketValueVnd)}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${h.unrealizedPnlVnd >= 0 ? '+' : ''}${VndAmountMapper.formatVnd(h.unrealizedPnlVnd)} (${h.unrealizedPnlPct >= 0 ? '+' : ''}${h.unrealizedPnlPct.toStringAsFixed(2)}%)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: pnlColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _QuickActionPill(
                        label: stockTr(context, 'v2.stocks.buy', vi: 'Mua', en: 'Buy'),
                        color: VnBoardColors.gain(brightness),
                        onTap: () => showAddStockTradeSheet(
                          context,
                          walletPk: widget.walletPk,
                          initialSide: StockTradeSide.buy,
                          initialSymbol: h.symbol,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionPill(
                        label: stockTr(context, 'v2.stocks.sell', vi: 'Bán', en: 'Sell'),
                        color: VnBoardColors.loss(brightness),
                        onTap: () => showAddStockTradeSheet(
                          context,
                          walletPk: widget.walletPk,
                          initialSide: StockTradeSide.sell,
                          initialSymbol: h.symbol,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          );
        },
      ),
    );
  }

  Widget _buildTradesTab(List<StockTradeEntry> trades, Brightness brightness) {
    final isVi = isVietnameseLocale(context);
    final isDark = brightness == Brightness.dark;
    if (trades.isEmpty) {
      return Center(
        child: Text(
          isVi ? 'Chưa có lịch sử lệnh nào.' : 'No order history yet.',
          style: TextStyle(color: isDark ? Colors.white60 : Colors.black54),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: trades.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final t = trades[idx];
        final side = StockTradeSide.fromWire(t.side);
        final sideColor = side == StockTradeSide.buy
            ? VnBoardColors.gain(brightness)
            : (side == StockTradeSide.sell
                ? VnBoardColors.loss(brightness)
                : (side == StockTradeSide.cashDividend
                    ? Colors.teal
                    : Colors.orange));
        final amountDisplay = (side == StockTradeSide.buy || side == StockTradeSide.sell)
            ? VndAmountMapper.formatVnd(t.quantity * t.priceVnd)
            : (t.grossAmountVnd > 0
                ? VndAmountMapper.formatVnd(t.grossAmountVnd)
                : '${t.quantity} ${isVi ? 'cp' : 'sh'}');

        final rowKey = _keyForTrade(t.id);

        return RepaintBoundary(
          key: rowKey,
          child: Dismissible(
            key: ValueKey(t.id),
          direction: DismissDirection.endToStart,
          confirmDismiss: (_) async {
            await triggerVapourDissolve(context, rowKey);
            return true;
          },
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 18),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.85),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
          ),
          onDismissed: (_) async {
            _tradeRowKeys.remove(t.id);
            final db = ref.read(v2DatabaseProvider);
            if (db != null) await db.deleteStockTradeCascade(t.id);
          },
            child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
            ),
            tileColor: isDark ? const Color(0xFF1A1D24) : Colors.white,
            onTap: () => showAddStockTradeSheet(
              context,
              walletPk: t.walletFk,
              editingTrade: t,
            ),
            onLongPress: () async {
              HapticFeedback.mediumImpact();
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogCtx) => AlertDialog(
                  title: Text(
                    stockTr(
                      dialogCtx,
                      'v2.stocks.hide_trade_title',
                      vi: 'Ẩn khỏi sổ lệnh & lãi/lỗ?',
                      en: 'Hide from orders & P&L?',
                    ),
                  ),
                  content: Text(
                    stockTr(
                      dialogCtx,
                      'v2.stocks.hide_trade_desc',
                      vi: 'Lệnh "${t.symbol == kStockMarginSymbol ? side.labelVi : t.symbol}" sẽ biến mất khỏi Sổ lệnh và không tính vào lãi/lỗ ở tab Tổng quan.\n\nSố dư tiền mặt và số lượng cổ phiếu đã thay đổi từ mua/bán vẫn giữ nguyên.',
                      en: 'Order "${t.symbol == kStockMarginSymbol ? side.labelEn : t.symbol}" will disappear from Orders and be excluded from Overview P&L.\n\nCash balance and share holdings from buy/sell remain unchanged.',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                      child: Text(
                        stockTr(dialogCtx, 'v2.common.cancel',
                            vi: 'Hủy', en: 'Cancel'),
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                      child: Text(
                        stockTr(dialogCtx, 'v2.stocks.hide_trade_confirm',
                            vi: 'Ẩn lệnh', en: 'Hide order'),
                      ),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                if (context.mounted) {
                  await triggerVapourDissolve(context, rowKey);
                }
                _tradeRowKeys.remove(t.id);
                await hideStockTradeFromLedger(ref, t.id);
              }
            },
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: sideColor.withOpacity(0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isVi ? side.labelVi : side.labelEn,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: sideColor,
                ),
              ),
            ),
            title: Text(
              t.symbol == kStockMarginSymbol
                  ? (isVi ? side.labelVi : side.labelEn)
                  : '${t.symbol} · ${t.quantity > 0 ? '${t.quantity} ${isVi ? 'cp' : 'sh'}' : amountDisplay}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            subtitle: Text(
              '${DateFormat('dd/MM/yyyy HH:mm').format(t.executedAt)}'
              '${t.priceVnd > 0 ? ' · @ ${VndAmountMapper.formatVnd(t.priceVnd, suffix: '₫')}' : ''}'
              '${!t.syncCash && !side.isMarginEvent && side != StockTradeSide.stockDividend ? (isVi ? ' · Không trừ tiền' : ' · Cash unchanged') : ''}',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
            trailing: Text(
              amountDisplay,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: sideColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  Widget _buildChartsTab(WalletPortfolioSummary summary, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final allSnapshots =
        ref.watch(portfolioSnapshotsStreamProvider).valueOrNull ?? const [];
    final dailyTotals = <String, int>{};
    for (final snap in allSnapshots) {
      if (widget.walletPk != null && snap.walletPk != widget.walletPk) continue;
      final net = snap.cashVnd + snap.stockMarketValueVnd - snap.marginDebtVnd;
      dailyTotals[snap.dateIso] = (dailyTotals[snap.dateIso] ?? 0) + net;
    }
    final sortedDays = dailyTotals.keys.toList()..sort();
    const palette = [
      Color(0xFF22C55E),
      Color(0xFF3B82F6),
      Color(0xFFF59E0B),
      Color(0xFFA855F7),
      Color(0xFF06B6D4),
      Color(0xFFEF4444),
      Color(0xFFEC4899),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1D24) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stockTr(
                  context,
                  'v2.stocks.growth_chart_title',
                  vi: 'Tăng trưởng tài sản ví',
                  en: 'Portfolio value trend',
                ),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (sortedDays.length < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    stockTr(
                      context,
                      'v2.stocks.growth_chart_empty',
                      vi: 'Cần ít nhất 2 ngày dữ liệu snapshot để vẽ đường tăng trưởng.',
                      en: 'At least 2 days of snapshots are needed to draw the growth curve.',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 160,
                  child: _buildPortfolioGrowthChart(
                    sortedDays,
                    dailyTotals,
                    brightness,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (summary.holdings.isNotEmpty) ...[
          Builder(
            builder: (context) {
              final pro = context.maybePro;
              final scheme = Theme.of(context).colorScheme;
              final cardBg = pro?.surface ?? scheme.surface;
              final borderCol = pro?.borderSubtle ??
                  (isDark ? Colors.white12 : Colors.black12);
              final labelCol = pro?.textPrimary ?? scheme.onSurface;
              final chartPalette = (pro != null && pro.categoryPalette.isNotEmpty)
                  ? pro.categoryPalette
                  : palette;
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stockTr(
                        context,
                        'v2.stocks.allocation_title',
                        vi: 'Phân bổ tỷ trọng cổ phiếu',
                        en: 'Stock allocation',
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: labelCol,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 200,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 42,
                          sections: [
                            for (var i = 0; i < summary.holdings.length; i++)
                              PieChartSectionData(
                                color: chartPalette[i % chartPalette.length],
                                value: summary.holdings[i].marketValueVnd
                                    .toDouble(),
                                title: summary.holdings[i].symbol,
                                radius: 56,
                                borderSide: BorderSide(
                                  color: cardBg,
                                  width: 1.5,
                                ),
                                titleStyle: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: ThemeData.estimateBrightnessForColor(
                                            chartPalette[
                                                i % chartPalette.length],
                                          ) ==
                                          Brightness.dark
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
        Builder(
          builder: (context) {
            final pro = context.maybePro;
            final scheme = Theme.of(context).colorScheme;
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: pro?.surface ?? scheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: pro?.borderSubtle ??
                      (isDark ? Colors.white12 : Colors.black12),
                ),
              ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stockTr(
                  context,
                  'v2.stocks.profit_summary_title',
                  vi: 'Tổng kết lợi nhuận',
                  en: 'Return summary',
                ),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _SummaryLine(
                stockTr(context, 'v2.stocks.unrealized_pnl', vi: 'Lãi/lỗ tạm tính', en: 'Unrealized P&L'),
                summary.unrealizedPnlVnd,
                brightness,
              ),
              _SummaryLine(
                stockTr(context, 'v2.stocks.realized_pnl', vi: 'Lãi/lỗ đã chốt', en: 'Realized P&L'),
                summary.realizedPnlVnd,
                brightness,
              ),
              _SummaryLine(
                stockTr(context, 'v2.stocks.net_dividends', vi: 'Cổ tức tiền ròng', en: 'Net cash dividends'),
                summary.dividendsNetVnd,
                brightness,
              ),
              _SummaryLine(
                stockTr(context, 'v2.stocks.margin_interest_paid', vi: 'Lãi Margin đã trả', en: 'Margin interest paid'),
                -summary.marginInterestPaidVnd,
                brightness,
              ),
            ],
          ),
        );
          },
        ),
      ],
    );
  }

  Widget _buildPortfolioGrowthChart(
    List<String> sortedDays,
    Map<String, int> dailyTotals,
    Brightness brightness,
  ) {
    final values = sortedDays.map((d) => (dailyTotals[d] ?? 0).toDouble()).toList();
    final minY = values.reduce(math.min);
    final maxY = values.reduce(math.max);
    final pad = math.max(100000.0, (maxY - minY) * 0.14);
    final color = values.last >= values.first
        ? VnBoardColors.gain(brightness)
        : VnBoardColors.loss(brightness);
    return LineChart(
      LineChartData(
        minY: minY - pad,
        maxY: maxY + pad,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) => spots.map((s) {
              final idx = s.x.round().clamp(0, sortedDays.length - 1);
              return LineTooltipItem(
                '${sortedDays[idx]}\n${VndAmountMapper.formatVnd(s.y.round())}',
                const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < values.length; i++)
                FlSpot(i.toDouble(), values[i]),
            ],
            isCurved: true,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 2.2,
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
    );
  }
}

class _BreakdownBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BreakdownBox(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final int amount;
  final Brightness brightness;

  const _SummaryLine(this.label, this.amount, this.brightness);

  @override
  Widget build(BuildContext context) {
    final color = amount == 0
        ? (brightness == Brightness.dark ? Colors.white70 : Colors.black54)
        : VnBoardColors.colorForDelta(amount.toDouble(), brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          Text(
            '${amount > 0 ? '+' : ''}${VndAmountMapper.formatVnd(amount)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AllocationBar extends StatelessWidget {
  final int cashVnd;
  final int stocksVnd;
  final int marginDebtVnd;
  final Brightness brightness;

  const _AllocationBar({
    required this.cashVnd,
    required this.stocksVnd,
    required this.marginDebtVnd,
    required this.brightness,
  });

  @override
  Widget build(BuildContext context) {
    final c = math.max(0, cashVnd);
    final s = math.max(0, stocksVnd);
    final m = math.max(0, marginDebtVnd);
    final total = c + s + m;
    if (total <= 0) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 8,
        child: Row(
          children: [
            if (c > 0)
              Expanded(
                flex: math.max(1, (c * 1000 / total).round()),
                child: Container(color: Colors.blue),
              ),
            if (s > 0)
              Expanded(
                flex: math.max(1, (s * 1000 / total).round()),
                child: Container(color: VnBoardColors.gain(brightness)),
              ),
            if (m > 0)
              Expanded(
                flex: math.max(1, (m * 1000 / total).round()),
                child: Container(color: VnBoardColors.loss(brightness)),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color bgColor;

  const _TabHeaderDelegate(this.tabBar, this.bgColor);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: bgColor, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) =>
      oldDelegate.bgColor != bgColor || oldDelegate.tabBar != tabBar;
}

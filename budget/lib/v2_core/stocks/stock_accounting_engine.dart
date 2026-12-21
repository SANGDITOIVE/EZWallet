import 'vn_trading_calendar.dart';

/// Reserved symbol sentinel stored in `stock_trades.symbol` for margin events.
const String kStockMarginSymbol = '__MARGIN__';

/// Reserved `Transactions.budgetFksExclude` markers so stock principal buys,
/// sells, and margin borrow/repay never pollute Income/Expense or Budgets.
const String kStockTradeCashExcludeTag = 'stock_trade_cash';
const String kTransferExcludedTag = 'transfer_excluded';

/// Normalizes common typo/alias tickers (especially ETFs) to official HOSE/HNX/UPCOM codes.
String normalizeVnTickerAlias(String raw) {
  final upper = raw.trim().toUpperCase();
  const aliases = <String, String>{
    'EF1VFVN30': 'E1VFVN30',
    'EF1VFVN': 'E1VFVN30',
    'VFVN30': 'E1VFVN30',
    'VN30ETF': 'E1VFVN30',
  };
  return aliases[upper] ?? upper;
}

/// Supported `stock_trades.side` values.
enum StockTradeSide {
  buy('buy'),
  sell('sell'),
  cashDividend('cash_dividend'),
  stockDividend('stock_dividend'),
  marginBorrow('margin_borrow'),
  marginRepay('margin_repay'),
  marginInterest('margin_interest'),
  adjust('adjust');

  final String wireValue;
  const StockTradeSide(this.wireValue);

  bool get isMarginEvent =>
      this == StockTradeSide.marginBorrow ||
      this == StockTradeSide.marginRepay ||
      this == StockTradeSide.marginInterest;

  String get labelVi {
    switch (this) {
      case StockTradeSide.buy:
        return 'Mua';
      case StockTradeSide.sell:
        return 'Bán';
      case StockTradeSide.cashDividend:
        return 'Cổ tức tiền';
      case StockTradeSide.stockDividend:
        return 'Cổ tức CP';
      case StockTradeSide.marginBorrow:
        return 'Vay Margin';
      case StockTradeSide.marginRepay:
        return 'Trả Margin';
      case StockTradeSide.marginInterest:
        return 'Lãi Margin';
      case StockTradeSide.adjust:
        return 'Điều chỉnh';
    }
  }

  String get labelEn {
    switch (this) {
      case StockTradeSide.buy:
        return 'Buy';
      case StockTradeSide.sell:
        return 'Sell';
      case StockTradeSide.cashDividend:
        return 'Cash dividend';
      case StockTradeSide.stockDividend:
        return 'Stock dividend';
      case StockTradeSide.marginBorrow:
        return 'Margin borrow';
      case StockTradeSide.marginRepay:
        return 'Margin repay';
      case StockTradeSide.marginInterest:
        return 'Margin interest';
      case StockTradeSide.adjust:
        return 'Adjust';
    }
  }

  static StockTradeSide fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue == normalized) return v;
    }
    return StockTradeSide.buy;
  }
}

/// Pure-Dart config snapshot mirrored from `WalletStockConfigs`.
class StockWalletConfigModel {
  final String walletPk;
  final String? brokerBrandId;
  final double buyFeeRatePct;
  final double sellFeeRatePct;
  final double sellTaxRatePct;
  final double dividendTaxRatePct;
  final double marginInterestRatePct;
  final bool excludeTradesFromSpending;
  final bool countDividendAsIncome;

  const StockWalletConfigModel({
    required this.walletPk,
    this.brokerBrandId,
    this.buyFeeRatePct = 0.15,
    this.sellFeeRatePct = 0.15,
    this.sellTaxRatePct = 0.10,
    this.dividendTaxRatePct = 5.0,
    this.marginInterestRatePct = 12.0,
    this.excludeTradesFromSpending = true,
    this.countDividendAsIncome = true,
  });
}

/// Pure-Dart trade record mirrored from `StockTrades`.
class StockTradeRecord {
  final String id;
  final String walletFk;
  final String symbol;
  final StockTradeSide side;
  final int quantity;
  final int priceVnd;
  final int grossAmountVnd;
  final int feeVnd;
  final int taxVnd;
  final bool syncCash;
  final DateTime executedAt;
  final DateTime? settleAt;
  final DateTime createdAt;
  final String note;

  const StockTradeRecord({
    required this.id,
    required this.walletFk,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.priceVnd,
    required this.grossAmountVnd,
    required this.feeVnd,
    required this.taxVnd,
    required this.syncCash,
    required this.executedAt,
    required this.createdAt,
    this.settleAt,
    this.note = '',
  });
}

/// Minimal live/cached market quote snapshot needed for valuation.
class StockQuoteSnapshot {
  final String symbol;
  final double priceVnd;
  final double refPriceVnd;
  final double ceilingPriceVnd;
  final double floorPriceVnd;
  final double changeVnd;
  final double changePct;
  final String source;
  final DateTime? fetchedAt;

  const StockQuoteSnapshot({
    required this.symbol,
    required this.priceVnd,
    this.refPriceVnd = 0,
    this.ceilingPriceVnd = 0,
    this.floorPriceVnd = 0,
    this.changeVnd = 0,
    this.changePct = 0,
    this.source = 'cache',
    this.fetchedAt,
  });
}

/// Computed holding position using Weighted Average Cost (chuẩn CTCK VN).
class HoldingPosition {
  final String walletPk;
  final String symbol;
  final int totalQty;
  final int availableQty;
  final int pendingQty;
  final DateTime? nextSettleAt;
  final double avgCostVnd; // Weighted average cost including buy fees
  final double breakevenPriceVnd; // Price needed to net 0 after sell fee + tax
  final int costBasisVnd;
  final double marketPriceVnd;
  final double refPriceVnd;
  final double ceilingPriceVnd;
  final double floorPriceVnd;
  final int marketValueVnd;
  final int unrealizedPnlVnd;
  final double unrealizedPnlPct;
  final int todayPnlVnd;
  final double todayChangePct;
  final int realizedPnlVnd;
  final int cashDividendsNetVnd;
  final DateTime? firstBuyAt;
  final DateTime? quoteFetchedAt;

  const HoldingPosition({
    required this.walletPk,
    required this.symbol,
    required this.totalQty,
    required this.availableQty,
    required this.pendingQty,
    required this.nextSettleAt,
    required this.avgCostVnd,
    required this.breakevenPriceVnd,
    required this.costBasisVnd,
    required this.marketPriceVnd,
    required this.refPriceVnd,
    required this.ceilingPriceVnd,
    required this.floorPriceVnd,
    required this.marketValueVnd,
    required this.unrealizedPnlVnd,
    required this.unrealizedPnlPct,
    required this.todayPnlVnd,
    required this.todayChangePct,
    required this.realizedPnlVnd,
    required this.cashDividendsNetVnd,
    this.firstBuyAt,
    this.quoteFetchedAt,
  });

  bool get isOddLot => totalQty > 0 && totalQty < 100;
  bool get hasLiveQuote => marketPriceVnd > 0 && quoteFetchedAt != null;
}

class WalletPortfolioSummary {
  final String walletPk;
  final int cashVnd;
  final int stockMarketValueVnd;
  final int costBasisVnd;
  final int marginDebtVnd;
  final int marginInterestPaidVnd;
  final int netValueVnd; // cash + stockMarketValue - marginDebt
  final int unrealizedPnlVnd;
  final double unrealizedPnlPct;
  final int realizedPnlVnd;
  final int dividendsNetVnd;
  final int todayPnlVnd;
  final int estimatedDailyMarginInterestVnd;
  final List<HoldingPosition> holdings; // active qty > 0, sorted by market value desc
  final List<HoldingPosition> closedHoldings; // qty == 0 with realized/dividend history

  const WalletPortfolioSummary({
    required this.walletPk,
    required this.cashVnd,
    required this.stockMarketValueVnd,
    required this.costBasisVnd,
    required this.marginDebtVnd,
    required this.marginInterestPaidVnd,
    required this.netValueVnd,
    required this.unrealizedPnlVnd,
    required this.unrealizedPnlPct,
    required this.realizedPnlVnd,
    required this.dividendsNetVnd,
    required this.todayPnlVnd,
    required this.estimatedDailyMarginInterestVnd,
    required this.holdings,
    required this.closedHoldings,
  });

  int get totalReturnVnd =>
      unrealizedPnlVnd + realizedPnlVnd + dividendsNetVnd - marginInterestPaidVnd;

  /// Delta added on top of Cashew's cash balance to get Net Worth.
  int get netWorthNonCashDeltaVnd => stockMarketValueVnd - marginDebtVnd;
}

/// Specification returned by [StockAccountingEngine.buildCashTxSpec] for
/// persisting a synced Cashew `Transactions` row inside `stock_dao.dart`.
class StockCashTxSpec {
  final String title;
  final String note;
  final int signedAmountVnd; // negative = cash outflow, positive = cash inflow
  final bool isIncome;
  final bool excludeFromCashflow; // true => categoryFk='0' + transfer_excluded
  final String preferredCategoryKey; // used when excludeFromCashflow == false

  const StockCashTxSpec({
    required this.title,
    required this.note,
    required this.signedAmountVnd,
    required this.isIncome,
    required this.excludeFromCashflow,
    required this.preferredCategoryKey,
  });
}

class _MutableSymbolState {
  final String symbol;
  int totalQty = 0;
  double costBasis = 0; // tracks total invested incl. buy fees
  int realizedPnl = 0;
  int dividendsNet = 0;
  DateTime? firstBuyAt;
  final List<({int qty, DateTime settleAt})> pendingLots = [];

  _MutableSymbolState(this.symbol);

  double get avgCost => totalQty > 0 ? costBasis / totalQty : 0.0;
}

class StockAccountingEngine {
  const StockAccountingEngine._();

  static int computeBuyFee(int grossVnd, double buyFeeRatePct) {
    if (grossVnd <= 0 || buyFeeRatePct <= 0) return 0;
    return (grossVnd * buyFeeRatePct / 100.0).round();
  }

  static int computeSellFee(int grossVnd, double sellFeeRatePct) {
    if (grossVnd <= 0 || sellFeeRatePct <= 0) return 0;
    return (grossVnd * sellFeeRatePct / 100.0).round();
  }

  static int computeSellTax(int grossVnd, double sellTaxRatePct) {
    if (grossVnd <= 0 || sellTaxRatePct <= 0) return 0;
    return (grossVnd * sellTaxRatePct / 100.0).round();
  }

  static int computeDividendTax(int grossVnd, double dividendTaxRatePct) {
    if (grossVnd <= 0 || dividendTaxRatePct <= 0) return 0;
    return (grossVnd * dividendTaxRatePct / 100.0).round();
  }

  static double computeBreakevenPrice({
    required double avgCostVnd,
    required double sellFeeRatePct,
    required double sellTaxRatePct,
  }) {
    if (avgCostVnd <= 0) return 0;
    final denom = 1.0 - (sellFeeRatePct + sellTaxRatePct) / 100.0;
    if (denom <= 0.01) return avgCostVnd;
    return avgCostVnd / denom;
  }

  static int computeEstimatedDailyMarginInterest({
    required int marginDebtVnd,
    required double marginInterestRatePct,
  }) {
    if (marginDebtVnd <= 0 || marginInterestRatePct <= 0) return 0;
    return (marginDebtVnd * marginInterestRatePct / 100.0 / 365.0).round();
  }

  static int computeCashDeltaForTrade({
    required StockTradeSide side,
    required int quantity,
    required int priceVnd,
    required int grossAmountVnd,
    required int feeVnd,
    required int taxVnd,
  }) {
    switch (side) {
      case StockTradeSide.buy:
        final gross = grossAmountVnd > 0 ? grossAmountVnd : quantity * priceVnd;
        return -(gross + feeVnd);
      case StockTradeSide.sell:
        final gross = grossAmountVnd > 0 ? grossAmountVnd : quantity * priceVnd;
        return gross - feeVnd - taxVnd;
      case StockTradeSide.cashDividend:
        return grossAmountVnd - taxVnd - feeVnd;
      case StockTradeSide.stockDividend:
      case StockTradeSide.adjust:
        return 0;
      case StockTradeSide.marginBorrow:
        return grossAmountVnd;
      case StockTradeSide.marginRepay:
        return -grossAmountVnd;
      case StockTradeSide.marginInterest:
        return -(grossAmountVnd + feeVnd);
    }
  }

  /// Builds the synced Cashew `Transactions` specification if `syncCash == true`.
  /// Returns `null` when no cash leg should be emitted.
  static StockCashTxSpec? buildCashTxSpec({
    required StockTradeRecord trade,
    required StockWalletConfigModel config,
  }) {
    if (!trade.syncCash) return null;
    final delta = computeCashDeltaForTrade(
      side: trade.side,
      quantity: trade.quantity,
      priceVnd: trade.priceVnd,
      grossAmountVnd: trade.grossAmountVnd,
      feeVnd: trade.feeVnd,
      taxVnd: trade.taxVnd,
    );
    if (delta == 0) return null;

    final sym = trade.symbol.toUpperCase();
    final qty = trade.quantity;
    switch (trade.side) {
      case StockTradeSide.buy:
        return StockCashTxSpec(
          title: 'Mua $qty $sym',
          note: trade.note.isNotEmpty
              ? trade.note
              : 'Giá khớp ${trade.priceVnd}đ · Phí ${trade.feeVnd}đ',
          signedAmountVnd: delta,
          isIncome: false,
          excludeFromCashflow: config.excludeTradesFromSpending,
          preferredCategoryKey: 'stock_trade',
        );
      case StockTradeSide.sell:
        return StockCashTxSpec(
          title: 'Bán $qty $sym',
          note: trade.note.isNotEmpty
              ? trade.note
              : 'Giá khớp ${trade.priceVnd}đ · Phí ${trade.feeVnd}đ · Thuế ${trade.taxVnd}đ',
          signedAmountVnd: delta,
          isIncome: true,
          excludeFromCashflow: config.excludeTradesFromSpending,
          preferredCategoryKey: 'stock_trade',
        );
      case StockTradeSide.cashDividend:
        return StockCashTxSpec(
          title: 'Cổ tức $sym',
          note: trade.note.isNotEmpty
              ? trade.note
              : 'Gốc ${trade.grossAmountVnd}đ · Thuế ${trade.taxVnd}đ',
          signedAmountVnd: delta,
          isIncome: true,
          excludeFromCashflow: !config.countDividendAsIncome,
          preferredCategoryKey: 'stock_dividend',
        );
      case StockTradeSide.marginBorrow:
        return StockCashTxSpec(
          title: 'Vay Margin',
          note: trade.note.isNotEmpty ? trade.note : 'Giải ngân sức mua ký quỹ',
          signedAmountVnd: delta,
          isIncome: true,
          excludeFromCashflow: true,
          preferredCategoryKey: 'stock_trade',
        );
      case StockTradeSide.marginRepay:
        return StockCashTxSpec(
          title: 'Trả nợ Margin',
          note: trade.note.isNotEmpty ? trade.note : 'Tất toán một phần/toàn bộ dư nợ',
          signedAmountVnd: delta,
          isIncome: false,
          excludeFromCashflow: true,
          preferredCategoryKey: 'stock_trade',
        );
      case StockTradeSide.marginInterest:
        return StockCashTxSpec(
          title: 'Lãi vay Margin',
          note: trade.note.isNotEmpty ? trade.note : 'Chi phí lãi ký quỹ',
          signedAmountVnd: delta,
          isIncome: false,
          excludeFromCashflow: false,
          preferredCategoryKey: 'margin_interest',
        );
      case StockTradeSide.stockDividend:
      case StockTradeSide.adjust:
        return null;
    }
  }

  /// Replays a single securities wallet's trade ledger chronologically using
  /// Weighted Average Cost (bình quân gia quyền).
  static WalletPortfolioSummary computeWalletSummary({
    required StockWalletConfigModel config,
    required int cashVnd,
    required List<StockTradeRecord> trades,
    required Map<String, StockQuoteSnapshot> quotesBySymbol,
    DateTime? asOf,
    Set<String> hiddenPnlTradeIds = const {},
  }) {
    final now = asOf ?? DateTime.now();
    final sorted = List<StockTradeRecord>.from(trades)
      ..sort((a, b) {
        final cmpExec = a.executedAt.compareTo(b.executedAt);
        if (cmpExec != 0) return cmpExec;
        final cmpCreate = a.createdAt.compareTo(b.createdAt);
        if (cmpCreate != 0) return cmpCreate;
        return a.id.compareTo(b.id);
      });

    final states = <String, _MutableSymbolState>{};
    var marginDebt = 0;
    var marginInterestPaid = 0;

    for (final t in sorted) {
      switch (t.side) {
        case StockTradeSide.marginBorrow:
          marginDebt += t.grossAmountVnd;
          break;
        case StockTradeSide.marginRepay:
          marginDebt = (marginDebt - t.grossAmountVnd);
          if (marginDebt < 0) marginDebt = 0;
          break;
        case StockTradeSide.marginInterest:
          if (!hiddenPnlTradeIds.contains(t.id)) {
            marginInterestPaid += t.grossAmountVnd + t.feeVnd;
          }
          break;
        case StockTradeSide.buy:
          if (t.quantity <= 0) break;
          final sym = t.symbol.toUpperCase();
          final st = states.putIfAbsent(sym, () => _MutableSymbolState(sym));
          final gross = t.grossAmountVnd > 0 ? t.grossAmountVnd : t.quantity * t.priceVnd;
          st.totalQty += t.quantity;
          st.costBasis += gross + t.feeVnd;
          if (st.firstBuyAt == null || t.executedAt.isBefore(st.firstBuyAt!)) {
            st.firstBuyAt = t.executedAt;
          }
          if (t.settleAt != null && !VnTradingCalendar.isShareSettled(t.settleAt, now)) {
            st.pendingLots.add((qty: t.quantity, settleAt: t.settleAt!));
          }
          break;
        case StockTradeSide.sell:
          if (t.quantity <= 0) break;
          final sym = t.symbol.toUpperCase();
          final st = states.putIfAbsent(sym, () => _MutableSymbolState(sym));
          final soldQty = t.quantity <= st.totalQty ? t.quantity : st.totalQty;
          final avgBefore = st.avgCost;
          final gross = t.grossAmountVnd > 0 ? t.grossAmountVnd : t.quantity * t.priceVnd;
          final netProceeds = gross - t.feeVnd - t.taxVnd;
          final costRemoved = avgBefore * soldQty;
          if (!hiddenPnlTradeIds.contains(t.id)) {
            st.realizedPnl += (netProceeds - costRemoved).round();
          }
          st.totalQty -= soldQty;
          st.costBasis -= costRemoved;
          if (st.totalQty <= 0) {
            st.totalQty = 0;
            st.costBasis = 0;
            st.pendingLots.clear();
          } else {
            // If user overrode T+2.5 warning and sold into pending lots, trim oldest excess.
            var pendingTotal =
                st.pendingLots.fold<int>(0, (acc, lot) => acc + lot.qty);
            var overflow = pendingTotal - st.totalQty;
            while (overflow > 0 && st.pendingLots.isNotEmpty) {
              final first = st.pendingLots.first;
              if (first.qty <= overflow) {
                overflow -= first.qty;
                st.pendingLots.removeAt(0);
              } else {
                st.pendingLots[0] =
                    (qty: first.qty - overflow, settleAt: first.settleAt);
                overflow = 0;
              }
            }
          }
          break;
        case StockTradeSide.cashDividend:
          final sym = t.symbol.toUpperCase();
          final st = states.putIfAbsent(sym, () => _MutableSymbolState(sym));
          if (!hiddenPnlTradeIds.contains(t.id)) {
            st.dividendsNet += (t.grossAmountVnd - t.taxVnd - t.feeVnd);
          }
          break;
        case StockTradeSide.stockDividend:
          if (t.quantity <= 0) break;
          final sym = t.symbol.toUpperCase();
          final st = states.putIfAbsent(sym, () => _MutableSymbolState(sym));
          st.totalQty += t.quantity;
          if (t.settleAt != null && !VnTradingCalendar.isShareSettled(t.settleAt, now)) {
            st.pendingLots.add((qty: t.quantity, settleAt: t.settleAt!));
          }
          break;
        case StockTradeSide.adjust:
          final sym = t.symbol.toUpperCase();
          final st = states.putIfAbsent(sym, () => _MutableSymbolState(sym));
          st.totalQty = t.quantity < 0 ? 0 : t.quantity;
          st.costBasis = st.totalQty * t.priceVnd.toDouble();
          st.pendingLots.clear();
          break;
      }
    }

    final active = <HoldingPosition>[];
    final closed = <HoldingPosition>[];
    var totalMarketVal = 0;
    var totalCostBasis = 0;
    var totalRealized = 0;
    var totalDividends = 0;
    var totalTodayPnl = 0;

    for (final st in states.values) {
      totalRealized += st.realizedPnl;
      totalDividends += st.dividendsNet;

      final quote = quotesBySymbol[st.symbol];
      final avgCost = st.avgCost;
      final marketPrice = (quote != null && quote.priceVnd > 0)
          ? quote.priceVnd
          : avgCost; // Safe fallback to cost basis when never quoted yet
      final refPrice = (quote != null && quote.refPriceVnd > 0)
          ? quote.refPriceVnd
          : marketPrice;
      final marketValue = (st.totalQty * marketPrice).round();
      final costBasisInt = st.costBasis.round();
      final unrealizedPnl = st.totalQty > 0 ? marketValue - costBasisInt : 0;
      final unrealizedPct =
          costBasisInt > 0 ? (unrealizedPnl / costBasisInt) * 100.0 : 0.0;
      final todayDeltaPerShare =
          (quote != null && quote.priceVnd > 0 && quote.refPriceVnd > 0)
              ? (quote.priceVnd - quote.refPriceVnd)
              : 0.0;
      final todayPnl = (todayDeltaPerShare * st.totalQty).round();
      final todayPct =
          (quote != null && quote.refPriceVnd > 0 && quote.priceVnd > 0)
              ? ((quote.priceVnd - quote.refPriceVnd) / quote.refPriceVnd) *
                  100.0
              : 0.0;

      var pendingQty = 0;
      DateTime? nextSettle;
      for (final lot in st.pendingLots) {
        if (!VnTradingCalendar.isShareSettled(lot.settleAt, now)) {
          pendingQty += lot.qty;
          if (nextSettle == null || lot.settleAt.isBefore(nextSettle)) {
            nextSettle = lot.settleAt;
          }
        }
      }
      if (pendingQty > st.totalQty) pendingQty = st.totalQty;
      final availableQty = st.totalQty - pendingQty;

      final pos = HoldingPosition(
        walletPk: config.walletPk,
        symbol: st.symbol,
        totalQty: st.totalQty,
        availableQty: availableQty,
        pendingQty: pendingQty,
        nextSettleAt: nextSettle,
        avgCostVnd: avgCost,
        breakevenPriceVnd: computeBreakevenPrice(
          avgCostVnd: avgCost,
          sellFeeRatePct: config.sellFeeRatePct,
          sellTaxRatePct: config.sellTaxRatePct,
        ),
        costBasisVnd: costBasisInt,
        marketPriceVnd: marketPrice,
        refPriceVnd: refPrice,
        ceilingPriceVnd: quote?.ceilingPriceVnd ?? 0,
        floorPriceVnd: quote?.floorPriceVnd ?? 0,
        marketValueVnd: marketValue,
        unrealizedPnlVnd: unrealizedPnl,
        unrealizedPnlPct: unrealizedPct,
        todayPnlVnd: todayPnl,
        todayChangePct: todayPct,
        realizedPnlVnd: st.realizedPnl,
        cashDividendsNetVnd: st.dividendsNet,
        firstBuyAt: st.firstBuyAt,
        quoteFetchedAt: quote?.fetchedAt,
      );

      if (st.totalQty > 0) {
        active.add(pos);
        totalMarketVal += marketValue;
        totalCostBasis += costBasisInt;
        totalTodayPnl += todayPnl;
      } else if (st.realizedPnl != 0 || st.dividendsNet != 0) {
        closed.add(pos);
      }
    }

    active.sort((a, b) => b.marketValueVnd.compareTo(a.marketValueVnd));
    closed.sort((a, b) => a.symbol.compareTo(b.symbol));

    final unrealized = totalMarketVal - totalCostBasis;
    final unrealizedPct =
        totalCostBasis > 0 ? (unrealized / totalCostBasis) * 100.0 : 0.0;

    return WalletPortfolioSummary(
      walletPk: config.walletPk,
      cashVnd: cashVnd,
      stockMarketValueVnd: totalMarketVal,
      costBasisVnd: totalCostBasis,
      marginDebtVnd: marginDebt,
      marginInterestPaidVnd: marginInterestPaid,
      netValueVnd: cashVnd + totalMarketVal - marginDebt,
      unrealizedPnlVnd: unrealized,
      unrealizedPnlPct: unrealizedPct,
      realizedPnlVnd: totalRealized,
      dividendsNetVnd: totalDividends,
      todayPnlVnd: totalTodayPnl,
      estimatedDailyMarginInterestVnd: computeEstimatedDailyMarginInterest(
        marginDebtVnd: marginDebt,
        marginInterestRatePct: config.marginInterestRatePct,
      ),
      holdings: active,
      closedHoldings: closed,
    );
  }

  /// Consolidates multiple securities wallets into one portfolio summary for the
  /// Home Portfolio card. Merges identical tickers across brokers using weighted
  /// average cost so total P&L and quantity stay accurate.
  static WalletPortfolioSummary consolidate(
    List<WalletPortfolioSummary> summaries, {
    String walletPk = '__ALL__',
  }) {
    var cash = 0;
    var marketVal = 0;
    var costBasis = 0;
    var marginDebt = 0;
    var marginInterest = 0;
    var realized = 0;
    var dividends = 0;
    var todayPnl = 0;
    var dailyMarginEst = 0;

    final bySymbol = <String, List<HoldingPosition>>{};
    final closedBySymbol = <String, List<HoldingPosition>>{};

    for (final s in summaries) {
      cash += s.cashVnd;
      marketVal += s.stockMarketValueVnd;
      costBasis += s.costBasisVnd;
      marginDebt += s.marginDebtVnd;
      marginInterest += s.marginInterestPaidVnd;
      realized += s.realizedPnlVnd;
      dividends += s.dividendsNetVnd;
      todayPnl += s.todayPnlVnd;
      dailyMarginEst += s.estimatedDailyMarginInterestVnd;
      for (final h in s.holdings) {
        bySymbol.putIfAbsent(h.symbol, () => []).add(h);
      }
      for (final h in s.closedHoldings) {
        closedBySymbol.putIfAbsent(h.symbol, () => []).add(h);
      }
    }

    HoldingPosition mergeGroup(String symbol, List<HoldingPosition> group) {
      final totalQty = group.fold<int>(0, (a, b) => a + b.totalQty);
      final availQty = group.fold<int>(0, (a, b) => a + b.availableQty);
      final pendQty = group.fold<int>(0, (a, b) => a + b.pendingQty);
      final cb = group.fold<int>(0, (a, b) => a + b.costBasisVnd);
      final mv = group.fold<int>(0, (a, b) => a + b.marketValueVnd);
      final rp = group.fold<int>(0, (a, b) => a + b.realizedPnlVnd);
      final div = group.fold<int>(0, (a, b) => a + b.cashDividendsNetVnd);
      final tp = group.fold<int>(0, (a, b) => a + b.todayPnlVnd);
      final sample = group.first;
      DateTime? nextSettle;
      DateTime? firstBuy;
      DateTime? fetched;
      for (final h in group) {
        if (h.nextSettleAt != null &&
            (nextSettle == null || h.nextSettleAt!.isBefore(nextSettle))) {
          nextSettle = h.nextSettleAt;
        }
        if (h.firstBuyAt != null &&
            (firstBuy == null || h.firstBuyAt!.isBefore(firstBuy))) {
          firstBuy = h.firstBuyAt;
        }
        if (h.quoteFetchedAt != null &&
            (fetched == null || h.quoteFetchedAt!.isAfter(fetched))) {
          fetched = h.quoteFetchedAt;
        }
      }
      final avg = totalQty > 0 ? cb / totalQty : 0.0;
      final unreal = totalQty > 0 ? mv - cb : 0;
      final unrealPct = cb > 0 ? (unreal / cb) * 100.0 : 0.0;
      final breakevenWeighted = totalQty > 0
          ? group.fold<double>(
                  0, (a, b) => a + b.breakevenPriceVnd * b.totalQty) /
              totalQty
          : 0.0;
      return HoldingPosition(
        walletPk: walletPk,
        symbol: symbol,
        totalQty: totalQty,
        availableQty: availQty,
        pendingQty: pendQty,
        nextSettleAt: nextSettle,
        avgCostVnd: avg,
        breakevenPriceVnd: breakevenWeighted,
        costBasisVnd: cb,
        marketPriceVnd: sample.marketPriceVnd,
        refPriceVnd: sample.refPriceVnd,
        ceilingPriceVnd: sample.ceilingPriceVnd,
        floorPriceVnd: sample.floorPriceVnd,
        marketValueVnd: mv,
        unrealizedPnlVnd: unreal,
        unrealizedPnlPct: unrealPct,
        todayPnlVnd: tp,
        todayChangePct: sample.todayChangePct,
        realizedPnlVnd: rp,
        cashDividendsNetVnd: div,
        firstBuyAt: firstBuy,
        quoteFetchedAt: fetched,
      );
    }

    final active = [
      for (final e in bySymbol.entries) mergeGroup(e.key, e.value),
    ]..sort((a, b) => b.marketValueVnd.compareTo(a.marketValueVnd));
    final closed = [
      for (final e in closedBySymbol.entries) mergeGroup(e.key, e.value),
    ]..sort((a, b) => a.symbol.compareTo(b.symbol));

    final unrealized = marketVal - costBasis;
    final unrealizedPct = costBasis > 0 ? (unrealized / costBasis) * 100.0 : 0.0;

    return WalletPortfolioSummary(
      walletPk: walletPk,
      cashVnd: cash,
      stockMarketValueVnd: marketVal,
      costBasisVnd: costBasis,
      marginDebtVnd: marginDebt,
      marginInterestPaidVnd: marginInterest,
      netValueVnd: cash + marketVal - marginDebt,
      unrealizedPnlVnd: unrealized,
      unrealizedPnlPct: unrealizedPct,
      realizedPnlVnd: realized,
      dividendsNetVnd: dividends,
      todayPnlVnd: todayPnl,
      estimatedDailyMarginInterestVnd: dailyMarginEst,
      holdings: active,
      closedHoldings: closed,
    );
  }
}

import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cfg = StockWalletConfigModel(
    walletPk: 'sec_vps',
    brokerBrandId: 'vps',
    buyFeeRatePct: 0.15,
    sellFeeRatePct: 0.15,
    sellTaxRatePct: 0.10,
    dividendTaxRatePct: 5.0,
    marginInterestRatePct: 12.0,
    excludeTradesFromSpending: true,
    countDividendAsIncome: true,
  );

  group('StockAccountingEngine', () {
    test('computes weighted average cost, fees, tax, realized & unrealized P&L',
        () {
      final t1 = VnTradingCalendar.fromIctWallClock(2026, 6, 1, 10, 0);
      final t2 = VnTradingCalendar.fromIctWallClock(2026, 6, 2, 10, 0);
      final t3 = VnTradingCalendar.fromIctWallClock(2026, 6, 8, 10, 0);
      final asOf = VnTradingCalendar.fromIctWallClock(2026, 6, 10, 14, 0);

      const buy1Gross = 1000 * 100000;
      final buy1Fee = StockAccountingEngine.computeBuyFee(buy1Gross, 0.15);
      const buy2Gross = 1000 * 120000;
      final buy2Fee = StockAccountingEngine.computeBuyFee(buy2Gross, 0.15);
      const sellGross = 500 * 130000;
      final sellFee = StockAccountingEngine.computeSellFee(sellGross, 0.15);
      final sellTax = StockAccountingEngine.computeSellTax(sellGross, 0.10);

      final trades = [
        StockTradeRecord(
          id: '1',
          walletFk: 'sec_vps',
          symbol: 'FPT',
          side: StockTradeSide.buy,
          quantity: 1000,
          priceVnd: 100000,
          grossAmountVnd: buy1Gross,
          feeVnd: buy1Fee,
          taxVnd: 0,
          syncCash: true,
          executedAt: t1,
          settleAt: VnTradingCalendar.computeSettleAt(t1),
          createdAt: t1,
        ),
        StockTradeRecord(
          id: '2',
          walletFk: 'sec_vps',
          symbol: 'FPT',
          side: StockTradeSide.buy,
          quantity: 1000,
          priceVnd: 120000,
          grossAmountVnd: buy2Gross,
          feeVnd: buy2Fee,
          taxVnd: 0,
          syncCash: true,
          executedAt: t2,
          settleAt: VnTradingCalendar.computeSettleAt(t2),
          createdAt: t2,
        ),
        StockTradeRecord(
          id: '3',
          walletFk: 'sec_vps',
          symbol: 'FPT',
          side: StockTradeSide.sell,
          quantity: 500,
          priceVnd: 130000,
          grossAmountVnd: sellGross,
          feeVnd: sellFee,
          taxVnd: sellTax,
          syncCash: true,
          executedAt: t3,
          createdAt: t3,
        ),
      ];

      final expectedAvg = ((buy1Gross + buy1Fee) + (buy2Gross + buy2Fee)) / 2000;
      final expectedRealized =
          ((sellGross - sellFee - sellTax) - expectedAvg * 500).round();

      final cashAfter = 300000000 -
          (buy1Gross + buy1Fee) -
          (buy2Gross + buy2Fee) +
          (sellGross - sellFee - sellTax);

      final summary = StockAccountingEngine.computeWalletSummary(
        config: cfg,
        cashVnd: cashAfter,
        trades: trades,
        quotesBySymbol: {
          'FPT': const StockQuoteSnapshot(
            symbol: 'FPT',
            priceVnd: 125000,
            refPriceVnd: 120000,
          ),
        },
        asOf: asOf,
      );

      expect(summary.holdings.length, 1);
      final h = summary.holdings.first;
      expect(h.totalQty, 1500);
      expect(h.availableQty, 1500);
      expect(h.pendingQty, 0);
      expect(h.avgCostVnd, closeTo(expectedAvg, 0.01));
      expect(h.realizedPnlVnd, expectedRealized);
      expect(h.marketValueVnd, 1500 * 125000);
      expect(h.todayPnlVnd, 1500 * 5000);
      expect(h.breakevenPriceVnd, greaterThan(h.avgCostVnd));
      expect(summary.netValueVnd, cashAfter + 1500 * 125000);
    });

    test('handles cash dividend (5% tax) and stock dividend (lowers avg cost)',
        () {
      final t1 = VnTradingCalendar.fromIctWallClock(2026, 6, 1, 10, 0);
      final t2 = VnTradingCalendar.fromIctWallClock(2026, 6, 9, 10, 0);
      final asOf = VnTradingCalendar.fromIctWallClock(2026, 6, 10, 10, 0);

      final trades = [
        StockTradeRecord(
          id: 'b1',
          walletFk: 'sec_vps',
          symbol: 'HPG',
          side: StockTradeSide.buy,
          quantity: 1000,
          priceVnd: 30000,
          grossAmountVnd: 30000000,
          feeVnd: 0,
          taxVnd: 0,
          syncCash: true,
          executedAt: t1,
          settleAt: VnTradingCalendar.computeSettleAt(t1),
          createdAt: t1,
        ),
        StockTradeRecord(
          id: 'd1',
          walletFk: 'sec_vps',
          symbol: 'HPG',
          side: StockTradeSide.cashDividend,
          quantity: 0,
          priceVnd: 0,
          grossAmountVnd: 1000000,
          feeVnd: 0,
          taxVnd: StockAccountingEngine.computeDividendTax(1000000, 5.0),
          syncCash: true,
          executedAt: t2,
          createdAt: t2,
        ),
        StockTradeRecord(
          id: 'sd1',
          walletFk: 'sec_vps',
          symbol: 'HPG',
          side: StockTradeSide.stockDividend,
          quantity: 200,
          priceVnd: 0,
          grossAmountVnd: 0,
          feeVnd: 0,
          taxVnd: 0,
          syncCash: false,
          executedAt: t2,
          settleAt: VnTradingCalendar.computeSettleAt(t2),
          createdAt: t2,
        ),
      ];

      final summary = StockAccountingEngine.computeWalletSummary(
        config: cfg,
        cashVnd: 950000,
        trades: trades,
        quotesBySymbol: const {},
        asOf: asOf,
      );

      final h = summary.holdings.single;
      expect(h.totalQty, 1200);
      expect(h.availableQty, 1000);
      expect(h.pendingQty, 200);
      expect(h.avgCostVnd, closeTo(25000, 0.01)); // 30M / 1200
      expect(h.cashDividendsNetVnd, 950000);
      // Offline / no quote falls back to avg cost (never 0đ!)
      expect(h.marketValueVnd, 30000000);

      final divSpec = StockAccountingEngine.buildCashTxSpec(
        trade: trades[1],
        config: cfg,
      );
      expect(divSpec, isNotNull);
      expect(divSpec!.isIncome, isTrue);
      expect(divSpec.excludeFromCashflow, isFalse);
      expect(divSpec.signedAmountVnd, 950000);
    });

    test('margin borrow/repay keep net worth invariant; interest reduces net worth',
        () {
      final t1 = VnTradingCalendar.fromIctWallClock(2026, 6, 1, 10, 0);
      final borrow = StockTradeRecord(
        id: 'm1',
        walletFk: 'sec_vps',
        symbol: kStockMarginSymbol,
        side: StockTradeSide.marginBorrow,
        quantity: 0,
        priceVnd: 0,
        grossAmountVnd: 50000000,
        feeVnd: 0,
        taxVnd: 0,
        syncCash: true,
        executedAt: t1,
        createdAt: t1,
      );
      final interest = StockTradeRecord(
        id: 'm2',
        walletFk: 'sec_vps',
        symbol: kStockMarginSymbol,
        side: StockTradeSide.marginInterest,
        quantity: 0,
        priceVnd: 0,
        grossAmountVnd: 500000,
        feeVnd: 0,
        taxVnd: 0,
        syncCash: true,
        executedAt: t1,
        createdAt: t1,
      );

      const initialCash = 100000000;
      final afterBorrow = StockAccountingEngine.computeWalletSummary(
        config: cfg,
        cashVnd: initialCash + 50000000,
        trades: [borrow],
        quotesBySymbol: const {},
      );
      expect(afterBorrow.marginDebtVnd, 50000000);
      expect(afterBorrow.netValueVnd, initialCash);
      expect(
        afterBorrow.estimatedDailyMarginInterestVnd,
        StockAccountingEngine.computeEstimatedDailyMarginInterest(
          marginDebtVnd: 50000000,
          marginInterestRatePct: 12.0,
        ),
      );

      final afterInterest = StockAccountingEngine.computeWalletSummary(
        config: cfg,
        cashVnd: initialCash + 50000000 - 500000,
        trades: [borrow, interest],
        quotesBySymbol: const {},
      );
      expect(afterInterest.netValueVnd, initialCash - 500000);
      expect(afterInterest.marginInterestPaidVnd, 500000);

      final intSpec = StockAccountingEngine.buildCashTxSpec(
        trade: interest,
        config: cfg,
      );
      expect(intSpec!.excludeFromCashflow, isFalse);
      expect(intSpec.preferredCategoryKey, 'margin_interest');
    });

    test('buy/sell cash specs are excluded from V2AccountingEngine spending', () {
      final t1 = VnTradingCalendar.fromIctWallClock(2026, 6, 1, 10, 0);
      final buy = StockTradeRecord(
        id: 'b1',
        walletFk: 'sec_vps',
        symbol: 'FPT',
        side: StockTradeSide.buy,
        quantity: 100,
        priceVnd: 100000,
        grossAmountVnd: 10000000,
        feeVnd: 15000,
        taxVnd: 0,
        syncCash: true,
        executedAt: t1,
        createdAt: t1,
      );
      final spec = StockAccountingEngine.buildCashTxSpec(trade: buy, config: cfg);
      expect(spec!.excludeFromCashflow, isTrue);

      final isTransfer = V2AccountingEngine.classifyIsTransfer(
        pairedTransactionFk: null,
        budgetFksExclude: const [kTransferExcludedTag, kStockTradeCashExcludeTag],
      );
      expect(isTransfer, isTrue);

      // syncCash == false produces no cash leg
      final noCash = StockTradeRecord(
        id: 'b2',
        walletFk: 'sec_vps',
        symbol: 'FPT',
        side: StockTradeSide.buy,
        quantity: 100,
        priceVnd: 100000,
        grossAmountVnd: 10000000,
        feeVnd: 0,
        taxVnd: 0,
        syncCash: false,
        executedAt: t1,
        createdAt: t1,
      );
      expect(
        StockAccountingEngine.buildCashTxSpec(trade: noCash, config: cfg),
        isNull,
      );
    });

    test('adjust resets qty/cost basis and consolidate merges across wallets', () {
      final t1 = VnTradingCalendar.fromIctWallClock(2026, 6, 1, 10, 0);
      final w1 = StockAccountingEngine.computeWalletSummary(
        config: const StockWalletConfigModel(
          walletPk: 'vps',
          countDividendAsIncome: false,
        ),
        cashVnd: 10000000,
        trades: [
          StockTradeRecord(
            id: 'a1',
            walletFk: 'vps',
            symbol: 'FPT',
            side: StockTradeSide.buy,
            quantity: 100,
            priceVnd: 100000,
            grossAmountVnd: 10000000,
            feeVnd: 0,
            taxVnd: 0,
            syncCash: true,
            executedAt: t1,
            createdAt: t1,
          ),
          StockTradeRecord(
            id: 'a2',
            walletFk: 'vps',
            symbol: 'FPT',
            side: StockTradeSide.adjust,
            quantity: 120,
            priceVnd: 95000,
            grossAmountVnd: 0,
            feeVnd: 0,
            taxVnd: 0,
            syncCash: false,
            executedAt: t1.add(const Duration(days: 1)),
            createdAt: t1.add(const Duration(days: 1)),
          ),
        ],
        quotesBySymbol: const {
          'FPT': StockQuoteSnapshot(symbol: 'FPT', priceVnd: 110000),
        },
      );
      expect(w1.holdings.single.totalQty, 120);
      expect(w1.holdings.single.avgCostVnd, 95000);

      final divExcluded = StockAccountingEngine.buildCashTxSpec(
        trade: StockTradeRecord(
          id: 'd_ex',
          walletFk: 'vps',
          symbol: 'FPT',
          side: StockTradeSide.cashDividend,
          quantity: 0,
          priceVnd: 0,
          grossAmountVnd: 1000000,
          feeVnd: 0,
          taxVnd: 50000,
          syncCash: true,
          executedAt: t1,
          createdAt: t1,
        ),
        config: const StockWalletConfigModel(
          walletPk: 'vps',
          countDividendAsIncome: false,
        ),
      );
      expect(divExcluded!.excludeFromCashflow, isTrue);

      final w2 = StockAccountingEngine.computeWalletSummary(
        config: const StockWalletConfigModel(walletPk: 'tcbs'),
        cashVnd: 5000000,
        trades: [
          StockTradeRecord(
            id: 'b_w2',
            walletFk: 'tcbs',
            symbol: 'FPT',
            side: StockTradeSide.buy,
            quantity: 80,
            priceVnd: 120000,
            grossAmountVnd: 9600000,
            feeVnd: 0,
            taxVnd: 0,
            syncCash: true,
            executedAt: t1,
            createdAt: t1,
          ),
        ],
        quotesBySymbol: const {
          'FPT': StockQuoteSnapshot(symbol: 'FPT', priceVnd: 110000),
        },
      );
      final all = StockAccountingEngine.consolidate([w1, w2]);
      expect(all.cashVnd, 15000000);
      expect(all.holdings.single.totalQty, 200);
      expect(
        all.holdings.single.avgCostVnd,
        closeTo((120 * 95000 + 80 * 120000) / 200, 0.01),
      );
    });
  });
}

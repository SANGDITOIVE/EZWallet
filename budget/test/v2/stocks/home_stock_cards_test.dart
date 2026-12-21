import 'package:budget/database/tables.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
import 'package:budget/v2_features/stocks/widgets/home_market_index_card.dart';
import 'package:budget/v2_features/stocks/widgets/home_stock_portfolio_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appStateSettings['enabledMarketIndices'] = ['VNINDEX'];
  });

  Widget wrap(
    Widget child, {
    PortfolioValuationState? valuation,
    Map<String, StockQuoteCacheEntry> quotes = const {},
    List<StockCandle> candles = const [],
  }) =>
      ProviderScope(
        overrides: [
          portfolioValuationProvider
              .overrideWith((ref) => valuation ?? PortfolioValuationState.empty),
          stockQuotesMapProvider.overrideWith((ref) => Stream.value(quotes)),
          allWalletsStreamForStocksProvider
              .overrideWith((ref) => Stream.value(const [])),
          stockCandlesProvider.overrideWith(
            (ref, arg) async => (
              candles: candles,
              source: 'vci',
              fetchedAt: DateTime.now().toUtc(),
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: child),
          ),
        ),
      );

  testWidgets('HomeMarketIndexCard defaults to VN-Index only', (tester) async {
    await tester.pumpWidget(wrap(const HomeMarketIndexCard()));
    await tester.pumpAndSettle();

    expect(find.text('VN-Index'), findsWidgets);
    expect(find.text('VN30'), findsNothing);
    expect(find.text('HNX-Index'), findsNothing);
    expect(find.text('UPCOM'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeMarketIndexCard switches enabled indices and timeframe',
      (tester) async {
    appStateSettings['enabledMarketIndices'] = ['VNINDEX', 'VN30'];
    final now = DateTime.now().toUtc();
    final sampleCandles = [
      StockCandle(
        time: now.subtract(const Duration(days: 2)),
        open: 1600,
        high: 1610,
        low: 1595,
        close: 1605,
        volume: 1000,
      ),
      StockCandle(
        time: now,
        open: 1605,
        high: 1625,
        low: 1600,
        close: 1620,
        volume: 1500,
      ),
    ];
    await tester.pumpWidget(
      wrap(
        const HomeMarketIndexCard(),
        candles: sampleCandles,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('VN-Index'), findsOneWidget);
    expect(find.text('VN30'), findsOneWidget);
    await tester.tap(find.text('VN30'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1M'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeStockPortfolioCard shows empty onboarding when no securities wallet',
      (tester) async {
    await tester.pumpWidget(wrap(const HomeStockPortfolioCard()));
    await tester.pumpAndSettle();

    expect(find.text('Theo dõi cổ phiếu VN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeStockPortfolioCard shows add-first-stock CTA when wallet has no holdings',
      (tester) async {
    final now = DateTime.now().toUtc();
    final cfg = WalletStockConfigEntry(
      walletPk: 'sec_1',
      accountType: 'securities',
      buyFeeRatePct: 0.15,
      sellFeeRatePct: 0.15,
      sellTaxRatePct: 0.10,
      dividendTaxRatePct: 5.0,
      marginInterestRatePct: 12.0,
      excludeTradesFromSpending: true,
      countDividendAsIncome: true,
      deleted: false,
      updatedAt: now,
    );
    final emptySummary = StockAccountingEngine.computeWalletSummary(
      config: const StockWalletConfigModel(walletPk: 'sec_1'),
      cashVnd: 50000000,
      trades: const [],
      quotesBySymbol: const {},
    );
    await tester.pumpWidget(
      wrap(
        const HomeStockPortfolioCard(),
        valuation: PortfolioValuationState(
          byWalletPk: {'sec_1': emptySummary},
          consolidated: emptySummary,
          quotes: const {},
          configs: {'sec_1': cfg},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Thêm cổ phiếu đầu tiên'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeStockPortfolioCard renders holdings and mini sparkline',
      (tester) async {
    final now = DateTime.now().toUtc();
    final cfg = WalletStockConfigEntry(
      walletPk: 'sec_1',
      accountType: 'securities',
      buyFeeRatePct: 0.15,
      sellFeeRatePct: 0.15,
      sellTaxRatePct: 0.10,
      dividendTaxRatePct: 5.0,
      marginInterestRatePct: 12.0,
      excludeTradesFromSpending: true,
      countDividendAsIncome: true,
      deleted: false,
      updatedAt: now,
    );
    final withHolding = StockAccountingEngine.computeWalletSummary(
      config: const StockWalletConfigModel(walletPk: 'sec_1'),
      cashVnd: 10000000,
      trades: [
        StockTradeRecord(
          id: 't1',
          walletFk: 'sec_1',
          symbol: 'FPT',
          side: StockTradeSide.buy,
          quantity: 100,
          priceVnd: 100000,
          grossAmountVnd: 10000000,
          feeVnd: 15000,
          taxVnd: 0,
          syncCash: true,
          executedAt: now.subtract(const Duration(days: 5)),
          createdAt: now.subtract(const Duration(days: 5)),
        ),
      ],
      quotesBySymbol: const {
        'FPT': StockQuoteSnapshot(
          symbol: 'FPT',
          priceVnd: 110000,
          refPriceVnd: 105000,
        ),
      },
    );
    final candles = [
      StockCandle(time: now.subtract(const Duration(days: 5)), open: 100000, high: 102000, low: 99000, close: 101000, volume: 1000),
      StockCandle(time: now, open: 105000, high: 111000, low: 104000, close: 110000, volume: 1200),
    ];
    await tester.pumpWidget(
      wrap(
        const HomeStockPortfolioCard(),
        valuation: PortfolioValuationState(
          byWalletPk: {'sec_1': withHolding},
          consolidated: withHolding,
          quotes: const {},
          configs: {'sec_1': cfg},
        ),
        candles: candles,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FPT'), findsOneWidget);
    expect(find.text('100 cp'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'package:budget/struct/settings.dart';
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

  Widget wrap(Widget child) => ProviderScope(
        overrides: [
          portfolioValuationProvider
              .overrideWith((ref) => PortfolioValuationState.empty),
          stockQuotesMapProvider.overrideWith((ref) => Stream.value(const {})),
          stockCandlesProvider.overrideWith(
            (ref, arg) async => (
              candles: const <StockCandle>[],
              source: 'cache',
              fetchedAt: null,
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
    expect(find.text('UPCoM'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeStockPortfolioCard shows empty onboarding when no securities wallet',
      (tester) async {
    await tester.pumpWidget(wrap(const HomeStockPortfolioCard()));
    await tester.pumpAndSettle();

    expect(find.text('Theo dõi cổ phiếu VN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

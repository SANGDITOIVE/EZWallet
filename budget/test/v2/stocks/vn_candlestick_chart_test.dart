import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_features/stocks/widgets/vn_candlestick_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ),
      );

  testWidgets('VnCandlestickChart handles 0, 1, flat, and 25 candles safely',
      (tester) async {
    // 0 candles
    await tester.pumpWidget(wrap(const VnCandlestickChart(candles: [])));
    expect(find.text('Chưa có dữ liệu nến'), findsOneWidget);

    // 1 flat candle (high == low == open == close)
    final t0 = DateTime.utc(2026, 6, 1);
    await tester.pumpWidget(
      wrap(
        VnCandlestickChart(
          candles: [
            StockCandle(
              time: t0,
              open: 50000,
              high: 50000,
              low: 50000,
              close: 50000,
              volume: 100000,
            ),
          ],
          referencePrice: 50000,
          avgCostPrice: 48000,
          showMa20: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 25 mixed candles (MA20 active)
    final many = List.generate(25, (i) {
      final base = 45000.0 + i * 250;
      return StockCandle(
        time: t0.add(Duration(days: i)),
        open: base,
        high: base + 600,
        low: base - 400,
        close: i.isEven ? base + 350 : base - 200,
        volume: 500000.0 + i * 15000,
      );
    });
    await tester.pumpWidget(
      wrap(
        VnCandlestickChart(
          candles: many,
          referencePrice: 48000,
          avgCostPrice: 46500,
          showMa20: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Scrub across chart to ensure crosshair tooltip renders cleanly
    final chartBox = tester.getRect(find.byType(VnCandlestickChart));
    await tester.tapAt(chartBox.center);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

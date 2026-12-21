import 'package:budget/v2_data/stocks/entrade_market_provider.dart';
import 'package:budget/v2_data/stocks/vci_market_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Market provider JSON parsing', () {
    test('parses VCI getAll symbols list', () {
      final parsed = VciMarketDataProvider.parseAllSymbolsJson([
        {
          'symbol': 'FPT',
          'organName': 'CTCP FPT',
          'organShortName': 'FPT Corp',
          'enOrganName': 'FPT Corporation',
          'board': 'HSX',
          'type': 'STOCK',
          'icbCode2': '9500',
        },
      ]);
      expect(parsed.length, 1);
      expect(parsed.first.symbol, 'FPT');
      expect(parsed.first.board, 'HSX');
      expect(parsed.first.stockType, 'STOCK');
    });

    test('parses VCI getList quotes in exact VND (multiplier = 1)', () {
      final fetchedAt = DateTime.utc(2026, 12, 21, 8, 0);
      final parsed = VciMarketDataProvider.parseQuotesListJson(
        [
          {
            'listingInfo': {
              'symbol': 'FPT',
              'ceiling': 50300,
              'floor': 43800,
              'refPrice': 47050,
            },
            'matchPrice': {
              'symbol': 'FPT',
              'matchPrice': 48500,
              'referencePrice': 47050,
              'ceilingPrice': 50300,
              'floorPrice': 43800,
              'openPrice': 47100,
              'highest': 48900,
              'lowest': 47000,
              'accumulatedVolume': 2500000,
              'accumulatedValue': 120000,
              'foreignBuyVolume': 300000,
              'foreignSellVolume': 100000,
              'session': 'LO',
            },
          },
        ],
        fetchedAt: fetchedAt,
      );
      expect(parsed.length, 1);
      final q = parsed.first;
      expect(q.symbol, 'FPT');
      expect(q.price, 48500);
      expect(q.refPrice, 47050);
      expect(q.ceilingPrice, 50300);
      expect(q.floorPrice, 43800);
      expect(q.change, 1450);
      expect(q.source, 'vci');
    });

    test('normalizes Entrade stock prices x1000 and keeps index points x1', () {
      final stockCandles = EntradeMarketDataProvider.parseOhlcvJson(
        {
          't': [1750000000, 1750086400],
          'o': [46.5, 47.0],
          'h': [47.2, 47.5],
          'l': [46.2, 46.8],
          'c': [47.05, 47.3],
          'v': [1000000, 1200000],
        },
        isIndex: false,
      );
      expect(stockCandles.length, 2);
      expect(stockCandles.first.close, closeTo(47050, 0.01));
      expect(stockCandles.last.high, closeTo(47500, 0.01));

      final indexCandles = EntradeMarketDataProvider.parseOhlcvJson(
        {
          't': [1750000000],
          'o': [1610.5],
          'h': [1620.0],
          'l': [1605.2],
          'c': [1618.66],
          'v': [500000000],
        },
        isIndex: true,
      );
      expect(indexCandles.length, 1);
      expect(indexCandles.first.close, closeTo(1618.66, 0.001));
    });
  });
}

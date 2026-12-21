import 'dart:convert';

import 'package:http/http.dart' as http;

import 'stock_market_models.dart';
import 'stock_market_provider.dart';

/// Secondary keyless Vietnam market provider backed by DNSE/Entrade public
/// chart API (`services.entrade.com.vn/chart-api/v2/ohlcs/`).
///
/// IMPORTANT unit normalization verified live on 2026-12-21:
/// - **Stocks** (`/ohlcs/stock`): returned in **thousands of VND** (e.g. `47.05`
///   = `47,050 VND`) -> multiplied by **1000.0** here!
/// - **Indices** (`/ohlcs/index`): returned in **raw index points** -> **1.0**!
class EntradeMarketDataProvider implements StockMarketDataProvider {
  static const String _baseUrl = 'https://services.entrade.com.vn/chart-api/v2/ohlcs';
  static const Duration _timeout = Duration(seconds: 8);

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    'Accept': 'application/json',
    'Origin': 'https://www.dnse.com.vn',
    'Referer': 'https://www.dnse.com.vn/',
  };

  final http.Client _client;
  final DateTime Function() _now;

  EntradeMarketDataProvider({
    http.Client? client,
    DateTime Function()? now,
  })  : _client = client ?? http.Client(),
        _now = now ?? (() => DateTime.now().toUtc());

  @override
  String get id => 'entrade';

  @override
  bool get supportsSymbolListing => false;

  @override
  Future<List<StockSymbolInfo>> fetchAllSymbols() async => const [];

  @override
  Future<List<StockQuote>> fetchQuotes(List<String> symbols) async {
    final out = <StockQuote>[];
    final fetchedAt = _now().toUtc();
    for (final raw in symbols) {
      final sym = raw.trim().toUpperCase();
      if (sym.isEmpty) continue;
      final candles = await fetchCandles(
        symbol: sym,
        isIndex: false,
        range: StockChartRange.m1,
      );
      if (candles.isEmpty) continue;
      final last = candles.last;
      final prev = candles.length >= 2 ? candles[candles.length - 2] : last;
      final ref = prev.close;
      final change = last.close - ref;
      final pct = ref > 0 ? (change / ref) * 100.0 : 0.0;
      out.add(
        StockQuote(
          symbol: sym,
          isIndex: false,
          price: last.close,
          refPrice: ref,
          openPrice: last.open,
          highPrice: last.high,
          lowPrice: last.low,
          change: change,
          changePct: pct,
          volume: last.volume.round(),
          source: id,
          marketTime: last.time,
          fetchedAt: fetchedAt,
        ),
      );
    }
    return out;
  }

  @override
  Future<StockQuote?> fetchIndexQuote(MarketIndexCode index) async {
    final candles = await fetchCandles(
      symbol: index.entradeSymbol,
      isIndex: true,
      range: StockChartRange.m1,
    );
    if (candles.isEmpty) return null;
    final last = candles.last;
    final prev = candles.length >= 2 ? candles[candles.length - 2] : last;
    final ref = prev.close;
    final change = last.close - ref;
    final pct = ref > 0 ? (change / ref) * 100.0 : 0.0;
    return StockQuote(
      symbol: index.cacheSymbol,
      isIndex: true,
      price: last.close,
      refPrice: ref,
      openPrice: last.open,
      highPrice: last.high,
      lowPrice: last.low,
      change: change,
      changePct: pct,
      volume: last.volume.round(),
      source: id,
      marketTime: last.time,
      fetchedAt: _now().toUtc(),
    );
  }

  @override
  Future<List<StockCandle>> fetchCandles({
    required String symbol,
    required bool isIndex,
    required StockChartRange range,
  }) async {
    final mappedSymbol = isIndex
        ? (MarketIndexCode.fromCacheSymbol(symbol)?.entradeSymbol ?? symbol)
        : symbol.trim().toUpperCase();
    final nowSec = _now().toUtc().millisecondsSinceEpoch ~/ 1000 + 3600;
    final fromSec = nowSec - (range.daysBack * 86400);
    final path = isIndex ? 'index' : 'stock';
    final uri = Uri.parse(
      '$_baseUrl/$path?from=$fromSec&to=$nowSec&symbol=$mappedSymbol&resolution=${range.entradeRes}',
    );
    final resp = await _client.get(uri, headers: _headers).timeout(_timeout);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw MarketProviderException(
        providerId: id,
        statusCode: resp.statusCode,
        message: 'HTTP ${resp.statusCode}',
      );
    }
    final decoded = jsonDecode(resp.body);
    return parseOhlcvJson(decoded, isIndex: isIndex);
  }

  static List<StockCandle> parseOhlcvJson(
    dynamic decoded, {
    required bool isIndex,
  }) {
    if (decoded is! Map) return const [];
    final tList = decoded['t'] as List? ?? const [];
    final oList = decoded['o'] as List? ?? const [];
    final hList = decoded['h'] as List? ?? const [];
    final lList = decoded['l'] as List? ?? const [];
    final cList = decoded['c'] as List? ?? const [];
    final vList = decoded['v'] as List? ?? const [];

    // Stocks from Entrade are quoted in thousands of VND (e.g. 47.05 => 47,050).
    // Indices are raw points (e.g. 1618.66).
    final multiplier = isIndex ? 1.0 : 1000.0;
    final len = [
      tList.length,
      oList.length,
      hList.length,
      lList.length,
      cList.length,
    ].reduce((a, b) => a < b ? a : b);

    final out = <StockCandle>[];
    for (var i = 0; i < len; i++) {
      final tSec = (tList[i] as num?)?.toInt();
      if (tSec == null || tSec <= 0) continue;
      final close = ((cList[i] as num?)?.toDouble() ?? 0.0) * multiplier;
      if (close <= 0) continue;
      out.add(
        StockCandle(
          time: DateTime.fromMillisecondsSinceEpoch(tSec * 1000, isUtc: true),
          open: ((oList[i] as num?)?.toDouble() ?? 0.0) * multiplier,
          high: ((hList[i] as num?)?.toDouble() ?? 0.0) * multiplier,
          low: ((lList[i] as num?)?.toDouble() ?? 0.0) * multiplier,
          close: close,
          volume: i < vList.length ? ((vList[i] as num?)?.toDouble() ?? 0.0) : 0.0,
        ),
      );
    }
    out.sort((a, b) => a.time.compareTo(b.time));
    return out;
  }
}

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'stock_market_models.dart';
import 'stock_market_provider.dart';

/// Primary keyless Vietnam stock market provider powered by Vietcap public
/// trading endpoints (`trading.vietcap.com.vn/api/`).
/// Live-verified on 2026-12-21: returns exact VND prices (multiplier = 1).
class VciMarketDataProvider implements StockMarketDataProvider {
  static const String _baseUrl = 'https://trading.vietcap.com.vn/api';
  static const Duration _timeout = Duration(seconds: 8);
  static const int _batchSize = 50;

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    'Accept': 'application/json, text/plain, */*',
    'Content-Type': 'application/json',
    'Origin': 'https://trading.vietcap.com.vn/',
    'Referer': 'https://trading.vietcap.com.vn/',
  };

  final http.Client _client;
  final DateTime Function() _now;

  VciMarketDataProvider({
    http.Client? client,
    DateTime Function()? now,
  })  : _client = client ?? http.Client(),
        _now = now ?? (() => DateTime.now().toUtc());

  @override
  String get id => 'vci';

  @override
  bool get supportsSymbolListing => true;

  @override
  Future<List<StockSymbolInfo>> fetchAllSymbols() async {
    final uri = Uri.parse('$_baseUrl/price/symbols/getAll');
    final resp = await _client.get(uri, headers: _headers).timeout(_timeout);
    _throwIfBad(resp);
    final decoded = jsonDecode(resp.body);
    return parseAllSymbolsJson(decoded);
  }

  @override
  Future<List<StockQuote>> fetchQuotes(List<String> symbols) async {
    final unique = symbols
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (unique.isEmpty) return const [];

    final out = <StockQuote>[];
    final fetchedAt = _now().toUtc();
    for (var i = 0; i < unique.length; i += _batchSize) {
      final chunk = unique.sublist(
        i,
        i + _batchSize > unique.length ? unique.length : i + _batchSize,
      );
      final uri = Uri.parse('$_baseUrl/price/symbols/getList');
      final resp = await _client
          .post(
            uri,
            headers: _headers,
            body: jsonEncode({'symbols': chunk}),
          )
          .timeout(_timeout);
      _throwIfBad(resp);
      final decoded = jsonDecode(resp.body);
      out.addAll(parseQuotesListJson(decoded, fetchedAt: fetchedAt));
    }
    return out;
  }

  @override
  Future<StockQuote?> fetchIndexQuote(MarketIndexCode index) async {
    // VCI gap-chart requires one index symbol per request (multi-symbol returns []).
    final candles = await fetchCandles(
      symbol: index.vciSymbol,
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
      session: '',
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
        ? (MarketIndexCode.fromCacheSymbol(symbol)?.vciSymbol ?? symbol)
        : symbol.trim().toUpperCase();
    final toSec = _now().toUtc().millisecondsSinceEpoch ~/ 1000 + 3600;
    final uri = Uri.parse('$_baseUrl/chart/OHLCChart/gap-chart');
    final resp = await _client
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'timeFrame': range.vciTimeFrame,
            'symbols': [mappedSymbol],
            'to': toSec,
            'countBack': range.countBack,
          }),
        )
        .timeout(_timeout);
    _throwIfBad(resp);
    final decoded = jsonDecode(resp.body);
    return parseGapChartJson(decoded);
  }

  void _throwIfBad(http.Response resp) {
    if (resp.statusCode >= 200 && resp.statusCode < 300) return;
    throw MarketProviderException(
      providerId: id,
      statusCode: resp.statusCode,
      message: 'HTTP ${resp.statusCode}',
    );
  }

  static List<StockSymbolInfo> parseAllSymbolsJson(dynamic decoded) {
    if (decoded is! List) return const [];
    final out = <StockSymbolInfo>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final sym = (raw['symbol'] ?? '').toString().trim().toUpperCase();
      if (sym.isEmpty) continue;
      out.add(
        StockSymbolInfo(
          symbol: sym,
          organName: (raw['organName'] ?? sym).toString().trim(),
          organShortName: (raw['organShortName'] ?? '').toString().trim(),
          enOrganName: (raw['enOrganName'] ?? '').toString().trim(),
          board: (raw['board'] ?? 'HSX').toString().trim().toUpperCase(),
          stockType: (raw['type'] ?? 'STOCK').toString().trim().toUpperCase(),
          icbCode2: raw['icbCode2']?.toString(),
        ),
      );
    }
    return out;
  }

  static List<StockQuote> parseQuotesListJson(
    dynamic decoded, {
    required DateTime fetchedAt,
  }) {
    if (decoded is! List) return const [];
    final out = <StockQuote>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final listing =
          raw['listingInfo'] is Map ? raw['listingInfo'] as Map : const {};
      final match =
          raw['matchPrice'] is Map ? raw['matchPrice'] as Map : const {};
      final sym = (match['symbol'] ?? listing['symbol'] ?? '')
          .toString()
          .trim()
          .toUpperCase();
      if (sym.isEmpty) continue;

      final ref = _toDouble(match['referencePrice']) > 0
          ? _toDouble(match['referencePrice'])
          : _toDouble(listing['refPrice']);
      final rawMatchPrice = _toDouble(match['matchPrice']);
      // Outside continuous trading before first match, fall back to reference price.
      final effectivePrice = rawMatchPrice > 0 ? rawMatchPrice : ref;
      if (effectivePrice <= 0) continue;

      final ceiling = _toDouble(match['ceilingPrice']) > 0
          ? _toDouble(match['ceilingPrice'])
          : _toDouble(listing['ceiling']);
      final floor = _toDouble(match['floorPrice']) > 0
          ? _toDouble(match['floorPrice'])
          : _toDouble(listing['floor']);
      final change = ref > 0 ? effectivePrice - ref : 0.0;
      final changePct = ref > 0 ? (change / ref) * 100.0 : 0.0;
      final rawTime = match['time']?.toString() ?? listing['receivedTime']?.toString();

      out.add(
        StockQuote(
          symbol: sym,
          isIndex: false,
          price: effectivePrice,
          refPrice: ref,
          ceilingPrice: ceiling,
          floorPrice: floor,
          openPrice: _toDouble(match['openPrice']),
          highPrice: _toDouble(match['highest']),
          lowPrice: _toDouble(match['lowest']),
          change: change,
          changePct: changePct,
          volume: _toDouble(match['accumulatedVolume']).round(),
          valueMillionVnd: _toDouble(match['accumulatedValue']),
          foreignBuyVolume: _toDouble(match['foreignBuyVolume']),
          foreignSellVolume: _toDouble(match['foreignSellVolume']),
          session: (match['session'] ?? '').toString().trim(),
          source: 'vci',
          marketTime: rawTime != null ? DateTime.tryParse(rawTime)?.toUtc() : null,
          fetchedAt: fetchedAt,
        ),
      );
    }
    return out;
  }

  static List<StockCandle> parseGapChartJson(dynamic decoded) {
    if (decoded is! List || decoded.isEmpty || decoded.first is! Map) {
      return const [];
    }
    final obj = decoded.first as Map;
    final tList = obj['t'] as List? ?? const [];
    final oList = obj['o'] as List? ?? const [];
    final hList = obj['h'] as List? ?? const [];
    final lList = obj['l'] as List? ?? const [];
    final cList = obj['c'] as List? ?? const [];
    final vList = obj['v'] as List? ?? const [];

    final len = [
      tList.length,
      oList.length,
      hList.length,
      lList.length,
      cList.length,
    ].reduce((a, b) => a < b ? a : b);

    final out = <StockCandle>[];
    for (var i = 0; i < len; i++) {
      final tSec = int.tryParse(tList[i].toString()) ??
          (tList[i] is num ? (tList[i] as num).toInt() : null);
      if (tSec == null || tSec <= 0) continue;
      final close = _toDouble(cList[i]);
      if (close <= 0) continue;
      out.add(
        StockCandle(
          time: DateTime.fromMillisecondsSinceEpoch(tSec * 1000, isUtc: true),
          open: _toDouble(oList[i]),
          high: _toDouble(hList[i]),
          low: _toDouble(lList[i]),
          close: close,
          volume: i < vList.length ? _toDouble(vList[i]) : 0.0,
        ),
      );
    }
    out.sort((a, b) => a.time.compareTo(b.time));
    return out;
  }

  static double _toDouble(dynamic raw) {
    if (raw == null) return 0.0;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString()) ?? 0.0;
  }
}

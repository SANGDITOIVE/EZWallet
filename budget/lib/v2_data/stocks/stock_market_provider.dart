import 'stock_market_models.dart';

class MarketProviderException implements Exception {
  final String providerId;
  final int? statusCode;
  final String message;

  const MarketProviderException({
    required this.providerId,
    this.statusCode,
    required this.message,
  });

  bool get isRateLimited => statusCode == 429;
  bool get isWafBlocked => statusCode == 403 || statusCode == 503;

  @override
  String toString() =>
      'MarketProviderException($providerId, status=$statusCode): $message';
}

/// Pluggable market data source contract.
/// Enables seamless fallback (`VCI -> Entrade -> SQLite cache`) and optional
/// future BYOK official Open API adapters (DNSE/SSI/TCBS/FHSC).
abstract class StockMarketDataProvider {
  String get id;

  bool get supportsSymbolListing;

  Future<List<StockSymbolInfo>> fetchAllSymbols();

  Future<List<StockQuote>> fetchQuotes(List<String> symbols);

  Future<StockQuote?> fetchIndexQuote(MarketIndexCode index);

  Future<List<StockCandle>> fetchCandles({
    required String symbol,
    required bool isIndex,
    required StockChartRange range,
  });
}

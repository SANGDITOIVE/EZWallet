import '../../v2_core/stocks/stock_accounting_engine.dart';

/// Major Vietnamese market indices supported on the Home Index Card.
enum MarketIndexCode {
  vnindex(
    cacheSymbol: 'VNINDEX',
    displayLabel: 'VN-Index',
    vciSymbol: 'VNINDEX',
    entradeSymbol: 'VNINDEX',
  ),
  vn30(
    cacheSymbol: 'VN30',
    displayLabel: 'VN30',
    vciSymbol: 'VN30',
    entradeSymbol: 'VN30',
  ),
  hnx(
    cacheSymbol: 'HNX',
    displayLabel: 'HNX-Index',
    vciSymbol: 'HNXIndex',
    entradeSymbol: 'HNX',
  ),
  upcom(
    cacheSymbol: 'UPCOM',
    displayLabel: 'UPCOM',
    vciSymbol: 'HNXUpcomIndex',
    entradeSymbol: 'UPCOM',
  );

  final String cacheSymbol;
  final String displayLabel;
  final String vciSymbol;
  final String entradeSymbol;

  const MarketIndexCode({
    required this.cacheSymbol,
    required this.displayLabel,
    required this.vciSymbol,
    required this.entradeSymbol,
  });

  static MarketIndexCode? fromCacheSymbol(String? raw) {
    final upper = (raw ?? '').trim().toUpperCase();
    for (final v in values) {
      if (v.cacheSymbol == upper) return v;
    }
    return null;
  }
}

enum StockChartRange {
  d1(label: '1D', cacheResolution: '5m', vciTimeFrame: 'ONE_MINUTE', entradeRes: '5', countBack: 80, daysBack: 1),
  w1(label: '1W', cacheResolution: '1H', vciTimeFrame: 'ONE_HOUR', entradeRes: '60', countBack: 40, daysBack: 8),
  m1(label: '1M', cacheResolution: '1D_1M', vciTimeFrame: 'ONE_DAY', entradeRes: '1D', countBack: 26, daysBack: 35),
  m3(label: '3M', cacheResolution: '1D_3M', vciTimeFrame: 'ONE_DAY', entradeRes: '1D', countBack: 68, daysBack: 98),
  m6(label: '6M', cacheResolution: '1D_6M', vciTimeFrame: 'ONE_DAY', entradeRes: '1D', countBack: 132, daysBack: 190),
  y1(label: '1Y', cacheResolution: '1D_1Y', vciTimeFrame: 'ONE_DAY', entradeRes: '1D', countBack: 260, daysBack: 380);

  final String label;
  final String cacheResolution;
  final String vciTimeFrame;
  final String entradeRes;
  final int countBack;
  final int daysBack;

  const StockChartRange({
    required this.label,
    required this.cacheResolution,
    required this.vciTimeFrame,
    required this.entradeRes,
    required this.countBack,
    required this.daysBack,
  });
}

class StockSymbolInfo {
  final String symbol;
  final String organName;
  final String organShortName;
  final String enOrganName;
  final String board; // HSX | HNX | UPCOM
  final String stockType; // STOCK | ETF | CW | BOND
  final String? icbCode2;

  const StockSymbolInfo({
    required this.symbol,
    required this.organName,
    this.organShortName = '',
    this.enOrganName = '',
    required this.board,
    required this.stockType,
    this.icbCode2,
  });
}

/// Normalized quote (always VND for stocks, index points for indices).
class StockQuote {
  final String symbol;
  final bool isIndex;
  final double price;
  final double refPrice;
  final double ceilingPrice;
  final double floorPrice;
  final double openPrice;
  final double highPrice;
  final double lowPrice;
  final double change;
  final double changePct;
  final int volume;
  final double valueMillionVnd;
  final double foreignBuyVolume;
  final double foreignSellVolume;
  final String session;
  final String source;
  final DateTime? marketTime;
  final DateTime fetchedAt;

  const StockQuote({
    required this.symbol,
    required this.isIndex,
    required this.price,
    this.refPrice = 0,
    this.ceilingPrice = 0,
    this.floorPrice = 0,
    this.openPrice = 0,
    this.highPrice = 0,
    this.lowPrice = 0,
    this.change = 0,
    this.changePct = 0,
    this.volume = 0,
    this.valueMillionVnd = 0,
    this.foreignBuyVolume = 0,
    this.foreignSellVolume = 0,
    this.session = '',
    required this.source,
    this.marketTime,
    required this.fetchedAt,
  });

  StockQuoteSnapshot toSnapshot() => StockQuoteSnapshot(
        symbol: symbol,
        priceVnd: price,
        refPriceVnd: refPrice,
        ceilingPriceVnd: ceilingPrice,
        floorPriceVnd: floorPrice,
        changeVnd: change,
        changePct: changePct,
        source: source,
        fetchedAt: fetchedAt,
      );
}

class StockCandle {
  final DateTime time; // UTC
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  const StockCandle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  List<num> toCompactJson() => [
        time.toUtc().millisecondsSinceEpoch ~/ 1000,
        open,
        high,
        low,
        close,
        volume,
      ];

  factory StockCandle.fromCompactJson(List<dynamic> row) {
    final tSec = (row[0] as num).toInt();
    return StockCandle(
      time: DateTime.fromMillisecondsSinceEpoch(tSec * 1000, isUtc: true),
      open: (row[1] as num).toDouble(),
      high: (row[2] as num).toDouble(),
      low: (row[3] as num).toDouble(),
      close: (row[4] as num).toDouble(),
      volume: row.length > 5 ? (row[5] as num).toDouble() : 0.0,
    );
  }
}

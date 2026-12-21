import 'package:drift/drift.dart';

/// 1:1 extension metadata for securities/stock wallets.
/// Keeps Cashew's core `Wallets` table untouched so existing wallets and
/// queries stay 100% compatible. Presence of a non-deleted row marks a wallet
/// as `securities` (`regular` otherwise).
@DataClassName('WalletStockConfigEntry')
class WalletStockConfigs extends Table {
  TextColumn get walletPk => text()();
  TextColumn get accountType =>
      text().withDefault(const Constant('securities'))();
  TextColumn get brokerBrandId => text().nullable()();
  RealColumn get buyFeeRatePct => real().withDefault(const Constant(0.15))();
  RealColumn get sellFeeRatePct => real().withDefault(const Constant(0.15))();
  RealColumn get sellTaxRatePct => real().withDefault(const Constant(0.10))();
  RealColumn get dividendTaxRatePct =>
      real().withDefault(const Constant(5.0))();
  RealColumn get marginInterestRatePct =>
      real().withDefault(const Constant(12.0))();
  BoolColumn get excludeTradesFromSpending =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get countDividendAsIncome =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {walletPk};
}

/// Complete audit ledger of stock trades, dividends, adjustments, and margin events.
/// `side`: buy | sell | cash_dividend | stock_dividend | margin_borrow | margin_repay | margin_interest | adjust
@DataClassName('StockTradeEntry')
class StockTrades extends Table {
  TextColumn get id => text()();
  TextColumn get walletFk => text()();
  TextColumn get symbol => text()(); // '__MARGIN__' for margin events
  TextColumn get side => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  IntColumn get priceVnd => integer().withDefault(const Constant(0))();
  IntColumn get grossAmountVnd => integer().withDefault(const Constant(0))();
  IntColumn get feeVnd => integer().withDefault(const Constant(0))();
  IntColumn get taxVnd => integer().withDefault(const Constant(0))();
  BoolColumn get syncCash => boolean().withDefault(const Constant(true))();
  TextColumn get linkedTransactionFk => text().nullable()();
  DateTimeColumn get executedAt => dateTime()();
  DateTimeColumn get settleAt => dateTime().nullable()(); // T+2.5 (13:00 ICT on T+2)
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Cached master directory of Vietnamese listed symbols (HOSE/HNX/UPCOM).
/// Never synced to Google Drive; refreshed every 24h from free public API.
@DataClassName('StockSymbolCacheEntry')
class StockSymbolsCache extends Table {
  TextColumn get symbol => text()();
  TextColumn get organName => text()();
  TextColumn get organShortName => text().withDefault(const Constant(''))();
  TextColumn get enOrganName => text().withDefault(const Constant(''))();
  TextColumn get board => text()(); // HSX | HNX | UPCOM
  TextColumn get stockType => text()(); // STOCK | ETF | CW | BOND
  TextColumn get icbCode2 => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {symbol};
}

/// Latest quote snapshot cache per stock ticker or market index.
/// Guarantees offline / after-hours screens never fall back to 0đ.
@DataClassName('StockQuoteCacheEntry')
class StockQuotesCache extends Table {
  TextColumn get symbol => text()();
  BoolColumn get isIndex => boolean().withDefault(const Constant(false))();
  RealColumn get price => real()(); // VND for stocks, points for indices
  RealColumn get refPrice => real().withDefault(const Constant(0))();
  RealColumn get ceilingPrice => real().withDefault(const Constant(0))();
  RealColumn get floorPrice => real().withDefault(const Constant(0))();
  RealColumn get openPrice => real().withDefault(const Constant(0))();
  RealColumn get highPrice => real().withDefault(const Constant(0))();
  RealColumn get lowPrice => real().withDefault(const Constant(0))();
  RealColumn get change => real().withDefault(const Constant(0))();
  RealColumn get changePct => real().withDefault(const Constant(0))();
  IntColumn get volume => integer().withDefault(const Constant(0))();
  RealColumn get valueMillionVnd => real().withDefault(const Constant(0))();
  RealColumn get foreignBuyVolume => real().withDefault(const Constant(0))();
  RealColumn get foreignSellVolume => real().withDefault(const Constant(0))();
  TextColumn get session => text().withDefault(const Constant(''))();
  TextColumn get source => text()(); // vci | entrade
  DateTimeColumn get marketTime => dateTime().nullable()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {symbol};
}

/// Cached OHLCV candle series keyed by `{symbol}|{resolution}`.
@DataClassName('StockOhlcvCacheEntry')
class StockOhlcvCache extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get symbol => text()();
  TextColumn get resolution => text()(); // 5m | 1H | 1D
  TextColumn get candlesJson => text()();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

/// Daily historical snapshot per securities wallet so Net Worth trend charts
/// reflect stock market movements cleanly over time.
@DataClassName('PortfolioDailySnapshotEntry')
class PortfolioDailySnapshots extends Table {
  TextColumn get snapshotKey => text()(); // '{walletPk}|{yyyy-MM-dd}'
  TextColumn get walletPk => text()();
  TextColumn get dateIso => text()();
  IntColumn get cashVnd => integer()();
  IntColumn get stockMarketValueVnd => integer()();
  IntColumn get costBasisVnd => integer()();
  IntColumn get marginDebtVnd => integer()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {snapshotKey};
}

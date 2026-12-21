import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_data/stocks/stock_market_provider.dart';
import 'package:budget/v2_data/stocks/stock_market_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift_dev/api/migrations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';

import '../../generated_migrations/schema.dart';

class _FakeProvider implements StockMarketDataProvider {
  @override
  final String id;
  @override
  final bool supportsSymbolListing;
  int quoteCalls = 0;
  int indexCalls = 0;
  int candleCalls = 0;
  int symbolCalls = 0;
  MarketProviderException? errorToThrow;
  List<StockQuote> quotesToReturn;
  List<StockSymbolInfo> symbolsToReturn;
  List<StockCandle> candlesToReturn;
  StockQuote? indexQuoteToReturn;

  _FakeProvider({
    required this.id,
    this.supportsSymbolListing = false,
    this.errorToThrow,
    this.quotesToReturn = const [],
    this.symbolsToReturn = const [],
    this.candlesToReturn = const [],
    this.indexQuoteToReturn,
  });

  @override
  Future<List<StockSymbolInfo>> fetchAllSymbols() async {
    symbolCalls++;
    if (errorToThrow != null) throw errorToThrow!;
    return symbolsToReturn;
  }

  @override
  Future<List<StockCandle>> fetchCandles({
    required String symbol,
    required bool isIndex,
    required StockChartRange range,
  }) async {
    candleCalls++;
    if (errorToThrow != null) throw errorToThrow!;
    return candlesToReturn;
  }

  @override
  Future<StockQuote?> fetchIndexQuote(MarketIndexCode index) async {
    indexCalls++;
    if (errorToThrow != null) throw errorToThrow!;
    return indexQuoteToReturn;
  }

  @override
  Future<List<StockQuote>> fetchQuotes(List<String> symbols) async {
    quoteCalls++;
    if (errorToThrow != null) throw errorToThrow!;
    return quotesToReturn;
  }
}

void main() {
  setUpAll(() {
    if (Platform.isWindows) {
      final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
      if (winSqlite.existsSync()) {
        open.overrideFor(
          OperatingSystem.windows,
          () => DynamicLibrary.open(winSqlite.path),
        );
      }
    }
  });

  group('Drift v47 -> v48, StockDAO & StockMarketRepository', () {
    test('migrates v47 to v48 cleanly preserving wallets & transactions',
        () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(47);

      schema.rawDatabase.execute(
        "INSERT INTO wallets (wallet_pk, name, date_created, \"order\", currency, decimals) "
        "VALUES ('sec_vps', 'VPS SmartOne', 1700000000, 0, 'vnd', 0)",
      );
      schema.rawDatabase.execute(
        "INSERT INTO transactions (transaction_pk, name, amount, note, category_fk, wallet_fk, date_created, income, paid, skip_paid) "
        "VALUES ('tx_cash', 'Nạp tiền CK', 100000000.0, '', '0', 'sec_vps', 1700000000, 1, 1, 0)",
      );

      final db = FinanceDatabase(schema.newConnection());
      await db.customSelect('SELECT 1').get();

      final tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
          .get();
      final names = tables.map((r) => r.read<String>('name')).toSet();
      expect(
        names,
        containsAll([
          'wallet_stock_configs',
          'stock_trades',
          'stock_symbols_cache',
          'stock_quotes_cache',
          'stock_ohlcv_cache',
          'portfolio_daily_snapshots',
        ]),
      );

      expect((await db.select(db.wallets).get()).single.walletPk, 'sec_vps');
      expect((await db.select(db.transactions).get()).single.amount, 100000000.0);

      // Upsert config & trade atomically with synced cash leg
      const cfg = StockWalletConfigModel(
        walletPk: 'sec_vps',
        brokerBrandId: 'vps',
      );
      await db.upsertWalletStockConfig(cfg);
      final t1 = VnTradingCalendar.fromIctWallClock(2026, 6, 8, 10, 0);
      final saved = await db.saveStockTradeWithOptionalCashTx(
        config: cfg,
        trade: StockTradeRecord(
          id: 'tr_1',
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
        ),
      );
      expect(saved.linkedTransactionFk, isNotNull);
      expect(saved.settleAt, isNotNull);

      final cashBal = await db.getCashBalanceVndForWallet('sec_vps');
      expect(cashBal, 100000000 - 10015000);

      // Cascade delete removes linked cash leg and restores cash balance
      await db.deleteStockTradeCascade('tr_1');
      expect(await db.getCashBalanceVndForWallet('sec_vps'), 100000000);
      expect(await db.getAllActiveStockTrades(walletPk: 'sec_vps'), isEmpty);

      // Repository fallback: VCI 429 -> cooldown 60s -> Entrade -> SQLite cache
      var clock = DateTime.utc(2026, 6, 10, 3, 0); // 10:00 ICT trading hours
      final vci = _FakeProvider(
        id: 'vci',
        errorToThrow: const MarketProviderException(
          providerId: 'vci',
          statusCode: 429,
          message: 'Too many requests',
        ),
      );
      final entrade = _FakeProvider(
        id: 'entrade',
        quotesToReturn: [
          StockQuote(
            symbol: 'FPT',
            isIndex: false,
            price: 123000,
            refPrice: 120000,
            source: 'entrade',
            fetchedAt: clock,
          ),
        ],
      );
      final repo = StockMarketRepository(
        db: db,
        providers: [vci, entrade],
        now: () => clock,
      );

      final q1 = await repo.refreshQuotes(['FPT'], force: true);
      expect(q1['FPT']?.price, 123000);
      expect(q1['FPT']?.source, 'entrade');
      expect(repo.isCoolingDown('vci'), isTrue);
      expect(vci.quoteCalls, 1);

      // Advance 10s: VCI is still cooling down (60s), so VCI is skipped.
      clock = clock.add(const Duration(seconds: 10));
      entrade.errorToThrow = const MarketProviderException(
        providerId: 'entrade',
        statusCode: 403,
        message: 'WAF blocked',
      );
      final q2 = await repo.refreshQuotes(['FPT'], force: true);
      expect(vci.quoteCalls, 1); // skipped during cooldown
      expect(repo.isCoolingDown('entrade'), isTrue); // 300s cooldown
      // Offline / all providers down => SQLite stale cache preserved (never 0đ!)
      expect(q2['FPT']?.price, 123000);

      // Vietnamese diacritic-insensitive offline symbol search + real count
      final symProvider = _FakeProvider(
        id: 'sym',
        supportsSymbolListing: true,
        symbolsToReturn: const [
          StockSymbolInfo(
            symbol: 'HPG',
            organName: 'Tập đoàn Hòa Phát',
            organShortName: 'Hòa Phát',
            enOrganName: 'Hoa Phat Group',
            board: 'HSX',
            stockType: 'STOCK',
          ),
          StockSymbolInfo(
            symbol: 'VCB',
            organName: 'Ngân hàng Ngoại thương Việt Nam',
            organShortName: 'Vietcombank',
            enOrganName: 'Vietcombank',
            board: 'HSX',
            stockType: 'STOCK',
          ),
          StockSymbolInfo(
            symbol: 'DXG',
            organName: 'Tập đoàn Đất Xanh',
            organShortName: 'Đất Xanh',
            enOrganName: 'Dat Xanh Group',
            board: 'HSX',
            stockType: 'STOCK',
          ),
        ],
      );
      final symRepo = StockMarketRepository(
        db: db,
        providers: [symProvider],
        now: () => clock,
      );
      expect(await symRepo.ensureSymbolsSynced(), 3);
      // Cached second call still returns REAL total count (3, not 1!)
      expect(await symRepo.ensureSymbolsSynced(), 3);
      expect(symProvider.symbolCalls, 1);

      expect(
        (await db.searchStockSymbolsOffline('hoa phat')).first.symbol,
        'HPG',
      );
      expect(
        (await db.searchStockSymbolsOffline('dat xanh')).first.symbol,
        'DXG',
      );
      expect(
        (await db.searchStockSymbolsOffline('ngan hang')).first.symbol,
        'VCB',
      );

      // Per-channel 5s debounce for refreshIndices + getCandles fallback
      final cVci = _FakeProvider(
        id: 'vci',
        errorToThrow: const MarketProviderException(
          providerId: 'vci',
          statusCode: 503,
          message: 'Unavailable',
        ),
      );
      final cEntrade = _FakeProvider(
        id: 'entrade',
        indexQuoteToReturn: StockQuote(
          symbol: 'VNINDEX',
          isIndex: true,
          price: 1620.5,
          refPrice: 1615.0,
          source: 'entrade',
          fetchedAt: clock,
        ),
        candlesToReturn: [
          StockCandle(
            time: clock,
            open: 1615,
            high: 1625,
            low: 1610,
            close: 1620.5,
            volume: 1000000,
          ),
        ],
      );
      final repo2 = StockMarketRepository(
        db: db,
        providers: [cVci, cEntrade],
        now: () => clock,
      );
      // Simultaneous quotes + indices force refresh must NOT block indices!
      final idxRes = await repo2.refreshIndices(
        const [MarketIndexCode.vnindex],
        force: true,
      );
      expect(idxRes['VNINDEX']?.price, 1620.5);
      // Immediate second forced call within 5s is debounced
      await repo2.refreshIndices(
        const [MarketIndexCode.vnindex],
        force: true,
      );
      expect(cEntrade.indexCalls, 1);

      final candleRes = await repo2.getCandles(
        symbol: 'VNINDEX',
        isIndex: true,
        range: StockChartRange.m1,
        force: true,
      );
      expect(candleRes.source, 'entrade');
      expect(candleRes.candles.single.close, 1620.5);

      // Offline fallback returns cached candles
      cEntrade.errorToThrow = const MarketProviderException(
        providerId: 'entrade',
        statusCode: 500,
        message: 'Down',
      );
      final cachedCandles = await repo2.getCandles(
        symbol: 'VNINDEX',
        isIndex: true,
        range: StockChartRange.m1,
        force: true,
      );
      expect(cachedCandles.candles.single.close, 1620.5);

      // Verify ETF search (empty query includes ETFs, 'etf' keyword, EF1VFVN30 alias)
      await db.into(db.stockSymbolsCache).insertOnConflictUpdate(
            StockSymbolsCacheCompanion.insert(
              symbol: 'E1VFVN30',
              organName: 'Quỹ ETF DCVFMVN30',
              organShortName: const Value('ETF VN30'),
              enOrganName: const Value('DCVFMVN30 ETF'),
              board: 'HSX',
              stockType: 'ETF',
              updatedAt: clock,
            ),
          );
      final emptyRes = await db.searchStockSymbolsOffline('');
      expect(emptyRes.any((e) => e.symbol == 'E1VFVN30'), isTrue);
      final etfKeywordRes = await db.searchStockSymbolsOffline('etf');
      expect(etfKeywordRes.any((e) => e.symbol == 'E1VFVN30'), isTrue);
      final aliasRes = await db.searchStockSymbolsOffline('EF1VFVN30');
      expect(aliasRes.first.symbol, 'E1VFVN30');

      await db.close();
    });
  });
}

import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_data/stocks/stock_market_models.dart';
import 'package:budget/v2_data/stocks/stock_market_provider.dart';
import 'package:budget/v2_data/stocks/stock_market_repository.dart';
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
  MarketProviderException? errorToThrow;
  List<StockQuote> quotesToReturn;

  _FakeProvider({
    required this.id,
    this.errorToThrow,
    this.quotesToReturn = const [],
  }) : supportsSymbolListing = false;

  @override
  Future<List<StockSymbolInfo>> fetchAllSymbols() async => const [];

  @override
  Future<List<StockCandle>> fetchCandles({
    required String symbol,
    required bool isIndex,
    required StockChartRange range,
  }) async =>
      const [];

  @override
  Future<StockQuote?> fetchIndexQuote(MarketIndexCode index) async => null;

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

      await db.close();
    });
  });
}

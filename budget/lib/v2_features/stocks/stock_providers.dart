import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/demoModeManager.dart';
import '../../database/tables.dart';
import '../../struct/settings.dart';
import '../../v2_core/stocks/stock_accounting_engine.dart';
import '../../v2_core/stocks/vn_trading_calendar.dart';
import '../../v2_data/db/v2_db_provider.dart';
import '../../v2_data/stocks/entrade_market_provider.dart';
import '../../v2_data/stocks/stock_dao.dart';
import '../../v2_data/stocks/stock_market_models.dart';
import '../../v2_data/stocks/stock_market_provider.dart';
import '../../v2_data/stocks/stock_market_repository.dart';
import '../../v2_data/stocks/vci_market_provider.dart';

/// Shared market repository (VCI primary -> Entrade fallback -> SQLite cache).
final stockMarketRepositoryProvider = Provider<StockMarketRepository?>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return null;
  return StockMarketRepository(
    db: db,
    providers: <StockMarketDataProvider>[
      VciMarketDataProvider(),
      EntradeMarketDataProvider(),
    ],
  );
});

final walletStockConfigsProvider =
    StreamProvider<Map<String, WalletStockConfigEntry>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return Stream.value(const {});
  return db.watchSecuritiesConfigsMap();
});

final allStockTradesProvider = StreamProvider<List<StockTradeEntry>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return Stream.value(const []);
  return db.watchStockTrades();
});

final stockQuotesMapProvider =
    StreamProvider<Map<String, StockQuoteCacheEntry>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return Stream.value(const {});
  return db.watchStockQuotesMap();
});

final allWalletsStreamForStocksProvider =
    StreamProvider<List<TransactionWallet>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return Stream.value(const []);
  return (db.select(db.wallets)..orderBy([(w) => OrderingTerm.asc(w.order)]))
      .watch();
});

/// Watches cash balance in VND (`SUM(amount) WHERE paid=1`) per walletPk.
final walletCashBalancesVndProvider = StreamProvider<Map<String, int>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) return Stream.value(const {});
  return (db.select(db.transactions)..where((t) => t.paid.equals(true)))
      .watch()
      .map((rows) {
    final map = <String, double>{};
    for (final tx in rows) {
      map[tx.walletFk] = (map[tx.walletFk] ?? 0.0) + tx.amount;
    }
    return map.map((k, v) => MapEntry(k, v.round()));
  });
});

class PortfolioValuationState {
  final Map<String, WalletPortfolioSummary> byWalletPk;
  final WalletPortfolioSummary consolidated;
  final Map<String, StockQuoteCacheEntry> quotes;
  final Map<String, WalletStockConfigEntry> configs;

  const PortfolioValuationState({
    required this.byWalletPk,
    required this.consolidated,
    required this.quotes,
    required this.configs,
  });

  bool get hasSecuritiesWallets => configs.isNotEmpty;

  /// Extra non-cash Net Worth contribution (`stockMarketValue - marginDebt`)
  /// for the provided wallet scope (`null` => all securities wallets).
  double nonCashDeltaForWallets(Set<String>? walletPks) {
    var total = 0.0;
    for (final entry in byWalletPk.entries) {
      if (walletPks != null && !walletPks.contains(entry.key)) continue;
      total += entry.value.netWorthNonCashDeltaVnd.toDouble();
    }
    return total;
  }

  static final empty = PortfolioValuationState(
    byWalletPk: const {},
    consolidated: StockAccountingEngine.consolidate(const []),
    quotes: const {},
    configs: const {},
  );
}

const String kHiddenStockTradeIdsSettingKey = 'hiddenStockTradeIds';

Set<String> _readHiddenStockTradeIdsFromSettings() {
  try {
    final raw = appStateSettings[kHiddenStockTradeIdsSettingKey];
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet();
    }
  } catch (_) {}
  return <String>{};
}

/// Persisted set of stock trade IDs soft-hidden from Sổ lệnh and excluded
/// from Overview P&L / dividends / margin interest while keeping cash balance
/// and share holdings unchanged.
final hiddenStockTradeIdsProvider = StateProvider<Set<String>>((ref) {
  return _readHiddenStockTradeIdsFromSettings();
});

Future<void> hideStockTradeFromLedger(WidgetRef ref, String tradeId) async {
  final current = Set<String>.from(ref.read(hiddenStockTradeIdsProvider));
  if (!current.add(tradeId)) return;
  ref.read(hiddenStockTradeIdsProvider.notifier).state = current;
  await updateSettings(
    kHiddenStockTradeIdsSettingKey,
    current.toList(growable: false),
    updateGlobalState: false,
  );
}

final portfolioValuationProvider = Provider<PortfolioValuationState>((ref) {
  final configs = ref.watch(walletStockConfigsProvider).valueOrNull ?? const {};
  if (configs.isEmpty) return PortfolioValuationState.empty;

  final trades = ref.watch(allStockTradesProvider).valueOrNull ?? const [];
  final hiddenIds = ref.watch(hiddenStockTradeIdsProvider);
  final quotesRows = ref.watch(stockQuotesMapProvider).valueOrNull ?? const {};
  final cashByWallet =
      ref.watch(walletCashBalancesVndProvider).valueOrNull ?? const {};

  final quoteSnapshots = {
    for (final e in quotesRows.entries)
      e.key: StockDatabaseDao.quoteEntryToSnapshot(e.value),
  };

  final tradesByWallet = <String, List<StockTradeRecord>>{};
  for (final row in trades) {
    if (row.deleted) continue;
    tradesByWallet
        .putIfAbsent(row.walletFk, () => [])
        .add(StockDatabaseDao.tradeEntryToRecord(row));
  }

  final byWallet = <String, WalletPortfolioSummary>{};
  for (final entry in configs.entries) {
    final model = StockDatabaseDao.configEntryToModel(entry.value);
    byWallet[entry.key] = StockAccountingEngine.computeWalletSummary(
      config: model,
      cashVnd: cashByWallet[entry.key] ?? 0,
      trades: tradesByWallet[entry.key] ?? const [],
      quotesBySymbol: quoteSnapshots,
      hiddenPnlTradeIds: hiddenIds,
    );
  }

  return PortfolioValuationState(
    byWalletPk: byWallet,
    consolidated: StockAccountingEngine.consolidate(byWallet.values.toList()),
    quotes: quotesRows,
    configs: configs,
  );
});

class StockSyncState {
  final bool isRefreshing;
  final DateTime? lastSuccessAt;
  final String? lastError;

  const StockSyncState({
    this.isRefreshing = false,
    this.lastSuccessAt,
    this.lastError,
  });

  StockSyncState copyWith({
    bool? isRefreshing,
    DateTime? lastSuccessAt,
    String? lastError,
  }) {
    return StockSyncState(
      isRefreshing: isRefreshing ?? this.isRefreshing,
      lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
      lastError: lastError,
    );
  }
}

/// Manages lifecycle-driven market data refresh:
/// - Startup & `OnAppResume` refresh (respects cache TTL)
/// - Pull-to-refresh forced update (5s debounce)
/// - Gentle **30s polling** strictly during VN trading hours (Mon-Fri 09:00-15:05 ICT)
///   while the app is in foreground; cancelled immediately on pause.
class StockMarketSyncController extends StateNotifier<StockSyncState> {
  final Ref _ref;
  Timer? _pollingTimer;
  bool _isForeground = true;
  bool _inFlight = false;

  StockMarketSyncController(this._ref) : super(const StockSyncState());

  void onAppStarted() {
    _isForeground = true;
    unawaited(_syncSymbolsThenMarket(force: false));
    _ensurePollingTimer();
  }

  void onAppResumed() {
    _isForeground = true;
    unawaited(refreshAll(force: false));
    _ensurePollingTimer();
  }

  void onAppPaused() {
    _isForeground = false;
    _cancelPollingTimer();
  }

  void _ensurePollingTimer() {
    _cancelPollingTimer();
    if (!_isForeground) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_isForeground) {
        _cancelPollingTimer();
        return;
      }
      if (!VnTradingCalendar.isPollingActive(DateTime.now())) return;
      unawaited(refreshAll(force: false));
    });
  }

  void _cancelPollingTimer() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  List<MarketIndexCode> _enabledIndices() {
    try {
      final raw = appStateSettings['enabledMarketIndices'];
      if (raw is List && raw.isNotEmpty) {
        final parsed = raw
            .map((e) => MarketIndexCode.fromCacheSymbol(e.toString()))
            .whereType<MarketIndexCode>()
            .toList(growable: false);
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (_) {}
    return const [MarketIndexCode.vnindex];
  }

  Future<void> _syncSymbolsThenMarket({required bool force}) async {
    if (DemoModeManager.isActive) return;
    final repo = _ref.read(stockMarketRepositoryProvider);
    if (repo == null) return;
    unawaited(repo.ensureSymbolsSynced(force: false));
    await refreshAll(force: force);
  }

  Future<void> refreshAll({
    bool force = false,
    List<String> extraSymbols = const [],
  }) async {
    if (DemoModeManager.isActive) return;
    if (_inFlight) return;
    final repo = _ref.read(stockMarketRepositoryProvider);
    final db = _ref.read(v2DatabaseProvider);
    if (repo == null || db == null) return;

    _inFlight = true;
    state = state.copyWith(isRefreshing: true, lastError: null);
    try {
      final indices = _enabledIndices();
      final valuation = _ref.read(portfolioValuationProvider);
      final symbols = <String>{
        for (final h in valuation.consolidated.holdings) h.symbol,
        for (final s in extraSymbols) s.trim().toUpperCase(),
      }.where((s) => s.isNotEmpty && s != kStockMarginSymbol).toList();

      await Future.wait([
        repo.refreshIndices(indices, force: force),
        if (symbols.isNotEmpty) repo.refreshQuotes(symbols, force: force),
      ]);

      // Persist daily snapshots per securities wallet after quote refresh.
      final freshValuation = _ref.read(portfolioValuationProvider);
      for (final summary in freshValuation.byWalletPk.values) {
        await db.recordDailyPortfolioSnapshot(summary: summary);
      }

      if (mounted) {
        state = state.copyWith(
          isRefreshing: false,
          lastSuccessAt: DateTime.now().toUtc(),
          lastError: null,
        );
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isRefreshing: false,
          lastError: e.toString(),
        );
      }
    } finally {
      _inFlight = false;
    }
  }

  @override
  void dispose() {
    _cancelPollingTimer();
    super.dispose();
  }
}

final stockMarketSyncControllerProvider =
    StateNotifierProvider<StockMarketSyncController, StockSyncState>((ref) {
  return StockMarketSyncController(ref);
});

/// Cached/live candles loader keyed by `(symbol, isIndex, range)`.
typedef CandleQuery = ({String symbol, bool isIndex, StockChartRange range});

final stockCandlesProvider = FutureProvider.autoDispose.family<
    ({List<StockCandle> candles, String source, DateTime? fetchedAt}),
    CandleQuery>((ref, query) async {
  final repo = ref.watch(stockMarketRepositoryProvider);
  if (repo == null) {
    return (candles: const <StockCandle>[], source: 'none', fetchedAt: null);
  }
  return repo.getCandles(
    symbol: query.symbol,
    isIndex: query.isIndex,
    range: query.range,
  );
});

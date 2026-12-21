import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/tables.dart';
import '../../v2_core/stocks/vn_trading_calendar.dart';
import 'stock_market_models.dart';
import 'stock_market_provider.dart';

/// Orchestrates multi-provider fallback (`VCI -> Entrade -> SQLite cache`),
/// WAF/rate-limit cooldown circuit breaker (`429 -> 60s`, `403/503 -> 300s`),
/// and freshness TTL policies.
class StockMarketRepository {
  final FinanceDatabase db;
  final List<StockMarketDataProvider> providers;
  final DateTime Function() _now;

  final Map<String, DateTime> _cooldownUntil = {};
  DateTime? _lastForcedQuotesRefreshAt;
  DateTime? _lastForcedIndicesRefreshAt;

  StockMarketRepository({
    required this.db,
    required this.providers,
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc());

  bool isCoolingDown(String providerId) {
    final until = _cooldownUntil[providerId];
    if (until == null) return false;
    return _now().toUtc().isBefore(until);
  }

  void _recordProviderError(String providerId, Object error) {
    if (error is MarketProviderException) {
      if (error.isRateLimited) {
        _cooldownUntil[providerId] =
            _now().toUtc().add(const Duration(seconds: 60));
      } else if (error.isWafBlocked) {
        _cooldownUntil[providerId] =
            _now().toUtc().add(const Duration(seconds: 300));
      }
    }
  }

  /// Ensures `stock_symbols_cache` is populated (24h TTL). Always safe offline.
  Future<int> ensureSymbolsSynced({bool force = false}) async {
    final nowUtc = _now().toUtc();
    if (!force) {
      final countExpr = db.stockSymbolsCache.symbol.count();
      final newestExpr = db.stockSymbolsCache.updatedAt.max();
      final row = await (db.selectOnly(db.stockSymbolsCache)
            ..addColumns([countExpr, newestExpr]))
          .getSingle();
      final totalCount = row.read(countExpr) ?? 0;
      final newestAt = row.read(newestExpr);
      if (totalCount > 0 && newestAt != null) {
        final age = nowUtc.difference(newestAt.toUtc());
        if (age < const Duration(hours: 24)) {
          return totalCount;
        }
      }
    }

    for (final provider in providers) {
      if (!provider.supportsSymbolListing || isCoolingDown(provider.id)) {
        continue;
      }
      try {
        final symbols = await provider.fetchAllSymbols();
        if (symbols.isEmpty) continue;
        await db.batch((batch) {
          batch.insertAllOnConflictUpdate(
            db.stockSymbolsCache,
            symbols.map(
              (s) => StockSymbolsCacheCompanion.insert(
                symbol: s.symbol,
                organName: s.organName,
                organShortName: Value(s.organShortName),
                enOrganName: Value(s.enOrganName),
                board: s.board,
                stockType: s.stockType,
                icbCode2: Value(s.icbCode2),
                updatedAt: nowUtc,
              ),
            ),
          );
        });
        return symbols.length;
      } catch (e) {
        _recordProviderError(provider.id, e);
      }
    }
    return 0;
  }

  bool _canRefreshForcedChannel(String channel, bool force) {
    if (!force) return true;
    final nowUtc = _now().toUtc();
    final last = channel == 'indices'
        ? _lastForcedIndicesRefreshAt
        : _lastForcedQuotesRefreshAt;
    if (last != null && nowUtc.difference(last) < const Duration(seconds: 5)) {
      return false;
    }
    if (channel == 'indices') {
      _lastForcedIndicesRefreshAt = nowUtc;
    } else {
      _lastForcedQuotesRefreshAt = nowUtc;
    }
    return true;
  }

  /// Refreshes stock quotes for [symbols] with fallback to Entrade & SQLite cache.
  Future<Map<String, StockQuote>> refreshQuotes(
    List<String> symbols, {
    bool force = false,
  }) async {
    final cleaned = symbols
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty && s != '__MARGIN__')
        .toSet()
        .toList(growable: false);
    if (cleaned.isEmpty) return const {};

    final nowUtc = _now().toUtc();
    final ttl = VnTradingCalendar.isPollingActive(nowUtc)
        ? const Duration(seconds: 20)
        : const Duration(minutes: 10);

    final cachedRows = await (db.select(db.stockQuotesCache)
          ..where((t) => t.symbol.isIn(cleaned)))
        .get();
    final cachedMap = {
      for (final row in cachedRows) row.symbol: _rowToQuote(row),
    };

    if (!force) {
      final allFresh = cleaned.every((sym) {
        final q = cachedMap[sym];
        return q != null && nowUtc.difference(q.fetchedAt.toUtc()) < ttl;
      });
      if (allFresh) return cachedMap;
    } else if (!_canRefreshForcedChannel('quotes', true)) {
      return cachedMap;
    }

    final remaining = List<String>.from(cleaned);
    final updated = Map<String, StockQuote>.from(cachedMap);

    for (final provider in providers) {
      if (remaining.isEmpty || isCoolingDown(provider.id)) continue;
      try {
        final fresh = await provider.fetchQuotes(remaining);
        if (fresh.isEmpty) continue;
        await _persistQuotes(fresh);
        for (final q in fresh) {
          updated[q.symbol] = q;
          remaining.remove(q.symbol);
        }
      } catch (e) {
        _recordProviderError(provider.id, e);
      }
    }
    return updated;
  }

  /// Refreshes one or more market indices (`VNINDEX`, `VN30`, `HNX`, `UPCOM`).
  Future<Map<String, StockQuote>> refreshIndices(
    List<MarketIndexCode> indices, {
    bool force = false,
  }) async {
    if (indices.isEmpty) return const {};
    final nowUtc = _now().toUtc();
    final ttl = VnTradingCalendar.isPollingActive(nowUtc)
        ? const Duration(seconds: 20)
        : const Duration(minutes: 10);

    final keys = indices.map((e) => e.cacheSymbol).toList(growable: false);
    final cachedRows = await (db.select(db.stockQuotesCache)
          ..where((t) => t.symbol.isIn(keys)))
        .get();
    final updated = {
      for (final row in cachedRows) row.symbol: _rowToQuote(row),
    };

    if (force && !_canRefreshForcedChannel('indices', true)) {
      return updated;
    }

    for (final idx in indices) {
      final cached = updated[idx.cacheSymbol];
      if (!force &&
          cached != null &&
          nowUtc.difference(cached.fetchedAt.toUtc()) < ttl) {
        continue;
      }
      for (final provider in providers) {
        if (isCoolingDown(provider.id)) continue;
        try {
          final q = await provider.fetchIndexQuote(idx);
          if (q != null && q.price > 0) {
            await _persistQuotes([q]);
            updated[q.symbol] = q;
            break;
          }
        } catch (e) {
          _recordProviderError(provider.id, e);
        }
      }
    }
    return updated;
  }

  /// Loads candles from cache when fresh, otherwise fetches with fallback and
  /// always falls back to stale cache if offline.
  Future<({List<StockCandle> candles, String source, DateTime? fetchedAt})>
      getCandles({
    required String symbol,
    required bool isIndex,
    required StockChartRange range,
    bool force = false,
  }) async {
    final normalizedSymbol = symbol.trim().toUpperCase();
    final cacheKey = '$normalizedSymbol|${range.cacheResolution}';
    final nowUtc = _now().toUtc();
    final isIntraday = range == StockChartRange.d1 || range == StockChartRange.w1;
    final ttl = VnTradingCalendar.isPollingActive(nowUtc)
        ? (isIntraday ? const Duration(seconds: 60) : const Duration(minutes: 10))
        : const Duration(minutes: 30);

    final cachedRow = await (db.select(db.stockOhlcvCache)
          ..where((t) => t.cacheKey.equals(cacheKey)))
        .getSingleOrNull();
    List<StockCandle> cachedCandles = const [];
    if (cachedRow != null) {
      cachedCandles = _decodeCandles(cachedRow.candlesJson);
      if (!force &&
          cachedCandles.isNotEmpty &&
          nowUtc.difference(cachedRow.fetchedAt.toUtc()) < ttl) {
        return (
          candles: cachedCandles,
          source: cachedRow.source,
          fetchedAt: cachedRow.fetchedAt.toUtc(),
        );
      }
    }

    for (final provider in providers) {
      if (isCoolingDown(provider.id)) continue;
      try {
        final fresh = await provider.fetchCandles(
          symbol: normalizedSymbol,
          isIndex: isIndex,
          range: range,
        );
        if (fresh.isEmpty) continue;
        final encoded = jsonEncode(fresh.map((c) => c.toCompactJson()).toList());
        await db.into(db.stockOhlcvCache).insertOnConflictUpdate(
              StockOhlcvCacheCompanion.insert(
                cacheKey: cacheKey,
                symbol: normalizedSymbol,
                resolution: range.cacheResolution,
                candlesJson: encoded,
                source: provider.id,
                fetchedAt: nowUtc,
              ),
            );
        return (candles: fresh, source: provider.id, fetchedAt: nowUtc);
      } catch (e) {
        _recordProviderError(provider.id, e);
      }
    }

    return (
      candles: cachedCandles,
      source: cachedRow?.source ?? 'cache',
      fetchedAt: cachedRow?.fetchedAt.toUtc(),
    );
  }

  Future<void> _persistQuotes(List<StockQuote> quotes) async {
    if (quotes.isEmpty) return;
    await db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        db.stockQuotesCache,
        quotes.map(
          (q) => StockQuotesCacheCompanion.insert(
            symbol: q.symbol,
            isIndex: Value(q.isIndex),
            price: q.price,
            refPrice: Value(q.refPrice),
            ceilingPrice: Value(q.ceilingPrice),
            floorPrice: Value(q.floorPrice),
            openPrice: Value(q.openPrice),
            highPrice: Value(q.highPrice),
            lowPrice: Value(q.lowPrice),
            change: Value(q.change),
            changePct: Value(q.changePct),
            volume: Value(q.volume),
            valueMillionVnd: Value(q.valueMillionVnd),
            foreignBuyVolume: Value(q.foreignBuyVolume),
            foreignSellVolume: Value(q.foreignSellVolume),
            session: Value(q.session),
            source: q.source,
            marketTime: Value(q.marketTime),
            fetchedAt: q.fetchedAt,
          ),
        ),
      );
    });
  }

  static StockQuote _rowToQuote(StockQuoteCacheEntry row) => StockQuote(
        symbol: row.symbol,
        isIndex: row.isIndex,
        price: row.price,
        refPrice: row.refPrice,
        ceilingPrice: row.ceilingPrice,
        floorPrice: row.floorPrice,
        openPrice: row.openPrice,
        highPrice: row.highPrice,
        lowPrice: row.lowPrice,
        change: row.change,
        changePct: row.changePct,
        volume: row.volume,
        valueMillionVnd: row.valueMillionVnd,
        foreignBuyVolume: row.foreignBuyVolume,
        foreignSellVolume: row.foreignSellVolume,
        session: row.session,
        source: row.source,
        marketTime: row.marketTime?.toUtc(),
        fetchedAt: row.fetchedAt.toUtc(),
      );

  static List<StockCandle> _decodeCandles(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      return decoded
          .whereType<List>()
          .map(StockCandle.fromCompactJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../v2_core/stocks/stock_accounting_engine.dart';
import '../../v2_core/stocks/vn_trading_calendar.dart';
import '../db/vnd_amount_mapper.dart';
import '../sync/v2_changelog_recorder.dart';

/// Extension DAO helpers on [FinanceDatabase] for securities wallets, trade
/// ledger, symbol search, quote/OHLCV cache, and daily portfolio snapshots.
extension StockDatabaseDao on FinanceDatabase {
  static const _uuid = Uuid();

  /// Watches all active securities wallet configs keyed by `walletPk`.
  Stream<Map<String, WalletStockConfigEntry>> watchSecuritiesConfigsMap() {
    return (select(walletStockConfigs)..where((t) => t.deleted.equals(false)))
        .watch()
        .map((rows) => {for (final r in rows) r.walletPk: r});
  }

  Future<List<WalletStockConfigEntry>> getActiveSecuritiesConfigs() {
    return (select(walletStockConfigs)..where((t) => t.deleted.equals(false)))
        .get();
  }

  Future<WalletStockConfigEntry?> getWalletStockConfig(String walletPk) {
    return (select(walletStockConfigs)
          ..where((t) => t.walletPk.equals(walletPk) & t.deleted.equals(false)))
        .getSingleOrNull();
  }

  Future<void> upsertWalletStockConfig(
    StockWalletConfigModel model, {
    bool deleted = false,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    await into(walletStockConfigs).insertOnConflictUpdate(
      WalletStockConfigsCompanion.insert(
        walletPk: model.walletPk,
        accountType: const Value('securities'),
        brokerBrandId: Value(model.brokerBrandId),
        buyFeeRatePct: Value(model.buyFeeRatePct),
        sellFeeRatePct: Value(model.sellFeeRatePct),
        sellTaxRatePct: Value(model.sellTaxRatePct),
        dividendTaxRatePct: Value(model.dividendTaxRatePct),
        marginInterestRatePct: Value(model.marginInterestRatePct),
        excludeTradesFromSpending: Value(model.excludeTradesFromSpending),
        countDividendAsIncome: Value(model.countDividendAsIncome),
        deleted: Value(deleted),
        updatedAt: nowUtc,
      ),
    );
    await V2ChangelogRecorder.recordGenericUpsert(
      this,
      entityType: 'wallet_stock_config',
      entityId: model.walletPk,
      opType: deleted ? 'delete' : 'upsert',
      payload: {
        'wallet_pk': model.walletPk,
        'account_type': 'securities',
        'broker_brand_id': model.brokerBrandId,
        'buy_fee_rate_pct': model.buyFeeRatePct,
        'sell_fee_rate_pct': model.sellFeeRatePct,
        'sell_tax_rate_pct': model.sellTaxRatePct,
        'dividend_tax_rate_pct': model.dividendTaxRatePct,
        'margin_interest_rate_pct': model.marginInterestRatePct,
        'exclude_trades_from_spending': model.excludeTradesFromSpending,
        'count_dividend_as_income': model.countDividendAsIncome,
        'deleted': deleted,
        'updated_at': nowUtc.toIso8601String(),
      },
    );
  }

  Stream<List<StockTradeEntry>> watchStockTrades({String? walletPk}) {
    final query = select(stockTrades)
      ..where((t) {
        final notDeleted = t.deleted.equals(false);
        return walletPk == null
            ? notDeleted
            : (notDeleted & t.walletFk.equals(walletPk));
      })
      ..orderBy([
        (t) => OrderingTerm.desc(t.executedAt),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    return query.watch();
  }

  Future<List<StockTradeEntry>> getAllActiveStockTrades({String? walletPk}) {
    final query = select(stockTrades)
      ..where((t) {
        final notDeleted = t.deleted.equals(false);
        return walletPk == null
            ? notDeleted
            : (notDeleted & t.walletFk.equals(walletPk));
      })
      ..orderBy([
        (t) => OrderingTerm.asc(t.executedAt),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    return query.get();
  }

  Stream<Map<String, StockQuoteCacheEntry>> watchStockQuotesMap() {
    return select(stockQuotesCache)
        .watch()
        .map((rows) => {for (final r in rows) r.symbol: r});
  }

  Future<Map<String, StockQuoteCacheEntry>> getStockQuotesMap() async {
    final rows = await select(stockQuotesCache).get();
    return {for (final r in rows) r.symbol: r};
  }

  Future<List<PortfolioDailySnapshotEntry>> getPortfolioSnapshots({
    String? walletPk,
    int limitDays = 365,
  }) {
    final query = select(portfolioDailySnapshots)
      ..where((t) =>
          walletPk == null ? const Constant(true) : t.walletPk.equals(walletPk))
      ..orderBy([(t) => OrderingTerm.asc(t.dateIso)])
      ..limit(limitDays);
    return query.get();
  }

  /// Strips Vietnamese diacritics (`à->a`, `đ->d`, ...) and lowercases for
  /// reliable accent-insensitive company/symbol search.
  static String normalizeSearchText(String input) {
    var s = input.toLowerCase();
    const groups = <String, String>{
      'a': 'àáạảãâầấậẩẫăằắặẳẵ',
      'e': 'èéẹẻẽêềếệểễ',
      'i': 'ìíịỉĩ',
      'o': 'òóọỏõôồốộổỗơờớợởỡ',
      'u': 'ùúụủũưừứựửữ',
      'y': 'ỳýỵỷỹ',
      'd': 'đ',
    };
    groups.forEach((ascii, chars) {
      for (var i = 0; i < chars.length; i++) {
        s = s.replaceAll(chars[i], ascii);
      }
    });
    return s.trim();
  }

  /// Fast offline search over `stock_symbols_cache` prioritizing exact ticker
  /// match, ticker prefix, then accent-insensitive company name substring.
  Future<List<StockSymbolCacheEntry>> searchStockSymbolsOffline(
    String rawQuery, {
    int limit = 25,
  }) async {
    final qRaw = rawQuery.trim();
    if (qRaw.isEmpty) {
      return (select(stockSymbolsCache)
            ..where((t) => t.stockType.equals('STOCK'))
            ..orderBy([(t) => OrderingTerm.asc(t.symbol)])
            ..limit(limit))
          .get();
    }
    final q = normalizeSearchText(qRaw);
    final qUpper = qRaw.toUpperCase();
    final allRows = await select(stockSymbolsCache).get();
    final rows = allRows.where((e) {
      if (e.symbol.toUpperCase().contains(qUpper)) return true;
      if (normalizeSearchText(e.organShortName).contains(q)) return true;
      if (normalizeSearchText(e.organName).contains(q)) return true;
      if (normalizeSearchText(e.enOrganName).contains(q)) return true;
      return false;
    }).toList();

    int rank(StockSymbolCacheEntry e) {
      final sym = e.symbol.toUpperCase();
      if (sym == qUpper) return 0;
      if (sym.startsWith(qUpper)) return e.stockType == 'STOCK' ? 1 : 2;
      if (sym.contains(qUpper)) return e.stockType == 'STOCK' ? 3 : 4;
      if (normalizeSearchText(e.organShortName).contains(q)) return 5;
      return 6;
    }

    rows.sort((a, b) {
      final ra = rank(a);
      final rb = rank(b);
      if (ra != rb) return ra.compareTo(rb);
      return a.symbol.compareTo(b.symbol);
    });
    return rows.take(limit).toList(growable: false);
  }

  /// Atomically inserts or updates a stock trade together with its optional
  /// synced Cashew cash-leg `Transaction` and Delta Sync changelog entries.
  Future<StockTradeEntry> saveStockTradeWithOptionalCashTx({
    required StockTradeRecord trade,
    required StockWalletConfigModel config,
    String? existingLinkedTransactionFk,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final settleAt = (trade.side == StockTradeSide.buy ||
            trade.side == StockTradeSide.stockDividend)
        ? (trade.settleAt ?? VnTradingCalendar.computeSettleAt(trade.executedAt))
        : null;

    return transaction(() async {
      String? linkedTxPk = existingLinkedTransactionFk;
      final cashSpec = StockAccountingEngine.buildCashTxSpec(
        trade: trade,
        config: config,
      );

      if (cashSpec != null) {
        final txPk = (linkedTxPk != null && linkedTxPk.isNotEmpty)
            ? linkedTxPk
            : _uuid.v4();
        linkedTxPk = txPk;

        final categoryFk = cashSpec.excludeFromCashflow
            ? '0'
            : await _ensureSystemStockCategory(cashSpec.preferredCategoryKey);
        final excludeTags = cashSpec.excludeFromCashflow
            ? const [kTransferExcludedTag, kStockTradeCashExcludeTag]
            : null;
        final amountDouble = VndAmountMapper.toCashewSignedDouble(
          cashSpec.signedAmountVnd.abs(),
          isIncome: cashSpec.isIncome,
        );

        final companion = TransactionsCompanion.insert(
          transactionPk: Value(txPk),
          name: cashSpec.title,
          amount: amountDouble,
          note: cashSpec.note,
          categoryFk: categoryFk,
          walletFk: Value(trade.walletFk),
          dateCreated: Value(trade.executedAt),
          dateTimeModified: Value(nowUtc),
          originalDateDue: Value(trade.executedAt),
          income: Value(cashSpec.isIncome),
          paid: const Value(true),
          skipPaid: const Value(false),
          budgetFksExclude: Value(excludeTags),
        );
        await into(transactions).insertOnConflictUpdate(companion);
        final savedTx = await (select(transactions)
              ..where((t) => t.transactionPk.equals(txPk)))
            .getSingle();
        await V2ChangelogRecorder.recordTransactionUpsert(
          this,
          savedTx,
          notify: true,
        );
      } else if (linkedTxPk != null && linkedTxPk.isNotEmpty) {
        await (delete(transactions)
              ..where((t) => t.transactionPk.equals(linkedTxPk!)))
            .go();
        await V2ChangelogRecorder.recordGenericUpsert(
          this,
          entityType: 'transaction',
          entityId: linkedTxPk,
          opType: 'delete',
          payload: {'transaction_pk': linkedTxPk},
        );
        linkedTxPk = null;
      }

      await into(stockTrades).insertOnConflictUpdate(
        StockTradesCompanion.insert(
          id: trade.id,
          walletFk: trade.walletFk,
          symbol: trade.symbol.toUpperCase(),
          side: trade.side.wireValue,
          quantity: Value(trade.quantity),
          priceVnd: Value(trade.priceVnd),
          grossAmountVnd: Value(trade.grossAmountVnd),
          feeVnd: Value(trade.feeVnd),
          taxVnd: Value(trade.taxVnd),
          syncCash: Value(trade.syncCash),
          linkedTransactionFk: Value(linkedTxPk),
          executedAt: trade.executedAt,
          settleAt: Value(settleAt),
          note: Value(trade.note),
          deleted: const Value(false),
          createdAt: trade.createdAt,
          updatedAt: nowUtc,
        ),
      );

      final saved = await (select(stockTrades)
            ..where((t) => t.id.equals(trade.id)))
          .getSingle();
      await V2ChangelogRecorder.recordGenericUpsert(
        this,
        entityType: 'stock_trade',
        entityId: saved.id,
        opType: 'upsert',
        payload: _tradePayload(saved),
      );
      return saved;
    });
  }

  /// Soft-deletes a stock trade and deletes its linked Cashew cash transaction.
  Future<void> deleteStockTradeCascade(String tradeId) async {
    final nowUtc = DateTime.now().toUtc();
    await transaction(() async {
      final existing = await (select(stockTrades)
            ..where((t) => t.id.equals(tradeId)))
          .getSingleOrNull();
      if (existing == null) return;

      final linked = existing.linkedTransactionFk;
      if (linked != null && linked.isNotEmpty) {
        await (delete(transactions)
              ..where((t) => t.transactionPk.equals(linked)))
            .go();
        await V2ChangelogRecorder.recordGenericUpsert(
          this,
          entityType: 'transaction',
          entityId: linked,
          opType: 'delete',
          payload: {'transaction_pk': linked},
        );
      }

      await (update(stockTrades)..where((t) => t.id.equals(tradeId))).write(
        StockTradesCompanion(
          deleted: const Value(true),
          linkedTransactionFk: const Value(null),
          updatedAt: Value(nowUtc),
        ),
      );
      final updated = existing.copyWith(
        deleted: true,
        linkedTransactionFk: const Value(null),
        updatedAt: nowUtc,
      );
      await V2ChangelogRecorder.recordGenericUpsert(
        this,
        entityType: 'stock_trade',
        entityId: tradeId,
        opType: 'delete',
        payload: _tradePayload(updated),
      );
    });
  }

  Future<void> recordDailyPortfolioSnapshot({
    required WalletPortfolioSummary summary,
    DateTime? date,
  }) async {
    final now = (date ?? DateTime.now()).toUtc();
    final dateIso = VnTradingCalendar.dateKeyIct(now);
    final key = '${summary.walletPk}|$dateIso';
    await into(portfolioDailySnapshots).insertOnConflictUpdate(
      PortfolioDailySnapshotsCompanion.insert(
        snapshotKey: key,
        walletPk: summary.walletPk,
        dateIso: dateIso,
        cashVnd: summary.cashVnd,
        stockMarketValueVnd: summary.stockMarketValueVnd,
        costBasisVnd: summary.costBasisVnd,
        marginDebtVnd: summary.marginDebtVnd,
        updatedAt: now,
      ),
    );
  }

  Future<int> getCashBalanceVndForWallet(String walletPk) async {
    final totalAmt = transactions.amount.sum(filter: transactions.paid.equals(true));
    final q = selectOnly(transactions)
      ..addColumns([totalAmt])
      ..where(transactions.walletFk.equals(walletPk));
    final row = await q.getSingle();
    final sum = row.read(totalAmt) ?? 0.0;
    return sum.round();
  }

  /// Ensures a clean built-in category exists for real stock income/cost events
  /// (`stock_dividend` / `margin_interest`) without modifying existing categories.
  Future<String> _ensureSystemStockCategory(String preferredKey) async {
    final existing = await (select(categories)
          ..where((c) => c.categoryPk.equals(preferredKey)))
        .getSingleOrNull();
    if (existing != null) return existing.categoryPk;

    final isDividend = preferredKey == 'stock_dividend';
    final countRow = await getTotalCountOfCategories();
    final order = (countRow[0] ?? 0) + 1;
    await into(categories).insert(
      CategoriesCompanion.insert(
        categoryPk: Value(preferredKey),
        name: isDividend ? 'Cổ tức đầu tư' : 'Lãi vay Margin',
        colour: Value(isDividend ? '0xff16a34a' : '0xffdc2626'),
        iconName: Value(isDividend ? 'savings.png' : 'percent.png'),
        dateCreated: Value(DateTime.now()),
        order: order,
        income: Value(isDividend),
      ),
      mode: InsertMode.insertOrIgnore,
    );
    return preferredKey;
  }

  static Map<String, dynamic> _tradePayload(StockTradeEntry t) => {
        'id': t.id,
        'wallet_fk': t.walletFk,
        'symbol': t.symbol,
        'side': t.side,
        'quantity': t.quantity,
        'price_vnd': t.priceVnd,
        'gross_amount_vnd': t.grossAmountVnd,
        'fee_vnd': t.feeVnd,
        'tax_vnd': t.taxVnd,
        'sync_cash': t.syncCash,
        'linked_transaction_fk': t.linkedTransactionFk,
        'executed_at': t.executedAt.toUtc().toIso8601String(),
        'settle_at': t.settleAt?.toUtc().toIso8601String(),
        'note': t.note,
        'deleted': t.deleted,
        'created_at': t.createdAt.toUtc().toIso8601String(),
        'updated_at': t.updatedAt.toUtc().toIso8601String(),
      };

  static StockWalletConfigModel configEntryToModel(WalletStockConfigEntry e) =>
      StockWalletConfigModel(
        walletPk: e.walletPk,
        brokerBrandId: e.brokerBrandId,
        buyFeeRatePct: e.buyFeeRatePct,
        sellFeeRatePct: e.sellFeeRatePct,
        sellTaxRatePct: e.sellTaxRatePct,
        dividendTaxRatePct: e.dividendTaxRatePct,
        marginInterestRatePct: e.marginInterestRatePct,
        excludeTradesFromSpending: e.excludeTradesFromSpending,
        countDividendAsIncome: e.countDividendAsIncome,
      );

  static StockTradeRecord tradeEntryToRecord(StockTradeEntry e) =>
      StockTradeRecord(
        id: e.id,
        walletFk: e.walletFk,
        symbol: e.symbol,
        side: StockTradeSide.fromWire(e.side),
        quantity: e.quantity,
        priceVnd: e.priceVnd,
        grossAmountVnd: e.grossAmountVnd,
        feeVnd: e.feeVnd,
        taxVnd: e.taxVnd,
        syncCash: e.syncCash,
        executedAt: e.executedAt,
        settleAt: e.settleAt,
        createdAt: e.createdAt,
        note: e.note,
      );

  static StockQuoteSnapshot quoteEntryToSnapshot(StockQuoteCacheEntry e) =>
      StockQuoteSnapshot(
        symbol: e.symbol,
        priceVnd: e.price,
        refPriceVnd: e.refPrice,
        ceilingPriceVnd: e.ceilingPrice,
        floorPriceVnd: e.floorPrice,
        changeVnd: e.change,
        changePct: e.changePct,
        source: e.source,
        fetchedAt: e.fetchedAt.toUtc(),
      );
}

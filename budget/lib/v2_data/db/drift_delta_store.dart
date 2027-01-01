import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../struct/settings.dart';
import '../../v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import '../../v2_features/finamap/services/finamap_sync_policy.dart';
import '../../v2_features/plugins/services/asset_pack_controllers.dart';
import '../sync/delta_sync_engine.dart';
import '../sync/hlc_clock.dart';
import '../sync/ledger_snapshot.dart';
import '../sync/v2_changelog_recorder.dart';
import 'vnd_amount_mapper.dart';

/// SQLite Drift-backed `LocalDeltaStore` reading/writing `sync_changelog`,
/// persisting snapshot state in `AppSettings` (reserved row `settingsPk = 1002`),
/// synchronizing merged entities (catalog + ledger + inbox + rules) into Drift SQLite,
/// and consuming `mcp_inbox` entries into `pending_transactions` or `transactions`.
class DriftLocalDeltaStore implements LocalDeltaStore {
  static const int snapshotSettingsPk = 1002;
  static const _uuid = Uuid();
  final FinanceDatabase db;
  final HlcClock _clock;
  final String deviceId;

  DriftLocalDeltaStore(
    this.db, {
    HlcClock? clock,
    String? deviceId,
  })  : _clock = clock ?? HlcClock(deviceId: deviceId ?? resolveV2DeviceId()),
        deviceId = deviceId ?? clock?.deviceId ?? resolveV2DeviceId();

  @override
  Future<void> appendLocalOp(DeltaOp op) async {
    await db.into(db.syncChangelog).insert(
          SyncChangelogCompanion.insert(
            opId: op.opId,
            deviceId: op.deviceId,
            entityType: op.entityType,
            entityId: op.entityId,
            opType: op.opType,
            payloadJson: jsonEncode(op.payload),
            hlcTimestamp: op.hlcTimestamp,
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  @override
  Future<List<DeltaOp>> getUnsyncedOps() async {
    final rows = await (db.select(db.syncChangelog)
          ..where((t) => t.syncedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.hlcTimestamp),
            (t) => OrderingTerm.asc(t.opId),
          ]))
        .get();
    return rows.map(_rowToDeltaOp).toList();
  }

  @override
  Future<void> markOpsSynced(List<String> opIds, DateTime syncedAt) async {
    if (opIds.isEmpty) return;
    await (db.update(db.syncChangelog)..where((t) => t.opId.isIn(opIds)))
        .write(SyncChangelogCompanion(syncedAt: Value(syncedAt)));
  }

  @override
  Future<LedgerSnapshot> readLocalSnapshot() async {
    final base = await _readPersistedBaseSnapshot();
    final unsynced = await getUnsyncedOps();
    if (unsynced.isEmpty) return base;
    return base.applyOps(unsynced);
  }

  @override
  Future<void> ensureCatalogOps(HlcClock clock) async {
    final snapshot = await readLocalSnapshot();
    final wallets = await db.select(db.wallets).get();
    for (final w in wallets) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'wallet',
        entityId: w.walletPk,
        payload: V2ChangelogRecorder.walletPayload(w),
      );
    }

    final categories = await db.select(db.categories).get();
    for (final c in categories) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'category',
        entityId: c.categoryPk,
        payload: V2ChangelogRecorder.categoryPayload(c),
      );
    }

    final budgets = await db.select(db.budgets).get();
    for (final b in budgets) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'budget',
        entityId: b.budgetPk,
        payload: V2ChangelogRecorder.budgetPayload(b),
      );
    }

    final objectives = await db.select(db.objectives).get();
    for (final o in objectives) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'objective',
        entityId: o.objectivePk,
        payload: V2ChangelogRecorder.objectivePayload(o),
      );
    }

    final titles = await db.select(db.associatedTitles).get();
    for (final t in titles) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'associated_title',
        entityId: t.associatedTitlePk,
        payload: V2ChangelogRecorder.associatedTitlePayload(t),
      );
    }

    final limits = await db.select(db.categoryBudgetLimits).get();
    for (final l in limits) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'category_budget_limit',
        entityId: l.categoryLimitPk,
        payload: V2ChangelogRecorder.categoryBudgetLimitPayload(l),
      );
    }

    // Backfill securities wallet configs & stock trade ledger (never cache tables).
    final stockConfigs = await db.select(db.walletStockConfigs).get();
    for (final cfg in stockConfigs) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'wallet_stock_config',
        entityId: cfg.walletPk,
        payload: <String, dynamic>{
          'wallet_pk': cfg.walletPk,
          'account_type': cfg.accountType,
          'broker_brand_id': cfg.brokerBrandId,
          'buy_fee_rate_pct': cfg.buyFeeRatePct,
          'sell_fee_rate_pct': cfg.sellFeeRatePct,
          'sell_tax_rate_pct': cfg.sellTaxRatePct,
          'dividend_tax_rate_pct': cfg.dividendTaxRatePct,
          'margin_interest_rate_pct': cfg.marginInterestRatePct,
          'exclude_trades_from_spending': cfg.excludeTradesFromSpending,
          'count_dividend_as_income': cfg.countDividendAsIncome,
          'deleted': cfg.deleted,
          'updated_at': cfg.updatedAt.toUtc().toIso8601String(),
        },
      );
    }

    final stockTrades = await db.select(db.stockTrades).get();
    for (final t in stockTrades) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'stock_trade',
        entityId: t.id,
        payload: <String, dynamic>{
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
        },
      );
    }

    // Backfill installed plugins metadata, storage, proposal receipts, and active pack prefs.
    final installedPlugins = await db.select(db.installedPlugins).get();
    for (final p in installedPlugins) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'installed_plugin',
        entityId: p.pluginId,
        payload: V2ChangelogRecorder.installedPluginPayload(p),
      );
    }
    final pluginStorage = await db.select(db.pluginStorageEntries).get();
    for (final e in pluginStorage) {
      if (!FinaMapSyncPolicy.shouldSyncPluginStorage(e.pluginId) ||
          !AiCopilotSyncPolicy.shouldSyncPluginStorage(e.pluginId)) continue;
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'plugin_storage',
        entityId: '${e.pluginId}::${e.storageKey}',
        payload: V2ChangelogRecorder.pluginStoragePayload(e),
      );
    }
    final pluginReceipts = await db.select(db.pluginProposalReceipts).get();
    for (final r in pluginReceipts) {
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'plugin_proposal_receipt',
        entityId: '${r.pluginId}::${r.idempotencyKey}',
        payload: V2ChangelogRecorder.pluginProposalReceiptPayload(r),
      );
    }
    try {
      final iconPackId =
          (appStateSettings[kSettingActiveIconPackId] as String?) ?? '';
      final fontPackId =
          (appStateSettings[kSettingActiveFontPackId] as String?) ?? '';
      final decorPackIds =
          (appStateSettings[kSettingActiveDecorPackIds] as String?) ?? '';
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'app_prefs',
        entityId: 'asset_packs',
        payload: <String, dynamic>{
          'active_icon_pack_id': iconPackId,
          'active_font_pack_id': fontPackId,
          'active_decor_pack_ids': decorPackIds
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList()
            ..sort(),
          'ginger_cat_unlocked':
              appStateSettings[kSettingGingerCatUnlocked] == true,
        },
      );
    } catch (_) {}
  }

  /// Safely backfills historical `transactions`, `pending_transactions`,
  /// `merchant_category_rules`, and `ignore_rules` that exist locally but are
  /// completely absent from [knownSnapshot] (never resurrecting tombstones).
  ///
  /// Must be called *after* pulling remote snapshot + changelog so remote
  /// delete tombstones are present in [knownSnapshot].
  @override
  Future<int> ensureMissingHistoryOps(
    HlcClock clock,
    LedgerSnapshot knownSnapshot,
  ) async {
    final entries = <SyncChangelogCompanion>[];

    void queueIfMissing(
      String entityType,
      String entityId,
      Map<String, dynamic> payload,
    ) {
      if (entityId.trim().isEmpty) return;
      final key = '$entityType:$entityId';
      // Skip if already present in snapshot — including delete tombstones!
      if (knownSnapshot.entities.containsKey(key)) return;
      entries.add(
        SyncChangelogCompanion.insert(
          opId: _uuid.v4(),
          deviceId: deviceId,
          entityType: entityType,
          entityId: entityId,
          opType: 'upsert',
          payloadJson: jsonEncode(payload),
          hlcTimestamp: clock.tick().serialize(),
        ),
      );
    }

    final txs = await db.select(db.transactions).get();
    for (final tx in txs) {
      queueIfMissing(
        'transaction',
        tx.transactionPk,
        V2ChangelogRecorder.transactionPayload(tx),
      );
    }

    final pendings = await db.select(db.pendingTransactions).get();
    for (final p in pendings) {
      queueIfMissing('pending_transaction', p.id, <String, dynamic>{
        'id': p.id,
        'source': p.source,
        'raw_app_pkg': p.rawAppPkg,
        'merchant_or_title': p.merchantOrTitle,
        'amount_minor': p.amountMinor,
        'direction': p.direction,
        'paired_pending_id': p.pairedPendingId,
        'suggested_wallet_id': p.suggestedWalletId,
        'suggested_category_id': p.suggestedCategoryId,
        'confidence': p.confidence,
        'dedupe_hash': p.dedupeHash,
        'status': p.status,
        'occurred_at': p.occurredAt.toUtc().toIso8601String(),
        'created_at': p.createdAt.toUtc().toIso8601String(),
        'sanitized_snippet': p.sanitizedSnippet,
      });
    }

    final merchantRules = await db.select(db.merchantCategoryRules).get();
    for (final r in merchantRules) {
      queueIfMissing('merchant_rule', r.id, <String, dynamic>{
        'id': r.id,
        'normalized_merchant': r.normalizedMerchant,
        'category_id': r.categoryId,
        'wallet_id': r.walletId,
        'hit_count': r.hitCount,
        'updated_at': r.updatedAt.toUtc().toIso8601String(),
      });
    }

    final ignoreRules = await db.select(db.ignoreRules).get();
    for (final r in ignoreRules) {
      queueIfMissing('ignore_rule', r.id, <String, dynamic>{
        'id': r.id,
        'package_name': r.packageName,
        'keyword_regex': r.keywordRegex,
        'hit_count': r.hitCount,
        'enabled': r.enabled,
      });
    }

    if (entries.isEmpty) return 0;
    await db.batch((batch) {
      batch.insertAll(
        db.syncChangelog,
        entries,
        mode: InsertMode.insertOrReplace,
      );
    });
    return entries.length;
  }

  @override
  Future<SyncEntityCounts> countLocalEntities() async {
    final wallets = await db.select(db.wallets).get();
    final txs = await db.select(db.transactions).get();
    final objectives = await db.select(db.objectives).get();
    final stockTrades = await db.select(db.stockTrades).get();
    return SyncEntityCounts(
      wallets: wallets.length,
      transactions: txs.length,
      objectives: objectives.length,
      stockTrades: stockTrades.where((t) => !t.deleted).length,
    );
  }

  Future<void> _appendIfCatalogChanged({
    required LedgerSnapshot snapshot,
    required HlcClock clock,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> payload,
  }) async {
    final key = '$entityType:$entityId';
    final existing = snapshot.entities[key];
    // Never resurrect an entity that already has a delete tombstone in the snapshot.
    if (existing != null && existing.deleted) {
      return;
    }
    if (existing != null && _jsonEquals(existing.data, payload)) {
      return;
    }
    await appendLocalOp(
      DeltaOp(
        opId: _uuid.v4(),
        deviceId: deviceId,
        entityType: entityType,
        entityId: entityId,
        opType: 'upsert',
        payload: payload,
        hlcTimestamp: clock.tick().serialize(),
      ),
    );
  }

  bool _jsonEquals(dynamic a, dynamic b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return a == b;
    if (a is num && b is num) return a == b;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final entry in a.entries) {
        if (!b.containsKey(entry.key)) return false;
        if (!_jsonEquals(entry.value, b[entry.key])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_jsonEquals(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is String && b is String) {
      if (a == b) return true;
      // Treat ISO-8601 timestamps matching to the second as equal (Drift stores seconds).
      if (a.contains('T') && b.contains('T')) {
        final da = DateTime.tryParse(a);
        final db = DateTime.tryParse(b);
        if (da != null && db != null) {
          return (da.toUtc().millisecondsSinceEpoch ~/ 1000) ==
              (db.toUtc().millisecondsSinceEpoch ~/ 1000);
        }
      }
      return false;
    }
    return a == b;
  }

  String? _resolveActiveCategoryId(
    String? rawId,
    Map<String, String?> deletedCategories, {
    bool allowNull = false,
  }) {
    if (rawId == null || rawId.isEmpty) return allowNull ? null : 'other';
    final visited = <String>{};
    var current = rawId;
    while (deletedCategories.containsKey(current)) {
      if (!visited.add(current)) {
        return allowNull ? null : 'other';
      }
      final next = deletedCategories[current];
      if (next == null || next.isEmpty) {
        return allowNull ? null : 'other';
      }
      current = next;
    }
    return current;
  }

  String _resolveActiveWalletId(
    String? rawId,
    Map<String, String?> deletedWallets,
  ) {
    if (rawId == null || rawId.isEmpty) return '0';
    final visited = <String>{};
    var current = rawId;
    while (deletedWallets.containsKey(current)) {
      if (!visited.add(current)) return '0';
      final next = deletedWallets[current];
      if (next == null || next.isEmpty) return '0';
      current = next;
    }
    return current;
  }

  @override
  Future<LedgerSnapshot> buildCleanSnapshotFromLocal(
    HlcClock clock, {
    LedgerSnapshot? previousRemoteSnapshot,
  }) async {
    final now = DateTime.now().toUtc();
    final entities = <String, SyncEntityRecord>{};
    String lastHlc = '';

    void putUpsert(
      String entityType,
      String entityId,
      Map<String, dynamic> data,
    ) {
      final hlc = clock.tick().serialize();
      lastHlc = hlc;
      final rec = SyncEntityRecord(
        entityType: entityType,
        entityId: entityId,
        hlcTimestamp: hlc,
        opId: _uuid.v4(),
        deleted: false,
        data: data,
      );
      entities[rec.compositeKey] = rec;
    }

    for (final w in await db.select(db.wallets).get()) {
      putUpsert('wallet', w.walletPk, V2ChangelogRecorder.walletPayload(w));
    }
    for (final c in await db.select(db.categories).get()) {
      putUpsert(
          'category', c.categoryPk, V2ChangelogRecorder.categoryPayload(c));
    }
    for (final b in await db.select(db.budgets).get()) {
      putUpsert('budget', b.budgetPk, V2ChangelogRecorder.budgetPayload(b));
    }
    for (final o in await db.select(db.objectives).get()) {
      putUpsert(
          'objective', o.objectivePk, V2ChangelogRecorder.objectivePayload(o));
    }
    for (final t in await db.select(db.associatedTitles).get()) {
      putUpsert(
        'associated_title',
        t.associatedTitlePk,
        V2ChangelogRecorder.associatedTitlePayload(t),
      );
    }
    for (final l in await db.select(db.categoryBudgetLimits).get()) {
      putUpsert(
        'category_budget_limit',
        l.categoryLimitPk,
        V2ChangelogRecorder.categoryBudgetLimitPayload(l),
      );
    }
    for (final tx in await db.select(db.transactions).get()) {
      putUpsert(
        'transaction',
        tx.transactionPk,
        V2ChangelogRecorder.transactionPayload(tx),
      );
    }
    for (final p in await db.select(db.pendingTransactions).get()) {
      putUpsert('pending_transaction', p.id, {
        'id': p.id,
        'source': p.source,
        'raw_app_pkg': p.rawAppPkg,
        'merchant_or_title': p.merchantOrTitle,
        'amount_minor': p.amountMinor,
        'direction': p.direction,
        'paired_pending_id': p.pairedPendingId,
        'suggested_wallet_id': p.suggestedWalletId,
        'suggested_category_id': p.suggestedCategoryId,
        'confidence': p.confidence,
        'dedupe_hash': p.dedupeHash,
        'status': p.status,
        'occurred_at': p.occurredAt.toUtc().toIso8601String(),
        'created_at': p.createdAt.toUtc().toIso8601String(),
        'sanitized_snippet': p.sanitizedSnippet,
      });
    }
    for (final r in await db.select(db.merchantCategoryRules).get()) {
      putUpsert('merchant_rule', r.id, {
        'id': r.id,
        'normalized_merchant': r.normalizedMerchant,
        'category_id': r.categoryId,
        'wallet_id': r.walletId,
        'hit_count': r.hitCount,
        'updated_at': r.updatedAt.toUtc().toIso8601String(),
      });
    }
    for (final r in await db.select(db.ignoreRules).get()) {
      putUpsert('ignore_rule', r.id, {
        'id': r.id,
        'package_name': r.packageName,
        'keyword_regex': r.keywordRegex,
        'hit_count': r.hitCount,
        'enabled': r.enabled,
      });
    }
    for (final cfg in await db.select(db.walletStockConfigs).get()) {
      putUpsert('wallet_stock_config', cfg.walletPk, {
        'wallet_pk': cfg.walletPk,
        'account_type': cfg.accountType,
        'broker_brand_id': cfg.brokerBrandId,
        'buy_fee_rate_pct': cfg.buyFeeRatePct,
        'sell_fee_rate_pct': cfg.sellFeeRatePct,
        'sell_tax_rate_pct': cfg.sellTaxRatePct,
        'dividend_tax_rate_pct': cfg.dividendTaxRatePct,
        'margin_interest_rate_pct': cfg.marginInterestRatePct,
        'exclude_trades_from_spending': cfg.excludeTradesFromSpending,
        'count_dividend_as_income': cfg.countDividendAsIncome,
        'deleted': cfg.deleted,
        'updated_at': cfg.updatedAt.toUtc().toIso8601String(),
      });
    }
    for (final t in await db.select(db.stockTrades).get()) {
      putUpsert('stock_trade', t.id, {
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
      });
    }
    for (final p in await db.select(db.installedPlugins).get()) {
      putUpsert(
        'installed_plugin',
        p.pluginId,
        V2ChangelogRecorder.installedPluginPayload(p),
      );
    }
    for (final e in await db.select(db.pluginStorageEntries).get()) {
      if (!FinaMapSyncPolicy.shouldSyncPluginStorage(e.pluginId) ||
          !AiCopilotSyncPolicy.shouldSyncPluginStorage(e.pluginId)) continue;
      putUpsert(
        'plugin_storage',
        '${e.pluginId}::${e.storageKey}',
        V2ChangelogRecorder.pluginStoragePayload(e),
      );
    }
    for (final r in await db.select(db.pluginProposalReceipts).get()) {
      putUpsert(
        'plugin_proposal_receipt',
        '${r.pluginId}::${r.idempotencyKey}',
        V2ChangelogRecorder.pluginProposalReceiptPayload(r),
      );
    }
    try {
      final rawDecor =
          (appStateSettings[kSettingActiveDecorPackIds] as String?) ?? '';
      putUpsert('app_prefs', 'asset_packs', <String, dynamic>{
        'active_icon_pack_id':
            (appStateSettings[kSettingActiveIconPackId] as String?) ?? '',
        'active_font_pack_id':
            (appStateSettings[kSettingActiveFontPackId] as String?) ?? '',
        'active_decor_pack_ids': rawDecor
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
          ..sort(),
        'ginger_cat_unlocked':
            appStateSettings[kSettingGingerCatUnlocked] == true,
      });
    } catch (_) {}

    // Mark entities that existed previously on remote/local but no longer exist locally
    // as deleted tombstones with a strictly newer HLC so other devices remove stale ghosts.
    final priorLocal = await _readPersistedBaseSnapshot();
    final priorKeys = <String, SyncEntityRecord>{
      ...priorLocal.entities,
      if (previousRemoteSnapshot != null) ...previousRemoteSnapshot.entities,
    };
    for (final entry in priorKeys.entries) {
      if (entities.containsKey(entry.key)) continue;
      // When FinaMap or AI Copilot Delta Sync is disabled on this device,
      // NEVER emit delete tombstones for remote entries — preserve them verbatim
      // so other devices keep their data intact.
      final blockedFinaMap = !FinaMapSyncPolicy.isDeltaSyncEnabled &&
          FinaMapSyncPolicy.isFinaMapEntity(
            entry.value.entityType,
            entry.value.entityId,
          );
      final blockedAiCopilot = !AiCopilotSyncPolicy.isDeltaSyncEnabled &&
          AiCopilotSyncPolicy.isAiCopilotEntity(
            entry.value.entityType,
            entry.value.entityId,
          );
      if (blockedFinaMap || blockedAiCopilot) {
        if (previousRemoteSnapshot != null &&
            previousRemoteSnapshot.entities.containsKey(entry.key)) {
          entities[entry.key] = previousRemoteSnapshot.entities[entry.key]!;
        }
        continue;
      }
      final hlc = clock.tick().serialize();
      lastHlc = hlc;
      entities[entry.key] = SyncEntityRecord(
        entityType: entry.value.entityType,
        entityId: entry.value.entityId,
        hlcTimestamp: hlc,
        opId: _uuid.v4(),
        deleted: true,
        data: const <String, dynamic>{},
      );
    }

    return LedgerSnapshot(
      version: 1,
      compactedAt: now,
      lastHlc: lastHlc,
      entities: entities,
    );
  }

  @override
  Future<void> replaceWithCleanSnapshot(LedgerSnapshot snapshot) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await (db.update(db.syncChangelog)..where((t) => t.syncedAt.isNull()))
          .write(SyncChangelogCompanion(syncedAt: Value(now)));
      await _writePersistedBaseSnapshot(snapshot);
    });
  }

  @override
  Future<void> applyMergedSnapshot(LedgerSnapshot snapshot) async {
    await db.transaction(() async {
      final activeWallets = <SyncEntityRecord>[];
      final deletedWallets = <String, String?>{};
      final activeCategories = <SyncEntityRecord>[];
      final deletedCategories = <String, String?>{};
      final activeBudgets = <SyncEntityRecord>[];
      final deletedBudgets = <String>{};
      final activeObjectives = <SyncEntityRecord>[];
      final deletedObjectives = <String>{};
      final activeTitles = <SyncEntityRecord>[];
      final deletedTitles = <String>{};
      final activeLimits = <SyncEntityRecord>[];
      final deletedLimits = <String>{};
      final nonDeletedTransactions = <SyncEntityRecord>[];
      final deletedTransactionIds = <String>[];
      final pendingRecords = <SyncEntityRecord>[];
      final merchantRuleRecords = <SyncEntityRecord>[];
      final ignoreRuleRecords = <SyncEntityRecord>[];
      final stockConfigRecords = <SyncEntityRecord>[];
      final stockTradeRecords = <SyncEntityRecord>[];
      final installedPluginRecords = <SyncEntityRecord>[];
      final pluginStorageRecords = <SyncEntityRecord>[];
      final pluginReceiptRecords = <SyncEntityRecord>[];
      final appPrefsRecords = <SyncEntityRecord>[];

      for (final rec in snapshot.entities.values) {
        switch (rec.entityType) {
          case 'wallet':
            if (rec.deleted) {
              final target = rec.data['merged_into']?.toString();
              deletedWallets[rec.entityId] =
                  (target != null && target.isNotEmpty) ? target : null;
            } else {
              activeWallets.add(rec);
            }
            break;
          case 'wallet_stock_config':
            stockConfigRecords.add(rec);
            break;
          case 'stock_trade':
            stockTradeRecords.add(rec);
            break;
          case 'installed_plugin':
            installedPluginRecords.add(rec);
            break;
          case 'plugin_storage':
            pluginStorageRecords.add(rec);
            break;
          case 'plugin_proposal_receipt':
            pluginReceiptRecords.add(rec);
            break;
          case 'app_prefs':
            appPrefsRecords.add(rec);
            break;
          case 'category':
            if (rec.deleted) {
              final target = rec.data['merged_into']?.toString();
              deletedCategories[rec.entityId] =
                  (target != null && target.isNotEmpty) ? target : null;
            } else {
              activeCategories.add(rec);
            }
            break;
          case 'budget':
            if (rec.deleted) {
              deletedBudgets.add(rec.entityId);
            } else {
              activeBudgets.add(rec);
            }
            break;
          case 'objective':
            if (rec.deleted) {
              deletedObjectives.add(rec.entityId);
            } else {
              activeObjectives.add(rec);
            }
            break;
          case 'associated_title':
            if (rec.deleted) {
              deletedTitles.add(rec.entityId);
            } else {
              activeTitles.add(rec);
            }
            break;
          case 'category_budget_limit':
            if (rec.deleted) {
              deletedLimits.add(rec.entityId);
            } else {
              activeLimits.add(rec);
            }
            break;
          case 'transaction':
            if (rec.deleted) {
              deletedTransactionIds.add(rec.entityId);
            } else {
              nonDeletedTransactions.add(rec);
            }
            break;
          case 'pending_transaction':
            pendingRecords.add(rec);
            break;
          case 'merchant_rule':
            merchantRuleRecords.add(rec);
            break;
          case 'ignore_rule':
            ignoreRuleRecords.add(rec);
            break;
        }
      }

      // 1. Apply active catalog entities first so Foreign Keys exist before children.
      for (final rec in activeWallets) {
        await _applyWalletRecord(rec);
      }
      // Insert main categories before subcategories.
      activeCategories.sort((a, b) {
        final aSub = a.data['main_category_pk'] != null ? 1 : 0;
        final bSub = b.data['main_category_pk'] != null ? 1 : 0;
        return aSub.compareTo(bSub);
      });
      for (final rec in activeCategories) {
        await _applyCategoryRecord(rec, deletedCategories);
      }
      for (final rec in activeBudgets) {
        await _applyBudgetRecord(rec, deletedWallets);
      }
      for (final rec in activeObjectives) {
        await _applyObjectiveRecord(rec, deletedWallets);
      }

      // 2. Apply pending & rule records.
      for (final rec in pendingRecords) {
        await _applyPendingTransactionRecord(rec);
      }
      for (final rec in merchantRuleRecords) {
        await _applyMerchantRuleRecord(rec);
      }
      for (final rec in ignoreRuleRecords) {
        await _applyIgnoreRuleRecord(rec);
      }

      // 3. Apply transaction deletions, then upserts (2-pass for pairedTransactionFk).
      for (final txId in deletedTransactionIds) {
        await (db.delete(db.transactions)
              ..where((t) => t.transactionPk.equals(txId)))
            .go();
      }
      for (final rec in nonDeletedTransactions) {
        await _upsertTransactionRecord(
          rec,
          linkPairedFk: false,
          deletedCategories: deletedCategories,
          deletedWallets: deletedWallets,
          deletedObjectives: deletedObjectives,
        );
      }
      for (final rec in nonDeletedTransactions) {
        if (rec.data.containsKey('paired_transaction_fk')) {
          final pairedFk = rec.data['paired_transaction_fk']?.toString();
          if (pairedFk != null && pairedFk.isNotEmpty) {
            await (db.update(db.transactions)
                  ..where((t) => t.transactionPk.equals(rec.entityId)))
                .write(TransactionsCompanion(
              pairedTransactionFk: Value(pairedFk),
            ));
          }
        }
      }

      // 4. Apply associated titles & category budget limits.
      for (final rec in activeTitles) {
        await _applyAssociatedTitleRecord(rec, deletedCategories);
      }
      for (final titleId in deletedTitles) {
        await (db.delete(db.associatedTitles)
              ..where((t) => t.associatedTitlePk.equals(titleId)))
            .go();
      }
      for (final rec in activeLimits) {
        await _applyCategoryBudgetLimitRecord(
          rec,
          deletedCategories,
          deletedWallets,
          deletedBudgets,
        );
      }
      for (final limitId in deletedLimits) {
        await (db.delete(db.categoryBudgetLimits)
              ..where((l) => l.categoryLimitPk.equals(limitId)))
            .go();
      }

      // 5. Apply securities wallet configs & stock trade ledger.
      for (final rec in stockConfigRecords) {
        await _applyStockConfigRecord(rec);
      }
      for (final rec in stockTradeRecords) {
        await _applyStockTradeRecord(rec);
      }
      // 5b. Apply plugin metadata, storage, receipts, and asset pack prefs.
      for (final rec in installedPluginRecords) {
        await _applyInstalledPluginRecord(rec);
      }
      for (final rec in pluginStorageRecords) {
        await _applyPluginStorageRecord(rec);
      }
      for (final rec in pluginReceiptRecords) {
        await _applyPluginReceiptRecord(rec);
      }
      for (final rec in appPrefsRecords) {
        await _applyAppPrefsRecord(rec);
      }

      // 6. Redirect any lingering local SQLite references away from tombstoned
      // entities BEFORE deleting them, so FK constraints never block deletion
      // and deleted categories/wallets can never resurrect on the next sync.
      await _redirectDeletedEntityReferences(
        deletedCategories: deletedCategories,
        deletedWallets: deletedWallets,
        deletedBudgets: deletedBudgets,
        deletedObjectives: deletedObjectives,
      );

      // 7. Delete tombstoned catalog entities (subcategories before parents).
      for (final objId in deletedObjectives) {
        await (db.delete(db.objectives)
              ..where((o) => o.objectivePk.equals(objId)))
            .go();
      }
      for (final budgetId in deletedBudgets) {
        await (db.delete(db.budgets)
              ..where((b) => b.budgetPk.equals(budgetId)))
            .go();
      }
      if (deletedCategories.isNotEmpty) {
        final delCatIds = deletedCategories.keys.toList();
        final rows = await (db.select(db.categories)
              ..where((c) => c.categoryPk.isIn(delCatIds)))
            .get();
        // Delete children (mainCategoryPk != null) first.
        rows.sort((a, b) {
          final aSub = a.mainCategoryPk != null ? 0 : 1;
          final bSub = b.mainCategoryPk != null ? 0 : 1;
          return aSub.compareTo(bSub);
        });
        for (final row in rows) {
          try {
            await (db.delete(db.categories)
                  ..where((c) => c.categoryPk.equals(row.categoryPk)))
                .go();
          } catch (_) {}
        }
      }
      if (deletedWallets.isNotEmpty) {
        for (final walletId in deletedWallets.keys) {
          if (walletId == '0') continue;
          try {
            await (db.delete(db.wallets)
                  ..where((w) => w.walletPk.equals(walletId)))
                .go();
          } catch (_) {}
        }
      }

      await _writePersistedBaseSnapshot(snapshot);
    });
    V2ChangelogRecorder.onDatabaseChangedForWidgets?.call();
  }

  Future<void> _redirectDeletedEntityReferences({
    required Map<String, String?> deletedCategories,
    required Map<String, String?> deletedWallets,
    required Set<String> deletedBudgets,
    required Set<String> deletedObjectives,
  }) async {
    if (deletedCategories.isNotEmpty) {
      final delIds = deletedCategories.keys.toList();
      final txByCat = await (db.select(db.transactions)
            ..where((t) => t.categoryFk.isIn(delIds)))
          .get();
      for (final tx in txByCat) {
        final target = _resolveActiveCategoryId(tx.categoryFk, deletedCategories)!;
        await _ensureCategoryExists(target);
        await (db.update(db.transactions)
              ..where((t) => t.transactionPk.equals(tx.transactionPk)))
            .write(TransactionsCompanion(categoryFk: Value(target)));
      }
      final txBySub = await (db.select(db.transactions)
            ..where((t) => t.subCategoryFk.isIn(delIds)))
          .get();
      for (final tx in txBySub) {
        final target = _resolveActiveCategoryId(
          tx.subCategoryFk,
          deletedCategories,
          allowNull: true,
        );
        if (target != null) {
          await _ensureCategoryExists(target);
        }
        await (db.update(db.transactions)
              ..where((t) => t.transactionPk.equals(tx.transactionPk)))
            .write(TransactionsCompanion(subCategoryFk: Value(target)));
      }
      final titlesByCat = await (db.select(db.associatedTitles)
            ..where((t) => t.categoryFk.isIn(delIds)))
          .get();
      for (final title in titlesByCat) {
        final target =
            _resolveActiveCategoryId(title.categoryFk, deletedCategories)!;
        await _ensureCategoryExists(target);
        await (db.update(db.associatedTitles)
              ..where((t) =>
                  t.associatedTitlePk.equals(title.associatedTitlePk)))
            .write(AssociatedTitlesCompanion(categoryFk: Value(target)));
      }
      final subCats = await (db.select(db.categories)
            ..where((c) => c.mainCategoryPk.isIn(delIds)))
          .get();
      for (final sub in subCats) {
        if (deletedCategories.containsKey(sub.categoryPk)) {
          await (db.update(db.categories)
                ..where((c) => c.categoryPk.equals(sub.categoryPk)))
              .write(const CategoriesCompanion(mainCategoryPk: Value(null)));
          continue;
        }
        final target = _resolveActiveCategoryId(
          sub.mainCategoryPk,
          deletedCategories,
          allowNull: true,
        );
        if (target != null) {
          await _ensureCategoryExists(target);
        }
        await (db.update(db.categories)
              ..where((c) => c.categoryPk.equals(sub.categoryPk)))
            .write(CategoriesCompanion(mainCategoryPk: Value(target)));
      }
      await (db.delete(db.categoryBudgetLimits)
            ..where((l) => l.categoryFk.isIn(delIds)))
          .go();
    }

    if (deletedBudgets.isNotEmpty) {
      await (db.delete(db.categoryBudgetLimits)
            ..where((l) => l.budgetFk.isIn(deletedBudgets)))
          .go();
    }

    if (deletedObjectives.isNotEmpty) {
      await (db.update(db.transactions)
            ..where((t) => t.objectiveFk.isIn(deletedObjectives)))
          .write(const TransactionsCompanion(objectiveFk: Value(null)));
      await (db.update(db.transactions)
            ..where((t) => t.objectiveLoanFk.isIn(deletedObjectives)))
          .write(const TransactionsCompanion(objectiveLoanFk: Value(null)));
    }

    if (deletedWallets.isNotEmpty) {
      final delWalletIds =
          deletedWallets.keys.where((id) => id != '0').toList();
      if (delWalletIds.isNotEmpty) {
        final txs = await (db.select(db.transactions)
              ..where((t) => t.walletFk.isIn(delWalletIds)))
            .get();
        for (final tx in txs) {
          final target = _resolveActiveWalletId(tx.walletFk, deletedWallets);
          await _ensureWalletExists(target);
          await (db.update(db.transactions)
                ..where((t) => t.transactionPk.equals(tx.transactionPk)))
              .write(TransactionsCompanion(walletFk: Value(target)));
        }
        final objs = await (db.select(db.objectives)
              ..where((o) => o.walletFk.isIn(delWalletIds)))
            .get();
        for (final o in objs) {
          final target = _resolveActiveWalletId(o.walletFk, deletedWallets);
          await _ensureWalletExists(target);
          await (db.update(db.objectives)
                ..where((x) => x.objectivePk.equals(o.objectivePk)))
              .write(ObjectivesCompanion(walletFk: Value(target)));
        }
        final buds = await (db.select(db.budgets)
              ..where((b) => b.walletFk.isIn(delWalletIds)))
            .get();
        for (final b in buds) {
          final target = _resolveActiveWalletId(b.walletFk, deletedWallets);
          await _ensureWalletExists(target);
          await (db.update(db.budgets)
                ..where((x) => x.budgetPk.equals(b.budgetPk)))
              .write(BudgetsCompanion(walletFk: Value(target)));
        }
        final lims = await (db.select(db.categoryBudgetLimits)
              ..where((l) => l.walletFk.isIn(delWalletIds)))
            .get();
        for (final l in lims) {
          final target = _resolveActiveWalletId(l.walletFk, deletedWallets);
          await _ensureWalletExists(target);
          await (db.update(db.categoryBudgetLimits)
                ..where((x) => x.categoryLimitPk.equals(l.categoryLimitPk)))
              .write(CategoryBudgetLimitsCompanion(walletFk: Value(target)));
        }
      }
    }
  }

  @override
  Future<void> consumeMcpInboxPayload(Map<String, dynamic> payload) async {
    final mode = (payload['mode'] ?? 'pending').toString();
    final title = (payload['merchant_or_title'] ?? 'MCP Entry').toString();
    final amountMinor = (payload['amount_minor'] as num?)?.toInt() ?? 0;
    if (amountMinor <= 0) return;

    final direction = (payload['direction'] ?? 'expense').toString();
    final rawKey = (payload['idempotency_key'] ?? '').toString().trim();
    final idempotencyKey = rawKey.isNotEmpty ? rawKey : _uuid.v4();
    final entityId =
        (payload['entity_id'] ?? 'mcp_$idempotencyKey').toString();
    final walletId = payload['wallet_id']?.toString();
    final categoryId = payload['category_id']?.toString();
    final isRefund = payload['is_refund'] == true;
    final rawNote = (payload['note'] ?? 'MCP: $title').toString();

    final now = DateTime.now().toUtc();
    final occurredAt =
        DateTime.tryParse((payload['occurred_at'] ?? '').toString())?.toUtc() ??
            now;

    if (mode == 'direct') {
      final existingTx = await (db.select(db.transactions)
            ..where((t) => t.transactionPk.equals(entityId)))
          .getSingleOrNull();
      if (existingTx != null) return;

      final resolvedWallet =
          (walletId != null && walletId.isNotEmpty) ? walletId : '0';
      final resolvedCategory = (categoryId != null && categoryId.isNotEmpty)
          ? categoryId
          : (isRefund ? 'refund' : 'other');
      await _ensureWalletExists(resolvedWallet);
      await _ensureCategoryExists(resolvedCategory);

      final isIncome = direction == 'income' || isRefund;
      final excludeList = direction == 'transfer'
          ? const ['transfer_excluded']
          : (isRefund ? const ['refund_credit'] : null);
      final finalNote = isRefund && !rawNote.startsWith('[Hoàn tiền]')
          ? '[Hoàn tiền] $rawNote'
          : rawNote;

      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: Value(entityId),
              name: title,
              amount: VndAmountMapper.toCashewSignedDouble(
                amountMinor,
                isIncome: isIncome,
              ),
              note: finalNote,
              categoryFk: resolvedCategory,
              walletFk: Value(resolvedWallet),
              dateCreated: Value(occurredAt),
              dateTimeModified: Value(now),
              income: Value(isIncome),
              paid: const Value(true),
              budgetFksExclude: Value(excludeList),
            ),
            mode: InsertMode.insertOrIgnore,
          );

      await appendLocalOp(
        DeltaOp(
          opId: _uuid.v4(),
          deviceId: deviceId,
          entityType: 'transaction',
          entityId: entityId,
          opType: 'upsert',
          payload: {
            'transaction_pk': entityId,
            'name': title,
            'amount_minor': amountMinor,
            'direction': isIncome ? 'income' : 'expense',
            'note': finalNote,
            'category_fk': resolvedCategory,
            'wallet_fk': resolvedWallet,
            'occurred_at': occurredAt.toIso8601String(),
            'date_time_modified': now.toIso8601String(),
            if (excludeList != null) 'budget_fks_exclude': excludeList,
            'idempotency_key': idempotencyKey,
          },
          hlcTimestamp: _clock.tick().serialize(),
        ),
      );
      V2ChangelogRecorder.onDatabaseChangedForWidgets?.call();
      return;
    }

    // Default `mode == 'pending'`: enqueue to Tinder review inbox + publish delta op
    final existingPending = await (db.select(db.pendingTransactions)
          ..where((t) =>
              t.dedupeHash.equals(idempotencyKey) | t.id.equals(entityId)))
        .getSingleOrNull();
    if (existingPending != null) return;

    final resolvedWallet =
        (walletId != null && walletId.isNotEmpty) ? walletId : '0';
    final resolvedCategory = (categoryId != null && categoryId.isNotEmpty)
        ? categoryId
        : (isRefund ? 'refund' : 'other');
    final effectiveDirection = isRefund ? 'income' : direction;
    final finalSnippet = isRefund && !rawNote.startsWith('[Hoàn tiền]')
        ? '[Hoàn tiền] $rawNote'
        : rawNote;

    await db.into(db.pendingTransactions).insert(
          PendingTransactionsCompanion.insert(
            id: entityId,
            source: 'mcp',
            merchantOrTitle: title,
            amountMinor: amountMinor,
            direction: effectiveDirection,
            suggestedWalletId: Value(resolvedWallet),
            suggestedCategoryId: Value(resolvedCategory),
            confidence: const Value(0.95),
            dedupeHash: idempotencyKey,
            status: const Value('pending'),
            occurredAt: occurredAt,
            createdAt: now,
            sanitizedSnippet: finalSnippet,
          ),
          mode: InsertMode.insertOrIgnore,
        );

    await appendLocalOp(
      DeltaOp(
        opId: _uuid.v4(),
        deviceId: deviceId,
        entityType: 'pending_transaction',
        entityId: entityId,
        opType: 'upsert',
        payload: {
          'id': entityId,
          'source': 'mcp',
          'raw_app_pkg': null,
          'merchant_or_title': title,
          'amount_minor': amountMinor,
          'direction': effectiveDirection,
          'paired_pending_id': null,
          'suggested_wallet_id': resolvedWallet,
          'suggested_category_id': resolvedCategory,
          'confidence': 0.95,
          'dedupe_hash': idempotencyKey,
          'idempotency_key': idempotencyKey,
          'status': 'pending',
          'occurred_at': occurredAt.toIso8601String(),
          'created_at': now.toIso8601String(),
          'sanitized_snippet': finalSnippet,
        },
        hlcTimestamp: _clock.tick().serialize(),
      ),
    );
  }

  Future<LedgerSnapshot> _readPersistedBaseSnapshot() async {
    final row = await (db.select(db.appSettings)
          ..where((s) => s.settingsPk.equals(snapshotSettingsPk)))
        .getSingleOrNull();
    if (row == null || row.settingsJSON.isEmpty) {
      return LedgerSnapshot.empty();
    }
    try {
      return LedgerSnapshot.fromJsonString(row.settingsJSON);
    } catch (_) {
      return LedgerSnapshot.empty();
    }
  }

  Future<void> _writePersistedBaseSnapshot(LedgerSnapshot snapshot) async {
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion(
            settingsPk: const Value(snapshotSettingsPk),
            settingsJSON: Value(snapshot.toJsonString()),
            dateUpdated: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<void> _applyWalletRecord(SyncEntityRecord rec) async {
    final data = rec.data;
    final name = data['name']?.toString();
    if (name == null || name.isEmpty) return;
    final currency = data['currency']?.toString() ?? 'vnd';
    final decimals = (data['decimals'] as num?)?.toInt() ?? 0;
    final colour = data.containsKey('colour') ? data['colour']?.toString() : null;
    final iconName =
        data.containsKey('icon_name') ? data['icon_name']?.toString() : null;
    final currencyFormat = data.containsKey('currency_format')
        ? data['currency_format']?.toString()
        : null;
    final order = _parseNullableInt(data['order']);
    final dateCreated = _parseNullableUtcDate(data['date_created']);
    final dateTimeModified = _parseNullableUtcDate(data['date_time_modified']);
    // home_page_widget_display is intentionally treated as local per-device UI
    // state: existing wallets preserve their local pin settings, and newly
    // synced wallets default to showing in both WalletSwitcher and WalletList.

    final existing = await (db.select(db.wallets)
          ..where((w) => w.walletPk.equals(rec.entityId)))
        .getSingleOrNull();
    if (existing != null) {
      await (db.update(db.wallets)
            ..where((w) => w.walletPk.equals(rec.entityId)))
          .write(
        WalletsCompanion(
          name: Value(name),
          currency: Value(currency),
          decimals: Value(decimals),
          colour: data.containsKey('colour')
              ? Value(colour)
              : const Value.absent(),
          iconName: data.containsKey('icon_name')
              ? Value(iconName)
              : const Value.absent(),
          currencyFormat: data.containsKey('currency_format')
              ? Value(currencyFormat)
              : const Value.absent(),
          order: order != null ? Value(order) : const Value.absent(),
          dateCreated: dateCreated != null
              ? Value(dateCreated)
              : const Value.absent(),
          dateTimeModified: data.containsKey('date_time_modified')
              ? Value(dateTimeModified)
              : const Value.absent(),
        ),
      );
      return;
    }
    await db.into(db.wallets).insert(
          WalletsCompanion.insert(
            walletPk: Value(rec.entityId),
            name: name,
            order: order ?? 0,
            currency: Value(currency),
            decimals: Value(decimals),
            colour: Value(colour),
            iconName: Value(iconName),
            currencyFormat: Value(currencyFormat),
            dateCreated: dateCreated != null
                ? Value(dateCreated)
                : const Value.absent(),
            dateTimeModified: dateTimeModified != null
                ? Value(dateTimeModified)
                : const Value.absent(),
            homePageWidgetDisplay: Value(defaultWalletHomePageWidgetDisplay),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyCategoryRecord(
    SyncEntityRecord rec,
    Map<String, String?> deletedCategories,
  ) async {
    final data = rec.data;
    final name = data['name']?.toString();
    if (name == null || name.isEmpty) return;
    final isIncome = data['income'] == true;
    final colour = data.containsKey('colour') ? data['colour']?.toString() : null;
    final iconName =
        data.containsKey('icon_name') ? data['icon_name']?.toString() : null;
    final emojiIconName = data.containsKey('emoji_icon_name')
        ? data['emoji_icon_name']?.toString()
        : null;
    final order = _parseNullableInt(data['order']);
    final dateCreated = _parseNullableUtcDate(data['date_created']);
    final dateTimeModified = _parseNullableUtcDate(data['date_time_modified']);
    final methodAdded = data.containsKey('method_added')
        ? _parseEnumByIndex(data['method_added'], MethodAdded.values)
        : null;
    final rawMainPk = data.containsKey('main_category_pk')
        ? data['main_category_pk']?.toString()
        : null;
    final mainCategoryPk = rawMainPk != null && rawMainPk.isNotEmpty
        ? _resolveActiveCategoryId(rawMainPk, deletedCategories, allowNull: true)
        : null;
    if (mainCategoryPk != null && mainCategoryPk.isNotEmpty) {
      await _ensureCategoryExists(mainCategoryPk);
    }

    final existing = await (db.select(db.categories)
          ..where((c) => c.categoryPk.equals(rec.entityId)))
        .getSingleOrNull();
    if (existing != null) {
      await (db.update(db.categories)
            ..where((c) => c.categoryPk.equals(rec.entityId)))
          .write(
        CategoriesCompanion(
          name: Value(name),
          income: Value(isIncome),
          colour: data.containsKey('colour')
              ? Value(colour)
              : const Value.absent(),
          iconName: data.containsKey('icon_name')
              ? Value(iconName)
              : const Value.absent(),
          emojiIconName: data.containsKey('emoji_icon_name')
              ? Value(emojiIconName)
              : const Value.absent(),
          order: order != null ? Value(order) : const Value.absent(),
          dateCreated: dateCreated != null
              ? Value(dateCreated)
              : const Value.absent(),
          dateTimeModified: data.containsKey('date_time_modified')
              ? Value(dateTimeModified)
              : const Value.absent(),
          methodAdded: data.containsKey('method_added')
              ? Value(methodAdded)
              : const Value.absent(),
          mainCategoryPk: data.containsKey('main_category_pk')
              ? Value(mainCategoryPk)
              : const Value.absent(),
        ),
      );
      return;
    }
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: Value(rec.entityId),
            name: name,
            order: order ?? 0,
            income: Value(isIncome),
            colour: Value(colour),
            iconName: Value(iconName),
            emojiIconName: Value(emojiIconName),
            dateCreated: dateCreated != null
                ? Value(dateCreated)
                : const Value.absent(),
            dateTimeModified: dateTimeModified != null
                ? Value(dateTimeModified)
                : const Value.absent(),
            methodAdded: Value(methodAdded),
            mainCategoryPk: Value(mainCategoryPk),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyBudgetRecord(
    SyncEntityRecord rec,
    Map<String, String?> deletedWallets,
  ) async {
    final data = rec.data;
    final name = data['name']?.toString();
    final amount = data.containsKey('amount')
        ? (data['amount'] as num?)?.toDouble()
        : (data['amount_minor'] as num?)?.toDouble();
    if (name == null || name.isEmpty || amount == null) return;

    final startDate =
        DateTime.tryParse((data['start_date'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();
    final endDate =
        DateTime.tryParse((data['end_date'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();
    final walletFks = (data['wallet_fks'] as List?)
        ?.map((e) => e.toString())
        .toList();
    final categoryFks = (data['category_fks'] as List?)
        ?.map((e) => e.toString())
        .toList();
    final categoryFksExclude = (data['category_fks_exclude'] as List?)
        ?.map((e) => e.toString())
        .toList();
    final income = data['income'] == true;
    final archived = data['archived'] == true;
    final periodLength = (data['period_length'] as num?)?.toInt() ?? 30;
    final colour = data.containsKey('colour') ? data['colour']?.toString() : null;
    final addedTransactionsOnly = data['added_transactions_only'] is bool
        ? data['added_transactions_only'] as bool
        : null;
    final reoccurrence = data.containsKey('reoccurrence')
        ? _parseEnumByIndex(data['reoccurrence'], BudgetReoccurence.values)
        : null;
    final dateCreated = _parseNullableUtcDate(data['date_created']);
    final dateTimeModified = _parseNullableUtcDate(data['date_time_modified']);
    final pinned = data['pinned'] is bool ? data['pinned'] as bool : null;
    final order = _parseNullableInt(data['order']);
    final resolvedWalletFk = _resolveActiveWalletId(
      data['wallet_fk']?.toString(),
      deletedWallets,
    );
    final budgetTransactionFilters =
        data.containsKey('budget_transaction_filters')
            ? (data['budget_transaction_filters'] as List?)
                ?.map((e) =>
                    _parseEnumByIndex(e, BudgetTransactionFilters.values))
                .whereType<BudgetTransactionFilters>()
                .toList()
            : null;
    final memberTransactionFilters =
        data.containsKey('member_transaction_filters')
            ? (data['member_transaction_filters'] as List?)
                ?.map((e) => e.toString())
                .toList()
            : null;
    final isAbsoluteSpendingLimit = data['is_absolute_spending_limit'] is bool
        ? data['is_absolute_spending_limit'] as bool
        : null;

    final existing = await (db.select(db.budgets)
          ..where((b) => b.budgetPk.equals(rec.entityId)))
        .getSingleOrNull();
    if (existing != null) {
      if (data.containsKey('wallet_fk') &&
          existing.walletFk != resolvedWalletFk) {
        await _ensureWalletExists(resolvedWalletFk);
      }
      await (db.update(db.budgets)
            ..where((b) => b.budgetPk.equals(rec.entityId)))
          .write(
        BudgetsCompanion(
          name: Value(name),
          amount: Value(amount),
          colour: data.containsKey('colour')
              ? Value(colour)
              : const Value.absent(),
          startDate: Value(startDate),
          endDate: Value(endDate),
          walletFks: Value(walletFks),
          categoryFks: Value(categoryFks),
          categoryFksExclude: Value(categoryFksExclude),
          income: Value(income),
          archived: Value(archived),
          addedTransactionsOnly: addedTransactionsOnly != null
              ? Value(addedTransactionsOnly)
              : const Value.absent(),
          periodLength: Value(periodLength),
          reoccurrence: data.containsKey('reoccurrence')
              ? Value(reoccurrence)
              : const Value.absent(),
          dateCreated: dateCreated != null
              ? Value(dateCreated)
              : const Value.absent(),
          dateTimeModified: data.containsKey('date_time_modified')
              ? Value(dateTimeModified)
              : const Value.absent(),
          pinned: pinned != null ? Value(pinned) : const Value.absent(),
          order: order != null ? Value(order) : const Value.absent(),
          walletFk: data.containsKey('wallet_fk')
              ? Value(resolvedWalletFk)
              : const Value.absent(),
          budgetTransactionFilters:
              data.containsKey('budget_transaction_filters')
                  ? Value(budgetTransactionFilters)
                  : const Value.absent(),
          memberTransactionFilters:
              data.containsKey('member_transaction_filters')
                  ? Value(memberTransactionFilters)
                  : const Value.absent(),
          isAbsoluteSpendingLimit: isAbsoluteSpendingLimit != null
              ? Value(isAbsoluteSpendingLimit)
              : const Value.absent(),
        ),
      );
      return;
    }

    await _ensureWalletExists(resolvedWalletFk);
    await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            budgetPk: Value(rec.entityId),
            name: name,
            amount: amount,
            colour: Value(colour),
            startDate: startDate,
            endDate: endDate,
            walletFks: Value(walletFks),
            categoryFks: Value(categoryFks),
            categoryFksExclude: Value(categoryFksExclude),
            income: Value(income),
            archived: Value(archived),
            addedTransactionsOnly: addedTransactionsOnly != null
                ? Value(addedTransactionsOnly)
                : const Value.absent(),
            periodLength: periodLength,
            reoccurrence: Value(reoccurrence),
            dateCreated: dateCreated != null
                ? Value(dateCreated)
                : const Value.absent(),
            dateTimeModified: dateTimeModified != null
                ? Value(dateTimeModified)
                : const Value.absent(),
            pinned: pinned != null ? Value(pinned) : const Value.absent(),
            order: order ?? 0,
            walletFk: Value(resolvedWalletFk),
            budgetTransactionFilters: Value(budgetTransactionFilters),
            memberTransactionFilters: Value(memberTransactionFilters),
            isAbsoluteSpendingLimit: isAbsoluteSpendingLimit != null
                ? Value(isAbsoluteSpendingLimit)
                : const Value.absent(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyObjectiveRecord(
    SyncEntityRecord rec,
    Map<String, String?> deletedWallets,
  ) async {
    final data = rec.data;
    final name = data['name']?.toString();
    final amount = (data['amount'] as num?)?.toDouble();
    if (name == null || name.isEmpty || amount == null) return;

    final typeIndex = (data['type'] as num?)?.toInt() ?? 0;
    final safeType = ObjectiveType.values[
        typeIndex.clamp(0, ObjectiveType.values.length - 1)];
    final walletFk =
        _resolveActiveWalletId(data['wallet_fk']?.toString(), deletedWallets);
    await _ensureWalletExists(walletFk);

    final dateCreated =
        DateTime.tryParse((data['date_created'] ?? '').toString())
                ?.toUtc() ??
            DateTime.now().toUtc();
    final dateTimeModified = _parseNullableUtcDate(data['date_time_modified']);
    final endDateStr = data['end_date']?.toString();
    final endDate = endDateStr != null && endDateStr.isNotEmpty
        ? DateTime.tryParse(endDateStr)?.toUtc()
        : null;

    await db.into(db.objectives).insert(
          ObjectivesCompanion.insert(
            objectivePk: Value(rec.entityId),
            type: Value(safeType),
            name: name,
            amount: amount,
            order: (data['order'] as num?)?.toInt() ?? 0,
            colour: Value(data['colour']?.toString()),
            dateCreated: Value(dateCreated),
            endDate: Value(endDate),
            dateTimeModified: dateTimeModified != null
                ? Value(dateTimeModified)
                : const Value.absent(),
            iconName: Value(data['icon_name']?.toString()),
            emojiIconName: Value(data['emoji_icon_name']?.toString()),
            income: Value(data['income'] == true),
            pinned: Value(
                data['pinned'] is bool ? data['pinned'] as bool : true),
            archived: Value(data['archived'] == true),
            walletFk: Value(walletFk),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> _applyAssociatedTitleRecord(
    SyncEntityRecord rec,
    Map<String, String?> deletedCategories,
  ) async {
    final data = rec.data;
    final title = data['title']?.toString();
    if (title == null || title.isEmpty) return;
    final rawCat = data['category_fk']?.toString();
    final categoryFk = _resolveActiveCategoryId(rawCat, deletedCategories)!;
    await _ensureCategoryExists(categoryFk);

    final dateCreated = _parseNullableUtcDate(data['date_created']);
    final dateTimeModified = _parseNullableUtcDate(data['date_time_modified']);
    final order = _parseNullableInt(data['order']) ?? 0;
    final isExactMatch = data['is_exact_match'] == true;

    await db.into(db.associatedTitles).insert(
          AssociatedTitlesCompanion.insert(
            associatedTitlePk: Value(rec.entityId),
            categoryFk: categoryFk,
            title: title,
            order: order,
            dateCreated: dateCreated != null
                ? Value(dateCreated)
                : const Value.absent(),
            dateTimeModified: dateTimeModified != null
                ? Value(dateTimeModified)
                : const Value.absent(),
            isExactMatch: Value(isExactMatch),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> _applyCategoryBudgetLimitRecord(
    SyncEntityRecord rec,
    Map<String, String?> deletedCategories,
    Map<String, String?> deletedWallets,
    Set<String> deletedBudgets,
  ) async {
    final data = rec.data;
    final budgetFk = data['budget_fk']?.toString();
    final amount = (data['amount'] as num?)?.toDouble();
    if (budgetFk == null ||
        budgetFk.isEmpty ||
        amount == null ||
        deletedBudgets.contains(budgetFk)) {
      return;
    }
    final budgetRow = await (db.select(db.budgets)
          ..where((b) => b.budgetPk.equals(budgetFk)))
        .getSingleOrNull();
    if (budgetRow == null) return;

    final rawCat = data['category_fk']?.toString();
    if (rawCat != null && deletedCategories.containsKey(rawCat)) {
      return;
    }
    final categoryFk = _resolveActiveCategoryId(rawCat, deletedCategories)!;
    await _ensureCategoryExists(categoryFk);
    final walletFk =
        _resolveActiveWalletId(data['wallet_fk']?.toString(), deletedWallets);
    await _ensureWalletExists(walletFk);
    final dateTimeModified = _parseNullableUtcDate(data['date_time_modified']);

    await db.into(db.categoryBudgetLimits).insert(
          CategoryBudgetLimitsCompanion.insert(
            categoryLimitPk: Value(rec.entityId),
            categoryFk: categoryFk,
            budgetFk: budgetFk,
            amount: amount,
            walletFk: Value(walletFk),
            dateTimeModified: dateTimeModified != null
                ? Value(dateTimeModified)
                : const Value.absent(),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> _upsertTransactionRecord(
    SyncEntityRecord rec, {
    required bool linkPairedFk,
    required Map<String, String?> deletedCategories,
    required Map<String, String?> deletedWallets,
    required Set<String> deletedObjectives,
  }) async {
    final data = rec.data;
    final amountMinor = (data['amount_minor'] as num?)?.toInt() ?? 0;
    if (amountMinor <= 0 && !data.containsKey('amount')) return;

    final existing = await (db.select(db.transactions)
          ..where((t) => t.transactionPk.equals(rec.entityId)))
        .getSingleOrNull();

    final direction = (data['direction'] ?? 'expense').toString();
    final isIncome = direction == 'income' || data['income'] == true;
    final rawWalletFk =
        (data['wallet_fk'] ?? data['wallet_id'] ?? existing?.walletFk ?? '0')
            .toString();
    final rawCategoryFk =
        (data['category_fk'] ?? data['category_id'] ?? existing?.categoryFk ?? 'other')
            .toString();
    final walletFk = _resolveActiveWalletId(rawWalletFk, deletedWallets);
    final categoryFk = _resolveActiveCategoryId(rawCategoryFk, deletedCategories)!;
    await _ensureWalletExists(walletFk);
    await _ensureCategoryExists(categoryFk);

    final String? rawSubCategoryFk = data.containsKey('sub_category_fk')
        ? data['sub_category_fk']?.toString()
        : existing?.subCategoryFk;
    final String? subCategoryFk = (rawSubCategoryFk != null &&
            rawSubCategoryFk.isNotEmpty)
        ? _resolveActiveCategoryId(
            rawSubCategoryFk,
            deletedCategories,
            allowNull: true,
          )
        : null;
    if (subCategoryFk != null && subCategoryFk.isNotEmpty) {
      await _ensureCategoryExists(subCategoryFk);
    }

    final rawAmount = data.containsKey('amount')
        ? (data['amount'] as num).toDouble()
        : VndAmountMapper.toCashewSignedDouble(amountMinor, isIncome: isIncome);
    final occurredAt = DateTime.tryParse(
          (data['occurred_at'] ?? data['date_created'] ?? '').toString(),
        )?.toUtc() ??
        existing?.dateCreated ??
        DateTime.now().toUtc();
    final modifiedAt = DateTime.tryParse(
          (data['date_time_modified'] ?? '').toString(),
        )?.toUtc() ??
        existing?.dateTimeModified ??
        DateTime.now().toUtc();
    final excludeList = data.containsKey('budget_fks_exclude')
        ? (data['budget_fks_exclude'] as List?)
            ?.map((e) => e.toString())
            .toList()
        : existing?.budgetFksExclude;

    final String? rawObjectiveFk = data.containsKey('objective_fk')
        ? data['objective_fk']?.toString()
        : existing?.objectiveFk;
    final String? objectiveFk =
        (rawObjectiveFk != null && !deletedObjectives.contains(rawObjectiveFk))
            ? rawObjectiveFk
            : null;
    final String? rawObjectiveLoanFk = data.containsKey('objective_loan_fk')
        ? data['objective_loan_fk']?.toString()
        : existing?.objectiveLoanFk;
    final String? objectiveLoanFk = (rawObjectiveLoanFk != null &&
            !deletedObjectives.contains(rawObjectiveLoanFk))
        ? rawObjectiveLoanFk
        : null;

    final bool paid =
        data['paid'] is bool ? data['paid'] as bool : (existing?.paid ?? true);
    final bool skipPaid = data['skip_paid'] is bool
        ? data['skip_paid'] as bool
        : (existing?.skipPaid ?? false);
    final TransactionSpecialType? specialType = data.containsKey('type')
        ? _parseEnumByIndex(data['type'], TransactionSpecialType.values)
        : existing?.type;
    final BudgetReoccurence? reoccurrence = data.containsKey('reoccurrence')
        ? _parseEnumByIndex(data['reoccurrence'], BudgetReoccurence.values)
        : existing?.reoccurrence;
    final int? periodLength = data.containsKey('period_length')
        ? _parseNullableInt(data['period_length'])
        : existing?.periodLength;
    final DateTime? endDate = data.containsKey('end_date')
        ? _parseNullableUtcDate(data['end_date'])
        : existing?.endDate;
    final bool? createdAnotherFutureTransaction =
        data.containsKey('created_another_future_transaction')
            ? (data['created_another_future_transaction'] is bool
                ? data['created_another_future_transaction'] as bool
                : null)
            : (existing?.createdAnotherFutureTransaction ?? false);
    final DateTime? originalDateDue = data.containsKey('original_date_due')
        ? _parseNullableUtcDate(data['original_date_due'])
        : existing?.originalDateDue;
    final bool? upcomingTransactionNotification =
        data.containsKey('upcoming_transaction_notification')
            ? (data['upcoming_transaction_notification'] is bool
                ? data['upcoming_transaction_notification'] as bool
                : null)
            : (existing?.upcomingTransactionNotification ?? true);

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: Value(rec.entityId),
            pairedTransactionFk: linkPairedFk
                ? Value(data['paired_transaction_fk']?.toString())
                : Value(data.containsKey('paired_transaction_fk')
                    ? null
                    : existing?.pairedTransactionFk),
            name: (data['name'] ??
                    data['merchant_or_title'] ??
                    existing?.name ??
                    'v2.common.transaction'.tr())
                .toString(),
            amount: rawAmount,
            note: (data['note'] ?? existing?.note ?? '').toString(),
            categoryFk: categoryFk,
            subCategoryFk: Value(subCategoryFk),
            walletFk: Value(walletFk),
            dateCreated: Value(occurredAt),
            dateTimeModified: Value(modifiedAt),
            originalDateDue: Value(originalDateDue),
            income: Value(isIncome),
            periodLength: Value(periodLength),
            reoccurrence: Value(reoccurrence),
            endDate: Value(endDate),
            upcomingTransactionNotification:
                Value(upcomingTransactionNotification),
            type: Value(specialType),
            paid: Value(paid),
            createdAnotherFutureTransaction:
                Value(createdAnotherFutureTransaction),
            skipPaid: Value(skipPaid),
            methodAdded: Value(existing?.methodAdded),
            transactionOwnerEmail: Value(existing?.transactionOwnerEmail),
            transactionOriginalOwnerEmail:
                Value(existing?.transactionOriginalOwnerEmail),
            sharedKey: Value(existing?.sharedKey),
            sharedOldKey: Value(existing?.sharedOldKey),
            sharedStatus: Value(existing?.sharedStatus),
            sharedDateUpdated: Value(existing?.sharedDateUpdated),
            sharedReferenceBudgetPk: Value(existing?.sharedReferenceBudgetPk),
            objectiveFk: Value(objectiveFk),
            objectiveLoanFk: Value(objectiveLoanFk),
            budgetFksExclude: Value(excludeList),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  T? _parseEnumByIndex<T extends Enum>(Object? raw, List<T> values) {
    final int? idx = _parseNullableInt(raw);
    if (idx == null || idx < 0 || idx >= values.length) return null;
    return values[idx];
  }

  int? _parseNullableInt(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString());
  }

  DateTime? _parseNullableUtcDate(Object? raw) {
    if (raw == null) return null;
    final String text = raw.toString();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text)?.toUtc();
  }

  Future<void> _applyPendingTransactionRecord(SyncEntityRecord rec) async {
    if (rec.deleted) {
      await (db.delete(db.pendingTransactions)
            ..where((t) => t.id.equals(rec.entityId)))
          .go();
      return;
    }

    final data = rec.data;
    final existing = await (db.select(db.pendingTransactions)
          ..where((t) => t.id.equals(rec.entityId)))
        .getSingleOrNull();

    if (existing != null) {
      await (db.update(db.pendingTransactions)
            ..where((t) => t.id.equals(rec.entityId)))
          .write(
        PendingTransactionsCompanion(
          status: data['status'] != null
              ? Value(data['status'].toString())
              : const Value.absent(),
          merchantOrTitle: data['merchant_or_title'] != null
              ? Value(data['merchant_or_title'].toString())
              : const Value.absent(),
          amountMinor: data['amount_minor'] != null
              ? Value((data['amount_minor'] as num).toInt())
              : const Value.absent(),
          direction: data['direction'] != null
              ? Value(data['direction'].toString())
              : const Value.absent(),
          pairedPendingId: data.containsKey('paired_pending_id')
              ? Value(data['paired_pending_id']?.toString())
              : const Value.absent(),
          suggestedWalletId: data.containsKey('suggested_wallet_id')
              ? Value(data['suggested_wallet_id']?.toString())
              : const Value.absent(),
          suggestedCategoryId: data.containsKey('suggested_category_id')
              ? Value(data['suggested_category_id']?.toString())
              : const Value.absent(),
          sanitizedSnippet: data['sanitized_snippet'] != null
              ? Value(data['sanitized_snippet'].toString())
              : const Value.absent(),
        ),
      );
      return;
    }

    if (!data.containsKey('merchant_or_title') ||
        !data.containsKey('amount_minor')) {
      return;
    }

    final now = DateTime.now().toUtc();
    await db.into(db.pendingTransactions).insert(
          PendingTransactionsCompanion.insert(
            id: rec.entityId,
            source: (data['source'] ?? 'notification').toString(),
            rawAppPkg: Value(data['raw_app_pkg']?.toString()),
            merchantOrTitle: data['merchant_or_title'].toString(),
            amountMinor: (data['amount_minor'] as num).toInt(),
            direction: (data['direction'] ?? 'expense').toString(),
            pairedPendingId: Value(data['paired_pending_id']?.toString()),
            suggestedWalletId: Value(data['suggested_wallet_id']?.toString()),
            suggestedCategoryId:
                Value(data['suggested_category_id']?.toString()),
            confidence: Value((data['confidence'] as num?)?.toDouble() ?? 0.8),
            dedupeHash: (data['dedupe_hash'] ?? rec.entityId).toString(),
            status: Value((data['status'] ?? 'pending').toString()),
            occurredAt:
                DateTime.tryParse((data['occurred_at'] ?? '').toString())
                        ?.toUtc() ??
                    now,
            createdAt:
                DateTime.tryParse((data['created_at'] ?? '').toString())
                        ?.toUtc() ??
                    now,
            sanitizedSnippet:
                (data['sanitized_snippet'] ?? data['merchant_or_title'])
                    .toString(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyMerchantRuleRecord(SyncEntityRecord rec) async {
    if (rec.deleted) {
      await (db.delete(db.merchantCategoryRules)
            ..where((r) => r.id.equals(rec.entityId)))
          .go();
      return;
    }
    final norm = rec.data['normalized_merchant']?.toString();
    final catId = rec.data['category_id']?.toString();
    if (norm == null || norm.isEmpty || catId == null || catId.isEmpty) return;

    final existingByNorm = await (db.select(db.merchantCategoryRules)
          ..where((r) => r.normalizedMerchant.equals(norm)))
        .getSingleOrNull();
    final updatedAt =
        DateTime.tryParse((rec.data['updated_at'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();
    final hitCount = (rec.data['hit_count'] as num?)?.toInt() ?? 1;
    final walletId = rec.data['wallet_id']?.toString();

    if (existingByNorm != null && existingByNorm.id != rec.entityId) {
      await (db.update(db.merchantCategoryRules)
            ..where((r) => r.id.equals(existingByNorm.id)))
          .write(
        MerchantCategoryRulesCompanion(
          categoryId: Value(catId),
          walletId: Value(walletId),
          hitCount: Value(hitCount),
          updatedAt: Value(updatedAt),
        ),
      );
      return;
    }

    await db.into(db.merchantCategoryRules).insert(
          MerchantCategoryRulesCompanion.insert(
            id: rec.entityId,
            normalizedMerchant: norm,
            categoryId: catId,
            walletId: Value(walletId),
            hitCount: Value(hitCount),
            updatedAt: updatedAt,
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> _applyIgnoreRuleRecord(SyncEntityRecord rec) async {
    if (rec.deleted) {
      await (db.delete(db.ignoreRules)..where((r) => r.id.equals(rec.entityId)))
          .go();
      return;
    }
    final regex = rec.data['keyword_regex']?.toString();
    if (regex == null || regex.isEmpty) return;

    await db.into(db.ignoreRules).insert(
          IgnoreRulesCompanion.insert(
            id: rec.entityId,
            packageName: Value(rec.data['package_name']?.toString()),
            keywordRegex: regex,
            hitCount: Value((rec.data['hit_count'] as num?)?.toInt() ?? 1),
            enabled: Value(rec.data['enabled'] is bool
                ? rec.data['enabled'] as bool
                : true),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> _ensureWalletExists(String walletPk) async {
    final existing = await (db.select(db.wallets)
          ..where((w) => w.walletPk.equals(walletPk)))
        .getSingleOrNull();
    if (existing != null) return;
    await db.into(db.wallets).insert(
          WalletsCompanion.insert(
            walletPk: Value(walletPk),
            name: walletPk == '0' ? 'v2.common.main_wallet_vnd'.tr() : walletPk,
            order: 0,
            currency: const Value('vnd'),
            decimals: const Value(0),
            homePageWidgetDisplay: Value(defaultWalletHomePageWidgetDisplay),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _ensureCategoryExists(String categoryPk) async {
    final existing = await (db.select(db.categories)
          ..where((c) => c.categoryPk.equals(categoryPk)))
        .getSingleOrNull();
    if (existing != null) return;
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: Value(categoryPk),
            name: _friendlyCategoryName(categoryPk),
            order: 0,
            income: Value(categoryPk == 'refund'),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  String _friendlyCategoryName(String id) {
    switch (id) {
      case 'coffee':
        return 'v2.cat.coffee'.tr();
      case 'food':
        return 'v2.cat.food'.tr();
      case 'transport':
        return 'v2.cat.transport'.tr();
      case 'groceries':
        return 'v2.cat.groceries'.tr();
      case 'bills':
        return 'v2.cat.bills'.tr();
      case 'refund':
        return 'v2.cat.refund'.tr();
      case 'other':
        return 'v2.cat.other'.tr();
      default:
        return id;
    }
  }

  Future<void> _applyStockConfigRecord(SyncEntityRecord rec) async {
    final d = rec.data;
    final walletPk = (d['wallet_pk'] ?? rec.entityId).toString();
    if (walletPk.isEmpty) return;
    final updatedAt =
        DateTime.tryParse((d['updated_at'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();
    final isDeleted = rec.deleted || d['deleted'] == true;
    await db.into(db.walletStockConfigs).insertOnConflictUpdate(
          WalletStockConfigsCompanion.insert(
            walletPk: walletPk,
            accountType: Value((d['account_type'] ?? 'securities').toString()),
            brokerBrandId: Value(d['broker_brand_id']?.toString()),
            buyFeeRatePct: Value((d['buy_fee_rate_pct'] as num?)?.toDouble() ?? 0.15),
            sellFeeRatePct: Value((d['sell_fee_rate_pct'] as num?)?.toDouble() ?? 0.15),
            sellTaxRatePct: Value((d['sell_tax_rate_pct'] as num?)?.toDouble() ?? 0.10),
            dividendTaxRatePct:
                Value((d['dividend_tax_rate_pct'] as num?)?.toDouble() ?? 5.0),
            marginInterestRatePct:
                Value((d['margin_interest_rate_pct'] as num?)?.toDouble() ?? 12.0),
            excludeTradesFromSpending:
                Value(d['exclude_trades_from_spending'] != false),
            countDividendAsIncome:
                Value(d['count_dividend_as_income'] != false),
            deleted: Value(isDeleted),
            updatedAt: updatedAt,
          ),
        );
  }

  Future<void> _applyStockTradeRecord(SyncEntityRecord rec) async {
    final d = rec.data;
    final id = (d['id'] ?? rec.entityId).toString();
    final walletFk = (d['wallet_fk'] ?? '').toString();
    if (id.isEmpty || walletFk.isEmpty) return;
    final now = DateTime.now().toUtc();
    final executedAt =
        DateTime.tryParse((d['executed_at'] ?? '').toString())?.toUtc() ?? now;
    final settleRaw = d['settle_at']?.toString();
    final settleAt = (settleRaw != null && settleRaw.isNotEmpty)
        ? DateTime.tryParse(settleRaw)?.toUtc()
        : null;
    final createdAt =
        DateTime.tryParse((d['created_at'] ?? '').toString())?.toUtc() ??
            executedAt;
    final updatedAt =
        DateTime.tryParse((d['updated_at'] ?? '').toString())?.toUtc() ?? now;
    final isDeleted = rec.deleted || d['deleted'] == true;
    await db.into(db.stockTrades).insertOnConflictUpdate(
          StockTradesCompanion.insert(
            id: id,
            walletFk: walletFk,
            symbol: (d['symbol'] ?? '').toString().toUpperCase(),
            side: (d['side'] ?? 'buy').toString(),
            quantity: Value((d['quantity'] as num?)?.toInt() ?? 0),
            priceVnd: Value((d['price_vnd'] as num?)?.toInt() ?? 0),
            grossAmountVnd: Value((d['gross_amount_vnd'] as num?)?.toInt() ?? 0),
            feeVnd: Value((d['fee_vnd'] as num?)?.toInt() ?? 0),
            taxVnd: Value((d['tax_vnd'] as num?)?.toInt() ?? 0),
            syncCash: Value(d['sync_cash'] != false),
            linkedTransactionFk: Value(
              isDeleted ? null : d['linked_transaction_fk']?.toString(),
            ),
            executedAt: executedAt,
            settleAt: Value(settleAt),
            note: Value((d['note'] ?? '').toString()),
            deleted: Value(isDeleted),
            createdAt: createdAt,
            updatedAt: updatedAt,
          ),
        );
  }

  Future<void> _applyInstalledPluginRecord(SyncEntityRecord rec) async {
    final pluginId =
        (rec.data['plugin_id'] ?? rec.entityId).toString().trim();
    if (pluginId.isEmpty) return;
    if (rec.deleted) {
      await (db.delete(db.installedPlugins)
            ..where((t) => t.pluginId.equals(pluginId)))
          .go();
      return;
    }
    final d = rec.data;
    final name = (d['name'] ?? pluginId).toString();
    final activeVersion = (d['active_version'] ?? '').toString();
    final manifestJson = (d['manifest_json'] ?? '{}').toString();
    final sha256 = (d['package_sha256'] ?? '').toString();
    if (activeVersion.isEmpty) return;
    final enabled = d['enabled'] != false;
    final isOfficialSigned = d['is_official_signed'] == true;
    final installedAt = _parseNullableUtcDate(d['installed_at']) ??
        DateTime.now().toUtc();
    final updatedAt =
        _parseNullableUtcDate(d['updated_at']) ?? DateTime.now().toUtc();

    final existing = await (db.select(db.installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .getSingleOrNull();
    if (existing == null) {
      // Package archive files live on device storage; mark missing_files until
      // the user downloads/reconciles them on this device.
      await db.into(db.installedPlugins).insertOnConflictUpdate(
            InstalledPluginsCompanion.insert(
              pluginId: pluginId,
              name: name,
              activeVersion: activeVersion,
              previousVersion: Value(d['previous_version']?.toString()),
              pendingVersion: const Value(null),
              installState: const Value('missing_files'),
              activeVerified: const Value(false),
              isOfficialSigned: Value(isOfficialSigned),
              enabled: Value(enabled),
              manifestJson: manifestJson,
              packageSha256: sha256,
              installedAt: Value(installedAt),
              updatedAt: Value(updatedAt),
            ),
          );
      return;
    }
    // Preserve local installState / activeVerified when already installed locally.
    if (updatedAt.isAfter(existing.updatedAt) ||
        existing.enabled != enabled ||
        existing.name != name) {
      await (db.update(db.installedPlugins)
            ..where((t) => t.pluginId.equals(pluginId)))
          .write(
        InstalledPluginsCompanion(
          name: Value(name),
          enabled: Value(enabled),
          isOfficialSigned: Value(isOfficialSigned),
          updatedAt: Value(updatedAt),
        ),
      );
    }
  }

  Future<void> _applyPluginStorageRecord(SyncEntityRecord rec) async {
    final sep = rec.entityId.indexOf('::');
    final pluginId = (rec.data['plugin_id'] ??
            (sep >= 0 ? rec.entityId.substring(0, sep) : ''))
        .toString();
    final key = (rec.data['storage_key'] ??
            (sep >= 0 ? rec.entityId.substring(sep + 2) : ''))
        .toString();
    if (pluginId.isEmpty || key.isEmpty) return;
    if (!FinaMapSyncPolicy.shouldSyncPluginStorage(pluginId) ||
        !AiCopilotSyncPolicy.shouldSyncPluginStorage(pluginId)) return;
    if (rec.deleted) {
      await (db.delete(db.pluginStorageEntries)
            ..where(
                (t) => t.pluginId.equals(pluginId) & t.storageKey.equals(key)))
          .go();
      return;
    }
    final valueJson = (rec.data['value_json'] ?? 'null').toString();
    final byteSize = (rec.data['byte_size'] as num?)?.toInt() ??
        utf8.encode(valueJson).length;
    final updatedAt =
        _parseNullableUtcDate(rec.data['updated_at']) ?? DateTime.now().toUtc();
    await db.into(db.pluginStorageEntries).insertOnConflictUpdate(
          PluginStorageEntriesCompanion.insert(
            pluginId: pluginId,
            storageKey: key,
            valueJson: valueJson,
            byteSize: byteSize,
            updatedAt: Value(updatedAt),
          ),
        );
  }

  Future<void> _applyPluginReceiptRecord(SyncEntityRecord rec) async {
    final sep = rec.entityId.indexOf('::');
    final pluginId = (rec.data['plugin_id'] ??
            (sep >= 0 ? rec.entityId.substring(0, sep) : ''))
        .toString();
    final key = (rec.data['idempotency_key'] ??
            (sep >= 0 ? rec.entityId.substring(sep + 2) : ''))
        .toString();
    if (pluginId.isEmpty || key.isEmpty) return;
    if (rec.deleted) {
      await (db.delete(db.pluginProposalReceipts)
            ..where((t) =>
                t.pluginId.equals(pluginId) & t.idempotencyKey.equals(key)))
          .go();
      return;
    }
    final targetType = (rec.data['target_type'] ?? 'pending_inbox').toString();
    final targetId = (rec.data['target_id'] ?? '').toString();
    final createdAt =
        _parseNullableUtcDate(rec.data['created_at']) ?? DateTime.now().toUtc();
    await db.into(db.pluginProposalReceipts).insertOnConflictUpdate(
          PluginProposalReceiptsCompanion.insert(
            pluginId: pluginId,
            idempotencyKey: key,
            targetType: targetType,
            targetId: targetId,
            createdAt: Value(createdAt),
          ),
        );
  }

  Future<void> _applyAppPrefsRecord(SyncEntityRecord rec) async {
    if (rec.deleted || rec.entityId != 'asset_packs') return;
    try {
      final iconId = (rec.data['active_icon_pack_id'] ?? '').toString();
      final fontId = (rec.data['active_font_pack_id'] ?? '').toString();
      final rawDecor = rec.data['active_decor_pack_ids'];
      final decorIds = rawDecor is List
          ? (rawDecor
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
            ..sort())
          : ((rawDecor?.toString() ?? '')
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList()
            ..sort());
      await updateSettings(
        kSettingActiveIconPackId,
        iconId,
        updateGlobalState: true,
      );
      await updateSettings(
        kSettingActiveFontPackId,
        fontId,
        updateGlobalState: true,
      );
      await updateSettings(
        kSettingActiveDecorPackIds,
        decorIds.join(','),
        updateGlobalState: true,
      );
      // Monotonic unlock: old payloads missing this key or remote `false`
      // never revoke an already-unlocked local flag.
      if (rec.data['ginger_cat_unlocked'] == true) {
        await updateSettings(
          kSettingGingerCatUnlocked,
          true,
          updateGlobalState: true,
        );
        AssetPackRuntime.gingerCatUnlocked.value = true;
      }
    } catch (_) {
      // Ignore in headless unit tests where settings aren't initialized.
    }
  }

  DeltaOp _rowToDeltaOp(SyncChangelogEntry row) {
    Map<String, dynamic> payload = const {};
    try {
      payload = Map<String, dynamic>.from(
        jsonDecode(row.payloadJson) as Map? ?? const {},
      );
    } catch (_) {}
    return DeltaOp(
      opId: row.opId,
      deviceId: row.deviceId,
      entityType: row.entityType,
      entityId: row.entityId,
      opType: row.opType,
      payload: payload,
      hlcTimestamp: row.hlcTimestamp,
    );
  }
}

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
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
      final payload = <String, dynamic>{
        'wallet_pk': w.walletPk,
        'name': w.name,
        'currency': w.currency,
        'decimals': w.decimals,
      };
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'wallet',
        entityId: w.walletPk,
        payload: payload,
      );
    }

    final categories = await db.select(db.categories).get();
    for (final c in categories) {
      final payload = <String, dynamic>{
        'category_pk': c.categoryPk,
        'name': c.name,
        'income': c.income,
        'colour': c.colour,
        'main_category_pk': c.mainCategoryPk,
      };
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'category',
        entityId: c.categoryPk,
        payload: payload,
      );
    }

    final budgets = await db.select(db.budgets).get();
    for (final b in budgets) {
      final payload = <String, dynamic>{
        'budget_pk': b.budgetPk,
        'name': b.name,
        'amount_minor': VndAmountMapper.toMinorInt(b.amount),
        'start_date': b.startDate.toUtc().toIso8601String(),
        'end_date': b.endDate.toUtc().toIso8601String(),
        'wallet_fks': b.walletFks ?? const <String>[],
        'category_fks': b.categoryFks ?? const <String>[],
        'category_fks_exclude': b.categoryFksExclude ?? const <String>[],
        'income': b.income,
        'archived': b.archived,
        'period_length': b.periodLength,
      };
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'budget',
        entityId: b.budgetPk,
        payload: payload,
      );
    }

    final objectives = await db.select(db.objectives).get();
    for (final o in objectives) {
      final payload = <String, dynamic>{
        'objective_pk': o.objectivePk,
        'type': o.type.index,
        'name': o.name,
        'amount': o.amount,
        'order': o.order,
        'colour': o.colour,
        'date_created': o.dateCreated.toUtc().toIso8601String(),
        'end_date': o.endDate?.toUtc().toIso8601String(),
        'icon_name': o.iconName,
        'emoji_icon_name': o.emojiIconName,
        'income': o.income,
        'pinned': o.pinned,
        'archived': o.archived,
        'wallet_fk': o.walletFk,
      };
      await _appendIfCatalogChanged(
        snapshot: snapshot,
        clock: clock,
        entityType: 'objective',
        entityId: o.objectivePk,
        payload: payload,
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
    if (existing != null &&
        !existing.deleted &&
        jsonEncode(existing.data) == jsonEncode(payload)) {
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

  @override
  Future<void> applyMergedSnapshot(LedgerSnapshot snapshot) async {
    await db.transaction(() async {
      final walletRecords = <SyncEntityRecord>[];
      final categoryRecords = <SyncEntityRecord>[];
      final budgetRecords = <SyncEntityRecord>[];
      final objectiveRecords = <SyncEntityRecord>[];
      final nonDeletedTransactions = <SyncEntityRecord>[];
      final deletedTransactionIds = <String>[];
      final pendingRecords = <SyncEntityRecord>[];
      final merchantRuleRecords = <SyncEntityRecord>[];
      final ignoreRuleRecords = <SyncEntityRecord>[];
      final stockConfigRecords = <SyncEntityRecord>[];
      final stockTradeRecords = <SyncEntityRecord>[];

      for (final rec in snapshot.entities.values) {
        switch (rec.entityType) {
          case 'wallet':
            walletRecords.add(rec);
            break;
          case 'wallet_stock_config':
            stockConfigRecords.add(rec);
            break;
          case 'stock_trade':
            stockTradeRecords.add(rec);
            break;
          case 'category':
            categoryRecords.add(rec);
            break;
          case 'budget':
            budgetRecords.add(rec);
            break;
          case 'objective':
            objectiveRecords.add(rec);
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

      // 1. Apply catalog entities first so Foreign Keys exist before transactions/budgets
      for (final rec in walletRecords) {
        await _applyWalletRecord(rec);
      }
      // Insert main categories before subcategories
      categoryRecords.sort((a, b) {
        final aSub = a.data['main_category_pk'] != null ? 1 : 0;
        final bSub = b.data['main_category_pk'] != null ? 1 : 0;
        return aSub.compareTo(bSub);
      });
      for (final rec in categoryRecords) {
        await _applyCategoryRecord(rec);
      }
      for (final rec in budgetRecords) {
        await _applyBudgetRecord(rec);
      }
      for (final rec in objectiveRecords) {
        await _applyObjectiveRecord(rec);
      }

      // 2. Apply pending & rule records
      for (final rec in pendingRecords) {
        await _applyPendingTransactionRecord(rec);
      }
      for (final rec in merchantRuleRecords) {
        await _applyMerchantRuleRecord(rec);
      }
      for (final rec in ignoreRuleRecords) {
        await _applyIgnoreRuleRecord(rec);
      }

      // 3. Apply transaction deletions, then upserts (2-pass for pairedTransactionFk)
      for (final txId in deletedTransactionIds) {
        await (db.delete(db.transactions)
              ..where((t) => t.transactionPk.equals(txId)))
            .go();
      }
      for (final rec in nonDeletedTransactions) {
        await _upsertTransactionRecord(rec, linkPairedFk: false);
      }
      for (final rec in nonDeletedTransactions) {
        final pairedFk = rec.data['paired_transaction_fk']?.toString();
        if (pairedFk != null && pairedFk.isNotEmpty) {
          await (db.update(db.transactions)
                ..where((t) => t.transactionPk.equals(rec.entityId)))
              .write(TransactionsCompanion(
            pairedTransactionFk: Value(pairedFk),
          ));
        }
      }

      // 4. Apply securities wallet configs & stock trade ledger
      for (final rec in stockConfigRecords) {
        await _applyStockConfigRecord(rec);
      }
      for (final rec in stockTradeRecords) {
        await _applyStockTradeRecord(rec);
      }

      await _writePersistedBaseSnapshot(snapshot);
    });
    V2ChangelogRecorder.onDatabaseChangedForWidgets?.call();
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
    if (rec.deleted) {
      try {
        await (db.delete(db.wallets)
              ..where((w) => w.walletPk.equals(rec.entityId)))
            .go();
      } catch (_) {
        // Keep referenced wallet intact rather than violating FK constraints.
      }
      return;
    }
    final name = rec.data['name']?.toString();
    if (name == null || name.isEmpty) return;
    final currency = rec.data['currency']?.toString() ?? 'vnd';
    final decimals = (rec.data['decimals'] as num?)?.toInt() ?? 0;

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
        ),
      );
      return;
    }
    await db.into(db.wallets).insert(
          WalletsCompanion.insert(
            walletPk: Value(rec.entityId),
            name: name,
            order: 0,
            currency: Value(currency),
            decimals: Value(decimals),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyCategoryRecord(SyncEntityRecord rec) async {
    if (rec.deleted) {
      try {
        await (db.delete(db.categories)
              ..where((c) => c.categoryPk.equals(rec.entityId)))
            .go();
      } catch (_) {
        // Keep referenced category intact rather than violating FK constraints.
      }
      return;
    }
    final name = rec.data['name']?.toString();
    if (name == null || name.isEmpty) return;
    final isIncome = rec.data['income'] == true;
    final colour = rec.data['colour']?.toString();
    final mainCategoryPk = rec.data['main_category_pk']?.toString();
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
          colour: Value(colour),
          mainCategoryPk: Value(mainCategoryPk),
        ),
      );
      return;
    }
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: Value(rec.entityId),
            name: name,
            order: 0,
            income: Value(isIncome),
            colour: Value(colour),
            mainCategoryPk: Value(mainCategoryPk),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyBudgetRecord(SyncEntityRecord rec) async {
    if (rec.deleted) {
      await (db.delete(db.budgets)
            ..where((b) => b.budgetPk.equals(rec.entityId)))
          .go();
      return;
    }
    final name = rec.data['name']?.toString();
    final amountMinor = (rec.data['amount_minor'] as num?)?.toInt();
    if (name == null || name.isEmpty || amountMinor == null) return;

    final startDate =
        DateTime.tryParse((rec.data['start_date'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();
    final endDate =
        DateTime.tryParse((rec.data['end_date'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();
    final walletFks = (rec.data['wallet_fks'] as List?)
        ?.map((e) => e.toString())
        .toList();
    final categoryFks = (rec.data['category_fks'] as List?)
        ?.map((e) => e.toString())
        .toList();
    final categoryFksExclude = (rec.data['category_fks_exclude'] as List?)
        ?.map((e) => e.toString())
        .toList();
    final income = rec.data['income'] == true;
    final archived = rec.data['archived'] == true;
    final periodLength = (rec.data['period_length'] as num?)?.toInt() ?? 30;

    final existing = await (db.select(db.budgets)
          ..where((b) => b.budgetPk.equals(rec.entityId)))
        .getSingleOrNull();
    if (existing != null) {
      await (db.update(db.budgets)
            ..where((b) => b.budgetPk.equals(rec.entityId)))
          .write(
        BudgetsCompanion(
          name: Value(name),
          amount: Value(amountMinor.toDouble()),
          startDate: Value(startDate),
          endDate: Value(endDate),
          walletFks: Value(walletFks),
          categoryFks: Value(categoryFks),
          categoryFksExclude: Value(categoryFksExclude),
          income: Value(income),
          archived: Value(archived),
          periodLength: Value(periodLength),
        ),
      );
      return;
    }

    await db.into(db.budgets).insert(
          BudgetsCompanion.insert(
            budgetPk: Value(rec.entityId),
            name: name,
            amount: amountMinor.toDouble(),
            startDate: startDate,
            endDate: endDate,
            walletFks: Value(walletFks),
            categoryFks: Value(categoryFks),
            categoryFksExclude: Value(categoryFksExclude),
            income: Value(income),
            archived: Value(archived),
            periodLength: periodLength,
            order: 0,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _applyObjectiveRecord(SyncEntityRecord rec) async {
    if (rec.deleted) {
      await (db.delete(db.objectives)
            ..where((o) => o.objectivePk.equals(rec.entityId)))
          .go();
      return;
    }
    final name = rec.data['name']?.toString();
    final amount = (rec.data['amount'] as num?)?.toDouble();
    if (name == null || name.isEmpty || amount == null) return;

    final typeIndex = (rec.data['type'] as num?)?.toInt() ?? 0;
    final safeType = ObjectiveType.values[
        typeIndex.clamp(0, ObjectiveType.values.length - 1)];
    final walletFk = (rec.data['wallet_fk'] ?? '0').toString();
    await _ensureWalletExists(walletFk);

    final dateCreated =
        DateTime.tryParse((rec.data['date_created'] ?? '').toString())
                ?.toUtc() ??
            DateTime.now().toUtc();
    final endDateStr = rec.data['end_date']?.toString();
    final endDate = endDateStr != null && endDateStr.isNotEmpty
        ? DateTime.tryParse(endDateStr)?.toUtc()
        : null;

    await db.into(db.objectives).insert(
          ObjectivesCompanion.insert(
            objectivePk: Value(rec.entityId),
            type: Value(safeType),
            name: name,
            amount: amount,
            order: (rec.data['order'] as num?)?.toInt() ?? 0,
            colour: Value(rec.data['colour']?.toString()),
            dateCreated: Value(dateCreated),
            endDate: Value(endDate),
            iconName: Value(rec.data['icon_name']?.toString()),
            emojiIconName: Value(rec.data['emoji_icon_name']?.toString()),
            income: Value(rec.data['income'] == true),
            pinned: Value(
                rec.data['pinned'] is bool ? rec.data['pinned'] as bool : true),
            archived: Value(rec.data['archived'] == true),
            walletFk: Value(walletFk),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<void> _upsertTransactionRecord(
    SyncEntityRecord rec, {
    required bool linkPairedFk,
  }) async {
    final data = rec.data;
    final amountMinor = (data['amount_minor'] as num?)?.toInt() ?? 0;
    if (amountMinor <= 0 && !data.containsKey('amount')) return;

    final direction = (data['direction'] ?? 'expense').toString();
    final isIncome = direction == 'income' || data['income'] == true;
    final walletFk = (data['wallet_fk'] ?? data['wallet_id'] ?? '0').toString();
    final categoryFk =
        (data['category_fk'] ?? data['category_id'] ?? 'other').toString();
    await _ensureWalletExists(walletFk);
    await _ensureCategoryExists(categoryFk);

    final rawAmount = data.containsKey('amount')
        ? (data['amount'] as num).toDouble()
        : VndAmountMapper.toCashewSignedDouble(amountMinor, isIncome: isIncome);
    final occurredAt = DateTime.tryParse(
          (data['occurred_at'] ?? data['date_created'] ?? '').toString(),
        )?.toUtc() ??
        DateTime.now().toUtc();
    final modifiedAt = DateTime.tryParse(
          (data['date_time_modified'] ?? '').toString(),
        )?.toUtc() ??
        DateTime.now().toUtc();
    final excludeList = (data['budget_fks_exclude'] as List?)
        ?.map((e) => e.toString())
        .toList();

    final existing = await (db.select(db.transactions)
          ..where((t) => t.transactionPk.equals(rec.entityId)))
        .getSingleOrNull();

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
                : const Value(null),
            name: (data['name'] ??
                    data['merchant_or_title'] ??
                    'v2.common.transaction'.tr())
                .toString(),
            amount: rawAmount,
            note: (data['note'] ?? '').toString(),
            categoryFk: categoryFk,
            subCategoryFk: Value(data['sub_category_fk']?.toString()),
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
            objectiveFk: Value(data['objective_fk']?.toString()),
            objectiveLoanFk: Value(data['objective_loan_fk']?.toString()),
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

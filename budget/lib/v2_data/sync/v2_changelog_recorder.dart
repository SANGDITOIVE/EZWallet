import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../struct/databaseGlobal.dart';
import '../../v2_core/config/feature_flags.dart';
import '../../v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import '../../v2_features/finamap/services/finamap_sync_policy.dart';
import '../db/vnd_amount_mapper.dart';
import 'hlc_clock.dart';

/// Safely resolves the persistent Cashew [clientID] as the V2 Delta Sync
/// device identifier, falling back to `'local_device'` in isolated unit tests
/// where `initializeSettings()` has not been called.
String resolveV2DeviceId() {
  try {
    final id = clientID.trim();
    if (id.isNotEmpty) return id;
  } catch (_) {
    // LateInitializationError in isolated unit tests without initializeSettings()
  }
  return 'local_device';
}

/// Centralized local mutation recorder for V2 Delta Sync (`sync_changelog`).
///
/// Hooked from Cashew core CRUD (`FinanceDatabase`), Quick Add, Smart Import,
/// and `NativeQueueBridge` so every local create/update/delete emits an
/// HLC-ordered op and notifies `SyncController` for debounced sync.
class V2ChangelogRecorder {
  static const _uuid = Uuid();
  static HlcClock? _sharedClock;

  /// Optional callback wired by `_V2LifecycleBridge` in `main.dart` to trigger
  /// `syncControllerProvider.notifier.notifyLocalMutation()`.
  static void Function()? onLocalMutation;

  /// Optional callback invoked on ALL DB writes (even if Delta Sync is off)
  /// so home-screen widgets stay synchronized in real time.
  static void Function()? onDatabaseChangedForWidgets;

  /// Allows tests or lifecycle bootstrap to share the exact [HlcClock] instance
  /// used by `DeltaSyncEngine`.
  static void attachClock(HlcClock clock) {
    _sharedClock = clock;
  }

  static HlcClock get clock {
    final resolvedId = resolveV2DeviceId();
    if (_sharedClock == null ||
        (_sharedClock!.deviceId == 'local_device' &&
            resolvedId != 'local_device')) {
      _sharedClock = HlcClock(deviceId: resolvedId);
    }
    return _sharedClock!;
  }

  static void notifyMutation() {
    onDatabaseChangedForWidgets?.call();
    onLocalMutation?.call();
  }

  static Future<void> _appendOp(
    FinanceDatabase db, {
    required String entityType,
    required String entityId,
    required String opType,
    required Map<String, dynamic> payload,
    bool notify = true,
  }) async {
    if (notify) {
      onDatabaseChangedForWidgets?.call();
    }
    if (!kEnableV2DeltaSync) return;
    if (entityId.trim().isEmpty) return;
    final activeClock = clock;
    try {
      await db.into(db.syncChangelog).insert(
            SyncChangelogCompanion.insert(
              opId: _uuid.v4(),
              deviceId: activeClock.deviceId,
              entityType: entityType,
              entityId: entityId,
              opType: opType,
              payloadJson: jsonEncode(payload),
              hlcTimestamp: activeClock.tick().serialize(),
            ),
            mode: InsertMode.insertOrReplace,
          );
      if (notify) {
        onLocalMutation?.call();
      }
    } catch (_) {
      // Never break primary SQLite writes if changelog write fails in edge tests.
    }
  }

  static Map<String, dynamic> transactionPayload(
    Transaction tx, {
    String? entityId,
  }) {
    final pk = entityId ?? tx.transactionPk;
    return <String, dynamic>{
      'transaction_pk': pk,
      'name': tx.name,
      'amount': tx.amount,
      'amount_minor': VndAmountMapper.toMinorInt(tx.amount.abs()),
      'direction': tx.income ? 'income' : 'expense',
      'income': tx.income,
      'note': tx.note,
      'category_fk': tx.categoryFk,
      'sub_category_fk': tx.subCategoryFk,
      'wallet_fk': tx.walletFk,
      'paired_transaction_fk': tx.pairedTransactionFk,
      'occurred_at': tx.dateCreated.toUtc().toIso8601String(),
      'date_time_modified':
          (tx.dateTimeModified ?? DateTime.now()).toUtc().toIso8601String(),
      'original_date_due': tx.originalDateDue?.toUtc().toIso8601String(),
      'paid': tx.paid,
      'skip_paid': tx.skipPaid,
      'type': tx.type?.index,
      'reoccurrence': tx.reoccurrence?.index,
      'period_length': tx.periodLength,
      'end_date': tx.endDate?.toUtc().toIso8601String(),
      'upcoming_transaction_notification': tx.upcomingTransactionNotification,
      'created_another_future_transaction': tx.createdAnotherFutureTransaction,
      'objective_fk': tx.objectiveFk,
      'objective_loan_fk': tx.objectiveLoanFk,
      'budget_fks_exclude': tx.budgetFksExclude,
    };
  }

  static Future<void> recordTransactionUpsert(
    FinanceDatabase db,
    Transaction tx, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? tx.transactionPk;
    return _appendOp(
      db,
      entityType: 'transaction',
      entityId: pk,
      opType: 'upsert',
      payload: transactionPayload(tx, entityId: pk),
      notify: notify,
    );
  }

  static Future<void> recordBatchTransactionsUpsert(
    FinanceDatabase db,
    List<TransactionsCompanion> companions, {
    bool notify = true,
  }) async {
    if (notify && companions.isNotEmpty) {
      onDatabaseChangedForWidgets?.call();
    }
    if (!kEnableV2DeltaSync || companions.isEmpty) return;
    final activeClock = clock;
    final entries = <SyncChangelogCompanion>[];
    for (final c in companions) {
      final pk = c.transactionPk.present ? c.transactionPk.value : '';
      if (pk.isEmpty) continue;
      final amount = c.amount.present ? c.amount.value : 0.0;
      final isIncome = c.income.present ? c.income.value : amount >= 0;
      final occurredAt =
          (c.dateCreated.present ? c.dateCreated.value : DateTime.now())
              .toUtc();
      final modifiedAt =
          ((c.dateTimeModified.present ? c.dateTimeModified.value : null) ??
                  DateTime.now())
              .toUtc();
      final payload = <String, dynamic>{
        'transaction_pk': pk,
        'name': c.name.present ? c.name.value : '',
        'amount': amount,
        'amount_minor': VndAmountMapper.toMinorInt(amount.abs()),
        'direction': isIncome ? 'income' : 'expense',
        'income': isIncome,
        'note': c.note.present ? c.note.value : '',
        'category_fk': c.categoryFk.present ? c.categoryFk.value : 'other',
        'sub_category_fk':
            c.subCategoryFk.present ? c.subCategoryFk.value : null,
        'wallet_fk': c.walletFk.present ? c.walletFk.value : '0',
        'paired_transaction_fk':
            c.pairedTransactionFk.present ? c.pairedTransactionFk.value : null,
        'occurred_at': occurredAt.toIso8601String(),
        'date_time_modified': modifiedAt.toIso8601String(),
        'original_date_due': (c.originalDateDue.present
                ? c.originalDateDue.value
                : null)
            ?.toUtc()
            .toIso8601String(),
        'paid': c.paid.present ? c.paid.value : true,
        'skip_paid': c.skipPaid.present ? c.skipPaid.value : false,
        'type': c.type.present ? c.type.value?.index : null,
        'reoccurrence':
            c.reoccurrence.present ? c.reoccurrence.value?.index : null,
        'period_length':
            c.periodLength.present ? c.periodLength.value : null,
        'end_date': (c.endDate.present ? c.endDate.value : null)
            ?.toUtc()
            .toIso8601String(),
        'upcoming_transaction_notification':
            c.upcomingTransactionNotification.present
                ? c.upcomingTransactionNotification.value
                : null,
        'created_another_future_transaction':
            c.createdAnotherFutureTransaction.present
                ? c.createdAnotherFutureTransaction.value
                : null,
        'objective_fk': c.objectiveFk.present ? c.objectiveFk.value : null,
        'objective_loan_fk':
            c.objectiveLoanFk.present ? c.objectiveLoanFk.value : null,
        'budget_fks_exclude':
            c.budgetFksExclude.present ? c.budgetFksExclude.value : null,
      };
      entries.add(
        SyncChangelogCompanion.insert(
          opId: _uuid.v4(),
          deviceId: activeClock.deviceId,
          entityType: 'transaction',
          entityId: pk,
          opType: 'upsert',
          payloadJson: jsonEncode(payload),
          hlcTimestamp: activeClock.tick().serialize(),
        ),
      );
    }
    if (entries.isEmpty) return;
    try {
      await db.batch((batch) {
        batch.insertAll(
          db.syncChangelog,
          entries,
          mode: InsertMode.insertOrReplace,
        );
      });
      if (notify) {
        onLocalMutation?.call();
      }
    } catch (_) {}
  }

  /// Formats a [DateTime] at whole-second UTC precision to match Drift's
  /// default SQLite integer-seconds timestamp storage so `ensureCatalogOps`
  /// never emits spurious duplicate ops after a SQLite round-trip.
  static String? _isoUtcSeconds(DateTime? dt) {
    if (dt == null) return null;
    final secs = dt.toUtc().millisecondsSinceEpoch ~/ 1000;
    return DateTime.fromMillisecondsSinceEpoch(secs * 1000, isUtc: true)
        .toIso8601String();
  }

  static Map<String, dynamic> walletPayload(
    TransactionWallet wallet, {
    String? entityId,
  }) {
    final pk = entityId ?? wallet.walletPk;
    return <String, dynamic>{
      'wallet_pk': pk,
      'name': wallet.name,
      'colour': wallet.colour,
      'icon_name': wallet.iconName,
      'date_created': _isoUtcSeconds(wallet.dateCreated),
      'date_time_modified': _isoUtcSeconds(wallet.dateTimeModified),
      'order': wallet.order,
      'currency': wallet.currency,
      'currency_format': wallet.currencyFormat,
      'decimals': wallet.decimals,
      // home_page_widget_display is per-device UI pin state and intentionally
      // excluded from cross-device sync payloads.
    };
  }

  static Future<void> recordWalletUpsert(
    FinanceDatabase db,
    TransactionWallet wallet, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? wallet.walletPk;
    return _appendOp(
      db,
      entityType: 'wallet',
      entityId: pk,
      opType: 'upsert',
      payload: walletPayload(wallet, entityId: pk),
      notify: notify,
    );
  }

  static Map<String, dynamic> categoryPayload(
    TransactionCategory category, {
    String? entityId,
  }) {
    final pk = entityId ?? category.categoryPk;
    return <String, dynamic>{
      'category_pk': pk,
      'name': category.name,
      'colour': category.colour,
      'icon_name': category.iconName,
      'emoji_icon_name': category.emojiIconName,
      'date_created': _isoUtcSeconds(category.dateCreated),
      'date_time_modified': _isoUtcSeconds(category.dateTimeModified),
      'order': category.order,
      'income': category.income,
      'method_added': category.methodAdded?.index,
      'main_category_pk': category.mainCategoryPk,
    };
  }

  static Future<void> recordCategoryUpsert(
    FinanceDatabase db,
    TransactionCategory category, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? category.categoryPk;
    return _appendOp(
      db,
      entityType: 'category',
      entityId: pk,
      opType: 'upsert',
      payload: categoryPayload(category, entityId: pk),
      notify: notify,
    );
  }

  static Map<String, dynamic> budgetPayload(
    Budget budget, {
    String? entityId,
  }) {
    final pk = entityId ?? budget.budgetPk;
    return <String, dynamic>{
      'budget_pk': pk,
      'name': budget.name,
      'amount': budget.amount,
      'amount_minor': VndAmountMapper.toMinorInt(budget.amount),
      'colour': budget.colour,
      'start_date': _isoUtcSeconds(budget.startDate),
      'end_date': _isoUtcSeconds(budget.endDate),
      'wallet_fks': budget.walletFks ?? const <String>[],
      'category_fks': budget.categoryFks ?? const <String>[],
      'category_fks_exclude': budget.categoryFksExclude ?? const <String>[],
      'income': budget.income,
      'archived': budget.archived,
      'added_transactions_only': budget.addedTransactionsOnly,
      'period_length': budget.periodLength,
      'reoccurrence': budget.reoccurrence?.index,
      'date_created': _isoUtcSeconds(budget.dateCreated),
      'date_time_modified': _isoUtcSeconds(budget.dateTimeModified),
      'pinned': budget.pinned,
      'order': budget.order,
      'wallet_fk': budget.walletFk,
      'budget_transaction_filters':
          budget.budgetTransactionFilters?.map((e) => e.index).toList(),
      'member_transaction_filters': budget.memberTransactionFilters,
      'is_absolute_spending_limit': budget.isAbsoluteSpendingLimit,
    };
  }

  static Future<void> recordBudgetUpsert(
    FinanceDatabase db,
    Budget budget, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? budget.budgetPk;
    return _appendOp(
      db,
      entityType: 'budget',
      entityId: pk,
      opType: 'upsert',
      payload: budgetPayload(budget, entityId: pk),
      notify: notify,
    );
  }

  static Map<String, dynamic> objectivePayload(
    Objective objective, {
    String? entityId,
  }) {
    final pk = entityId ?? objective.objectivePk;
    return <String, dynamic>{
      'objective_pk': pk,
      'type': objective.type.index,
      'name': objective.name,
      'amount': objective.amount,
      'order': objective.order,
      'colour': objective.colour,
      'date_created': _isoUtcSeconds(objective.dateCreated),
      'end_date': _isoUtcSeconds(objective.endDate),
      'date_time_modified': _isoUtcSeconds(objective.dateTimeModified),
      'icon_name': objective.iconName,
      'emoji_icon_name': objective.emojiIconName,
      'income': objective.income,
      'pinned': objective.pinned,
      'archived': objective.archived,
      'wallet_fk': objective.walletFk,
    };
  }

  static Future<void> recordObjectiveUpsert(
    FinanceDatabase db,
    Objective objective, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? objective.objectivePk;
    return _appendOp(
      db,
      entityType: 'objective',
      entityId: pk,
      opType: 'upsert',
      payload: objectivePayload(objective, entityId: pk),
      notify: notify,
    );
  }

  static Map<String, dynamic> associatedTitlePayload(
    TransactionAssociatedTitle title, {
    String? entityId,
  }) {
    final pk = entityId ?? title.associatedTitlePk;
    return <String, dynamic>{
      'associated_title_pk': pk,
      'category_fk': title.categoryFk,
      'title': title.title,
      'date_created': _isoUtcSeconds(title.dateCreated),
      'date_time_modified': _isoUtcSeconds(title.dateTimeModified),
      'order': title.order,
      'is_exact_match': title.isExactMatch,
    };
  }

  static Future<void> recordAssociatedTitleUpsert(
    FinanceDatabase db,
    TransactionAssociatedTitle title, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? title.associatedTitlePk;
    return _appendOp(
      db,
      entityType: 'associated_title',
      entityId: pk,
      opType: 'upsert',
      payload: associatedTitlePayload(title, entityId: pk),
      notify: notify,
    );
  }

  static Map<String, dynamic> categoryBudgetLimitPayload(
    CategoryBudgetLimit limit, {
    String? entityId,
  }) {
    final pk = entityId ?? limit.categoryLimitPk;
    return <String, dynamic>{
      'category_limit_pk': pk,
      'category_fk': limit.categoryFk,
      'budget_fk': limit.budgetFk,
      'amount': limit.amount,
      'date_time_modified': _isoUtcSeconds(limit.dateTimeModified),
      'wallet_fk': limit.walletFk,
    };
  }

  static Future<void> recordCategoryBudgetLimitUpsert(
    FinanceDatabase db,
    CategoryBudgetLimit limit, {
    String? entityId,
    bool notify = true,
  }) {
    final pk = entityId ?? limit.categoryLimitPk;
    return _appendOp(
      db,
      entityType: 'category_budget_limit',
      entityId: pk,
      opType: 'upsert',
      payload: categoryBudgetLimitPayload(limit, entityId: pk),
      notify: notify,
    );
  }

  static Future<void> _appendBatchOps(
    FinanceDatabase db,
    List<({String entityType, String entityId, Map<String, dynamic> payload})>
        items, {
    bool notify = true,
  }) async {
    if (items.isEmpty) return;
    if (notify) {
      onDatabaseChangedForWidgets?.call();
    }
    if (!kEnableV2DeltaSync) return;
    final activeClock = clock;
    final entries = <SyncChangelogCompanion>[];
    for (final item in items) {
      if (item.entityId.trim().isEmpty) continue;
      entries.add(
        SyncChangelogCompanion.insert(
          opId: _uuid.v4(),
          deviceId: activeClock.deviceId,
          entityType: item.entityType,
          entityId: item.entityId,
          opType: 'upsert',
          payloadJson: jsonEncode(item.payload),
          hlcTimestamp: activeClock.tick().serialize(),
        ),
      );
    }
    if (entries.isEmpty) return;
    try {
      await db.batch((batch) {
        batch.insertAll(
          db.syncChangelog,
          entries,
          mode: InsertMode.insertOrReplace,
        );
      });
      if (notify) {
        onLocalMutation?.call();
      }
    } catch (_) {}
  }

  static Future<void> recordBatchTransactionsUpsertFromRows(
    FinanceDatabase db,
    List<Transaction> txs, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      txs
          .map(
            (tx) => (
              entityType: 'transaction',
              entityId: tx.transactionPk,
              payload: transactionPayload(tx),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordBatchWalletsUpsert(
    FinanceDatabase db,
    List<TransactionWallet> list, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      list
          .map(
            (w) => (
              entityType: 'wallet',
              entityId: w.walletPk,
              payload: walletPayload(w),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordBatchCategoriesUpsert(
    FinanceDatabase db,
    List<TransactionCategory> list, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      list
          .map(
            (c) => (
              entityType: 'category',
              entityId: c.categoryPk,
              payload: categoryPayload(c),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordBatchBudgetsUpsert(
    FinanceDatabase db,
    List<Budget> list, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      list
          .map(
            (b) => (
              entityType: 'budget',
              entityId: b.budgetPk,
              payload: budgetPayload(b),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordBatchObjectivesUpsert(
    FinanceDatabase db,
    List<Objective> list, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      list
          .map(
            (o) => (
              entityType: 'objective',
              entityId: o.objectivePk,
              payload: objectivePayload(o),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordBatchAssociatedTitlesUpsert(
    FinanceDatabase db,
    List<TransactionAssociatedTitle> list, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      list
          .map(
            (t) => (
              entityType: 'associated_title',
              entityId: t.associatedTitlePk,
              payload: associatedTitlePayload(t),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordBatchCategoryBudgetLimitsUpsert(
    FinanceDatabase db,
    List<CategoryBudgetLimit> list, {
    bool notify = true,
  }) {
    return _appendBatchOps(
      db,
      list
          .map(
            (l) => (
              entityType: 'category_budget_limit',
              entityId: l.categoryLimitPk,
              payload: categoryBudgetLimitPayload(l),
            ),
          )
          .toList(growable: false),
      notify: notify,
    );
  }

  static Future<void> recordPendingTransactionUpsert(
    FinanceDatabase db, {
    required String id,
    required String source,
    String? rawAppPkg,
    required String merchantOrTitle,
    required int amountMinor,
    required String direction,
    String? pairedPendingId,
    String? suggestedWalletId,
    String? suggestedCategoryId,
    double confidence = 0.8,
    required String dedupeHash,
    String status = 'pending',
    required DateTime occurredAt,
    required DateTime createdAt,
    required String sanitizedSnippet,
    bool notify = true,
  }) {
    return _appendOp(
      db,
      entityType: 'pending_transaction',
      entityId: id,
      opType: 'upsert',
      payload: <String, dynamic>{
        'id': id,
        'source': source,
        'raw_app_pkg': rawAppPkg,
        'merchant_or_title': merchantOrTitle,
        'amount_minor': amountMinor,
        'direction': direction,
        'paired_pending_id': pairedPendingId,
        'suggested_wallet_id': suggestedWalletId,
        'suggested_category_id': suggestedCategoryId,
        'confidence': confidence,
        'dedupe_hash': dedupeHash,
        'status': status,
        'occurred_at': occurredAt.toUtc().toIso8601String(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'sanitized_snippet': sanitizedSnippet,
      },
      notify: notify,
    );
  }

  static Future<void> recordGenericUpsert(
    FinanceDatabase db, {
    required String entityType,
    required String entityId,
    required String opType,
    required Map<String, dynamic> payload,
    bool notify = true,
  }) {
    return _appendOp(
      db,
      entityType: entityType,
      entityId: entityId,
      opType: opType,
      payload: payload,
      notify: notify,
    );
  }

  static Future<void> recordDelete(
    FinanceDatabase db, {
    required String entityType,
    required String entityId,
    Map<String, dynamic> payload = const <String, dynamic>{},
    bool notify = true,
  }) {
    return _appendOp(
      db,
      entityType: entityType,
      entityId: entityId,
      opType: 'delete',
      payload: payload,
      notify: notify,
    );
  }

  static Map<String, dynamic> installedPluginPayload(InstalledPlugin p) {
    return <String, dynamic>{
      'plugin_id': p.pluginId,
      'name': p.name,
      'active_version': p.activeVersion,
      'previous_version': p.previousVersion,
      'pending_version': p.pendingVersion,
      'install_state': p.installState,
      'active_verified': p.activeVerified,
      'is_official_signed': p.isOfficialSigned,
      'enabled': p.enabled,
      'manifest_json': p.manifestJson,
      'package_sha256': p.packageSha256,
      'installed_at': p.installedAt.toUtc().toIso8601String(),
      'updated_at': p.updatedAt.toUtc().toIso8601String(),
    };
  }

  static Future<void> recordInstalledPluginUpsert(
    FinanceDatabase db,
    InstalledPlugin p, {
    bool notify = true,
  }) {
    return _appendOp(
      db,
      entityType: 'installed_plugin',
      entityId: p.pluginId,
      opType: 'upsert',
      payload: installedPluginPayload(p),
      notify: notify,
    );
  }

  static Future<void> recordInstalledPluginDelete(
    FinanceDatabase db,
    String pluginId, {
    bool notify = true,
  }) {
    return recordDelete(
      db,
      entityType: 'installed_plugin',
      entityId: pluginId,
      notify: notify,
    );
  }

  static Map<String, dynamic> pluginStoragePayload(PluginStorageEntry e) {
    return <String, dynamic>{
      'plugin_id': e.pluginId,
      'storage_key': e.storageKey,
      'value_json': e.valueJson,
      'byte_size': e.byteSize,
      'updated_at': e.updatedAt.toUtc().toIso8601String(),
    };
  }

  static SyncChangelogCompanion buildPluginStorageUpsertCompanion(
    PluginStorageEntry e,
  ) {
    final activeClock = clock;
    return SyncChangelogCompanion.insert(
      opId: _uuid.v4(),
      deviceId: activeClock.deviceId,
      entityType: 'plugin_storage',
      entityId: '${e.pluginId}::${e.storageKey}',
      opType: 'upsert',
      payloadJson: jsonEncode(pluginStoragePayload(e)),
      hlcTimestamp: activeClock.tick().serialize(),
    );
  }

  static SyncChangelogCompanion buildPluginStorageDeleteCompanion(
    String pluginId,
    String storageKey,
  ) {
    final activeClock = clock;
    return SyncChangelogCompanion.insert(
      opId: _uuid.v4(),
      deviceId: activeClock.deviceId,
      entityType: 'plugin_storage',
      entityId: '$pluginId::$storageKey',
      opType: 'delete',
      payloadJson: '{}',
      hlcTimestamp: activeClock.tick().serialize(),
    );
  }

  static Future<void> recordPluginStorageUpsert(
    FinanceDatabase db,
    PluginStorageEntry e, {
    bool notify = true,
  }) async {
    if (!FinaMapSyncPolicy.shouldSyncPluginStorage(e.pluginId) ||
        !AiCopilotSyncPolicy.shouldSyncPluginStorage(e.pluginId)) {
      return;
    }
    return _appendOp(
      db,
      entityType: 'plugin_storage',
      entityId: '${e.pluginId}::${e.storageKey}',
      opType: 'upsert',
      payload: pluginStoragePayload(e),
      notify: notify,
    );
  }

  static Future<void> recordPluginStorageDelete(
    FinanceDatabase db,
    String pluginId,
    String storageKey, {
    bool notify = true,
  }) async {
    if (!FinaMapSyncPolicy.shouldSyncPluginStorage(pluginId) ||
        !AiCopilotSyncPolicy.shouldSyncPluginStorage(pluginId)) {
      return;
    }
    return recordDelete(
      db,
      entityType: 'plugin_storage',
      entityId: '$pluginId::$storageKey',
      notify: notify,
    );
  }

  static Map<String, dynamic> pluginProposalReceiptPayload(
    PluginProposalReceipt r,
  ) {
    return <String, dynamic>{
      'plugin_id': r.pluginId,
      'idempotency_key': r.idempotencyKey,
      'target_type': r.targetType,
      'target_id': r.targetId,
      'created_at': r.createdAt.toUtc().toIso8601String(),
    };
  }

  static Future<void> recordPluginProposalReceiptUpsert(
    FinanceDatabase db,
    PluginProposalReceipt r, {
    bool notify = true,
  }) {
    return _appendOp(
      db,
      entityType: 'plugin_proposal_receipt',
      entityId: '${r.pluginId}::${r.idempotencyKey}',
      opType: 'upsert',
      payload: pluginProposalReceiptPayload(r),
      notify: notify,
    );
  }

  static Future<void> recordAssetPackPrefsUpsert(
    FinanceDatabase db, {
    required String activeIconPackId,
    required String activeFontPackId,
    List<String> activeDecorPackIds = const <String>[],
    bool? gingerCatUnlocked,
    bool notify = true,
  }) {
    return _appendOp(
      db,
      entityType: 'app_prefs',
      entityId: 'asset_packs',
      opType: 'upsert',
      payload: <String, dynamic>{
        'active_icon_pack_id': activeIconPackId,
        'active_font_pack_id': activeFontPackId,
        'active_decor_pack_ids': activeDecorPackIds,
        if (gingerCatUnlocked != null)
          'ginger_cat_unlocked': gingerCatUnlocked,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      notify: notify,
    );
  }

  static String? entityTypeForDeleteLog(DeleteLogType type) {
    switch (type) {
      case DeleteLogType.Transaction:
        return 'transaction';
      case DeleteLogType.TransactionWallet:
        return 'wallet';
      case DeleteLogType.TransactionCategory:
        return 'category';
      case DeleteLogType.Budget:
        return 'budget';
      case DeleteLogType.Objective:
        return 'objective';
      case DeleteLogType.TransactionAssociatedTitle:
        return 'associated_title';
      case DeleteLogType.CategoryBudgetLimit:
        return 'category_budget_limit';
      default:
        return null;
    }
  }
}

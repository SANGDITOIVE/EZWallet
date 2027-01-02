import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../struct/databaseGlobal.dart';
import '../../struct/settings.dart';
import '../../v2_core/voice/voice_offline_sync_service.dart';
import '../../v2_data/db/v2_db_provider.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../../v2_data/parsers/local_category_matcher.dart';
import '../../v2_data/parsers/local_rule_learner.dart';
import '../../v2_data/parsers/notification_sanitizer.dart';
import '../../v2_data/parsers/rules_ota_updater.dart';
import '../../v2_data/parsers/structural_fingerprint.dart';
import '../../v2_data/sync/delta_sync_engine.dart';
import '../../v2_data/sync/hlc_clock.dart';
import '../finamap/services/finamap_storage_repository.dart';

export '../../v2_data/db/v2_db_provider.dart' show v2DatabaseProvider;

enum InboxViewMode { tinderDeck, compactList }

class InboxCardItem {
  final PendingTransactionEntry primary;
  final PendingTransactionEntry? paired;

  const InboxCardItem({
    required this.primary,
    this.paired,
  });

  bool get isTransferPair =>
      paired != null || primary.direction == 'transfer';

  bool get isRefund =>
      !isTransferPair &&
      primary.direction == 'income' &&
      (primary.suggestedCategoryId == 'refund' ||
          primary.sanitizedSnippet.startsWith('[Hoàn tiền]'));

  String get sourceLabel {
    if (isTransferPair) return 'v2.inbox.source_transfer_pair'.tr();
    if (isRefund) return 'v2.inbox.source_refund'.tr();
    switch (primary.source) {
      case 'ocr':
        return 'v2.inbox.source_ocr'.tr();
      case 'mcp':
        return 'v2.inbox.source_mcp'.tr();
      case 'plugin':
        return 'Plugin';
      case 'voice':
        return 'Giọng nói';
      case 'voice_pending_ai':
        return 'Giọng nói • Chờ AI';
      case 'notification':
      default:
        return 'v2.inbox.source_bank'.tr();
    }
  }
}

class IgnoreRuleSuggestion {
  final String normalizedMerchant;
  final String? packageName;
  final String displayTitle;

  const IgnoreRuleSuggestion({
    required this.normalizedMerchant,
    required this.displayTitle,
    this.packageName,
  });
}

class UndoApproveAction {
  final PendingTransactionEntry previousPrimary;
  final PendingTransactionEntry? previousPaired;
  final List<String> createdTransactionPks;
  final MerchantCategoryRuleEntry? previousRule;
  final String? createdRuleId;

  const UndoApproveAction({
    required this.previousPrimary,
    required this.createdTransactionPks,
    this.previousPaired,
    this.previousRule,
    this.createdRuleId,
  });
}

class InboxSwipeState {
  final List<InboxCardItem> items;
  final InboxViewMode viewMode;
  final bool isLoading;
  final IgnoreRuleSuggestion? ignoreSuggestion;
  final UndoApproveAction? lastUndo;
  final int approvedTotalMinorSession;
  final Map<String, String> walletNamesByPk;
  final Map<String, String> categoryNamesByPk;

  const InboxSwipeState({
    this.items = const [],
    this.viewMode = InboxViewMode.tinderDeck,
    this.isLoading = true,
    this.ignoreSuggestion,
    this.lastUndo,
    this.approvedTotalMinorSession = 0,
    this.walletNamesByPk = const {},
    this.categoryNamesByPk = const {},
  });

  int get pendingCount => items.length;

  /// Resolves a pending item's wallet ID to a real user wallet display name.
  String resolveWalletLabel(String? walletId, {String? packageName, required String fallbackLabel}) {
    if (walletId != null && walletNamesByPk.containsKey(walletId)) {
      return walletNamesByPk[walletId]!;
    }
    if (walletNamesByPk.isNotEmpty) {
      final safePkg =
          (packageName != null && packageName.startsWith('voice_raw:'))
              ? null
              : packageName;
      final keywords = <String>{
        ...LocalCategoryMatcher.bankKeywordsForHint(safePkg),
        ...LocalCategoryMatcher.bankKeywordsForHint(walletId),
      };
      for (final entry in walletNamesByPk.entries) {
        final lower = entry.value.toLowerCase();
        for (final kw in keywords) {
          if (lower.contains(kw)) return entry.value;
        }
      }
      return walletNamesByPk.values.first;
    }
    if (walletId != null && walletId.isNotEmpty && !walletId.startsWith('wallet_')) {
      return walletId;
    }
    return fallbackLabel;
  }

  InboxSwipeState copyWith({
    List<InboxCardItem>? items,
    InboxViewMode? viewMode,
    bool? isLoading,
    IgnoreRuleSuggestion? ignoreSuggestion,
    bool clearIgnoreSuggestion = false,
    UndoApproveAction? lastUndo,
    bool clearUndo = false,
    int? approvedTotalMinorSession,
    Map<String, String>? walletNamesByPk,
    Map<String, String>? categoryNamesByPk,
  }) {
    return InboxSwipeState(
      items: items ?? this.items,
      viewMode: viewMode ?? this.viewMode,
      isLoading: isLoading ?? this.isLoading,
      ignoreSuggestion: clearIgnoreSuggestion
          ? null
          : (ignoreSuggestion ?? this.ignoreSuggestion),
      lastUndo: clearUndo ? null : (lastUndo ?? this.lastUndo),
      approvedTotalMinorSession:
          approvedTotalMinorSession ?? this.approvedTotalMinorSession,
      walletNamesByPk: walletNamesByPk ?? this.walletNamesByPk,
      categoryNamesByPk: categoryNamesByPk ?? this.categoryNamesByPk,
    );
  }
}

/// Phase 4 controller handling Tinder deck swipes, 0-token rule learning,
/// 4-second Undo, 2x-dismissal ignore rule suggestion, and Delta Sync changelog.
class InboxSwipeController extends StateNotifier<InboxSwipeState> {
  static const _uuid = Uuid();
  final FinanceDatabase db;
  final HlcClock clock;
  final String deviceId;
  final VoidCallback? onLocalMutation;
  final Map<String, int> _dismissCounts = {};
  bool _isTriggeringVoiceSync = false;
  StreamSubscription<List<PendingTransactionEntry>>? _pendingSub;

  InboxSwipeController({
    required this.db,
    HlcClock? clock,
    this.deviceId = 'local_device',
    this.onLocalMutation,
  })  : clock = clock ?? HlcClock(deviceId: deviceId),
        super(const InboxSwipeState()) {
    _startWatchingPending();
  }

  void _startWatchingPending() {
    _pendingSub?.cancel();
    _pendingSub = (db.select(db.pendingTransactions)
          ..where((t) => t.status.equals('pending'))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .watch()
        .listen((_) {
      if (!mounted) return;
      unawaited(refresh(skipVoiceSync: true));
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _pendingSub?.cancel();
    _pendingSub = null;
    super.dispose();
  }

  Future<void> refresh({bool skipVoiceSync = false}) async {
    if (!skipVoiceSync && !_isTriggeringVoiceSync) {
      _isTriggeringVoiceSync = true;
      Future.microtask(() async {
        try {
          final updated =
              await VoiceOfflineSyncService.syncPendingIfOnline(db);
          if (updated > 0 && mounted) {
            await refresh(skipVoiceSync: true);
          }
        } catch (_) {
        } finally {
          _isTriggeringVoiceSync = false;
        }
      });
    }
    final rows = await (db.select(db.pendingTransactions)
          ..where((t) => t.status.equals('pending'))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .get();

    final byId = {for (final r in rows) r.id: r};
    final visited = <String>{};
    final grouped = <InboxCardItem>[];

    for (final row in rows) {
      if (visited.contains(row.id)) continue;
      visited.add(row.id);

      PendingTransactionEntry? paired;
      if (row.pairedPendingId != null && byId.containsKey(row.pairedPendingId)) {
        paired = byId[row.pairedPendingId]!;
        visited.add(paired.id);
      }

      grouped.add(InboxCardItem(primary: row, paired: paired));
    }

    final userWallets = await (db.select(db.wallets)
          ..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .get();
    final userCategories = await (db.select(db.categories)
          ..orderBy([(c) => OrderingTerm.asc(c.order)]))
        .get();

    if (!mounted) return;
    state = state.copyWith(
      items: grouped,
      isLoading: false,
      walletNamesByPk: {for (final w in userWallets) w.walletPk: w.name},
      categoryNamesByPk: {for (final c in userCategories) c.categoryPk: c.name},
    );
  }

  void setViewMode(InboxViewMode mode) {
    state = state.copyWith(viewMode: mode);
  }

  void toggleViewMode() {
    state = state.copyWith(
      viewMode: state.viewMode == InboxViewMode.tinderDeck
          ? InboxViewMode.compactList
          : InboxViewMode.tinderDeck,
    );
  }

  Future<UndoApproveAction> approveRight(InboxCardItem item) async {
    final primary = item.primary;
    final paired = item.paired;
    final now = DateTime.now().toUtc();

    final walletFk = await _ensureWalletExists(
      primary.suggestedWalletId ?? '0',
      packageName: primary.rawAppPkg,
    );
    final isRefund = item.isRefund;
    final categoryFk = await _ensureCategoryExists(
      isRefund ? 'refund' : (primary.suggestedCategoryId ?? 'other'),
    );

    final createdTxPks = <String>[];
    if (item.isTransferPair) {
      final txOutPk = _uuid.v4();
      final txInPk = _uuid.v4();
      final destWalletFk = await _ensureWalletExists(
        paired?.suggestedWalletId ?? walletFk,
        packageName: paired?.rawAppPkg,
      );
      final outNote = '[Transfer Out] ${primary.sanitizedSnippet}';
      final inNote =
          '[Transfer In] ${paired?.sanitizedSnippet ?? primary.sanitizedSnippet}';

      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: Value(txOutPk),
              pairedTransactionFk: Value(txInPk),
              name: primary.merchantOrTitle,
              amount: VndAmountMapper.toCashewSignedDouble(
                primary.amountMinor,
                isIncome: false,
              ),
              note: outNote,
              categoryFk: categoryFk,
              walletFk: Value(walletFk),
              dateCreated: Value(primary.occurredAt),
              dateTimeModified: Value(now),
              income: const Value(false),
              paid: const Value(true),
              budgetFksExclude: const Value(['transfer_excluded']),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: Value(txInPk),
              pairedTransactionFk: Value(txOutPk),
              name: paired?.merchantOrTitle ?? primary.merchantOrTitle,
              amount: VndAmountMapper.toCashewSignedDouble(
                primary.amountMinor,
                isIncome: true,
              ),
              note: inNote,
              categoryFk: categoryFk,
              walletFk: Value(destWalletFk),
              dateCreated: Value(paired?.occurredAt ?? primary.occurredAt),
              dateTimeModified: Value(now),
              income: const Value(true),
              paid: const Value(true),
              budgetFksExclude: const Value(['transfer_excluded']),
            ),
          );
      createdTxPks..add(txOutPk)..add(txInPk);

      await _appendSyncOp(
        entityType: 'transaction',
        entityId: txOutPk,
        opType: 'upsert',
        payload: {
          'transaction_pk': txOutPk,
          'paired_transaction_fk': txInPk,
          'name': primary.merchantOrTitle,
          'amount_minor': primary.amountMinor,
          'direction': 'expense',
          'note': outNote,
          'category_fk': categoryFk,
          'wallet_fk': walletFk,
          'occurred_at': primary.occurredAt.toUtc().toIso8601String(),
          'date_time_modified': now.toIso8601String(),
          'budget_fks_exclude': ['transfer_excluded'],
        },
      );
      await _appendSyncOp(
        entityType: 'transaction',
        entityId: txInPk,
        opType: 'upsert',
        payload: {
          'transaction_pk': txInPk,
          'paired_transaction_fk': txOutPk,
          'name': paired?.merchantOrTitle ?? primary.merchantOrTitle,
          'amount_minor': primary.amountMinor,
          'direction': 'income',
          'note': inNote,
          'category_fk': categoryFk,
          'wallet_fk': destWalletFk,
          'occurred_at':
              (paired?.occurredAt ?? primary.occurredAt).toUtc().toIso8601String(),
          'date_time_modified': now.toIso8601String(),
          'budget_fks_exclude': ['transfer_excluded'],
        },
      );
    } else {
      final txPk = _uuid.v4();
      final isIncome = primary.direction == 'income';
      final note = isRefund && !primary.sanitizedSnippet.startsWith('[Hoàn tiền]')
          ? '[Hoàn tiền] ${primary.sanitizedSnippet}'
          : primary.sanitizedSnippet;
      final excludeList = isRefund ? const ['refund_credit'] : null;

      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: Value(txPk),
              name: primary.merchantOrTitle,
              amount: VndAmountMapper.toCashewSignedDouble(
                primary.amountMinor,
                isIncome: isIncome,
              ),
              note: note,
              categoryFk: categoryFk,
              walletFk: Value(walletFk),
              dateCreated: Value(primary.occurredAt),
              dateTimeModified: Value(now),
              income: Value(isIncome),
              paid: const Value(true),
              budgetFksExclude: Value(excludeList),
            ),
          );
      createdTxPks.add(txPk);

      await _appendSyncOp(
        entityType: 'transaction',
        entityId: txPk,
        opType: 'upsert',
        payload: {
          'transaction_pk': txPk,
          'name': primary.merchantOrTitle,
          'amount_minor': primary.amountMinor,
          'direction': isIncome ? 'income' : 'expense',
          'note': note,
          'category_fk': categoryFk,
          'wallet_fk': walletFk,
          'occurred_at': primary.occurredAt.toUtc().toIso8601String(),
          'date_time_modified': now.toIso8601String(),
          if (excludeList != null) 'budget_fks_exclude': excludeList,
        },
      );
    }

    // Mark pending item(s) approved + log full pending state
    await (db.update(db.pendingTransactions)
          ..where((t) => t.id.equals(primary.id)))
        .write(const PendingTransactionsCompanion(status: Value('approved')));
    await _appendSyncOp(
      entityType: 'pending_transaction',
      entityId: primary.id,
      opType: 'upsert',
      payload: _pendingToPayload(primary, statusOverride: 'approved'),
    );
    if (paired != null) {
      await (db.update(db.pendingTransactions)
            ..where((t) => t.id.equals(paired.id)))
          .write(const PendingTransactionsCompanion(status: Value('approved')));
      await _appendSyncOp(
        entityType: 'pending_transaction',
        entityId: paired.id,
        opType: 'upsert',
        payload: _pendingToPayload(paired, statusOverride: 'approved'),
      );
    }

    // 0-Token local rule learning: upsert MerchantCategoryRules
    final norm =
        NotificationSanitizer.normalizeMerchant(primary.merchantOrTitle);
    MerchantCategoryRuleEntry? prevRule;
    String? createdRuleId;
    if (norm.isNotEmpty) {
      prevRule = await (db.select(db.merchantCategoryRules)
            ..where((r) => r.normalizedMerchant.equals(norm)))
          .getSingleOrNull();
      if (prevRule != null) {
        final nextHitCount = prevRule.hitCount + 1;
        await (db.update(db.merchantCategoryRules)
              ..where((r) => r.id.equals(prevRule!.id)))
            .write(MerchantCategoryRulesCompanion(
          categoryId: Value(categoryFk),
          walletId: Value(walletFk),
          hitCount: Value(nextHitCount),
          updatedAt: Value(now),
        ));
        await _appendSyncOp(
          entityType: 'merchant_rule',
          entityId: prevRule.id,
          opType: 'upsert',
          payload: {
            'id': prevRule.id,
            'normalized_merchant': norm,
            'category_id': categoryFk,
            'wallet_id': walletFk,
            'hit_count': nextHitCount,
            'updated_at': now.toIso8601String(),
          },
        );
      } else {
        createdRuleId = _uuid.v4();
        await db.into(db.merchantCategoryRules).insert(
              MerchantCategoryRulesCompanion.insert(
                id: createdRuleId,
                normalizedMerchant: norm,
                categoryId: categoryFk,
                walletId: Value(walletFk),
                hitCount: const Value(1),
                updatedAt: now,
              ),
            );
        await _appendSyncOp(
          entityType: 'merchant_rule',
          entityId: createdRuleId,
          opType: 'upsert',
          payload: {
            'id': createdRuleId,
            'normalized_merchant': norm,
            'category_id': categoryFk,
            'wallet_id': walletFk,
            'hit_count': 1,
            'updated_at': now.toIso8601String(),
          },
        );
      }
    }

    final undoAction = UndoApproveAction(
      previousPrimary: primary,
      previousPaired: paired,
      createdTransactionPks: createdTxPks,
      previousRule: prevRule,
      createdRuleId: createdRuleId,
    );

    final sessionDelta = item.isTransferPair
        ? 0
        : (primary.direction == 'expense'
            ? primary.amountMinor
            : (isRefund ? -primary.amountMinor : 0));

    state = state.copyWith(
      lastUndo: undoAction,
      approvedTotalMinorSession:
          (state.approvedTotalMinorSession + sessionDelta).clamp(0, 1 << 62),
    );
    await refresh();
    onLocalMutation?.call();
    return undoAction;
  }

  Future<void> undoApprove(UndoApproveAction undo) async {
    for (final pk in undo.createdTransactionPks) {
      await (db.delete(db.transactions)
            ..where((t) => t.transactionPk.equals(pk)))
          .go();
      await _appendSyncOp(
        entityType: 'transaction',
        entityId: pk,
        opType: 'delete',
        payload: {'transaction_pk': pk},
      );
    }

    await (db.update(db.pendingTransactions)
          ..where((t) => t.id.equals(undo.previousPrimary.id)))
        .write(const PendingTransactionsCompanion(status: Value('pending')));
    await _appendSyncOp(
      entityType: 'pending_transaction',
      entityId: undo.previousPrimary.id,
      opType: 'upsert',
      payload: _pendingToPayload(undo.previousPrimary, statusOverride: 'pending'),
    );

    if (undo.previousPaired != null) {
      await (db.update(db.pendingTransactions)
            ..where((t) => t.id.equals(undo.previousPaired!.id)))
          .write(const PendingTransactionsCompanion(status: Value('pending')));
      await _appendSyncOp(
        entityType: 'pending_transaction',
        entityId: undo.previousPaired!.id,
        opType: 'upsert',
        payload:
            _pendingToPayload(undo.previousPaired!, statusOverride: 'pending'),
      );
    }

    if (undo.createdRuleId != null) {
      await (db.delete(db.merchantCategoryRules)
            ..where((r) => r.id.equals(undo.createdRuleId!)))
          .go();
      await _appendSyncOp(
        entityType: 'merchant_rule',
        entityId: undo.createdRuleId!,
        opType: 'delete',
        payload: {'id': undo.createdRuleId!},
      );
    } else if (undo.previousRule != null) {
      final prev = undo.previousRule!;
      await (db.update(db.merchantCategoryRules)
            ..where((r) => r.id.equals(prev.id)))
          .write(MerchantCategoryRulesCompanion(
        categoryId: Value(prev.categoryId),
        walletId: Value(prev.walletId),
        hitCount: Value(prev.hitCount),
        updatedAt: Value(prev.updatedAt),
      ));
      await _appendSyncOp(
        entityType: 'merchant_rule',
        entityId: prev.id,
        opType: 'upsert',
        payload: {
          'id': prev.id,
          'normalized_merchant': prev.normalizedMerchant,
          'category_id': prev.categoryId,
          'wallet_id': prev.walletId,
          'hit_count': prev.hitCount,
          'updated_at': prev.updatedAt.toUtc().toIso8601String(),
        },
      );
    }

    final wasRefund = undo.previousPaired == null &&
        undo.previousPrimary.direction == 'income' &&
        (undo.previousPrimary.suggestedCategoryId == 'refund' ||
            undo.previousPrimary.sanitizedSnippet.startsWith('[Hoàn tiền]'));
    final deductExpenseMinor = undo.previousPaired == null &&
            undo.previousPrimary.direction == 'expense'
        ? undo.previousPrimary.amountMinor
        : (wasRefund ? -undo.previousPrimary.amountMinor : 0);

    state = state.copyWith(
      clearUndo: true,
      approvedTotalMinorSession:
          (state.approvedTotalMinorSession - deductExpenseMinor)
              .clamp(0, 1 << 62),
    );
    await refresh();
    onLocalMutation?.call();
  }

  Future<void> dismissLeft(InboxCardItem item) async {
    final primary = item.primary;
    await (db.update(db.pendingTransactions)
          ..where((t) => t.id.equals(primary.id)))
        .write(const PendingTransactionsCompanion(status: Value('dismissed')));
    try {
      await FinaMapStorageRepository(db).removePendingHint(primary.id);
    } catch (_) {}
    await _appendSyncOp(
      entityType: 'pending_transaction',
      entityId: primary.id,
      opType: 'upsert',
      payload: _pendingToPayload(primary, statusOverride: 'dismissed'),
    );

    if (item.paired != null) {
      await (db.update(db.pendingTransactions)
            ..where((t) => t.id.equals(item.paired!.id)))
          .write(
              const PendingTransactionsCompanion(status: Value('dismissed')));
      await _appendSyncOp(
        entityType: 'pending_transaction',
        entityId: item.paired!.id,
        opType: 'upsert',
        payload: _pendingToPayload(item.paired!, statusOverride: 'dismissed'),
      );
    }

    final norm =
        NotificationSanitizer.normalizeMerchant(primary.merchantOrTitle);
    if (norm.isNotEmpty) {
      final count = (_dismissCounts[norm] ?? 0) + 1;
      _dismissCounts[norm] = count;
      if (count >= 2) {
        state = state.copyWith(
          ignoreSuggestion: IgnoreRuleSuggestion(
            normalizedMerchant: norm,
            packageName: primary.rawAppPkg,
            displayTitle: primary.merchantOrTitle,
          ),
        );
      }
    }

    await refresh();
    onLocalMutation?.call();
  }

  Future<void> acceptIgnoreSuggestion(IgnoreRuleSuggestion suggestion) async {
    final ruleId = _uuid.v4();
    final regex = RegExp.escape(suggestion.normalizedMerchant);
    await db.into(db.ignoreRules).insert(
          IgnoreRulesCompanion.insert(
            id: ruleId,
            packageName: Value(suggestion.packageName),
            keywordRegex: regex,
            hitCount: const Value(1),
            enabled: const Value(true),
          ),
        );
    await _appendSyncOp(
      entityType: 'ignore_rule',
      entityId: ruleId,
      opType: 'upsert',
      payload: {
        'id': ruleId,
        'package_name': suggestion.packageName,
        'keyword_regex': regex,
        'hit_count': 1,
        'enabled': true,
      },
    );

    // Dismiss any remaining pending cards matching this merchant
    final pending = await (db.select(db.pendingTransactions)
          ..where((t) => t.status.equals('pending')))
        .get();
    for (final p in pending) {
      final norm = NotificationSanitizer.normalizeMerchant(p.merchantOrTitle);
      if (norm == suggestion.normalizedMerchant) {
        await (db.update(db.pendingTransactions)
              ..where((t) => t.id.equals(p.id)))
            .write(
                const PendingTransactionsCompanion(status: Value('dismissed')));
        await _appendSyncOp(
          entityType: 'pending_transaction',
          entityId: p.id,
          opType: 'upsert',
          payload: _pendingToPayload(p, statusOverride: 'dismissed'),
        );
      }
    }
    state = state.copyWith(clearIgnoreSuggestion: true);
    await refresh();
    onLocalMutation?.call();
  }

  void dismissIgnoreSuggestionBanner() {
    state = state.copyWith(clearIgnoreSuggestion: true);
  }

  Future<void> quickEdit(
    InboxCardItem item, {
    required String merchantOrTitle,
    required int amountMinor,
    required String direction,
    String? walletId,
    String? categoryId,
    bool isRefund = false,
  }) async {
    final effectiveDirection = isRefund ? 'income' : direction;
    final effectiveCategory = isRefund ? 'refund' : categoryId;
    var snippet = item.primary.sanitizedSnippet;
    if (isRefund) {
      if (!snippet.startsWith('[Hoàn tiền]')) {
        snippet = '[Hoàn tiền] $snippet';
      }
    } else if (snippet.startsWith('[Hoàn tiền] ')) {
      snippet = snippet.substring('[Hoàn tiền] '.length);
    }

    await (db.update(db.pendingTransactions)
          ..where((t) => t.id.equals(item.primary.id)))
        .write(PendingTransactionsCompanion(
      merchantOrTitle: Value(merchantOrTitle.trim()),
      amountMinor: Value(amountMinor),
      direction: Value(effectiveDirection),
      suggestedWalletId: Value(walletId),
      suggestedCategoryId: Value(effectiveCategory),
      sanitizedSnippet: Value(snippet),
    ));

    final updated = item.primary.copyWith(
      merchantOrTitle: merchantOrTitle.trim(),
      amountMinor: amountMinor,
      direction: effectiveDirection,
      suggestedWalletId: Value(walletId),
      suggestedCategoryId: Value(effectiveCategory),
      sanitizedSnippet: snippet,
    );
    await _appendSyncOp(
      entityType: 'pending_transaction',
      entityId: updated.id,
      opType: 'upsert',
      payload: _pendingToPayload(updated),
    );
    await _recordNotificationCorrectionLearning(
      original: item.primary,
      correctedAmountMinor: amountMinor,
      correctedDirection: effectiveDirection,
    );
    await refresh();
    onLocalMutation?.call();
  }

  /// Updates a pending item's fields and immediately approves & saves it to
  /// the main ledger in a single step (no second confirmation needed).
  Future<UndoApproveAction> editAndApprove(
    InboxCardItem item, {
    required String merchantOrTitle,
    required int amountMinor,
    required String direction,
    String? walletId,
    String? categoryId,
    bool isRefund = false,
  }) async {
    final effectiveDirection = isRefund ? 'income' : direction;
    final effectiveCategory = isRefund ? 'refund' : categoryId;
    var snippet = item.primary.sanitizedSnippet;
    if (isRefund) {
      if (!snippet.startsWith('[Hoàn tiền]')) {
        snippet = '[Hoàn tiền] $snippet';
      }
    } else if (snippet.startsWith('[Hoàn tiền] ')) {
      snippet = snippet.substring('[Hoàn tiền] '.length);
    }

    await (db.update(db.pendingTransactions)
          ..where((t) => t.id.equals(item.primary.id)))
        .write(PendingTransactionsCompanion(
      merchantOrTitle: Value(merchantOrTitle.trim()),
      amountMinor: Value(amountMinor),
      direction: Value(effectiveDirection),
      suggestedWalletId: Value(walletId),
      suggestedCategoryId: Value(effectiveCategory),
      sanitizedSnippet: Value(snippet),
    ));

    final updatedPrimary = item.primary.copyWith(
      merchantOrTitle: merchantOrTitle.trim(),
      amountMinor: amountMinor,
      direction: effectiveDirection,
      suggestedWalletId: Value(walletId),
      suggestedCategoryId: Value(effectiveCategory),
      sanitizedSnippet: snippet,
    );
    await _recordNotificationCorrectionLearning(
      original: item.primary,
      correctedAmountMinor: amountMinor,
      correctedDirection: effectiveDirection,
    );
    final updatedItem = InboxCardItem(
      primary: updatedPrimary,
      paired: item.paired,
    );
    return approveRight(updatedItem);
  }

  /// When a user corrects the parsed amount or direction of a bank notification,
  /// reinforces local self-healing rules and (if enabled) dispatches a Zero-PII
  /// structural signal in the background.
  Future<void> _recordNotificationCorrectionLearning({
    required PendingTransactionEntry original,
    required int correctedAmountMinor,
    required String correctedDirection,
  }) async {
    if (original.source != 'notification') return;
    final amountChanged = correctedAmountMinor != original.amountMinor;
    final directionChanged = correctedDirection != original.direction;
    if (!amountChanged && !directionChanged) return;

    final pkg = (original.rawAppPkg ?? '').trim();
    if (pkg.isEmpty) return;

    try {
      await LocalRuleLearner.learnFromCorrection(
        prefs: sharedPreferences,
        packageName: pkg,
        rawSnippet: original.sanitizedSnippet,
        correctedAmountMinor: correctedAmountMinor,
        correctedDirection: correctedDirection,
      );

      final payload = StructuralFingerprint.extract(
        packageName: pkg,
        rawSnippet: original.sanitizedSnippet,
        direction: correctedDirection,
        appBuild: int.tryParse(packageInfoGlobal?.buildNumber ?? '') ?? 2529,
        deviceSeed: deviceId,
      );
      if (payload != null) {
        Future<void>.microtask(() {
          SignalUploader.sendIfEligible(
            prefs: sharedPreferences,
            payload: payload,
          );
        });
      }
    } catch (_) {
      // Fail-safe: never block user transaction editing or unit tests.
    }
  }

  Map<String, dynamic> _pendingToPayload(
    PendingTransactionEntry p, {
    String? statusOverride,
  }) {
    return {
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
      'status': statusOverride ?? p.status,
      'occurred_at': p.occurredAt.toUtc().toIso8601String(),
      'created_at': p.createdAt.toUtc().toIso8601String(),
      'sanitized_snippet': p.sanitizedSnippet,
    };
  }

  Future<String> _ensureWalletExists(
    String walletPk, {
    String? packageName,
  }) async {
    final existing = await (db.select(db.wallets)
          ..where((w) => w.walletPk.equals(walletPk)))
        .getSingleOrNull();
    if (existing != null) return existing.walletPk;

    // Never fabricate phantom bank wallets (e.g. wallet_bidv, wallet_momo)
    // when the user already has real wallets in the database.
    final allWallets = await (db.select(db.wallets)
          ..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .get();
    if (allWallets.isNotEmpty) {
      final matched = LocalCategoryMatcher.matchExistingWalletPk(
        packageName: packageName,
        rawWalletIdOrHint: walletPk,
        userWallets: allWallets,
      );
      if (matched != null) return matched;
      return allWallets.first.walletPk;
    }

    // Only create a default main wallet if the database has zero wallets at all.
    final fallbackPk = walletPk.startsWith('wallet_') ? '0' : walletPk;
    await db.into(db.wallets).insert(
          WalletsCompanion.insert(
            walletPk: Value(fallbackPk),
            name: 'v2.common.main_wallet_vnd'.tr(),
            order: 0,
            currency: const Value('vnd'),
            decimals: const Value(0),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return fallbackPk;
  }

  Future<String> _ensureCategoryExists(String categoryPk) async {
    final existing = await (db.select(db.categories)
          ..where((c) => c.categoryPk.equals(categoryPk)))
        .getSingleOrNull();
    if (existing != null) return existing.categoryPk;

    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: Value(categoryPk),
            name: _friendlyCategoryName(categoryPk),
            order: 0,
            income: Value(categoryPk == 'refund'),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return categoryPk;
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

  Future<void> _appendSyncOp({
    required String entityType,
    required String entityId,
    required String opType,
    required Map<String, dynamic> payload,
  }) async {
    await db.into(db.syncChangelog).insert(
          SyncChangelogCompanion.insert(
            opId: _uuid.v4(),
            deviceId: deviceId,
            entityType: entityType,
            entityId: entityId,
            opType: opType,
            payloadJson: jsonEncode(payload),
            hlcTimestamp: clock.tick().serialize(),
          ),
        );
  }
}

final inboxSwipeControllerProvider =
    StateNotifierProvider<InboxSwipeController, InboxSwipeState>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) {
    throw StateError('v2DatabaseProvider must be overridden with FinanceDatabase');
  }
  return InboxSwipeController(
    db: db,
    clock: ref.watch(v2HlcClockProvider),
    onLocalMutation: () {
      ref.read(syncControllerProvider.notifier).notifyLocalMutation();
    },
  )..refresh();
});

import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_transaction_proposal.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

const int kMaxPluginBatchProposals = 20;

/// Human-in-the-loop proposal service for Phase 2 plugins.
/// Single proposals require direct confirmation in a native editor sheet.
/// Batch proposals queue into `PendingTransactions` (Inbox Swipe) after approval.
class PluginProposalService {
  final FinanceDatabase db;
  final Uuid _uuid;

  const PluginProposalService(
    this.db, {
    Uuid uuid = const Uuid(),
  }) : _uuid = uuid;

  Future<Map<String, dynamic>> submitSingleProposal({
    required String pluginId,
    required String pluginName,
    required PluginTransactionProposal proposal,
    required Future<PluginTransactionProposal?> Function(
      PluginTransactionProposal proposal,
    ) confirmCallback,
  }) async {
    final existingReceipt = await db.getPluginProposalReceipt(
      pluginId,
      proposal.idempotencyKey,
    );
    if (existingReceipt != null) {
      return {
        'status': 'duplicate',
        'transactionPk': existingReceipt.targetId,
        'targetType': existingReceipt.targetType,
      };
    }

    final edited = await confirmCallback(proposal);
    if (edited == null) {
      return {'status': 'cancelled'};
    }

    final wallets = await db.getAllWallets();
    final categories = await db.getAllCategories();

    final String walletFk = _resolveWalletFk(edited.walletId, wallets);
    final String categoryFk = _resolveCategoryFk(
      categoryId: edited.categoryId,
      categoryHint: edited.categoryHint,
      isIncome: edited.isIncome,
      categories: categories,
    );

    final TransactionSpecialType? specialType =
        _mapSpecialType(edited.specialType);

    final txPk = _uuid.v4();
    final double signedAmount =
        edited.isIncome ? edited.amount.abs() : -edited.amount.abs();

    final tx = Transaction(
      transactionPk: txPk,
      name: edited.title,
      amount: signedAmount,
      note: edited.note,
      categoryFk: categoryFk,
      walletFk: walletFk,
      dateCreated: edited.occurredAt,
      dateTimeModified: DateTime.now(),
      income: edited.isIncome,
      paid: true,
      skipPaid: false,
      type: specialType,
      objectiveFk: edited.objectiveId,
      createdAnotherFutureTransaction: false,
    );

    await db.createOrUpdateTransaction(tx, insert: true);
    await db.insertPluginProposalReceipt(
      PluginProposalReceiptsCompanion(
        pluginId: Value(pluginId),
        idempotencyKey: Value(proposal.idempotencyKey),
        targetType: const Value('transaction'),
        targetId: Value(txPk),
        createdAt: Value(DateTime.now()),
      ),
    );

    return {
      'status': 'saved',
      'transactionPk': txPk,
    };
  }

  Future<Map<String, dynamic>> submitBatchProposals({
    required String pluginId,
    required String pluginName,
    required List<PluginTransactionProposal> proposals,
    required Future<bool> Function(
      List<PluginTransactionProposal> itemsToQueue,
      int duplicateCount,
    ) confirmCallback,
  }) async {
    if (proposals.isEmpty || proposals.length > kMaxPluginBatchProposals) {
      throw PluginProposalValidationException(
        'INVALID_BATCH_SIZE',
        'Số lượng đề xuất hàng loạt phải từ 1 đến $kMaxPluginBatchProposals (nhận được ${proposals.length}).',
      );
    }

    final seenKeys = <String>{};
    final List<PluginTransactionProposal> toQueue = [];
    int duplicateCount = 0;

    for (final item in proposals) {
      if (!seenKeys.add(item.idempotencyKey)) {
        duplicateCount++;
        continue;
      }
      final existing = await db.getPluginProposalReceipt(
        pluginId,
        item.idempotencyKey,
      );
      if (existing != null) {
        duplicateCount++;
        continue;
      }
      toQueue.add(item);
    }

    if (toQueue.isEmpty) {
      return {
        'status': 'duplicate',
        'insertedCount': 0,
        'duplicateCount': duplicateCount,
        'pendingIds': const <String>[],
      };
    }

    final approved = await confirmCallback(toQueue, duplicateCount);
    if (!approved) {
      return {
        'status': 'cancelled',
        'insertedCount': 0,
        'duplicateCount': duplicateCount,
        'pendingIds': const <String>[],
      };
    }

    final now = DateTime.now();
    final List<String> insertedIds = [];

    await db.transaction(() async {
      for (final item in toQueue) {
        final dedupeHash = sha256
            .convert(utf8.encode('plugin|$pluginId|${item.idempotencyKey}'))
            .toString();

        final existingPending = await (db.select(db.pendingTransactions)
              ..where((t) => t.dedupeHash.equals(dedupeHash)))
            .getSingleOrNull();
        if (existingPending != null) {
          duplicateCount++;
          await db.insertPluginProposalReceipt(
            PluginProposalReceiptsCompanion(
              pluginId: Value(pluginId),
              idempotencyKey: Value(item.idempotencyKey),
              targetType: const Value('pending_inbox'),
              targetId: Value(existingPending.id),
              createdAt: Value(now),
            ),
          );
          continue;
        }

        final pendingId = _uuid.v4();
        final snippet = item.note.isNotEmpty
            ? item.note
            : 'Đề xuất từ plugin $pluginName';

        await db.into(db.pendingTransactions).insert(
              PendingTransactionsCompanion.insert(
                id: pendingId,
                source: 'plugin',
                rawAppPkg: Value('plugin:$pluginId'),
                merchantOrTitle: item.title,
                amountMinor: item.amount.round().abs(),
                direction: item.direction,
                suggestedWalletId: Value(item.walletId),
                suggestedCategoryId: Value(item.categoryId ?? item.categoryHint),
                confidence: const Value(0.95),
                dedupeHash: dedupeHash,
                status: const Value('pending'),
                occurredAt: item.occurredAt,
                createdAt: now,
                sanitizedSnippet: snippet,
              ),
            );

        await db.insertPluginProposalReceipt(
          PluginProposalReceiptsCompanion(
            pluginId: Value(pluginId),
            idempotencyKey: Value(item.idempotencyKey),
            targetType: const Value('pending_inbox'),
            targetId: Value(pendingId),
            createdAt: Value(now),
          ),
        );
        insertedIds.add(pendingId);
      }
    });

    return {
      'status': insertedIds.isEmpty ? 'duplicate' : 'queued',
      'insertedCount': insertedIds.length,
      'duplicateCount': duplicateCount,
      'pendingIds': insertedIds,
    };
  }

  String _resolveWalletFk(String? requested, List<TransactionWallet> wallets) {
    if (requested != null && wallets.any((w) => w.walletPk == requested)) {
      return requested;
    }
    if (wallets.isNotEmpty) {
      return wallets.first.walletPk;
    }
    return '0';
  }

  String _resolveCategoryFk({
    required String? categoryId,
    required String? categoryHint,
    required bool isIncome,
    required List<TransactionCategory> categories,
  }) {
    if (categoryId != null &&
        categories.any((c) => c.categoryPk == categoryId)) {
      return categoryId;
    }
    if (categoryHint != null && categoryHint.trim().isNotEmpty) {
      final needle = categoryHint.trim().toLowerCase();
      for (final c in categories) {
        if (c.name.toLowerCase() == needle) return c.categoryPk;
      }
      for (final c in categories) {
        if (c.name.toLowerCase().contains(needle) ||
            needle.contains(c.name.toLowerCase())) {
          return c.categoryPk;
        }
      }
    }
    for (final c in categories) {
      if (c.income == isIncome) return c.categoryPk;
    }
    if (categories.isNotEmpty) {
      return categories.first.categoryPk;
    }
    return '0';
  }

  TransactionSpecialType? _mapSpecialType(String? raw) {
    switch (raw) {
      case 'credit':
        return TransactionSpecialType.credit;
      case 'debt':
        return TransactionSpecialType.debt;
      default:
        return null;
    }
  }
}

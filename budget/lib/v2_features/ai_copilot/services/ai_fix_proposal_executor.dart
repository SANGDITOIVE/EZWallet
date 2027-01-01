import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

class AiFixExecutionResult {
  final bool ok;
  final String message;
  final Future<void> Function()? undo;

  const AiFixExecutionResult({
    required this.ok,
    required this.message,
    this.undo,
  });
}

/// Executes user-confirmed 1-tap fix proposals safely through standard Drift
/// DAO methods (which automatically record `V2ChangelogRecorder` delta ops)
/// and returns an explicit Undo callback for every mutation.
class AiFixProposalExecutor {
  static const Uuid _uuid = Uuid();

  final FinanceDatabase db;

  const AiFixProposalExecutor(this.db);

  Future<AiFixExecutionResult> execute(AiFixProposal proposal) async {
    try {
      final result = switch (proposal.actionType) {
        AiFixActionType.deleteDuplicate => await _deleteDuplicate(proposal),
        AiFixActionType.flipSign => await _flipSign(proposal),
        AiFixActionType.updateCategory => await _updateCategory(proposal),
        AiFixActionType.linkTransfer => await _linkTransfer(proposal),
        AiFixActionType.createAdjustment => await _createAdjustment(proposal),
      };
      if (result.ok) {
        WidgetSyncCoordinator.scheduleRefresh();
      }
      return result;
    } catch (e) {
      return AiFixExecutionResult(
        ok: false,
        message: 'Không thể áp dụng thay đổi: $e',
      );
    }
  }

  Future<AiFixExecutionResult> _deleteDuplicate(AiFixProposal p) async {
    final pk = p.primaryTxPk;
    if (pk == null || pk.isEmpty) {
      return const AiFixExecutionResult(ok: false, message: 'Thiếu mã giao dịch.');
    }
    final existing = await db.getTransactionFromPk(pk);
    await db.deleteTransactions([pk]);
    return AiFixExecutionResult(
      ok: true,
      message: 'Đã xóa bản ghi trùng "${existing.name}".',
      undo: () async {
        await db.into(db.transactions).insertOnConflictUpdate(existing);
        await V2ChangelogRecorder.recordTransactionUpsert(db, existing);
        WidgetSyncCoordinator.scheduleRefresh();
      },
    );
  }

  Future<AiFixExecutionResult> _flipSign(AiFixProposal p) async {
    final pk = p.primaryTxPk;
    if (pk == null || pk.isEmpty) {
      return const AiFixExecutionResult(ok: false, message: 'Thiếu mã giao dịch.');
    }
    final existing = await db.getTransactionFromPk(pk);
    final updated = existing.copyWith(
      amount: -existing.amount,
      income: !existing.income,
      dateTimeModified: Value(DateTime.now()),
    );
    await db.createOrUpdateTransaction(
      updated,
      updateSharedEntry: false,
      originalTransaction: existing,
    );
    return AiFixExecutionResult(
      ok: true,
      message: 'Đã đảo dấu thu/chi cho "${existing.name}".',
      undo: () async {
        await db.createOrUpdateTransaction(
          existing,
          updateSharedEntry: false,
          originalTransaction: updated,
        );
        WidgetSyncCoordinator.scheduleRefresh();
      },
    );
  }

  Future<AiFixExecutionResult> _updateCategory(AiFixProposal p) async {
    final pk = p.primaryTxPk;
    final targetCat = p.targetCategoryPk;
    if (pk == null || pk.isEmpty || targetCat == null || targetCat.isEmpty) {
      return const AiFixExecutionResult(ok: false, message: 'Thiếu dữ liệu danh mục.');
    }
    final existing = await db.getTransactionFromPk(pk);
    final updated = existing.copyWith(
      categoryFk: targetCat,
      dateTimeModified: Value(DateTime.now()),
    );
    await db.createOrUpdateTransaction(
      updated,
      updateSharedEntry: false,
      originalTransaction: existing,
    );
    return AiFixExecutionResult(
      ok: true,
      message: 'Đã cập nhật danh mục cho "${existing.name}".',
      undo: () async {
        await db.createOrUpdateTransaction(
          existing,
          updateSharedEntry: false,
          originalTransaction: updated,
        );
        WidgetSyncCoordinator.scheduleRefresh();
      },
    );
  }

  Future<AiFixExecutionResult> _linkTransfer(AiFixProposal p) async {
    final pk1 = p.primaryTxPk;
    final pk2 = p.secondaryTxPk;
    if (pk1 == null || pk2 == null || pk1.isEmpty || pk2.isEmpty) {
      return const AiFixExecutionResult(ok: false, message: 'Thiếu cặp giao dịch.');
    }
    final tx1 = await db.getTransactionFromPk(pk1);
    final tx2 = await db.getTransactionFromPk(pk2);
    final now = DateTime.now();
    final tx1Updated = tx1.copyWith(
      pairedTransactionFk: Value(tx2.transactionPk),
      dateTimeModified: Value(now),
    );
    final tx2Updated = tx2.copyWith(
      pairedTransactionFk: Value(tx1.transactionPk),
      dateTimeModified: Value(now),
    );
    await db.createOrUpdateTransaction(
      tx1Updated,
      updateSharedEntry: false,
      originalTransaction: tx1,
    );
    await db.createOrUpdateTransaction(
      tx2Updated,
      updateSharedEntry: false,
      originalTransaction: tx2,
    );
    return AiFixExecutionResult(
      ok: true,
      message: 'Đã ghép cặp chuyển khoản.',
      undo: () async {
        await db.createOrUpdateTransaction(
          tx1,
          updateSharedEntry: false,
          originalTransaction: tx1Updated,
        );
        await db.createOrUpdateTransaction(
          tx2,
          updateSharedEntry: false,
          originalTransaction: tx2Updated,
        );
        WidgetSyncCoordinator.scheduleRefresh();
      },
    );
  }

  Future<AiFixExecutionResult> _createAdjustment(AiFixProposal p) async {
    final walletPk = p.walletPk;
    final delta = p.adjustmentAmount;
    if (walletPk == null || walletPk.isEmpty || delta == null || delta == 0) {
      return const AiFixExecutionResult(
        ok: false,
        message: 'Không có chênh lệch để điều chỉnh.',
      );
    }
    final newPk = 'ai_adj_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now();
    final tx = Transaction(
      transactionPk: newPk,
      name: 'Điều chỉnh số dư (AI Đối soát)',
      amount: delta,
      note: p.description,
      categoryFk: '0',
      walletFk: walletPk,
      dateCreated: now,
      dateTimeModified: now,
      income: delta > 0,
      paid: true,
      skipPaid: false,
      createdAnotherFutureTransaction: false,
    );
    final beforePks = (await db.select(db.transactions).get())
        .map((t) => t.transactionPk)
        .toSet();
    await db.createOrUpdateTransaction(
      tx,
      insert: true,
      updateSharedEntry: false,
    );
    final afterRows = await db.select(db.transactions).get();
    final created = afterRows
        .where((t) => !beforePks.contains(t.transactionPk))
        .toList();
    final undoPks = created.isNotEmpty
        ? created.map((t) => t.transactionPk).toList()
        : <String>[newPk];
    return AiFixExecutionResult(
      ok: true,
      message: 'Đã tạo bút toán điều chỉnh số dư.',
      undo: () async {
        await db.deleteTransactions(undoPks);
        WidgetSyncCoordinator.scheduleRefresh();
      },
    );
  }
}

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:uuid/uuid.dart';

class AiFixPreviewData {
  final String title;
  final String subtitle;
  final String beforeLabel;
  final String beforeValue;
  final String afterLabel;
  final String afterValue;
  final String? warningNote;

  const AiFixPreviewData({
    required this.title,
    required this.subtitle,
    required this.beforeLabel,
    required this.beforeValue,
    required this.afterLabel,
    required this.afterValue,
    this.warningNote,
  });
}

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

  String _fmtDateDdMm(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  Future<AiFixPreviewData> buildPreview(AiFixProposal proposal) async {
    final wallets = await db.getAllWallets();
    final walletNameMap = {for (final w in wallets) w.walletPk: w.name};
    final cats = await db.getAllCategories(includeSubCategories: true);
    final catNameMap = {for (final c in cats) c.categoryPk: c.name};

    String txSubtitle(Transaction tx) {
      final wName = walletNameMap[tx.walletFk] ?? tx.walletFk;
      final label = tx.name.trim().isNotEmpty ? tx.name.trim() : 'Giao dịch';
      return '$label · $wName · ${_fmtDateDdMm(tx.dateCreated)}';
    }

    switch (proposal.actionType) {
      case AiFixActionType.deleteDuplicate:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: 'Hiện tại',
            beforeValue: 'Bản ghi nghi trùng',
            afterLabel: 'Sau khi sửa',
            afterValue: 'Đã xóa khỏi sổ',
            warningNote: 'Bạn có thể bấm Hoàn tác ngay sau khi xóa.',
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final catName = catNameMap[tx.categoryFk] ?? 'Khác';
        return AiFixPreviewData(
          title: 'Xóa bản ghi trùng',
          subtitle: txSubtitle(tx),
          beforeLabel: 'Cũ (giữ trong sổ)',
          beforeValue: '${formatAiMoney(tx.amount)} · $catName',
          afterLabel: 'Mới',
          afterValue: 'Xóa khỏi sổ',
          warningNote: 'Sẽ chỉ xóa 1 bản ghi này. Có thể Hoàn tác ngay sau đó.',
        );

      case AiFixActionType.flipSign:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: 'Cũ',
            beforeValue: 'Dấu hiện tại',
            afterLabel: 'Mới',
            afterValue: 'Đảo chiều thu/chi',
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final newAmount = -tx.amount;
        final oldKind = tx.amount >= 0 ? 'Thu (+)' : 'Chi (-)';
        final newKind = newAmount >= 0 ? 'Thu (+)' : 'Chi (-)';
        return AiFixPreviewData(
          title: newAmount < 0 ? 'Đổi thành chi' : 'Đổi thành thu',
          subtitle: txSubtitle(tx),
          beforeLabel: 'Cũ ($oldKind)',
          beforeValue: formatAiMoney(tx.amount),
          afterLabel: 'Mới ($newKind)',
          afterValue: formatAiMoney(newAmount),
        );

      case AiFixActionType.updateCategory:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: 'Cũ',
            beforeValue: 'Danh mục cũ',
            afterLabel: 'Mới',
            afterValue: proposal.targetCategoryPk ?? 'Danh mục mới',
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final oldCat = catNameMap[tx.categoryFk] ?? 'Khác';
        final newCat = catNameMap[proposal.targetCategoryPk ?? ''] ??
            (proposal.targetCategoryPk ?? 'Khác');
        return AiFixPreviewData(
          title: 'Đổi danh mục',
          subtitle: txSubtitle(tx),
          beforeLabel: 'Danh mục cũ',
          beforeValue: oldCat,
          afterLabel: 'Danh mục mới',
          afterValue: newCat,
        );

      case AiFixActionType.linkTransfer:
        final pk1 = proposal.primaryTxPk;
        final pk2 = proposal.secondaryTxPk;
        if (pk1 == null || pk2 == null || pk1.isEmpty || pk2.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: 'Cũ',
            beforeValue: '2 giao dịch rời nhau',
            afterLabel: 'Mới',
            afterValue: 'Ghép cặp chuyển ví',
          );
        }
        final tx1 = await db.getTransactionFromPk(pk1);
        final tx2 = await db.getTransactionFromPk(pk2);
        final w1 = walletNameMap[tx1.walletFk] ?? tx1.walletFk;
        final w2 = walletNameMap[tx2.walletFk] ?? tx2.walletFk;
        return AiFixPreviewData(
          title: 'Ghép cặp chuyển ví',
          subtitle: '$w1 ↔ $w2 · ${formatAiMoney(tx1.amount.abs())}',
          beforeLabel: 'Cũ',
          beforeValue: 'Tính tách lẻ thu/chi ở 2 ví',
          afterLabel: 'Mới',
          afterValue: 'Liên kết là 1 giao dịch chuyển ví',
        );

      case AiFixActionType.createAdjustment:
        final wName = walletNameMap[proposal.walletPk ?? ''] ??
            (proposal.walletPk ?? 'Ví');
        final delta = proposal.adjustmentAmount ?? 0;
        final sign = delta > 0 ? '+' : '';
        return AiFixPreviewData(
          title: 'Điều chỉnh số dư ví',
          subtitle: '$wName · không tính vào thu/chi',
          beforeLabel: 'Chênh lệch hiện tại',
          beforeValue: '$sign${formatAiMoney(delta)}',
          afterLabel: 'Sau khi tạo bút toán',
          afterValue: 'Khớp số dư thực tế',
        );

      case AiFixActionType.markBillPaid:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: 'Cũ',
            beforeValue: 'Chưa thanh toán',
            afterLabel: 'Mới',
            afterValue: 'Đã thanh toán',
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        return AiFixPreviewData(
          title: 'Đánh dấu đã trả',
          subtitle: txSubtitle(tx),
          beforeLabel: 'Cũ',
          beforeValue: 'Chưa trả · ${formatAiMoney(tx.amount.abs())}',
          afterLabel: 'Mới',
          afterValue: 'Đã trả · ${formatAiMoney(tx.amount.abs())}',
        );
    }
  }

  Future<AiFixExecutionResult> execute(AiFixProposal proposal) async {
    try {
      final result = switch (proposal.actionType) {
        AiFixActionType.deleteDuplicate => await _deleteDuplicate(proposal),
        AiFixActionType.flipSign => await _flipSign(proposal),
        AiFixActionType.updateCategory => await _updateCategory(proposal),
        AiFixActionType.linkTransfer => await _linkTransfer(proposal),
        AiFixActionType.createAdjustment => await _createAdjustment(proposal),
        AiFixActionType.markBillPaid => await _markBillPaid(proposal),
      };
      if (result.ok) {
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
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
        await (db.delete(db.deleteLogs)
              ..where((d) =>
                  d.entryPk.equals(pk) &
                  d.type.equals(DeleteLogType.Transaction.index)))
            .go();
        await V2ChangelogRecorder.recordTransactionUpsert(db, existing);
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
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
      message: existing.amount > 0
          ? 'Đã đổi thành chi cho "${existing.name}".'
          : 'Đã đổi thành thu cho "${existing.name}".',
      undo: () async {
        await db.createOrUpdateTransaction(
          existing,
          updateSharedEntry: false,
          originalTransaction: updated,
        );
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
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
        AiCopilotRuntime.instance.notifyDataChanged();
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
      message: 'Đã ghép cặp chuyển ví.',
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
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }

  Future<AiFixExecutionResult> _markBillPaid(AiFixProposal p) async {
    final pk = p.primaryTxPk;
    if (pk == null || pk.isEmpty) {
      return const AiFixExecutionResult(ok: false, message: 'Thiếu mã hóa đơn.');
    }
    final existing = await db.getTransactionFromPk(pk);
    final updated = existing.copyWith(
      paid: true,
      dateTimeModified: Value(DateTime.now()),
    );
    await db.createOrUpdateTransaction(
      updated,
      updateSharedEntry: false,
      originalTransaction: existing,
    );
    return AiFixExecutionResult(
      ok: true,
      message: 'Đã đánh dấu đã trả "${existing.name}".',
      undo: () async {
        await db.createOrUpdateTransaction(
          existing,
          updateSharedEntry: false,
          originalTransaction: updated,
        );
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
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
      name: 'Điều chỉnh số dư (Khớp số dư)',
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
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }
}

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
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
    final l = AiCopilotL10n.current;
    final wallets = await db.getAllWallets();
    final walletNameMap = {for (final w in wallets) w.walletPk: w.name};
    final cats = await db.getAllCategories(includeSubCategories: true);
    final catNameMap = {for (final c in cats) c.categoryPk: c.name};

    String txSubtitle(Transaction tx) {
      final wName = walletNameMap[tx.walletFk] ?? tx.walletFk;
      final label = tx.name.trim().isNotEmpty
          ? tx.name.trim()
          : l.t('Giao dịch', 'Transaction');
      return '$label · $wName · ${_fmtDateDdMm(tx.dateCreated)}';
    }

    switch (proposal.actionType) {
      case AiFixActionType.deleteDuplicate:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: l.t('Hiện tại', 'Before'),
            beforeValue: l.t('Bản ghi trùng lặp', 'Duplicate entry'),
            afterLabel: l.t('Sau khi sửa', 'After'),
            afterValue: l.t('Đã xóa khỏi sổ', 'Removed from ledger'),
            warningNote: l.t(
              'Bạn có thể bấm Hoàn tác ngay sau khi xóa.',
              'You can tap Undo right after deleting.',
            ),
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final catName = catNameMap[tx.categoryFk] ?? l.t('Khác', 'Other');
        return AiFixPreviewData(
          title: l.t('Xóa bản ghi trùng', 'Delete duplicate'),
          subtitle: txSubtitle(tx),
          beforeLabel: l.t('Cũ (giữ trong sổ)', 'Before (in ledger)'),
          beforeValue: '${formatAiMoney(tx.amount)} · $catName',
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t('Xóa khỏi sổ', 'Remove from ledger'),
          warningNote: l.t(
            'Sẽ chỉ xóa 1 bản ghi này. Có thể Hoàn tác ngay sau đó.',
            'Only this 1 entry will be deleted. You can Undo right after.',
          ),
        );

      case AiFixActionType.flipSign:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: l.t('Cũ', 'Before'),
            beforeValue: l.t('Dấu hiện tại', 'Current sign'),
            afterLabel: l.t('Mới', 'After'),
            afterValue: l.t('Đảo chiều thu/chi', 'Switch income/expense'),
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final newAmount = -tx.amount;
        final oldKind = tx.amount >= 0
            ? l.t('Thu (+)', 'Income (+)')
            : l.t('Chi (-)', 'Expense (-)');
        final newKind = newAmount >= 0
            ? l.t('Thu (+)', 'Income (+)')
            : l.t('Chi (-)', 'Expense (-)');
        return AiFixPreviewData(
          title: newAmount < 0
              ? l.t('Đổi thành chi', 'Change to expense')
              : l.t('Đổi thành thu', 'Change to income'),
          subtitle: txSubtitle(tx),
          beforeLabel: l.t('Cũ ($oldKind)', 'Before ($oldKind)'),
          beforeValue: formatAiMoney(tx.amount),
          afterLabel: l.t('Mới ($newKind)', 'After ($newKind)'),
          afterValue: formatAiMoney(newAmount),
        );

      case AiFixActionType.updateCategory:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: l.t('Cũ', 'Before'),
            beforeValue: l.t('Danh mục cũ', 'Old category'),
            afterLabel: l.t('Mới', 'After'),
            afterValue:
                proposal.targetCategoryPk ?? l.t('Danh mục mới', 'New category'),
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final oldCat = catNameMap[tx.categoryFk] ?? l.t('Khác', 'Other');
        final newCat = catNameMap[proposal.targetCategoryPk ?? ''] ??
            (proposal.targetCategoryPk ?? l.t('Khác', 'Other'));
        return AiFixPreviewData(
          title: l.t('Đổi danh mục', 'Change category'),
          subtitle: txSubtitle(tx),
          beforeLabel: l.t('Danh mục cũ', 'Old category'),
          beforeValue: oldCat,
          afterLabel: l.t('Danh mục mới', 'New category'),
          afterValue: newCat,
        );

      case AiFixActionType.linkTransfer:
        final pk1 = proposal.primaryTxPk;
        final pk2 = proposal.secondaryTxPk;
        if (pk1 == null || pk2 == null || pk1.isEmpty || pk2.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: l.t('Cũ', 'Before'),
            beforeValue: l.t('2 giao dịch rời nhau', '2 separate entries'),
            afterLabel: l.t('Mới', 'After'),
            afterValue: l.t('Ghép cặp chuyển ví', 'Linked wallet transfer'),
          );
        }
        final tx1 = await db.getTransactionFromPk(pk1);
        final tx2 = await db.getTransactionFromPk(pk2);
        final w1 = walletNameMap[tx1.walletFk] ?? tx1.walletFk;
        final w2 = walletNameMap[tx2.walletFk] ?? tx2.walletFk;
        return AiFixPreviewData(
          title: l.t('Ghép cặp chuyển ví', 'Link wallet transfer'),
          subtitle: '$w1 ↔ $w2 · ${formatAiMoney(tx1.amount.abs())}',
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t(
            'Tính tách lẻ thu/chi ở 2 ví',
            'Counted separately in 2 wallets',
          ),
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t(
            'Liên kết là 1 giao dịch chuyển ví',
            'Linked as 1 wallet transfer',
          ),
        );

      case AiFixActionType.createAdjustment:
        final wName = walletNameMap[proposal.walletPk ?? ''] ??
            (proposal.walletPk ?? l.t('Ví', 'Wallet'));
        final delta = proposal.adjustmentAmount ?? 0;
        final sign = delta > 0 ? '+' : '';
        return AiFixPreviewData(
          title: l.t('Điều chỉnh số dư ví', 'Adjust wallet balance'),
          subtitle: l.t(
            '$wName · không tính vào thu/chi',
            '$wName · excluded from income/expense',
          ),
          beforeLabel: l.t('Chênh lệch hiện tại', 'Current gap'),
          beforeValue: '$sign${formatAiMoney(delta)}',
          afterLabel: l.t('Sau khi tạo bút toán', 'After adjustment'),
          afterValue: l.t('Khớp số dư thực tế', 'Matches actual balance'),
        );

      case AiFixActionType.markBillPaid:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: l.t('Cũ', 'Before'),
            beforeValue: l.t('Chưa thanh toán', 'Unpaid'),
            afterLabel: l.t('Mới', 'After'),
            afterValue: l.t('Đã thanh toán', 'Paid'),
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        return AiFixPreviewData(
          title: l.t('Đánh dấu đã trả', 'Mark as paid'),
          subtitle: txSubtitle(tx),
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t(
            'Chưa trả · ${formatAiMoney(tx.amount.abs())}',
            'Unpaid · ${formatAiMoney(tx.amount.abs())}',
          ),
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t(
            'Đã trả · ${formatAiMoney(tx.amount.abs())}',
            'Paid · ${formatAiMoney(tx.amount.abs())}',
          ),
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
        message: AiCopilotL10n.current.t(
          'Không thể áp dụng thay đổi: $e',
          'Could not apply change: $e',
        ),
      );
    }
  }

  Future<AiFixExecutionResult> _deleteDuplicate(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final pk = p.primaryTxPk;
    if (pk == null || pk.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã giao dịch.', 'Missing transaction ID.'),
      );
    }
    final existing = await db.getTransactionFromPk(pk);
    await db.deleteTransactions([pk]);
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã xóa bản ghi trùng "${existing.name}".',
        'Deleted duplicate "${existing.name}".',
      ),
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
    final l = AiCopilotL10n.current;
    final pk = p.primaryTxPk;
    if (pk == null || pk.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã giao dịch.', 'Missing transaction ID.'),
      );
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
          ? l.t(
              'Đã đổi thành chi cho "${existing.name}".',
              'Changed "${existing.name}" to expense.',
            )
          : l.t(
              'Đã đổi thành thu cho "${existing.name}".',
              'Changed "${existing.name}" to income.',
            ),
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
    final l = AiCopilotL10n.current;
    final pk = p.primaryTxPk;
    final targetCat = p.targetCategoryPk;
    if (pk == null || pk.isEmpty || targetCat == null || targetCat.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu dữ liệu danh mục.', 'Missing category data.'),
      );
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
      message: l.t(
        'Đã cập nhật danh mục cho "${existing.name}".',
        'Updated category for "${existing.name}".',
      ),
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
    final l = AiCopilotL10n.current;
    final pk1 = p.primaryTxPk;
    final pk2 = p.secondaryTxPk;
    if (pk1 == null || pk2 == null || pk1.isEmpty || pk2.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu cặp giao dịch.', 'Missing transfer pair.'),
      );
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
      message: l.t('Đã ghép cặp chuyển ví.', 'Linked wallet transfer.'),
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
    final l = AiCopilotL10n.current;
    final pk = p.primaryTxPk;
    if (pk == null || pk.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã hóa đơn.', 'Missing bill ID.'),
      );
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
      message: l.t(
        'Đã đánh dấu đã trả "${existing.name}".',
        'Marked "${existing.name}" as paid.',
      ),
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
    final l = AiCopilotL10n.current;
    final walletPk = p.walletPk;
    final delta = p.adjustmentAmount;
    if (walletPk == null || walletPk.isEmpty || delta == null || delta == 0) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t(
          'Không có chênh lệch để điều chỉnh.',
          'No balance gap to adjust.',
        ),
      );
    }
    final newPk = 'ai_adj_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now();
    final tx = Transaction(
      transactionPk: newPk,
      name: l.t(
        'Điều chỉnh số dư (Khớp số dư)',
        'Balance adjustment (Check balance)',
      ),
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
      message: l.t(
        'Đã tạo bút toán điều chỉnh số dư.',
        'Created balance adjustment entry.',
      ),
      undo: () async {
        await db.deleteTransactions(undoPks);
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }
}

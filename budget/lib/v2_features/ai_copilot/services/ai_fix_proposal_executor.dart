import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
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

      case AiFixActionType.skipBill:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title.isNotEmpty
                ? proposal.title
                : l.t('Bỏ qua kỳ này', 'Skip this bill'),
            subtitle: proposal.description,
            beforeLabel: l.t('Cũ', 'Before'),
            beforeValue: l.t('Chưa thanh toán', 'Unpaid'),
            afterLabel: l.t('Mới', 'After'),
            afterValue: l.t('Bỏ qua kỳ này', 'Skipped'),
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        return AiFixPreviewData(
          title: l.t('Bỏ qua kỳ này', 'Skip this bill'),
          subtitle: txSubtitle(tx),
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t(
            'Chưa thanh toán · ${formatAiMoney(tx.amount.abs())}',
            'Unpaid · ${formatAiMoney(tx.amount.abs())}',
          ),
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t('Bỏ qua kỳ này', 'Skipped'),
        );

      case AiFixActionType.dismissAuditFinding:
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : l.t('Bỏ qua cảnh báo', 'Dismiss warning'),
          subtitle: proposal.description,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t('Đang hiện ở Dữ liệu', 'Visible in Data'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t('Đã bỏ qua', 'Dismissed'),
        );

      case AiFixActionType.dismissDuplicateBill:
        final name = (proposal.payload['name'] ?? proposal.description).toString();
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : l.t('Bỏ qua hóa đơn trùng', 'Dismiss duplicate bill'),
          subtitle: name,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t('Cảnh báo trùng lặp', 'Duplicate alert'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t('Đã bỏ qua', 'Dismissed'),
        );

      case AiFixActionType.restoreDismissedIssue:
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : l.t('Khôi phục cảnh báo', 'Restore alert'),
          subtitle: proposal.description,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t('Đã bỏ qua', 'Dismissed'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: l.t('Hiện lại', 'Visible again'),
        );

      case AiFixActionType.createTransaction:
        final rawAmt = (proposal.payload['amount'] as num?)?.toDouble() ?? 0;
        final isInc = proposal.payload['income'] == true;
        final signed = isInc ? rawAmt.abs() : -rawAmt.abs();
        final name = (proposal.payload['name'] ?? l.t('Giao dịch mới', 'New transaction')).toString();
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : l.t('Thêm giao dịch', 'Add transaction'),
          subtitle: name,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: l.t('Chưa có giao dịch', 'Not in ledger'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: formatAiMoney(signed),
        );

      case AiFixActionType.updateTransaction:
        final pk = proposal.primaryTxPk;
        if (pk == null || pk.isEmpty) {
          return AiFixPreviewData(
            title: proposal.title,
            subtitle: proposal.description,
            beforeLabel: l.t('Cũ', 'Before'),
            beforeValue: l.t('Giao dịch hiện tại', 'Current entry'),
            afterLabel: l.t('Mới', 'After'),
            afterValue: l.t('Cập nhật thông tin', 'Updated entry'),
          );
        }
        final tx = await db.getTransactionFromPk(pk);
        final nextName = (proposal.payload['name'] ?? tx.name).toString();
        final rawAmt = (proposal.payload['amount'] as num?)?.toDouble();
        final nextIncome = proposal.payload['income'] is bool
            ? proposal.payload['income'] as bool
            : tx.income;
        final nextAmount = rawAmt != null
            ? (nextIncome ? rawAmt.abs() : -rawAmt.abs())
            : (nextIncome ? tx.amount.abs() : -tx.amount.abs());
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : l.t('Sửa giao dịch', 'Edit transaction'),
          subtitle: txSubtitle(tx),
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: '${tx.name} · ${formatAiMoney(tx.amount)}',
          afterLabel: l.t('Mới', 'After'),
          afterValue: '$nextName · ${formatAiMoney(nextAmount)}',
        );

      case AiFixActionType.updateSpendingCap:
        final profile = await AiCopilotStorageRepository(db).getProfile();
        final nextCap = (proposal.payload['monthlySpendingCap'] as num?)?.toDouble() ??
            profile.monthlySpendingCap;
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : l.t('Cập nhật chi tối đa tháng', 'Update monthly limit'),
          subtitle: l.t('Cài đặt trợ lý', 'Assistant settings'),
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: profile.monthlySpendingCap > 0
              ? formatAiMoney(profile.monthlySpendingCap)
              : l.t('Chưa đặt', 'Not set'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: formatAiMoney(nextCap),
        );

      case AiFixActionType.createOrUpdateBudget:
        final bName = (proposal.payload['name'] ?? l.t('Ngân sách', 'Budget')).toString();
        final bAmt = (proposal.payload['amount'] as num?)?.toDouble() ?? 0;
        final isEdit = (proposal.payload['budgetPk'] ?? '').toString().isNotEmpty;
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : (isEdit
                  ? l.t('Sửa ngân sách', 'Update budget')
                  : l.t('Tạo ngân sách', 'Create budget')),
          subtitle: bName,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: isEdit
              ? l.t('Ngân sách hiện tại', 'Existing budget')
              : l.t('Chưa có', 'None'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: formatAiMoney(bAmt),
        );

      case AiFixActionType.createOrUpdateGoal:
        final gName = (proposal.payload['name'] ?? l.t('Mục tiêu', 'Goal')).toString();
        final gAmt = (proposal.payload['amount'] as num?)?.toDouble() ?? 0;
        final isEdit = (proposal.payload['objectivePk'] ?? '').toString().isNotEmpty;
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : (isEdit
                  ? l.t('Sửa mục tiêu', 'Update goal')
                  : l.t('Tạo mục tiêu', 'Create goal')),
          subtitle: gName,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: isEdit
              ? l.t('Mục tiêu hiện tại', 'Existing goal')
              : l.t('Chưa có', 'None'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: formatAiMoney(gAmt),
        );

      case AiFixActionType.createOrUpdateAgent:
        final aName = (proposal.payload['name'] ?? l.t('Trợ lý mới', 'New assistant')).toString();
        final aDesc = (proposal.payload['description'] ?? '').toString();
        final isEdit = (proposal.payload['agentId'] ?? '').toString().isNotEmpty;
        return AiFixPreviewData(
          title: proposal.title.isNotEmpty
              ? proposal.title
              : (isEdit
                  ? l.t('Sửa trợ lý', 'Update assistant')
                  : l.t('Tạo trợ lý mới', 'Create assistant')),
          subtitle: aName,
          beforeLabel: l.t('Cũ', 'Before'),
          beforeValue: isEdit
              ? l.t('Cấu hình hiện tại', 'Current config')
              : l.t('Chưa có', 'None'),
          afterLabel: l.t('Mới', 'After'),
          afterValue: aDesc.isNotEmpty ? aDesc : aName,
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
        AiFixActionType.skipBill => await _skipBill(proposal),
        AiFixActionType.dismissAuditFinding => await _dismissAuditFinding(proposal),
        AiFixActionType.dismissDuplicateBill => await _dismissDuplicateBill(proposal),
        AiFixActionType.restoreDismissedIssue => await _restoreDismissedIssue(proposal),
        AiFixActionType.createTransaction => await _createTransaction(proposal),
        AiFixActionType.updateTransaction => await _updateTransaction(proposal),
        AiFixActionType.updateSpendingCap => await _updateSpendingCap(proposal),
        AiFixActionType.createOrUpdateBudget => await _createOrUpdateBudget(proposal),
        AiFixActionType.createOrUpdateGoal => await _createOrUpdateGoal(proposal),
        AiFixActionType.createOrUpdateAgent => await _createOrUpdateAgent(proposal),
      };
      if (result.ok) {
        await DailyBriefService.invalidateCachedNarrative();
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

  Future<AiFixExecutionResult> _skipBill(AiFixProposal p) async {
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
      skipPaid: true,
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
        'Đã bỏ qua hóa đơn "${existing.name}".',
        'Skipped bill "${existing.name}".',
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

  // ---------------------------------------------------------------------------
  // Deep Chat Actions (dismissals, transactions, cap, budgets, goals, agents)
  // ---------------------------------------------------------------------------

  Future<AiFixExecutionResult> _dismissAuditFinding(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final findingId =
        (p.payload['findingId'] ?? p.proposalId).toString().trim();
    if (findingId.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã cảnh báo.', 'Missing finding ID.'),
      );
    }
    final label = (p.payload['label'] ?? p.title).toString();
    final repo = AiCopilotStorageRepository(db);
    await repo.dismissIssue(kind: 'audit', rawKey: findingId, label: label);
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã bỏ qua cảnh báo "$label".',
        'Dismissed warning "$label".',
      ),
      undo: () async {
        await repo.restoreDismissedIssue(kind: 'audit', rawKey: findingId);
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }

  Future<AiFixExecutionResult> _dismissDuplicateBill(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final groupKey = (p.payload['groupKey'] ?? '').toString().trim();
    if (groupKey.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã nhóm hóa đơn trùng.', 'Missing duplicate bill group.'),
      );
    }
    final label = (p.payload['name'] ?? p.title).toString();
    final repo = AiCopilotStorageRepository(db);
    await repo.dismissIssue(kind: 'bill_dup', rawKey: groupKey, label: label);
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã bỏ qua cảnh báo trùng "$label".',
        'Dismissed duplicate alert "$label".',
      ),
      undo: () async {
        await repo.restoreDismissedIssue(kind: 'bill_dup', rawKey: groupKey);
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }

  Future<AiFixExecutionResult> _restoreDismissedIssue(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final kind = (p.payload['kind'] ?? 'audit').toString().trim();
    final rawKey = (p.payload['rawKey'] ?? p.payload['findingId'] ?? p.payload['groupKey'] ?? '')
        .toString()
        .trim();
    if (rawKey.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã mục cần khôi phục.', 'Missing item key to restore.'),
      );
    }
    final label = (p.payload['label'] ?? p.title).toString();
    final repo = AiCopilotStorageRepository(db);
    await repo.restoreDismissedIssue(kind: kind, rawKey: rawKey);
    return AiFixExecutionResult(
      ok: true,
      message: l.t('Đã khôi phục "$label".', 'Restored "$label".'),
      undo: () async {
        await repo.dismissIssue(kind: kind, rawKey: rawKey, label: label);
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }

  Future<String?> _resolveWalletPk({String? walletPk, String? walletName}) async {
    final wallets = await db.getAllWallets();
    if (wallets.isEmpty) return null;
    if (walletPk != null && walletPk.trim().isNotEmpty) {
      final hit = wallets.where((w) => w.walletPk == walletPk.trim());
      if (hit.isNotEmpty) return hit.first.walletPk;
    }
    if (walletName != null && walletName.trim().isNotEmpty) {
      final lower = walletName.trim().toLowerCase();
      final hit = wallets.where((w) => w.name.toLowerCase().contains(lower));
      if (hit.isNotEmpty) return hit.first.walletPk;
    }
    return wallets.first.walletPk;
  }

  Future<String?> _resolveCategoryPk({
    String? categoryPk,
    String? categoryName,
    required bool income,
  }) async {
    final cats = (await db.getAllCategories(includeSubCategories: true))
        .where((c) => c.categoryPk != '0')
        .toList();
    if (cats.isEmpty) return null;
    if (categoryPk != null && categoryPk.trim().isNotEmpty) {
      final hit = cats.where((c) => c.categoryPk == categoryPk.trim());
      if (hit.isNotEmpty) return hit.first.categoryPk;
    }
    if (categoryName != null && categoryName.trim().isNotEmpty) {
      final lower = categoryName.trim().toLowerCase();
      final hit = cats.where((c) => c.name.toLowerCase().contains(lower));
      if (hit.isNotEmpty) return hit.first.categoryPk;
    }
    final byType = cats.where((c) => c.income == income);
    if (byType.isNotEmpty) return byType.first.categoryPk;
    return cats.first.categoryPk;
  }

  Future<AiFixExecutionResult> _createTransaction(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final rawAmt = (p.payload['amount'] as num?)?.toDouble() ?? 0;
    if (rawAmt == 0) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Số tiền phải khác 0.', 'Amount must be non-zero.'),
      );
    }
    final income = p.payload['income'] == true;
    final signedAmt = income ? rawAmt.abs() : -rawAmt.abs();
    final wPk = await _resolveWalletPk(
      walletPk: (p.payload['walletPk'] ?? p.walletPk)?.toString(),
      walletName: p.payload['walletName']?.toString(),
    );
    final cPk = await _resolveCategoryPk(
      categoryPk: (p.payload['categoryPk'] ?? p.targetCategoryPk)?.toString(),
      categoryName: p.payload['categoryName']?.toString(),
      income: income,
    );
    if (wPk == null || cPk == null) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Chưa có ví hoặc danh mục hợp lệ.', 'No valid wallet or category found.'),
      );
    }
    final now = DateTime.now();
    final dateParsed = DateTime.tryParse((p.payload['date'] ?? '').toString());
    final name = (p.payload['name'] ?? l.t('Giao dịch', 'Transaction')).toString().trim();
    final note = (p.payload['note'] ?? '').toString().trim();
    final tx = Transaction(
      transactionPk: 'ai_tx_${_uuid.v4().substring(0, 10)}',
      name: name,
      amount: signedAmt,
      note: note,
      categoryFk: cPk,
      walletFk: wPk,
      dateCreated: dateParsed ?? now,
      dateTimeModified: now,
      income: income,
      paid: p.payload['paid'] != false,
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
    final undoPks = created.map((t) => t.transactionPk).toList();
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã thêm giao dịch "$name" (${formatAiMoney(signedAmt)}).',
        'Added transaction "$name" (${formatAiMoney(signedAmt)}).',
      ),
      undo: undoPks.isEmpty
          ? null
          : () async {
              await db.deleteTransactions(undoPks);
              WidgetSyncCoordinator.scheduleRefresh();
              AiCopilotRuntime.instance.notifyDataChanged();
            },
    );
  }

  Future<AiFixExecutionResult> _updateTransaction(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final pk = (p.primaryTxPk ?? p.payload['txId'] ?? '').toString().trim();
    if (pk.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu mã giao dịch.', 'Missing transaction ID.'),
      );
    }
    final existing = await db.getTransactionFromPk(pk);
    final nextIncome = p.payload['income'] is bool
        ? p.payload['income'] as bool
        : existing.income;
    final rawAmt = (p.payload['amount'] as num?)?.toDouble();
    final nextAmount = rawAmt != null
        ? (nextIncome ? rawAmt.abs() : -rawAmt.abs())
        : (nextIncome ? existing.amount.abs() : -existing.amount.abs());
    final nextName = p.payload['name'] != null
        ? p.payload['name'].toString().trim()
        : existing.name;
    final nextNote = p.payload['note'] != null
        ? p.payload['note'].toString().trim()
        : existing.note;
    final wPk = (p.payload['walletPk'] != null || p.payload['walletName'] != null)
        ? (await _resolveWalletPk(
              walletPk: p.payload['walletPk']?.toString(),
              walletName: p.payload['walletName']?.toString(),
            ) ??
            existing.walletFk)
        : existing.walletFk;
    final cPk = (p.payload['categoryPk'] != null || p.payload['categoryName'] != null || p.targetCategoryPk != null)
        ? (await _resolveCategoryPk(
              categoryPk: (p.payload['categoryPk'] ?? p.targetCategoryPk)?.toString(),
              categoryName: p.payload['categoryName']?.toString(),
              income: nextIncome,
            ) ??
            existing.categoryFk)
        : existing.categoryFk;
    final parsedDate = DateTime.tryParse((p.payload['date'] ?? '').toString());
    final updated = existing.copyWith(
      name: nextName.isNotEmpty ? nextName : existing.name,
      amount: nextAmount,
      income: nextIncome,
      note: nextNote,
      walletFk: wPk,
      categoryFk: cPk,
      dateCreated: parsedDate ?? existing.dateCreated,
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
        'Đã cập nhật "${updated.name}".',
        'Updated "${updated.name}".',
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

  Future<AiFixExecutionResult> _updateSpendingCap(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final repo = AiCopilotStorageRepository(db);
    final prev = await repo.getProfile();
    final cap = (p.payload['monthlySpendingCap'] as num?)?.toDouble();
    final inc = (p.payload['monthlyIncomeTarget'] as num?)?.toDouble();
    final savePct = (p.payload['savingsRateTargetPct'] as num?)?.toDouble();
    final rules = p.payload['personalRules']?.toString();
    final next = prev.copyWith(
      monthlySpendingCap: cap != null && cap >= 0 ? cap : prev.monthlySpendingCap,
      monthlyIncomeTarget:
          inc != null && inc >= 0 ? inc : prev.monthlyIncomeTarget,
      savingsRateTargetPct:
          savePct != null && savePct >= 0 && savePct <= 100
              ? savePct
              : prev.savingsRateTargetPct,
      personalRules: rules ?? prev.personalRules,
    );
    await repo.saveProfile(next);
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã cập nhật chi tối đa tháng thành ${formatAiMoney(next.monthlySpendingCap)}.',
        'Updated monthly spending limit to ${formatAiMoney(next.monthlySpendingCap)}.',
      ),
      undo: () async {
        await repo.saveProfile(prev);
        WidgetSyncCoordinator.scheduleRefresh();
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }

  Future<AiFixExecutionResult> _createOrUpdateBudget(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final existingPk = (p.payload['budgetPk'] ?? '').toString().trim();
    final allBudgets = await db.getAllBudgets();
    Budget? existing;
    if (existingPk.isNotEmpty) {
      for (final b in allBudgets) {
        if (b.budgetPk == existingPk) {
          existing = b;
          break;
        }
      }
    }
    final name = (p.payload['name'] ?? existing?.name ?? '').toString().trim();
    final amount =
        (p.payload['amount'] as num?)?.toDouble() ?? existing?.amount ?? 0;
    if (name.isEmpty || amount <= 0) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t(
          'Tên và hạn mức ngân sách phải hợp lệ.',
          'Budget name and positive amount are required.',
        ),
      );
    }

    final now = DateTime.now();
    if (existing != null) {
      final prev = existing;
      final updated = prev.copyWith(
        name: name,
        amount: amount,
        pinned: p.payload['pinned'] is bool
            ? p.payload['pinned'] as bool
            : prev.pinned,
        dateTimeModified: Value(now),
      );
      await db.createOrUpdateBudget(updated, updateSharedEntry: false);
      return AiFixExecutionResult(
        ok: true,
        message: l.t(
          'Đã cập nhật ngân sách "$name" (${formatAiMoney(amount)}).',
          'Updated budget "$name" (${formatAiMoney(amount)}).',
        ),
        undo: () async {
          await db.createOrUpdateBudget(prev, updateSharedEntry: false);
          WidgetSyncCoordinator.scheduleRefresh();
          AiCopilotRuntime.instance.notifyDataChanged();
        },
      );
    }

    final wPk = await _resolveWalletPk(
          walletPk: p.payload['walletPk']?.toString(),
          walletName: p.payload['walletName']?.toString(),
        ) ??
        '0';
    final beforePks = allBudgets.map((b) => b.budgetPk).toSet();
    final budget = Budget(
      budgetPk: 'ai_bud_${_uuid.v4().substring(0, 8)}',
      name: name,
      amount: amount,
      startDate: DateTime(now.year, now.month, 1),
      endDate: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      income: p.payload['income'] == true,
      archived: false,
      addedTransactionsOnly: false,
      periodLength: 1,
      reoccurrence: BudgetReoccurence.monthly,
      dateCreated: now,
      dateTimeModified: now,
      pinned: p.payload['pinned'] != false,
      order: allBudgets.length,
      walletFk: wPk,
      isAbsoluteSpendingLimit: true,
    );
    await db.createOrUpdateBudget(
      budget,
      insert: true,
      updateSharedEntry: false,
    );
    final afterBudgets = await db.getAllBudgets();
    final created = afterBudgets
        .where((b) => !beforePks.contains(b.budgetPk))
        .toList();
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã tạo ngân sách "$name" (${formatAiMoney(amount)}).',
        'Created budget "$name" (${formatAiMoney(amount)}).',
      ),
      undo: created.isEmpty
          ? null
          : () async {
              for (final b in created) {
                await db.deleteBudget(null, b);
              }
              WidgetSyncCoordinator.scheduleRefresh();
              AiCopilotRuntime.instance.notifyDataChanged();
            },
    );
  }

  Future<AiFixExecutionResult> _createOrUpdateGoal(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final existingPk = (p.payload['objectivePk'] ?? '').toString().trim();
    final allGoals = await db.getAllObjectives(
      objectiveType: ObjectiveType.goal,
      isArchived: false,
    );
    Objective? existing;
    if (existingPk.isNotEmpty) {
      for (final g in allGoals) {
        if (g.objectivePk == existingPk) {
          existing = g;
          break;
        }
      }
    }
    final name = (p.payload['name'] ?? existing?.name ?? '').toString().trim();
    final amount =
        (p.payload['amount'] as num?)?.toDouble() ?? existing?.amount ?? 0;
    if (name.isEmpty || amount <= 0) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t(
          'Tên và số tiền mục tiêu phải hợp lệ.',
          'Goal name and positive amount are required.',
        ),
      );
    }

    final now = DateTime.now();
    final parsedEnd = DateTime.tryParse((p.payload['endDate'] ?? '').toString());
    if (existing != null) {
      final prev = existing;
      final updated = prev.copyWith(
        name: name,
        amount: amount,
        endDate: Value(parsedEnd ?? prev.endDate),
        dateTimeModified: Value(now),
      );
      await db.createOrUpdateObjective(updated);
      return AiFixExecutionResult(
        ok: true,
        message: l.t(
          'Đã cập nhật mục tiêu "$name" (${formatAiMoney(amount)}).',
          'Updated goal "$name" (${formatAiMoney(amount)}).',
        ),
        undo: () async {
          await db.createOrUpdateObjective(prev);
          WidgetSyncCoordinator.scheduleRefresh();
          AiCopilotRuntime.instance.notifyDataChanged();
        },
      );
    }

    final wPk = await _resolveWalletPk(
          walletPk: p.payload['walletPk']?.toString(),
          walletName: p.payload['walletName']?.toString(),
        ) ??
        '0';
    final beforePks = allGoals.map((g) => g.objectivePk).toSet();
    final goal = Objective(
      objectivePk: 'ai_goal_${_uuid.v4().substring(0, 8)}',
      type: ObjectiveType.goal,
      name: name,
      amount: amount,
      order: allGoals.length,
      dateCreated: now,
      endDate: parsedEnd,
      dateTimeModified: now,
      income: true,
      pinned: true,
      archived: false,
      walletFk: wPk,
    );
    await db.createOrUpdateObjective(goal, insert: true);
    final afterGoals = await db.getAllObjectives(
      objectiveType: ObjectiveType.goal,
      isArchived: false,
    );
    final created = afterGoals
        .where((g) => !beforePks.contains(g.objectivePk))
        .toList();
    return AiFixExecutionResult(
      ok: true,
      message: l.t(
        'Đã tạo mục tiêu "$name" (${formatAiMoney(amount)}).',
        'Created goal "$name" (${formatAiMoney(amount)}).',
      ),
      undo: created.isEmpty
          ? null
          : () async {
              for (final g in created) {
                await db.deleteObjective(null, g);
              }
              WidgetSyncCoordinator.scheduleRefresh();
              AiCopilotRuntime.instance.notifyDataChanged();
            },
    );
  }

  Future<AiFixExecutionResult> _createOrUpdateAgent(AiFixProposal p) async {
    final l = AiCopilotL10n.current;
    final repo = AiCopilotStorageRepository(db);
    final existingId = (p.payload['agentId'] ?? '').toString().trim();
    final prev = existingId.isNotEmpty ? await repo.getAgent(existingId) : null;
    final name = (p.payload['name'] ?? prev?.name ?? '').toString().trim();
    if (name.isEmpty) {
      return AiFixExecutionResult(
        ok: false,
        message: l.t('Thiếu tên trợ lý.', 'Missing assistant name.'),
      );
    }
    final rawMods = p.payload['allowedModules'];
    final mods = rawMods is List
        ? rawMods.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : (prev?.allowedModules ?? const ['summary', 'transactions', 'budgets']);
    final saved = await repo.saveAgent(
      AiAgentConfig(
        agentId: prev?.agentId ?? '',
        name: name,
        description: (p.payload['description'] ?? prev?.description ?? '').toString(),
        iconKey: (p.payload['iconKey'] ?? prev?.iconKey ?? 'assistant').toString(),
        colorHex: (p.payload['colorHex'] ?? prev?.colorHex ?? '').toString(),
        instructions: (p.payload['instructions'] ?? prev?.instructions ?? '').toString(),
        allowedModules: mods,
        tone: (p.payload['tone'] ?? prev?.tone ?? 'concise').toString(),
        tokenSaver: prev?.tokenSaver ?? true,
        isBuiltIn: prev?.isBuiltIn ?? false,
        pinned: prev?.pinned ?? false,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    return AiFixExecutionResult(
      ok: true,
      message: prev == null
          ? l.t('Đã tạo trợ lý "$name".', 'Created assistant "$name".')
          : l.t('Đã cập nhật trợ lý "$name".', 'Updated assistant "$name".'),
      undo: () async {
        if (prev == null) {
          await repo.deleteCustomAgent(saved.agentId);
        } else {
          await repo.saveAgent(prev);
        }
        AiCopilotRuntime.instance.notifyDataChanged();
      },
    );
  }
}

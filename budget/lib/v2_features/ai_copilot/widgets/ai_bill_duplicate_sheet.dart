import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_fix_preview_sheet.dart';
import 'package:flutter/material.dart';

enum BillDuplicateChoice { keepBoth, handled }

class AiBillDuplicateSheetResult {
  final BillDuplicateChoice choice;
  final AiFixExecutionResult? executionResult;

  const AiBillDuplicateSheetResult({
    required this.choice,
    this.executionResult,
  });
}

/// Asks the user how to resolve suspected duplicate bills (never auto-deletes).
class AiBillDuplicateSheet extends StatelessWidget {
  final FinanceDatabase db;
  final Map<String, dynamic> group;

  const AiBillDuplicateSheet({
    super.key,
    required this.db,
    required this.group,
  });

  static Future<AiBillDuplicateSheetResult?> show(
    BuildContext context, {
    required FinanceDatabase db,
    required Map<String, dynamic> group,
  }) {
    return showModalBottomSheet<AiBillDuplicateSheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => AiBillDuplicateSheet(db: db, group: group),
    );
  }

  Future<void> _handleProposal(
    BuildContext context,
    AiFixProposal proposal,
  ) async {
    final confirmed = await AiFixPreviewSheet.show(
      context,
      db: db,
      proposal: proposal,
    );
    if (!confirmed || !context.mounted) return;
    final res = await AiFixProposalExecutor(db).execute(proposal);
    if (!context.mounted) return;
    Navigator.of(context).pop(
      AiBillDuplicateSheetResult(
        choice: BillDuplicateChoice.handled,
        executionResult: res,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
          final rawItems = group['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList(growable: false)
        : const <Map<String, dynamic>>[];
    final groupName = (group['name'] ?? l.t('Hóa đơn', 'Bill')).toString();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.t(
                'Trùng lặp hóa đơn "$groupName"',
                'Duplicate bill "$groupName"',
              ),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l.t(
                'Chọn cách xử lý. Không tự xóa mục nào.',
                'Choose how to handle this. Nothing is deleted automatically.',
              ),
              style: TextStyle(fontSize: 12.5, color: p.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final item in items) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border, width: 0.75),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (item['name'] ?? l.t('Hóa đơn', 'Bill')).toString(),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          formatAiCompactMoney(
                            (item['amount'] as num?)?.toDouble() ?? 0,
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.expense,
                            fontFeatures: kAiTabularNums,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${(item['walletName'] ?? '').toString()} · ${(item['displayDate'] ?? item['date'] ?? '').toString()} · ${item['overdue'] == true ? l.t('Quá hạn', 'Overdue') : l.t('Sắp tới', 'Upcoming')}',
                      style: TextStyle(
                        fontSize: 12,
                        color: item['overdue'] == true
                            ? p.expense
                            : p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _handleProposal(
                              context,
                              AiFixProposal(
                                proposalId: 'bill_paid_${item['txId']}',
                                actionType: AiFixActionType.markBillPaid,
                                title: l.t('Đánh dấu đã trả', 'Mark as paid'),
                                description:
                                    '${item['name']} · ${item['displayDate'] ?? item['date']}',
                                primaryTxPk: (item['txId'] ?? '').toString(),
                              ),
                            ),
                            child: Text(l.t('Đã trả', 'Paid')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.expense,
                            ),
                            onPressed: () => _handleProposal(
                              context,
                              AiFixProposal(
                                proposalId: 'bill_del_${item['txId']}',
                                actionType: AiFixActionType.deleteDuplicate,
                                title: l.t('Xóa bản trùng', 'Delete duplicate'),
                                description:
                                    '${item['name']} · ${item['displayDate'] ?? item['date']}',
                                primaryTxPk: (item['txId'] ?? '').toString(),
                              ),
                            ),
                            child: Text(l.t('Xóa bản này', 'Delete this')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(
                const AiBillDuplicateSheetResult(
                  choice: BillDuplicateChoice.keepBoth,
                ),
              ),
              child: Text(l.t('Giữ cả hai', 'Keep both')),
            ),
          ],
        ),
      ),
    );
        },
      ),
    );
  }
}

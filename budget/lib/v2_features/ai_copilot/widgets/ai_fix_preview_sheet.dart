import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';

/// Bottom sheet displaying a clear Old → New preview before confirming any
/// transaction mutation proposed by the assistant.
class AiFixPreviewSheet extends StatelessWidget {
  final AiFixPreviewData preview;
  final bool isDestructive;

  const AiFixPreviewSheet({
    super.key,
    required this.preview,
    this.isDestructive = false,
  });

  static Future<bool> show(
    BuildContext context, {
    required FinanceDatabase db,
    required AiFixProposal proposal,
  }) async {
    final l = AiCopilotL10n.of(context);
    AiFixPreviewData preview;
    try {
      preview = await AiFixProposalExecutor(db).buildPreview(proposal);
    } catch (_) {
      preview = AiFixPreviewData(
        title: proposal.title,
        subtitle: proposal.description,
        beforeLabel: l.t('Cũ', 'Before'),
        beforeValue: l.t('Trạng thái hiện tại', 'Current state'),
        afterLabel: l.t('Mới', 'After'),
        afterValue: proposal.title,
      );
    }
    if (!context.mounted) return false;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => AiFixPreviewSheet(
        preview: preview,
        isDestructive: proposal.actionType == AiFixActionType.deleteDuplicate,
      ),
    );
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              preview.title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            if (preview.subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                preview.subtitle,
                style: TextStyle(fontSize: 13, color: p.textSecondary),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border, width: 0.75),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preview.beforeLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    preview.beforeValue,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                      decoration: TextDecoration.lineThrough,
                      fontFeatures: kAiTabularNums,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.arrow_downward_rounded,
                        size: 16,
                        color: isDestructive ? p.expense : p.income,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        preview.afterLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDestructive ? p.expense : p.income,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    preview.afterValue,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: isDestructive ? p.expense : p.income,
                      fontFeatures: kAiTabularNums,
                    ),
                  ),
                ],
              ),
            ),
            if (preview.warningNote != null &&
                preview.warningNote!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                preview.warningNote!,
                style: TextStyle(fontSize: 12.5, color: p.warning),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l.t('Hủy', 'Cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: isDestructive
                        ? FilledButton.styleFrom(
                            backgroundColor: p.expense,
                            foregroundColor: Colors.white,
                          )
                        : null,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l.t('Xác nhận', 'Confirm')),
                  ),
                ),
              ],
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

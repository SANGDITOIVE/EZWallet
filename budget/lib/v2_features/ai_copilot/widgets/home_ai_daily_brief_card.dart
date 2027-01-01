import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Compact editorial card shown on HomePage when the official `ai-copilot`
/// ("Trợ lý") plugin is enabled. Collapses to `SizedBox.shrink()` otherwise.
class HomeAiDailyBriefCard extends StatefulWidget {
  const HomeAiDailyBriefCard({super.key});

  @override
  State<HomeAiDailyBriefCard> createState() => _HomeAiDailyBriefCardState();
}

class _HomeAiDailyBriefCardState extends State<HomeAiDailyBriefCard> {
  DailyBriefSnapshot? _brief;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _brief = DailyBriefService.loadCachedBrief();
    AiCopilotRuntime.instance.dataRevision.addListener(_onDataChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshNumeric());
  }

  @override
  void dispose() {
    AiCopilotRuntime.instance.dataRevision.removeListener(_onDataChanged);
    super.dispose();
  }

  void _onDataChanged() {
    _refreshNumeric();
  }

  Future<void> _refreshNumeric() async {
    if (!mounted || !AiCopilotRuntime.instance.isTabVisible) return;
    setState(() => _loading = true);
    try {
      AllWallets allWallets;
      try {
        allWallets = Provider.of<AllWallets>(context, listen: false);
      } catch (_) {
        final ws = await database.getAllWallets();
        allWallets = AllWallets(
          list: ws,
          indexedByPk: {for (final w in ws) w.walletPk: w},
        );
      }
      final next = await DailyBriefService.refreshNumericOnly(
        database,
        allWallets,
        scheduleWidget: false,
      );
      if (mounted && next != null) {
        setState(() => _brief = next);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openHub(BuildContext context, {int initialTab = 0}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiCopilotHubPage(
          showBackButton: true,
          initialTab: initialTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: ValueListenableBuilder<AiCopilotRuntimeState>(
        valueListenable: AiCopilotRuntime.instance.state,
        builder: (context, runtime, _) {
          if (!runtime.isTabVisible) return const SizedBox.shrink();
          final p = AiCopilotPalette.of(context);
          final brief = _brief;
          final statusColor = switch (brief?.statusLevel) {
            'over' => p.expense,
            'warn' => p.warning,
            'ok' => p.income,
            _ => p.textSecondary,
          };
          final String? slotTag = brief == null
              ? null
              : (brief.usedAi
                  ? 'AI'
                  : (brief.slot == 'morning'
                      ? 'Sáng'
                      : brief.slot == 'evening'
                          ? 'Tối'
                          : null));

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            child: Material(
              color: p.surface,
              borderRadius: BorderRadius.circular(p.smallCardRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(p.smallCardRadius),
                onTap: () => _openHub(context, initialTab: 0),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(p.smallCardRadius),
                    border: Border.all(color: p.border, width: 0.75),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 17,
                            color: p.accent,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Hôm nay',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          if (slotTag != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.surfaceElevated,
                                borderRadius: BorderRadius.circular(999),
                                border:
                                    Border.all(color: p.border, width: 0.75),
                              ),
                              child: Text(
                                slotTag,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: _loading ? null : _refreshNumeric,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: _loading
                                  ? SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.6,
                                        color: p.textSecondary,
                                      ),
                                    )
                                  : Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                      color: p.textSecondary,
                                    ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (brief?.hasBudget == true) ...[
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: _KpiColumn(
                                label: 'Còn tiêu được hôm nay',
                                value: formatAiCompactMoney(
                                  brief!.todayRemaining,
                                ),
                                valueColor: brief.todayRemaining < 0
                                    ? p.expense
                                    : statusColor,
                                palette: p,
                                large: true,
                              ),
                            ),
                            Container(
                              width: 0.75,
                              height: 30,
                              color: p.border,
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: _KpiColumn(
                                  label: 'Còn lại tháng',
                                  value: formatAiCompactMoney(
                                    brief.budgetRemaining,
                                  ),
                                  valueColor: brief.budgetRemaining < 0
                                      ? p.expense
                                      : p.income,
                                  palette: p,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Text(
                          'Đặt chi tối đa mỗi tháng để xem mức tiêu hôm nay.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          AiCopilotPillChip(
                            label: 'Trò chuyện',
                            icon: Icons.chat_bubble_outline_rounded,
                            onTap: () => _openHub(context, initialTab: 1),
                          ),
                          AiCopilotPillChip(
                            label: 'Soát sổ',
                            icon: Icons.search_rounded,
                            onTap: () => _openHub(context, initialTab: 2),
                          ),
                          AiCopilotPillChip(
                            label: 'Có nên mua?',
                            icon: Icons.shopping_bag_outlined,
                            onTap: () =>
                                AiPurchaseSimulatorSheet.show(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _KpiColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final AiCopilotPalette palette;
  final bool large;

  const _KpiColumn({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.palette,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: palette.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: large ? 17 : 13.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
            fontFeatures: kAiTabularNums,
          ),
        ),
      ],
    );
  }
}

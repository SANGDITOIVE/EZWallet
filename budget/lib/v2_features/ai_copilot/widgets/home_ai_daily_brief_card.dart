import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Redesigned editorial card shown on HomePage when the official `ai-copilot`
/// ("Trợ lý") plugin is enabled. Uses subtle 3D glass backgrounds, the new
/// frosted glass mark (no 3-star sparkle), customizable device-local info
/// slots (not synced to Drive), and 3 fixed shortcuts in one horizontal bar.
class HomeAiDailyBriefCard extends StatefulWidget {
  const HomeAiDailyBriefCard({super.key});

  @override
  State<HomeAiDailyBriefCard> createState() => _HomeAiDailyBriefCardState();
}

class _HomeAiDailyBriefCardState extends State<HomeAiDailyBriefCard> {
  DailyBriefSnapshot? _brief;
  int _overdueBillsCount = 0;
  int _upcomingBillsCount = 0;
  int _dataIssuesCount = 0;
  int _lastAuditedRevision = -1;
  bool _loading = false;
  late List<String> _selectedFields;

  static String _fieldLabel(AiCopilotL10n l, String key) {
    return switch (key) {
      'today_remaining' => l.t('Còn tiêu hôm nay', 'Left today'),
      'month_remaining' => l.t('Còn lại tháng', 'Left this month'),
      'today_spent' => l.t('Đã chi hôm nay', 'Spent today'),
      'upcoming_bills' => l.t('Hóa đơn sắp tới', 'Upcoming bills'),
      'data_issues' => l.t('Mục dữ liệu cần xem', 'Data items to check'),
      'short_tip' => l.t('Gợi ý ngắn', 'Short tip'),
      _ => key,
    };
  }

  @override
  void initState() {
    super.initState();
    _selectedFields = AiCopilotSyncPolicy.homeWidgetFields;
    _brief = DailyBriefService.loadCachedBrief();
    AiCopilotRuntime.instance.dataRevision.addListener(_onDataChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshData());
  }

  @override
  void dispose() {
    AiCopilotRuntime.instance.dataRevision.removeListener(_onDataChanged);
    super.dispose();
  }

  void _onDataChanged() {
    _refreshData();
  }

  Future<void> _refreshData({bool forceAudit = false}) async {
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

      int overdueCount = _overdueBillsCount;
      int upcomingCount = _upcomingBillsCount;
      int issueCount = _dataIssuesCount;
      final needBills = _selectedFields.contains('upcoming_bills');
      final needIssues = _selectedFields.contains('data_issues');
      final rev = AiCopilotRuntime.instance.dataRevision.value;

      if (needBills) {
        final profile = await AiCopilotStorageRepository(database).getProfile();
        final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
          database,
          allWallets,
          profile: profile,
        );
        overdueCount = facts.overdueBills.length;
        upcomingCount = facts.upcomingBills7Days.length;
      }
      if (needIssues && (forceAudit || _lastAuditedRevision != rev)) {
        final audit = await AiTransactionAuditorEngine.auditTransactions(
          database,
          allWallets,
          lookbackDays: 30,
        );
        issueCount = audit.findings.length;
        _lastAuditedRevision = rev;
      }

      if (mounted) {
        setState(() {
          if (next != null) _brief = next;
          _overdueBillsCount = overdueCount;
          _upcomingBillsCount = upcomingCount;
          _dataIssuesCount = issueCount;
        });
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

  Future<void> _openCustomizeSheet() async {
    final current = List<String>.from(_selectedFields);
    final updated = await showModalBottomSheet<List<String>>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        return AiCopilotThemeScope(
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              final p = AiCopilotPalette.of(ctx);
              final l = AiCopilotL10n.of(ctx);
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.t('Tùy chỉnh thẻ Trợ lý', 'Customize card'),
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '${current.length}/4',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                            fontFeatures: kAiTabularNums,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final key in kAiCopilotAllHomeWidgetFields)
                          AiCopilotPillChip(
                            label: _fieldLabel(l, key),
                            selected: current.contains(key),
                            onTap: () {
                              setSheetState(() {
                                if (current.contains(key)) {
                                  if (current.length > 1) current.remove(key);
                                } else if (current.length < 4) {
                                  current.add(key);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(current),
                      child: Text(l.t('Áp dụng', 'Apply')),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
    if (updated == null || !mounted) return;
    await AiCopilotSyncPolicy.setHomeWidgetFields(updated);
    if (!mounted) return;
    setState(() => _selectedFields = List<String>.from(updated));
    await _refreshData(forceAudit: updated.contains('data_issues'));
  }

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: ValueListenableBuilder<AiCopilotRuntimeState>(
        valueListenable: AiCopilotRuntime.instance.state,
        builder: (context, runtime, _) {
          if (!runtime.isTabVisible) return const SizedBox.shrink();
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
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
                      ? l.t('Sáng', 'Morning')
                      : brief.slot == 'evening'
                          ? l.t('Tối', 'Evening')
                          : null));

          final bgAsset = p.isDark
              ? 'assets/plugins/ai_copilot/home_widget_bg_dark.webp'
              : 'assets/plugins/ai_copilot/home_widget_bg_light.webp';

          final showTodayRem = _selectedFields.contains('today_remaining');
          final showMonthRem = _selectedFields.contains('month_remaining');
          final showTodaySpent = _selectedFields.contains('today_spent');
          final showBills = _selectedFields.contains('upcoming_bills');
          final showIssues = _selectedFields.contains('data_issues');
          final showTip = _selectedFields.contains('short_tip');

          final kpiWidgets = <Widget>[];
          if (brief?.hasBudget == true) {
            if (showTodayRem) {
              kpiWidgets.add(
                _KpiColumn(
                  label: l.t('Còn tiêu hôm nay', 'Left today'),
                  value: formatAiCompactMoney(brief!.todayRemaining),
                  valueColor:
                      brief.todayRemaining < 0 ? p.expense : statusColor,
                  palette: p,
                  large: kpiWidgets.isEmpty,
                ),
              );
            }
            if (showMonthRem) {
              kpiWidgets.add(
                _KpiColumn(
                  label: l.t('Còn lại tháng', 'Left this month'),
                  value: formatAiCompactMoney(brief!.budgetRemaining),
                  valueColor: brief.budgetRemaining < 0 ? p.expense : p.income,
                  palette: p,
                  large: kpiWidgets.isEmpty,
                ),
              );
            }
            if (showTodaySpent) {
              kpiWidgets.add(
                _KpiColumn(
                  label: l.t('Đã chi hôm nay', 'Spent today'),
                  value: formatAiCompactMoney(brief!.todaySpent),
                  valueColor: p.expense,
                  palette: p,
                  large: kpiWidgets.isEmpty,
                ),
              );
            }
          } else if (showTodaySpent && brief != null) {
            kpiWidgets.add(
              _KpiColumn(
                label: l.t('Đã chi hôm nay', 'Spent today'),
                value: formatAiCompactMoney(brief.todaySpent),
                valueColor: p.expense,
                palette: p,
                large: true,
              ),
            );
          }

          final hasBudgetPrompt =
              brief?.hasBudget != true && (showTodayRem || showMonthRem);

          final infoChips = <Widget>[];
          if (showBills) {
            final label = _overdueBillsCount > 0
                ? l.t(
                    'Hóa đơn: $_overdueBillsCount quá hạn',
                    'Bills: $_overdueBillsCount overdue',
                  )
                : l.t(
                    'Hóa đơn sắp tới: $_upcomingBillsCount',
                    'Upcoming bills: $_upcomingBillsCount',
                  );
            final dotColor = _overdueBillsCount > 0 ? p.expense : p.info;
            infoChips.add(
              _InlineStatusTag(
                label: label,
                dotColor: dotColor,
                palette: p,
              ),
            );
          }
          if (showIssues) {
            infoChips.add(
              _InlineStatusTag(
                label: l.t('Dữ liệu: $_dataIssuesCount', 'Data: $_dataIssuesCount'),
                dotColor: _dataIssuesCount > 0 ? p.warning : p.income,
                palette: p,
              ),
            );
          }

          final tipText = (brief?.advice ?? '').trim();

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(p.cardRadius),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(p.cardRadius),
                  border: Border.all(color: p.border, width: 0.75),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        bgAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    Positioned.fill(
                      child: ColoredBox(
                        color: p.surface.withOpacity(p.isDark ? 0.56 : 0.62),
                      ),
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _openHub(context, initialTab: 0),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AiCopilotIllustration(
                                    assetKey: 'assistant_mark',
                                    fallbackIcon: Icons.blur_circular_rounded,
                                    accentColor: p.accent,
                                    tileBg: p.surfaceElevated,
                                    size: 26,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l.t('Trợ lý', 'Assistant'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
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
                                        color: p.surfaceElevated
                                            .withOpacity(0.85),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: p.border,
                                          width: 0.75,
                                        ),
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
                                    const SizedBox(width: 2),
                                  ],
                                  InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: _openCustomizeSheet,
                                    child: Tooltip(
                                      message: l.t('Tùy chỉnh thẻ', 'Customize card'),
                                      child: Padding(
                                        padding: const EdgeInsets.all(5),
                                        child: Icon(
                                          Icons.tune_rounded,
                                          size: 16,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: _loading
                                        ? null
                                        : () => _refreshData(forceAudit: true),
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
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
                              if (kpiWidgets.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    for (var i = 0;
                                        i < kpiWidgets.length;
                                        i++) ...[
                                      if (i > 0)
                                        Container(
                                          width: 0.75,
                                          height: 30,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          color: p.border,
                                        ),
                                      Expanded(
                                        flex: i == 0 && kpiWidgets.length > 1
                                            ? 2
                                            : 1,
                                        child: kpiWidgets[i],
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                              if (hasBudgetPrompt) ...[
                                const SizedBox(height: 8),
                                Text(
                                  l.t(
                                    'Đặt chi tối đa mỗi tháng để xem mức tiêu hôm nay.',
                                    'Set a monthly limit to see today\'s safe spend.',
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                              if (infoChips.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: infoChips,
                                ),
                              ],
                              if (showTip && tipText.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  tipText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Container(
                                height: 40,
                                decoration: BoxDecoration(
                                  color: p.surface.withOpacity(
                                    p.isDark ? 0.80 : 0.90,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: p.border,
                                    width: 0.75,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _ShortcutSegment(
                                        icon: Icons.chat_bubble_outline_rounded,
                                        label: l.t('Trò chuyện', 'Chat'),
                                        palette: p,
                                        onTap: () =>
                                            _openHub(context, initialTab: 1),
                                      ),
                                    ),
                                    Container(
                                      width: 0.75,
                                      height: 18,
                                      color: p.border,
                                    ),
                                    Expanded(
                                      child: _ShortcutSegment(
                                        icon: Icons.fact_check_outlined,
                                        label: l.t('Dữ liệu', 'Data'),
                                        palette: p,
                                        onTap: () =>
                                            _openHub(context, initialTab: 2),
                                      ),
                                    ),
                                    Container(
                                      width: 0.75,
                                      height: 18,
                                      color: p.border,
                                    ),
                                    Expanded(
                                      child: _ShortcutSegment(
                                        icon: Icons.shopping_bag_outlined,
                                        label: l.t('Có nên mua?', 'Should I buy?'),
                                        palette: p,
                                        onTap: () =>
                                            AiPurchaseSimulatorSheet.show(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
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
          style: TextStyle(fontSize: 11, color: palette.textSecondary),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: large ? 19 : 14,
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: kAiTabularNums,
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineStatusTag extends StatelessWidget {
  final String label;
  final Color dotColor;
  final AiCopilotPalette palette;

  const _InlineStatusTag({
    required this.label,
    required this.dotColor,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: palette.surfaceElevated.withOpacity(palette.isDark ? 0.85 : 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
              fontFeatures: kAiTabularNums,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutSegment extends StatelessWidget {
  final IconData icon;
  final String label;
  final AiCopilotPalette palette;
  final VoidCallback onTap;

  const _ShortcutSegment({
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: palette.textPrimary),
            const SizedBox(width: 5),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';

/// Standalone page opened from the "Phân tích chi tiêu" assistant card on Tab 0.
class AiSpendingAnalysisPage extends StatelessWidget {
  const AiSpendingAnalysisPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
          return Scaffold(
            backgroundColor: p.bg,
            appBar: AppBar(
              backgroundColor: p.bg,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              title: Text(
                l.t('Phân tích chi tiêu', 'Spending insights'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
            ),
            body: const AiSelectiveSummaryView(),
          );
        },
      ),
    );
  }
}

class AiSelectiveSummaryView extends StatefulWidget {
  const AiSelectiveSummaryView({super.key});

  @override
  State<AiSelectiveSummaryView> createState() => _AiSelectiveSummaryViewState();
}

class _AiSelectiveSummaryViewState extends State<AiSelectiveSummaryView> {
  String _preset = 'this_month';
  bool? _isIncomeFilter;
  bool _loading = false;
  bool _aiBusy = false;
  SelectiveSummaryFacts? _facts;
  AiNarrativeResponse? _aiSummary;

  @override
  void initState() {
    super.initState();
    _loadFacts();
  }

  (DateTime start, DateTime end, String label) _resolveRange() {
    final l = AiCopilotL10n.current;
    final now = DateTime.now();
    return switch (_preset) {
      'last_month' => (
          DateTime(now.year, now.month - 1, 1),
          DateTime(now.year, now.month, 0),
          l.t('Tháng trước', 'Last month'),
        ),
      'quarter' => (
          DateTime(now.year, now.month - 2, 1),
          now,
          l.t('3 tháng gần nhất', 'Last 3 months'),
        ),
      'year' => (
          DateTime(now.year, 1, 1),
          now,
          l.t('Năm ${now.year}', 'Year ${now.year}'),
        ),
      _ => (
          DateTime(now.year, now.month, 1),
          now,
          l.t('Tháng này', 'This month'),
        ),
    };
  }

  Future<void> _loadFacts() async {
    setState(() {
      _loading = true;
      _aiSummary = null;
    });
    try {
      final wallets = await database.getAllWallets();
      final aw = AllWallets(
        list: wallets,
        indexedByPk: {for (final w in wallets) w.walletPk: w},
      );
      final (s, e, label) = _resolveRange();
      final facts = await AiLedgerFactEngine.buildSelectiveSummaryFacts(
        database,
        aw,
        start: s,
        end: e,
        periodLabel: label,
        isIncome: _isIncomeFilter,
      );
      if (mounted) setState(() => _facts = facts);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _analyzeAi() async {
    final f = _facts;
    if (f == null) return;
    setState(() => _aiBusy = true);
    try {
      final repo = AiCopilotStorageRepository(database);
      final profile = await repo.getProfile();
      final agent = await repo.getAgent('summary_optimizer');
      final res = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).generateSelectiveSummary(
        facts: f,
        profile: profile,
        agent: agent,
      );
      if (mounted) setState(() => _aiSummary = res);
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _saveReport() async {
    final f = _facts;
    final ai = _aiSummary;
    if (f == null) return;
    final l = AiCopilotL10n.of(context);
    await AiCopilotStorageRepository(database).saveReport(
      AiSavedReport(
        reportId: '',
        type: 'summary',
        title: l.t('Phân tích ${f.periodLabel}', 'Insights ${f.periodLabel}'),
        periodLabel: f.periodLabel,
        headline: ai?.headline ??
            l.t('Phân tích ${f.periodLabel}', 'Insights ${f.periodLabel}'),
        summary: ai?.summary ??
            l.t(
              'Thu ${formatAiMoney(f.income)} · Chi ${formatAiMoney(f.expense)}',
              'Income ${formatAiMoney(f.income)} · Expense ${formatAiMoney(f.expense)}',
            ),
        bullets: ai?.bullets ?? const [],
        actionTip: ai?.actionTip ?? '',
        kpiFacts: {
          'income': f.income,
          'expense': f.expense,
          'net': f.netCashflow,
        },
        citations: ai?.citations ?? const [],
        pinned: true,
        usedAi: ai?.usedAi ?? false,
        tokensUsed: ai?.tokensUsed ?? 0,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l.t(
            'Đã lưu báo cáo vào mục Hôm nay.',
            'Report saved to Today.',
          ),
        ),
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
          final f = _facts;
          final isEmpty = f != null &&
              f.income == 0 &&
              f.expense == 0 &&
              f.categoryBreakdown.isEmpty;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final item in [
                      ('this_month', l.t('Tháng này', 'This month')),
                      ('last_month', l.t('Tháng trước', 'Last month')),
                      ('quarter', l.t('3 tháng', '3 months')),
                      ('year', l.t('Năm nay', 'This year')),
                    ]) ...[
                      AiCopilotPillChip(
                        label: item.$2,
                        selected: _preset == item.$1,
                        onTap: () {
                          setState(() => _preset = item.$1);
                          _loadFacts();
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    AiCopilotPillChip(
                      label: l.t('Cả thu & chi', 'Income & expense'),
                      selected: _isIncomeFilter == null,
                      onTap: () {
                        setState(() => _isIncomeFilter = null);
                        _loadFacts();
                      },
                    ),
                    const SizedBox(width: 6),
                    AiCopilotPillChip(
                      label: l.t('Chỉ chi', 'Expense only'),
                      selected: _isIncomeFilter == false,
                      onTap: () {
                        setState(() => _isIncomeFilter = false);
                        _loadFacts();
                      },
                    ),
                    const SizedBox(width: 6),
                    AiCopilotPillChip(
                      label: l.t('Chỉ thu', 'Income only'),
                      selected: _isIncomeFilter == true,
                      onTap: () {
                        setState(() => _isIncomeFilter = true);
                        _loadFacts();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_loading || f == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (isEmpty)
                Container(
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(p.cardRadius),
                    border: Border.all(color: p.border, width: 0.75),
                  ),
                  child: AiCopilotEmptyState(
                    assetKey: 'empty_wallet',
                    fallbackIcon: Icons.pie_chart_outline_rounded,
                    message: l.t(
                      'Chưa có giao dịch nào trong khoảng thời gian này.',
                      'No transactions in this period.',
                    ),
                    buttonLabel: l.t('Xem năm nay', 'View this year'),
                    accentColor: p.info,
                    useFilledButton: false,
                    onPressed: () {
                      setState(() => _preset = 'year');
                      _loadFacts();
                    },
                  ),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(p.smallCardRadius),
                    border: Border.all(color: p.border, width: 0.75),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _Metric(
                              label: l.t('Tổng thu', 'Total income'),
                              value: formatAiCompactMoney(
                                f.income,
                                symbol: f.currencySymbol,
                              ),
                              color: p.income,
                              palette: p,
                            ),
                          ),
                          Expanded(
                            child: _Metric(
                              label: l.t('Tổng chi', 'Total expense'),
                              value: formatAiCompactMoney(
                                f.expense,
                                symbol: f.currencySymbol,
                              ),
                              color: p.expense,
                              palette: p,
                            ),
                          ),
                          Expanded(
                            child: _Metric(
                              label: l.t('Chênh lệch', 'Net'),
                              value: formatAiCompactMoney(
                                f.netCashflow,
                                symbol: f.currencySymbol,
                              ),
                              color: f.netCashflow >= 0 ? p.income : p.expense,
                              palette: p,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(height: 1, thickness: 0.75, color: p.border),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${l.t('Tiết kiệm', 'Savings')}: ${f.savingsRatePct.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textSecondary,
                              fontFeatures: kAiTabularNums,
                            ),
                          ),
                          Text(
                            '${l.t('TB chi/ngày', 'Avg/day')}: ${formatAiCompactMoney(f.dailyAverageExpense, symbol: f.currencySymbol)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textSecondary,
                              fontFeatures: kAiTabularNums,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _aiBusy ? null : _analyzeAi,
                        icon: const Icon(Icons.blur_circular_rounded, size: 16),
                        label: Text(
                          _aiBusy
                              ? l.t('Đang phân tích...', 'Analyzing...')
                              : l.t('Phân tích chi tiêu', 'Analyze spending'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: l.t('Lưu báo cáo', 'Save report'),
                      onPressed: _saveReport,
                      icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                    ),
                  ],
                ),
                if (_aiSummary != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(p.smallCardRadius),
                      border: Border.all(color: p.border, width: 0.75),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _aiSummary!.headline,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _aiSummary!.summary,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                        for (final b in _aiSummary!.bullets)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '• $b',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                        if (_aiSummary!.actionTip.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            _aiSummary!.actionTip,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _aiSummary!.usedAi ? p.accent : p.warning,
                            ),
                          ),
                        ],
                        if (!_aiSummary!.usedAi &&
                            _aiSummary!.fallbackReason != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () {
                              if (_aiSummary!.fallbackReason == 'offline') {
                                _analyzeAi();
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const AiAssistantHubPage(),
                                  ),
                                );
                              }
                            },
                            icon: Icon(
                              _aiSummary!.fallbackReason == 'offline'
                                  ? Icons.refresh_rounded
                                  : Icons.key_outlined,
                              size: 15,
                            ),
                            label: Text(
                              _aiSummary!.fallbackReason == 'offline'
                                  ? l.t('Thử lại', 'Retry')
                                  : l.t('Mở Cài đặt AI', 'Open AI Settings'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  l.t('Nhóm chi nổi bật', 'Top categories'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                for (final c in f.categoryBreakdown)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: p.border, width: 0.75),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${c['name']}',
                            style: TextStyle(fontSize: 13, color: p.textPrimary),
                          ),
                        ),
                        if (c['deltaPct'] != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Text(
                              '${(c['deltaPct'] as num) >= 0 ? '+' : ''}${c['deltaPct']}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: (c['deltaPct'] as num) > 0
                                    ? p.expense
                                    : p.income,
                                fontFeatures: kAiTabularNums,
                              ),
                            ),
                          ),
                        Text(
                          '${formatAiCompactMoney((c['amount'] as num).toDouble(), symbol: f.currencySymbol)} (${c['pct']}%)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                            fontFeatures: kAiTabularNums,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final AiCopilotPalette palette;

  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: palette.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: kAiTabularNums,
          ),
        ),
      ],
    );
  }
}

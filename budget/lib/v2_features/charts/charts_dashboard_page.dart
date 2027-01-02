import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../v2_core/theme/notion_tokens.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../ai_copilot/pages/ai_copilot_hub_page.dart';
import '../ai_copilot/services/ai_copilot_runtime.dart';
import '../cashflow/cashflow_calendar_page.dart';
import 'budget_bullet_card.dart';
import 'cashflow_chart_card.dart';
import 'category_donut_card.dart';
import 'charts_providers.dart';
import 'net_worth_trend_card.dart';
import 'spending_heatmap_card.dart';
import 'v2_accounting_engine.dart';

class ChartsDashboardPage extends ConsumerWidget {
  final bool showHeaderTitle;
  final bool embeddedInCashew;

  const ChartsDashboardPage({
    super.key,
    this.showHeaderTitle = true,
    this.embeddedInCashew = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(v2ChartsFilterProvider);
    final data = ref.watch(v2ChartsDataProvider);
    final c = context.v2Colors;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (showHeaderTitle) ...[
              const HomeWidgetTitleIcon(
                icon: EzLucide.barChart3,
                boxSize: 32,
                iconSize: 17,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showHeaderTitle)
                    Text(
                      'v2.charts.dashboard_title'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  Text(
                    _periodLabel(context, filter),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: showHeaderTitle
                        ? Theme.of(context).textTheme.labelSmall
                        : Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'v2.charts.prev_period'.tr(),
              onPressed: () => _shiftPeriod(ref, filter, -1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            ValueListenableBuilder<AiCopilotRuntimeState>(
              valueListenable: AiCopilotRuntime.instance.state,
              builder: (context, copilot, _) {
                if (!copilot.isTabVisible) return const SizedBox.shrink();
                return IconButton(
                  tooltip: 'Tối ưu AI',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AiCopilotHubPage(
                        showBackButton: true,
                        initialTab: 3,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.auto_awesome_outlined, size: 20),
                );
              },
            ),
            IconButton(
              tooltip: isVietnameseLocale(context)
                  ? 'Lịch dòng tiền 30–90 ngày'
                  : 'Cash Flow Calendar (30–90d)',
              onPressed: () {
                HapticService.instance.play(Haptic.tap);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CashFlowCalendarPage(),
                  ),
                );
              },
              icon: const Icon(Icons.calendar_month_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'v2.charts.next_period'.tr(),
              onPressed: () => _shiftPeriod(ref, filter, 1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ChartGranularity>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                  value: ChartGranularity.week,
                  label: Text('v2.charts.granularity_week'.tr())),
              ButtonSegment(
                  value: ChartGranularity.month,
                  label: Text('v2.charts.granularity_month'.tr())),
              ButtonSegment(
                  value: ChartGranularity.year,
                  label: Text('v2.charts.granularity_year'.tr())),
            ],
            selected: {filter.granularity},
            onSelectionChanged: (sel) {
              ref.read(v2ChartsFilterProvider.notifier).state =
                  filter.copyWith(granularity: sel.first);
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                value: data.availableWallets
                        .any((w) => w.walletId == filter.walletId)
                    ? filter.walletId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'v2.charts.wallet_filter'.tr(),
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('v2.charts.all_wallets'.tr(),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  for (final w in data.availableWallets)
                    DropdownMenuItem<String?>(
                      value: w.walletId,
                      child: Text(
                        w.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (val) {
                  ref.read(v2ChartsFilterProvider.notifier).state = val == null
                      ? filter.copyWith(clearWallet: true)
                      : filter.copyWith(walletId: val);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String?>(
                value: data.availableCategories.containsKey(filter.categoryId)
                    ? filter.categoryId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'v2.charts.category_filter'.tr(),
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('v2.charts.all_categories'.tr(),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  for (final entry in data.availableCategories.entries)
                    if (entry.key != 'refund')
                      DropdownMenuItem<String?>(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                ],
                onChanged: (val) {
                  ref.read(v2ChartsFilterProvider.notifier).state = val == null
                      ? filter.copyWith(clearCategory: true)
                      : filter.copyWith(categoryId: val);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: NotionMetrics.cardGap),
        V2GlassContainer(
          padding: const EdgeInsets.all(NotionMetrics.cardPadding),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final pills = [
                _KpiPill(
                  label: 'v2.charts.kpi_income'.tr(),
                  value: VndAmountMapper.formatVnd(data.grossIncomeMinor),
                  color: c.income,
                ),
                _KpiPill(
                  label: 'v2.charts.kpi_net_expense'.tr(),
                  value: VndAmountMapper.formatVnd(data.netExpenseMinor),
                  color: c.expense,
                ),
                _KpiPill(
                  label: 'v2.charts.kpi_refunds'.tr(),
                  value: VndAmountMapper.formatVnd(data.totalRefundMinor),
                  color: c.transfer,
                ),
                _KpiPill(
                  label: 'v2.charts.kpi_net_savings'.tr(),
                  value: VndAmountMapper.formatVnd(
                    data.netSavingsMinor.abs(),
                    showSign: true,
                    isIncome: data.netSavingsMinor >= 0,
                  ),
                  color: data.netSavingsMinor >= 0 ? c.income : c.expense,
                ),
              ];
              if (constraints.maxWidth >= 560) {
                return Row(
                  children: [
                    for (var i = 0; i < pills.length; i++) ...[
                      Expanded(child: pills[i]),
                      if (i < pills.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: pills[0]),
                      const SizedBox(width: 10),
                      Expanded(child: pills[1]),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: pills[2]),
                      const SizedBox(width: 10),
                      Expanded(child: pills[3]),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        if (data.walletBalances.isNotEmpty) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < data.walletBalances.length; i++) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius:
                          BorderRadius.circular(NotionMetrics.radiusPill),
                      border: Border.all(color: c.borderSubtle, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 14,
                          color: c.accent,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Text(
                            '${data.walletBalances[i].name}: ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        Text(
                          VndAmountMapper.formatVnd(
                              data.walletBalances[i].balanceMinor),
                          style: V2Theme.tabularAmountStyle(
                            context,
                            fontSize: 12,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < data.walletBalances.length - 1)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: NotionMetrics.cardGap),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CashflowChartCard(buckets: data.cashflow),
                  const SizedBox(height: NotionMetrics.cardGap),
                  CategoryDonutCard(
                    slices: data.categorySlices,
                    unattributedRefundMinor: data.unattributedRefundMinor,
                  ),
                  const SizedBox(height: NotionMetrics.cardGap),
                  BudgetBulletCard(budgets: data.budgets),
                  const SizedBox(height: NotionMetrics.cardGap),
                  SpendingHeatmapCard(days: data.heatmapDays),
                  const SizedBox(height: NotionMetrics.cardGap),
                  NetWorthTrendCard(points: data.netWorthSeries),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: CashflowChartCard(buckets: data.cashflow),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CategoryDonutCard(
                        slices: data.categorySlices,
                        unattributedRefundMinor: data.unattributedRefundMinor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: NetWorthTrendCard(points: data.netWorthSeries),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: BudgetBulletCard(budgets: data.budgets),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SpendingHeatmapCard(days: data.heatmapDays),
              ],
            );
          },
        ),
      ],
    );

    if (embeddedInCashew) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: content,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(NotionMetrics.screenPadding),
      child: content,
    );
  }

  void _shiftPeriod(WidgetRef ref, ChartsFilterState filter, int delta) {
    final d = filter.anchorDate;
    DateTime next;
    switch (filter.granularity) {
      case ChartGranularity.week:
        next = d.add(Duration(days: 7 * delta));
        break;
      case ChartGranularity.month:
        next = DateTime(d.year, d.month + delta, 15);
        break;
      case ChartGranularity.year:
        next = DateTime(d.year + delta, d.month, 15);
        break;
    }
    ref.read(v2ChartsFilterProvider.notifier).state =
        filter.copyWith(anchorDate: next);
  }

  String _periodLabel(BuildContext context, ChartsFilterState f) {
    final d = f.anchorDate;
    final locale = safeLocaleOf(context).toString();
    switch (f.granularity) {
      case ChartGranularity.week:
        return 'v2.charts.period_week'
            .tr(args: [DateFormat.yMd(locale).format(d)]);
      case ChartGranularity.month:
        final formatted = DateFormat.yMMMM(locale).format(d);
        if (formatted.isEmpty) return formatted;
        return formatted[0].toUpperCase() + formatted.substring(1);
      case ChartGranularity.year:
        return 'v2.charts.period_year'.tr(args: ['${d.year}']);
    }
  }
}

class _KpiPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: c.surfaceBase,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: V2Theme.tabularAmountStyle(
                context,
                fontSize: 14,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

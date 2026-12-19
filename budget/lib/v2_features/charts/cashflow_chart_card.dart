import 'dart:math' as math;

import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'category_drilldown_sheet.dart';
import 'v2_accounting_engine.dart';

class CashflowChartCard extends StatelessWidget {
  final List<CashflowBucket> buckets;
  final bool compact;

  const CashflowChartCard({
    super.key,
    required this.buckets,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final ProTokens? pro = context.maybePro;
    final Color incomeColor = pro?.income ?? c.income;
    final Color expenseColor = pro?.expense ?? c.expense;
    final hasAny =
        buckets.any((b) => b.incomeMinor > 0 || b.netExpenseMinor > 0);
    var maxVal = 100000.0;
    for (final b in buckets) {
      maxVal = math.max(maxVal, b.incomeMinor.toDouble());
      maxVal = math.max(maxVal, b.netExpenseMinor.toDouble());
    }
    final topY = maxVal * 1.18;

    return V2GlassContainer(
      padding: EdgeInsets.all(compact ? 14 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (pro != null) ...[
                    ShaderMask(
                      shaderCallback: (Rect bounds) => const RadialGradient(
                        center: Alignment.center,
                        radius: 0.54,
                        colors: <Color>[
                          Colors.white,
                          Colors.white,
                          Colors.transparent,
                        ],
                        stops: <double>[0.0, 0.72, 1.0],
                      ).createShader(bounds),
                      blendMode: BlendMode.dstIn,
                      child: ProAssets.image(
                        ProAssets.of(context).bentoCashflow,
                        width: 30,
                        height: 30,
                        cacheWidth: 160,
                      ),
                    ),
                    const SizedBox(width: 9),
                  ],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'v2.charts.cashflow_title'.tr(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'v2.charts.cashflow_subtitle'.tr(),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  _LegendDot(label: 'v2.common.income'.tr(), color: incomeColor),
                  _LegendDot(
                      label: 'v2.charts.net_expense_short'.tr(),
                      color: expenseColor),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: compact ? 155 : 210,
            child: !hasAny
                ? Center(
                    child: Text(
                      'v2.charts.cashflow_empty'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : RepaintBoundary(
                    child: BarChart(
                      BarChartData(
                        maxY: topY,
                        minY: 0,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: topY / 4,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: pro != null
                                ? pro.borderSubtle.withOpacity(0.55)
                                : c.borderSubtle,
                            strokeWidth: pro != null ? 0.75 : 1,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 44,
                              interval: topY / 4,
                              getTitlesWidget: (val, meta) {
                                if ((val - meta.max).abs() <
                                    meta.appliedInterval * 0.35) {
                                  return const SizedBox.shrink();
                                }
                                return Text(
                                  formatCompactVndAxis(val),
                                  style: Theme.of(context).textTheme.labelSmall,
                                );
                              },
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= buckets.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    buckets[idx].label,
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipColor: (_) =>
                                pro?.bgElevated2 ?? c.textPrimary,
                            getTooltipItem: (group, groupIdx, rod, rodIdx) {
                              final b = buckets[group.x.toInt()];
                              final savings = b.netSavingsMinor;
                              return BarTooltipItem(
                                'v2.charts.cashflow_tooltip'.tr(args: [
                                  b.label,
                                  VndAmountMapper.formatVnd(b.incomeMinor),
                                  VndAmountMapper.formatVnd(b.netExpenseMinor),
                                  VndAmountMapper.formatVnd(savings.abs(),
                                      showSign: true, isIncome: savings >= 0),
                                ]),
                                TextStyle(
                                  color: pro?.textPrimary ?? c.surfaceElevated,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                        ),
                        barGroups: [
                          for (var i = 0; i < buckets.length; i++)
                            BarChartGroupData(
                              x: i,
                              barsSpace: 4,
                              barRods: [
                                BarChartRodData(
                                  toY: buckets[i].incomeMinor.toDouble(),
                                  color: incomeColor,
                                  width: buckets.length > 8 ? 6 : 11,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                                BarChartRodData(
                                  toY: buckets[i].netExpenseMinor.toDouble(),
                                  color: expenseColor,
                                  width: buckets.length > 8 ? 6 : 11,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

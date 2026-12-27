import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'category_drilldown_sheet.dart';
import 'v2_accounting_engine.dart';

class BudgetBulletCard extends StatelessWidget {
  final List<BudgetBulletView> budgets;

  const BudgetBulletCard({super.key, required this.budgets});

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final ProTokens? pro = context.maybePro;
    return V2GlassContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const HomeWidgetTitleIcon(
                icon: EzLucide.target,
                boxSize: 30,
                iconSize: 16,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'v2.charts.budget_title'.tr(),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'v2.charts.budget_subtitle'.tr(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (budgets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'v2.charts.budget_empty'.tr(),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            )
          else
            for (final b in budgets) ...[
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => showCategoryDrilldownSheet(
                  context,
                  title: b.name,
                  totalMinor: b.spentMinor,
                  transactions: b.transactions,
                  subtitle: 'v2.charts.budget_drilldown_subtitle'.tr(args: [
                    VndAmountMapper.formatVnd(b.limitMinor),
                    '${b.remainingDays}',
                  ]),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              b.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${VndAmountMapper.formatVnd(b.spentMinor)} / ${VndAmountMapper.formatVnd(b.limitMinor)}',
                                style: V2Theme.tabularAmountStyle(
                                  context,
                                  fontSize: 13,
                                  color: b.progressRatio >= 1.0
                                      ? (pro?.expense ?? c.expense)
                                      : (b.progressRatio >= 0.8
                                          ? (pro?.warning ?? c.warning)
                                          : (pro?.income ?? c.income)),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final fillW =
                              (width * b.progressRatio.clamp(0.0, 1.0));
                          final paceX = (width * b.expectedPaceRatio)
                              .clamp(2.0, width - 3.0);
                          final barColor = b.progressRatio >= 1.0
                              ? (pro?.expense ?? c.expense)
                              : (b.progressRatio >= 0.8
                                  ? (pro?.warning ?? c.warning)
                                  : (pro?.income ?? c.income));
                          return RepaintBoundary(
                            child: SizedBox(
                              height: 14,
                              child: Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  Container(
                                    height: 10,
                                    width: width,
                                    decoration: BoxDecoration(
                                      color: pro?.bgElevated ?? c.surfaceBase,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color:
                                            pro?.borderSubtle ?? c.borderSubtle,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    height: 10,
                                    width: fillW,
                                    decoration: BoxDecoration(
                                      color: pro != null ? null : barColor,
                                      gradient: pro != null
                                          ? LinearGradient(
                                              colors: [
                                                barColor.withAlpha(210),
                                                barColor,
                                              ],
                                            )
                                          : null,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  Positioned(
                                    left: paceX,
                                    child: Container(
                                      width: 2,
                                      height: 14,
                                      color: pro?.textPrimary ?? c.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'v2.charts.budget_pace_summary'.tr(args: [
                          VndAmountMapper.formatVnd(b.remainingMinor),
                          '${b.remainingDays}',
                          VndAmountMapper.formatVnd(b.burnRatePerDayMinor),
                          VndAmountMapper.formatVnd(b.safeDailyAllowanceMinor),
                        ]),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (b != budgets.last) Divider(height: 8, color: c.borderSubtle),
            ],
        ],
      ),
    );
  }
}

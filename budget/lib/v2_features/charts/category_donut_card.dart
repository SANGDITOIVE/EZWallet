import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'category_drilldown_sheet.dart';
import 'v2_accounting_engine.dart';

class CategoryDonutCard extends StatefulWidget {
  final List<CategorySliceView> slices;
  final int unattributedRefundMinor;

  const CategoryDonutCard({
    super.key,
    required this.slices,
    this.unattributedRefundMinor = 0,
  });

  @override
  State<CategoryDonutCard> createState() => _CategoryDonutCardState();
}

class _CategoryDonutCardState extends State<CategoryDonutCard> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final slices = widget.slices;
    final totalCategoriesMinor =
        slices.fold<int>(0, (acc, s) => acc + s.netExpenseMinor);
    final selected = (_touchedIndex >= 0 && _touchedIndex < slices.length)
        ? slices[_touchedIndex]
        : null;

    return V2GlassContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'v2.charts.donut_title'.tr(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'v2.charts.donut_subtitle'.tr(),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 12),
          if (slices.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'v2.charts.donut_empty'.tr(),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 205,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      centerSpaceRadius: 54,
                      sectionsSpace: 2,
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          if (!event.isInterestedForInteractions ||
                              response == null ||
                              response.touchedSection == null) {
                            return;
                          }
                          final idx =
                              response.touchedSection!.touchedSectionIndex;
                          if (idx < 0 || idx >= slices.length) return;
                          if (event is FlTapUpEvent) {
                            if (_touchedIndex == idx) {
                              final s = slices[idx];
                              showCategoryDrilldownSheet(
                                context,
                                title: s.categoryName,
                                totalMinor: s.netExpenseMinor,
                                transactions: s.transactions,
                                subtitle: 'v2.charts.donut_share_subtitle'.tr(
                                    args: [s.sharePct.toStringAsFixed(1)]),
                              );
                            } else {
                              setState(() => _touchedIndex = idx);
                            }
                          }
                        },
                      ),
                      sections: [
                        for (var i = 0; i < slices.length; i++)
                          PieChartSectionData(
                            value: slices[i].netExpenseMinor.toDouble(),
                            color: v2CategoryColor(i),
                            radius: i == _touchedIndex ? 46 : 38,
                            title: slices[i].sharePct >= 9
                                ? '${slices[i].sharePct.round()}%'
                                : '',
                            titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 100,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          selected?.categoryName ?? 'v2.charts.total_spend'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            VndAmountMapper.formatVnd(
                              selected?.netExpenseMinor ?? totalCategoriesMinor,
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: V2Theme.tabularAmountStyle(
                              context,
                              fontSize: 13,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.unattributedRefundMinor > 0) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.income.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'v2.charts.unattributed_refund_note'.tr(args: [
                    VndAmountMapper.formatVnd(widget.unattributedRefundMinor),
                  ]),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.income,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            for (var i = 0; i < slices.length; i++)
              InkWell(
                key: ValueKey('donut_slice_${slices[i].categoryId}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => showCategoryDrilldownSheet(
                  context,
                  title: slices[i].categoryName,
                  totalMinor: slices[i].netExpenseMinor,
                  transactions: slices[i].transactions,
                  subtitle: 'v2.charts.donut_share_subtitle'
                      .tr(args: [slices[i].sharePct.toStringAsFixed(1)]),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: v2CategoryColor(i),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          slices[i].categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _DeltaBadge(
                        changePct: slices[i].changePct,
                        colors: c,
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 108),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            VndAmountMapper.formatVnd(slices[i].netExpenseMinor),
                            style: V2Theme.tabularAmountStyle(
                              context,
                              fontSize: 13,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: c.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  final double? changePct;
  final V2Colors colors;

  const _DeltaBadge({required this.changePct, required this.colors});

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color color;
    if (changePct == null) {
      label = 'v2.charts.badge_new'.tr();
      color = colors.transfer;
    } else if (changePct! > 0.5) {
      label = '+${changePct!.round()}%';
      color = colors.expense;
    } else if (changePct! < -0.5) {
      label = '${changePct!.round()}%';
      color = colors.income;
    } else {
      label = '0%';
      color = colors.textSecondary;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

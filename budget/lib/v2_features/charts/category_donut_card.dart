import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'category_drilldown_sheet.dart';
import 'pie_chart_3d.dart';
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
    final ProTokens? pro = context.maybePro;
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
          Row(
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
                    ProAssets.of(context).bentoDonut,
                    width: 30,
                    height: 30,
                    cacheWidth: 160,
                  ),
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'v2.charts.donut_title'.tr(),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'v2.charts.donut_subtitle'.tr(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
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
              height: 185,
              child: Interactive3DPieChart(
                depth: 20,
                tilt: 0.58,
                selectedIndex: _touchedIndex >= 0 ? _touchedIndex : null,
                onSelectSlice: (idx) {
                  if (idx == null) {
                    if (_touchedIndex >= 0 && _touchedIndex < slices.length) {
                      final s = slices[_touchedIndex];
                      showCategoryDrilldownSheet(
                        context,
                        title: s.categoryName,
                        totalMinor: s.netExpenseMinor,
                        transactions: s.transactions,
                        subtitle: 'v2.charts.donut_share_subtitle'.tr(
                            args: [s.sharePct.toStringAsFixed(1)]),
                      );
                    }
                    setState(() => _touchedIndex = -1);
                  } else {
                    setState(() => _touchedIndex = idx);
                  }
                },
                slices: [
                  for (var i = 0; i < slices.length; i++)
                    Pie3DSlice(
                      id: slices[i].categoryId,
                      label: slices[i].categoryName,
                      value: slices[i].netExpenseMinor.toDouble(),
                      color: pro?.categoryColor(i) ?? v2CategoryColor(i),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    selected?.categoryName ?? 'v2.charts.total_spend'.tr(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  VndAmountMapper.formatVnd(
                    selected?.netExpenseMinor ?? totalCategoriesMinor,
                  ),
                  style: V2Theme.tabularAmountStyle(
                    context,
                    fontSize: 14,
                    color: c.textPrimary,
                  ),
                ),
              ],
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
                          color: pro?.categoryColor(i) ?? v2CategoryColor(i),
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

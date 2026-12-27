import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'category_drilldown_sheet.dart';
import 'v2_accounting_engine.dart';

class SpendingHeatmapCard extends StatefulWidget {
  final List<HeatmapDayCell> days;

  const SpendingHeatmapCard({super.key, required this.days});

  @override
  State<SpendingHeatmapCard> createState() => _SpendingHeatmapCardState();
}

class _SpendingHeatmapCardState extends State<SpendingHeatmapCard> {
  int? _selectedDay;

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final ProTokens? pro = context.maybePro;
    final DateTime now = DateTime.now();
    final days = widget.days;
    final leadingBlanks =
        days.isEmpty ? 0 : (days.first.date.weekday - DateTime.monday);
    final totalCells = leadingBlanks + days.length;

    HeatmapDayCell? selectedCell;
    if (_selectedDay != null &&
        _selectedDay! >= 1 &&
        _selectedDay! <= days.length) {
      selectedCell = days[_selectedDay! - 1];
    } else if (days.isNotEmpty) {
      final nonEmpty = days.where((d) => d.netExpenseMinor > 0).toList();
      if (nonEmpty.isNotEmpty) {
        selectedCell = nonEmpty.reduce(
            (a, b) => a.netExpenseMinor >= b.netExpenseMinor ? a : b);
      }
    }

    Color cellColor(int level) {
      if (pro != null) {
        switch (level) {
          case 1:
            return pro.accent.withOpacity(0.18);
          case 2:
            return pro.accent.withOpacity(0.36);
          case 3:
            return pro.accent.withOpacity(0.62);
          case 4:
            return pro.accent.withOpacity(0.88);
          case 0:
          default:
            return pro.bgElevated;
        }
      }
      switch (level) {
        case 1:
          return c.expense.withOpacity(0.18);
        case 2:
          return c.expense.withOpacity(0.38);
        case 3:
          return c.expense.withOpacity(0.62);
        case 4:
          return c.expense.withOpacity(0.88);
        case 0:
        default:
          return c.surfaceBase;
      }
    }

    return V2GlassContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const HomeWidgetTitleIcon(
                    icon: EzLucide.calendarDays,
                    boxSize: 30,
                    iconSize: 16,
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'v2.charts.heatmap_title'.tr(),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('v2.charts.heatmap_less'.tr(),
                      style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(width: 4),
                  for (var lvl = 0; lvl <= 4; lvl++)
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: cellColor(lvl),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: c.borderSubtle, width: 0.6),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Text('v2.charts.heatmap_more'.tr(),
                      style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _WeekdayHeader('v2.charts.weekday_mon'.tr()),
              _WeekdayHeader('v2.charts.weekday_tue'.tr()),
              _WeekdayHeader('v2.charts.weekday_wed'.tr()),
              _WeekdayHeader('v2.charts.weekday_thu'.tr()),
              _WeekdayHeader('v2.charts.weekday_fri'.tr()),
              _WeekdayHeader('v2.charts.weekday_sat'.tr()),
              _WeekdayHeader('v2.charts.weekday_sun'.tr()),
            ],
          ),
          const SizedBox(height: 6),
          if (days.isNotEmpty)
            RepaintBoundary(
              child: GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.25,
                ),
                itemBuilder: (context, index) {
                  if (index < leadingBlanks) {
                    return const SizedBox.shrink();
                  }
                  final cell = days[index - leadingBlanks];
                  final isSelected = selectedCell?.date.day == cell.date.day;
                  final isToday = cell.date.year == now.year &&
                      cell.date.month == now.month &&
                      cell.date.day == now.day;
                  final Color borderColor = isToday && pro != null
                      ? pro.accent
                      : (isSelected
                          ? (pro?.borderStrong ?? c.textPrimary)
                          : (pro?.borderSubtle ?? c.borderSubtle));
                  final double borderWidth =
                      (isToday && pro != null) || isSelected ? 1.5 : 0.7;
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _selectedDay = cell.date.day),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cellColor(cell.intensityLevel),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: borderColor,
                          width: borderWidth,
                        ),
                      ),
                      child: Text(
                        '${cell.date.day}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected || isToday
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: cell.intensityLevel >= 3
                              ? (pro?.textOnAccent ?? Colors.white)
                              : (pro?.textPrimary ?? c.textPrimary),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (selectedCell != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.surfaceBase,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.borderSubtle),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${DateFormat.yMd(safeLocaleOf(context).toString()).format(selectedCell.date)} • '
                      '${VndAmountMapper.formatVnd(selectedCell.netExpenseMinor)} '
                      '(${'v2.charts.tx_count'.tr(args: ['${selectedCell.count}'])})',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  if (selectedCell.transactions.isNotEmpty)
                    TextButton(
                      onPressed: () => showCategoryDrilldownSheet(
                        context,
                        title: DateFormat.MMMd(safeLocaleOf(context).toString())
                            .format(selectedCell!.date),
                        totalMinor: selectedCell.netExpenseMinor,
                        transactions: selectedCell.transactions,
                      ),
                      child: Text('v2.common.details'.tr()),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  final String label;

  const _WeekdayHeader(this.label);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

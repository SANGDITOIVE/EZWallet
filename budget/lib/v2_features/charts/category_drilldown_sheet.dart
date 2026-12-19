import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/distortion_wave.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'v2_accounting_engine.dart';

/// Deterministic high-contrast category palette safe for both Light & AMOLED Dark.
const List<Color> v2ChartPalette = [
  Color(0xFF1D4ED8), // Cobalt blue
  Color(0xFF047857), // Emerald green
  Color(0xFFD97706), // Warm amber
  Color(0xFFDC2626), // Crimson red
  Color(0xFF0F766E), // Deep teal
  Color(0xFF475569), // Slate
  Color(0xFFB45309), // Ochre
  Color(0xFF0369A1), // Ocean blue
];

Color v2CategoryColor(int index) =>
    v2ChartPalette[index % v2ChartPalette.length];

String formatCompactVndAxis(double value) {
  final absVal = value.abs();
  final sign = value < 0 ? '-' : '';
  if (absVal >= 1000000000) {
    return '$sign${(absVal / 1000000000).toStringAsFixed(1)}${'v2.charts.unit_billion'.tr()}';
  }
  if (absVal >= 1000000) {
    final m = absVal / 1000000;
    return '$sign${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}${'v2.charts.unit_million'.tr()}';
  }
  if (absVal >= 1000) {
    return '$sign${(absVal / 1000).round()}${'v2.charts.unit_thousand'.tr()}';
  }
  return '$sign${absVal.round()}';
}

Future<void> showCategoryDrilldownSheet(
  BuildContext context, {
  required String title,
  required int totalMinor,
  required List<LedgerEntryView> transactions,
  String? subtitle,
}) {
  showDistortionWaveOverlay(
    context,
    type: DistortionWaveType.vertical,
    palette: DistortionWavePalette.ocean,
    waveStyle: DistortionWaveStyle.subtle,
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.78,
      child: CategoryDrilldownSheet(
        title: title,
        subtitle: subtitle,
        totalMinor: totalMinor,
        transactions: transactions,
      ),
    ),
  );
}

class CategoryDrilldownSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int totalMinor;
  final List<LedgerEntryView> transactions;

  const CategoryDrilldownSheet({
    super.key,
    required this.title,
    required this.totalMinor,
    required this.transactions,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: c.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Text(
                      VndAmountMapper.formatVnd(totalMinor),
                      style: V2Theme.tabularAmountStyle(
                        context,
                        fontSize: 17,
                        color: c.expense,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.borderSubtle),
          Expanded(
            child: transactions.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'v2.charts.drilldown_empty'.tr(),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: transactions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final tx = transactions[index];
                      final local = tx.occurredAt.toLocal();
                      final dateStr =
                          DateFormat.yMd(safeLocaleOf(context).toString()).format(local);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: c.surfaceBase,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          tx.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                      ),
                                      if (tx.isRefund) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: c.income.withOpacity(0.14),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'v2.cat.refund'.tr(),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: c.income,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${tx.walletName} • $dateStr',
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              VndAmountMapper.formatVnd(
                                tx.amountMinor,
                                showSign: true,
                                isIncome: tx.isIncome,
                              ),
                              style: V2Theme.tabularAmountStyle(
                                context,
                                fontSize: 14,
                                color: tx.isIncome ? c.income : c.expense,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Divider(height: 1, color: c.borderSubtle),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            color: c.surfaceBase,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'v2.charts.drilldown_total'
                        .tr(args: ['${transactions.length}']),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(
                  VndAmountMapper.formatVnd(totalMinor),
                  style: V2Theme.tabularAmountStyle(
                    context,
                    fontSize: 16,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

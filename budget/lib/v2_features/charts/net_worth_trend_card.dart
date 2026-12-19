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

class NetWorthTrendCard extends StatelessWidget {
  final List<NetWorthPoint> points;

  const NetWorthTrendCard({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final ProTokens? pro = context.maybePro;
    final hasData = points.any((p) => p.balanceMinor != 0);

    var minY = 0.0;
    var maxY = 100000.0;
    if (points.isNotEmpty) {
      minY = points.map((p) => p.balanceMinor.toDouble()).reduce(math.min);
      maxY = points.map((p) => p.balanceMinor.toDouble()).reduce(math.max);
      if ((maxY - minY).abs() < 1000) {
        minY = math.min(0.0, minY - 50000);
        maxY = maxY + 100000;
      } else {
        final pad = (maxY - minY) * 0.15;
        minY = minY - pad;
        maxY = maxY + pad;
      }
    }
    final latestBalance = points.isNotEmpty ? points.last.balanceMinor : 0;

    final spanY = math.max(1000.0, maxY - minY);
    final intervalY = spanY / 4;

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
                    ProAssets.of(context).bentoTrend,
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
                      'v2.charts.net_worth_title'.tr(),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'v2.charts.net_worth_subtitle'.tr(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 145),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    VndAmountMapper.formatVnd(latestBalance),
                    style: V2Theme.tabularAmountStyle(
                      context,
                      fontSize: 16,
                      color: pro != null
                          ? (latestBalance >= 0 ? pro.income : pro.expense)
                          : (latestBalance >= 0 ? c.accent : c.expense),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 205,
            child: !hasData
                ? Center(
                    child: Text(
                      'v2.charts.net_worth_empty'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : RepaintBoundary(
                    child: LineChart(
                      LineChartData(
                        minY: minY,
                        maxY: maxY,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: intervalY,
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
                              reservedSize: 48,
                              interval: intervalY,
                              getTitlesWidget: (val, meta) {
                                final tooCloseTop =
                                    (val - meta.max).abs() < intervalY * 0.35 &&
                                        val != meta.min;
                                final tooCloseBottom =
                                    (val - meta.min).abs() < intervalY * 0.35 &&
                                        val != meta.min;
                                if (tooCloseTop || tooCloseBottom) {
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
                              interval: points.length > 8 ? 2 : 1,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= points.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    points[idx].label,
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineTouchData: LineTouchData(
                          enabled: true,
                          touchTooltipData: LineTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipColor: (_) =>
                                pro?.bgElevated2 ?? c.textPrimary,
                            getTooltipItems: (spots) {
                              return spots.map((s) {
                                final idx = s.spotIndex;
                                final pt = points[idx];
                                return LineTooltipItem(
                                  '${pt.label}: ${VndAmountMapper.formatVnd(pt.balanceMinor)}',
                                  TextStyle(
                                    color:
                                        pro?.textPrimary ?? c.surfaceElevated,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                );
                              }).toList();
                            },
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (var i = 0; i < points.length; i++)
                                FlSpot(i.toDouble(),
                                    points[i].balanceMinor.toDouble()),
                            ],
                            isCurved: true,
                            preventCurveOverShooting: true,
                            color: pro != null
                                ? (latestBalance >= 0
                                    ? pro.brandLimeText
                                    : pro.expense)
                                : c.accent,
                            barWidth: pro != null ? 2.2 : 3,
                            dotData: FlDotData(
                              show: true,
                              checkToShowDot: (spot, barData) => pro == null
                                  ? true
                                  : spot.x == points.length - 1,
                              getDotPainter: (spot, _, __, ___) {
                                if (pro != null) {
                                  final Color dotColor = latestBalance >= 0
                                      ? pro.brandLimeText
                                      : pro.expense;
                                  return FlDotCirclePainter(
                                    radius: 4.5,
                                    color: dotColor,
                                    strokeWidth: 4.0,
                                    strokeColor: dotColor.withOpacity(0.28),
                                  );
                                }
                                return FlDotCirclePainter(
                                  radius: 3.5,
                                  color: c.accent,
                                  strokeWidth: 1.5,
                                  strokeColor: c.surfaceElevated,
                                );
                              },
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: pro != null && latestBalance >= 0
                                  ? pro.gradChartFill
                                  : LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        (pro?.expense ?? c.accent)
                                            .withOpacity(0.22),
                                        (pro?.expense ?? c.accent)
                                            .withOpacity(0.0),
                                      ],
                                    ),
                            ),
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

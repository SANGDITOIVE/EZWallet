import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../v2_core/localization/v2_locale.dart';
import '../../../v2_core/stocks/vn_board_colors.dart';
import '../../../v2_core/stocks/vn_trading_calendar.dart';
import '../../../v2_data/db/vnd_amount_mapper.dart';
import '../../../v2_data/stocks/stock_market_models.dart';

/// Zero-dependency Vietnam-style Japanese Candlestick + Volume chart with:
/// - Pan/scrub crosshair tooltip (`O / H / L / C / KL / %`)
/// - Optional dashed reference price line & user avg-cost line
/// - Optional MA20 overlay curve
/// - Safe edge handling for 0, 1, or flat (`high == low`) candles
class VnCandlestickChart extends StatefulWidget {
  final List<StockCandle> candles;
  final double? referencePrice;
  final double? avgCostPrice;
  final bool showMa20;
  final bool isIndex;
  final double height;
  final bool isIntraday;

  const VnCandlestickChart({
    super.key,
    required this.candles,
    this.referencePrice,
    this.avgCostPrice,
    this.showMa20 = false,
    this.isIndex = false,
    this.height = 250,
    this.isIntraday = false,
  });

  @override
  State<VnCandlestickChart> createState() => _VnCandlestickChartState();
}

class _VnCandlestickChartState extends State<VnCandlestickChart> {
  int? _scrubIndex;
  Timer? _clearScrubTimer;

  @override
  void dispose() {
    _clearScrubTimer?.cancel();
    super.dispose();
  }

  void _updateScrub(double localX, double chartWidth) {
    _clearScrubTimer?.cancel();
    if (widget.candles.isEmpty || chartWidth <= 0) return;
    final ratio = (localX / chartWidth).clamp(0.0, 1.0);
    final idx = (ratio * (widget.candles.length - 1)).round();
    if (idx != _scrubIndex) {
      setState(() => _scrubIndex = idx);
    }
  }

  String _fmtPrice(double value) {
    if (widget.isIndex) {
      return value.toStringAsFixed(2);
    }
    return VndAmountMapper.formatVnd(value.round(), suffix: '₫');
  }

  String _fmtVol(double vol) {
    if (vol >= 1000000) return '${(vol / 1000000).toStringAsFixed(2)}M';
    if (vol >= 1000) return '${(vol / 1000).toStringAsFixed(1)}K';
    return vol.round().toString();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = isVietnameseLocale(context);
    final brightness = Theme.of(context).brightness;
    final textColor = brightness == Brightness.dark
        ? Colors.white.withOpacity(0.75)
        : const Color(0xFF334155);
    final gridColor = brightness == Brightness.dark
        ? Colors.white.withOpacity(0.09)
        : Colors.black.withOpacity(0.08);
    final cardBg = brightness == Brightness.dark
        ? const Color(0xFF1E222A)
        : Colors.white;

    if (widget.candles.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Text(
            isVi ? 'Chưa có dữ liệu nến' : 'No candlestick data yet',
            style: TextStyle(color: textColor, fontSize: 13),
          ),
        ),
      );
    }

    final activeIdx = (_scrubIndex != null &&
            _scrubIndex! >= 0 &&
            _scrubIndex! < widget.candles.length)
        ? _scrubIndex!
        : null;
    final activeCandle = activeIdx != null ? widget.candles[activeIdx] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Live crosshair readout strip
        SizedBox(
          height: 22,
          child: activeCandle != null
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Text(
                        widget.isIntraday
                            ? DateFormat('dd/MM HH:mm').format(
                                VnTradingCalendar.toIctWallClock(activeCandle.time),
                              )
                            : DateFormat('dd/MM/yyyy').format(
                                VnTradingCalendar.toIctWallClock(activeCandle.time),
                              ),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'O ${_fmtPrice(activeCandle.open)}  H ${_fmtPrice(activeCandle.high)}  L ${_fmtPrice(activeCandle.low)}  C ${_fmtPrice(activeCandle.close)}  ${isVi ? 'KL' : 'Vol'} ${_fmtVol(activeCandle.volume)}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: VnBoardColors.colorForDelta(
                            activeCandle.close - activeCandle.open,
                            brightness,
                          ),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                )
              : Row(
                  children: [
                    if (widget.avgCostPrice != null && widget.avgCostPrice! > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 2,
                              color: const Color(0xFF38BDF8),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${isVi ? 'GV TB' : 'Avg'} ${_fmtPrice(widget.avgCostPrice!)}',
                              style: TextStyle(fontSize: 11, color: textColor),
                            ),
                          ],
                        ),
                      ),
                    if (widget.showMa20)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 2,
                            color: const Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'MA20',
                            style: TextStyle(fontSize: 11, color: textColor),
                          ),
                        ],
                      ),
                    const Spacer(),
                    Text(
                      isVi ? 'Chạm kéo để xem OHLC' : 'Touch & drag for OHLC',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: textColor.withOpacity(0.65),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              const axisWidth = 56.0;
              final plotWidth = math.max(1.0, constraints.maxWidth - axisWidth);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => _updateScrub(d.localPosition.dx, plotWidth),
                onHorizontalDragUpdate: (d) => _updateScrub(d.localPosition.dx, plotWidth),
                onTapDown: (d) => _updateScrub(d.localPosition.dx, plotWidth),
                onHorizontalDragEnd: (_) => setState(() => _scrubIndex = null),
                onTapUp: (_) {
                  _clearScrubTimer?.cancel();
                  _clearScrubTimer = Timer(const Duration(seconds: 2), () {
                    if (mounted) setState(() => _scrubIndex = null);
                  });
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, widget.height),
                    painter: _CandlestickPainter(
                      candles: widget.candles,
                      brightness: brightness,
                      gridColor: gridColor,
                      labelColor: textColor,
                      tooltipBg: cardBg,
                      axisWidth: axisWidth,
                      referencePrice: widget.referencePrice,
                      avgCostPrice: widget.avgCostPrice,
                      showMa20: widget.showMa20,
                      isIndex: widget.isIndex,
                      scrubIndex: activeIdx,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CandlestickPainter extends CustomPainter {
  final List<StockCandle> candles;
  final Brightness brightness;
  final Color gridColor;
  final Color labelColor;
  final Color tooltipBg;
  final double axisWidth;
  final double? referencePrice;
  final double? avgCostPrice;
  final bool showMa20;
  final bool isIndex;
  final int? scrubIndex;

  const _CandlestickPainter({
    required this.candles,
    required this.brightness,
    required this.gridColor,
    required this.labelColor,
    required this.tooltipBg,
    required this.axisWidth,
    required this.referencePrice,
    required this.avgCostPrice,
    required this.showMa20,
    required this.isIndex,
    required this.scrubIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    final plotWidth = math.max(1.0, size.width - axisWidth);
    final priceHeight = size.height * 0.72;
    final volTop = priceHeight + 10.0;
    final volHeight = math.max(12.0, size.height - volTop - 4.0);

    var minP = double.infinity;
    var maxP = double.negativeInfinity;
    var maxV = 0.0;
    for (final c in candles) {
      if (c.low < minP) minP = c.low;
      if (c.high > maxP) maxP = c.high;
      if (c.volume > maxV) maxV = c.volume;
    }
    if (referencePrice != null && referencePrice! > 0) {
      minP = math.min(minP, referencePrice!);
      maxP = math.max(maxP, referencePrice!);
    }
    if (avgCostPrice != null && avgCostPrice! > 0) {
      minP = math.min(minP, avgCostPrice!);
      maxP = math.max(maxP, avgCostPrice!);
    }

    if ((maxP - minP).abs() < 0.001) {
      final pad = minP > 0 ? minP * 0.03 : 100.0;
      minP -= pad;
      maxP += pad;
    } else {
      final pad = (maxP - minP) * 0.08;
      minP -= pad;
      maxP += pad;
    }
    final priceRange = maxP - minP;

    double priceToY(double p) =>
        priceHeight - ((p - minP) / priceRange) * priceHeight;

    final gainColor = VnBoardColors.gain(brightness);
    final lossColor = VnBoardColors.loss(brightness);
    final refColor = VnBoardColors.reference(brightness);

    // 1. Horizontal grid + right price axis labels
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    const steps = 4;
    for (var i = 0; i <= steps; i++) {
      final val = minP + (priceRange * i / steps);
      final y = priceToY(val);
      canvas.drawLine(Offset(0, y), Offset(plotWidth, y), gridPaint);
      final label = isIndex
          ? val.toStringAsFixed(0)
          : (val >= 1000 ? '${(val / 1000).toStringAsFixed(1)}k' : val.toStringAsFixed(0));
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: labelColor.withOpacity(0.75), fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: axisWidth - 4);
      tp.paint(
        canvas,
        Offset(plotWidth + 6, (y - tp.height / 2).clamp(0.0, priceHeight - tp.height)),
      );
    }

    // 2. Reference dashed line
    if (referencePrice != null && referencePrice! > 0) {
      _drawDashedLine(
        canvas,
        priceToY(referencePrice!),
        plotWidth,
        refColor.withOpacity(0.6),
      );
    }

    // 3. Avg cost dashed line
    if (avgCostPrice != null && avgCostPrice! > 0) {
      _drawDashedLine(
        canvas,
        priceToY(avgCostPrice!),
        plotWidth,
        const Color(0xFF38BDF8).withOpacity(0.85),
      );
    }

    // 4. Candlesticks & Volume bars
    final slotW = plotWidth / math.max(1, candles.length);
    final bodyW = (slotW * 0.66).clamp(1.8, 12.0);
    final wickPaint = Paint()..strokeWidth = 1.1;

    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final cx = slotW * i + slotW / 2;
      final isUp = c.close > c.open;
      final isFlat = (c.close - c.open).abs() < 0.001;
      final color = isFlat ? refColor : (isUp ? gainColor : lossColor);

      // Wick
      wickPaint.color = color;
      canvas.drawLine(
        Offset(cx, priceToY(c.high)),
        Offset(cx, priceToY(c.low)),
        wickPaint,
      );

      // Body
      final openY = priceToY(c.open);
      final closeY = priceToY(c.close);
      final topY = math.min(openY, closeY);
      final bodyH = math.max(1.5, (closeY - openY).abs());
      canvas.drawRect(
        Rect.fromLTWH(cx - bodyW / 2, topY, bodyW, bodyH),
        Paint()..color = color,
      );

      // Volume bar
      if (maxV > 0 && c.volume > 0) {
        final vh = (c.volume / maxV) * volHeight;
        canvas.drawRect(
          Rect.fromLTWH(
            cx - bodyW / 2,
            volTop + volHeight - vh,
            bodyW,
            math.max(1.0, vh),
          ),
          Paint()..color = color.withOpacity(0.36),
        );
      }
    }

    // 5. Optional MA20 overlay line
    if (showMa20 && candles.length >= 20) {
      final path = Path();
      var started = false;
      var rollingSum = 0.0;
      for (var i = 0; i < candles.length; i++) {
        rollingSum += candles[i].close;
        if (i >= 20) rollingSum -= candles[i - 20].close;
        if (i >= 19) {
          final ma = rollingSum / 20.0;
          final cx = slotW * i + slotW / 2;
          final y = priceToY(ma);
          if (!started) {
            path.moveTo(cx, y);
            started = true;
          } else {
            path.lineTo(cx, y);
          }
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFF59E0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // 6. Crosshair scrubber
    if (scrubIndex != null && scrubIndex! >= 0 && scrubIndex! < candles.length) {
      final c = candles[scrubIndex!];
      final cx = slotW * scrubIndex! + slotW / 2;
      final cy = priceToY(c.close);
      final crossPaint = Paint()
        ..color = labelColor.withOpacity(0.55)
        ..strokeWidth = 0.9;
      canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), crossPaint);
      canvas.drawLine(Offset(0, cy), Offset(plotWidth, cy), crossPaint);
      canvas.drawCircle(Offset(cx, cy), 3.6, Paint()..color = tooltipBg);
      canvas.drawCircle(
        Offset(cx, cy),
        2.5,
        Paint()..color = VnBoardColors.colorForDelta(c.close - c.open, brightness),
      );
    }
  }

  void _drawDashedLine(Canvas canvas, double y, double width, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    const dash = 5.0;
    const gap = 4.0;
    var x = 0.0;
    while (x < width) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, width), y), p);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _CandlestickPainter oldDelegate) =>
      oldDelegate.candles != candles ||
      oldDelegate.scrubIndex != scrubIndex ||
      oldDelegate.showMa20 != showMa20 ||
      oldDelegate.avgCostPrice != avgCostPrice ||
      oldDelegate.referencePrice != referencePrice ||
      oldDelegate.brightness != brightness;
}

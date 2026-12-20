import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

RangeValues orderAndBoundRangeValues(
    double start, double end, double min, double max) {
  double orderedStart = start < end ? start : end;
  double orderedEnd = start < end ? end : start;

  orderedStart = orderedStart.clamp(min, max);
  orderedEnd = orderedEnd.clamp(min, max);

  return RangeValues(orderedStart, orderedEnd);
}

class AmountRangeSlider extends StatefulWidget {
  const AmountRangeSlider({
    required this.rangeLimit,
    required this.onChange,
    required this.initialRange,
    super.key,
  });
  final RangeValues rangeLimit;
  final RangeValues? initialRange;
  final Function(RangeValues) onChange;
  @override
  State<AmountRangeSlider> createState() => _AmountSlideRangerState();
}

class _AmountSlideRangerState extends State<AmountRangeSlider> {
  late RangeValues _currentRangeValues;
  int _lastStartStep = -1;
  int _lastEndStep = -1;
  bool _wasStartAtMin = true;
  bool _wasEndAtMax = true;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const int _hapticSteps = 24;

  @override
  void initState() {
    _currentRangeValues = widget.initialRange ??
        RangeValues(widget.rangeLimit.start, widget.rangeLimit.end);
    _wasStartAtMin = (_currentRangeValues.start - widget.rangeLimit.start).abs() < 0.001;
    _wasEndAtMax = (_currentRangeValues.end - widget.rangeLimit.end).abs() < 0.001;
    _lastStartStep = _stepFor(_currentRangeValues.start);
    _lastEndStep = _stepFor(_currentRangeValues.end);
    super.initState();
  }

  int _stepFor(double value) {
    final double span = widget.rangeLimit.end - widget.rangeLimit.start;
    if (span <= 0) return 0;
    return (((value - widget.rangeLimit.start) / span) * _hapticSteps)
        .clamp(0, _hapticSteps)
        .round();
  }

  void _playSliderHaptics(RangeValues range) {
    final double minVal = widget.rangeLimit.start;
    final double maxVal = widget.rangeLimit.end;
    final double eps = (maxVal - minVal) * 0.005;
    if (eps <= 0) return;

    final bool startAtMin = range.start <= minVal + eps;
    final bool endAtMax = range.end >= maxVal - eps;
    final int startStep = _stepFor(range.start);
    final int endStep = _stepFor(range.end);

    final bool hitStartMin = startAtMin && !_wasStartAtMin;
    final bool hitEndMax = endAtMax && !_wasEndAtMax;
    _wasStartAtMin = startAtMin;
    _wasEndAtMax = endAtMax;

    if (hitStartMin || hitEndMax) {
      _lastStartStep = startStep;
      _lastEndStep = endStep;
      // Stronger haptic when reaching min or max boundary
      HapticService.instance.play(Haptic.snap);
      return;
    }

    if (startStep != _lastStartStep || endStep != _lastEndStep) {
      final DateTime now = DateTime.now();
      if (now.difference(_lastTickAt).inMilliseconds >= 45) {
        _lastStartStep = startStep;
        _lastEndStep = endStep;
        _lastTickAt = now;
        // Crisp tick feedback while sliding across steps
        HapticService.instance.play(Haptic.select);
      }
    }
  }

  updateRange(RangeValues range, {bool playHaptics = false}) {
    if (playHaptics) {
      _playSliderHaptics(range);
    }
    widget.onChange(range);
    setState(() {
      _currentRangeValues = range;
    });
  }

  void resetRange() {
    updateRange(orderAndBoundRangeValues(
      widget.rangeLimit.start,
      widget.rangeLimit.end,
      widget.rangeLimit.start,
      widget.rangeLimit.end,
    ));
  }

  void setLowerRangePopup() async {
    double lowerRange = _currentRangeValues.start;
    // Result will be false if we reset the amount
    dynamic result = await openBottomSheet(
      context,
      PopupFramework(
        title: "set-lower-range".tr(),
        child: Column(
          children: [
            SelectAmount(
              amountPassed: lowerRange.toString(),
              setSelectedAmount: (amount, _) {
                lowerRange = amount;
              },
              hideNextButton: true,
            ),
            Row(
              children: [
                Expanded(
                  child: Button(
                    expandedLayout: true,
                    label: "reset".tr(),
                    onTap: () async {
                      resetRange();
                      popRoute(context, false);
                    },
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    textColor:
                        Theme.of(context).colorScheme.onTertiaryContainer,
                  ),
                ),
                SizedBox(width: 13),
                Expanded(
                  child: Button(
                    expandedLayout: true,
                    label: "set-range".tr(),
                    onTap: () async {
                      popRoute(context);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (result != false)
      updateRange(orderAndBoundRangeValues(
        lowerRange,
        _currentRangeValues.end,
        widget.rangeLimit.start,
        widget.rangeLimit.end,
      ));
  }

  void setUpperRangePopup() async {
    double upperRange = _currentRangeValues.end;
    // Result will be false if we reset the amount
    dynamic result = await openBottomSheet(
      context,
      PopupFramework(
        title: "set-upper-range".tr(),
        child: Column(
          children: [
            SelectAmount(
              amountPassed: upperRange.toString(),
              setSelectedAmount: (amount, _) {
                upperRange = amount;
              },
              hideNextButton: true,
            ),
            Row(
              children: [
                Expanded(
                  child: Button(
                    expandedLayout: true,
                    label: "reset".tr(),
                    onTap: () async {
                      resetRange();
                      popRoute(context, false);
                    },
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    textColor:
                        Theme.of(context).colorScheme.onTertiaryContainer,
                  ),
                ),
                SizedBox(width: 13),
                Expanded(
                  child: Button(
                    expandedLayout: true,
                    label: "set-range".tr(),
                    onTap: () async {
                      popRoute(context);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (result != false)
      updateRange(orderAndBoundRangeValues(
        _currentRangeValues.start,
        upperRange,
        widget.rangeLimit.start,
        widget.rangeLimit.end,
      ));
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final Color activeTrack = pro != null
        ? (pro.isDark ? pro.brandLime : pro.textPrimary)
        : Theme.of(context).colorScheme.primary;
    final Color inactiveTrack =
        pro?.borderStrong ?? Theme.of(context).colorScheme.secondaryContainer;
    final Color pillBg =
        pro?.surfaceHigh ?? Theme.of(context).colorScheme.secondaryContainer;

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 6, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: activeTrack,
              inactiveTrackColor: inactiveTrack,
              thumbColor: activeTrack,
              overlayColor: activeTrack.withOpacity(0.16),
              trackHeight: 4,
              rangeThumbShape:
                  const RoundRangeSliderThumbShape(enabledThumbRadius: 9),
            ),
            child: RangeSlider(
              values: _currentRangeValues,
              max: widget.rangeLimit.end,
              min: widget.rangeLimit.start,
              onChanged: (RangeValues v) => updateRange(v, playHaptics: true),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Tappable(
                  onLongPress: resetRange,
                  color: pillBg,
                  borderRadius: 10,
                  onTap: setLowerRangePopup,
                  child: Container(
                    decoration: pro != null
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: pro.borderSubtle),
                          )
                        : null,
                    padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 10, vertical: 6),
                    child: TextFont(
                      text: convertToMoney(Provider.of<AllWallets>(context),
                          _currentRangeValues.start),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Tappable(
                  onLongPress: resetRange,
                  color: pillBg,
                  borderRadius: 10,
                  onTap: setUpperRangePopup,
                  child: Container(
                    decoration: pro != null
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: pro.borderSubtle),
                          )
                        : null,
                    padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 10, vertical: 6),
                    child: TextFont(
                      text: convertToMoney(Provider.of<AllWallets>(context),
                          _currentRangeValues.end),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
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

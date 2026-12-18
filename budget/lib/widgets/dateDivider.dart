import 'package:budget/functions.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/sliverStickyLabelDivider.dart';
import 'package:flutter/material.dart';

class DateDivider extends StatelessWidget {
  DateDivider({
    Key? key,
    required this.date,
    this.info,
    this.color,
    this.useHorizontalPaddingConstrained = true,
    this.afterDate = "",
    this.maxLines,
  }) : super(key: key);

  final DateTime date;
  final String? info;
  final Color? color;
  final bool useHorizontalPaddingConstrained;
  final String afterDate;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final double extraHorizontal = useHorizontalPaddingConstrained == false
        ? 0
        : getHorizontalPaddingConstrained(context);
    return StickyLabelDivider(
      info: getWordedDate(date,
              includeMonthDate: true, includeYearIfNotCurrentYear: true) +
          afterDate,
      extraInfo: info,
      color: color,
      fontSize: 14,
      maxLines: maxLines,
      horizontalPadding: 16 + extraHorizontal,
    );
  }
}

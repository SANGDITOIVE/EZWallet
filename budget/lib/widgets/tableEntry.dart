import 'package:budget/colors.dart';
import 'package:flutter/material.dart';

class TableEntry extends StatelessWidget {
  final List<String> headers;
  final List<String> firstEntry;
  final EdgeInsetsDirectional padding;

  const TableEntry({
    Key? key,
    required this.headers,
    required this.firstEntry,
    required this.padding,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final Color headerBg = dynamicPastel(
      context,
      Theme.of(context).colorScheme.primary,
      amount: 0.3,
      inverse: false,
    );
    final Color headerFg = headerBg.computeLuminance() > 0.5
        ? const Color(0xFF0A0B0D)
        : Colors.white;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(10),
        child: Table(
          defaultColumnWidth: IntrinsicColumnWidth(),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: <TableRow>[
            TableRow(
              decoration: BoxDecoration(
                color: headerBg,
              ),
              children: <Widget>[
                for (String header in headers)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                        start: 11.0, end: 11, top: 6, bottom: 3),
                    child: Text(
                      header,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: headerFg,
                      ),
                    ),
                  )
              ],
            ),
            TableRow(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer,
              ),
              children: <Widget>[
                for (String entry in firstEntry)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                        start: 11.0, end: 11, top: 6, bottom: 3),
                    child: Text(
                      entry,
                      style: TextStyle(
                        fontSize: 15,
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                      ),
                    ),
                  )
              ],
            ),
          ],
        ),
      ),
    );
  }
}

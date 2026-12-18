import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class StatusBox extends StatelessWidget {
  const StatusBox({
    Key? key,
    required this.title,
    required this.description,
    required this.color,
    this.icon,
    this.smallIcon,
    this.padding,
    this.onTap,
    this.forceDark,
  }) : super(key: key);

  final String title;
  final String description;
  final IconData? icon;
  final IconData? smallIcon;
  final Color color;
  final EdgeInsetsDirectional? padding;
  final Function()? onTap;
  final bool? forceDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius:
            BorderRadiusDirectional.all(Radius.circular(NotionMetrics.radiusCard)),
        border: Border.all(color: color.withOpacity(0.35), width: 1),
      ),
      margin: padding ??
          const EdgeInsetsDirectional.symmetric(
              horizontal: NotionMetrics.screenPadding, vertical: 6),
      child: Tappable(
        borderRadius: NotionMetrics.radiusCard,
        onTap: onTap,
        color: color.withOpacity(0.18),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(NotionMetrics.cardPadding),
          child: Row(
            children: [
              if (icon != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 14),
                  child: Icon(icon, size: 35),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (smallIcon != null)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 4),
                            child: Icon(smallIcon, size: 25),
                          ),
                        Expanded(
                          child: TextFont(
                            text: title,
                            maxLines: 10,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            textColor: forceDark == true ? Colors.black : null,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 2,
                    ),
                    TextFont(
                      text: description,
                      maxLines: 10,
                      fontSize: 14,
                      textColor: forceDark == true ? Colors.black : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

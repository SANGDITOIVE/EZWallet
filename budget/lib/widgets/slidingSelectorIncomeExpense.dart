import 'package:auto_size_text/auto_size_text.dart';
import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class SlidingSelectorIncomeExpense extends StatelessWidget {
  const SlidingSelectorIncomeExpense({
    Key? key,
    required this.onSelected,
    this.alternateTheme = false,
    this.useHorizontalPaddingConstrained = true,
    this.customPadding,
    this.options,
    this.initialIndex,
  }) : super(key: key);

  final Function(int) onSelected;
  final bool alternateTheme;
  final bool useHorizontalPaddingConstrained;
  final EdgeInsetsDirectional? customPadding;
  final List<String>? options;
  final int? initialIndex;

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    BorderRadius borderRadius =
        BorderRadius.circular(NotionMetrics.radiusButton);
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(
          horizontal: useHorizontalPaddingConstrained == false
              ? 0
              : getHorizontalPaddingConstrained(context)),
      child: Padding(
        padding: customPadding ??
            (alternateTheme
                ? const EdgeInsetsDirectional.symmetric(
                    horizontal: NotionMetrics.screenPadding)
                : const EdgeInsetsDirectional.symmetric(
                    horizontal: NotionMetrics.screenPadding)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(
              color: isLight
                  ? NotionColors.hairlineBorder
                  : Colors.white.withOpacity(0.08),
              width: 1,
            ),
            boxShadow: appStateSettings["materialYou"]
                ? []
                : boxShadowCheck(
                    boxShadowGeneral(context),
                  ),
          ),
          child: DefaultTabController(
            length: options != null ? options!.length : 3,
            initialIndex: initialIndex ?? 0,
            child: SizedBox(
              height: alternateTheme
                  ? NotionMetrics.minTapTarget
                  : NotionMetrics.minTapTarget,
              child: Material(
                borderRadius: borderRadius,
                color: isLight
                    ? NotionColors.pureWhite
                    : (appStateSettings["materialYou"]
                        ? Theme.of(context)
                            .colorScheme
                            .primary
                            .withOpacity(0.1)
                        : getColor(context, "lightDarkAccentHeavyLight")),
                child: TabBar(
                  splashFactory: getPlatform() == PlatformOS.isIOS
                      ? NoSplash.splashFactory
                      : null,
                  splashBorderRadius: borderRadius,
                  onTap: (value) {
                    onSelected(value + 1);
                  },
                  dividerColor: Colors.transparent,
                  indicatorColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: isLight
                        ? NotionColors.skyTint
                        : (appStateSettings["materialYou"]
                            ? Theme.of(context)
                                .colorScheme
                                .primary
                                .withOpacity(0.3)
                            : getColor(context, "black").withOpacity(0.15)),
                    borderRadius: borderRadius,
                  ),
                  labelColor: isLight
                      ? NotionColors.notionBlue
                      : getColor(context, "black"),
                  unselectedLabelColor: isLight
                      ? NotionColors.graphite
                      : getColor(context, "textLight"),
                  tabs: options == null
                      ? [
                          Tab(
                            child: Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(top: 5.0),
                              child: AutoSizeText(
                                minFontSize: 11,
                                maxLines: 1,
                                "all".tr(),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: getResolvedFontFamily(),
                                  fontFamilyFallback: ['Inter'],
                                ),
                              ),
                            ),
                          ),
                          Tab(
                            child: Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(top: 5.0),
                              child: AutoSizeText(
                                minFontSize: 11,
                                maxLines: 1,
                                "expense".tr(),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: getResolvedFontFamily(),
                                  fontFamilyFallback: ['Inter'],
                                ),
                              ),
                            ),
                          ),
                          Tab(
                            child: Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(top: 5.0),
                              child: AutoSizeText(
                                minFontSize: 11,
                                maxLines: 1,
                                "income".tr(),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: getResolvedFontFamily(),
                                  fontFamilyFallback: ['Inter'],
                                ),
                              ),
                            ),
                          ),
                        ]
                      : [
                          for (String option in options!)
                            Tab(
                              child: Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(top: 5.0),
                                child: AutoSizeText(
                                  minFontSize: 11,
                                  maxLines: 1,
                                  option.tr(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontFamily: getResolvedFontFamily(),
                                    fontFamilyFallback: ['Inter'],
                                  ),
                                ),
                              ),
                            ),
                        ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

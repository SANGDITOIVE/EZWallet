import 'package:auto_size_text/auto_size_text.dart';
import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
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
    final ProTokens? pro = context.maybePro;
    BorderRadius borderRadius =
        BorderRadius.circular(NotionMetrics.radiusButton);
    final Widget tabBarChild = DefaultTabController(
      length: options != null ? options!.length : 3,
      initialIndex: initialIndex ?? 0,
      child: SizedBox(
        height: alternateTheme
            ? NotionMetrics.minTapTarget
            : NotionMetrics.minTapTarget,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: borderRadius,
          color: Colors.transparent,
          child: TabBar(
            splashFactory: getPlatform() == PlatformOS.isIOS
                ? NoSplash.splashFactory
                : null,
            splashBorderRadius: borderRadius,
            onTap: (value) {
              HapticService.instance.play(Haptic.select);
              onSelected(value + 1);
            },
            dividerColor: Colors.transparent,
            indicatorColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: pro != null
                ? BoxDecoration(
                    gradient: pro.gradCard,
                    borderRadius: BorderRadius.circular(
                        NotionMetrics.radiusButton - 3),
                    border: Border.all(color: pro.borderGlow, width: 0.75),
                    boxShadow: [pro.shadowAmbient],
                  )
                : BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isLight
                          ? [
                              const Color(0x52FFFFFF),
                              Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.18),
                              const Color(0x3EFFFFFF),
                            ]
                          : [
                              const Color(0x2EFFFFFF),
                              Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.18),
                              const Color(0x20FFFFFF),
                            ],
                    ),
                    border: Border.all(
                      color: isLight
                          ? Colors.white.withOpacity(0.92)
                          : Colors.white.withOpacity(0.38),
                      width: 1.0,
                    ),
                    borderRadius: borderRadius,
                  ),
            labelColor: pro?.textPrimary ?? Theme.of(context).colorScheme.primary,
            unselectedLabelColor: pro?.textSecondary ??
                (isLight
                    ? ProTokens.light.textSecondary
                    : ProTokens.of(context).textSecondary),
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
    );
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
        child: pro != null
            ? Container(
                padding: const EdgeInsets.all(3),
                decoration: ProFlatRowDecoration.sunkenTrack(
                  pro,
                  borderRadius: borderRadius,
                ),
                child: tabBarChild,
              )
            : LiquidGlassSurface(
                borderRadius: NotionMetrics.radiusButton,
                material: LiquidGlassMaterial.clear,
                blurSigma: 3.2,
                showShadow: false,
                child: tabBarChild,
              ),
      ),
    );
  }
}

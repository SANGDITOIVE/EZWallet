import 'package:budget/colors.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class CategoryIcon extends StatelessWidget {
  CategoryIcon({
    Key? key,
    this.categoryPk,
    required this.size,
    this.onTap,
    this.label = false,
    this.labelSize = 10,
    this.margin,
    this.sizePadding = 20,
    this.outline = false,
    this.noBackground = false,
    this.category, //pass this in to not look it up again
    this.borderRadius = 18,
    this.canEditByLongPress = true,
    this.onLongPress,
    this.tintColor,
    this.tintEnabled = true,
    this.cacheImage = false,
    this.enableTooltip = false,
    this.correctionEmojiPaddingBottom = 0,
    this.emojiSize,
    this.emojiScale = 1,
  }) : super(key: key);

  final String? categoryPk;
  final double size;
  final VoidCallback? onTap;
  final bool label;
  final double labelSize;
  final EdgeInsetsDirectional? margin;
  final double sizePadding;
  final bool outline;
  final bool noBackground;
  final TransactionCategory? category;
  final double borderRadius;
  final bool canEditByLongPress;
  final VoidCallback? onLongPress;
  final Color? tintColor;
  final bool tintEnabled;
  final bool cacheImage;
  final bool enableTooltip;
  final double? correctionEmojiPaddingBottom;
  final double? emojiSize;
  final double emojiScale;

  Widget categoryIconWidget(BuildContext context, TransactionCategory? category) {
    return ValueListenableBuilder<ActiveIconPackState>(
      valueListenable: AssetPackRuntime.activeIconPack,
      builder: (context, _, __) => _buildCategoryIconInner(context, category),
    );
  }

  Widget _buildCategoryIconInner(BuildContext context, TransactionCategory? category) {
    final ProTokens? pro = context.maybePro;
    final bool hasEmoji = (category?.emojiIconName ?? "").trim().isNotEmpty;
    final Color categoryColor = HexColor(
      category != null ? category.colour : "FFFFFFF",
      defaultColor: Theme.of(context).colorScheme.primary,
    );
    final bool isPocket = pro?.isPocket == true;
    final Color containerColor = noBackground && category != null
        ? Colors.transparent
        : pro != null
            ? (noBackground
                ? Colors.transparent
                : isPocket
                    ? pro.pillSelectedBg
                    : (pro.isDark
                        ? pro.brandLimeSoft
                        : pro.bgElevated))
            : category != null
                ? appStateSettings["colorTintCategoryIcon"] == true &&
                        tintEnabled
                    ? dynamicPastel(
                        context,
                        tintColor ?? Theme.of(context).colorScheme.primary,
                        amount: 0.5,
                      )
                    : dynamicPastel(
                        context,
                        categoryColor,
                        amountLight: 0.55,
                        amountDark: 0.35,
                      )
                : ProTokens.of(context).bgElevated;
    final Color vectorIconColor = pro != null
        ? (isPocket
            ? (noBackground ? pro.textPrimary : pro.pillSelectedFg)
            : proIconColor(context))
        : resolveCategoryVectorIconColor(
            context,
            categoryColor: categoryColor,
            containerBackgroundColor: containerColor,
            noBackground: noBackground,
            tintColor: tintColor,
            tintEnabled: tintEnabled,
          );
    final bool renderAsVector = category != null &&
        (isVectorIconName(category.iconName) ||
            isPlaceholderOrEmptyIcon(category.iconName));
    final bool useProResolved = pro != null;

    final bool showProRing = pro != null && !outline && !noBackground;
    final double effectiveRadius = isPocket ? 999.0 : borderRadius;
    final bool hasInteraction =
        onTap != null || onLongPress != null || canEditByLongPress;

    Widget buildGraphic() {
      if (hasEmoji) return const SizedBox.shrink();
      if (useProResolved) {
        final ResolvedCategoryIcon resolved = CategoryIconResolver.resolve(
          style: isPocket ? ProStyle.pocketGlass : ProStyle.okx,
          iconName: category?.iconName,
          categoryName: category?.name,
          isIncome: category?.income ?? false,
        );
        return Icon(
          resolved.icon,
          size: size,
          fill: resolved.fill,
          weight: resolved.weight,
          color: vectorIconColor,
        );
      }
      if (category == null) return const SizedBox.shrink();
      if (renderAsVector) {
        return buildCategoryIconGraphic(
          iconName: category.iconName,
          categoryName: category.name,
          isIncome: category.income,
          size: size,
          color: vectorIconColor,
        );
      }
      if (!appStateSettings["colorTintCategoryIcon"] || !tintEnabled) {
        return CacheCategoryIcon(
          iconName: category.iconName ?? "",
          size: size,
          categoryName: category.name,
          isIncome: category.income,
          color: vectorIconColor,
        );
      }
      return ColorFiltered(
        colorFilter: ColorFilter.mode(
          tintColor ?? Theme.of(context).colorScheme.primary.withOpacity(0.7),
          BlendMode.srcATop,
        ),
        child: ColorFiltered(
          colorFilter: greyScale,
          child: Opacity(
            opacity: 1,
            child: CacheCategoryIcon(
              iconName: category.iconName ?? "",
              size: size,
              categoryName: category.name,
              isIncome: category.income,
              color: vectorIconColor,
            ),
          ),
        ),
      );
    }

    final Widget iconInner = Center(child: buildGraphic());
    final Widget interactiveBody = !hasInteraction && noBackground
        ? iconInner
        : Tappable(
            color: containerColor,
            type: containerColor == Colors.transparent
                ? MaterialType.transparency
                : MaterialType.canvas,
            onTap: onTap,
            onLongPress: canEditByLongPress == false && onLongPress == null
                ? null
                : () {
                    if (onLongPress != null) onLongPress!();
                    if (canEditByLongPress)
                      pushRoute(
                        context,
                        AddCategoryPage(
                          category: category,
                          routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                        ),
                      );
                  },
            borderRadius: (effectiveRadius - (isPocket ? 0 : 3)).clamp(0.0, 999.0),
            child: iconInner,
          );

    Widget child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: AlignmentDirectional.center,
          children: [
            AnimatedContainer(
              duration: Duration(milliseconds: 250),
              margin: margin ??
                  EdgeInsetsDirectional.only(
                      start: 8, end: 8, top: 8, bottom: label ? 2 : 8),
              height: size + sizePadding,
              width: size + sizePadding,
              decoration: outline
                  ? BoxDecoration(
                      border: Border.all(
                        color: pro != null
                            ? (isPocket ? pro.pillSelectedBg : proIconColor(context))
                            : dynamicPastel(
                                context,
                                categoryColor,
                                amountLight: 0.5,
                                amountDark: 0.4,
                                inverse: true),
                        width: pro != null ? 2.2 : 3,
                      ),
                      borderRadius: BorderRadiusDirectional.all(
                          Radius.circular(effectiveRadius)),
                      boxShadow: pro != null &&
                              appStateSettings["disableShadows"] != true
                          ? [pro.shadowAmbient]
                          : null,
                    )
                  : BoxDecoration(
                      border: Border.all(
                        color: showProRing
                            ? (isPocket
                                ? pro.glassBorder
                                : (pro.isDark
                                    ? pro.brandLime.withOpacity(0.22)
                                    : pro.borderSubtle))
                            : Colors.transparent,
                        width: showProRing ? 1.0 : 0,
                      ),
                      borderRadius: BorderRadiusDirectional.all(
                          Radius.circular(effectiveRadius)),
                      boxShadow: showProRing &&
                              appStateSettings["disableShadows"] != true
                          ? [pro.shadowAmbient]
                          : null,
                    ),
              child: interactiveBody,
            ),
            hasEmoji
                ? EmojiIcon(
                    emojiIconName: category?.emojiIconName,
                    size: emojiSize ?? size,
                    emojiScale: emojiScale,
                    correctionPaddingBottom: correctionEmojiPaddingBottom,
                  )
                : SizedBox.shrink(),
          ],
        ),
        label
            ? Container(
                margin: EdgeInsetsDirectional.only(top: 3),
                width: 60,
                child: Center(
                  child: TextFont(
                    textAlign: TextAlign.center,
                    text: category != null ? category.name : "",
                    fontSize: labelSize,
                    maxLines: 1,
                  ),
                ),
              )
            : SizedBox(width: size + sizePadding),
      ],
    );
    if (enableTooltip == true && category?.name != null) {
      return Tooltip(
        waitDuration: Duration(milliseconds: 100),
        message: category?.name ?? "",
        child: child,
        // A hover will still trigger the tooltip,
        // but a long press won't since category icons can be long pressed to reorder/edited
        triggerMode: TooltipTriggerMode.manual,
      );
    } else {
      return child;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (category != null) {
      return categoryIconWidget(context, category);
    } else if (categoryPk != null) {
      return StreamBuilder<TransactionCategory>(
        stream: database.getCategory(categoryPk!).$1,
        builder: (context, snapshot) {
          return categoryIconWidget(context, snapshot.data);
        },
      );
    } else {
      return categoryIconWidget(context, null);
    }
  }
}

class CacheCategoryIcon extends StatefulWidget {
  const CacheCategoryIcon({
    required this.iconName,
    required this.size,
    this.categoryName,
    this.isIncome = false,
    this.color,
    super.key,
  });
  final String iconName;
  final double size;
  final String? categoryName;
  final bool isIncome;
  final Color? color;
  @override
  State<CacheCategoryIcon> createState() => _CacheCategoryIconState();
}

class _CacheCategoryIconState extends State<CacheCategoryIcon> {
  Widget? image;

  bool get _isLegacyAsset =>
      !isVectorIconName(widget.iconName) &&
      !isPlaceholderOrEmptyIcon(widget.iconName);

  Widget? _createLegacyImage() {
    if (!_isLegacyAsset) return null;
    final packFile =
        AssetPackRuntime.activeIconPack.value.resolveImageFile(widget.iconName);
    if (packFile != null) {
      return Image.file(
        packFile,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _fallbackVectorIcon(context),
      );
    }
    return _fallbackVectorIcon(context);
  }

  Widget _fallbackVectorIcon(BuildContext ctx) {
    final String suggested = suggestVectorIconName(
      widget.categoryName,
      isIncome: widget.isIncome,
    );
    return Icon(
      vectorIconFor(suggested) ?? Icons.category_rounded,
      size: widget.size,
      color: widget.color ??
          (Theme.of(ctx).brightness == Brightness.dark
              ? Theme.of(ctx).colorScheme.onSurface
              : Theme.of(ctx).colorScheme.onSecondaryContainer),
    );
  }

  @override
  void initState() {
    super.initState();
    image = _createLegacyImage();
  }

  @override
  void didUpdateWidget(covariant CacheCategoryIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.iconName != oldWidget.iconName ||
        widget.size != oldWidget.size ||
        widget.color != oldWidget.color ||
        widget.categoryName != oldWidget.categoryName ||
        widget.isIncome != oldWidget.isIncome) {
      setState(() {
        image = _createLegacyImage();
      });
    }
  }

  @override
  void didChangeDependencies() {
    if (image is Image) {
      precacheImage((image as Image).image, context);
    }
    super.didChangeDependencies();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    if (pro != null || !_isLegacyAsset || image == null) {
      final Color fallbackColor = widget.color ??
          (pro != null
              ? pro.textPrimary
              : (Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSecondaryContainer));
      if (pro != null && _isLegacyAsset) {
        final ResolvedCategoryIcon resolved = CategoryIconResolver.resolve(
          style: pro.style,
          iconName: widget.iconName,
          categoryName: widget.categoryName,
          isIncome: widget.isIncome,
        );
        return Icon(
          resolved.icon,
          size: widget.size,
          fill: resolved.fill,
          weight: resolved.weight,
          color: fallbackColor,
        );
      }
      return buildCategoryIconGraphic(
        iconName: widget.iconName,
        categoryName: widget.categoryName,
        isIncome: widget.isIncome,
        size: widget.size,
        color: fallbackColor,
      );
    }
    return image!;
  }
}

class EmojiIcon extends StatelessWidget {
  const EmojiIcon({
    required this.emojiIconName,
    required this.size,
    this.correctionPaddingBottom,
    this.emojiScale = 1,
    super.key,
  });
  final String? emojiIconName;
  final double size;
  final double? correctionPaddingBottom;
  final double emojiScale;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(textScaleFactor: 1),
      child: IgnorePointer(
        child: Padding(
          padding: EdgeInsetsDirectional.only(
              bottom: size * 0.185 - (correctionPaddingBottom ?? 0)),
          child: Transform.scale(
            scale: emojiScale,
            child: TextFont(
              text: emojiIconName ?? "",
              textAlign: TextAlign.center,
              fontSize: size,
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart'
    hide SliverReorderableList, ReorderableDelayedDragStartListener;
import 'package:flutter/services.dart';
import 'package:reorderable_grid_view/reorderable_grid_view.dart';

import 'package:budget/pages/addButton.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SelectCategory extends StatefulWidget {
  SelectCategory({
    Key? key,
    this.setSelectedCategory,
    this.setSelectedCategories,
    this.selectedCategory,
    this.selectedCategories,
    this.next,
    this.nextWithCategory,
    this.skipIfSet,
    this.nextLabel,
    this.horizontalList = false,
    this.popRoute = true,
    this.showSelectedAllCategoriesIfNoneSelected = false,
    this.labelIcon = true,
    this.addButton = true,
    this.scaleWhenSelected = false,
    this.categoryFks,
    this.hideCategoryFks,
    // Only allow rearrange if all categories are being watched!
    this.allowRearrange = true,
    this.fadeOutWhenSelected = false,
    this.mainCategoryPks,
    this.header,
    this.horizontalListViewHeight = 100,
    this.forceSelectAllToFalse = false,
    this.listPadding = const EdgeInsetsDirectional.symmetric(horizontal: 20),
    this.selectedIncome,
  }) : super(key: key);
  final Function(TransactionCategory)? setSelectedCategory;
  final Function(List<String>?)? setSelectedCategories;
  final TransactionCategory? selectedCategory;
  final List<String>? selectedCategories;
  final VoidCallback? next;
  final Function(TransactionCategory)? nextWithCategory;
  final bool? skipIfSet;
  final String? nextLabel;
  final bool horizontalList;
  final bool popRoute;
  final bool showSelectedAllCategoriesIfNoneSelected;
  final bool labelIcon;
  final bool addButton;
  final bool scaleWhenSelected;
  final List<String>? categoryFks;
  final List<String>? hideCategoryFks;
  final bool allowRearrange;
  final bool? fadeOutWhenSelected;
  final List<String>? mainCategoryPks;
  final List<Widget>? header;
  final double horizontalListViewHeight;
  final bool forceSelectAllToFalse;
  final EdgeInsetsDirectional listPadding;
  final bool? selectedIncome;

  @override
  _SelectCategoryState createState() => _SelectCategoryState();
}

class _SelectCategoryState extends State<SelectCategory> {
  List<String> selectedCategories = [];
  Stream<List<TransactionCategory>>? _categoriesStream;
  List<TransactionCategory>? _lastCategories;
  String? _cachedMainPksKey;
  bool? _cachedSelectedIncome;

  String _mainPksKey(List<String>? pks) => pks == null ? '__NULL__' : pks.join(',');

  void _ensureCategoriesStream() {
    final String key = _mainPksKey(widget.mainCategoryPks);
    if (_categoriesStream == null ||
        _cachedMainPksKey != key ||
        _cachedSelectedIncome != widget.selectedIncome) {
      _cachedMainPksKey = key;
      _cachedSelectedIncome = widget.selectedIncome;
      _categoriesStream = database.watchAllCategories(
        mainCategoryPks: widget.mainCategoryPks,
        selectedIncome: widget.selectedIncome,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _initSelectedCategories();
    _ensureCategoriesStream();
    Future.delayed(Duration.zero, () {
      if (!mounted) return;
      if (widget.selectedCategory != null && widget.skipIfSet == true) {
        if (widget.popRoute) popRoute(context, widget.selectedCategory);
        if (widget.next != null) {
          widget.next!();
        }
      }
      if (widget.selectedCategory != null &&
          !selectedCategories.contains(widget.selectedCategory!.categoryPk)) {
        setState(() {
          selectedCategories = [widget.selectedCategory!.categoryPk];
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant SelectCategory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCategories != oldWidget.selectedCategories) {
      selectedCategories = List<String>.from(widget.selectedCategories ?? []);
    } else if (widget.selectedCategory?.categoryPk !=
        oldWidget.selectedCategory?.categoryPk) {
      selectedCategories = widget.selectedCategory != null
          ? [widget.selectedCategory!.categoryPk]
          : [];
    }
    _ensureCategoriesStream();
  }

  void _initSelectedCategories() {
    if (widget.selectedCategories != null) {
      selectedCategories = List<String>.from(widget.selectedCategories!);
    } else if (widget.selectedCategory != null) {
      selectedCategories = [widget.selectedCategory!.categoryPk];
    }
  }

  //find the selected category using selectedCategory
  @override
  Widget build(BuildContext context) {
    bool dragEnabled = widget.selectedIncome == null &&
        widget.categoryFks == null &&
        widget.hideCategoryFks == null &&
        widget.allowRearrange == true;

    _ensureCategoriesStream();

    return StreamBuilder<List<TransactionCategory>>(
      stream: _categoriesStream,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _lastCategories = snapshot.data;
        }
        final List<TransactionCategory>? categories =
            snapshot.data ?? _lastCategories;

        if (snapshot.hasError && categories == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Center(
              child: TextFont(
                text: "error".tr(),
                fontSize: 14,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (categories != null) {
          if (widget.horizontalList) {
            List<Widget> children = [];
            for (TransactionCategory category in categories) {
              if (widget.categoryFks != null &&
                  !widget.categoryFks!.contains(category.categoryPk)) {
                continue;
              } else if (widget.hideCategoryFks != null &&
                  widget.hideCategoryFks!.contains(category.categoryPk)) {
                continue;
              }

              children.add(AnimatedScale(
                key: ValueKey(category.categoryPk.toString()),
                duration: Duration(milliseconds: 1500),
                curve: Curves.elasticOut,
                scale: widget.scaleWhenSelected == true &&
                        selectedCategories.contains(category.categoryPk) ==
                            false
                    ? 0.86
                    : 1,
                child: Builder(builder: (context) {
                  return AnimatedOpacity(
                    duration: Duration(milliseconds: 500),
                    opacity: widget.fadeOutWhenSelected == true &&
                            selectedCategories.contains(category.categoryPk)
                        ? 0.3
                        : 1,
                    child: CategoryIcon(
                      enableTooltip: category.name.length > 10,
                      category: category,
                      categoryPk: category.categoryPk,
                      size: context.maybePro != null ? 24 : 42,
                      sizePadding: context.maybePro != null ? 30 : 28,
                      borderRadius: context.maybePro != null ? 16 : 18,
                      correctionEmojiPaddingBottom: 5,
                      label: widget.labelIcon,
                      onTap: () {
                        if (widget.nextWithCategory != null) {
                          widget.nextWithCategory!(category);
                        }
                        if (widget.setSelectedCategory != null) {
                          widget.setSelectedCategory!(category);
                          setState(() {
                            selectedCategories = [];
                            selectedCategories.add(category.categoryPk);
                          });
                          Future.delayed(Duration(milliseconds: 70), () {
                            if (widget.popRoute) popRoute(context, category);
                            if (widget.next != null) {
                              widget.next!();
                            }
                          });
                        } else if (widget.setSelectedCategories != null) {
                          // print(selectedCategories);
                          if (selectedCategories
                              .contains(category.categoryPk)) {
                            setState(() {
                              selectedCategories.remove(category.categoryPk);
                            });
                            widget.setSelectedCategories!(selectedCategories);
                          } else {
                            setState(() {
                              selectedCategories.add(category.categoryPk);
                            });
                            widget.setSelectedCategories!(selectedCategories);
                          }
                        }
                      },
                      outline: selectedCategories.contains(category.categoryPk),
                    ),
                  );
                }),
              ));
            }
            return IgnorePointer(
              ignoring: children.length <= 0,
              child: AnimatedSizeSwitcher(
                child: Container(
                  key: ValueKey(children.length <= 0),
                  height: children.length <= 0
                      ? 0
                      : widget.horizontalListViewHeight,
                  child: ListView(
                    addAutomaticKeepAlives: true,
                    clipBehavior: Clip.none,
                    scrollDirection: Axis.horizontal,
                    padding: widget.listPadding,
                    children: [
                      if (widget.showSelectedAllCategoriesIfNoneSelected)
                        SelectedCategoryHorizontalExtraButton(
                          label: "all".tr(),
                          onTap: () {
                            if (widget.setSelectedCategories != null) {
                              widget.setSelectedCategories!(null);
                            }
                            setState(() {
                              selectedCategories = [];
                            });
                          },
                          isOutlined: widget.forceSelectAllToFalse == true
                              ? false
                              : selectedCategories.isEmpty,
                          icon: context.maybePro != null
                              ? LucideIcons.layoutGrid
                              : (appStateSettings["outlinedIcons"]
                                  ? Icons.category_outlined
                                  : Icons.category_rounded),
                        ),
                      if (widget.header != null) ...widget.header!,
                      ...children,
                      widget.addButton == false
                          ? SizedBox.shrink()
                          : Padding(
                              key: ValueKey(2),
                              padding: const EdgeInsetsDirectional.only(
                                bottom: 21,
                                top: 8,
                              ),
                              child: AddButton(
                                onTap: () {},
                                margin: EdgeInsetsDirectional.symmetric(
                                    horizontal: 7),
                                openPage: AddCategoryPage(
                                    routesToPopAfterDelete:
                                        RoutesToPopAfterDelete.None,
                                    mainCategoryPkWhenSubCategory:
                                        widget.mainCategoryPks?[0],
                                    initiallyIsExpense:
                                        widget.selectedIncome != true),
                                width: 70,
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            );
          }
          final double sheetWidth = getWidthBottomSheet(context);
          final double size = (sheetWidth <= 400
                  ? (sheetWidth - 20) / 4 - 50
                  : 45.0)
              .clamp(28.0, 56.0);
          final int crossAxisCount = (sheetWidth <= 400
                  ? 4
                  : (sheetWidth ~/ size ~/ 2.1))
              .clamp(3, 8);
          List<Widget> categoryIcons = [];
          for (TransactionCategory category in categories) {
            if (widget.categoryFks != null &&
                !widget.categoryFks!.contains(category.categoryPk)) {
              continue;
            } else if (widget.hideCategoryFks != null &&
                widget.hideCategoryFks!.contains(category.categoryPk)) {
              continue;
            }
            categoryIcons.add(
              AnimatedScale(
                key: ValueKey(category.categoryPk),
                duration: Duration(milliseconds: 1500),
                curve: Curves.elasticOut,
                scale: widget.scaleWhenSelected == true &&
                        selectedCategories.contains(category.categoryPk) ==
                            false
                    ? 0.86
                    : 1,
                child: AnimatedOpacity(
                  duration: Duration(milliseconds: 500),
                  opacity: widget.fadeOutWhenSelected == true &&
                          selectedCategories.contains(category.categoryPk)
                      ? 0.3
                      : 1,
                  child: CategoryIcon(
                    enableTooltip: category.name.length > 10,
                    canEditByLongPress: dragEnabled == false,
                    category: category,
                    categoryPk: category.categoryPk,
                    size: context.maybePro != null ? (size * 0.68).clamp(22.0, 28.0) : size,
                    sizePadding: context.maybePro != null ? 30 : 24,
                    margin: EdgeInsetsDirectional.zero,
                    label: widget.labelIcon,
                    onTap: () {
                      if (widget.nextWithCategory != null) {
                        widget.nextWithCategory!(category);
                      }
                      if (widget.setSelectedCategory != null) {
                        widget.setSelectedCategory!(category);
                        setState(() {
                          selectedCategories = [];
                          selectedCategories.add(category.categoryPk);
                        });
                        Future.delayed(Duration(milliseconds: 70), () {
                          if (widget.popRoute) popRoute(context, category);
                          if (widget.next != null) {
                            widget.next!();
                          }
                        });
                      } else if (widget.setSelectedCategories != null) {
                        if (selectedCategories.contains(category.categoryPk)) {
                          setState(() {
                            selectedCategories.remove(category.categoryPk);
                          });
                          widget.setSelectedCategories!(selectedCategories);
                        } else {
                          setState(() {
                            selectedCategories.add(category.categoryPk);
                          });
                          widget.setSelectedCategories!(selectedCategories);
                        }
                      }
                    },
                    outline: selectedCategories.contains(category.categoryPk),
                  ),
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsetsDirectional.only(
                bottom: 8.0, start: 10, end: 10),
            child: Column(
              children: [
                AnimatedSizeSwitcher(
                  sizeDuration: Duration(milliseconds: 250),
                  switcherDuration: Duration(milliseconds: 150),
                  child: ReorderableGridView.count(
                    key: ValueKey(categories.length),
                    dragEnabled: dragEnabled,
                    dragWidgetBuilder: (index, child) {
                      return Opacity(opacity: 0.5, child: child);
                    },
                    placeholderBuilder: (dropIndex, dropInddex, dragWidget) {
                      return Opacity(
                        opacity: 0.2,
                        child: dragWidget,
                      );
                    },
                    childAspectRatio: 0.96,
                    padding: EdgeInsetsDirectional.only(top: 5),
                    primary: false,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 0,
                    mainAxisSpacing: 5,
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    children: categoryIcons,
                    header: widget.header ?? [],
                    footer: [
                      if (widget.addButton != false)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                              start: 7.5, end: 7.5),
                          child: Column(
                            children: [
                              LayoutBuilder(
                                builder: (context, BoxConstraints constraints) {
                                  return AddButton(
                                    onTap: () {},
                                    height: constraints.maxWidth < 70
                                        ? constraints.maxWidth
                                        : 70,
                                    width: constraints.maxWidth < 70
                                        ? constraints.maxWidth
                                        : 70,
                                    openPage: AddCategoryPage(
                                      routesToPopAfterDelete:
                                          RoutesToPopAfterDelete.None,
                                      mainCategoryPkWhenSubCategory:
                                          widget.mainCategoryPks?[0],
                                      initiallyIsExpense:
                                          widget.selectedIncome != true,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                    ],
                    onReorder: (_intPrevious, _intNew) async {
                      TransactionCategory oldCategory =
                          categories[_intPrevious];

                      if (_intNew > _intPrevious) {
                        await database.moveCategory(
                            oldCategory.categoryPk, _intNew, oldCategory.order);
                      } else {
                        await database.moveCategory(
                            oldCategory.categoryPk, _intNew, oldCategory.order);
                      }
                      return true;
                    },
                    onDragStart: (_) {
                      database.fixOrderCategories();
                      HapticService.instance.play(Haptic.press);
                    },
                  ),
                ),
                // Center(
                //   child: Wrap(
                //     alignment: WrapAlignment.center,
                //     children: [
                //       ...snapshot.data!
                //           .asMap()
                //           .map(
                //             (index, category) => MapEntry(
                //               index,
                //               CategoryIcon(
                //                 categoryPk: category.categoryPk,
                //                 size: size,
                //                 label: true,
                //                 onTap: () {
                //                   if (widget.setSelectedCategory != null) {
                //                     widget.setSelectedCategory!(category);
                //                     setState(() {
                //                       selectedCategories = [];
                //                       selectedCategories
                //                           .add(category.categoryPk);
                //                     });
                //                     Future.delayed(Duration(milliseconds: 70),
                //                         () {
                //                       if (widget.popRoute)
                //                         popRoute(context);
                //                       if (widget.next != null) {
                //                         widget.next!();
                //                       }
                //                     });
                //                   } else if (widget.setSelectedCategories !=
                //                       null) {
                //                     if (selectedCategories
                //                         .contains(category.categoryPk)) {
                //                       setState(() {
                //                         selectedCategories
                //                             .remove(category.categoryPk);
                //                       });
                //                       widget.setSelectedCategories!(
                //                           selectedCategories);
                //                     } else {
                //                       setState(() {
                //                         selectedCategories
                //                             .add(category.categoryPk);
                //                       });
                //                       widget.setSelectedCategories!(
                //                           selectedCategories);
                //                     }
                //                   }
                //                 },
                //                 outline: selectedCategories
                //                     .contains(category.categoryPk),
                //               ),
                //             ),
                //           )
                //           .values
                //           .toList(),
                //       Padding(
                //         key: ValueKey(2),
                //         padding: const EdgeInsetsDirectional.only(
                //           top: 8,
                //           end: 8,
                //           start: 8,
                //         ),
                //         child: AddButton(
                //           onTap: () {},
                //           padding: EdgeInsetsDirectional.zero,
                //           openPage: AddCategoryPage(
                //           ),
                //           width: size + 20,
                //           height: size + 20,
                //         ),
                //       ),
                //     ],
                //   ),
                // ),
                if (widget.nextLabel != null)
                  Column(
                    children: [
                      Container(height: 15),
                      AnimatedSwitcher(
                        duration: Duration(milliseconds: 500),
                        child: selectedCategories.length > 0
                            ? Button(
                                key: Key("addSuccess"),
                                label: widget.nextLabel ?? "",
                                width: MediaQuery.sizeOf(context).width,
                                onTap: () {
                                  if (widget.next != null) {
                                    widget.next!();
                                  }
                                },
                              )
                            : Button(
                                key: Key("addNoSuccess"),
                                label: widget.nextLabel ?? "",
                                width: MediaQuery.sizeOf(context).width,
                                onTap: () {},
                                color: Colors.grey,
                              ),
                      )
                    ],
                  )
              ],
            ),
          );
        } else {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ),
          );
        }
      },
    );
  }
}

class SelectedCategoryHorizontalExtraButton extends StatelessWidget {
  const SelectedCategoryHorizontalExtraButton(
      {required this.label,
      required this.onTap,
      required this.isOutlined,
      required this.icon,
      super.key});
  final String label;
  final VoidCallback onTap;
  final bool isOutlined;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final double boxSize = pro != null ? 54 : 70;
    final double iconSize = pro != null ? 24 : 35;
    final double radius = pro != null ? 16 : 18;
    return Padding(
      key: ValueKey(1),
      padding: EdgeInsetsDirectional.only(
        top: 6,
        start: 6,
        end: 6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tappable(
            color: pro != null
                ? (pro.isDark ? pro.brandLimeSoft : pro.bgElevated)
                : Theme.of(context).colorScheme.secondaryContainer,
            onTap: onTap,
            borderRadius: radius,
            child: AnimatedContainer(
              duration: Duration(milliseconds: 220),
              decoration: isOutlined
                  ? BoxDecoration(
                      border: Border.all(
                        color: pro != null
                            ? proIconColor(context)
                            : dynamicPastel(
                                context, Theme.of(context).colorScheme.primary,
                                amountLight: 0.5, amountDark: 0.4, inverse: true),
                        width: pro != null ? 2.0 : 3,
                      ),
                      borderRadius:
                          BorderRadiusDirectional.all(Radius.circular(radius)),
                    )
                  : BoxDecoration(
                      border: Border.all(
                        color: pro != null ? pro.borderSubtle : Colors.transparent,
                        width: pro != null ? 1.0 : 0,
                      ),
                      borderRadius:
                          BorderRadiusDirectional.all(Radius.circular(radius)),
                    ),
              width: boxSize,
              height: boxSize,
              child: Center(
                child: Icon(
                  icon,
                  size: iconSize,
                  color: pro != null ? proIconColor(context) : null,
                ),
              ),
            ),
          ),
          Container(
            margin: EdgeInsetsDirectional.only(top: 4),
            width: boxSize + 6,
            child: Center(
              child: TextFont(
                textAlign: TextAlign.center,
                text: label,
                fontSize: 10.5,
                maxLines: 1,
                fontWeight: isOutlined ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          )
        ],
      ),
    );
  }
}

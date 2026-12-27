import 'dart:io';

import 'package:budget/core/theme/ez_icon.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_entry.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/ratingPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/struct/iconObjects.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide TextInput;

// Future<List<String>> getCategoryImages() async {
//   final manifestContent = await rootBundle.loadString('AssetManifest.json');

//   final Map<String, dynamic> manifestMap = json.decode(manifestContent);

//   final List<String> imagePaths = manifestMap.keys
//       .where((String key) => key.contains('categories/'))
//       .where((String key) => key.contains('.png'))
//       .toList();

//   return imagePaths;
// }

class SelectCategoryImage extends StatefulWidget {
  SelectCategoryImage({
    Key? key,
    required this.setSelectedImage,
    this.selectedImage,
    required this.setSelectedTitle,
    required this.setSelectedEmoji,
    this.next,
  }) : super(key: key);

  final Function(String?) setSelectedImage;
  final String? selectedImage;
  final Function(String?) setSelectedTitle;
  final Function(String?) setSelectedEmoji;
  final VoidCallback? next;

  @override
  _SelectCategoryImageState createState() => _SelectCategoryImageState();
}

class _SelectCategoryImageState extends State<SelectCategoryImage> {
  String? selectedImage;
  String searchTerm = "";
  bool isEmoji = false;
  bool showLegacyIllustrations = false;
  String? selectedGroupKey; // null means "All"

  @override
  void initState() {
    super.initState();
    if (widget.selectedImage != null) {
      final String cleaned =
          widget.selectedImage!.replaceAll("assets/categories/", "").trim();
      if (cleaned.isNotEmpty && cleaned != "null") {
        selectedImage = cleaned;
      }
    }
  }

  void openEmojiSelectorPopup() {
    openBottomSheet(
      context,
      popupWithKeyboard: true,
      PopupFramework(
        title: "enter-emoji".tr(),
        child: SelectText(
          buttonLabel: null,
          icon: Icons.emoji_emotions_rounded,
          setSelectedText: (value) {
            widget.setSelectedEmoji(value);
          },
          popContextWhenSet: true,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(
                r'(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\ud000-\udfff]|\ud83d[\ud000-\udfff]|\ud83e[\ud000-\udfff])'))
          ],
          placeholder: "enter-emoji-placeholder".tr() + " 😀...",
          autoFocus: true,
        ),
      ),
    );
  }

  void _selectVectorIcon(CategoryVectorIcon item) {
    widget.setSelectedImage(item.storageName);
    setState(() {
      selectedImage = item.storageName;
    });
    Future.delayed(Duration(milliseconds: 70), () {
      popRoute(context);
      if (widget.next != null) {
        widget.next!();
      }
    });
  }

  Widget _buildModeToggle(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.all(4),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withOpacity(0.55),
        borderRadius: BorderRadiusDirectional.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeToggleTab(
              label: "icons.tab-vector".tr(),
              icon: Icons.grid_view_rounded,
              selected: !showLegacyIllustrations,
              onTap: () {
                if (showLegacyIllustrations) {
                  setState(() {
                    showLegacyIllustrations = false;
                  });
                }
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeToggleTab(
              label: "icons.tab-illustrations".tr(),
              icon: Icons.image_rounded,
              selected: showLegacyIllustrations,
              onTap: () {
                if (!showLegacyIllustrations) {
                  setState(() {
                    showLegacyIllustrations = true;
                  });
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupChips(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _GroupFilterChip(
            label: "icons.group-all".tr(),
            icon: Icons.apps_rounded,
            selected: selectedGroupKey == null,
            colors: colors,
            onTap: () {
              setState(() {
                selectedGroupKey = null;
              });
            },
          ),
          for (final CategoryVectorIconGroup group in kCategoryVectorIconGroups)
            _GroupFilterChip(
              label: group.labelKey.tr(),
              icon: group.icon,
              selected: selectedGroupKey == group.labelKey,
              colors: colors,
              onTap: () {
                setState(() {
                  selectedGroupKey =
                      selectedGroupKey == group.labelKey ? null : group.labelKey;
                });
              },
            ),
        ],
      ),
    );
  }

  Widget _buildVectorIconTile(BuildContext context, CategoryVectorIcon item) {
    final bool isSelected = selectedImage == item.storageName;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsetsDirectional.all(4),
      height: 52,
      width: 52,
      decoration: BoxDecoration(
        color: isSelected
            ? colors.primaryContainer
            : colors.secondaryContainer.withOpacity(0.45),
        borderRadius: BorderRadiusDirectional.circular(15),
        border: Border.all(
          color: isSelected ? colors.primary : Colors.transparent,
          width: isSelected ? 2 : 0,
        ),
      ),
      child: Tappable(
        color: Colors.transparent,
        borderRadius: 14,
        onTap: () => _selectVectorIcon(item),
        child: Center(
          child: EzCategoryGraphic(
            iconName: item.storageName,
            size: 24,
            color: isSelected
                ? colors.primary
                : colors.onSecondaryContainer.withOpacity(0.9),
          ),
        ),
      ),
    );
  }

  Widget _buildVectorIconsBody(BuildContext context) {
    final bool hasSearch = searchTerm.trim().isNotEmpty;
    final List<CategoryVectorIcon> filtered = kCategoryVectorIcons.where((item) {
      if (selectedGroupKey != null && item.groupKey != selectedGroupKey) {
        return false;
      }
      if (hasSearch) {
        return matchesVectorIconSearch(item, searchTerm);
      }
      return true;
    }).toList();

    if (filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 28),
        child: Column(
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 36,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withOpacity(0.6),
            ),
            const SizedBox(height: 8),
            TextFont(
              text: "icons.no-results".tr(),
              fontSize: 14,
              textAlign: TextAlign.center,
              textColor: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withOpacity(0.8),
            ),
          ],
        ),
      );
    }

    // Grouped view when showing all icons without a search query
    if (!hasSearch && selectedGroupKey == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final CategoryVectorIconGroup group in kCategoryVectorIconGroups)
            Builder(builder: (context) {
              final List<CategoryVectorIcon> groupItems = filtered
                  .where((item) => item.groupKey == group.labelKey)
                  .toList();
              if (groupItems.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                          start: 4, bottom: 6, top: 2),
                      child: Row(
                        children: [
                          Icon(
                            group.icon,
                            size: 16,
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withOpacity(0.85),
                          ),
                          const SizedBox(width: 6),
                          TextFont(
                            text: group.labelKey.tr(),
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            textColor: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withOpacity(0.8),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.start,
                      children: [
                        for (final CategoryVectorIcon item in groupItems)
                          _buildVectorIconTile(context, item),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      );
    }

    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (final CategoryVectorIcon item in filtered)
            _buildVectorIconTile(context, item),
        ],
      ),
    );
  }

  Widget _buildLegacyIllustrationsBody(BuildContext context) {
    final ActiveIconPackState pack = AssetPackRuntime.activeIconPack.value;
    if (!(pack.isActive && pack.style == 'images')) {
      final ColorScheme colors = Theme.of(context).colorScheme;
      return Container(
        margin: const EdgeInsetsDirectional.symmetric(vertical: 12),
        padding: const EdgeInsetsDirectional.all(18),
        decoration: BoxDecoration(
          color: colors.secondaryContainer.withOpacity(0.35),
          borderRadius: BorderRadiusDirectional.circular(16),
          border: Border.all(
            color: colors.outlineVariant.withOpacity(0.6),
            width: 0.75,
          ),
        ),
        child: Column(
          children: [
            Icon(
              EzLucide.palette,
              size: 32,
              color: colors.primary,
            ),
            const SizedBox(height: 10),
            TextFont(
              text: "Bộ 277 icon màu cổ điển",
              fontSize: 15,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            TextFont(
              text:
                  "Cài đặt và bật gói \"Icon Danh Mục Màu Cổ Điển\" trong Kho Tiện Ích để sử dụng toàn bộ icon màu sắc.",
              fontSize: 13,
              maxLines: 4,
              textAlign: TextAlign.center,
              textColor: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 14),
            Button(
              label: "Mở Kho Tiện Ích",
              onTap: () {
                popRoute(context);
                pushRoute(
                  context,
                  const PluginsHubPage(
                    initialTab: 1,
                    initialCategory: PluginStoreCategory.iconPack,
                  ),
                );
              },
            ),
          ],
        ),
      );
    }

    final String normalizedQuery = normalizeVietnameseText(searchTerm);
    final List<IconForCategory> matched = iconObjects.where((image) {
      if (normalizedQuery.isEmpty) return true;
      for (final String tag in image.tags) {
        if (normalizeVietnameseText(tag).contains(normalizedQuery)) {
          return true;
        }
      }
      if (image.mostLikelyCategoryName != null &&
          normalizeVietnameseText(image.mostLikelyCategoryName!)
              .contains(normalizedQuery)) {
        return true;
      }
      return false;
    }).toList();

    if (matched.isEmpty) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 28),
        child: TextFont(
          text: "icons.no-results".tr(),
          fontSize: 14,
          textAlign: TextAlign.center,
          textColor: Theme.of(context)
              .colorScheme
              .onSurfaceVariant
              .withOpacity(0.8),
        ),
      );
    }

    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        children: matched.map((IconForCategory image) {
          return ImageIcon(
            sizePadding: 8,
            margin: const EdgeInsetsDirectional.all(5),
            color: Colors.transparent,
            size: 55,
            iconPath: "assets/categories/" + image.icon,
            onTap: () {
              widget.setSelectedImage(image.icon);
              if (context.locale.toString() == "en") {
                widget.setSelectedTitle(image.mostLikelyCategoryName);
              }
              setState(() {
                selectedImage = image.icon;
              });
              Future.delayed(const Duration(milliseconds: 70), () {
                popRoute(context);
                if (widget.next != null) {
                  widget.next!();
                }
              });
            },
            outline: selectedImage == image.icon,
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: TextInput(
                  labelText: "icons.search-placeholder".tr(),
                  icon: Icons.search_rounded,
                  onSubmitted: (value) {},
                  onChanged: (value) {
                    setState(() {
                      searchTerm = value.trim();
                    });
                    bottomSheetControllerGlobal.snapToExtent(0);
                  },
                  padding: EdgeInsetsDirectional.zero,
                  autoFocus: kIsWeb,
                ),
              ),
              const SizedBox(width: 10),
              ButtonIcon(
                onTap: () {
                  popRoute(context);
                  openEmojiSelectorPopup();
                },
                icon: Icons.emoji_emotions_rounded,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildModeToggle(context),
          if (!showLegacyIllustrations) ...[
            const SizedBox(height: 10),
            _buildGroupChips(context),
          ],
          const SizedBox(height: 10),
          showLegacyIllustrations
              ? _buildLegacyIllustrationsBody(context)
              : _buildVectorIconsBody(context),
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 10.0),
            child: UseEmoji(onTap: () {
              popRoute(context);
              openEmojiSelectorPopup();
            }),
          ),
        ],
      ),
    );
  }
}

class _ModeToggleTab extends StatelessWidget {
  const _ModeToggleTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? colors.primary : Colors.transparent,
        borderRadius: BorderRadiusDirectional.circular(11),
      ),
      child: Tappable(
        color: Colors.transparent,
        borderRadius: 11,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10, vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected
                    ? colors.onPrimary
                    : colors.onSecondaryContainer.withOpacity(0.8),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: TextFont(
                  text: label,
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  maxLines: 1,
                  textColor: selected
                      ? colors.onPrimary
                      : colors.onSecondaryContainer.withOpacity(0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupFilterChip extends StatelessWidget {
  const _GroupFilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final ColorScheme colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected
              ? colors.primaryContainer
              : colors.secondaryContainer.withOpacity(0.45),
          borderRadius: BorderRadiusDirectional.circular(20),
          border: Border.all(
            color: selected ? colors.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Tappable(
          color: Colors.transparent,
          borderRadius: 20,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 11, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected
                      ? colors.primary
                      : colors.onSecondaryContainer.withOpacity(0.75),
                ),
                const SizedBox(width: 5),
                TextFont(
                  text: label,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  textColor: selected
                      ? colors.onPrimaryContainer
                      : colors.onSecondaryContainer.withOpacity(0.9),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class UseEmoji extends StatelessWidget {
  const UseEmoji({required this.onTap, super.key});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      color: Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.7),
      borderRadius: 15,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
            start: 15, end: 10, top: 12, bottom: 12),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Icon(
                Icons.emoji_emotions_rounded,
                color: Theme.of(context).colorScheme.secondary,
                size: 31,
              ),
            ),
            Expanded(
              child: TextFont(
                textColor: Theme.of(context).colorScheme.onSecondaryContainer,
                text: "use-emoji-details".tr(),
                maxLines: 5,
                fontSize: 14,
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 25,
            ),
          ],
        ),
      ),
    );
  }
}

class SuggestIcon extends StatelessWidget {
  const SuggestIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: () {
        openBottomSheet(
          context,
          SuggestIconPopup(),
          popupWithKeyboard: true,
          reAssignBottomSheetControllerGlobal: false,
          useCustomController: true,
        );
      },
      color: Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.7),
      borderRadius: 15,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
            start: 15, end: 10, top: 12, bottom: 12),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Icon(
                Icons.reviews_rounded,
                color: Theme.of(context).colorScheme.secondary,
                size: 31,
              ),
            ),
            Expanded(
              child: TextFont(
                textColor: Theme.of(context).colorScheme.onSecondaryContainer,
                text: "icon-suggestion-details".tr(),
                maxLines: 5,
                fontSize: 14,
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 25,
            ),
          ],
        ),
      ),
    );
  }
}

class SuggestIconPopup extends StatefulWidget {
  const SuggestIconPopup({super.key});

  @override
  State<SuggestIconPopup> createState() => _SuggestIconPopupState();
}

class _SuggestIconPopupState extends State<SuggestIconPopup> {
  TextEditingController _feedbackController = TextEditingController();

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: "suggest-icon".tr(),
      child: Column(
        children: [
          TextInput(
            labelText: "suggestion".tr(),
            keyboardType: TextInputType.multiline,
            maxLines: null,
            minLines: 3,
            padding: EdgeInsetsDirectional.zero,
            controller: _feedbackController,
            onChanged: (value) {
              setState(() {});
            },
          ),
          SizedBox(height: 10),
          Opacity(
            opacity: 0.4,
            child: TextFont(
              text: "icon-suggestion-privacy".tr(),
              textAlign: TextAlign.center,
              fontSize: 12,
              maxLines: 5,
            ),
          ),
          SizedBox(height: 15),
          Button(
            label: "submit".tr(),
            onTap: () async {
              shareFeedback(_feedbackController.text, "icon");
              popRoute(context);
            },
            disabled: _feedbackController.text == "",
          )
        ],
      ),
    );
  }
}

class ImageIcon extends StatelessWidget {
  ImageIcon({
    Key? key,
    required this.color,
    required this.size,
    this.onTap,
    this.margin,
    this.sizePadding = 20,
    this.outline = false,
    this.iconPath,
  }) : super(key: key);

  final Color color;
  final double size;
  final VoidCallback? onTap;
  final EdgeInsetsDirectional? margin;
  final double sizePadding;
  final bool outline;
  final String? iconPath;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Duration(milliseconds: 250),
      margin: margin ??
          EdgeInsetsDirectional.only(start: 8, end: 8, top: 8, bottom: 8),
      height: size,
      width: size,
      decoration: outline
          ? BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                width: 2,
              ),
              borderRadius: BorderRadiusDirectional.all(Radius.circular(500)),
            )
          : BoxDecoration(
              border: Border.all(
                color: color,
                width: 0,
              ),
              borderRadius: BorderRadiusDirectional.all(Radius.circular(500)),
            ),
      child: Tappable(
        color: color,
        onTap: onTap,
        borderRadius: 500,
        child: Padding(
          padding: EdgeInsetsDirectional.all(sizePadding),
          child: Builder(
            builder: (ctx) {
              final File? file = AssetPackRuntime.activeIconPack.value
                  .resolveImageFile(iconPath ?? "");
              if (file != null) {
                return Image.file(
                  file,
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => Icon(
                    EzLucide.layoutGrid,
                    size: size * 0.5,
                    color: Theme.of(ctx).colorScheme.onSecondaryContainer,
                  ),
                );
              }
              return Icon(
                EzLucide.layoutGrid,
                size: size * 0.5,
                color: Theme.of(ctx).colorScheme.onSecondaryContainer,
              );
            },
          ),
        ),
      ),
    );
  }
}

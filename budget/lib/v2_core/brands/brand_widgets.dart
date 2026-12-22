import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:budget/core/haptics/haptic_service.dart';

/// Displays a crisp rounded brand logo from bundled vnlogos WebP assets.
class BrandIconWidget extends StatelessWidget {
  final String brandId;
  final double size;
  final double? borderRadius;
  final double padding;
  final bool showBorder;

  const BrandIconWidget({
    super.key,
    required this.brandId,
    this.size = 24,
    this.borderRadius,
    this.padding = 2.5,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final item = BrandCatalogService.instance.byId(brandId);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = borderRadius ?? (size * 0.28);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: showBorder
            ? Border.all(
                color: isDark
                    ? Colors.white.withOpacity(0.18)
                    : Colors.black.withOpacity(0.08),
                width: 0.75,
              )
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(padding),
      child: Image.asset(
        item?.assetPath ?? 'assets/brands/img/$brandId.webp',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => Center(
          child: Text(
            (item?.name ?? brandId).isNotEmpty
                ? (item?.name ?? brandId).substring(0, 1).toUpperCase()
                : '?',
            style: TextStyle(
              fontSize: size * 0.45,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact inline pill showing a brand icon + name (used in transaction rows & editors).
class BrandBadgePill extends StatelessWidget {
  final String brandId;
  final double iconSize;
  final double fontSize;
  final bool showName;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  const BrandBadgePill({
    super.key,
    required this.brandId,
    this.iconSize = 18,
    this.fontSize = 12,
    this.showName = true,
    this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final item = BrandCatalogService.instance.byId(brandId);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = item?.name ?? brandId;

    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: showName ? 7 : 3,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.09)
            : Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.14)
              : Colors.black.withOpacity(0.08),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandIconWidget(
            brandId: brandId,
            size: iconSize,
            borderRadius: iconSize * 0.3,
            padding: 1.5,
            showBorder: false,
          ),
          if (showName) ...[
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white.withOpacity(0.92) : Colors.black87,
              ),
            ),
          ],
          if (onClear != null) ...[
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onClear,
              behavior: HitTestBehavior.opaque,
              child: Icon(
                Icons.close_rounded,
                size: fontSize + 2,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, child: content);
  }
}

/// Real-time horizontal suggestion strip shown below wallet/title/note inputs.
class BrandSuggestionStrip extends StatelessWidget {
  final String queryText;
  final String? selectedBrandId;
  final bool preferBanks;
  final ValueChanged<BrandItem> onSelect;
  final VoidCallback? onClear;
  final VoidCallback? onOpenPicker;
  final EdgeInsetsGeometry padding;

  const BrandSuggestionStrip({
    super.key,
    required this.queryText,
    required this.onSelect,
    this.selectedBrandId,
    this.preferBanks = false,
    this.onClear,
    this.onOpenPicker,
    this.padding = const EdgeInsets.symmetric(vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: BrandCatalogService.instance.ensureLoaded(),
      builder: (context, _) {
        final suggestions = BrandCatalogService.instance.suggestForText(
          queryText,
          preferBanks: preferBanks,
          limit: 8,
        );
        final selectedItem = BrandCatalogService.instance.byId(selectedBrandId);
        final hasContent =
            suggestions.isNotEmpty || selectedItem != null || onOpenPicker != null;
        if (!hasContent) return const SizedBox.shrink();

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final primary = Theme.of(context).colorScheme.primary;

        return Padding(
          padding: padding,
          child: SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (selectedItem != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: BrandBadgePill(
                      brandId: selectedItem.id,
                      iconSize: 20,
                      fontSize: 12.5,
                      onTap: onOpenPicker,
                      onClear: onClear,
                    ),
                  ),
                ],
                for (final brand in suggestions)
                  if (brand.id != selectedBrandId)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () {
                            HapticService.instance.play(Haptic.select);
                            onSelect(brand);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withOpacity(0.08)
                                  : primary.withOpacity(0.07),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withOpacity(0.14)
                                    : primary.withOpacity(0.22),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                BrandIconWidget(
                                  brandId: brand.id,
                                  size: 20,
                                  borderRadius: 6,
                                  padding: 1.5,
                                  showBorder: false,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  brand.name,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white.withOpacity(0.92)
                                        : Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                if (onOpenPicker != null)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: onOpenPicker,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.06)
                              : Colors.black.withOpacity(0.045),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withOpacity(0.14)
                                : Colors.black.withOpacity(0.1),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.storefront_rounded,
                              size: 16,
                              color: isDark ? Colors.white70 : Colors.black54,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              () {
                                final isVi = isVietnameseLocale(context);
                                if (selectedItem == null) {
                                  return isVi ? 'Thương hiệu' : 'Brand';
                                }
                                return isVi ? 'Đổi thương hiệu' : 'Change brand';
                              }(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Sentinel result returned when user taps "Remove brand" in the picker sheet.
const String kBrandPickerCleared = '__BRAND_CLEARED__';

/// Opens a full searchable bottom sheet to browse and pick any Vietnamese bank or brand.
/// Returns:
/// - `BrandItem` when user selects a brand
/// - `kBrandPickerCleared` when user clears the current brand
/// - `null` when dismissed without changes
Future<Object?> showBrandPickerSheet(
  BuildContext context, {
  String? initialBrandId,
  bool preferBanks = false,
  String? initialQuery,
  String? initialCategory,
}) async {
  await BrandCatalogService.instance.ensureLoaded();
  if (!context.mounted) return null;

  return showModalBottomSheet<Object?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return _BrandPickerSheet(
        initialBrandId: initialBrandId,
        preferBanks: preferBanks,
        initialQuery: initialQuery,
        initialCategory: initialCategory,
      );
    },
  );
}

class _BrandPickerSheet extends StatefulWidget {
  final String? initialBrandId;
  final bool preferBanks;
  final String? initialQuery;
  final String? initialCategory;

  const _BrandPickerSheet({
    this.initialBrandId,
    required this.preferBanks,
    this.initialQuery,
    this.initialCategory,
  });

  @override
  State<_BrandPickerSheet> createState() => _BrandPickerSheetState();
}

class _BrandPickerSheetState extends State<_BrandPickerSheet> {
  late final TextEditingController _searchCtrl;
  String? _selectedCategory;

  static const Map<String, String> _categoryLabelsVi = {
    'Banks': 'Ngân hàng',
    'E-wallets': 'Ví điện tử',
    'Convenience': 'Tiện lợi',
    'Coffee & tea': 'Cà phê & Trà',
    'Coffee & fast food': 'Cafe & Fastfood',
    'Fast food': 'Đồ ăn nhanh',
    'Food & drinks': 'Ăn uống',
    'Supermarkets': 'Siêu thị',
    'E-commerce': 'TMĐT',
    'Ride-hailing': 'Đặt xe',
    'Delivery & logistics': 'Giao hàng',
    'Fuel & travel': 'Xăng & Du lịch',
    'Telecom': 'Viễn thông',
    'Restaurants': 'Nhà hàng',
    'Hotpot & BBQ': 'Lẩu & Nướng',
    'Pharmacy & beauty': 'Nhà thuốc & Làm đẹp',
    'Entertainment': 'Giải trí',
    'Electronics & retail': 'Điện máy',
    'Fashion': 'Thời trang',
    'Securities': 'Chứng khoán',
    'Insurance': 'Bảo hiểm',
    'Health': 'Y tế',
    'Software & apps': 'Ứng dụng',
  };

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery ?? '');
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = isVietnameseLocale(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF16181F) : Colors.white;
    final cardBg = isDark ? const Color(0xFF222531) : const Color(0xFFF4F6FA);
    final primary = Theme.of(context).colorScheme.primary;

    final results = BrandCatalogService.instance.search(
      _searchCtrl.text,
      category: _selectedCategory,
      preferBanks: widget.preferBanks,
    );
    final categories = BrandCatalogService.instance.categories;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.preferBanks
                            ? (isVi
                                ? 'Chọn ngân hàng / thương hiệu'
                                : 'Choose bank / brand')
                            : (isVi ? 'Chọn thương hiệu' : 'Choose brand'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (widget.initialBrandId != null &&
                        widget.initialBrandId!.isNotEmpty)
                      TextButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pop(kBrandPickerCleared),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: Text(isVi ? 'Bỏ chọn' : 'Clear'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: isVi
                        ? 'Tìm BIDV, Circle K, Highlands, MoMo...'
                        : 'Search BIDV, Circle K, Highlands, MoMo...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: cardBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _CategoryChip(
                      label: isVi
                          ? 'Tất cả (${BrandCatalogService.instance.allItems.length})'
                          : 'All (${BrandCatalogService.instance.allItems.length})',
                      selected: _selectedCategory == null,
                      primary: primary,
                      isDark: isDark,
                      onTap: () => setState(() => _selectedCategory = null),
                    ),
                    for (final cat in categories)
                      _CategoryChip(
                        label: isVi ? (_categoryLabelsVi[cat] ?? cat) : cat,
                        selected: _selectedCategory == cat,
                        primary: primary,
                        isDark: isDark,
                        onTap: () => setState(() => _selectedCategory = cat),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: results.isEmpty
                      ? Center(
                          child: Text(
                            isVi
                                ? 'Không tìm thấy thương hiệu phù hợp'
                                : 'No matching brands found',
                            style: TextStyle(
                              color: isDark ? Colors.white54 : Colors.black45,
                            ),
                          ),
                        )
                    : GridView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.84,
                        ),
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final brand = results[index];
                          final isSelected = brand.id == widget.initialBrandId;
                          return Material(
                            color: isSelected
                                ? primary.withOpacity(isDark ? 0.24 : 0.12)
                                : cardBg,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                HapticService.instance.play(Haptic.select);
                                Navigator.of(context).pop(brand);
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: isSelected
                                      ? Border.all(color: primary, width: 1.6)
                                      : null,
                                ),
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    BrandIconWidget(
                                      brandId: brand.id,
                                      size: 42,
                                      borderRadius: 11,
                                      padding: 4,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      brand.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11,
                                        height: 1.15,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color primary;
  final bool isDark;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.primary,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? primary
                : (isDark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.black.withOpacity(0.06)),
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected
                  ? (primary.computeLuminance() > 0.5
                      ? const Color(0xFF0A0B0D)
                      : Colors.white)
                  : (isDark ? Colors.white70 : Colors.black87),
            ),
          ),
        ),
      ),
    );
  }
}

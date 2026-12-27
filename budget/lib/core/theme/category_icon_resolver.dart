// Path: lib/core/theme/category_icon_resolver.dart
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Dữ liệu icon đã phân giải cho toàn app.
/// Mặc định built-in 100% là **EzLucide** (nét mảnh 2D đơn sắc).
/// Khi người dùng cài & bật một gói Icon Pack plugin (ví dụ Material Symbols Rounded),
/// `AssetPackRuntime.activeIconPack` sẽ ghi đè tự động trên toàn bộ ứng dụng.
@immutable
class ResolvedCategoryIcon {
  const ResolvedCategoryIcon({
    required this.icon,
    this.fill = 0.0,
    this.weight = 400.0,
    this.fallbackInitial,
  });

  final IconData icon;
  final double fill;
  final double weight;
  final String? fallbackInitial;
}

@immutable
class SubscriptionBadge {
  const SubscriptionBadge({
    required this.icon,
    required this.bg,
    required this.fg,
  });
  final IconData icon;
  final Color bg;
  final Color fg;
}

/// Ánh xạ trung gian thống nhất cho mọi danh mục/hệ thống mà không sửa DB.
abstract final class CategoryIconResolver {
  static String _normalizeId(
    String? iconName, {
    String? categoryName,
    bool isIncome = false,
    bool isLoan = false,
    bool isGoal = false,
  }) {
    final String? cleaned =
        iconName?.trim().replaceFirst('assets/categories/', '');
    if (isVectorIconName(cleaned)) {
      return cleaned!.substring(kVectorIconPrefix.length).trim();
    }
    if (cleaned != null && cleaned.isNotEmpty) {
      if (kLucideCategoryIcons.containsKey(cleaned)) return cleaned;
      final String stem = cleaned.replaceAll('.png', '').replaceAll('-', '_');
      if (kLucideCategoryIcons.containsKey(stem)) return stem;
    }
    final String suggested = suggestVectorIconName(
      categoryName ?? cleaned,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
    );
    return suggested.startsWith(kVectorIconPrefix)
        ? suggested.substring(kVectorIconPrefix.length)
        : suggested;
  }

  /// Resolves a category icon using the active font icon-pack plugin if set,
  /// otherwise built-in monochrome `EzLucide`.
  static ResolvedCategoryIcon resolveCategory({
    required ProStyle style,
    required String? iconName,
    String? categoryName,
    bool isIncome = false,
    bool isLoan = false,
    bool isGoal = false,
  }) {
    return ResolvedCategoryIcon(
      icon: lucideCategoryIconFor(
        iconName,
        categoryName: categoryName,
        isIncome: isIncome,
        isLoan: isLoan,
        isGoal: isGoal,
      ),
    );
  }

  /// Backward-compatible alias used across CategoryIcon, pieChart, quick_edit_sheet.
  static ResolvedCategoryIcon resolve({
    required ProStyle style,
    required String? iconName,
    String? categoryName,
    bool isIncome = false,
    bool isLoan = false,
    bool isGoal = false,
  }) =>
      resolveCategory(
        style: style,
        iconName: iconName,
        categoryName: categoryName,
        isIncome: isIncome,
        isLoan: isLoan,
        isGoal: isGoal,
      );

  static IconData? navIconForKey(String key, {required ProStyle style}) {
    return lucideNavIconForKey(key);
  }

  static SubscriptionBadge resolveSubscriptionBadge(
    String name, {
    required Color fallbackBg,
    required ProStyle style,
    String? categoryIconName,
  }) {
    final resolved = resolveCategory(
      style: style,
      iconName: categoryIconName,
      categoryName: name,
    );
    return SubscriptionBadge(
      icon: resolved.icon,
      bg: fallbackBg.withOpacity(0.16),
      fg: fallbackBg,
    );
  }

  static ResolvedCategoryIcon resolveNav({
    required ProStyle style,
    required String key,
    IconData? fallback,
  }) {
    final IconData? luc = lucideNavIconForKey(key);
    return ResolvedCategoryIcon(icon: luc ?? fallback ?? EzLucide.layoutGrid);
  }

  static IconData? pocketNavIconForKey(String key) {
    return lucideNavIconForKey(key);
  }

  static IconData pocketUiIconFor(String name, {IconData? fallback}) {
    return fallback ?? EzLucide.layoutGrid;
  }

  /// Trả về chữ cái đầu sạch cho trường hợp fallback không tìm thấy icon.
  static String fallbackInitialFor(String? name) {
    final trimmed = (name ?? '').trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }
}

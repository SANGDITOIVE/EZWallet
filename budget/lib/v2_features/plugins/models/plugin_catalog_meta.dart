import 'package:flutter/material.dart';

enum PluginStoreCategory {
  all('Tất cả'),
  daily('Hằng ngày'),
  plan('Kế hoạch'),
  wealth('Tài sản');

  const PluginStoreCategory(this.label);
  final String label;
}

@immutable
class PluginCatalogMetaEntry {
  final PluginStoreCategory category;
  final IconData fallbackIcon;
  final String shortTagline;
  final bool hiddenInCatalog;

  const PluginCatalogMetaEntry({
    required this.category,
    required this.fallbackIcon,
    this.shortTagline = '',
    this.hiddenInCatalog = false,
  });
}

/// Presentation-only metadata for official EZWallet plugins.
/// Kept outside `registry.json` to preserve schemaVersion = 1 compatibility.
class PluginCatalogMeta {
  const PluginCatalogMeta._();

  static const Map<String, PluginCatalogMetaEntry> _entries = {
    'split-bill-group': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.receipt_long_rounded,
      shortTagline: 'Chia hóa đơn đi ăn và quyết toán chuyến đi.',
    ),
    'impulse-buy-blocker': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.hourglass_bottom_rounded,
      shortTagline: 'Đổi giá ra giờ làm việc trước khi bấm mua.',
    ),
    'vehicle-utility-tracker': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.local_gas_station_rounded,
      shortTagline: 'Theo dõi xăng xe theo ODO và tiền điện 6 bậc.',
    ),
    'compound-fire-planner': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.trending_up_rounded,
      shortTagline: 'Mô phỏng lãi kép và mốc tự do tài chính.',
    ),
    'loan-installment-lab': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.balance_rounded,
      shortTagline: 'Tính lãi thực trả góp và lộ trình trả nợ sớm.',
    ),
    'vn-salary-tax-calc': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.badge_outlined,
      shortTagline: 'Quy đổi lương Gross–Net và thuế TNCN.',
    ),
    'financial-health-wrapped': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.monitor_heart_outlined,
      shortTagline: 'Chấm điểm tài chính và tổng kết tháng.',
    ),
    'gold-savings-vault': PluginCatalogMetaEntry(
      category: PluginStoreCategory.wealth,
      fallbackIcon: Icons.workspace_premium_outlined,
      shortTagline: 'Theo dõi vàng SJC/9999 và lãi tiết kiệm.',
    ),
    'crypto-price-tracker': PluginCatalogMetaEntry(
      category: PluginStoreCategory.wealth,
      fallbackIcon: Icons.show_chart_rounded,
      shortTagline: 'Xem giá crypto USD/VND và biến động 24h.',
    ),
    'offline-sandbox-demo': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.checklist_rounded,
      shortTagline: 'Ghi chú cá nhân lưu trên máy.',
      hiddenInCatalog: true,
    ),
  };

  static const Set<String> _artSupportedIds = {
    'split-bill-group',
    'compound-fire-planner',
    'impulse-buy-blocker',
    'loan-installment-lab',
    'vn-salary-tax-calc',
    'financial-health-wrapped',
    'vehicle-utility-tracker',
    'gold-savings-vault',
    'crypto-price-tracker',
  };

  static PluginCatalogMetaEntry forId(String pluginId) {
    return _entries[pluginId] ??
        const PluginCatalogMetaEntry(
          category: PluginStoreCategory.daily,
          fallbackIcon: Icons.extension_rounded,
        );
  }

  static PluginStoreCategory categoryOf(String pluginId) =>
      forId(pluginId).category;

  static IconData fallbackIconOf(String pluginId) =>
      forId(pluginId).fallbackIcon;

  static bool isHiddenInCatalog(String pluginId) =>
      forId(pluginId).hiddenInCatalog;

  static String? artAssetPathOf(String pluginId) {
    if (!_artSupportedIds.contains(pluginId)) return null;
    return 'assets/plugins/art/$pluginId.webp';
  }
}

import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';

/// Shared theme & formatting helpers for all native FinaMap views.
/// Ensures 100% compliance with `PLUGIN_DESIGN_GUIDE.md` across all 5 themes
/// (Pro OKX Dark/Light, Pocket Glass Light/Dark, and Classic) with zero
/// hardcoded theme hex colors.
class FinaMapThemeHelper {
  FinaMapThemeHelper._();

  static PluginThemeSnapshot of(BuildContext context) =>
      PluginThemeBridge.fromContext(context);

  static const List<FontFeature> tabularNums = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static String formatCurrency(double amount, {String currency = 'VND'}) {
    final rounded = amount.round();
    final fmt = NumberFormat('#,##0', 'vi_VN').format(rounded);
    final upper = currency.trim().toUpperCase();
    if (upper.isEmpty || upper == 'VND') return '$fmt đ';
    return '$fmt $upper';
  }

  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String osmFallbackTileUrl =
      'https://a.tile.openstreetmap.fr/osmfr/{z}/{x}/{y}.png';

  static const ColorFilter _darkMapColorFilter = ColorFilter.matrix(<double>[
    -0.187, -0.629, -0.064, 0, 232,
    -0.187, -0.629, -0.064, 0, 235,
    -0.187, -0.629, -0.064, 0, 242,
    0, 0, 0, 1, 0,
  ]);

  static Widget buildBaseTileLayer(PluginThemeSnapshot t) {
    final Widget layer = TileLayer(
      urlTemplate: osmTileUrl,
      fallbackUrl: osmFallbackTileUrl,
      subdomains: const <String>[],
      maxNativeZoom: 19,
      userAgentPackageName: 'com.sangditoive.ezwallet',
    );
    if (t.isDark) {
      return ColorFiltered(
        colorFilter: _darkMapColorFilter,
        child: layer,
      );
    }
    return layer;
  }

  static BoxDecoration cardDecoration(PluginThemeSnapshot t) {
    return BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(t.cardRadius),
      border: Border.all(color: t.borderSubtle, width: 0.75),
    );
  }

  static Widget divider(PluginThemeSnapshot t) {
    return Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle);
  }
}

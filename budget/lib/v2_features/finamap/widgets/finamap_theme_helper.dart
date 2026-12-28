import 'dart:ui';

import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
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

  static String cartoTileUrl(PluginThemeSnapshot t) {
    return t.isDark
        ? 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
        : 'https://basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png';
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

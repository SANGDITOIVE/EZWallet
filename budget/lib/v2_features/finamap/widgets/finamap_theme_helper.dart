import 'package:budget/v2_features/finamap/services/finamap_vector_map_service.dart';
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

  /// Compact currency label for zoomed-in map pins (e.g. `45k đ`, `1,3tr đ`).
  static String formatCompactCurrency(
    double amount, {
    String currency = 'VND',
  }) {
    final absVal = amount.abs();
    final sign = amount < 0 ? '-' : '';
    final upper = currency.trim().toUpperCase();
    final suffix = (upper.isEmpty || upper == 'VND') ? ' đ' : ' $upper';

    String fmtTrim(double v) {
      final rounded = (v * 10).round() / 10.0;
      if (rounded == rounded.roundToDouble()) {
        return rounded.round().toString();
      }
      return rounded.toStringAsFixed(1).replaceAll('.', ',');
    }

    if (absVal >= 1000000000) {
      return '$sign${fmtTrim(absVal / 1000000000)}tỷ$suffix';
    }
    if (absVal >= 1000000) {
      return '$sign${fmtTrim(absVal / 1000000)}tr$suffix';
    }
    if (absVal >= 1000) {
      final k = absVal / 1000;
      final txt = k >= 10 ? k.round().toString() : fmtTrim(k);
      return '$sign${txt}k$suffix';
    }
    if (absVal == absVal.roundToDouble()) {
      return '$sign${absVal.round()}$suffix';
    }
    return '$sign${absVal.toStringAsFixed(1).replaceAll('.', ',')}$suffix';
  }

  static Widget buildBaseTileLayer(
    PluginThemeSnapshot t, {
    ValueChanged<String>? onAttributionChanged,
  }) {
    return FinaMapBaseMapLayer(
      theme: t,
      onAttributionChanged: onAttributionChanged,
    );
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

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

/// Shared theme & number formatting tokens adhering strictly to
/// `PLUGIN_DESIGN_GUIDE.md`: zero hardcoded theme hexes, zero emojis,
/// flat `0.75px` dividers, and `tabular-nums` for financial figures.
class AiCopilotPalette {
  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color accentFg;
  final Color income;
  final Color expense;
  final Color warning;

  const AiCopilotPalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentFg,
    required this.income,
    required this.expense,
    required this.warning,
  });

  factory AiCopilotPalette.of(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final pro = context.maybePro;
    final isDark = theme.brightness == Brightness.dark;
    return AiCopilotPalette(
      isDark: isDark,
      bg: pro?.bgBase ?? cs.surface,
      surface: pro?.surface ?? cs.surface,
      surfaceElevated: pro?.surfaceHigh ?? cs.surfaceVariant,
      border: pro?.borderSubtle ?? cs.outlineVariant.withOpacity(0.6),
      textPrimary: pro?.textPrimary ?? cs.onSurface,
      textSecondary: pro?.textSecondary ?? cs.onSurfaceVariant,
      accent: pro?.accent ?? cs.primary,
      accentFg: pro?.textOnAccent ?? cs.onPrimary,
      income: pro?.income ?? cs.tertiary,
      expense: pro?.expense ?? cs.error,
      warning: pro?.warning ?? cs.secondary,
    );
  }
}

const List<FontFeature> kAiTabularNums = <FontFeature>[
  FontFeature.tabularFigures(),
];

String formatAiMoney(double value, {String symbol = '₫'}) {
  final neg = value < 0;
  final rounded = value.abs().round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < rounded.length; i++) {
    if (i > 0 && (rounded.length - i) % 3 == 0) buf.write('.');
    buf.write(rounded[i]);
  }
  return '${neg ? '-' : ''}$buf $symbol';
}

String formatAiCompactMoney(double value, {String symbol = '₫'}) {
  final neg = value < 0;
  final absVal = value.abs();
  final prefix = neg ? '-' : '';
  if (absVal >= 1e9) {
    return '$prefix${(absVal / 1e9).toStringAsFixed(1)}tỷ $symbol';
  }
  if (absVal >= 1e6) {
    return '$prefix${(absVal / 1e6).toStringAsFixed(absVal >= 1e7 ? 1 : 2)}tr $symbol';
  }
  if (absVal >= 1e3) {
    return '$prefix${(absVal / 1e3).toStringAsFixed(0)}k $symbol';
  }
  return '$prefix${absVal.round()} $symbol';
}

IconData aiAgentIconData(String iconKey) {
  return switch (iconKey) {
    'sparkles' => Icons.auto_awesome_outlined,
    'calendar' => Icons.calendar_today_outlined,
    'shield' => Icons.verified_user_outlined,
    'chart' => Icons.bar_chart_rounded,
    'bag' => Icons.shopping_bag_outlined,
    'trending' => Icons.trending_up_rounded,
    'wallet' => Icons.account_balance_wallet_outlined,
    'coffee' => Icons.local_cafe_outlined,
    _ => Icons.smart_toy_outlined,
  };
}

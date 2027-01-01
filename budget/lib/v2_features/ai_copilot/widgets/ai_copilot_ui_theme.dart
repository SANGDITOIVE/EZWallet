import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:flutter/material.dart';

/// Shared theme & number formatting tokens adhering strictly to
/// `PLUGIN_DESIGN_GUIDE.md`: zero hardcoded theme hexes, zero emojis,
/// flat `0.75px` dividers, proportional `Inter` font, and `tabular-nums`
/// for financial figures.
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
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final Color pillSelectedBg;
  final Color pillSelectedFg;
  final Color pillUnselectedBorder;
  final double cardRadius;
  final double smallCardRadius;
  final List<Color> assistantAccents;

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
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.pillSelectedBg,
    required this.pillSelectedFg,
    required this.pillUnselectedBorder,
    required this.cardRadius,
    required this.smallCardRadius,
    required this.assistantAccents,
  });

  factory AiCopilotPalette.of(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final pro = context.maybePro;
    final isDark = theme.brightness == Brightness.dark;
    final income = pro?.income ?? cs.tertiary;
    final expense = pro?.expense ?? cs.error;
    final warning = pro?.warning ?? cs.secondary;
    final info = pro?.info ?? cs.primary;
    final accents = (pro != null && pro.categoryPalette.isNotEmpty)
        ? pro.categoryPalette
        : <Color>[
            cs.primary,
            cs.tertiary,
            cs.secondary,
            cs.error,
            cs.primaryContainer,
          ];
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
      income: income,
      incomeSoft: pro?.incomeSoft ?? income.withOpacity(isDark ? 0.16 : 0.10),
      expense: expense,
      expenseSoft: pro?.expenseSoft ?? expense.withOpacity(isDark ? 0.16 : 0.10),
      warning: warning,
      warningSoft: pro?.warningSoft ?? warning.withOpacity(isDark ? 0.16 : 0.10),
      info: info,
      infoSoft: pro?.infoSoft ?? info.withOpacity(isDark ? 0.16 : 0.10),
      pillSelectedBg: pro?.pillSelectedBg ?? cs.primary,
      pillSelectedFg: pro?.pillSelectedFg ?? cs.onPrimary,
      pillUnselectedBorder:
          pro?.pillUnselectedBorder ?? cs.outlineVariant.withOpacity(0.75),
      cardRadius: pro?.cardRadius ?? 16.0,
      smallCardRadius: pro?.smallCardRadius ?? 12.0,
      assistantAccents: accents,
    );
  }

  Color assistantAccent(int index) {
    if (assistantAccents.isEmpty) return accent;
    return assistantAccents[index.abs() % assistantAccents.length];
  }

  Color assistantTintBg(int index) =>
      assistantAccent(index).withOpacity(isDark ? 0.16 : 0.10);

  Color assistantTintBorder(int index) =>
      assistantAccent(index).withOpacity(isDark ? 0.34 : 0.24);
}

const String kAiCopilotFontFamily = 'Inter';

const List<FontFeature> kAiTabularNums = <FontFeature>[
  FontFeature.tabularFigures(),
];

/// Forces proportional Vietnamese-capable `Inter` typography inside all plugin
/// screens so they never inherit the app's optional monospace font.
class AiCopilotThemeScope extends StatelessWidget {
  final Widget child;

  const AiCopilotThemeScope({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final themed = base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: kAiCopilotFontFamily),
      primaryTextTheme:
          base.primaryTextTheme.apply(fontFamily: kAiCopilotFontFamily),
    );
    return Theme(
      data: themed,
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontFamily: kAiCopilotFontFamily),
        child: child,
      ),
    );
  }
}

/// Renders a 3D frosted glass illustration if bundled under
/// `assets/plugins/ai_copilot/<assetKey>.webp`, gracefully falling back to a
/// crisp vector icon tile until assets are added.
class AiCopilotIllustration extends StatelessWidget {
  final String assetKey;
  final IconData fallbackIcon;
  final Color accentColor;
  final Color tileBg;
  final double size;

  const AiCopilotIllustration({
    super.key,
    required this.assetKey,
    required this.fallbackIcon,
    required this.accentColor,
    required this.tileBg,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryPath = isDark
        ? 'assets/plugins/ai_copilot/$assetKey.webp'
        : 'assets/plugins/ai_copilot/${assetKey}_light.webp';
    final secondaryPath = 'assets/plugins/ai_copilot/$assetKey.webp';

    Widget fallbackTile() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: tileBg,
            borderRadius: BorderRadius.circular(size * 0.28),
          ),
          child: Icon(
            fallbackIcon,
            color: accentColor,
            size: size * 0.52,
          ),
        );

    return Image.asset(
      primaryPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) {
        if (!isDark && primaryPath != secondaryPath) {
          return Image.asset(
            secondaryPath,
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => fallbackTile(),
          );
        }
        return fallbackTile();
      },
    );
  }
}

/// Standard empty state: illustration + 1 concise sentence + 1 action button.
class AiCopilotEmptyState extends StatelessWidget {
  final String assetKey;
  final IconData fallbackIcon;
  final String message;
  final String buttonLabel;
  final VoidCallback onPressed;
  final Color? accentColor;
  final bool useFilledButton;
  final double padding;

  const AiCopilotEmptyState({
    super.key,
    required this.assetKey,
    required this.fallbackIcon,
    required this.message,
    required this.buttonLabel,
    required this.onPressed,
    this.accentColor,
    this.useFilledButton = true,
    this.padding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final p = AiCopilotPalette.of(context);
    final accent = accentColor ?? p.info;
    return Padding(
      padding: EdgeInsets.all(padding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AiCopilotIllustration(
            assetKey: assetKey,
            fallbackIcon: fallbackIcon,
            accentColor: accent,
            tileBg: accent.withOpacity(p.isDark ? 0.16 : 0.10),
            size: 52,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: p.textSecondary,
              fontFamily: kAiCopilotFontFamily,
            ),
          ),
          const SizedBox(height: 14),
          if (useFilledButton)
            FilledButton(
              onPressed: onPressed,
              child: Text(buttonLabel),
            )
          else
            OutlinedButton(
              onPressed: onPressed,
              child: Text(buttonLabel),
            ),
        ],
      ),
    );
  }
}

/// Non-clipping pill chip styled directly from `ProTokens`.
class AiCopilotPillChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? selectedColor;

  const AiCopilotPillChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    required this.onTap,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = AiCopilotPalette.of(context);
    final bg = selected ? (selectedColor ?? p.pillSelectedBg) : p.surface;
    final fg = selected
        ? (selectedColor != null ? p.accentFg : p.pillSelectedFg)
        : p.textPrimary;
    final border = selected
        ? (selectedColor ?? p.pillSelectedBg)
        : p.pillUnselectedBorder;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: 0.75),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                    fontFamily: kAiCopilotFontFamily,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
  final isVi = aiCopilotIsVi();
  if (absVal >= 1e9) {
    final unit = isVi ? 'tỷ' : 'B';
    return '$prefix${(absVal / 1e9).toStringAsFixed(1)}$unit $symbol';
  }
  if (absVal >= 1e6) {
    final unit = isVi ? 'tr' : 'M';
    return '$prefix${(absVal / 1e6).toStringAsFixed(absVal >= 1e7 ? 1 : 2)}$unit $symbol';
  }
  if (absVal >= 1e3) {
    return '$prefix${(absVal / 1e3).toStringAsFixed(0)}k $symbol';
  }
  return '$prefix${absVal.round()} $symbol';
}

/// Curated color dots for per-assistant background tinting (empty = default theme).
const List<String> kAiAgentColorPresets = <String>[
  '',
  '#2563EB',
  '#0D9488',
  '#16A34A',
  '#D97706',
  '#E11D48',
  '#7C3AED',
  '#475569',
];

Color? parseAiAgentColor(String? rawHex) {
  final cleaned = (rawHex ?? '').trim().replaceAll('#', '');
  if (cleaned.isEmpty) return null;
  if (cleaned.length == 6) {
    final val = int.tryParse('FF$cleaned', radix: 16);
    if (val != null) return Color(val);
  } else if (cleaned.length == 8) {
    final val = int.tryParse(cleaned, radix: 16);
    if (val != null) return Color(val);
  }
  return null;
}

/// Subtle synced tint for the chat tab canvas matching the active agent color.
Color aiAgentChatBgTint(AiCopilotPalette p, String? colorHex) {
  final c = parseAiAgentColor(colorHex);
  if (c == null) return p.bg;
  return Color.alphaBlend(c.withOpacity(p.isDark ? 0.11 : 0.065), p.bg);
}

/// Subtle synced tint for the long agent selector pill & icon chip.
Color aiAgentPillBgTint(AiCopilotPalette p, String? colorHex) {
  final c = parseAiAgentColor(colorHex);
  if (c == null) return p.surfaceElevated;
  return Color.alphaBlend(
    c.withOpacity(p.isDark ? 0.22 : 0.12),
    p.surfaceElevated,
  );
}

Color aiAgentPillBorder(AiCopilotPalette p, String? colorHex) {
  final c = parseAiAgentColor(colorHex);
  if (c == null) return p.border;
  return c.withOpacity(p.isDark ? 0.45 : 0.35);
}

IconData aiAgentIconData(String iconKey) {
  return switch (iconKey) {
    'assistant' || 'sparkles' => Icons.blur_circular_rounded,
    'calendar' => Icons.calendar_today_outlined,
    'shield' => Icons.fact_check_outlined,
    'chart' => Icons.bar_chart_rounded,
    'bag' => Icons.shopping_bag_outlined,
    'trending' => Icons.trending_up_rounded,
    'wallet' => Icons.account_balance_wallet_outlined,
    'coffee' => Icons.local_cafe_outlined,
    _ => Icons.chat_bubble_outline_rounded,
  };
}

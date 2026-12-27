import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Snapshot of EZWallet's active theme tokens serialized for sandboxed WebView
/// plugins. Supports all 4 Pro variants (`okxDark`, `okxLight`, `pocketLight`,
/// `pocketDark`) plus Classic `AppThemeTokens` / `ColorScheme` fallback.
@immutable
class PluginThemeSnapshot {
  final bool isDark;
  final bool isPro;
  final String proStyle;
  final Color bgBase;
  final Color bgElevated;
  final Color bgElevated2;
  final Color surface;
  final Color surfaceHigh;
  final Color surfacePressed;
  final Color borderSubtle;
  final Color borderStrong;
  final Color borderGlow;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textOnAccent;
  final Color accent;
  final Color accentSoft;
  final Color brand;
  final Color brandText;
  final Color brandSoft;
  final Color pillBg;
  final Color pillFg;
  final Color pillBorder;
  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final double cardRadius;
  final double smallCardRadius;
  final String shadowAmbientCss;
  final String shadowKeyCss;
  final String gradCardCss;
  final String gradHeroCss;

  const PluginThemeSnapshot({
    required this.isDark,
    required this.isPro,
    required this.proStyle,
    required this.bgBase,
    required this.bgElevated,
    required this.bgElevated2,
    required this.surface,
    required this.surfaceHigh,
    required this.surfacePressed,
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderGlow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textOnAccent,
    required this.accent,
    required this.accentSoft,
    required this.brand,
    required this.brandText,
    required this.brandSoft,
    required this.pillBg,
    required this.pillFg,
    required this.pillBorder,
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.cardRadius,
    required this.smallCardRadius,
    required this.shadowAmbientCss,
    required this.shadowKeyCss,
    required this.gradCardCss,
    required this.gradHeroCss,
  });

  /// Exact 32-bit ARGB integer passed to native Android WebView so the view
  /// renders the right canvas color immediately with zero white flash.
  int get bgColorArgb => bgBase.value;

  Map<String, String> toCssTokensMap() {
    final String effectiveFont = AssetPackRuntime.effectiveFontFamily;
    return <String, String>{
      'fontFamily': effectiveFont,
      'bgBase': _toCssColor(bgBase),
      'bgElevated': _toCssColor(bgElevated),
      'bgElevated2': _toCssColor(bgElevated2),
      'surface': _toCssColor(surface),
      'surfaceHigh': _toCssColor(surfaceHigh),
      'surfacePressed': _toCssColor(surfacePressed),
      'borderSubtle': _toCssColor(borderSubtle),
      'borderStrong': _toCssColor(borderStrong),
      'borderGlow': _toCssColor(borderGlow),
      'textPrimary': _toCssColor(textPrimary),
      'textSecondary': _toCssColor(textSecondary),
      'textTertiary': _toCssColor(textTertiary),
      'textOnAccent': _toCssColor(textOnAccent),
      'accent': _toCssColor(accent),
      'accentSoft': _toCssColor(accentSoft),
      'brand': _toCssColor(brand),
      'brandText': _toCssColor(brandText),
      'brandSoft': _toCssColor(brandSoft),
      'pillBg': _toCssColor(pillBg),
      'pillFg': _toCssColor(pillFg),
      'pillBorder': _toCssColor(pillBorder),
      'income': _toCssColor(income),
      'incomeSoft': _toCssColor(incomeSoft),
      'expense': _toCssColor(expense),
      'expenseSoft': _toCssColor(expenseSoft),
      'warning': _toCssColor(warning),
      'warningSoft': _toCssColor(warningSoft),
      'info': _toCssColor(info),
      'infoSoft': _toCssColor(infoSoft),
    };
  }

  /// Payload returned by `ezwallet.invoke('context.get', {})`.
  Map<String, dynamic> toContextMap() {
    return <String, dynamic>{
      'isDark': isDark,
      'themeMode': isDark ? 'dark' : 'light',
      'isPro': isPro,
      'proStyle': proStyle,
      'tokens': toCssTokensMap(),
    };
  }

  /// Generates the 2-layer host CSS injected into `<head>` before first paint:
  /// Layer 1: `:root` semantic `--ez-*` variables.
  /// Layer 2: Lightweight base UI kit classes (`.ez-*`).
  String buildInjectedCss() {
    final String raw = '''
:root {
  color-scheme: ${isDark ? 'dark' : 'light'};
  --ez-bg: ${_toCssColor(bgBase)};
  --ez-bg-elevated: ${_toCssColor(bgElevated)};
  --ez-bg-elevated-2: ${_toCssColor(bgElevated2)};
  --ez-surface: ${_toCssColor(surface)};
  --ez-surface-high: ${_toCssColor(surfaceHigh)};
  --ez-surface-pressed: ${_toCssColor(surfacePressed)};
  --ez-border: ${_toCssColor(borderSubtle)};
  --ez-border-strong: ${_toCssColor(borderStrong)};
  --ez-border-glow: ${_toCssColor(borderGlow)};
  --ez-text: ${_toCssColor(textPrimary)};
  --ez-text-2: ${_toCssColor(textSecondary)};
  --ez-text-3: ${_toCssColor(textTertiary)};
  --ez-text-on-accent: ${_toCssColor(textOnAccent)};
  --ez-accent: ${_toCssColor(accent)};
  --ez-accent-soft: ${_toCssColor(accentSoft)};
  --ez-brand: ${_toCssColor(brand)};
  --ez-brand-text: ${_toCssColor(brandText)};
  --ez-brand-soft: ${_toCssColor(brandSoft)};
  --ez-pill-bg: ${_toCssColor(pillBg)};
  --ez-pill-fg: ${_toCssColor(pillFg)};
  --ez-pill-border: ${_toCssColor(pillBorder)};
  --ez-income: ${_toCssColor(income)};
  --ez-income-soft: ${_toCssColor(incomeSoft)};
  --ez-expense: ${_toCssColor(expense)};
  --ez-expense-soft: ${_toCssColor(expenseSoft)};
  --ez-warning: ${_toCssColor(warning)};
  --ez-warning-soft: ${_toCssColor(warningSoft)};
  --ez-info: ${_toCssColor(info)};
  --ez-info-soft: ${_toCssColor(infoSoft)};
  --ez-radius-card: ${cardRadius.toStringAsFixed(0)}px;
  --ez-radius-sm: ${smallCardRadius.toStringAsFixed(0)}px;
  --ez-shadow-ambient: $shadowAmbientCss;
  --ez-shadow-key: $shadowKeyCss;
  --ez-grad-card: $gradCardCss;
  --ez-grad-hero: $gradHeroCss;
}
*, *::before, *::after {
  box-sizing: border-box;
  -webkit-tap-highlight-color: transparent;
}
html, body {
  margin: 0;
  padding: 0;
  background: var(--ez-bg);
  color: var(--ez-text);
  font-family: "${AssetPackRuntime.effectiveFontFamily}", "Inter", -apple-system, BlinkMacSystemFont, "Roboto", system-ui, sans-serif;
  font-size: 14px;
  line-height: 1.45;
  -webkit-font-smoothing: antialiased;
}
button, input, textarea, select {
  font-family: inherit;
  color: inherit;
}
.ez-page {
  padding: 12px 16px 32px;
  display: flex;
  flex-direction: column;
  gap: 14px;
}
.ez-hero {
  background: var(--ez-grad-hero);
  border: 1px solid var(--ez-border);
  border-top-color: var(--ez-border-glow);
  border-radius: var(--ez-radius-card);
  padding: 16px;
  box-shadow: var(--ez-shadow-ambient), var(--ez-shadow-key);
}
.ez-card {
  background: var(--ez-grad-card);
  border: 1px solid var(--ez-border);
  border-top-color: var(--ez-border-glow);
  border-radius: var(--ez-radius-card);
  padding: 14px 16px;
}
.ez-list {
  background: var(--ez-surface);
  border: 1px solid var(--ez-border);
  border-radius: var(--ez-radius-card);
  overflow: hidden;
}
.ez-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  min-height: 54px;
  padding: 12px 14px;
  border-bottom: 0.75px solid var(--ez-border);
  background: transparent;
}
.ez-row:last-child {
  border-bottom: 0;
}
.ez-row:active {
  background: var(--ez-surface-pressed);
}
.ez-section-title {
  margin: 0;
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.04em;
  text-transform: uppercase;
  color: var(--ez-text-3);
}
.ez-num {
  font-variant-numeric: tabular-nums;
  font-feature-settings: "tnum" 1;
}
.ez-muted {
  color: var(--ez-text-2);
}
.ez-subtle {
  color: var(--ez-text-3);
}
.ez-divider {
  height: 0.75px;
  background: var(--ez-border);
  border: 0;
  margin: 0;
}
.ez-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  min-height: 40px;
  padding: 0 14px;
  border-radius: var(--ez-radius-sm);
  border: 1px solid var(--ez-border);
  background: var(--ez-surface-high);
  color: var(--ez-text);
  font-size: 13.5px;
  font-weight: 600;
  cursor: pointer;
  white-space: nowrap;
  transition: background-color 120ms ease, opacity 120ms ease;
}
.ez-btn:active {
  background: var(--ez-surface-pressed);
}
.ez-btn:disabled {
  opacity: 0.5;
  cursor: default;
}
.ez-btn-primary {
  border-color: transparent;
  background: var(--ez-pill-bg);
  color: var(--ez-pill-fg);
  border-radius: 999px;
}
.ez-btn-primary:active {
  opacity: 0.85;
  background: var(--ez-pill-bg);
}
.ez-btn-ghost {
  border-color: transparent;
  background: transparent;
  color: var(--ez-text-2);
  min-height: 36px;
  padding: 0 10px;
}
.ez-btn-ghost:active {
  background: var(--ez-surface-pressed);
}
.ez-btn-danger {
  border-color: transparent;
  background: transparent;
  color: var(--ez-expense);
  min-height: 36px;
  padding: 0 10px;
}
.ez-btn-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 36px;
  height: 36px;
  padding: 0;
  border-radius: 999px;
  border: 1px solid var(--ez-border);
  background: var(--ez-bg-elevated);
  color: var(--ez-text-2);
  cursor: pointer;
}
.ez-btn-icon:active {
  background: var(--ez-surface-pressed);
}
.ez-segmented {
  display: inline-flex;
  align-items: center;
  padding: 3px;
  gap: 2px;
  border-radius: 999px;
  background: var(--ez-bg-elevated);
  border: 1px solid var(--ez-border);
}
.ez-seg-btn {
  border: 0;
  background: transparent;
  color: var(--ez-text-2);
  font-size: 12.5px;
  font-weight: 600;
  padding: 6px 12px;
  border-radius: 999px;
  cursor: pointer;
  white-space: nowrap;
}
.ez-seg-btn.is-active {
  background: var(--ez-pill-bg);
  color: var(--ez-pill-fg);
}
.ez-pill {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 5px;
  min-height: 32px;
  padding: 0 12px;
  border-radius: 999px;
  border: 1px solid var(--ez-pill-border);
  background: transparent;
  color: var(--ez-text-2);
  font-size: 12.5px;
  font-weight: 600;
  cursor: pointer;
  white-space: nowrap;
}
.ez-pill.is-active {
  border-color: transparent;
  background: var(--ez-pill-bg);
  color: var(--ez-pill-fg);
}
.ez-input {
  width: 100%;
  min-height: 42px;
  padding: 9px 12px;
  border-radius: var(--ez-radius-sm);
  border: 1px solid var(--ez-border);
  background: var(--ez-bg-elevated);
  color: var(--ez-text);
  font-size: 14px;
  outline: none;
}
.ez-input::placeholder {
  color: var(--ez-text-3);
}
.ez-input:focus {
  border-color: var(--ez-border-strong);
}
.ez-badge {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 4px;
  padding: 3px 8px;
  border-radius: 999px;
  font-size: 11.5px;
  font-weight: 600;
  white-space: nowrap;
}
.ez-badge-up {
  background: var(--ez-income-soft);
  color: var(--ez-income);
}
.ez-badge-down {
  background: var(--ez-expense-soft);
  color: var(--ez-expense);
}
.ez-badge-muted {
  background: var(--ez-bg-elevated);
  color: var(--ez-text-2);
  border: 1px solid var(--ez-border);
}
.ez-dot {
  width: 7px;
  height: 7px;
  border-radius: 999px;
  background: var(--ez-text-3);
  flex-shrink: 0;
}
.ez-dot.is-online {
  background: var(--ez-income);
}
.ez-dot.is-warn {
  background: var(--ez-warning);
}
.ez-notice {
  border-radius: var(--ez-radius-sm);
  padding: 10px 12px;
  font-size: 12.5px;
  background: var(--ez-bg-elevated);
  border: 1px solid var(--ez-border);
  color: var(--ez-text-2);
}
.ez-notice.is-warn {
  background: var(--ez-warning-soft);
  border-color: transparent;
  color: var(--ez-warning);
}
.ez-empty {
  text-align: center;
  padding: 28px 16px;
  border-radius: var(--ez-radius-card);
  border: 1px solid var(--ez-border);
  background: var(--ez-surface);
  color: var(--ez-text-2);
  font-size: 13.5px;
}
.ez-modal-backdrop {
  position: fixed;
  inset: 0;
  background: rgba(0, 0, 0, 0.56);
  display: none;
  align-items: flex-end;
  justify-content: center;
  padding: 12px;
  z-index: 40;
}
.ez-modal-backdrop.is-open {
  display: flex;
}
.ez-modal {
  width: 100%;
  max-width: 460px;
  background: var(--ez-bg-elevated-2);
  border: 1px solid var(--ez-border);
  border-radius: 20px;
  padding: 16px;
}
''';
    return sanitizeCss(raw);
  }

  /// Defensive escape preventing accidental early closing of the injected
  /// `<style>` element.
  static String sanitizeCss(String css) {
    return css.replaceAll(RegExp(r'</style', caseSensitive: false), r'<\/style');
  }

  static String _toCssColor(Color color) {
    final int r = color.red;
    final int g = color.green;
    final int b = color.blue;
    if (color.alpha == 255) {
      return '#${r.toRadixString(16).padLeft(2, '0')}'
          '${g.toRadixString(16).padLeft(2, '0')}'
          '${b.toRadixString(16).padLeft(2, '0')}';
    }
    final double a = (color.alpha / 255.0);
    return 'rgba($r, $g, $b, ${a.toStringAsFixed(3)})';
  }

  static String _toCssShadow(BoxShadow shadow) {
    final String x = '${shadow.offset.dx.toStringAsFixed(1)}px';
    final String y = '${shadow.offset.dy.toStringAsFixed(1)}px';
    final String blur = '${shadow.blurRadius.toStringAsFixed(1)}px';
    final String spread = '${shadow.spreadRadius.toStringAsFixed(1)}px';
    return '$x $y $blur $spread ${_toCssColor(shadow.color)}';
  }

  static String _toCssGradient(LinearGradient grad, {int angleDeg = 160}) {
    if (grad.colors.isEmpty) return 'none';
    if (grad.colors.length == 1) return _toCssColor(grad.colors.first);
    final List<String> stops = <String>[];
    for (int i = 0; i < grad.colors.length; i++) {
      final String c = _toCssColor(grad.colors[i]);
      if (grad.stops != null && i < grad.stops!.length) {
        final pct = (grad.stops![i] * 100).toStringAsFixed(0);
        stops.add('$c $pct%');
      } else {
        stops.add(c);
      }
    }
    return 'linear-gradient(${angleDeg}deg, ${stops.join(', ')})';
  }
}

/// Resolves the active [PluginThemeSnapshot] from Flutter's [ThemeData] or
/// [BuildContext].
class PluginThemeBridge {
  const PluginThemeBridge._();

  static PluginThemeSnapshot fromContext(BuildContext context) {
    return fromTheme(Theme.of(context));
  }

  static PluginThemeSnapshot fromTheme(ThemeData theme) {
    final ProTokens? pro = theme.extension<ProTokens>();
    if (pro != null) {
      return fromProTokens(pro);
    }
    final AppThemeTokens? classic = theme.extension<AppThemeTokens>();
    if (classic != null) {
      return fromClassicTokens(classic, theme.colorScheme);
    }
    return fromColorScheme(theme.colorScheme, theme.brightness);
  }

  static PluginThemeSnapshot fromProTokens(ProTokens t) {
    return PluginThemeSnapshot(
      isDark: t.isDark,
      isPro: true,
      proStyle: t.style.storageKey,
      bgBase: t.bgBase,
      bgElevated: t.bgElevated,
      bgElevated2: t.bgElevated2,
      surface: t.surface,
      surfaceHigh: t.surfaceHigh,
      surfacePressed: t.surfacePressed,
      borderSubtle: t.borderSubtle,
      borderStrong: t.borderStrong,
      borderGlow: t.borderGlow,
      textPrimary: t.textPrimary,
      textSecondary: t.textSecondary,
      textTertiary: t.textTertiary,
      textOnAccent: t.textOnAccent,
      accent: t.accent,
      accentSoft: t.accentSoft,
      brand: t.brandLime,
      brandText: t.brandLimeText,
      brandSoft: t.brandLimeSoft,
      pillBg: t.pillSelectedBg,
      pillFg: t.pillSelectedFg,
      pillBorder: t.pillUnselectedBorder,
      income: t.income,
      incomeSoft: t.incomeSoft,
      expense: t.expense,
      expenseSoft: t.expenseSoft,
      warning: t.warning,
      warningSoft: t.warningSoft,
      info: t.info,
      infoSoft: t.infoSoft,
      cardRadius: t.cardRadius,
      smallCardRadius: t.smallCardRadius,
      shadowAmbientCss: PluginThemeSnapshot._toCssShadow(t.shadowAmbient),
      shadowKeyCss: PluginThemeSnapshot._toCssShadow(t.shadowKey),
      gradCardCss: PluginThemeSnapshot._toCssGradient(t.gradCard, angleDeg: 160),
      gradHeroCss: PluginThemeSnapshot._toCssGradient(t.gradHero, angleDeg: 160),
    );
  }

  static PluginThemeSnapshot fromClassicTokens(
    AppThemeTokens c,
    ColorScheme scheme,
  ) {
    final bool isDark = c.isDark;
    final Color warning =
        isDark ? const Color(0xFFF5A524) : const Color(0xFFA35200);
    final Color info =
        isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
    final Color textTertiary = c.textSecondary.withOpacity(isDark ? 0.85 : 0.82);
    final Color pillFg =
        ThemeData.estimateBrightnessForColor(c.accent) == Brightness.dark
            ? Colors.white
            : const Color(0xFF0B0B0F);
    return PluginThemeSnapshot(
      isDark: isDark,
      isPro: false,
      proStyle: 'classic',
      bgBase: c.bgBase,
      bgElevated: c.surfaceAlt,
      bgElevated2: c.surface,
      surface: c.surface,
      surfaceHigh: c.surface,
      surfacePressed: c.surfaceAlt,
      borderSubtle: c.divider,
      borderStrong: c.textSecondary.withOpacity(0.28),
      borderGlow: c.cardBorder,
      textPrimary: c.textPrimary,
      textSecondary: c.textSecondary,
      textTertiary: textTertiary,
      textOnAccent: pillFg,
      accent: c.accent,
      accentSoft: c.accent.withOpacity(isDark ? 0.16 : 0.10),
      brand: c.accent,
      brandText: c.accent,
      brandSoft: c.accent.withOpacity(isDark ? 0.16 : 0.10),
      pillBg: c.accent,
      pillFg: pillFg,
      pillBorder: c.divider,
      income: c.income,
      incomeSoft: c.income.withOpacity(isDark ? 0.16 : 0.10),
      expense: c.expense,
      expenseSoft: c.expense.withOpacity(isDark ? 0.16 : 0.10),
      warning: warning,
      warningSoft: warning.withOpacity(isDark ? 0.16 : 0.10),
      info: info,
      infoSoft: info.withOpacity(isDark ? 0.16 : 0.10),
      cardRadius: 16,
      smallCardRadius: 12,
      shadowAmbientCss: isDark
          ? '0 2px 6px rgba(0, 0, 0, 0.35)'
          : '0 1px 3px rgba(0, 0, 0, 0.05)',
      shadowKeyCss: isDark
          ? '0 0 0 rgba(0, 0, 0, 0)'
          : '0 6px 18px rgba(0, 0, 0, 0.05)',
      gradCardCss: PluginThemeSnapshot._toCssColor(c.surface),
      gradHeroCss: PluginThemeSnapshot._toCssColor(c.surface),
    );
  }

  static PluginThemeSnapshot fromColorScheme(
    ColorScheme scheme,
    Brightness brightness,
  ) {
    final bool isDark = brightness == Brightness.dark;
    final Color income =
        isDark ? const Color(0xFF2BD67B) : const Color(0xFF0A7848);
    final Color expense =
        isDark ? const Color(0xFFFF5470) : const Color(0xFFC81E45);
    final Color warning =
        isDark ? const Color(0xFFF5A524) : const Color(0xFFA35200);
    final Color info =
        isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
    final Color bgBase = isDark ? const Color(0xFF000000) : const Color(0xFFF4F5F7);
    final Color surface = isDark ? const Color(0xFF121215) : const Color(0xFFFFFFFF);
    final Color bgElevated =
        isDark ? const Color(0xFF0B0B0D) : const Color(0xFFECEEF2);
    final Color border = isDark ? const Color(0xFF1F1F26) : const Color(0xFFE8E9ED);
    return PluginThemeSnapshot(
      isDark: isDark,
      isPro: false,
      proStyle: 'classic',
      bgBase: bgBase,
      bgElevated: bgElevated,
      bgElevated2: surface,
      surface: surface,
      surfaceHigh: isDark ? const Color(0xFF1A1A1F) : const Color(0xFFFAFAFB),
      surfacePressed: isDark ? const Color(0xFF232329) : const Color(0xFFF0F1F4),
      borderSubtle: border,
      borderStrong: isDark ? const Color(0xFF31313B) : const Color(0xFFD4D6DE),
      borderGlow: isDark ? const Color(0x16FFFFFF) : const Color(0xCCFFFFFF),
      textPrimary: scheme.onSurface,
      textSecondary: scheme.onSurface.withOpacity(0.72),
      textTertiary: scheme.onSurface.withOpacity(0.55),
      textOnAccent: scheme.onPrimary,
      accent: scheme.primary,
      accentSoft: scheme.primary.withOpacity(0.12),
      brand: scheme.primary,
      brandText: scheme.primary,
      brandSoft: scheme.primary.withOpacity(0.12),
      pillBg: scheme.primary,
      pillFg: scheme.onPrimary,
      pillBorder: border,
      income: income,
      incomeSoft: income.withOpacity(isDark ? 0.14 : 0.10),
      expense: expense,
      expenseSoft: expense.withOpacity(isDark ? 0.14 : 0.10),
      warning: warning,
      warningSoft: warning.withOpacity(isDark ? 0.14 : 0.10),
      info: info,
      infoSoft: info.withOpacity(isDark ? 0.14 : 0.10),
      cardRadius: 16,
      smallCardRadius: 12,
      shadowAmbientCss: isDark
          ? '0 2px 6px rgba(0, 0, 0, 0.35)'
          : '0 1px 2px rgba(16, 24, 40, 0.06)',
      shadowKeyCss: isDark
          ? '0 0 0 rgba(0, 0, 0, 0)'
          : '0 8px 24px rgba(16, 24, 40, 0.06)',
      gradCardCss: PluginThemeSnapshot._toCssColor(surface),
      gradHeroCss: PluginThemeSnapshot._toCssColor(surface),
    );
  }
}

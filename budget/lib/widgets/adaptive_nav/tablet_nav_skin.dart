// Path: lib/widgets/adaptive_nav/tablet_nav_skin.dart
import 'package:budget/colors.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_style_spec.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

/// Resolved visual skin for the tablet Floating Menu Bar (`TabletFloatingNavPill`
/// and `TabletActionOrb`).
///
/// Zero hard-coded colors live in the nav widgets themselves: everything flows
/// from `ProTokens` + `ProStyleSpec` (for OKX & Pocket Glass) or the active
/// Material `ColorScheme` (for Classic).
@immutable
class TabletNavSkin {
  const TabletNavSkin({
    required this.pillBackground,
    required this.pillBorder,
    required this.pillShadow,
    required this.enableBlur,
    required this.blurSigma,
    required this.selectedBg,
    required this.selectedFg,
    required this.selectedIndicatorColor,
    required this.showIndicatorBar,
    required this.showSelectedChipBorder,
    required this.selectedChipBorderColor,
    required this.inactiveFg,
    required this.hoverBg,
    required this.focusRingColor,
    required this.orbBackground,
    required this.orbForeground,
    required this.orbBorder,
    required this.orbShadow,
    required this.proStyle,
  });

  final Color pillBackground;
  final Color pillBorder;
  final List<BoxShadow> pillShadow;
  final bool enableBlur;
  final double blurSigma;

  final Color selectedBg;
  final Color selectedFg;
  final Color selectedIndicatorColor;
  final bool showIndicatorBar;
  final bool showSelectedChipBorder;
  final Color selectedChipBorderColor;
  final Color inactiveFg;
  final Color hoverBg;
  final Color focusRingColor;

  final Color orbBackground;
  final Color orbForeground;
  final Color? orbBorder;
  final List<BoxShadow> orbShadow;

  /// Active `ProStyle` when Pro theme is enabled, or `null` for Classic.
  final ProStyle? proStyle;

  static TabletNavSkin of(BuildContext context, {bool allowBlur = true}) {
    final ProTokens? pro = context.maybePro;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;

    if (pro != null) {
      final ProStyleSpec spec = ProStyleSpec.forStyle(pro.style);
      final bool useGlass = spec.glassEnabled;
      final bool isPocketStyle =
          spec.navStyle == ProNavStyle.pocketFloatingPill;

      return TabletNavSkin(
        pillBackground: useGlass
            ? pro.surface.withOpacity(pro.isDark ? 0.84 : 0.88)
            : pro.bgElevated.withOpacity(0.98),
        pillBorder: useGlass ? pro.glassBorder : pro.borderSubtle,
        pillShadow: <BoxShadow>[pro.shadowAmbient, pro.shadowKey],
        enableBlur: useGlass && allowBlur && allowProBackdropBlur(),
        blurSigma: spec.glassBlurSigma.clamp(0.0, 12.0),
        selectedBg: isPocketStyle ? pro.bgElevated2 : pro.surfaceHigh,
        selectedFg: isPocketStyle
            ? pro.textPrimary
            : (pro.isDark ? pro.brandLime : pro.textPrimary),
        selectedIndicatorColor:
            isPocketStyle ? pro.textPrimary : pro.brandLimeText,
        showIndicatorBar: !isPocketStyle,
        showSelectedChipBorder: isPocketStyle,
        selectedChipBorderColor: pro.glassBorder,
        inactiveFg: pro.textTertiary,
        hoverBg: pro.surfaceHigh.withOpacity(0.55),
        focusRingColor: isPocketStyle ? pro.textPrimary : pro.brandLimeText,
        orbBackground: isPocketStyle ? pro.pillSelectedBg : pro.brandLime,
        orbForeground: isPocketStyle ? pro.pillSelectedFg : pro.textOnAccent,
        orbBorder: isPocketStyle ? pro.glassBorder : null,
        orbShadow: <BoxShadow>[
          pro.shadowAmbient,
          pro.shadowKey,
        ],
        proStyle: pro.style,
      );
    }

    // Classic theme (5 color presets) — derived purely from ColorScheme.
    return TabletNavSkin(
      pillBackground: scheme.surface.withOpacity(isDark ? 0.88 : 0.94),
      pillBorder: scheme.outlineVariant.withOpacity(isDark ? 0.55 : 0.70),
      pillShadow: <BoxShadow>[
        BoxShadow(
          color: scheme.shadow.withOpacity(isDark ? 0.34 : 0.12),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
      enableBlur: false,
      blurSigma: 0.0,
      selectedBg: scheme.secondaryContainer.withOpacity(isDark ? 0.85 : 0.95),
      selectedFg: scheme.onSecondaryContainer,
      selectedIndicatorColor: scheme.primary,
      showIndicatorBar: true,
      showSelectedChipBorder: false,
      selectedChipBorderColor: scheme.primary.withOpacity(0.25),
      inactiveFg: scheme.onSurfaceVariant,
      hoverBg: scheme.onSurface.withOpacity(0.06),
      focusRingColor: scheme.primary,
      orbBackground: scheme.primary,
      orbForeground: scheme.onPrimary,
      orbBorder: null,
      orbShadow: <BoxShadow>[
        BoxShadow(
          color: scheme.shadow.withOpacity(isDark ? 0.38 : 0.16),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ],
      proStyle: null,
    );
  }
}

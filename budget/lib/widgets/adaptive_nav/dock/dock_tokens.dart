// Path: lib/widgets/adaptive_nav/dock/dock_tokens.dart
import 'package:budget/colors.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_style_spec.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

/// Geometric, timing, and opacity tokens for the Tablet "Dock" system.
///
/// Strictly aligned to the 4/8dp grid. Colors are resolved dynamically via
/// [DockSkin.of] from `ProTokens` / `ProStyleSpec` / Material `ColorScheme`.
abstract final class DockTokens {
  // Orbs (NavOrb + AddOrb)
  static const double orbDiameter = 56.0;
  static const double orbIconSize = 24.0;
  static const double orbGap = 12.0;
  static const double edgeMargin = 16.0;
  static const double verticalClusterHeight =
      orbDiameter * 2 + orbGap; // 124.0
  static const double defaultNormalizedY = 0.62;

  // Bubble items (arc menu)
  static const double bubbleDiameter = 56.0;
  static const double bubbleIconSize = 24.0;
  static const double subBubbleDiameter = 48.0;
  static const double subBubbleIconSize = 20.0;
  static const double bubbleMinGap = 8.0;

  // Label chips attached to bubbles
  static const double labelChipHeight = 32.0;
  static const double labelChipGap = 8.0;
  static const double labelChipMaxWidth = 148.0;
  static const double labelChipHorizontalPadding = 12.0;
  static const double labelChipRadius = 16.0;

  // Arc geometry
  static const double arcRadiusMin = 104.0;
  static const double arcRadiusDefault = 128.0;
  static const double arcRadiusMax = 144.0;
  static const double arcMinSpanDeg = 100.0;
  static const double arcDefaultSpanDeg = 132.0;
  static const double arcMaxSpanDeg = 152.0;
  static const double outerRingExtraRadius = 72.0;
  static const double listPanelWidth = 240.0;
  static const double listPanelRadius = 24.0;
  static const double listItemMinHeight = 48.0;

  // Opacity states (always stays discoverable, never invisible while idle)
  static const double activeOpacity = 1.0;
  static const double idleDimOpacity = 0.58;
  static const double scrollDimOpacity = 0.38;
  static const double scrollNudgePx = 8.0;

  // Durations & curves
  static const Duration idleDimDelay = Duration(seconds: 3);
  static const Duration dragActivateDelay = Duration(milliseconds: 300);
  static const Duration bubbleStagger = Duration(milliseconds: 25);
  static const Duration bubbleOpenDuration = Duration(milliseconds: 260);
  static const Duration bubbleCloseDuration = Duration(milliseconds: 180);
  static const Duration hideFadeDuration = Duration(milliseconds: 140);
  static const Duration dimTransitionDuration = Duration(milliseconds: 220);
  static const Duration snapDuration = Duration(milliseconds: 200);
  static const Curve openCurve = Curves.easeOutBack;
  static const Curve closeCurve = Curves.easeInCubic;

  // Tablet Review Queue bottom panel metrics
  static const double reviewPanelMaxHeightRatio = 0.55;
  static const double reviewPanelEmptyHeight = 224.0;
  static const double reviewPanelTwoCardMinWidth = 700.0;
  static const double reviewPanelTwoColListMinWidth = 900.0;
  static const double reviewPanelCardGap = 16.0;
  static const double reviewPanelHandleWidth = 40.0;
  static const double reviewPanelHandleHeight = 4.0;
  static const double reviewPanelHorizontalPadding = 20.0;

  // Minimum safe clearance from floating obstacles (DockAvoidance)
  static const double avoidanceClearance = 12.0;
  static const double safeAreaEdgeMin = 12.0;

  // Scrim opacity (light veil for bubble menu so content remains contextual)
  static const double bubbleScrimOpacityDark = 0.42;
  static const double bubbleScrimOpacityLight = 0.24;
  static const double panelScrimOpacityDark = 0.56;
  static const double panelScrimOpacityLight = 0.38;
}

/// Token-driven visual appearance shared by `DockOrb`, `BubbleMenu`,
/// `BubbleItem`, `DockListPanel`, and `DockScrim`.
@immutable
class DockSkin {
  const DockSkin({
    required this.navOrbBg,
    required this.navOrbFg,
    required this.navOrbBorder,
    required this.addOrbBg,
    required this.addOrbFg,
    required this.addOrbBorder,
    required this.bubbleBg,
    required this.bubbleFg,
    required this.bubbleBorder,
    required this.bubbleSelectedBg,
    required this.bubbleSelectedFg,
    required this.chipBg,
    required this.chipFg,
    required this.chipBorder,
    required this.scrimColor,
    required this.focusRingColor,
    required this.hoverOverlay,
    required this.shadow,
    required this.enableBlur,
    required this.blurSigma,
    required this.panelRadius,
    required this.proStyle,
    required this.isDark,
  });

  final Color navOrbBg;
  final Color navOrbFg;
  final Color navOrbBorder;

  final Color addOrbBg;
  final Color addOrbFg;
  final Color? addOrbBorder;

  final Color bubbleBg;
  final Color bubbleFg;
  final Color bubbleBorder;
  final Color bubbleSelectedBg;
  final Color bubbleSelectedFg;

  final Color chipBg;
  final Color chipFg;
  final Color chipBorder;

  final Color scrimColor;
  final Color focusRingColor;
  final Color hoverOverlay;
  final List<BoxShadow> shadow;
  final bool enableBlur;
  final double blurSigma;
  final double panelRadius;
  final ProStyle? proStyle;
  final bool isDark;

  /// Picks guaranteed high-contrast foreground for any filled surface.
  static Color contrastFgFor(Color background) {
    return background.computeLuminance() > 0.5
        ? const Color(0xFF0A0B0D)
        : const Color(0xFFFFFFFF);
  }

  static DockSkin of(BuildContext context, {bool allowBlur = true}) {
    final ProTokens? pro = context.maybePro;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;

    if (pro != null) {
      final ProStyleSpec spec = ProStyleSpec.forStyle(pro.style);
      final bool useGlass = spec.glassEnabled;
      final bool isPocket = spec.navStyle == ProNavStyle.pocketFloatingPill;
      final Color addBg = isPocket ? pro.pillSelectedBg : pro.brandLime;
      final Color addFg = contrastFgFor(addBg);
      final Color navBg = useGlass
          ? pro.surface.withOpacity(pro.isDark ? 0.90 : 0.94)
          : pro.bgElevated.withOpacity(0.98);
      final Color bubbleBg = useGlass
          ? pro.surface.withOpacity(pro.isDark ? 0.92 : 0.96)
          : pro.bgElevated2;
      final Color selectedBg = isPocket ? pro.pillSelectedBg : pro.brandLime;

      return DockSkin(
        navOrbBg: navBg,
        navOrbFg: pro.textPrimary,
        navOrbBorder: useGlass ? pro.glassBorder : pro.borderStrong,
        addOrbBg: addBg,
        addOrbFg: addFg,
        addOrbBorder: isPocket ? pro.glassBorder : null,
        bubbleBg: bubbleBg,
        bubbleFg: pro.textPrimary,
        bubbleBorder: useGlass ? pro.glassBorder : pro.borderStrong,
        bubbleSelectedBg: selectedBg,
        bubbleSelectedFg: contrastFgFor(selectedBg),
        chipBg: pro.bgElevated2.withOpacity(0.97),
        chipFg: pro.textPrimary,
        chipBorder: useGlass ? pro.glassBorder : pro.borderSubtle,
        scrimColor: Colors.black.withOpacity(
          isDark
              ? DockTokens.bubbleScrimOpacityDark
              : DockTokens.bubbleScrimOpacityLight,
        ),
        focusRingColor: isPocket ? pro.textPrimary : pro.brandLimeText,
        hoverOverlay: pro.textPrimary.withOpacity(0.08),
        shadow: <BoxShadow>[
          pro.shadowAmbient,
          pro.shadowKey,
        ],
        enableBlur: useGlass && allowBlur && allowProBackdropBlur(),
        blurSigma: spec.glassBlurSigma.clamp(0.0, 10.0),
        panelRadius: spec.sheetRadius,
        proStyle: pro.style,
        isDark: isDark,
      );
    }

    // Classic theme (5 presets) — derived purely from Material ColorScheme.
    final Color navBg = scheme.surface.withOpacity(isDark ? 0.94 : 0.97);
    final Color addBg = scheme.primary;
    final Color selectedBg = scheme.primaryContainer;
    final Color shadowColor =
        scheme.shadow.withOpacity(isDark ? 0.34 : 0.14);

    return DockSkin(
      navOrbBg: navBg,
      navOrbFg: scheme.onSurface,
      navOrbBorder: scheme.outlineVariant.withOpacity(isDark ? 0.72 : 0.85),
      addOrbBg: addBg,
      addOrbFg: contrastFgFor(addBg),
      addOrbBorder: null,
      bubbleBg: scheme.surface.withOpacity(isDark ? 0.96 : 0.98),
      bubbleFg: scheme.onSurface,
      bubbleBorder: scheme.outlineVariant.withOpacity(isDark ? 0.68 : 0.82),
      bubbleSelectedBg: selectedBg,
      bubbleSelectedFg: contrastFgFor(selectedBg),
      chipBg: Color.alphaBlend(
        scheme.onSurface.withOpacity(isDark ? 0.10 : 0.04),
        scheme.surface,
      ),
      chipFg: scheme.onSurface,
      chipBorder: scheme.outlineVariant.withOpacity(0.75),
      scrimColor: Colors.black.withOpacity(
        isDark
            ? DockTokens.bubbleScrimOpacityDark
            : DockTokens.bubbleScrimOpacityLight,
      ),
      focusRingColor: scheme.primary,
      hoverOverlay: scheme.onSurface.withOpacity(0.07),
      shadow: <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
      enableBlur: false,
      blurSigma: 0.0,
      panelRadius: 24.0,
      proStyle: null,
      isDark: isDark,
    );
  }
}

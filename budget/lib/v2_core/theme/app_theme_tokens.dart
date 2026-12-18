import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Complete semantic theme token set for EZWallet's unified background,
/// surfaces, typography, financial amounts, and status bar contrast.
@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  final Color bgBase;
  final List<Color> bgGradientStops;
  final List<Color> blobColors;
  final Color surface;
  final Color surfaceAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color income;
  final Color expense;
  final Color divider;
  final Brightness statusBarBrightness;

  const AppThemeTokens({
    required this.bgBase,
    required this.bgGradientStops,
    required this.blobColors,
    required this.surface,
    required this.surfaceAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.income,
    required this.expense,
    required this.divider,
    required this.statusBarBrightness,
  });

  bool get isDark => statusBarBrightness == Brightness.dark;

  /// Frosted header fill (0.92 opacity of background base) so scrolled list
  /// content never bleeds through the status bar or header title.
  Color get headerSurface => bgBase.withOpacity(0.92);

  /// Fully opaque sticky date header surface harmonized with [bgBase] so
  /// underlying transaction cards never show through or clip visually.
  Color get stickyHeaderSurface => bgBase;

  Color get cardBorder => isDark
      ? Colors.white.withOpacity(0.06)
      : Colors.black.withOpacity(0.06);

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: Colors.black.withOpacity(0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];

  SystemUiOverlayStyle get systemUiOverlayStyle {
    final iconBrightness = isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: statusBarBrightness,
      statusBarIconBrightness: iconBrightness,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: iconBrightness,
      systemNavigationBarContrastEnforced: false,
    );
  }

  /// Ensures [color] has readable contrast in dark mode by lifting very dark
  /// solid accents along the same hue so they meet WCAG AA on `#1A2033`.
  static Color _readableDarkAccent(Color color) {
    final hsl = HSLColor.fromColor(color);
    if (hsl.lightness >= 0.62) return color;
    return hsl.withLightness(0.64).toColor();
  }

  /// Solid-color fallback tokens when no gallery theme is active.
  factory AppThemeTokens.solid({
    required Brightness brightness,
    required Color accentColor,
    bool forceFullDark = false,
  }) {
    final isDark = brightness == Brightness.dark;
    if (isDark) {
      final Color base = forceFullDark
          ? const Color(0xFF000000)
          : const Color(0xFF0E121B);
      final Color card = forceFullDark
          ? const Color(0xE6141824)
          : const Color(0xE61A2033);
      return AppThemeTokens(
        bgBase: base,
        bgGradientStops: [base, base],
        blobColors: const [],
        surface: card,
        surfaceAlt: const Color(0xFF22293E),
        textPrimary: const Color(0xFFF3F6FC),
        textSecondary: const Color(0xFFA2AEC4),
        accent: _readableDarkAccent(accentColor),
        income: const Color(0xFF34D399),
        expense: const Color(0xFFFB7185),
        divider: const Color(0x14FFFFFF),
        statusBarBrightness: Brightness.dark,
      );
    }

    return AppThemeTokens(
      bgBase: const Color(0xFFF6F5F4),
      bgGradientStops: const [Color(0xFFF6F5F4), Color(0xFFF6F5F4)],
      blobColors: const [],
      surface: const Color(0xEBFFFFFF),
      surfaceAlt: const Color(0xFFEFEDEA),
      textPrimary: const Color(0xFF141414),
      textSecondary: const Color(0xFF5C5852),
      accent: accentColor,
      income: const Color(0xFF157A3D),
      expense: const Color(0xFFC62828),
      divider: const Color(0x14000000),
      statusBarBrightness: Brightness.light,
    );
  }

  @override
  AppThemeTokens copyWith({
    Color? bgBase,
    List<Color>? bgGradientStops,
    List<Color>? blobColors,
    Color? surface,
    Color? surfaceAlt,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? income,
    Color? expense,
    Color? divider,
    Brightness? statusBarBrightness,
  }) {
    return AppThemeTokens(
      bgBase: bgBase ?? this.bgBase,
      bgGradientStops: bgGradientStops ?? this.bgGradientStops,
      blobColors: blobColors ?? this.blobColors,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accent: accent ?? this.accent,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      divider: divider ?? this.divider,
      statusBarBrightness: statusBarBrightness ?? this.statusBarBrightness,
    );
  }

  static List<Color> _lerpColorList(
    List<Color> a,
    List<Color> b,
    double t, {
    required Color fallback,
  }) {
    final maxLen = a.length > b.length ? a.length : b.length;
    if (maxLen == 0) return const [];
    return List<Color>.generate(maxLen, (i) {
      final Color ca =
          i < a.length ? a[i] : (a.isNotEmpty ? a.last : fallback.withOpacity(0));
      final Color cb =
          i < b.length ? b[i] : (b.isNotEmpty ? b.last : fallback.withOpacity(0));
      return Color.lerp(ca, cb, t) ?? cb;
    });
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    return AppThemeTokens(
      bgBase: Color.lerp(bgBase, other.bgBase, t)!,
      bgGradientStops: _lerpColorList(
        bgGradientStops,
        other.bgGradientStops,
        t,
        fallback: bgBase,
      ),
      blobColors: _lerpColorList(
        blobColors,
        other.blobColors,
        t,
        fallback: Colors.transparent,
      ),
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      statusBarBrightness:
          t < 0.5 ? statusBarBrightness : other.statusBarBrightness,
    );
  }
}

extension AppThemeTokensContext on BuildContext {
  AppThemeTokens get appTokens {
    final ext = Theme.of(this).extension<AppThemeTokens>();
    if (ext != null) return ext;
    final theme = Theme.of(this);
    return AppThemeTokens.solid(
      brightness: theme.brightness,
      accentColor: theme.colorScheme.primary,
    );
  }
}

// Path: lib/core/theme/pro_tokens.dart
import 'package:flutter/material.dart';

/// Nguồn chân lý duy nhất (Single Source of Truth) cho toàn bộ màu sắc,
/// bóng đổ và gradient của Pro Theme (phong cách OKX Dark / Light).
@immutable
class ProTokens extends ThemeExtension<ProTokens> {
  const ProTokens({
    required this.brightness,
    // Nền
    required this.bgBase,
    required this.bgElevated,
    required this.bgElevated2,
    // Bề mặt
    required this.surface,
    required this.surfaceHigh,
    required this.surfacePressed,
    // Viền
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderGlow,
    // Chữ
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textOnAccent,
    // Accent
    required this.accent,
    required this.accentSoft,
    required this.accentGlow,
    // Ngữ nghĩa tài chính & trạng thái
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    // Bảng màu Category (10 màu đồng bộ độ sáng/bão hoà)
    required this.categoryPalette,
    // Bóng & highlight
    required this.shadowAmbient,
    required this.shadowKey,
    required this.innerHighlight,
    // Gradient
    required this.gradCard,
    required this.gradHero,
    required this.gradButton,
    required this.gradChartFill,
  });

  final Brightness brightness;

  // Nền
  final Color bgBase;
  final Color bgElevated;
  final Color bgElevated2;

  // Bề mặt
  final Color surface;
  final Color surfaceHigh;
  final Color surfacePressed;

  // Viền
  final Color borderSubtle;
  final Color borderStrong;
  final Color borderGlow;

  // Chữ
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textOnAccent;

  // Accent
  final Color accent;
  final Color accentSoft;
  final Color accentGlow;

  // Ngữ nghĩa tài chính & trạng thái
  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;

  // 10 màu category (Food, Transport, Shopping, Bills, Health, Edu, Invest, Leisure, Travel, Other)
  final List<Color> categoryPalette;

  // Bóng 2 lớp + highlight cạnh trên
  final BoxShadow shadowAmbient;
  final BoxShadow shadowKey;
  final Color innerHighlight;

  // Gradient
  final LinearGradient gradCard;
  final LinearGradient gradHero;
  final LinearGradient gradButton;
  final LinearGradient gradChartFill;

  bool get isDark => brightness == Brightness.dark;

  /// Truy xuất an toàn màu category theo chỉ số.
  Color categoryColor(int index) {
    if (categoryPalette.isEmpty) return accent;
    return categoryPalette[index.abs() % categoryPalette.length];
  }

  /// Pro Dark (OKX-inspired, nền đen sâu, tương phản >= 4.5:1 cho chữ thường).
  static const ProTokens dark = ProTokens(
    brightness: Brightness.dark,
    bgBase: Color(0xFF000000),
    bgElevated: Color(0xFF0A0A0B),
    bgElevated2: Color(0xFF121215),
    surface: Color(0xFF141416),
    surfaceHigh: Color(0xFF1C1C20),
    surfacePressed: Color(0xFF232329),
    borderSubtle: Color(0xFF26262B),
    borderStrong: Color(0xFF35353D),
    borderGlow: Color(0x14FFFFFF), // white @ 8%
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB0B0BA),
    textTertiary: Color(0xFF898994),
    textOnAccent: Color(0xFF000000),
    accent: Color(0xFFFFFFFF),
    accentSoft: Color(0x1FFFFFFF), // white @ 12%
    accentGlow: Color(0x26FFFFFF), // white @ 15%
    income: Color(0xFF2BD67B),
    incomeSoft: Color(0x1F2BD67B),
    expense: Color(0xFFFF5470),
    expenseSoft: Color(0x1FFF5470),
    warning: Color(0xFFF5A524),
    warningSoft: Color(0x1FF5A524),
    info: Color(0xFF38BDF8),
    infoSoft: Color(0x1F38BDF8),
    categoryPalette: <Color>[
      Color(0xFF38BDF8), // Sky
      Color(0xFF2BD67B), // Emerald
      Color(0xFFF5A524), // Amber
      Color(0xFFFF5470), // Rose
      Color(0xFFA78BFA), // Violet
      Color(0xFF2DD4BF), // Teal
      Color(0xFFFB923C), // Orange
      Color(0xFF60A5FA), // Blue
      Color(0xFFF472B6), // Pink
      Color(0xFF94A3B8), // Slate
    ],
    shadowAmbient: BoxShadow(
      color: Color(0x66000000),
      offset: Offset(0, 2),
      blurRadius: 6,
    ),
    shadowKey: BoxShadow(
      color: Color(0x99000000),
      offset: Offset(0, 10),
      blurRadius: 24,
      spreadRadius: -4,
    ),
    innerHighlight: Color(0x14FFFFFF),
    gradCard: LinearGradient(
      begin: Alignment(-0.34, -1.0), // ~160 độ
      end: Alignment(0.34, 1.0),
      colors: <Color>[
        Color(0xFF1C1C20),
        Color(0xFF141416),
      ],
    ),
    gradHero: LinearGradient(
      begin: Alignment(-0.4, -1.0),
      end: Alignment(0.4, 1.0),
      colors: <Color>[
        Color(0xFF222228),
        Color(0xFF141416),
      ],
    ),
    gradButton: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFFFFFFFF),
        Color(0xFFE4E4E7),
      ],
    ),
    gradChartFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0x472BD67B), // 28%
        Color(0x002BD67B), // 0%
      ],
    ),
  );

  /// Pro Light (sạch, nổi khối mềm, tương phản >= 4.5:1 cho chữ thường).
  static const ProTokens light = ProTokens(
    brightness: Brightness.light,
    bgBase: Color(0xFFF4F5F7),
    bgElevated: Color(0xFFECEEF2),
    bgElevated2: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFAFAFB),
    surfacePressed: Color(0xFFF0F1F4),
    borderSubtle: Color(0xFFE8E9ED),
    borderStrong: Color(0xFFD4D6DE),
    borderGlow: Color(0xCCFFFFFF), // white @ 80%
    textPrimary: Color(0xFF0B0B0F),
    textSecondary: Color(0xFF4E4E5A),
    textTertiary: Color(0xFF676773),
    textOnAccent: Color(0xFFFFFFFF),
    accent: Color(0xFF0B0B0F),
    accentSoft: Color(0x140B0B0F), // 8%
    accentGlow: Color(0x1A0B0B0F), // 10%
    income: Color(0xFF0A7848),
    incomeSoft: Color(0x1A0A7848),
    expense: Color(0xFFC81E45),
    expenseSoft: Color(0x1AC81E45),
    warning: Color(0xFFA35200),
    warningSoft: Color(0x1AA35200),
    info: Color(0xFF0369A1),
    infoSoft: Color(0x1A0369A1),
    categoryPalette: <Color>[
      Color(0xFF0369A1), // Sky
      Color(0xFF0A7848), // Emerald
      Color(0xFFA35200), // Amber
      Color(0xFFC81E45), // Rose
      Color(0xFF7C3AED), // Violet
      Color(0xFF0F766E), // Teal
      Color(0xFFC2410C), // Orange
      Color(0xFF1D4ED8), // Blue
      Color(0xFFBE185D), // Pink
      Color(0xFF475569), // Slate
    ],
    shadowAmbient: BoxShadow(
      color: Color(0x0F101828), // rgba(16, 24, 40, .06)
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
    shadowKey: BoxShadow(
      color: Color(0x14101828), // rgba(16, 24, 40, .08)
      offset: Offset(0, 8),
      blurRadius: 24,
    ),
    innerHighlight: Color(0xCCFFFFFF),
    gradCard: LinearGradient(
      begin: Alignment(-0.34, -1.0), // ~160 độ
      end: Alignment(0.34, 1.0),
      colors: <Color>[
        Color(0xFFFFFFFF),
        Color(0xFFFAFAFB),
      ],
    ),
    gradHero: LinearGradient(
      begin: Alignment(-0.4, -1.0),
      end: Alignment(0.4, 1.0),
      colors: <Color>[
        Color(0xFFFFFFFF),
        Color(0xFFF4F5F8),
      ],
    ),
    gradButton: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFF1F1F26),
        Color(0xFF0B0B0F),
      ],
    ),
    gradChartFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0x380A7848), // 22%
        Color(0x000A7848), // 0%
      ],
    ),
  );

  @override
  ProTokens copyWith({
    Brightness? brightness,
    Color? bgBase,
    Color? bgElevated,
    Color? bgElevated2,
    Color? surface,
    Color? surfaceHigh,
    Color? surfacePressed,
    Color? borderSubtle,
    Color? borderStrong,
    Color? borderGlow,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textOnAccent,
    Color? accent,
    Color? accentSoft,
    Color? accentGlow,
    Color? income,
    Color? incomeSoft,
    Color? expense,
    Color? expenseSoft,
    Color? warning,
    Color? warningSoft,
    Color? info,
    Color? infoSoft,
    List<Color>? categoryPalette,
    BoxShadow? shadowAmbient,
    BoxShadow? shadowKey,
    Color? innerHighlight,
    LinearGradient? gradCard,
    LinearGradient? gradHero,
    LinearGradient? gradButton,
    LinearGradient? gradChartFill,
  }) {
    return ProTokens(
      brightness: brightness ?? this.brightness,
      bgBase: bgBase ?? this.bgBase,
      bgElevated: bgElevated ?? this.bgElevated,
      bgElevated2: bgElevated2 ?? this.bgElevated2,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      surfacePressed: surfacePressed ?? this.surfacePressed,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      borderGlow: borderGlow ?? this.borderGlow,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textOnAccent: textOnAccent ?? this.textOnAccent,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentGlow: accentGlow ?? this.accentGlow,
      income: income ?? this.income,
      incomeSoft: incomeSoft ?? this.incomeSoft,
      expense: expense ?? this.expense,
      expenseSoft: expenseSoft ?? this.expenseSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      categoryPalette: categoryPalette ?? this.categoryPalette,
      shadowAmbient: shadowAmbient ?? this.shadowAmbient,
      shadowKey: shadowKey ?? this.shadowKey,
      innerHighlight: innerHighlight ?? this.innerHighlight,
      gradCard: gradCard ?? this.gradCard,
      gradHero: gradHero ?? this.gradHero,
      gradButton: gradButton ?? this.gradButton,
      gradChartFill: gradChartFill ?? this.gradChartFill,
    );
  }

  @override
  ProTokens lerp(covariant ThemeExtension<ProTokens>? other, double t) {
    if (other is! ProTokens) return this;
    return ProTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      bgBase: Color.lerp(bgBase, other.bgBase, t) ?? bgBase,
      bgElevated: Color.lerp(bgElevated, other.bgElevated, t) ?? bgElevated,
      bgElevated2: Color.lerp(bgElevated2, other.bgElevated2, t) ?? bgElevated2,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t) ?? surfaceHigh,
      surfacePressed:
          Color.lerp(surfacePressed, other.surfacePressed, t) ?? surfacePressed,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      borderGlow: Color.lerp(borderGlow, other.borderGlow, t) ?? borderGlow,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textTertiary:
          Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      textOnAccent:
          Color.lerp(textOnAccent, other.textOnAccent, t) ?? textOnAccent,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t) ?? accentSoft,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t) ?? accentGlow,
      income: Color.lerp(income, other.income, t) ?? income,
      incomeSoft: Color.lerp(incomeSoft, other.incomeSoft, t) ?? incomeSoft,
      expense: Color.lerp(expense, other.expense, t) ?? expense,
      expenseSoft: Color.lerp(expenseSoft, other.expenseSoft, t) ?? expenseSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      info: Color.lerp(info, other.info, t) ?? info,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t) ?? infoSoft,
      categoryPalette: _lerpColorList(categoryPalette, other.categoryPalette, t),
      shadowAmbient:
          BoxShadow.lerp(shadowAmbient, other.shadowAmbient, t) ?? shadowAmbient,
      shadowKey: BoxShadow.lerp(shadowKey, other.shadowKey, t) ?? shadowKey,
      innerHighlight:
          Color.lerp(innerHighlight, other.innerHighlight, t) ?? innerHighlight,
      gradCard:
          LinearGradient.lerp(gradCard, other.gradCard, t) ?? gradCard,
      gradHero:
          LinearGradient.lerp(gradHero, other.gradHero, t) ?? gradHero,
      gradButton:
          LinearGradient.lerp(gradButton, other.gradButton, t) ?? gradButton,
      gradChartFill:
          LinearGradient.lerp(gradChartFill, other.gradChartFill, t) ??
              gradChartFill,
    );
  }

  static List<Color> _lerpColorList(List<Color> a, List<Color> b, double t) {
    final int len = a.length < b.length ? a.length : b.length;
    return List<Color>.generate(
      len,
      (int i) => Color.lerp(a[i], b[i], t) ?? a[i],
      growable: false,
    );
  }
}

extension ProTokensContext on BuildContext {
  /// Lấy [ProTokens] từ Theme hiện tại; tự động fallback theo Brightness
  /// nếu màn hình chưa đăng ký extension để tránh null crash.
  ProTokens get pro {
    final ThemeData theme = Theme.of(this);
    final ProTokens? ext = theme.extension<ProTokens>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark
        ? ProTokens.dark
        : ProTokens.light;
  }

  /// Trả về null nếu app đang ở Classic Theme (chưa gắn ProTokens).
  ProTokens? get maybePro => Theme.of(this).extension<ProTokens>();
}

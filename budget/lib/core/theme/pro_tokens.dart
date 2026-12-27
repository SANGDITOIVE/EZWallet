// Path: lib/core/theme/pro_tokens.dart
import 'package:flutter/material.dart';

import 'app_style.dart';

/// Nguồn chân lý duy nhất (Single Source of Truth) cho toàn bộ màu sắc,
/// bóng đổ và gradient của Pro Theme:
/// - `ProTokens.dark` / `ProTokens.okxDark` (OKX obsidian + Electric Lime)
/// - `ProTokens.light` / `ProTokens.okxLight` (OKX studio white + carbon)
/// - `ProTokens.pocketLight` (Pocket Glass: xám hồng ấm + kính mờ + pastel gạch chéo)
/// - `ProTokens.pocketDark` (Pocket Glass chuyển thể tối — không có ảnh gốc tham chiếu)
@immutable
class ProTokens extends ThemeExtension<ProTokens> {
  static ProTokens of(BuildContext context) => context.pro;

  const ProTokens({
    required this.brightness,
    this.style = ProStyle.okx,
    // Nền
    required this.bgBase,
    this.bgGradientBottom,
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
    // Brand Electric Lime (OKX-inspired accent system)
    required this.brandLime,
    required this.brandLimeText,
    required this.brandLimeSoft,
    required this.ambientGlowColor,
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
    // Nhóm kính / pill / hoạ tiết / biểu đồ (mở rộng cho Pocket Glass)
    this.glassFill = const Color(0x00FFFFFF),
    this.glassBorder = const Color(0x16FFFFFF),
    this.glassHighlight = const Color(0x14FFFFFF),
    this.hatchColor = const Color(0x1AFFFFFF),
    this.hatchTrackColor = const Color(0xFF1F1F26),
    this.pillSelectedBg = const Color(0xFFC3FF26),
    this.pillSelectedFg = const Color(0xFF0A0B0D),
    this.pillUnselectedBorder = const Color(0xFF31313B),
    this.gradProgress = const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[Color(0xFFC3FF26), Color(0xFF2BD67B)],
    ),
    this.donutPalette = const <Color>[
      Color(0xFFC3FF26),
      Color(0xFF2BD67B),
      Color(0xFF475569),
      Color(0xFFD4D4D8),
    ],
    this.barPalette = const <Color>[
      Color(0xFFC3FF26),
      Color(0xFF2BD67B),
      Color(0xFF64748B),
    ],
    this.cardRadius = 16.0,
    this.smallCardRadius = 12.0,
  });

  final Brightness brightness;
  final ProStyle style;

  // Nền
  final Color bgBase;
  final Color? bgGradientBottom;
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

  // Brand Electric Lime (OKX-inspired accent system)
  final Color brandLime;
  final Color brandLimeText;
  final Color brandLimeSoft;
  final Color ambientGlowColor;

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

  // Nhóm kính / pill / hoạ tiết / biểu đồ (Pocket Glass & dùng chung)
  final Color glassFill;
  final Color glassBorder;
  final Color glassHighlight;
  final Color hatchColor;
  final Color hatchTrackColor;
  final Color pillSelectedBg;
  final Color pillSelectedFg;
  final Color pillUnselectedBorder;
  final LinearGradient gradProgress;
  final List<Color> donutPalette;
  final List<Color> barPalette;
  final double cardRadius;
  final double smallCardRadius;

  bool get isDark => brightness == Brightness.dark;
  bool get isPocket => style == ProStyle.pocketGlass;

  /// Truy xuất an toàn màu category theo chỉ số.
  Color categoryColor(int index) {
    if (categoryPalette.isEmpty) return accent;
    return categoryPalette[index.abs() % categoryPalette.length];
  }

  /// Chọn biến thể token theo `(ProStyle, Brightness)`.
  static ProTokens resolve(ProStyle style, Brightness brightness) {
    if (style == ProStyle.pocketGlass) {
      return brightness == Brightness.dark ? pocketDark : pocketLight;
    }
    return brightness == Brightness.dark ? okxDark : okxLight;
  }

  /// Pro Dark (OKX-inspired: obsidian + Electric Lime #C3FF26 + ambient glow).
  static const ProTokens dark = ProTokens(
    brightness: Brightness.dark,
    style: ProStyle.okx,
    bgBase: Color(0xFF000000),
    bgElevated: Color(0xFF0B0B0D),
    bgElevated2: Color(0xFF121215),
    surface: Color(0xFF121215),
    surfaceHigh: Color(0xFF1A1A1F),
    surfacePressed: Color(0xFF232329),
    borderSubtle: Color(0xFF1F1F26),
    borderStrong: Color(0xFF31313B),
    borderGlow: Color(0x16FFFFFF), // white @ 8.6%
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB4B4BE),
    textTertiary: Color(0xFF8F8F9B),
    textOnAccent: Color(0xFF0A0B0D),
    accent: Color(0xFFC3FF26),
    accentSoft: Color(0x1FC3FF26), // lime @ 12%
    accentGlow: Color(0x33C3FF26), // lime @ 20%
    brandLime: Color(0xFFC3FF26),
    brandLimeText: Color(0xFFC3FF26),
    brandLimeSoft: Color(0x1FC3FF26),
    ambientGlowColor: Color(0x2EC3FF26),
    income: Color(0xFF2BD67B),
    incomeSoft: Color(0x1F2BD67B),
    expense: Color(0xFFFF5470),
    expenseSoft: Color(0x1FFF5470),
    warning: Color(0xFFF5A524),
    warningSoft: Color(0x1FF5A524),
    info: Color(0xFF38BDF8),
    infoSoft: Color(0x1F38BDF8),
    // Cohesive OKX fintech palette anchored on Electric Lime + Slate/Emerald/Silver
    categoryPalette: <Color>[
      Color(0xFFC3FF26), // Electric Lime (primary focal slice)
      Color(0xFF2BD67B), // Emerald
      Color(0xFF475569), // Cool Slate
      Color(0xFFD4D4D8), // Titanium Silver
      Color(0xFF84CC16), // Moss Lime
      Color(0xFF38BDF8), // Soft Ice Blue
      Color(0xFF64748B), // Steel Grey
      Color(0xFF10B981), // Deep Mint
      Color(0xFF94A3B8), // Fog Slate
      Color(0xFF334155), // Obsidian Slate
    ],
    shadowAmbient: BoxShadow(
      color: Color(0x66000000),
      offset: Offset(0, 2),
      blurRadius: 6,
    ),
    shadowKey: BoxShadow(
      color: Color(0xA6000000),
      offset: Offset(0, 10),
      blurRadius: 24,
      spreadRadius: -4,
    ),
    innerHighlight: Color(0x14FFFFFF),
    gradCard: LinearGradient(
      begin: Alignment(-0.34, -1.0), // ~160 độ
      end: Alignment(0.34, 1.0),
      colors: <Color>[
        Color(0xFF1A1A1F),
        Color(0xFF111114),
      ],
    ),
    gradHero: LinearGradient(
      begin: Alignment(-0.4, -1.0),
      end: Alignment(0.4, 1.0),
      colors: <Color>[
        Color(0xFF1E2216), // faint warm obsidian-lime sheen
        Color(0xFF111114),
      ],
    ),
    gradButton: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFFD0FF4D),
        Color(0xFFB8F518),
      ],
    ),
    gradChartFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0x45C3FF26), // 27%
        Color(0x00C3FF26), // 0%
      ],
    ),
  );

  /// Alias tường minh cho OKX Dark.
  static const ProTokens okxDark = dark;

  /// Pro Light (studio white #F6F7F9 + carbon primary #0D0E12 + deep lime-olive AA text).
  static const ProTokens light = ProTokens(
    brightness: Brightness.light,
    style: ProStyle.okx,
    bgBase: Color(0xFFF6F7F9),
    bgElevated: Color(0xFFECEEF2),
    bgElevated2: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFAFAFC),
    surfacePressed: Color(0xFFEFF1F4),
    borderSubtle: Color(0xFFE6E8EE),
    borderStrong: Color(0xFFD2D5DF),
    borderGlow: Color(0xCCFFFFFF), // white @ 80%
    textPrimary: Color(0xFF0D0E12),
    textSecondary: Color(0xFF4E4E5A),
    textTertiary: Color(0xFF646470),
    textOnAccent: Color(0xFFFFFFFF),
    accent: Color(0xFF0D0E12),
    accentSoft: Color(0x140D0E12), // 8%
    accentGlow: Color(0x1A0D0E12), // 10%
    brandLime: Color(0xFFC3FF26),
    brandLimeText: Color(0xFF3F6212),
    brandLimeSoft: Color(0x26A3E635),
    ambientGlowColor: Color(0x1AA3E635),
    income: Color(0xFF0A7848),
    incomeSoft: Color(0x1A0A7848),
    expense: Color(0xFFC81E45),
    expenseSoft: Color(0x1AC81E45),
    warning: Color(0xFFA35200),
    warningSoft: Color(0x1AA35200),
    info: Color(0xFF0369A1),
    infoSoft: Color(0x1A0369A1),
    // High-contrast Pro Light palette: preserves the refined editorial vibe while
    // ensuring every adjacent pie slice & legend dot is immediately distinguishable.
    categoryPalette: <Color>[
      Color(0xFF111827), // Deep Carbon
      Color(0xFF65A30D), // Electric Olive Lime
      Color(0xFF0284C7), // Clear Ocean Blue
      Color(0xFFD97706), // Warm Amber
      Color(0xFF0D9488), // Crisp Teal
      Color(0xFFE11D48), // Coral Rose
      Color(0xFF4F46E5), // Royal Indigo
      Color(0xFF16A34A), // Emerald Green
      Color(0xFF9333EA), // Deep Violet
      Color(0xFF64748B), // Cool Slate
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
    glassFill: Color(0x00FFFFFF),
    glassBorder: Color(0xCCFFFFFF),
    glassHighlight: Color(0xCCFFFFFF),
    hatchColor: Color(0x140D0E12),
    hatchTrackColor: Color(0xFFECEEF2),
    pillSelectedBg: Color(0xFF0D0E12),
    pillSelectedFg: Color(0xFFFFFFFF),
    pillUnselectedBorder: Color(0xFFD2D5DF),
    gradProgress: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[Color(0xFF0D0E12), Color(0xFF3F6212)],
    ),
    donutPalette: <Color>[
      Color(0xFF111827),
      Color(0xFF65A30D),
      Color(0xFF0284C7),
      Color(0xFFD97706),
    ],
    barPalette: <Color>[
      Color(0xFF111827),
      Color(0xFF65A30D),
      Color(0xFF64748B),
    ],
  );

  /// Alias tường minh cho OKX Light.
  static const ProTokens okxLight = light;

  /// Pocket Glass Light (theo 5 ảnh tham chiếu "Pocket": xám hồng ấm + kính mờ
  /// + pill đen chữ trắng + gradient tím oải hương → san hô + hoạ tiết gạch chéo).
  static const ProTokens pocketLight = ProTokens(
    brightness: Brightness.light,
    style: ProStyle.pocketGlass,
    bgBase: Color(0xFFF1EDEE),
    bgGradientBottom: Color(0xFFEAE4E6),
    bgElevated: Color(0xFFF6F2F4),
    bgElevated2: Color(0xFFFAF8F9),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFAF8F9),
    surfacePressed: Color(0xFFEDE8EA),
    borderSubtle: Color(0xFFE5DDE1),
    borderStrong: Color(0xFFD2C8CE),
    borderGlow: Color(0xB3FFFFFF), // white @ 70%
    textPrimary: Color(0xFF111114),
    textSecondary: Color(0xFF625E66), // >= 5.5:1 on #FAF8F9 / #FFFFFF
    textTertiary: Color(0xFF706B75), // >= 4.5:1 on #FFFFFF
    textOnAccent: Color(0xFFFFFFFF),
    accent: Color(0xFF0F0F12),
    accentSoft: Color(0x140F0F12),
    accentGlow: Color(0x1F0F0F12),
    brandLime: Color(0xFF0F0F12), // nút chính Pocket dùng đen pill, không lime
    brandLimeText: Color(0xFF5D46B8), // tím đậm đọc tốt trên nền sáng
    brandLimeSoft: Color(0x24B79CFF),
    ambientGlowColor: Color(0x2EB79CFF), // ánh oải hương dịu ở header
    income: Color(0xFF0A7848),
    incomeSoft: Color(0x1A0A7848),
    expense: Color(0xFF9A1C3F), // đỏ rượu hài hoà cột biểu đồ Pocket
    expenseSoft: Color(0x1A9A1C3F),
    warning: Color(0xFF9E4B16),
    warningSoft: Color(0x1AF6B48F),
    info: Color(0xFF1D6296),
    infoSoft: Color(0x248FCBF0),
    categoryPalette: <Color>[
      Color(0xFFA995F2), // Lavender
      Color(0xFF8FCBF0), // Sky Blue
      Color(0xFFD77BB0), // Orchid Pink
      Color(0xFFF28E7E), // Coral
      Color(0xFF9A1C3F), // Wine Red
      Color(0xFFF6B48F), // Warm Peach
      Color(0xFF7D9EC0), // Dusty Blue
      Color(0xFFB39DDB), // Soft Lilac
      Color(0xFFE091A8), // Dusty Rose
      Color(0xFF8E8A91), // Warm Slate
    ],
    shadowAmbient: BoxShadow(
      color: Color(0x0D3C2846), // rgba(60, 40, 70, .05)
      offset: Offset(0, 2),
      blurRadius: 8,
    ),
    shadowKey: BoxShadow(
      color: Color(0x143C2846), // rgba(60, 40, 70, .08)
      offset: Offset(0, 12),
      blurRadius: 32,
      spreadRadius: -4,
    ),
    innerHighlight: Color(0xCCFFFFFF),
    gradCard: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        Color(0xFFFFFFFF),
        Color(0xFFFAF7F8),
      ],
    ),
    gradHero: LinearGradient(
      begin: Alignment(-0.5, -1.0),
      end: Alignment(0.6, 1.0),
      colors: <Color>[
        Color(0xE6FFFFFF), // kính trắng mờ sương
        Color(0xCCF7EFF4),
      ],
    ),
    gradButton: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFF1D1D22),
        Color(0xFF0F0F12),
      ],
    ),
    gradChartFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0x47B79CFF),
        Color(0x00FF8F85),
      ],
    ),
    glassFill: Color(0xA6FFFFFF), // white @ 65%
    glassBorder: Color(0xB3FFFFFF), // white @ 70%
    glassHighlight: Color(0xE6FFFFFF),
    hatchColor: Color(0x1F5E4D6B),
    hatchTrackColor: Color(0xFFEDE7EC),
    pillSelectedBg: Color(0xFF0F0F12),
    pillSelectedFg: Color(0xFFFFFFFF),
    pillUnselectedBorder: Color(0xFFD2C8CE),
    gradProgress: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[
        Color(0xFFB79CFF), // tím oải hương
        Color(0xFFFF8F85), // san hô
      ],
    ),
    donutPalette: <Color>[
      Color(0xFF8FCBF0), // xanh trời
      Color(0xFFA995F2), // oải hương
      Color(0xFFD77BB0), // hồng-tím
      Color(0xFFF28E7E), // san hô
    ],
    barPalette: <Color>[
      Color(0xFF9A1C3F), // đỏ rượu
      Color(0xFFA9CBE8), // xanh nhạt
      Color(0xFFF6B48F), // đào
    ],
    cardRadius: 28.0,
    smallCardRadius: 20.0,
  );

  /// Pocket Glass Dark (BẢN CHUYỂN THỂ — không có ảnh gốc tham chiếu).
  /// Đảo màu pill chọn (trắng chữ đen), giữ gradient tím → san hô tăng sáng ~10%.
  static const ProTokens pocketDark = ProTokens(
    brightness: Brightness.dark,
    style: ProStyle.pocketGlass,
    bgBase: Color(0xFF0E0D12),
    bgGradientBottom: Color(0xFF15131A),
    bgElevated: Color(0xFF1A1821),
    bgElevated2: Color(0xFF201D28),
    surface: Color(0xFF1A1821),
    surfaceHigh: Color(0xFF221F2B),
    surfacePressed: Color(0xFF2A2635),
    borderSubtle: Color(0xFF2B2736),
    borderStrong: Color(0xFF3E384D),
    borderGlow: Color(0x24FFFFFF), // white @ 14%
    textPrimary: Color(0xFFF5F3F6),
    textSecondary: Color(0xFFB0AAB8), // >= 6:1 on #1A1821
    textTertiary: Color(0xFF9B97A3), // >= 4.7:1 on #1A1821
    textOnAccent: Color(0xFF0E0D12),
    accent: Color(0xFFF5F3F6),
    accentSoft: Color(0x1FF5F3F6),
    accentGlow: Color(0x2EC4ACFF),
    brandLime: Color(0xFFF5F3F6), // nút chính đảo màu: trắng chữ đen
    brandLimeText: Color(0xFFC4ACFF), // oải hương sáng đạt contrast AA
    brandLimeSoft: Color(0x24C4ACFF),
    ambientGlowColor: Color(0x2AC4ACFF),
    income: Color(0xFF4ADE80),
    incomeSoft: Color(0x1F4ADE80),
    expense: Color(0xFFFF7A90),
    expenseSoft: Color(0x1FFF7A90),
    warning: Color(0xFFF7B98E),
    warningSoft: Color(0x1FF7B98E),
    info: Color(0xFF9BD4F5),
    infoSoft: Color(0x1F9BD4F5),
    categoryPalette: <Color>[
      Color(0xFFC4ACFF), // Soft Lavender (boosted)
      Color(0xFF9CD6F7), // Sky Blue
      Color(0xFFE392C2), // Orchid Pink
      Color(0xFFFF9F94), // Coral
      Color(0xFFC84366), // Wine Rose
      Color(0xFFFAC2A0), // Warm Peach
      Color(0xFF90B4D8), // Mist Blue
      Color(0xFFD0C0F5), // Light Lilac
      Color(0xFFECA8BA), // Blush Rose
      Color(0xFF9B97A3), // Warm Fog
    ],
    shadowAmbient: BoxShadow(
      color: Color(0x55000000),
      offset: Offset(0, 2),
      blurRadius: 8,
    ),
    shadowKey: BoxShadow(
      color: Color(0x88000000),
      offset: Offset(0, 12),
      blurRadius: 32,
      spreadRadius: -4,
    ),
    innerHighlight: Color(0x1FFFFFFF),
    gradCard: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        Color(0xFF211E2B),
        Color(0xFF181620),
      ],
    ),
    gradHero: LinearGradient(
      begin: Alignment(-0.5, -1.0),
      end: Alignment(0.6, 1.0),
      colors: <Color>[
        Color(0xFF272235),
        Color(0xFF181620),
      ],
    ),
    gradButton: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFFFFFFFF),
        Color(0xFFEBE7EE),
      ],
    ),
    gradChartFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0x47C4ACFF),
        Color(0x00FF9F94),
      ],
    ),
    glassFill: Color(0x14FFFFFF), // white @ 8%
    glassBorder: Color(0x22FFFFFF), // white @ 13%
    glassHighlight: Color(0x2EFFFFFF),
    hatchColor: Color(0x21FFFFFF), // white @ 13%
    hatchTrackColor: Color(0xFF262231),
    pillSelectedBg: Color(0xFFF5F3F6),
    pillSelectedFg: Color(0xFF0E0D12),
    pillUnselectedBorder: Color(0xFF3E384D),
    gradProgress: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[
        Color(0xFFC4ACFF),
        Color(0xFFFF9F94),
      ],
    ),
    donutPalette: <Color>[
      Color(0xFF9CD6F7),
      Color(0xFFC4ACFF),
      Color(0xFFE392C2),
      Color(0xFFFF9F94),
    ],
    barPalette: <Color>[
      Color(0xFFC84366),
      Color(0xFFB5D5EE),
      Color(0xFFFAC2A0),
    ],
    cardRadius: 28.0,
    smallCardRadius: 20.0,
  );

  @override
  ProTokens copyWith({
    Brightness? brightness,
    ProStyle? style,
    Color? bgBase,
    Color? bgGradientBottom,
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
    Color? brandLime,
    Color? brandLimeText,
    Color? brandLimeSoft,
    Color? ambientGlowColor,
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
    Color? glassFill,
    Color? glassBorder,
    Color? glassHighlight,
    Color? hatchColor,
    Color? hatchTrackColor,
    Color? pillSelectedBg,
    Color? pillSelectedFg,
    Color? pillUnselectedBorder,
    LinearGradient? gradProgress,
    List<Color>? donutPalette,
    List<Color>? barPalette,
    double? cardRadius,
    double? smallCardRadius,
  }) {
    return ProTokens(
      brightness: brightness ?? this.brightness,
      style: style ?? this.style,
      bgBase: bgBase ?? this.bgBase,
      bgGradientBottom: bgGradientBottom ?? this.bgGradientBottom,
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
      brandLime: brandLime ?? this.brandLime,
      brandLimeText: brandLimeText ?? this.brandLimeText,
      brandLimeSoft: brandLimeSoft ?? this.brandLimeSoft,
      ambientGlowColor: ambientGlowColor ?? this.ambientGlowColor,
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
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      hatchColor: hatchColor ?? this.hatchColor,
      hatchTrackColor: hatchTrackColor ?? this.hatchTrackColor,
      pillSelectedBg: pillSelectedBg ?? this.pillSelectedBg,
      pillSelectedFg: pillSelectedFg ?? this.pillSelectedFg,
      pillUnselectedBorder: pillUnselectedBorder ?? this.pillUnselectedBorder,
      gradProgress: gradProgress ?? this.gradProgress,
      donutPalette: donutPalette ?? this.donutPalette,
      barPalette: barPalette ?? this.barPalette,
      cardRadius: cardRadius ?? this.cardRadius,
      smallCardRadius: smallCardRadius ?? this.smallCardRadius,
    );
  }

  @override
  ProTokens lerp(covariant ThemeExtension<ProTokens>? other, double t) {
    if (other is! ProTokens) return this;
    return ProTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      style: t < 0.5 ? style : other.style,
      bgBase: Color.lerp(bgBase, other.bgBase, t) ?? bgBase,
      bgGradientBottom: Color.lerp(
        bgGradientBottom ?? bgBase,
        other.bgGradientBottom ?? other.bgBase,
        t,
      ),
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
      brandLime: Color.lerp(brandLime, other.brandLime, t) ?? brandLime,
      brandLimeText:
          Color.lerp(brandLimeText, other.brandLimeText, t) ?? brandLimeText,
      brandLimeSoft:
          Color.lerp(brandLimeSoft, other.brandLimeSoft, t) ?? brandLimeSoft,
      ambientGlowColor:
          Color.lerp(ambientGlowColor, other.ambientGlowColor, t) ??
              ambientGlowColor,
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
      glassFill: Color.lerp(glassFill, other.glassFill, t) ?? glassFill,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
      glassHighlight:
          Color.lerp(glassHighlight, other.glassHighlight, t) ?? glassHighlight,
      hatchColor: Color.lerp(hatchColor, other.hatchColor, t) ?? hatchColor,
      hatchTrackColor: Color.lerp(hatchTrackColor, other.hatchTrackColor, t) ??
          hatchTrackColor,
      pillSelectedBg:
          Color.lerp(pillSelectedBg, other.pillSelectedBg, t) ?? pillSelectedBg,
      pillSelectedFg:
          Color.lerp(pillSelectedFg, other.pillSelectedFg, t) ?? pillSelectedFg,
      pillUnselectedBorder:
          Color.lerp(pillUnselectedBorder, other.pillUnselectedBorder, t) ??
              pillUnselectedBorder,
      gradProgress: LinearGradient.lerp(gradProgress, other.gradProgress, t) ??
          gradProgress,
      donutPalette: _lerpColorList(donutPalette, other.donutPalette, t),
      barPalette: _lerpColorList(barPalette, other.barPalette, t),
      cardRadius: _lerpDouble(cardRadius, other.cardRadius, t),
      smallCardRadius: _lerpDouble(smallCardRadius, other.smallCardRadius, t),
    );
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;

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

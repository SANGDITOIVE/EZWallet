import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_style_spec.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:system_theme/system_theme.dart';

//import 'package:budget/colors.dart';
//getColor(context, "lightDarkAccent")

Color getColor(BuildContext context, String colorName) {
  return Theme.of(context).extension<AppColors>()?.colors[colorName] ??
      Colors.red;
}

AppColors getAppColors({
  required Brightness brightness,
  required ThemeData themeData,
  required Color accentColor,
  AppThemeTokens? tokens,
}) {
  final AppThemeTokens resolvedTokens = tokens ??
      getActiveThemeTokens(
        brightness,
        accentOverride: accentColor,
      );
  final ProTokens? pro =
      isProStyleActive() ? getActiveProTokens(brightness) : null;

  return brightness == Brightness.light
      ? AppColors(
          colors: {
            "white": NotionColors.pureWhite,
            "black": resolvedTokens.textPrimary,
            "textLight": resolvedTokens.textSecondary,
            "lightDarkAccent": resolvedTokens.surfaceAlt,
            "lightDarkAccentHeavyLight": resolvedTokens.surface,
            "canvasContainer": pro?.bgElevated ?? resolvedTokens.surfaceAlt,
            "lightDarkAccentHeavy": pro?.surfacePressed ??
                Color.alphaBlend(
                  Colors.black.withOpacity(0.05),
                  resolvedTokens.surfaceAlt,
                ),
            "shadowColor": pro?.shadowAmbient.color ??
                Colors.black.withOpacity(0.045),
            "shadowColorLight": pro?.shadowAmbient.color ??
                Colors.black.withOpacity(0.035),
            "unPaidUpcoming": pro?.info ?? NotionColors.signalBlue,
            "unPaidOverdue": resolvedTokens.expense,
            "incomeAmount": resolvedTokens.income,
            "expenseAmount": resolvedTokens.expense,
            "warningOrange": pro?.warning ?? NotionColors.marigold,
            "starYellow": pro?.warning ?? NotionColors.marigold,
            "dividerColor": resolvedTokens.divider,
            "standardContainerColor": resolvedTokens.surface,
          },
        )
      : AppColors(
          colors: {
            "white": pro?.bgBase ?? Colors.black,
            "black": resolvedTokens.textPrimary,
            "textLight": resolvedTokens.textSecondary,
            "lightDarkAccent": resolvedTokens.surfaceAlt,
            "lightDarkAccentHeavyLight": resolvedTokens.surface,
            "canvasContainer": pro?.bgElevated ?? resolvedTokens.surfaceAlt,
            "lightDarkAccentHeavy": pro?.surfacePressed ??
                Color.alphaBlend(
                  Colors.white.withOpacity(0.08),
                  resolvedTokens.surfaceAlt,
                ),
            "shadowColor": pro?.shadowAmbient.color ?? Colors.transparent,
            "shadowColorLight": pro?.shadowAmbient.color ?? Colors.transparent,
            "unPaidUpcoming": pro?.info ?? const Color(0xFF7DB6CC),
            "unPaidOverdue": resolvedTokens.expense,
            "incomeAmount": resolvedTokens.income,
            "expenseAmount": resolvedTokens.expense,
            "warningOrange": pro?.warning ?? const Color(0xFFDA9C72),
            "starYellow": pro?.warning ?? Colors.yellow,
            "dividerColor": resolvedTokens.divider,
            "standardContainerColor": resolvedTokens.surface,
          },
        );
}

// Ensure you specify a shade, otherwise type will be of MaterialColor which can't be compared
// when using in other widgets, such as the Color Picker
extension ColorsDefined on ColorScheme {
  Color get selectableColorRed => Colors.red.shade400;
  Color get selectableColorGreen => Colors.green.shade400;
  Color get selectableColorBlue => Colors.blue.shade400;
  Color get selectableColorPurple => Colors.purple.shade400;
  Color get selectableColorOrange => Colors.orange.shade400;
  Color get selectableColorBlueGrey => Colors.blueGrey.shade400;
  Color get selectableColorYellow => Colors.yellow.shade400;
  Color get selectableColorAqua => Colors.teal.shade400;
  Color get selectableColorInidigo => Colors.indigo.shade500;
  Color get selectableColorGrey => Colors.grey.shade400;
  Color get selectableColorBrown => Colors.brown.shade400;
  Color get selectableColorDeepPurple => Colors.deepPurple.shade400;
  Color get selectableColorDeepOrange => Colors.deepOrange.shade400;
  Color get selectableColorCyan => Colors.cyan.shade400;
}

class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.colors,
  });

  final Map<String, Color?> colors;

  @override
  AppColors copyWith({Map<String, Color?>? colors}) {
    return AppColors(
      colors: colors ?? this.colors,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }

    final Map<String, Color?> lerpColors = {};
    colors.forEach((key, value) {
      lerpColors[key] = Color.lerp(colors[key], other.colors[key], t);
    });

    return AppColors(
      colors: lerpColors,
    );
  }
}

Color darken(Color color, [double amount = .1]) {
  assert(amount >= 0 && amount <= 1);

  final hsl = HSLColor.fromColor(color);
  final hslDark = hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0));

  return hslDark.toColor();
}

Color lighten(Color color, [double amount = .1]) {
  assert(amount >= 0 && amount <= 1);

  final hsl = HSLColor.fromColor(color);
  final hslLight = hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0));

  return hslLight.toColor();
}

Color lightenPastel(Color color, {double amount = 0.1}) {
  return Color.alphaBlend(
    Colors.white.withOpacity(amount),
    color,
  );
}

Color darkenPastel(Color color, {double amount = 0.1}) {
  return Color.alphaBlend(
    Colors.black.withOpacity(amount),
    color,
  );
}

Color blend(Color colorToBlend, Color baseColor, {double amount = 0.1}) {
  return Color.alphaBlend(
    baseColor.withOpacity(amount),
    colorToBlend,
  );
}

Color dynamicPastel(
  BuildContext context,
  Color color, {
  double amount = 0.1,
  bool inverse = false,
  double? amountLight,
  double? amountDark,
}) {
  if (amountLight == null) {
    amountLight = amount;
  }
  if (amountDark == null) {
    amountDark = amount;
  }
  if (amountLight > 1) {
    amountLight = 1;
  }
  if (amountDark > 1) {
    amountDark = 1;
  }
  if (amount > 1) {
    amount = 1;
  }
  if (inverse) {
    if (Theme.of(context).brightness == Brightness.light) {
      return darkenPastel(color, amount: amountDark);
    } else {
      return lightenPastel(color, amount: amountLight);
    }
  } else {
    if (Theme.of(context).brightness == Brightness.light) {
      return lightenPastel(color, amount: amountLight);
    } else {
      return darkenPastel(color, amount: amountDark);
    }
  }
}

class HexColor extends Color {
  static int _getColorFromHex(String? hexColor, Color? defaultColor, context) {
    try {
      if (hexColor == null) {
        if (defaultColor == null) {
          return Colors.grey.value;
        } else {
          return defaultColor.value;
        }
      }
      hexColor = hexColor.replaceAll("#", "");
      hexColor = hexColor.replaceAll("0x", "");
      if (hexColor.length == 6) {
        hexColor = "FF" + hexColor;
      }
      return int.parse(hexColor, radix: 16);
    } catch (e) {
      return Colors.grey.value;
    }
  }

  HexColor(final String? hexColor, {final Color? defaultColor})
      : super(_getColorFromHex(hexColor, defaultColor, context));
}

String? toHexString(Color? color) {
  if (color == null) {
    return null;
  }
  String valueString = color.value.toRadixString(16);
  return "0x" + valueString;
}

List<Color> selectableColors(context) {
  return [
    Theme.of(context).colorScheme.selectableColorGreen,
    Theme.of(context).colorScheme.selectableColorAqua,
    Theme.of(context).colorScheme.selectableColorCyan,
    Theme.of(context).colorScheme.selectableColorBlue,
    Theme.of(context).colorScheme.selectableColorInidigo,
    Theme.of(context).colorScheme.selectableColorDeepPurple,
    Theme.of(context).colorScheme.selectableColorPurple,
    Theme.of(context).colorScheme.selectableColorRed,
    Theme.of(context).colorScheme.selectableColorOrange,
    Theme.of(context).colorScheme.selectableColorYellow,
    Theme.of(context).colorScheme.selectableColorDeepOrange,
    Theme.of(context).colorScheme.selectableColorBrown,
    Theme.of(context).colorScheme.selectableColorGrey,
    Theme.of(context).colorScheme.selectableColorBlueGrey,
  ];
}

List<Color> selectableAccentColors(context) {
  return [
    Theme.of(context).colorScheme.selectableColorGreen,
    Theme.of(context).colorScheme.selectableColorCyan,
    Theme.of(context).colorScheme.selectableColorBlue,
    Theme.of(context).colorScheme.selectableColorInidigo,
    Theme.of(context).colorScheme.selectableColorDeepPurple,
    Theme.of(context).colorScheme.selectableColorPurple,
    Theme.of(context).colorScheme.selectableColorRed,
    Theme.of(context).colorScheme.selectableColorOrange,
    Theme.of(context).colorScheme.selectableColorYellow,
  ];
}

const ColorFilter greyScale = ColorFilter.matrix(<double>[
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

Future<String?> getAccentColorSystemString() async {
  if (supportsSystemColor() && appStateSettings["accentSystemColor"] == true) {
    SystemTheme.fallbackColor = Colors.blue;
    await SystemTheme.accentColor.load();
    Color accentColor = SystemTheme.accentColor.accent;
    if (accentColor.toString() == "Color(0xff80cbc4)") {
      // A default cyan color returned from an unsupported accent color Samsung device
      return null;
    }
    print("System color loaded");
    return toHexString(accentColor);
  } else {
    return null;
  }
}

Future<bool> systemColorByDefault() async {
  if (getPlatform() == PlatformOS.isAndroid) {
    if (supportsSystemColor()) {
      int? androidVersion = await getAndroidVersion();
      print("Android version: " + androidVersion.toString());
      if (androidVersion != null && androidVersion >= 12) {
        return true;
      }
    }
    return false;
  }
  return supportsSystemColor();
}

bool supportsSystemColor() {
  return defaultTargetPlatform.supportsAccentColor &&
      kIsWeb != true &&
      getPlatform() != PlatformOS.isIOS;
}

bool isGrayScale(Color color, {int threshold = 10}) {
  int red = color.red;
  int green = color.green;
  int blue = color.blue;

  return (red - green).abs() <= threshold &&
      (red - blue).abs() <= threshold &&
      (green - blue).abs() <= threshold;
}

/// Trả về true khi người dùng chọn Pro Theme (tách biệt hoàn toàn khỏi Classic).
bool isProStyleActive() {
  return AppStyle.parse(appStateSettings[ProSettingKeys.appStyle]) ==
      AppStyle.pro;
}

/// Trả về phong cách con Pro hiện hành (mặc định OKX để giữ nguyên trải nghiệm cũ).
ProStyle getActiveProStyle() {
  return ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
}

/// Đặc tả không phụ thuộc Brightness cho phong cách con Pro hiện hành.
ProStyleSpec getActiveProStyleSpec() {
  return ProStyleSpec.forStyle(getActiveProStyle());
}

/// True khi người dùng đang ở Pro · Pocket Glass.
bool isPocketGlassActive() {
  return isProStyleActive() && getActiveProStyle() == ProStyle.pocketGlass;
}

/// True khi chế độ thẻ treo Subscriptions đang hoạt động (luôn bật trong Pro;
/// người dùng vẫn có thể chuyển tạm sang dạng danh sách ngay trên màn Subscriptions).
bool isSubscriptionsStringCutEnabled() {
  return isProStyleActive();
}

/// Kiểm tra có được phép bật BackdropFilter blur nhẹ (sigma 8–12) hay không:
/// chỉ bật cho Pro Bottom Nav & Bottom Sheet, tự động tắt khi Battery Saver hoặc "Kính nhẹ" bật.
bool allowProBackdropBlur() {
  return isProStyleActive() &&
      appStateSettings['batterySaver'] != true &&
      appStateSettings[ProSettingKeys.proLightGlass] != true;
}

ProTokens getActiveProTokens(Brightness brightness) {
  return ProTokens.resolve(getActiveProStyle(), brightness);
}

/// Cầu nối một chiều từ [ProTokens] sang [AppThemeTokens] để mọi widget cũ
/// và [AppBackground] render nền đồng bộ (OKX đơn sắc, Pocket gradient ấm nhẹ)
/// mà không cần sửa Classic.
AppThemeTokens proTokensToAppThemeTokens(ProTokens t) {
  return AppThemeTokens(
    bgBase: t.bgBase,
    bgGradientStops: <Color>[t.bgBase, t.bgGradientBottom ?? t.bgBase],
    blobColors: t.isPocket
        ? <Color>[t.ambientGlowColor]
        : const <Color>[],
    surface: t.surface,
    surfaceAlt: t.surfaceHigh,
    textPrimary: t.textPrimary,
    textSecondary: t.textSecondary,
    accent: t.accent,
    income: t.income,
    expense: t.expense,
    divider: t.borderSubtle,
    statusBarBrightness: t.brightness,
  );
}

ThemeMode getEffectiveThemeMode() {
  if (isProStyleActive()) {
    return AppBrightness.parse(appStateSettings[ProSettingKeys.appBrightness])
        .toThemeMode();
  }
  final spec = AppBackgroundThemes.activeSpec;
  if (spec != null) {
    return spec.brightness == Brightness.dark
        ? ThemeMode.dark
        : ThemeMode.light;
  }
  final mode = getSettingConstants(appStateSettings)["theme"];
  return mode is ThemeMode ? mode : ThemeMode.system;
}

AppThemeTokens getActiveThemeTokens(
  Brightness brightness, {
  Color? accentOverride,
}) {
  if (isProStyleActive()) {
    return proTokensToAppThemeTokens(getActiveProTokens(brightness));
  }
  final Color solid = accentOverride ??
      (getSettingConstants(appStateSettings)["accentColor"] as Color? ??
          NotionColors.notionBlue);
  return AppBackgroundThemes.resolveTokens(
    brightness: brightness,
    fallbackSolidColor: solid,
    forceFullDark: appStateSettings["forceFullDarkBackground"] == true,
  );
}

Color getEffectiveAccentColor(Brightness brightness) {
  if (isProStyleActive()) {
    return getActiveProTokens(brightness).accent;
  }
  final Color solid =
      getSettingConstants(appStateSettings)["accentColor"] as Color? ??
          NotionColors.notionBlue;
  return AppBackgroundThemes.resolveEffectiveAccentColor(
    brightness: brightness,
    fallbackSolidColor: solid,
  );
}

ColorScheme getColorScheme(Brightness brightness) {
  if (isProStyleActive()) {
    final ProTokens t = getActiveProTokens(brightness);
    final Color secondaryContainer = Color.alphaBlend(t.accentSoft, t.surface);
    if (brightness == Brightness.light) {
      return ColorScheme.light(
        primary: t.accent,
        onPrimary: t.textOnAccent,
        primaryContainer: secondaryContainer,
        onPrimaryContainer: t.textPrimary,
        secondary: t.accent,
        onSecondary: t.textOnAccent,
        secondaryContainer: secondaryContainer,
        onSecondaryContainer: t.textPrimary,
        tertiary: t.warning,
        onTertiary: Colors.white,
        tertiaryContainer: Color.alphaBlend(t.warningSoft, t.surface),
        onTertiaryContainer: t.warning,
        error: t.expense,
        onError: Colors.white,
        errorContainer: Color.alphaBlend(t.expenseSoft, t.surface),
        onErrorContainer: t.expense,
        surface: t.surface,
        onSurface: t.textPrimary,
        background: t.bgBase,
        onBackground: t.textPrimary,
        surfaceVariant: t.bgElevated,
        onSurfaceVariant: t.textSecondary,
        outline: t.borderSubtle,
        outlineVariant: t.borderStrong,
        shadow: Colors.transparent,
        scrim: const Color(0x66000000),
        inverseSurface: ProTokens.dark.surface,
        onInverseSurface: ProTokens.dark.textPrimary,
        inversePrimary: ProTokens.dark.accent,
        surfaceTint: Colors.transparent,
      );
    }
    return ColorScheme.dark(
      primary: t.accent,
      onPrimary: t.textOnAccent,
      primaryContainer: secondaryContainer,
      onPrimaryContainer: t.textPrimary,
      secondary: t.accent,
      onSecondary: t.textOnAccent,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: t.textPrimary,
      tertiary: t.warning,
      onTertiary: const Color(0xFF000000),
      tertiaryContainer: Color.alphaBlend(t.warningSoft, t.surface),
      onTertiaryContainer: t.warning,
      error: t.expense,
      onError: const Color(0xFF000000),
      errorContainer: Color.alphaBlend(t.expenseSoft, t.surface),
      onErrorContainer: t.expense,
      surface: t.surface,
      onSurface: t.textPrimary,
      background: t.bgBase,
      onBackground: t.textPrimary,
      surfaceVariant: t.bgElevated,
      onSurfaceVariant: t.textSecondary,
      outline: t.borderSubtle,
      outlineVariant: t.borderStrong,
      shadow: Colors.transparent,
      scrim: const Color(0x99000000),
      inverseSurface: ProTokens.light.surface,
      onInverseSurface: ProTokens.light.textPrimary,
      inversePrimary: ProTokens.light.accent,
      surfaceTint: Colors.transparent,
    );
  }
  final AppThemeTokens tokens = getActiveThemeTokens(brightness);
  final Color effectiveAccent = tokens.accent;
  if (brightness == Brightness.light) {
    if (AppBackgroundThemes.activeSpec == null &&
        isGrayScale(effectiveAccent, threshold: 15)) {
      return getGrayScaleColorScheme(brightness);
    }
    final Color primaryContainer =
        Color.alphaBlend(effectiveAccent.withOpacity(0.14), tokens.surface);
    final Color onPrimary = effectiveAccent.computeLuminance() > 0.52
        ? const Color(0xFF0A141E)
        : NotionColors.pureWhite;
    final Color onSecondaryContainer = effectiveAccent.computeLuminance() > 0.55
        ? darken(effectiveAccent, 0.25)
        : effectiveAccent;
    return ColorScheme.light(
      primary: effectiveAccent,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: tokens.textPrimary,
      secondary: effectiveAccent,
      onSecondary: onPrimary,
      secondaryContainer: primaryContainer,
      onSecondaryContainer: onSecondaryContainer,
      tertiary: NotionColors.marigold,
      onTertiary: tokens.textPrimary,
      tertiaryContainer: NotionColors.peachHighlight,
      onTertiaryContainer: tokens.textPrimary,
      error: tokens.expense,
      onError: NotionColors.pureWhite,
      errorContainer: const Color(0xFFFDECE9),
      onErrorContainer: tokens.expense,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      background: tokens.bgBase,
      onBackground: tokens.textPrimary,
      surfaceVariant: tokens.surfaceAlt,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.divider,
      outlineVariant: tokens.cardBorder,
      shadow: Colors.transparent,
      scrim: const Color(0x66000000),
      inverseSurface: NotionColors.midnightInk,
      onInverseSurface: NotionColors.pureWhite,
      inversePrimary: lightenPastel(effectiveAccent, amount: 0.35),
      surfaceTint: Colors.transparent,
    );
  }
  if (AppBackgroundThemes.activeSpec == null &&
      isGrayScale(effectiveAccent, threshold: 15)) {
    return getGrayScaleColorScheme(brightness);
  }
  final Color primaryContainerDark =
      Color.alphaBlend(effectiveAccent.withOpacity(0.22), tokens.surfaceAlt);
  final Color onPrimaryDark = effectiveAccent.computeLuminance() > 0.52
      ? const Color(0xFF0A141E)
      : Colors.white;
  return ColorScheme.dark(
    primary: effectiveAccent,
    onPrimary: onPrimaryDark,
    primaryContainer: primaryContainerDark,
    onPrimaryContainer: tokens.textPrimary,
    secondary: effectiveAccent,
    onSecondary: onPrimaryDark,
    secondaryContainer: primaryContainerDark,
    onSecondaryContainer: lightenPastel(effectiveAccent, amount: 0.35),
    tertiary: const Color(0xFFFBBF24),
    onTertiary: const Color(0xFF0A141E),
    tertiaryContainer: const Color(0xFF332814),
    onTertiaryContainer: tokens.textPrimary,
    error: tokens.expense,
    onError: Colors.white,
    errorContainer: const Color(0xFF3B151B),
    onErrorContainer: tokens.expense,
    surface: tokens.surface,
    onSurface: tokens.textPrimary,
    background: tokens.bgBase,
    onBackground: tokens.textPrimary,
    surfaceVariant: tokens.surfaceAlt,
    onSurfaceVariant: tokens.textSecondary,
    outline: tokens.divider,
    outlineVariant: tokens.cardBorder,
    shadow: Colors.transparent,
    scrim: const Color(0x99000000),
    inverseSurface: const Color(0xFFF3F6FC),
    onInverseSurface: const Color(0xFF0E1424),
    inversePrimary: darken(effectiveAccent, 0.2),
    surfaceTint: Colors.transparent,
  );
}

ColorScheme getGrayScaleColorScheme(Brightness brightness) {
  if (brightness == Brightness.light) {
    return ColorScheme(
      brightness: Brightness.light,
      primary: Colors.blueGrey[700]!,
      onPrimary: Colors.white,
      primaryContainer: Colors.blueGrey[300]!,
      onPrimaryContainer: Colors.black,
      secondary: Colors.blueGrey[800]!,
      onSecondary: Colors.white,
      secondaryContainer: Colors.blueGrey[100]!,
      onSecondaryContainer: Colors.black,
      tertiary: Colors.blueGrey[500]!,
      onTertiary: Colors.white,
      tertiaryContainer: Colors.teal[100],
      onTertiaryContainer: Colors.blueGrey[900]!,
      error: Colors.red[700]!,
      onError: Colors.white,
      errorContainer: Colors.red[100],
      onErrorContainer: Colors.black,
      surface: Colors.grey[200]!,
      onSurface: Colors.black,
      background:
          appStateSettings["materialYou"] ? Colors.blueGrey[50]! : Colors.white,
      onBackground: Colors.black,
      surfaceVariant: Colors.grey[100]!,
      onSurfaceVariant: Colors.black,
      outline: Colors.grey[500]!,
      outlineVariant: Colors.grey[400],
      shadow: Colors.black,
      scrim: Colors.black.withOpacity(0.5),
      inverseSurface: Colors.grey[800],
      onInverseSurface: Colors.white,
      inversePrimary: Colors.blueGrey[300],
      surfaceTint: Colors.blueGrey[700],
    );
  } else {
    return ColorScheme(
      brightness: Brightness.dark,
      primary: Colors.blueGrey[200]!,
      onPrimary: Colors.black,
      primaryContainer: Colors.grey[700]!,
      onPrimaryContainer: Colors.white,
      secondary: Colors.grey[500]!,
      onSecondary: Colors.black,
      secondaryContainer: Colors.grey[800]!,
      onSecondaryContainer: Colors.white,
      tertiary: Colors.blueGrey[300],
      onTertiary: Colors.black,
      tertiaryContainer: Colors.blueGrey[700],
      onTertiaryContainer: Colors.blueGrey[200]!,
      error: Colors.red[300]!,
      onError: Colors.black,
      errorContainer: Colors.red[900],
      onErrorContainer: Colors.white,
      surface: Colors.grey[900]!,
      onSurface: Colors.white,
      background: appStateSettings["forceFullDarkBackground"] == true
          ? Colors.black
          : appStateSettings["materialYou"]
              ? Color(0xFF0F0F0F)
              : Colors.black,
      onBackground: Colors.white,
      surfaceVariant: Colors.grey[800]!,
      onSurfaceVariant: Colors.white,
      outline: Colors.grey[600]!,
      outlineVariant: Colors.grey[500],
      shadow: Colors.black,
      scrim: Colors.black.withOpacity(0.7),
      inverseSurface: Colors.grey[100],
      onInverseSurface: Colors.black,
      inversePrimary: Colors.blueGrey[800],
      surfaceTint: Colors.blueGrey[200],
    );
  }
}

SystemUiOverlayStyle getSystemUiOverlayStyle(
    AppColors? colors, Brightness brightness) {
  if (isProStyleActive()) {
    return getActiveThemeTokens(brightness).systemUiOverlayStyle;
  }
  if (brightness == Brightness.light) {
    return SystemUiOverlayStyle(
      statusBarBrightness: Brightness.light,
      systemStatusBarContrastEnforced: false,
      statusBarIconBrightness: Brightness.dark,
      statusBarColor: kIsWeb ? Colors.black : Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: getBottomNavbarBackgroundColor(
        colorScheme: getColorScheme(brightness),
        brightness: Brightness.light,
        lightDarkAccent: colors?.colors["lightDarkAccent"] ?? Colors.white,
      ),
    );
  } else {
    return SystemUiOverlayStyle(
      statusBarBrightness: Brightness.dark,
      systemStatusBarContrastEnforced: false,
      statusBarIconBrightness: Brightness.light,
      statusBarColor: kIsWeb ? Colors.black : Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarColor: getBottomNavbarBackgroundColor(
        colorScheme: getColorScheme(brightness),
        brightness: Brightness.dark,
        lightDarkAccent: colors?.colors["lightDarkAccent"] ?? Colors.black,
      ),
    );
  }
}

Color getBottomNavbarBackgroundColor({
  required ColorScheme colorScheme,
  required Brightness brightness,
  required Color lightDarkAccent,
}) {
  if (getPlatform() == PlatformOS.isIOS) {
    return brightness == Brightness.light
        ? lightenPastel(colorScheme.secondaryContainer,
            amount: appStateSettings["materialYou"] ? 0.4 : 0.55)
        : darkenPastel(colorScheme.secondaryContainer,
            amount: appStateSettings["materialYou"] ? 0.4 : 0.55);
  } else if (appStateSettings["materialYou"] == true) {
    if (brightness == Brightness.light) {
      return lightenPastel(
        colorScheme.secondaryContainer,
        amount: 0.4,
      );
    } else {
      return darkenPastel(
        colorScheme.secondaryContainer,
        amount: 0.45,
      );
    }
  } else {
    return lightDarkAccent;
  }
}

// For Android widget hex color code conversion
String colorToHex(Color color) {
  Color opaqueColor = color.withAlpha(255);
  String hexString = opaqueColor.value.toRadixString(16).padLeft(6, '0');
  return "#" + hexString.substring(2);
}

class CustomColorTheme extends StatelessWidget {
  const CustomColorTheme(
      {required this.child, required this.accentColor, super.key});
  final Widget child;
  final Color? accentColor;
  @override
  Widget build(BuildContext context) {
    if (accentColor == null || isProStyleActive()) return child;

    final Brightness b = determineBrightnessTheme(context);
    final AppThemeTokens baseTokens =
        Theme.of(context).extension<AppThemeTokens>() ??
            getActiveThemeTokens(b);
    final AppThemeTokens customTokens = baseTokens.copyWith(accent: accentColor!);

    final ColorScheme baseScheme = ColorScheme.fromSeed(
      seedColor: accentColor!,
      brightness: b,
      background: customTokens.bgBase,
      surface: customTokens.surface,
    );
    final ColorScheme colorScheme = baseScheme.copyWith(
      surfaceVariant: customTokens.surfaceAlt,
      onSurface: customTokens.textPrimary,
      onSurfaceVariant: customTokens.textSecondary,
      outline: customTokens.divider,
      outlineVariant: customTokens.cardBorder,
      surfaceTint: Colors.transparent,
    );
    return Theme(
      data: generateThemeDataWithExtension(
        accentColor: accentColor!,
        brightness: Theme.of(context).brightness,
        tokens: customTokens,
        themeData: Theme.of(context).copyWith(
          colorScheme: colorScheme,
          scaffoldBackgroundColor: Colors.transparent,
        ),
      ),
      child: child,
    );
  }
}

ThemeData generateThemeDataWithExtension({
  required ThemeData themeData,
  required Brightness brightness,
  required Color accentColor,
  AppThemeTokens? tokens,
}) {
  final AppThemeTokens resolvedTokens = tokens ??
      getActiveThemeTokens(
        brightness,
        accentOverride: accentColor,
      );
  AppColors colors = getAppColors(
    accentColor: accentColor,
    brightness: brightness,
    themeData: themeData,
    tokens: resolvedTokens,
  );

  return themeData.copyWith(
    extensions: <ThemeExtension<dynamic>>[
      colors,
      resolvedTokens,
      if (isProStyleActive()) getActiveProTokens(brightness),
    ],
    appBarTheme: themeData.appBarTheme.copyWith(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: resolvedTokens.textPrimary,
      systemOverlayStyle: resolvedTokens.systemUiOverlayStyle,
    ),
  );
}

ThemeData getLightTheme() {
  Brightness brightness = Brightness.light;
  final AppThemeTokens tokens = getActiveThemeTokens(brightness);
  final colorScheme = getColorScheme(brightness);
  ThemeData themeData = ThemeData(
    fontFamily: getResolvedFontFamily(),
    fontFamilyFallback: const ['Inter'],
    colorScheme: colorScheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: tokens.surface,
    cardColor: tokens.surface,
    dividerColor: tokens.divider,
    useMaterial3: true,
    applyElevationOverlayColor: false,
    typography: Typography.material2014(),
    cardTheme: CardTheme(
      color: tokens.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
        side: BorderSide(
          color: tokens.cardBorder,
          width: 1,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: tokens.divider,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: tokens.textPrimary,
      systemOverlayStyle: tokens.systemUiOverlayStyle,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isProStyleActive()
          ? getActiveProTokens(brightness).bgElevated
          : tokens.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        borderSide: BorderSide(color: tokens.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        borderSide: BorderSide(color: tokens.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return colorScheme.secondaryContainer;
          }
          return tokens.surface;
        }),
        foregroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return colorScheme.primary;
          }
          return tokens.textSecondary;
        }),
        side: MaterialStateProperty.all(
          BorderSide(color: tokens.divider, width: 1),
        ),
        shape: MaterialStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
          ),
        ),
        minimumSize: MaterialStateProperty.all(
          const Size(0, NotionMetrics.minTapTarget),
        ),
        elevation: MaterialStateProperty.all(0),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
        minimumSize: const Size(0, NotionMetrics.minTapTarget),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        ),
      ),
    ),
    splashColor: getPlatform() == PlatformOS.isIOS
        ? Colors.transparent
        : colorScheme.secondaryContainer.withOpacity(0.6),
  );
  return generateThemeDataWithExtension(
    themeData: themeData,
    brightness: brightness,
    accentColor: colorScheme.primary,
    tokens: tokens,
  );
}

ThemeData getDarkTheme() {
  Brightness brightness = Brightness.dark;
  final AppThemeTokens tokens = getActiveThemeTokens(brightness);
  final Color effectiveAccent = tokens.accent;
  final colorScheme = getColorScheme(brightness);
  ThemeData themeData = ThemeData(
    fontFamily: getResolvedFontFamily(),
    fontFamilyFallback: const ['Inter'],
    colorScheme: colorScheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: tokens.surface,
    cardColor: tokens.surface,
    dividerColor: tokens.divider,
    useMaterial3: true,
    applyElevationOverlayColor: false,
    typography: Typography.material2014(),
    cardTheme: CardTheme(
      color: tokens.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
        side: BorderSide(
          color: tokens.cardBorder,
          width: 1,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: tokens.divider,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: tokens.textPrimary,
      systemOverlayStyle: tokens.systemUiOverlayStyle,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isProStyleActive()
          ? getActiveProTokens(brightness).bgElevated
          : tokens.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        borderSide: BorderSide(color: tokens.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        borderSide: BorderSide(color: tokens.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return colorScheme.secondaryContainer;
          }
          return tokens.surface;
        }),
        foregroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return colorScheme.primary;
          }
          return tokens.textSecondary;
        }),
        side: MaterialStateProperty.all(
          BorderSide(color: tokens.divider, width: 1),
        ),
        shape: MaterialStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
          ),
        ),
        minimumSize: MaterialStateProperty.all(
          const Size(0, NotionMetrics.minTapTarget),
        ),
        elevation: MaterialStateProperty.all(0),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
        minimumSize: const Size(0, NotionMetrics.minTapTarget),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
        ),
      ),
    ),
    splashColor: getPlatform() == PlatformOS.isIOS
        ? Colors.transparent
        : colorScheme.secondaryContainer.withOpacity(0.25),
  );
  return generateThemeDataWithExtension(
    themeData: themeData,
    brightness: brightness,
    accentColor: effectiveAccent,
    tokens: tokens,
  );
}

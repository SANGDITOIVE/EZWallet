// Path: lib/core/theme/pro_style_spec.dart
import 'package:flutter/material.dart';

import 'app_style.dart';

/// Hình dạng chip nền của icon danh mục theo phong cách Pro.
enum ProIconChipShape {
  roundedSquare,
  circle,
}

/// Chiến lược bảng màu biểu đồ.
enum ProChartPaletteStrategy {
  limeAnchored,
  pastelHatched,
}

/// Kiểu dáng thanh điều hướng đáy.
enum ProNavStyle {
  okxDock,
  pocketFloatingPill,
}

/// Kiểu nút bấm chính.
enum ProButtonStyle {
  limeSolid,
  pillMonochrome,
}

/// Công thức bóng đổ bề mặt.
enum ProShadowRecipe {
  tightCrisp,
  softWide,
}

/// Skin cho màn Subscriptions "cắt dây".
enum ProStringCutSkin {
  okx,
  pocketGlass,
}

/// Đặc tả không phụ thuộc Brightness cho từng phong cách con trong Pro Theme.
/// Mọi khác biệt về hình dáng/chữ/icon/nav/kính/hoạ tiết nằm tại đây, giúp
/// các màn hình không cần `if (style == ...)`.
@immutable
class ProStyleSpec {
  const ProStyleSpec({
    required this.id,
    required this.displayName,
    required this.bodyFont,
    required this.displayFont,
    required this.cardRadius,
    required this.smallCardRadius,
    required this.pillRadius,
    required this.sheetRadius,
    required this.glassEnabled,
    required this.glassBlurSigma,
    required this.hatchEnabled,
    required this.iconSetId,
    required this.iconChipShape,
    required this.chartPaletteStrategy,
    required this.navStyle,
    required this.buttonStyle,
    required this.shadowRecipe,
    required this.stringCutSkin,
  });

  final ProStyle id;
  final String displayName;
  final String bodyFont;
  final String displayFont;
  final double cardRadius;
  final double smallCardRadius;
  final double pillRadius;
  final double sheetRadius;
  final bool glassEnabled;
  final double glassBlurSigma;
  final bool hatchEnabled;
  final String iconSetId;
  final ProIconChipShape iconChipShape;
  final ProChartPaletteStrategy chartPaletteStrategy;
  final ProNavStyle navStyle;
  final ProButtonStyle buttonStyle;
  final ProShadowRecipe shadowRecipe;
  final ProStringCutSkin stringCutSkin;

  static const ProStyleSpec okx = ProStyleSpec(
    id: ProStyle.okx,
    displayName: 'Web3',
    bodyFont: 'Inter',
    displayFont: 'Inter',
    cardRadius: 16.0,
    smallCardRadius: 12.0,
    pillRadius: 999.0,
    sheetRadius: 20.0,
    glassEnabled: false,
    glassBlurSigma: 0.0,
    hatchEnabled: false,
    iconSetId: 'lucide_outline',
    iconChipShape: ProIconChipShape.roundedSquare,
    chartPaletteStrategy: ProChartPaletteStrategy.limeAnchored,
    navStyle: ProNavStyle.okxDock,
    buttonStyle: ProButtonStyle.limeSolid,
    shadowRecipe: ProShadowRecipe.tightCrisp,
    stringCutSkin: ProStringCutSkin.okx,
  );

  /// Pocket Glass: dùng Inter (đầy đủ dấu tiếng Việt & ₫) cho body & display
  /// để tránh vỡ glyph; bo góc lớn mềm mại, kính mờ có thể tắt bằng "Kính nhẹ".
  static const ProStyleSpec pocketGlass = ProStyleSpec(
    id: ProStyle.pocketGlass,
    displayName: 'Pocket Glass',
    bodyFont: 'Inter',
    displayFont: 'Inter',
    cardRadius: 28.0,
    smallCardRadius: 20.0,
    pillRadius: 999.0,
    sheetRadius: 28.0,
    glassEnabled: true,
    glassBlurSigma: 12.0,
    hatchEnabled: true,
    iconSetId: 'material_symbols_filled',
    iconChipShape: ProIconChipShape.circle,
    chartPaletteStrategy: ProChartPaletteStrategy.pastelHatched,
    navStyle: ProNavStyle.pocketFloatingPill,
    buttonStyle: ProButtonStyle.pillMonochrome,
    shadowRecipe: ProShadowRecipe.softWide,
    stringCutSkin: ProStringCutSkin.pocketGlass,
  );

  static ProStyleSpec forStyle(ProStyle style) {
    switch (style) {
      case ProStyle.pocketGlass:
        return pocketGlass;
      case ProStyle.okx:
        return okx;
    }
  }
}

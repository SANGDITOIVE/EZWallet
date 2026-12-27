// Path: lib/core/theme/home_widget_title_icon.dart
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Compact rounded-square badge with a monochrome [EzLucide] icon for Home
/// widget and card titles. When [pro3dAsset] is supplied on a Pro theme and the
/// user has activated `icon-pack-pro-3d`, it seamlessly swaps to the 3D WebP
/// artwork with a soft radial mask.
class HomeWidgetTitleIcon extends StatelessWidget {
  const HomeWidgetTitleIcon({
    super.key,
    required this.icon,
    this.pro3dAsset,
    this.boxSize = 30,
    this.iconSize = 16,
    this.iconColor,
    this.borderRadius,
  });

  final IconData icon;
  final String? pro3dAsset;
  final double boxSize;
  final double iconSize;
  final Color? iconColor;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final double radius = borderRadius ?? (boxSize * 0.30).clamp(6.0, 12.0);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget fallbackBadge = pro != null
        ? Container(
            width: boxSize,
            height: boxSize,
            decoration: BoxDecoration(
              color: pro.isDark ? pro.brandLimeSoft : pro.bgElevated,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: pro.borderSubtle,
                width: 1,
              ),
            ),
            child: Center(
              child: Icon(
                icon,
                size: iconSize,
                color: iconColor ?? proIconColor(context),
              ),
            ),
          )
        : Container(
            width: boxSize,
            height: boxSize,
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withOpacity(isDark ? 0.5 : 0.8),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: scheme.outlineVariant.withOpacity(0.7),
                width: 0.75,
              ),
            ),
            child: Center(
              child: Icon(
                icon,
                size: iconSize,
                color: iconColor ?? scheme.onSecondaryContainer,
              ),
            ),
          );

    if (pro != null && pro3dAsset != null) {
      return ValueListenableBuilder<Map<String, ActiveDecorationPackState>>(
        valueListenable: AssetPackRuntime.activeDecorations,
        builder: (context, _, __) {
          if (!AssetPackRuntime.isPro3dActive) {
            return fallbackBadge;
          }
          return ShaderMask(
            shaderCallback: (Rect bounds) => const RadialGradient(
              center: Alignment.center,
              radius: 0.54,
              colors: <Color>[
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: <double>[0.0, 0.72, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: ProAssets.image(
              pro3dAsset!,
              width: boxSize,
              height: boxSize,
              cacheWidth: (boxSize * 4).round(),
              fallback: fallbackBadge,
            ),
          );
        },
      );
    }

    return fallbackBadge;
  }
}

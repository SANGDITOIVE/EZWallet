// Path: lib/core/theme/pro_assets.dart
import 'dart:io';

import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Registry of EZWallet Pro 3D WebP renders resolved dynamically from the
/// `icon-pack-pro-3d` plugin when installed and enabled (keeps APK lean).
/// Never renders an invisible blank box when inactive — always renders
/// the caller-provided [fallback] (or `SizedBox.shrink()`).
@immutable
class ProAssets {
  const ProAssets({required this.isDark});

  final bool isDark;

  static ProAssets of(BuildContext context) {
    return ProAssets(
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
  }

  String _pick(String base) => '${base}_${isDark ? 'dark' : 'light'}.webp';

  String get headerDiscs => _pick('header_discs');
  String get heroNetWorth => _pick('hero_networth');
  String get bannerOverview => _pick('banner_overview');
  String get badgeEz => _pick('badge_ez');
  String get emptyTx => _pick('empty_tx');
  String get emptySearch => _pick('empty_search');
  String get bentoCashflow => _pick('bento_cashflow');
  String get bentoTrend => _pick('bento_trend');
  String get bentoDonut => _pick('bento_donut');

  static const List<String> allBundledPaths = <String>[];

  /// Reactively renders the image from the enabled `icon-pack-pro-3d` decoration
  /// pack, or [fallback] (default `SizedBox.shrink()`) when disabled/missing.
  static Widget image(
    String path, {
    double? width,
    double? height,
    int? cacheWidth,
    BoxFit fit = BoxFit.contain,
    AlignmentGeometry alignment = Alignment.center,
    BorderRadius? borderRadius,
    Widget? fallback,
  }) {
    return ValueListenableBuilder<Map<String, ActiveDecorationPackState>>(
      valueListenable: AssetPackRuntime.activeDecorations,
      builder: (context, _, __) {
        final File? file = AssetPackRuntime.resolvePro3dImage(path);
        if (file == null) {
          return fallback ?? const SizedBox.shrink();
        }
        final Widget img = Image.file(
          file,
          width: width,
          height: height,
          cacheWidth: cacheWidth,
          fit: fit,
          alignment: alignment,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => fallback ?? const SizedBox.shrink(),
        );
        if (borderRadius != null) {
          return ClipRRect(borderRadius: borderRadius, child: img);
        }
        return img;
      },
    );
  }
}

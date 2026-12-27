// Path: lib/core/theme/pro_assets.dart
import 'dart:io';

import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Registry of EZWallet Pro 3D WebP renders resolved dynamically from the
/// `icon-pack-pro-3d` plugin when installed and active (keeps APK lean).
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

  /// Renders the image from the active `icon-pack-pro-3d` plugin if active,
  /// otherwise renders an empty zero-cost box cleanly.
  static Widget image(
    String path, {
    double? width,
    double? height,
    int? cacheWidth,
    BoxFit fit = BoxFit.contain,
    AlignmentGeometry alignment = Alignment.center,
    BorderRadius? borderRadius,
  }) {
    final File? file = AssetPackRuntime.activeIconPack.value.resolveImageFile(path);
    if (file == null) {
      return SizedBox(width: width, height: height);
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
      errorBuilder: (_, __, ___) => SizedBox(width: width, height: height),
    );
    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius, child: img);
    }
    return img;
  }
}

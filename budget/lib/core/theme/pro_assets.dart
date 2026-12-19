// Path: lib/core/theme/pro_assets.dart
import 'package:flutter/material.dart';

/// Type-safe registry of EZWallet Pro 3D WebP studio renders (Dark + Light).
/// Assets live under `assets/pro_3d/` and are pre-compressed WebP (~89 KB total).
@immutable
class ProAssets {
  const ProAssets({required this.isDark});

  final bool isDark;

  static ProAssets of(BuildContext context) {
    return ProAssets(
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
  }

  String _pick(String base) =>
      'assets/pro_3d/${base}_${isDark ? 'dark' : 'light'}.webp';

  String get headerDiscs => _pick('header_discs');
  String get heroNetWorth => _pick('hero_networth');
  String get bannerOverview => _pick('banner_overview');
  String get badgeEz => _pick('badge_ez');
  String get emptyTx => _pick('empty_tx');
  String get emptySearch => _pick('empty_search');
  String get bentoCashflow => _pick('bento_cashflow');
  String get bentoTrend => _pick('bento_trend');
  String get bentoDonut => _pick('bento_donut');

  /// All 18 bundled asset paths (used by asset-existence regression tests).
  static const List<String> allBundledPaths = <String>[
    'assets/pro_3d/header_discs_dark.webp',
    'assets/pro_3d/header_discs_light.webp',
    'assets/pro_3d/hero_networth_dark.webp',
    'assets/pro_3d/hero_networth_light.webp',
    'assets/pro_3d/banner_overview_dark.webp',
    'assets/pro_3d/banner_overview_light.webp',
    'assets/pro_3d/badge_ez_dark.webp',
    'assets/pro_3d/badge_ez_light.webp',
    'assets/pro_3d/empty_tx_dark.webp',
    'assets/pro_3d/empty_tx_light.webp',
    'assets/pro_3d/empty_search_dark.webp',
    'assets/pro_3d/empty_search_light.webp',
    'assets/pro_3d/bento_cashflow_dark.webp',
    'assets/pro_3d/bento_cashflow_light.webp',
    'assets/pro_3d/bento_trend_dark.webp',
    'assets/pro_3d/bento_trend_light.webp',
    'assets/pro_3d/bento_donut_dark.webp',
    'assets/pro_3d/bento_donut_light.webp',
  ];

  /// Helper that renders a bundled Pro 3D WebP with caching and clean fit.
  static Widget image(
    String path, {
    double? width,
    double? height,
    int? cacheWidth,
    BoxFit fit = BoxFit.contain,
    AlignmentGeometry alignment = Alignment.center,
    BorderRadius? borderRadius,
  }) {
    final Widget img = Image.asset(
      path,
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

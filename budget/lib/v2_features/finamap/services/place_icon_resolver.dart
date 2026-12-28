import 'package:budget/core/theme/ez_icon.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:flutter/material.dart';

/// 3-tier icon resolver reusing EZWallet's existing icon/logo assets (0 KB added assets):
/// - Tier 1: `BrandCatalogService` -> `BrandIconWidget` (721 `.webp` logos)
/// - Tier 2: `EzCategoryGraphic` (auto-respects active Icon Pack plugin!)
/// - Tier 3: Monochrome `EzLucide` fallback
class PlaceIconResolver {
  const PlaceIconResolver._();

  static String? matchBrandId(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    try {
      final hits = BrandCatalogService.instance.search(trimmed);
      return hits.isNotEmpty ? hits.first.id : null;
    } catch (_) {
      return null;
    }
  }

  static Widget buildPlaceAvatar({
    required BuildContext context,
    required FinaMapPlace place,
    double size = 36,
    String? fallbackIconName,
  }) {
    final brandId = place.brandId ?? matchBrandId(place.name);
    if (brandId != null && brandId.isNotEmpty) {
      return BrandIconWidget(
        brandId: brandId,
        size: size,
      );
    }

    final pro = context.maybePro;
    final cs = Theme.of(context).colorScheme;
    final bg = pro?.bgElevated ?? cs.surfaceVariant;
    final fg = pro?.textPrimary ?? cs.onSurface;
    final border = pro?.borderSubtle ?? cs.outlineVariant;

    final categoryIconKey = _mapCategoryTagToIconName(
      fallbackIconName ?? place.categoryTag,
    );

    if (categoryIconKey != null && categoryIconKey.isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * 0.30),
          border: Border.all(color: border, width: 0.75),
        ),
        child: Center(
          child: EzCategoryGraphic(
            iconName: categoryIconKey,
            size: size * 0.56,
            color: fg,
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.30),
        border: Border.all(color: border, width: 0.75),
      ),
      child: Center(
        child: Icon(
          place.hasCoordinates ? EzLucide.mapPin : Icons.location_off_outlined,
          size: size * 0.50,
          color: place.hasCoordinates ? fg : (pro?.warning ?? cs.error),
        ),
      ),
    );
  }

  static String? _mapCategoryTagToIconName(String tag) {
    final lower = tag.trim().toLowerCase();
    switch (lower) {
      case 'food':
      case 'dining':
      case 'restaurant':
        return 'dining.png';
      case 'cafe':
      case 'coffee':
        return 'coffee.png';
      case 'shopping':
      case 'groceries':
        return 'groceries.png';
      case 'transport':
      case 'gas':
        return 'car.png';
      case 'entertainment':
        return 'entertainment.png';
      case 'health':
      case 'pharmacy':
        return 'health.png';
      default:
        return lower.endsWith('.png') ? lower : null;
    }
  }
}

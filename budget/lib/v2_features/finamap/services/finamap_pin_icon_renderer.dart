import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_vector_map_service.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Renders crisp `@2x` circular place pin PNGs for MapLibre `addImage(...)` and
/// constructs the GeoJSON FeatureCollection for `finamap-places-source`.
class FinaMapPinIconRenderer {
  FinaMapPinIconRenderer._();

  static const int _canvasSize = 76;
  static final Map<String, Uint8List> _pngCache = <String, Uint8List>{};

  static void clearCache() => _pngCache.clear();

  /// Returns a stable image ID registered on the MapLibre style.
  static String imageKeyForPlace(
    FinaMapPlace place,
    PluginThemeSnapshot theme,
  ) {
    final styleTag = FinaMapVectorMapService.themeStyleFingerprint(theme);
    final brand = (place.brandId ?? '').trim().toLowerCase();
    if (brand.isNotEmpty) {
      return 'ez_pin_b_${brand}_$styleTag';
    }
    return 'ez_pin_default_$styleTag';
  }

  /// Renders (or retrieves from memory cache) a circular `@2x` pin badge PNG.
  static Future<Uint8List> renderPinBytes({
    required String? brandId,
    required PluginThemeSnapshot theme,
  }) async {
    final styleTag = FinaMapVectorMapService.themeStyleFingerprint(theme);
    final normBrand = (brandId ?? '').trim().toLowerCase();
    final cacheKey = '${normBrand.isEmpty ? "_default" : normBrand}_$styleTag';
    final cached = _pngCache[cacheKey];
    if (cached != null) return cached;

    ui.Image? brandImage;
    if (normBrand.isNotEmpty) {
      brandImage = await _loadBrandImage(normBrand);
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = _canvasSize.toDouble();
    final center = Offset(size / 2, size / 2);
    final radius = size / 2 - 6.0;

    // Soft drop shadow.
    canvas.drawCircle(
      center.translate(0, 2.0),
      radius,
      Paint()
        ..color = Colors.black.withOpacity(theme.isDark ? 0.45 : 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );

    if (brandImage != null) {
      // Crisp elevated white/surface badge with clipped brand logo.
      canvas.drawCircle(center, radius, Paint()..color = Colors.white);
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius - 3.5)),
      );
      final src = Rect.fromLTWH(
        0,
        0,
        brandImage.width.toDouble(),
        brandImage.height.toDouble(),
      );
      final dst = Rect.fromCircle(center: center, radius: radius - 3.5);
      canvas.drawImageRect(
        brandImage,
        src,
        dst,
        Paint()..filterQuality = FilterQuality.high,
      );
      canvas.restore();
      brandImage.dispose();

      // Subtle border ring.
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = theme.borderStrong
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    } else {
      // Minimal monochrome themed badge with crisp center pin dot.
      canvas.drawCircle(center, radius, Paint()..color = theme.surface);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = theme.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2,
      );
      canvas.drawCircle(
        center,
        radius * 0.42,
        Paint()..color = theme.pillBg,
      );
      canvas.drawCircle(
        center,
        radius * 0.16,
        Paint()..color = theme.pillFg,
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(_canvasSize, _canvasSize);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    final bytes = byteData?.buffer.asUint8List() ?? Uint8List(0);
    if (_pngCache.length > 160) {
      _pngCache.clear();
    }
    _pngCache[cacheKey] = bytes;
    return bytes;
  }

  static Future<ui.Image?> _loadBrandImage(String brandId) async {
    try {
      final data = await rootBundle.load('assets/brands/img/$brandId.webp');
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetWidth: _canvasSize,
        targetHeight: _canvasSize,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  /// Builds the GeoJSON FeatureCollection for `finamap-places-source`.
  static Map<String, dynamic> buildPlacesFeatureCollection({
    required Iterable<FinaMapPlace> places,
    required Map<String, PlaceSpendingSummary> spendingByPlace,
    required PluginThemeSnapshot theme,
    required String primaryCurrency,
    required bool hideAmounts,
  }) {
    final features = <Map<String, dynamic>>[];
    for (final p in places) {
      if (!p.hasCoordinates || p.deleted) continue;
      final spending = spendingByPlace[p.placeId];
      final amount = spending?.grossExpensePrimary ?? 0;
      final showAmount = !hideAmounts && amount > 0;
      final label = showAmount
          ? '${p.name} · ${FinaMapThemeHelper.formatCompactCurrency(amount, currency: primaryCurrency)}'
          : p.name;

      features.add(<String, dynamic>{
        'type': 'Feature',
        'id': p.placeId,
        'properties': <String, dynamic>{
          'placeId': p.placeId,
          'iconImage': imageKeyForPlace(p, theme),
          'label': label,
        },
        'geometry': <String, dynamic>{
          'type': 'Point',
          'coordinates': <double>[p.lng!, p.lat!],
        },
      });
    }

    return <String, dynamic>{
      'type': 'FeatureCollection',
      'features': features,
    };
  }
}

import 'dart:convert';

import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';

/// Builds a native MapLibre GL v8 minimalist vector style matched to all 5
/// EZWallet themes (Pro OKX Dark/Light, Pocket Glass Light/Dark, and Classic).
///
/// Uses OpenFreeMap's keyless Planet Vector Tiles and Noto Sans glyphs so
/// MapLibre handles HTTP/2 tile fetching, Vietnamese text shaping, and native
/// SQLite disk caching on the GPU.
class FinaMapVectorMapService {
  FinaMapVectorMapService._();

  static const String openFreeMapPlanetUrl =
      'https://tiles.openfreemap.org/planet';
  static const String openFreeMapGlyphsUrl =
      'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf';
  static const String vectorAttribution = '© OpenFreeMap · © OpenStreetMap';

  /// Unique fingerprint identifying a theme's rendered base-map style.
  static String themeStyleFingerprint(PluginThemeSnapshot t) {
    return '${t.proStyle}_${t.isDark}_${t.bgBase.value}_'
        '${t.surface.value}_${t.accent.value}_${t.info.value}';
  }

  /// Formats a Flutter [Color] as a `#rrggbb` CSS hex string for MapLibre.
  static String cssHex(Color c) {
    final r = c.red.toRadixString(16).padLeft(2, '0');
    final g = c.green.toRadixString(16).padLeft(2, '0');
    final b = c.blue.toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  /// Generates a clean, minimalist OpenMapTiles / MapLibre GL v8 style JSON
  /// with ZERO POI icons, house numbers, aerodrome labels, or noisy peaks.
  static Map<String, dynamic> buildMinimalStyleJson(PluginThemeSnapshot t) {
    final isDark = t.isDark;
    final landColor =
        isDark ? t.bgBase : Color.lerp(t.bgBase, t.surface, 0.45)!;
    final parkColor = Color.lerp(landColor, t.income, isDark ? 0.08 : 0.10)!;
    final waterColor = Color.lerp(landColor, t.info, isDark ? 0.20 : 0.18)!;
    final buildingColor = isDark
        ? t.bgElevated2
        : Color.lerp(landColor, t.borderSubtle, 0.55)!;
    final boundaryColor = t.borderStrong;
    final roadCasing = isDark
        ? Color.lerp(t.bgBase, t.borderSubtle, 0.65)!
        : Color.lerp(landColor, t.borderSubtle, 0.85)!;
    final roadMinor =
        isDark ? Color.lerp(t.bgElevated, t.surfaceHigh, 0.65)! : t.surface;
    final roadMajor =
        isDark ? Color.lerp(t.surfaceHigh, t.borderStrong, 0.55)! : t.surface;
    final roadMotorway = isDark
        ? Color.lerp(t.surfaceHigh, t.textTertiary, 0.35)!
        : Color.lerp(t.surface, t.borderStrong, 0.12)!;
    final roadPath = isDark
        ? Color.lerp(t.bgBase, t.borderSubtle, 0.80)!
        : Color.lerp(landColor, t.borderSubtle, 0.65)!;
    final streetTextColor = t.textTertiary;
    final placeMajorColor = t.textSecondary;
    final placeMinorColor = t.textTertiary;
    final haloHex = cssHex(landColor);

    final idSuffix = isDark ? 'dark' : 'light';
    return <String, dynamic>{
      'version': 8,
      'id': 'ezwallet-minimal-$idSuffix-${t.proStyle}',
      'glyphs': openFreeMapGlyphsUrl,
      'sources': <String, dynamic>{
        'openmaptiles': <String, dynamic>{
          'type': 'vector',
          'url': openFreeMapPlanetUrl,
        },
      },
      'layers': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'background',
          'type': 'background',
          'paint': <String, dynamic>{
            'background-color': cssHex(landColor),
          },
        },
        <String, dynamic>{
          'id': 'landcover_green',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'landcover',
          'filter': <dynamic>[
            'in',
            'class',
            'grass',
            'wood',
            'forest',
            'wetland',
          ],
          'paint': <String, dynamic>{
            'fill-color': cssHex(parkColor),
            'fill-opacity': isDark ? 0.65 : 0.72,
          },
        },
        <String, dynamic>{
          'id': 'park',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'park',
          'paint': <String, dynamic>{
            'fill-color': cssHex(parkColor),
            'fill-opacity': isDark ? 0.75 : 0.85,
          },
        },
        <String, dynamic>{
          'id': 'water',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'water',
          'paint': <String, dynamic>{
            'fill-color': cssHex(waterColor),
          },
        },
        <String, dynamic>{
          'id': 'waterway',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'waterway',
          'minzoom': 8,
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(waterColor),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              8,
              0.8,
              14,
              2.6,
              18,
              5.0,
            ],
          },
        },
        <String, dynamic>{
          'id': 'building',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'building',
          'minzoom': 15,
          'paint': <String, dynamic>{
            'fill-color': cssHex(buildingColor),
            'fill-opacity': isDark ? 0.55 : 0.65,
          },
        },
        <String, dynamic>{
          'id': 'boundary_admin',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'boundary',
          'filter': <dynamic>['<=', 'admin_level', 4],
          'paint': <String, dynamic>{
            'line-color': cssHex(boundaryColor),
            'line-opacity': isDark ? 0.50 : 0.45,
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              4,
              0.6,
              10,
              1.1,
            ],
            'line-dasharray': <double>[3.0, 2.5],
          },
        },
        <String, dynamic>{
          'id': 'road_path',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 14,
          'filter': <dynamic>['in', 'class', 'path', 'track', 'service'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadPath),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              14,
              0.7,
              17,
              2.4,
            ],
          },
        },
        <String, dynamic>{
          'id': 'road_minor_casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 13,
          'filter': <dynamic>['==', 'class', 'minor'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadCasing),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              13,
              1.4,
              15,
              3.8,
              18,
              9.0,
            ],
          },
        },
        <String, dynamic>{
          'id': 'road_minor',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 12.5,
          'filter': <dynamic>['==', 'class', 'minor'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadMinor),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              12.5,
              0.7,
              15,
              2.6,
              18,
              7.2,
            ],
          },
        },
        <String, dynamic>{
          'id': 'road_secondary_tertiary_casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 10,
          'filter': <dynamic>['in', 'class', 'secondary', 'tertiary'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadCasing),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              10,
              1.2,
              14,
              4.6,
              18,
              12.5,
            ],
          },
        },
        <String, dynamic>{
          'id': 'road_secondary_tertiary',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 9,
          'filter': <dynamic>['in', 'class', 'secondary', 'tertiary'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadMajor),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              9,
              0.7,
              14,
              3.4,
              18,
              10.2,
            ],
          },
        },
        <String, dynamic>{
          'id': 'road_primary_trunk_casing',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 7,
          'filter': <dynamic>['in', 'class', 'primary', 'trunk', 'motorway'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadCasing),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              7,
              1.2,
              12,
              3.8,
              16,
              9.5,
              18,
              15.0,
            ],
          },
        },
        <String, dynamic>{
          'id': 'road_primary_trunk',
          'type': 'line',
          'source': 'openmaptiles',
          'source-layer': 'transportation',
          'minzoom': 6,
          'filter': <dynamic>['in', 'class', 'primary', 'trunk', 'motorway'],
          'layout': <String, dynamic>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, dynamic>{
            'line-color': cssHex(roadMotorway),
            'line-width': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              6,
              0.8,
              12,
              2.6,
              16,
              7.8,
              18,
              13.0,
            ],
          },
        },
        <String, dynamic>{
          'id': 'transportation_name',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'transportation_name',
          'minzoom': 14.2,
          'layout': <String, dynamic>{
            'symbol-placement': 'line',
            'text-font': const <String>['Noto Sans Regular'],
            'text-field': '{name}',
            'text-size': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              14.2,
              9.5,
              17,
              11.5,
            ],
          },
          'paint': <String, dynamic>{
            'text-color': cssHex(streetTextColor),
            'text-halo-color': haloHex,
            'text-halo-width': 1.5,
          },
        },
        <String, dynamic>{
          'id': 'place_neighbourhood',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'place',
          'minzoom': 12.5,
          'filter': <dynamic>['in', 'class', 'suburb', 'neighbourhood', 'quarter'],
          'layout': <String, dynamic>{
            'text-font': const <String>['Noto Sans Regular'],
            'text-field': '{name}',
            'text-size': 10.5,
          },
          'paint': <String, dynamic>{
            'text-color': cssHex(placeMinorColor),
            'text-halo-color': haloHex,
            'text-halo-width': 1.6,
          },
        },
        <String, dynamic>{
          'id': 'place_town_city',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'place',
          'minzoom': 5,
          'filter': <dynamic>['in', 'class', 'city', 'town', 'village'],
          'layout': <String, dynamic>{
            'text-font': const <String>['Noto Sans Bold'],
            'text-field': '{name}',
            'text-size': <dynamic>[
              'interpolate',
              <dynamic>['linear'],
              <dynamic>['zoom'],
              5,
              11.0,
              12,
              13.5,
            ],
          },
          'paint': <String, dynamic>{
            'text-color': cssHex(placeMajorColor),
            'text-halo-color': haloHex,
            'text-halo-width': 1.8,
          },
        },
        <String, dynamic>{
          'id': 'place_country_state',
          'type': 'symbol',
          'source': 'openmaptiles',
          'source-layer': 'place',
          'minzoom': 2,
          'maxzoom': 8,
          'filter': <dynamic>['in', 'class', 'country', 'state'],
          'layout': <String, dynamic>{
            'text-font': const <String>['Noto Sans Bold'],
            'text-field': '{name}',
            'text-size': 12.0,
          },
          'paint': <String, dynamic>{
            'text-color': cssHex(placeMajorColor),
            'text-halo-color': haloHex,
            'text-halo-width': 2.0,
          },
        },
      ],
    };
  }

  /// Encoded inline style JSON ready for `MapLibreMap.styleString`.
  static String buildMinimalStyleString(PluginThemeSnapshot t) {
    return jsonEncode(buildMinimalStyleJson(t));
  }
}

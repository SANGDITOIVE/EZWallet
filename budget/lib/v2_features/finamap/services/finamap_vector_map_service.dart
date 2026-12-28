import 'dart:async';
import 'dart:convert';

import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

/// Resolves OpenFreeMap's keyless Planet Vector Tile URL and builds a clean,
/// POI-free, minimalist Mapbox GL v8 theme matched to all 5 EZWallet themes.
///
/// Falls back automatically to Esri Gray Canvas raster tiles when offline or
/// before the initial TileJSON lookup succeeds so the map is never blank and
/// never cluttered with raw OpenStreetMap noise.
class FinaMapVectorMapService {
  FinaMapVectorMapService._();

  static const String openFreeMapPlanetUrl =
      'https://tiles.openfreemap.org/planet';
  static const String esriLightBaseUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}';
  static const String esriLightRefUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}';
  static const String esriDarkBaseUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}';
  static const String esriDarkRefUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}';

  static const String vectorAttribution = '© OpenFreeMap · © OpenStreetMap';
  static const String fallbackAttribution = '© Esri · © OpenStreetMap';
  static const String _userAgent = 'EZWallet-FinaMap/1.0';
  static const Duration _cacheTtl = Duration(hours: 24);
  static const Duration _requestTimeout = Duration(seconds: 6);

  static String? _memoryTileUrl;
  static DateTime? _memoryFetchedAt;
  static Future<String?>? _inFlight;
  static final Map<String, vtr.Theme> _themeCache = <String, vtr.Theme>{};

  static String? get cachedTileUrl {
    if (_memoryTileUrl != null) return _memoryTileUrl;
    try {
      final stored = sharedPreferences.getString(kFinaMapPrefVectorTileUrl);
      if (stored != null && _isValidTemplate(stored)) {
        _memoryTileUrl = stored;
        final ms = sharedPreferences.getInt(kFinaMapPrefVectorTileFetchedAt);
        if (ms != null) {
          _memoryFetchedAt = DateTime.fromMillisecondsSinceEpoch(ms);
        }
        return stored;
      }
    } catch (_) {}
    return null;
  }

  static bool _isValidTemplate(String url) {
    return url.startsWith('https://') &&
        url.contains('{z}') &&
        url.contains('{x}') &&
        url.contains('{y}');
  }

  /// Resolves the active OpenFreeMap `.pbf` tile URL template. Never throws.
  static Future<String?> resolveTileUrlTemplate({
    http.Client? client,
    bool forceRefresh = false,
  }) {
    final existing = cachedTileUrl;
    final fetchedAt = _memoryFetchedAt;
    if (!forceRefresh &&
        existing != null &&
        fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < _cacheTtl) {
      return Future<String?>.value(existing);
    }
    if (!forceRefresh && _inFlight != null) {
      return _inFlight!;
    }
    final future = _fetchPlanetTileUrl(client: client, fallback: existing);
    if (!forceRefresh) {
      _inFlight = future;
      future.whenComplete(() {
        if (identical(_inFlight, future)) _inFlight = null;
      });
    }
    return future;
  }

  static Future<String?> _fetchPlanetTileUrl({
    http.Client? client,
    String? fallback,
  }) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final res = await httpClient
          .get(
            Uri.parse(openFreeMapPlanetUrl),
            headers: const <String, String>{'User-Agent': _userAgent},
          )
          .timeout(_requestTimeout);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          final tiles = decoded['tiles'];
          if (tiles is List && tiles.isNotEmpty) {
            final candidate = tiles.first.toString().trim();
            if (_isValidTemplate(candidate)) {
              final now = DateTime.now();
              _memoryTileUrl = candidate;
              _memoryFetchedAt = now;
              try {
                await sharedPreferences.setString(
                  kFinaMapPrefVectorTileUrl,
                  candidate,
                );
                await sharedPreferences.setInt(
                  kFinaMapPrefVectorTileFetchedAt,
                  now.millisecondsSinceEpoch,
                );
              } catch (_) {}
              return candidate;
            }
          }
        }
      }
    } catch (_) {
      // Offline or endpoint timeout: fall back to stale cache or null (Esri).
    } finally {
      if (ownsClient) httpClient.close();
    }
    return fallback;
  }

  static String _themeFingerprint(PluginThemeSnapshot t) {
    return '${t.proStyle}_${t.isDark}_${t.bgBase.value}_'
        '${t.surface.value}_${t.accent.value}_${t.info.value}';
  }

  static String _cssHex(Color c) {
    final r = c.red.toRadixString(16).padLeft(2, '0');
    final g = c.green.toRadixString(16).padLeft(2, '0');
    final b = c.blue.toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  /// Generates a clean, minimalist OpenMapTiles / Mapbox GL v8 style JSON
  /// with ZERO POI icons, house numbers, or noisy labels.
  static Map<String, dynamic> buildMinimalStyleJson(PluginThemeSnapshot t) {
    final isDark = t.isDark;
    final landColor =
        isDark ? t.bgBase : Color.lerp(t.bgBase, t.surface, 0.45)!;
    final parkColor =
        Color.lerp(landColor, t.income, isDark ? 0.08 : 0.10)!;
    final waterColor =
        Color.lerp(landColor, t.info, isDark ? 0.18 : 0.18)!;
    final buildingColor = isDark
        ? t.bgElevated2
        : Color.lerp(landColor, t.borderSubtle, 0.55)!;
    final boundaryColor = t.borderStrong;
    final roadCasing = isDark
        ? Color.lerp(t.bgBase, t.borderSubtle, 0.65)!
        : Color.lerp(landColor, t.borderSubtle, 0.85)!;
    final roadMinor = isDark
        ? Color.lerp(t.bgElevated, t.surfaceHigh, 0.65)!
        : t.surface;
    final roadMajor = isDark
        ? Color.lerp(t.surfaceHigh, t.borderStrong, 0.55)!
        : t.surface;
    final roadMotorway = isDark
        ? Color.lerp(t.surfaceHigh, t.textTertiary, 0.35)!
        : Color.lerp(t.surface, t.borderStrong, 0.12)!;
    final roadPath = isDark
        ? Color.lerp(t.bgBase, t.borderSubtle, 0.80)!
        : Color.lerp(landColor, t.borderSubtle, 0.65)!;
    final streetTextColor = t.textTertiary;
    final placeMajorColor = t.textSecondary;
    final placeMinorColor = t.textTertiary;
    final haloHex = _cssHex(landColor);

    final idSuffix = isDark ? 'dark' : 'light';
    return <String, dynamic>{
      'version': 8,
      'id': 'ezwallet-minimal-$idSuffix-${t.proStyle}',
      'metadata': <String, dynamic>{'version': '1'},
      'sources': <String, dynamic>{
        'openmaptiles': <String, dynamic>{
          'type': 'vector',
        },
      },
      'layers': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'background',
          'type': 'background',
          'paint': <String, dynamic>{
            'background-color': _cssHex(landColor),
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
            'fill-color': _cssHex(parkColor),
            'fill-opacity': isDark ? 0.65 : 0.72,
          },
        },
        <String, dynamic>{
          'id': 'park',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'park',
          'paint': <String, dynamic>{
            'fill-color': _cssHex(parkColor),
            'fill-opacity': isDark ? 0.75 : 0.85,
          },
        },
        <String, dynamic>{
          'id': 'water',
          'type': 'fill',
          'source': 'openmaptiles',
          'source-layer': 'water',
          'paint': <String, dynamic>{
            'fill-color': _cssHex(waterColor),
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
            'line-color': _cssHex(waterColor),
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
          'minzoom': 14.5,
          'paint': <String, dynamic>{
            'fill-color': _cssHex(buildingColor),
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
            'line-color': _cssHex(boundaryColor),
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
            'line-color': _cssHex(roadPath),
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
            'line-color': _cssHex(roadCasing),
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
            'line-color': _cssHex(roadMinor),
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
            'line-color': _cssHex(roadCasing),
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
            'line-color': _cssHex(roadMajor),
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
            'line-color': _cssHex(roadCasing),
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
            'line-color': _cssHex(roadMotorway),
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
            'text-color': _cssHex(streetTextColor),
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
            'text-field': '{name}',
            'text-size': 10.5,
          },
          'paint': <String, dynamic>{
            'text-color': _cssHex(placeMinorColor),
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
            'text-color': _cssHex(placeMajorColor),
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
            'text-field': '{name}',
            'text-size': 12.0,
          },
          'paint': <String, dynamic>{
            'text-color': _cssHex(placeMajorColor),
            'text-halo-color': haloHex,
            'text-halo-width': 2.0,
          },
        },
      ],
    };
  }

  /// Memoized `vector_tile_renderer` theme keyed by active EZWallet palette.
  static vtr.Theme buildVectorTheme(PluginThemeSnapshot t) {
    final key = _themeFingerprint(t);
    final cached = _themeCache[key];
    if (cached != null) return cached;
    final built = vtr.ThemeReader().read(buildMinimalStyleJson(t));
    if (_themeCache.length > 10) {
      _themeCache.clear();
    }
    _themeCache[key] = built;
    return built;
  }
}

/// Renders the minimalist theme-matched OpenFreeMap vector base layer, falling
/// back cleanly to Esri Light/Dark Gray Canvas raster tiles while offline or
/// before the initial TileJSON lookup completes.
class FinaMapBaseMapLayer extends StatefulWidget {
  final PluginThemeSnapshot theme;
  final ValueChanged<String>? onAttributionChanged;

  const FinaMapBaseMapLayer({
    super.key,
    required this.theme,
    this.onAttributionChanged,
  });

  @override
  State<FinaMapBaseMapLayer> createState() => _FinaMapBaseMapLayerState();
}

class _FinaMapBaseMapLayerState extends State<FinaMapBaseMapLayer> {
  String? _tileUrlTemplate;
  NetworkVectorTileProvider? _vectorProvider;
  String? _lastReportedAttribution;

  @override
  void initState() {
    super.initState();
    final cached = FinaMapVectorMapService.cachedTileUrl;
    if (cached != null) {
      _tileUrlTemplate = cached;
      _vectorProvider = _createProvider(cached);
      _notifyAttribution(FinaMapVectorMapService.vectorAttribution);
    } else {
      _notifyAttribution(FinaMapVectorMapService.fallbackAttribution);
    }
    unawaited(_refreshUrl());
  }

  NetworkVectorTileProvider _createProvider(String url) {
    return NetworkVectorTileProvider(
      urlTemplate: url,
      maximumZoom: 14,
      httpHeaders: const <String, String>{
        'User-Agent': 'EZWallet-FinaMap/1.0',
      },
    );
  }

  void _notifyAttribution(String text) {
    if (_lastReportedAttribution == text) return;
    _lastReportedAttribution = text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onAttributionChanged?.call(text);
    });
  }

  Future<void> _refreshUrl() async {
    final resolved = await FinaMapVectorMapService.resolveTileUrlTemplate();
    if (!mounted || resolved == null || resolved == _tileUrlTemplate) return;
    setState(() {
      _tileUrlTemplate = resolved;
      _vectorProvider = _createProvider(resolved);
    });
    _notifyAttribution(FinaMapVectorMapService.vectorAttribution);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final provider = _vectorProvider;
    if (provider != null && _tileUrlTemplate != null) {
      final vectorTheme = FinaMapVectorMapService.buildVectorTheme(t);
      return VectorTileLayer(
        theme: vectorTheme,
        tileProviders: TileProviders(<String, VectorTileProvider>{
          'openmaptiles': provider,
        }),
        maximumZoom: 19,
        layerMode: VectorTileLayerMode.raster,
        concurrency: 4,
      );
    }

    // Minimalist Esri Gray Canvas fallback (clean, zero POI noise).
    final baseUrl = t.isDark
        ? FinaMapVectorMapService.esriDarkBaseUrl
        : FinaMapVectorMapService.esriLightBaseUrl;
    final refUrl = t.isDark
        ? FinaMapVectorMapService.esriDarkRefUrl
        : FinaMapVectorMapService.esriLightRefUrl;
    return Stack(
      fit: StackFit.expand,
      children: [
        TileLayer(
          urlTemplate: baseUrl,
          subdomains: const <String>[],
          maxNativeZoom: 16,
          userAgentPackageName: 'com.sangditoive.ezwallet',
        ),
        TileLayer(
          urlTemplate: refUrl,
          subdomains: const <String>[],
          maxNativeZoom: 16,
          userAgentPackageName: 'com.sangditoive.ezwallet',
        ),
      ],
    );
  }
}

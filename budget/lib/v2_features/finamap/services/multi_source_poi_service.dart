import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

@immutable
class PoiSuggestion {
  final String name;
  final String address;
  final double? lat;
  final double? lng;
  final String source; // 'local' | 'geocoder' | 'overpass' | 'photon'
  final String? existingPlaceId;
  final String? brandId;

  const PoiSuggestion({
    required this.name,
    this.address = '',
    this.lat,
    this.lng,
    required this.source,
    this.existingPlaceId,
    this.brandId,
  });

  bool get hasCoordinates => lat != null && lng != null;
}

/// Multi-source POI lookup following plan Section 7:
/// 0. Local saved places (offline, diacritic-insensitive)
/// 1. Android Native `Geocoder` (best-effort helper, never assumed offline)
/// 2. OSM Overpass API (on-demand ~150m radius, cached ~50m cell, bounded retry)
/// 3. Photon (Komoot) search (debounced >= 400ms, cancels previous request)
///
/// Public Nominatim autocomplete / GPS-tick polling is strictly omitted.
class MultiSourcePoiService {
  MultiSourcePoiService({http.Client? client})
      : _client = client ?? http.Client();

  static const Duration _timeout = Duration(seconds: 6);
  static const int _maxRetries = 2;
  static const String _userAgent = 'EZWallet-FinaMap/1.0 (personal-finance-app)';

  final http.Client _client;
  final Map<String, ({DateTime at, List<PoiSuggestion> items})> _overpassCache =
      {};
  int _activeSearchToken = 0;

  void clearCache() {
    _overpassCache.clear();
  }

  /// Normalizes Vietnamese text for diacritic-insensitive matching.
  static String normalizeText(String input) {
    final lower = input.trim().toLowerCase();
    const map = {
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final sb = StringBuffer();
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  List<PoiSuggestion> searchLocalPlaces(
    String query,
    List<FinaMapPlace> savedPlaces, {
    double? nearLat,
    double? nearLng,
  }) {
    final normQ = normalizeText(query);
    final matches = <FinaMapPlace>[];
    for (final p in savedPlaces) {
      if (p.deleted) continue;
      if (normQ.isEmpty ||
          normalizeText(p.name).contains(normQ) ||
          normalizeText(p.address).contains(normQ)) {
        matches.add(p);
      }
    }
    if (nearLat != null && nearLng != null) {
      matches.sort((a, b) {
        final da = a.hasCoordinates
            ? distanceMeters(nearLat, nearLng, a.lat!, a.lng!)
            : double.infinity;
        final db = b.hasCoordinates
            ? distanceMeters(nearLat, nearLng, b.lat!, b.lng!)
            : double.infinity;
        return da.compareTo(db);
      });
    }
    return matches
        .take(12)
        .map((p) => PoiSuggestion(
              name: p.name,
              address: p.address,
              lat: p.lat,
              lng: p.lng,
              source: 'local',
              existingPlaceId: p.placeId,
              brandId: p.brandId,
            ))
        .toList(growable: false);
  }

  /// Searches local saved places first, then queries Photon if online.
  /// Callers should debounce >= 400ms before calling with remote enabled.
  Future<List<PoiSuggestion>> searchPlaces({
    required String query,
    required List<FinaMapPlace> savedPlaces,
    double? biasLat,
    double? biasLng,
    bool allowRemote = true,
  }) async {
    final token = ++_activeSearchToken;
    final local = searchLocalPlaces(
      query,
      savedPlaces,
      nearLat: biasLat,
      nearLng: biasLng,
    );
    if (!allowRemote || query.trim().length < 2) {
      return local;
    }

    final remote = await _searchPhoton(
      query: query.trim(),
      biasLat: biasLat,
      biasLng: biasLng,
    );
    if (token != _activeSearchToken) {
      return local; // Superseded by newer search.
    }
    return <PoiSuggestion>[...local, ...remote];
  }

  /// On-demand nearby POI suggestions (never called per GPS tick).
  Future<List<PoiSuggestion>> fetchNearbySuggestions({
    required double lat,
    required double lng,
    required List<FinaMapPlace> savedPlaces,
    int radiusMeters = 150,
  }) async {
    final out = <PoiSuggestion>[
      ...searchLocalPlaces('', savedPlaces, nearLat: lat, nearLng: lng)
          .where((s) =>
              s.hasCoordinates &&
              distanceMeters(lat, lng, s.lat!, s.lng!) <= 250)
          .take(5),
    ];

    final geo = await FinaMapNativeBridge.reverseGeocode(lat: lat, lng: lng);
    if (geo != null && (geo.name.isNotEmpty || geo.address.isNotEmpty)) {
      out.add(PoiSuggestion(
        name: geo.name.isNotEmpty ? geo.name : geo.address,
        address: geo.address,
        lat: lat,
        lng: lng,
        source: 'geocoder',
        brandId: PlaceIconResolver.matchBrandId(geo.name),
      ));
    }

    final overpass = await _queryOverpassNearby(
      lat: lat,
      lng: lng,
      radiusMeters: radiusMeters,
    );
    out.addAll(overpass);
    return out;
  }

  Future<List<PoiSuggestion>> _queryOverpassNearby({
    required double lat,
    required double lng,
    required int radiusMeters,
  }) async {
    // Round to ~50m cell for disk/memory caching.
    final key =
        '${(lat * 2000).round()}_${(lng * 2000).round()}_$radiusMeters';
    final cached = _overpassCache[key];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 30)) {
      return cached.items;
    }

    final query =
        '[out:json][timeout:5];(node["name"]["amenity"](around:$radiusMeters,$lat,$lng);node["name"]["shop"](around:$radiusMeters,$lat,$lng););out 10;';
    final uri = Uri.https('overpass-api.de', '/api/interpreter', {'data': query});

    for (int attempt = 0; attempt < _maxRetries; attempt++) {
      try {
        final res = await _client
            .get(uri, headers: {'User-Agent': _userAgent})
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final elements = (decoded is Map ? decoded['elements'] : null);
          if (elements is List) {
            final items = <PoiSuggestion>[];
            for (final el in elements.whereType<Map>()) {
              final tags = el['tags'];
              final name = (tags is Map ? tags['name'] : null)?.toString() ?? '';
              if (name.trim().isEmpty) continue;
              final elLat = (el['lat'] as num?)?.toDouble();
              final elLng = (el['lon'] as num?)?.toDouble();
              final street =
                  (tags is Map ? tags['addr:street'] : null)?.toString() ?? '';
              items.add(PoiSuggestion(
                name: name.trim(),
                address: street,
                lat: elLat,
                lng: elLng,
                source: 'overpass',
                brandId: PlaceIconResolver.matchBrandId(name),
              ));
            }
            _overpassCache[key] = (at: DateTime.now(), items: items);
            return items;
          }
        }
      } catch (_) {
        if (attempt + 1 < _maxRetries) {
          await Future<void>.delayed(Duration(milliseconds: 350 * (attempt + 1)));
        }
      }
    }
    return const [];
  }

  Future<List<PoiSuggestion>> _searchPhoton({
    required String query,
    double? biasLat,
    double? biasLng,
  }) async {
    final params = <String, String>{
      'q': query,
      'limit': '8',
    };
    if (biasLat != null && biasLng != null) {
      params['lat'] = biasLat.toStringAsFixed(5);
      params['lon'] = biasLng.toStringAsFixed(5);
    }
    final uri = Uri.https('photon.komoot.io', '/api/', params);
    try {
      final res = await _client
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final features = decoded is Map ? decoded['features'] : null;
      if (features is! List) return const [];
      final out = <PoiSuggestion>[];
      for (final f in features.whereType<Map>()) {
        final props = f['properties'];
        final geom = f['geometry'];
        final coords = geom is Map ? geom['coordinates'] : null;
        if (props is! Map || coords is! List || coords.length < 2) continue;
        final name = (props['name'] ?? props['street'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        final parts = <String>[
          if (props['housenumber'] != null) props['housenumber'].toString(),
          if (props['street'] != null) props['street'].toString(),
          if (props['district'] != null) props['district'].toString(),
          if (props['city'] != null) props['city'].toString(),
        ];
        out.add(PoiSuggestion(
          name: name,
          address: parts.join(', '),
          lng: (coords[0] as num?)?.toDouble(),
          lat: (coords[1] as num?)?.toDouble(),
          source: 'photon',
          brandId: PlaceIconResolver.matchBrandId(name),
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}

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
  final String
      source; // 'local' | 'gmaps' | 'geocoder' | 'arcgis' | 'overpass' | 'photon'
  final String? existingPlaceId;
  final String? brandId;
  final double? distanceMeters;

  const PoiSuggestion({
    required this.name,
    this.address = '',
    this.lat,
    this.lng,
    required this.source,
    this.existingPlaceId,
    this.brandId,
    this.distanceMeters,
  });

  bool get hasCoordinates => lat != null && lng != null;

  PoiSuggestion withDistance(double? d) {
    return PoiSuggestion(
      name: name,
      address: address,
      lat: lat,
      lng: lng,
      source: source,
      existingPlaceId: existingPlaceId,
      brandId: brandId,
      distanceMeters: d,
    );
  }
}

/// Free, keyless, high-accuracy Vietnam POI search combining:
/// 0. Local saved places (offline, diacritic-insensitive)
/// 1. Google Maps shared URL parser (`maps.app.goo.gl` / `google.com/maps/...`)
/// 2. Android Native `Geocoder.getFromLocationName` (Google backend on phone)
/// 3. ArcGIS World Geocoder (`findAddressCandidates`, verified keyless in VN)
/// 4. Photon & Overpass strictly locked to Vietnam bbox & countrycode='VN'
class MultiSourcePoiService {
  MultiSourcePoiService({http.Client? client})
      : _client = client ?? http.Client();

  static const Duration _timeout = Duration(seconds: 6);
  static const int _maxRetries = 2;
  static const String _userAgent = 'EZWallet-FinaMap/1.0 (personal-finance-app)';

  /// Vietnam geographic bounding box: (minLng, minLat, maxLng, maxLat).
  static const String _vnBboxPhoton = '102.1,8.1,109.5,23.4';
  static const double _vnMinLat = 8.1;
  static const double _vnMaxLat = 23.4;
  static const double _vnMinLng = 102.1;
  static const double _vnMaxLng = 109.5;

  final http.Client _client;
  final Map<String, ({DateTime at, List<PoiSuggestion> items})> _overpassCache =
      {};
  final Map<String, ({DateTime at, List<PoiSuggestion> items})> _arcgisCache =
      {};
  int _activeSearchToken = 0;

  void clearCache() {
    _overpassCache.clear();
    _arcgisCache.clear();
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

  static bool isInsideVietnam(double lat, double lng) {
    return lat >= _vnMinLat &&
        lat <= _vnMaxLat &&
        lng >= _vnMinLng &&
        lng <= _vnMaxLng;
  }

  static String formatDistance(double? meters) {
    if (meters == null || meters.isNaN || meters.isInfinite) return '';
    if (meters < 1000) return '${meters.round()} m';
    final km = meters / 1000.0;
    if (km >= 100) return '${km.round()} km';
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  /// Parses direct `google.com/maps/...` URLs (without network calls).
  static PoiSuggestion? parseGoogleMapsCoordinates(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    double? lat;
    double? lng;

    // 1. Exact pin marker: !3d<lat>!4d<lng>
    final pinMatch = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)')
        .firstMatch(trimmed);
    if (pinMatch != null) {
      lat = double.tryParse(pinMatch.group(1)!);
      lng = double.tryParse(pinMatch.group(2)!);
    }

    // 2. Viewport / center: @<lat>,<lng>
    if (lat == null || lng == null) {
      final atMatch = RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)')
          .firstMatch(trimmed);
      if (atMatch != null) {
        lat = double.tryParse(atMatch.group(1)!);
        lng = double.tryParse(atMatch.group(2)!);
      }
    }

    // 3. Query param: ?q=<lat>,<lng> or ll=<lat>,<lng> or query=<lat>,<lng>
    if (lat == null || lng == null) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        for (final key in const ['q', 'query', 'll', 'daddr']) {
          final v = uri.queryParameters[key];
          if (v == null) continue;
          final coordMatch = RegExp(
            r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
          ).firstMatch(v);
          if (coordMatch != null) {
            lat = double.tryParse(coordMatch.group(1)!);
            lng = double.tryParse(coordMatch.group(2)!);
            break;
          }
        }
      }
    }

    if (lat == null || lng == null) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;

    // Extract place name from /maps/place/<name>/
    String name = 'Địa điểm từ Google Maps';
    final placeMatch =
        RegExp(r'/maps/place/([^/@?]+)').firstMatch(trimmed);
    if (placeMatch != null) {
      try {
        final decoded = Uri.decodeComponent(placeMatch.group(1)!)
            .replaceAll('+', ' ')
            .trim();
        if (decoded.isNotEmpty) name = decoded;
      } catch (_) {}
    }

    return PoiSuggestion(
      name: name,
      address: '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
      lat: lat,
      lng: lng,
      source: 'gmaps',
      brandId: PlaceIconResolver.matchBrandId(name),
    );
  }

  /// Resolves Google Maps URLs (including short `maps.app.goo.gl/...` links).
  Future<PoiSuggestion?> tryParseGoogleMapsUrl(String input) async {
    final trimmed = input.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return null;
    }
    final direct = parseGoogleMapsCoordinates(trimmed);
    if (direct != null) return direct;

    final lower = trimmed.toLowerCase();
    final isShortGmaps = lower.contains('maps.app.goo.gl') ||
        lower.contains('goo.gl/maps') ||
        lower.contains('google.com/maps') ||
        lower.contains('google.com.vn/maps');
    if (!isShortGmaps) return null;

    try {
      var currentUri = Uri.parse(trimmed);
      for (int hop = 0; hop < 3; hop++) {
        final req = http.Request('GET', currentUri)
          ..followRedirects = false
          ..headers['User-Agent'] = _userAgent;
        final streamed = await _client.send(req).timeout(_timeout);
        final loc = streamed.headers['location'];
        unawaited(streamed.stream.drain<void>());
        if (loc == null || loc.isEmpty) break;
        final next = currentUri.resolve(loc);
        final parsed = parseGoogleMapsCoordinates(next.toString());
        if (parsed != null) return parsed;
        currentUri = next;
      }
    } catch (_) {}
    return null;
  }

  /// Parses ArcGIS `findAddressCandidates` JSON response.
  static List<PoiSuggestion> parseArcGisCandidatesJson(
    String body, {
    double? biasLat,
    double? biasLng,
    String source = 'arcgis',
  }) {
    final decoded = jsonDecode(body);
    final candidates = decoded is Map ? decoded['candidates'] : null;
    if (candidates is! List) return const [];
    final out = <PoiSuggestion>[];
    for (final c in candidates.whereType<Map>()) {
      final attrs = c['attributes'] is Map ? c['attributes'] as Map : const {};
      final loc = c['location'] is Map ? c['location'] as Map : const {};
      final lat = (loc['y'] as num?)?.toDouble();
      final lng = (loc['x'] as num?)?.toDouble();
      final rawName = (attrs['PlaceName'] ?? c['address'] ?? '').toString().trim();
      if (rawName.isEmpty || lat == null || lng == null) continue;
      final addr = (attrs['Place_addr'] ?? '').toString().trim();
      final dist = (attrs['Distance'] as num?)?.toDouble() ??
          ((biasLat != null && biasLng != null)
              ? distanceMeters(biasLat, biasLng, lat, lng)
              : null);
      out.add(PoiSuggestion(
        name: rawName,
        address: addr,
        lat: lat,
        lng: lng,
        source: source,
        brandId: PlaceIconResolver.matchBrandId(rawName),
        distanceMeters: dist,
      ));
    }
    return out;
  }

  /// Parses Photon GeoJSON features while strictly rejecting non-VN hits when
  /// biasing inside Vietnam and filtering distant irrelevant fuzzy matches.
  static List<PoiSuggestion> parsePhotonFeaturesJson(
    String body, {
    required String query,
    double? biasLat,
    double? biasLng,
    bool lockToVietnam = true,
  }) {
    final decoded = jsonDecode(body);
    final features = decoded is Map ? decoded['features'] : null;
    if (features is! List) return const [];
    final normQ = normalizeText(query);
    final out = <PoiSuggestion>[];
    for (final f in features.whereType<Map>()) {
      final props = f['properties'];
      final geom = f['geometry'];
      final coords = geom is Map ? geom['coordinates'] : null;
      if (props is! Map || coords is! List || coords.length < 2) continue;

      final cc = (props['countrycode'] ?? '').toString().toUpperCase();
      if (lockToVietnam && cc.isNotEmpty && cc != 'VN') {
        continue;
      }

      final lat = (coords[1] as num?)?.toDouble();
      final lng = (coords[0] as num?)?.toDouble();
      if (lat == null || lng == null) continue;
      if (lockToVietnam && !isInsideVietnam(lat, lng)) continue;

      final name = (props['name'] ?? props['street'] ?? '').toString().trim();
      if (name.isEmpty) continue;

      final dist = (biasLat != null && biasLng != null)
          ? distanceMeters(biasLat, biasLng, lat, lng)
          : null;

      // Reject distant hits (>150 km) unless the normalized name actually
      // contains the full query text.
      if (dist != null && dist > 150000 && !normalizeText(name).contains(normQ)) {
        continue;
      }

      final parts = <String>[
        if (props['housenumber'] != null) props['housenumber'].toString(),
        if (props['street'] != null) props['street'].toString(),
        if (props['district'] != null) props['district'].toString(),
        if (props['city'] != null) props['city'].toString(),
      ];
      out.add(PoiSuggestion(
        name: name,
        address: parts.join(', '),
        lng: lng,
        lat: lat,
        source: 'photon',
        brandId: PlaceIconResolver.matchBrandId(name),
        distanceMeters: dist,
      ));
    }
    return out;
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
    return matches.take(12).map((p) {
      final d = (nearLat != null && nearLng != null && p.hasCoordinates)
          ? distanceMeters(nearLat, nearLng, p.lat!, p.lng!)
          : null;
      return PoiSuggestion(
        name: p.name,
        address: p.address,
        lat: p.lat,
        lng: p.lng,
        source: 'local',
        existingPlaceId: p.placeId,
        brandId: p.brandId,
        distanceMeters: d,
      );
    }).toList(growable: false);
  }

  /// Parallel multi-source search ranked by proximity + text relevance.
  Future<List<PoiSuggestion>> searchPlaces({
    required String query,
    required List<FinaMapPlace> savedPlaces,
    double? biasLat,
    double? biasLng,
    String? areaHint,
    bool allowRemote = true,
  }) async {
    final token = ++_activeSearchToken;
    final trimmed = query.trim();

    if (allowRemote &&
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))) {
      final gmaps = await tryParseGoogleMapsUrl(trimmed);
      if (token != _activeSearchToken) return const [];
      if (gmaps != null) {
        final d = (biasLat != null && biasLng != null && gmaps.hasCoordinates)
            ? distanceMeters(biasLat, biasLng, gmaps.lat!, gmaps.lng!)
            : null;
        return <PoiSuggestion>[gmaps.withDistance(d)];
      }
    }

    final local = searchLocalPlaces(
      trimmed,
      savedPlaces,
      nearLat: biasLat,
      nearLng: biasLng,
    );
    if (!allowRemote || trimmed.length < 2) {
      return local;
    }

    final results = await Future.wait<List<PoiSuggestion>>(<Future<List<PoiSuggestion>>>[
      _searchAndroidGeocoder(
        query: trimmed,
        biasLat: biasLat,
        biasLng: biasLng,
        areaHint: areaHint,
      ),
      _searchArcGis(
        query: trimmed,
        biasLat: biasLat,
        biasLng: biasLng,
      ),
      _searchPhoton(
        query: trimmed,
        biasLat: biasLat,
        biasLng: biasLng,
      ),
    ]);

    if (token != _activeSearchToken) {
      return local;
    }

    final merged = _deduplicateAndRank(
      query: trimmed,
      local: local,
      remote: <PoiSuggestion>[...results[0], ...results[1], ...results[2]],
      biasLat: biasLat,
      biasLng: biasLng,
    );
    return merged;
  }

  /// On-demand nearby Vietnamese shops/places (local + ArcGIS + Overpass).
  Future<List<PoiSuggestion>> fetchNearbySuggestions({
    required double lat,
    required double lng,
    required List<FinaMapPlace> savedPlaces,
    int radiusMeters = 250,
  }) async {
    final local = searchLocalPlaces('', savedPlaces, nearLat: lat, nearLng: lng)
        .where((s) => (s.distanceMeters ?? double.infinity) <= 300)
        .take(5)
        .toList();

    final fetched = await Future.wait<List<PoiSuggestion>>(<Future<List<PoiSuggestion>>>[
      _fetchArcGisNearby(lat: lat, lng: lng),
      _queryOverpassNearby(lat: lat, lng: lng, radiusMeters: radiusMeters),
    ]);

    final combined = <PoiSuggestion>[
      ...fetched[0],
      ...fetched[1],
    ];
    final out = _deduplicateAndRank(
      query: '',
      local: local,
      remote: combined,
      biasLat: lat,
      biasLng: lng,
    );
    return out.take(16).toList(growable: false);
  }

  Future<List<PoiSuggestion>> _searchAndroidGeocoder({
    required String query,
    double? biasLat,
    double? biasLng,
    String? areaHint,
  }) async {
    try {
      final hasBias = biasLat != null && biasLng != null;
      final qText = (areaHint != null && areaHint.trim().isNotEmpty)
          ? '$query, ${areaHint.trim()}'
          : query;
      var hits = await FinaMapNativeBridge.forwardGeocode(
        query: qText,
        lowerLeftLat: hasBias ? biasLat - 0.08 : null,
        lowerLeftLng: hasBias ? biasLng - 0.08 : null,
        upperRightLat: hasBias ? biasLat + 0.08 : null,
        upperRightLng: hasBias ? biasLng + 0.08 : null,
        maxResults: 6,
      );
      if (hits.isEmpty && hasBias) {
        hits = await FinaMapNativeBridge.forwardGeocode(
          query: query,
          lowerLeftLat: biasLat - 0.35,
          lowerLeftLng: biasLng - 0.35,
          upperRightLat: biasLat + 0.35,
          upperRightLng: biasLng + 0.35,
          maxResults: 6,
        );
      }
      final lockVn = !hasBias || isInsideVietnam(biasLat, biasLng);
      final out = <PoiSuggestion>[];
      for (final h in hits) {
        if (lockVn &&
            h.countryCode.isNotEmpty &&
            h.countryCode.toUpperCase() != 'VN') {
          continue;
        }
        final d = hasBias
            ? distanceMeters(biasLat, biasLng, h.lat, h.lng)
            : null;
        out.add(PoiSuggestion(
          name: h.name,
          address: h.address,
          lat: h.lat,
          lng: h.lng,
          source: 'geocoder',
          brandId: PlaceIconResolver.matchBrandId(h.name),
          distanceMeters: d,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<PoiSuggestion>> _fetchArcGisNearby({
    required double lat,
    required double lng,
  }) async {
    // Round to ~100 m cell, cache 15 minutes.
    final cacheKey = '${(lat * 1000).round()}_${(lng * 1000).round()}';
    final cached = _arcgisCache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 15)) {
      return cached.items;
    }
    final uri = Uri.https(
      'geocode.arcgis.com',
      '/arcgis/rest/services/World/GeocodeServer/findAddressCandidates',
      <String, String>{
        'category':
            'Coffee Shop,Food,Shops and Service,Nightlife Spot,Arts and Entertainment',
        'location': '$lng,$lat',
        'maxLocations': '12',
        'outFields': 'PlaceName,Place_addr,Type,Distance',
        'f': 'json',
      },
    );
    try {
      final res = await _client
          .get(uri, headers: const <String, String>{'User-Agent': _userAgent})
          .timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final items = parseArcGisCandidatesJson(
        utf8.decode(res.bodyBytes),
        biasLat: lat,
        biasLng: lng,
        source: 'arcgis',
      );
      _arcgisCache[cacheKey] = (at: DateTime.now(), items: items);
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<List<PoiSuggestion>> _searchArcGis({
    required String query,
    double? biasLat,
    double? biasLng,
  }) async {
    final hasBias = biasLat != null && biasLng != null;
    Future<List<PoiSuggestion>> run({required bool useTightExtent}) async {
      final params = <String, String>{
        'SingleLine': query,
        'countryCode': 'VNM',
        'maxLocations': '8',
        'outFields': 'PlaceName,Place_addr,Type,Distance',
        'f': 'json',
      };
      if (hasBias) {
        params['location'] = '$biasLng,$biasLat';
        if (useTightExtent) {
          final xmin = (biasLng - 0.15).toStringAsFixed(4);
          final ymin = (biasLat - 0.15).toStringAsFixed(4);
          final xmax = (biasLng + 0.15).toStringAsFixed(4);
          final ymax = (biasLat + 0.15).toStringAsFixed(4);
          params['searchExtent'] = '$xmin,$ymin,$xmax,$ymax';
        }
      }
      final uri = Uri.https(
        'geocode.arcgis.com',
        '/arcgis/rest/services/World/GeocodeServer/findAddressCandidates',
        params,
      );
      final res = await _client
          .get(uri, headers: const <String, String>{'User-Agent': _userAgent})
          .timeout(_timeout);
      if (res.statusCode != 200) return const [];
      return parseArcGisCandidatesJson(
        utf8.decode(res.bodyBytes),
        biasLat: biasLat,
        biasLng: biasLng,
        source: 'arcgis',
      );
    }

    try {
      var hits = hasBias ? await run(useTightExtent: true) : await run(useTightExtent: false);
      if (hits.length < 3 && hasBias) {
        final wider = await run(useTightExtent: false);
        hits = <PoiSuggestion>[...hits, ...wider];
      }
      return hits;
    } catch (_) {
      return const [];
    }
  }

  Future<List<PoiSuggestion>> _queryOverpassNearby({
    required double lat,
    required double lng,
    required int radiusMeters,
  }) async {
    final key =
        '${(lat * 2000).round()}_${(lng * 2000).round()}_$radiusMeters';
    final cached = _overpassCache[key];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 30)) {
      return cached.items;
    }

    final query =
        '[out:json][timeout:5];(node["name"]["amenity"](around:$radiusMeters,$lat,$lng);node["name"]["shop"](around:$radiusMeters,$lat,$lng););out 10;';
    final uri =
        Uri.https('overpass-api.de', '/api/interpreter', {'data': query});

    for (int attempt = 0; attempt < _maxRetries; attempt++) {
      try {
        final res = await _client
            .get(uri, headers: const <String, String>{'User-Agent': _userAgent})
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(res.bodyBytes));
          final elements = (decoded is Map ? decoded['elements'] : null);
          if (elements is List) {
            final items = <PoiSuggestion>[];
            for (final el in elements.whereType<Map>()) {
              final tags = el['tags'];
              final name =
                  (tags is Map ? tags['name'] : null)?.toString() ?? '';
              if (name.trim().isEmpty) continue;
              final elLat = (el['lat'] as num?)?.toDouble();
              final elLng = (el['lon'] as num?)?.toDouble();
              final street =
                  (tags is Map ? tags['addr:street'] : null)?.toString() ?? '';
              final dist = (elLat != null && elLng != null)
                  ? distanceMeters(lat, lng, elLat, elLng)
                  : null;
              items.add(PoiSuggestion(
                name: name.trim(),
                address: street,
                lat: elLat,
                lng: elLng,
                source: 'overpass',
                brandId: PlaceIconResolver.matchBrandId(name),
                distanceMeters: dist,
              ));
            }
            _overpassCache[key] = (at: DateTime.now(), items: items);
            return items;
          }
        }
      } catch (_) {
        if (attempt + 1 < _maxRetries) {
          await Future<void>.delayed(
            Duration(milliseconds: 350 * (attempt + 1)),
          );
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
    final lockVn = biasLat == null ||
        biasLng == null ||
        isInsideVietnam(biasLat, biasLng);
    final params = <String, String>{
      'q': query,
      'limit': '8',
    };
    if (lockVn) {
      params['bbox'] = _vnBboxPhoton;
    }
    if (biasLat != null && biasLng != null) {
      params['lat'] = biasLat.toStringAsFixed(5);
      params['lon'] = biasLng.toStringAsFixed(5);
    }
    final uri = Uri.https('photon.komoot.io', '/api/', params);
    try {
      final res = await _client
          .get(uri, headers: const <String, String>{'User-Agent': _userAgent})
          .timeout(_timeout);
      if (res.statusCode != 200) return const [];
      return parsePhotonFeaturesJson(
        utf8.decode(res.bodyBytes),
        query: query,
        biasLat: biasLat,
        biasLng: biasLng,
        lockToVietnam: lockVn,
      );
    } catch (_) {
      return const [];
    }
  }

  static List<PoiSuggestion> _deduplicateAndRank({
    required String query,
    required List<PoiSuggestion> local,
    required List<PoiSuggestion> remote,
    double? biasLat,
    double? biasLng,
  }) {
    final kept = <PoiSuggestion>[...local];
    bool isDup(PoiSuggestion cand) {
      final normCand = normalizeText(cand.name);
      for (final ex in kept) {
        if (normalizeText(ex.name) != normCand) continue;
        if (!cand.hasCoordinates || !ex.hasCoordinates) return true;
        if (distanceMeters(cand.lat!, cand.lng!, ex.lat!, ex.lng!) <= 120) {
          return true;
        }
      }
      return false;
    }

    final uniqueRemote = <PoiSuggestion>[];
    for (final r in remote) {
      if (isDup(r)) continue;
      final d = r.distanceMeters ??
          ((biasLat != null && biasLng != null && r.hasCoordinates)
              ? distanceMeters(biasLat, biasLng, r.lat!, r.lng!)
              : null);
      final withDist = r.withDistance(d);
      kept.add(withDist);
      uniqueRemote.add(withDist);
    }

    final normQ = normalizeText(query);
    int tier(PoiSuggestion s) {
      final d = s.distanceMeters ?? double.infinity;
      if (d <= 5000) return 0;
      if (d <= 30000) return 1;
      return 2;
    }

    int textScore(PoiSuggestion s) {
      if (normQ.isEmpty) return 0;
      final n = normalizeText(s.name);
      if (n == normQ) return 0;
      if (n.startsWith(normQ)) return 1;
      if (n.contains(normQ)) return 2;
      return 3;
    }

    uniqueRemote.sort((a, b) {
      final ta = tier(a);
      final tb = tier(b);
      if (ta != tb) return ta.compareTo(tb);
      final sa = textScore(a);
      final sb = textScore(b);
      if (sa != sb) return sa.compareTo(sb);
      final da = a.distanceMeters ?? double.infinity;
      final db = b.distanceMeters ?? double.infinity;
      return da.compareTo(db);
    });

    return <PoiSuggestion>[...local, ...uniqueRemote];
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

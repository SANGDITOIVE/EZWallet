import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:budget/struct/databaseGlobal.dart' show sharedPreferences;
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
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
      source; // 'local' | 'gmaps' | 'google_places' | 'geocoder' | 'arcgis' | 'overpass' | 'photon'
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

  PoiSuggestion copyWith({
    String? name,
    String? address,
    double? lat,
    double? lng,
    String? source,
    String? existingPlaceId,
    String? brandId,
    double? distanceMeters,
  }) {
    return PoiSuggestion(
      name: name ?? this.name,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      source: source ?? this.source,
      existingPlaceId: existingPlaceId ?? this.existingPlaceId,
      brandId: brandId ?? this.brandId,
      distanceMeters: distanceMeters ?? this.distanceMeters,
    );
  }
}

/// Free, keyless, high-accuracy Vietnam POI search combining:
/// 0. Local saved places (offline, diacritic-insensitive)
/// 1. Bulletproof Google Maps shared text / URL / raw coordinate parser
///    (`maps.app.goo.gl`, `goo.gl/maps`, `share.google`, `google.com/maps/...`,
///    multi-hop redirects, HTML `og:image`/`APP_INITIALIZATION_STATE` fallback)
/// 2. Optional BYOK Google Places API (New) (Pro SKU only — 5,000 free/month)
/// 3. Android Native `Geocoder.getFromLocationName` (Google backend on phone)
/// 4. ArcGIS World Geocoder (`findAddressCandidates`, verified keyless in VN)
/// 5. Photon & Overpass strictly locked to Vietnam bbox & countrycode='VN'
class MultiSourcePoiService {
  MultiSourcePoiService({
    http.Client? client,
    String? Function()? googlePlacesApiKeyProvider,
  })  : _client = client ?? http.Client(),
        _googlePlacesApiKeyProvider =
            googlePlacesApiKeyProvider ?? _defaultReadGooglePlacesKey;

  static const Duration _timeout = Duration(seconds: 7);
  static const int _maxRetries = 2;
  static const int _maxHtmlBytes = 200 * 1024;
  static const String _userAgent = 'EZWallet-FinaMap/1.0 (personal-finance-app)';
  static const String _desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';
  static const String _linkPreviewUserAgent = 'WhatsApp/2.24.10.76 A';

  static const String _genericGmapsName = 'Địa điểm từ Google Maps';

  /// Vietnam geographic bounding box: (minLng, minLat, maxLng, maxLat).
  static const String _vnBboxPhoton = '102.1,8.1,109.5,23.4';
  static const double _vnMinLat = 8.1;
  static const double _vnMaxLat = 23.4;
  static const double _vnMinLng = 102.1;
  static const double _vnMaxLng = 109.5;

  final http.Client _client;
  final String? Function() _googlePlacesApiKeyProvider;
  final Map<String, ({DateTime at, List<PoiSuggestion> items})> _overpassCache =
      {};
  final Map<String, ({DateTime at, List<PoiSuggestion> items})> _arcgisCache =
      {};
  int _activeSearchToken = 0;

  static String? _defaultReadGooglePlacesKey() {
    try {
      final raw = sharedPreferences.getString(kFinaMapPrefGooglePlacesApiKey);
      if (raw == null) return null;
      final trimmed = raw.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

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

  /// Extracts the first `http://` or `https://` URL embedded inside arbitrary
  /// shared text (e.g. `"Beanbus Coffee Lab\nhttps://maps.app.goo.gl/abc?g_st=aw"`).
  static String? extractUrlFromText(String input) {
    final m = RegExp(r'https?://[^\s<>"]+').firstMatch(input);
    if (m == null) return null;
    var url = m.group(0)!;
    while (url.isNotEmpty &&
        (url.endsWith(')') ||
            url.endsWith('.') ||
            url.endsWith(',') ||
            url.endsWith(';'))) {
      url = url.substring(0, url.length - 1);
    }
    return url.isEmpty ? null : url;
  }

  /// Extracts a human-readable place name hint from shared text outside the URL.
  static String? _extractSharedNameHint(String rawInput, String url) {
    var remainder = rawInput.replaceFirst(url, '').trim();
    if (remainder.isEmpty) return null;
    final lines = remainder
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim().replaceAll(RegExp(r'^[-–—•·:\s]+|[-–—•·:\s]+$'), ''))
        .where((l) => l.isNotEmpty && !l.startsWith('http'))
        .toList();
    if (lines.isEmpty) return null;
    final first = lines.first;
    final lower = first.toLowerCase();
    if (lower == 'google maps' ||
        lower.contains('shared location') ||
        lower.contains('vị trí đã chia sẻ')) {
      return null;
    }
    return first.length > 120 ? first.substring(0, 120).trim() : first;
  }

  /// Parses raw decimal coordinates such as `"20.9373, 106.3146"`.
  static PoiSuggestion? parseRawCoordinates(String input) {
    final m = RegExp(
      r'^\s*(-?\d{1,2}\.\d{3,})\s*,\s*(-?\d{1,3}\.\d{3,})\s*$',
    ).firstMatch(input);
    if (m == null) return null;
    final lat = double.tryParse(m.group(1)!);
    final lng = double.tryParse(m.group(2)!);
    if (lat == null || lng == null) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    if (lat == 0.0 && lng == 0.0) return null;
    return PoiSuggestion(
      name: '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
      address: '',
      lat: lat,
      lng: lng,
      source: 'gmaps',
    );
  }

  static bool _isSupportedMapsUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('maps.app.goo.gl') ||
        lower.contains('goo.gl/maps') ||
        lower.contains('goo.gl/') ||
        lower.contains('g.co/') ||
        lower.contains('share.google') ||
        lower.contains('google.com/maps') ||
        lower.contains('google.com.vn/maps') ||
        lower.contains('maps.google.');
  }

  /// Splits Google Maps / legacy place titles like
  /// `"HiHi Kafe, 5/133 Trương Mỹ, Lê Thanh Nghị, Hải Phòng"` or
  /// `"Cafe · 12 Nguyễn Trãi"` into a clean place [name] and [address].
  static ({String name, String address}) splitPlaceNameAndAddress(
    String rawTitle, {
    String existingAddress = '',
  }) {
    final trimmed = rawTitle.trim();
    final trimmedExisting = existingAddress.trim();
    if (trimmed.isEmpty) {
      return (name: '', address: trimmedExisting);
    }

    // Case 1: Google Maps `og:title` separator "Name · Address"
    if (trimmed.contains(' · ')) {
      final parts = trimmed
          .split(' · ')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length >= 2) {
        final name = parts.first;
        final fromTitle = parts.sublist(1).join(', ').trim();
        final address = _pickRicherAddress(fromTitle, trimmedExisting);
        return (name: name, address: address);
      }
    }

    // Case 2: Comma-separated "Name, 181 Phạm Văn Đồng, ..."
    if (trimmed.contains(',')) {
      final parts = trimmed
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length >= 2) {
        final head = parts.first;
        final tailParts = parts.sublist(1);
        final firstTail = tailParts.first;
        final firstTailLower = normalizeText(firstTail);
        final looksLikeAddressStart =
            RegExp(r'^\d+').hasMatch(firstTail) ||
            RegExp(
              r'^(so |d\.|duong |pho |ngo |ngach |hem |khu |lo |tang |toa |phuong |p\.|xa |thi tran |tt\.|quan |q\.|huyen |tp\.?\s|thanh pho |tinh )',
            ).hasMatch(firstTailLower);
        if (head.isNotEmpty && (looksLikeAddressStart || tailParts.length >= 2)) {
          final fromTitle = tailParts.join(', ').trim();
          final address = _pickRicherAddress(fromTitle, trimmedExisting);
          return (name: head, address: address);
        }
      }
    }

    return (name: trimmed, address: trimmedExisting);
  }

  static String _pickRicherAddress(String candidateA, String candidateB) {
    final a = _cleanAddressSegments(candidateA);
    final b = _cleanAddressSegments(candidateB);
    if (a.isEmpty) return b;
    if (b.isEmpty) return a;
    final normA = normalizeText(a);
    final normB = normalizeText(b);
    if (normA == normB) return a;
    if (normA.contains(normB)) return a;
    if (normB.contains(normA)) return b;
    final aHasDigit = RegExp(r'\d').hasMatch(a);
    final bHasDigit = RegExp(r'\d').hasMatch(b);
    if (aHasDigit && !bHasDigit) return a;
    if (bHasDigit && !aHasDigit) return b;
    return a.length >= b.length ? a : b;
  }

  static bool _isPlusCode(String segment) {
    return RegExp(
      r'^[23456789CFGHJMPQRVWX]{4,8}\+[23456789CFGHJMPQRVWX]{2,3}$',
      caseSensitive: false,
    ).hasMatch(segment.trim());
  }

  static bool _isBarePostalOrCountry(String segment) {
    final trimmed = segment.trim();
    if (RegExp(r'^\d{5,6}$').hasMatch(trimmed)) return true;
    final norm = normalizeText(trimmed);
    return norm == 'viet nam' || norm == 'vietnam' || norm == 'vn';
  }

  static String _stripTrailingPostalCode(String segment) {
    return segment.trim().replaceAll(RegExp(r'\s+\d{5,6}$'), '').trim();
  }

  static String _cleanAddressSegments(String raw) {
    if (raw.trim().isEmpty) return '';
    final parts = raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
    final seen = <String>{};
    final out = <String>[];
    for (final rawSeg in parts) {
      final p = _stripTrailingPostalCode(rawSeg);
      if (p.isEmpty || _isPlusCode(p) || _isBarePostalOrCountry(p)) continue;
      final norm = normalizeText(p);
      if (norm.isEmpty || seen.contains(norm)) continue;
      seen.add(norm);
      out.add(p);
    }
    return out.join(', ');
  }

  static bool _hasWardAdminPrefix(String segment) {
    final norm = normalizeText(segment.trim());
    return RegExp(
      r'^(phuong |p\.|xa |thi tran |tt\.|khu pho |thon |ap |to )',
    ).hasMatch(norm);
  }

  /// Formats Vietnamese structured geocoder fields into an unambiguous string
  /// (e.g. `"5/133 Trương Mỹ, Phường Lê Thanh Nghị, Hải Phòng"`), stripping
  /// Plus Codes / postal codes / `"Việt Nam"` and prefixing bare ward names
  /// with `"Phường "` (unless `rawLine` explicitly specifies `"Xã "` or
  /// `"Thị trấn "`).
  static String formatVietnameseAddress({
    String? houseNumber,
    String? street,
    String? ward,
    String? district,
    String? province,
    String? rawLine,
  }) {
    final cleanHouse = (houseNumber ?? '').trim();
    final cleanStreet = (street ?? '').trim();
    final cleanWardRaw = (ward ?? '').trim();
    final cleanDistrict = (district ?? '').trim();
    final cleanProvince = _stripTrailingPostalCode(province ?? '');
    final cleanRaw = (rawLine ?? '').trim();

    final segments = <String>[];
    final seenNorm = <String>{};

    void addUnique(String value) {
      final v = _stripTrailingPostalCode(value);
      if (v.isEmpty || _isPlusCode(v) || _isBarePostalOrCountry(v)) return;
      final norm = normalizeText(v);
      if (norm.isEmpty || seenNorm.contains(norm)) return;
      seenNorm.add(norm);
      segments.add(v);
    }

    // 1. Street line (avoid duplicating houseNumber if street already contains it).
    if (cleanHouse.isNotEmpty && cleanStreet.isNotEmpty) {
      final streetNorm = normalizeText(cleanStreet);
      final houseNorm = normalizeText(cleanHouse);
      if (streetNorm.startsWith(houseNorm)) {
        addUnique(cleanStreet);
      } else {
        addUnique('$cleanHouse $cleanStreet');
      }
    } else if (cleanStreet.isNotEmpty) {
      addUnique(cleanStreet);
    } else if (cleanHouse.isNotEmpty && !_isPlusCode(cleanHouse)) {
      addUnique(cleanHouse);
    }

    // 2. Ward / subLocality — preserve explicit admin prefix or default to "Phường ".
    String wardNorm = '';
    if (cleanWardRaw.isNotEmpty &&
        !_isPlusCode(cleanWardRaw) &&
        !_isBarePostalOrCountry(cleanWardRaw)) {
      String formattedWard = cleanWardRaw;
      if (!_hasWardAdminPrefix(cleanWardRaw)) {
        final normWard = normalizeText(cleanWardRaw);
        final normRaw = normalizeText(cleanRaw);
        if (normRaw.contains('xa $normWard')) {
          formattedWard = 'Xã $cleanWardRaw';
        } else if (normRaw.contains('thi tran $normWard')) {
          formattedWard = 'Thị trấn $cleanWardRaw';
        } else if (normRaw.contains('phuong $normWard')) {
          formattedWard = 'Phường $cleanWardRaw';
        } else {
          formattedWard = 'Phường $cleanWardRaw';
        }
      }
      wardNorm = normalizeText(cleanWardRaw);
      final isSameAsProvince = cleanProvince.isNotEmpty &&
          normalizeText(cleanProvince) == wardNorm;
      final isSameAsDistrict = cleanDistrict.isNotEmpty &&
          normalizeText(cleanDistrict) == wardNorm;
      if (!isSameAsProvince && !isSameAsDistrict) {
        addUnique(formattedWard);
      } else if (!isSameAsProvince) {
        addUnique(formattedWard);
      }
    }

    // 3. District (only if distinct from ward and province).
    if (cleanDistrict.isNotEmpty &&
        !_isPlusCode(cleanDistrict) &&
        !_isBarePostalOrCountry(cleanDistrict)) {
      final dNorm = normalizeText(cleanDistrict);
      final sameAsWard = wardNorm.isNotEmpty &&
          (dNorm == wardNorm || dNorm.endsWith(' $wardNorm'));
      final sameAsProvince = cleanProvince.isNotEmpty &&
          dNorm == normalizeText(cleanProvince);
      if (!sameAsWard && !sameAsProvince) {
        addUnique(cleanDistrict);
      }
    }

    // 4. Province / City.
    if (cleanProvince.isNotEmpty) {
      addUnique(cleanProvince);
    }

    if (segments.isNotEmpty) {
      return segments.join(', ');
    }
    return _cleanAddressSegments(cleanRaw);
  }

  /// Returns true when the input text contains raw coordinates or a Google Maps
  /// link (including prefixed share strings from Android Google Maps).
  static bool looksLikeMapsLinkOrCoords(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return false;
    if (parseRawCoordinates(trimmed) != null) return true;
    final url = extractUrlFromText(trimmed);
    if (url == null) return false;
    return _isSupportedMapsUrl(url);
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#183;', '·')
        .replaceAll('&middot;', '·')
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
          final code = int.tryParse(m.group(1)!);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        })
        .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
          final code = int.tryParse(m.group(1)!, radix: 16);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        });
  }

  static bool _isValidLatLng(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (!lat.isFinite || !lng.isFinite) return false;
    if (lat.abs() > 90 || lng.abs() > 180) return false;
    if (lat == 0.0 && lng == 0.0) return false;
    return true;
  }

  static bool _isGenericGmapsTitle(String raw) {
    final lower = raw.trim().toLowerCase();
    return lower.isEmpty ||
        lower == 'google maps' ||
        lower == 'maps' ||
        lower == 'google' ||
        lower.startsWith('find local businesses') ||
        lower.startsWith('tìm doanh nghiệp địa phương');
  }

  /// Parses direct `google.com/maps/...` URLs (without network calls).
  ///
  /// Prioritizes the **last** `!3d<lat>!4d<lng>` pair (exact dropped pin in
  /// nested Google Maps URLs), then `!2d<lng>!3d<lat>` embed coords, then query
  /// parameters (`q`, `query`, `ll`, `daddr`, `center`, `sll`), and falls back
  /// to `@<lat>,<lng>` viewport center only when no exact pin is present.
  static PoiSuggestion? parseGoogleMapsCoordinates(
    String rawUrl, {
    String? fallbackName,
  }) {
    final result = _parseGoogleMapsUrlDetailed(
      rawUrl,
      fallbackName: fallbackName,
    );
    return result?.suggestion;
  }

  static ({PoiSuggestion suggestion, bool hasExactPin})?
      _parseGoogleMapsUrlDetailed(
    String rawUrl, {
    String? fallbackName,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    double? lat;
    double? lng;
    bool hasExactPin = false;

    // 1. Exact dropped pin: LAST !3d<lat>!4d<lng> match wins!
    final pinMatches =
        RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)').allMatches(trimmed);
    if (pinMatches.isNotEmpty) {
      final lastPin = pinMatches.last;
      final pLat = double.tryParse(lastPin.group(1)!);
      final pLng = double.tryParse(lastPin.group(2)!);
      if (_isValidLatLng(pLat, pLng)) {
        lat = pLat;
        lng = pLng;
        hasExactPin = true;
      }
    }

    // 2. Embed / protobuf format: !2d<lng>!3d<lat> (note reversed order!)
    if (lat == null || lng == null) {
      final pbMatches = RegExp(r'!2d(-?\d+(?:\.\d+)?)!3d(-?\d+(?:\.\d+)?)')
          .allMatches(trimmed);
      if (pbMatches.isNotEmpty) {
        final lastPb = pbMatches.last;
        final pLng = double.tryParse(lastPb.group(1)!);
        final pLat = double.tryParse(lastPb.group(2)!);
        if (_isValidLatLng(pLat, pLng)) {
          lat = pLat;
          lng = pLng;
          hasExactPin = true;
        }
      }
    }

    // 3. Query params: q, query, ll, daddr, center, sll.
    final uri = Uri.tryParse(trimmed);
    String? queryTextName;
    if (uri != null) {
      for (final key in const ['q', 'query', 'll', 'daddr', 'center', 'sll']) {
        final v = uri.queryParameters[key];
        if (v == null || v.trim().isEmpty) continue;
        final decodedVal = v.replaceAll('%2C', ',').replaceAll('%2c', ',');
        final coordMatch = RegExp(
          r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
        ).firstMatch(decodedVal);
        if (coordMatch != null) {
          if (lat == null || lng == null) {
            final qLat = double.tryParse(coordMatch.group(1)!);
            final qLng = double.tryParse(coordMatch.group(2)!);
            if (_isValidLatLng(qLat, qLng)) {
              lat = qLat;
              lng = qLng;
              hasExactPin = true;
            }
          }
        } else if (key == 'q' || key == 'query') {
          final candidate = decodedVal.replaceAll('+', ' ').trim();
          if (candidate.isNotEmpty && !_isGenericGmapsTitle(candidate)) {
            queryTextName ??= candidate;
          }
        }
      }
    }

    // 4. Viewport / center fallback: @<lat>,<lng>
    if (lat == null || lng == null) {
      final atMatch = RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)')
          .firstMatch(trimmed);
      if (atMatch != null) {
        final aLat = double.tryParse(atMatch.group(1)!);
        final aLng = double.tryParse(atMatch.group(2)!);
        if (_isValidLatLng(aLat, aLng)) {
          lat = aLat;
          lng = aLng;
          hasExactPin = false;
        }
      }
    }

    if (!_isValidLatLng(lat, lng)) return null;

    // Extract place name from /maps/place/<name>/ or ?q=<name> or fallbackName.
    String name = '';
    final placeMatch = RegExp(r'/maps/place/([^/@?]+)').firstMatch(trimmed);
    if (placeMatch != null) {
      try {
        final decoded = Uri.decodeComponent(placeMatch.group(1)!)
            .replaceAll('+', ' ')
            .trim();
        if (decoded.isNotEmpty && !_isGenericGmapsTitle(decoded)) {
          name = decoded;
        }
      } catch (_) {}
    }
    if (name.isEmpty && queryTextName != null) {
      name = queryTextName;
    }
    if (name.isEmpty && fallbackName != null && fallbackName.trim().isNotEmpty) {
      name = fallbackName.trim();
    }
    if (name.isEmpty) {
      name = _genericGmapsName;
    }

    final split = splitPlaceNameAndAddress(name);
    final finalName = split.name.isNotEmpty ? split.name : name;
    final finalAddr = split.address;

    return (
      suggestion: PoiSuggestion(
        name: finalName,
        address: finalAddr,
        lat: lat,
        lng: lng,
        source: 'gmaps',
        brandId: PlaceIconResolver.matchBrandId(finalName),
      ),
      hasExactPin: hasExactPin,
    );
  }

  /// Extracts a human-readable place name hint from `/maps/search/<query>` or
  /// `/maps/place/<name>` or `?q=<name>` when the URL has no coordinates.
  static String? _extractNameFromMapsUrl(String url) {
    final placeMatch = RegExp(r'/maps/(?:place|search)/([^/@?]+)').firstMatch(url);
    if (placeMatch != null) {
      try {
        final decoded = Uri.decodeComponent(placeMatch.group(1)!)
            .replaceAll('+', ' ')
            .trim();
        if (decoded.isNotEmpty && !_isGenericGmapsTitle(decoded)) {
          return decoded;
        }
      } catch (_) {}
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      for (final key in const ['q', 'query']) {
        final v = uri.queryParameters[key]?.trim() ?? '';
        if (v.isNotEmpty && !_isGenericGmapsTitle(v)) {
          return v;
        }
      }
    }
    return null;
  }

  static String? _extractMetaContent(String html, String attrName, String value) {
    final p1 = RegExp(
      '<meta[^>]+$attrName=["\']$value["\'][^>]+content=["\']([^"\']+)["\']',
      caseSensitive: false,
    ).firstMatch(html);
    if (p1 != null) return _decodeHtmlEntities(p1.group(1)!).trim();
    final p2 = RegExp(
      '<meta[^>]+content=["\']([^"\']+)["\'][^>]+$attrName=["\']$value["\']',
      caseSensitive: false,
    ).firstMatch(html);
    if (p2 != null) return _decodeHtmlEntities(p2.group(1)!).trim();
    return null;
  }

  /// Extracts a Google Maps feature ID (`0x...:0x...`) from `ftid=`, `!1s`,
  /// standalone hex pair, or decimal `cid=` query parameter (converted to
  /// `0x0:0x<hex>`).
  static String? extractGoogleFeatureId(String input) {
    if (input.isEmpty) return null;
    final ftidParam = RegExp(
      r'[?&]ftid=(0x[0-9a-fA-F]+:0x[0-9a-fA-F]+)',
    ).firstMatch(input);
    if (ftidParam != null) return ftidParam.group(1)!;

    final encodedFtidParam = RegExp(
      r'[?&]ftid=(0x[0-9a-fA-F]+)%3A(0x[0-9a-fA-F]+)',
      caseSensitive: false,
    ).firstMatch(input);
    if (encodedFtidParam != null) {
      return '${encodedFtidParam.group(1)!}:${encodedFtidParam.group(2)!}';
    }

    final pbMatch = RegExp(
      r'!1s(0x[0-9a-fA-F]+:0x[0-9a-fA-F]+)',
    ).firstMatch(input);
    if (pbMatch != null) return pbMatch.group(1)!;

    final cidMatch = RegExp(r'[?&]cid=(\d+)').firstMatch(input);
    if (cidMatch != null) {
      final cidBig = BigInt.tryParse(cidMatch.group(1)!);
      if (cidBig != null && cidBig > BigInt.zero) {
        return '0x0:0x${cidBig.toRadixString(16)}';
      }
    }

    final barePair = RegExp(
      r'(0x[0-9a-fA-F]{6,}:0x[0-9a-fA-F]{6,})',
    ).firstMatch(input);
    if (barePair != null) return barePair.group(1)!;

    return null;
  }

  /// Parses Google Maps `/maps/preview/place` JSON (strips `)]}'` prefix).
  /// Returns exact dropped-pin coordinates, Vietnamese place name, and
  /// unambiguously formatted Vietnamese address without requiring an API key.
  static PoiSuggestion? parseGooglePreviewPlaceJson(
    String body, {
    String? fallbackName,
  }) {
    if (body.isEmpty) return null;
    var cleaned = body.trimLeft();
    if (cleaned.startsWith(")]}'")) {
      cleaned = cleaned.substring(4).trimLeft();
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(cleaned);
    } catch (_) {
      return null;
    }
    if (decoded is! List || decoded.length <= 6) return null;
    final place = decoded[6];
    if (place is! List) return null;

    // Coordinates: place[9] = [null, null, lat, lng]
    double? lat;
    double? lng;
    if (place.length > 9 && place[9] is List) {
      final coordList = place[9] as List;
      if (coordList.length >= 4) {
        final cLat = (coordList[2] as num?)?.toDouble();
        final cLng = (coordList[3] as num?)?.toDouble();
        if (_isValidLatLng(cLat, cLng)) {
          lat = cLat;
          lng = cLng;
        }
      }
    }
    if (!_isValidLatLng(lat, lng)) return null;

    // Name: place[11]
    String name = '';
    if (place.length > 11 && place[11] is String) {
      final rawName = (place[11] as String).trim();
      if (!_isGenericGmapsTitle(rawName)) {
        name = rawName;
      }
    }
    if (name.isEmpty && fallbackName != null && fallbackName.trim().isNotEmpty) {
      name = fallbackName.trim();
    }
    if (name.isEmpty) {
      name = _genericGmapsName;
    }

    // Address lines: place[2] (list) and place[39] (formatted string)
    final raw39 = (place.length > 39 && place[39] is String)
        ? (place[39] as String).trim()
        : '';
    final cleanLines = <String>[];
    if (place.length > 2 && place[2] is List) {
      for (final item in place[2] as List) {
        if (item is! String) continue;
        final seg = _stripTrailingPostalCode(item);
        if (seg.isEmpty || _isPlusCode(seg) || _isBarePostalOrCountry(seg)) {
          continue;
        }
        cleanLines.add(seg);
      }
    }

    String address = '';
    if (cleanLines.length >= 4) {
      address = formatVietnameseAddress(
        street: cleanLines[0],
        ward: cleanLines[1],
        district: cleanLines[2],
        province: cleanLines.last,
        rawLine: raw39.isNotEmpty ? raw39 : cleanLines.join(', '),
      );
    } else if (cleanLines.length == 3) {
      address = formatVietnameseAddress(
        street: cleanLines[0],
        ward: cleanLines[1],
        province: cleanLines[2],
        rawLine: raw39.isNotEmpty ? raw39 : cleanLines.join(', '),
      );
    } else if (cleanLines.length == 2) {
      address = cleanLines.join(', ');
    } else if (cleanLines.length == 1) {
      address = cleanLines.first;
    } else if (raw39.isNotEmpty) {
      address = _cleanAddressSegments(raw39);
    }

    return PoiSuggestion(
      name: name,
      address: address,
      lat: lat,
      lng: lng,
      source: 'gmaps',
      brandId: PlaceIconResolver.matchBrandId(name),
    );
  }

  Future<PoiSuggestion?> _fetchGooglePreviewPlace(
    String ftid, {
    String? fallbackName,
  }) async {
    final safeFtid = ftid.trim();
    if (safeFtid.isEmpty) return null;
    final uri = Uri.parse(
      'https://www.google.com/maps/preview/place'
      '?authuser=0&hl=vi&gl=vn'
      '&pb=!1m17!1s$safeFtid!3m12!1m3!1d1000!2d105.8!3d21.0'
      '!2m3!1f0!2f0!3f0!3m2!1i1024!2i768!4f13.1!4m2!3d0!4d0',
    );
    try {
      final res = await _client
          .get(
            uri,
            headers: const <String, String>{
              'User-Agent': _desktopUserAgent,
              'Accept-Language': 'vi-VN,vi;q=0.9,en;q=0.5',
            },
          )
          .timeout(_timeout);
      if (res.statusCode != 200) return null;
      return parseGooglePreviewPlaceJson(
        utf8.decode(res.bodyBytes, allowMalformed: true),
        fallbackName: fallbackName,
      );
    } catch (_) {
      return null;
    }
  }

  /// Extracts exact pin coordinates, Vietnamese place name, and street address
  /// from Google Maps HTML (useful for `share.google`, `?ftid=...`, or mobile
  /// links whose redirect URL omits coordinates).
  static PoiSuggestion? parseGoogleMapsHtml(
    String html, {
    String? fallbackUrl,
    String? fallbackName,
  }) {
    if (html.isEmpty) return null;

    // Extract title/description first so we can reject IP-geolocation
    // staticmap?center= coords when Google serves a generic shell page.
    final rawTitle = _extractMetaContent(html, 'property', 'og:title') ??
        _extractMetaContent(html, 'itemprop', 'name') ??
        '';
    final rawDesc = _extractMetaContent(html, 'property', 'og:description') ?? '';
    final hasSpecificTitle = !_isGenericGmapsTitle(rawTitle);

    double? lat;
    double? lng;

    // 1. Exact pin marker inside HTML / canonical URL (last !3d...!4d...).
    final pinMatches =
        RegExp(r'!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)').allMatches(html);
    if (pinMatches.isNotEmpty) {
      final last = pinMatches.last;
      final pLat = double.tryParse(last.group(1)!);
      final pLng = double.tryParse(last.group(2)!);
      if (_isValidLatLng(pLat, pLng)) {
        lat = pLat;
        lng = pLng;
      }
    }

    // 2. og:image / staticmap `markers=...lat,lng`
    if (lat == null || lng == null) {
      final markersMatch = RegExp(
        r'markers=[^"&\s]*?(-?\d+\.\d+)(?:%2C|,)(-?\d+\.\d+)',
        caseSensitive: false,
      ).firstMatch(html);
      if (markersMatch != null) {
        final mLat = double.tryParse(markersMatch.group(1)!);
        final mLng = double.tryParse(markersMatch.group(2)!);
        if (_isValidLatLng(mLat, mLng)) {
          lat = mLat;
          lng = mLng;
        }
      }
    }

    // 3. og:image / staticmap `center=lat%2Clng` — ONLY trust when og:title is
    // specific (otherwise Google returns an IP-geolocation center!).
    if ((lat == null || lng == null) && hasSpecificTitle) {
      final centerMatch = RegExp(
        r'center=(-?\d+\.\d+)(?:%2C|,)(-?\d+\.\d+)',
        caseSensitive: false,
      ).firstMatch(html);
      if (centerMatch != null) {
        final cLat = double.tryParse(centerMatch.group(1)!);
        final cLng = double.tryParse(centerMatch.group(2)!);
        if (_isValidLatLng(cLat, cLng)) {
          lat = cLat;
          lng = cLng;
        }
      }
    }

    // 4. Google Maps APP_INITIALIZATION_STATE exact pin tuple `[null,null,lat,lng]`.
    if (lat == null || lng == null) {
      final initStateMatch = RegExp(
        r'\[null,null,(-?\d{1,2}\.\d{4,}),(-?\d{1,3}\.\d{4,})\]',
      ).firstMatch(html);
      if (initStateMatch != null) {
        final iLat = double.tryParse(initStateMatch.group(1)!);
        final iLng = double.tryParse(initStateMatch.group(2)!);
        if (_isValidLatLng(iLat, iLng)) {
          lat = iLat;
          lng = iLng;
        }
      }
    }

    // 5. Canonical `/@lat,lng` inside HTML.
    if (lat == null || lng == null) {
      final atMatch =
          RegExp(r'/@(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)').firstMatch(html);
      if (atMatch != null) {
        final aLat = double.tryParse(atMatch.group(1)!);
        final aLng = double.tryParse(atMatch.group(2)!);
        if (_isValidLatLng(aLat, aLng)) {
          lat = aLat;
          lng = aLng;
        }
      }
    }

    String name = '';
    String address = '';
    if (hasSpecificTitle) {
      final split = splitPlaceNameAndAddress(rawTitle);
      name = split.name;
      address = split.address;
    }
    if (address.isEmpty &&
        !_isGenericGmapsTitle(rawDesc) &&
        !rawDesc.contains('★★★★★')) {
      address = _cleanAddressSegments(rawDesc);
    }

    // Fall back to canonical URL if HTML itself didn't expose coords.
    if (!_isValidLatLng(lat, lng) && fallbackUrl != null) {
      final fromUrl = parseGoogleMapsCoordinates(
        fallbackUrl,
        fallbackName: name.isNotEmpty ? name : fallbackName,
      );
      if (fromUrl != null) {
        return fromUrl.copyWith(
          name: name.isNotEmpty ? name : fromUrl.name,
          address: address.isNotEmpty ? address : fromUrl.address,
        );
      }
    }

    if (!_isValidLatLng(lat, lng)) return null;

    if (name.isEmpty && fallbackUrl != null) {
      name = _extractNameFromMapsUrl(fallbackUrl) ?? '';
    }
    if (name.isEmpty && fallbackName != null && fallbackName.trim().isNotEmpty) {
      name = fallbackName.trim();
    }
    if (name.isEmpty) {
      name = _genericGmapsName;
    }

    return PoiSuggestion(
      name: name,
      address: address,
      lat: lat,
      lng: lng,
      source: 'gmaps',
      brandId: PlaceIconResolver.matchBrandId(name),
    );
  }

  Future<String> _readCappedBody(http.StreamedResponse streamed) async {
    final bytes = <int>[];
    final completer = Completer<void>();
    StreamSubscription<List<int>>? sub;
    sub = streamed.stream.listen(
      (chunk) {
        final remaining = _maxHtmlBytes - bytes.length;
        if (remaining > 0) {
          if (chunk.length <= remaining) {
            bytes.addAll(chunk);
          } else {
            bytes.addAll(chunk.sublist(0, remaining));
          }
        }
        if (bytes.length >= _maxHtmlBytes) {
          unawaited(sub?.cancel());
          if (!completer.isCompleted) completer.complete();
        }
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      onError: (_) {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    await completer.future.timeout(_timeout, onTimeout: () {
      unawaited(sub?.cancel());
    });
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Resolves arbitrary pasted/shared Google Maps text, short links
  /// (`maps.app.goo.gl`, `goo.gl/maps`, `g.co/`, `share.google`), or raw
  /// `lat, lng` coordinates via multi-hop redirects, `ftid`/`cid` exact-pin
  /// preview JSON, and SSR HTML metadata fallback.
  Future<PoiSuggestion?> tryParseGoogleMapsUrl(
    String input, {
    double? biasLat,
    double? biasLng,
  }) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    // 0. Raw decimal coordinates.
    final rawCoord = parseRawCoordinates(trimmed);
    if (rawCoord != null) return rawCoord;

    // 1. Extract URL from share text (handles `"Tên quán\nhttps://maps.app.goo.gl/..."`).
    final url = extractUrlFromText(trimmed);
    if (url == null || !_isSupportedMapsUrl(url)) return null;
    final rawSharedHint = _extractSharedNameHint(trimmed, url);
    final splitSharedHint = rawSharedHint != null
        ? splitPlaceNameAndAddress(rawSharedHint)
        : null;
    final sharedNameHint = splitSharedHint?.name ?? rawSharedHint;
    final sharedAddrHint = splitSharedHint?.address ?? '';

    // 2. Direct exact pin parse without network.
    final direct = _parseGoogleMapsUrlDetailed(
      url,
      fallbackName: sharedNameHint,
    );
    if (direct != null && direct.hasExactPin) {
      return direct.suggestion;
    }

    // 3. Follow up to 8 redirect hops using a link-preview UA so Google both
    // resolves shortlinks and returns real SSR og:title metadata on HTTP 200.
    PoiSuggestion? bestUrlCandidate = direct?.suggestion;
    bool bestHasExactPin = direct?.hasExactPin ?? false;
    String? extractedUrlName = _extractNameFromMapsUrl(url);
    String? foundFtid = extractGoogleFeatureId(url);
    final attemptedPreviewFtids = <String>{};
    String htmlName = '';
    String htmlAddress = '';
    Uri currentUri;
    try {
      currentUri = Uri.parse(url);
    } catch (_) {
      return bestUrlCandidate;
    }

    try {
      for (int hop = 0; hop < 8; hop++) {
        final req = http.Request('GET', currentUri)
          ..followRedirects = false
          ..headers['User-Agent'] = _linkPreviewUserAgent
          ..headers['Accept-Language'] = 'vi-VN,vi;q=0.9,en;q=0.5';
        final streamed = await _client.send(req).timeout(_timeout);
        final status = streamed.statusCode;
        final loc = streamed.headers['location'];

        if (status >= 300 && status < 400 && loc != null && loc.isNotEmpty) {
          unawaited(streamed.stream.drain<void>());
          final nextUri = currentUri.resolve(loc);
          final nextStr = nextUri.toString();
          extractedUrlName ??= _extractNameFromMapsUrl(nextStr);
          foundFtid ??= extractGoogleFeatureId(nextStr);
          final candidate = _parseGoogleMapsUrlDetailed(
            nextStr,
            fallbackName: sharedNameHint ?? extractedUrlName,
          );
          if (candidate != null) {
            if (candidate.hasExactPin || bestUrlCandidate == null) {
              bestUrlCandidate = candidate.suggestion;
              bestHasExactPin = candidate.hasExactPin;
            }
          }
          currentUri = nextUri;
          continue;
        }

        // HTTP 200 (or terminal response): try exact-pin preview/place JSON
        // first when ftid/cid is known, otherwise (or if preview fails) fall
        // through to SSR HTML metadata parsing.
        final needsHtml = bestUrlCandidate == null ||
            !bestHasExactPin ||
            bestUrlCandidate.address.isEmpty ||
            bestUrlCandidate.name == _genericGmapsName;
        if (foundFtid != null && needsHtml) {
          attemptedPreviewFtids.add(foundFtid);
          final fromPreview = await _fetchGooglePreviewPlace(
            foundFtid,
            fallbackName: sharedNameHint ?? extractedUrlName,
          );
          if (fromPreview != null && fromPreview.hasCoordinates) {
            unawaited(streamed.stream.drain<void>());
            return fromPreview;
          }
        }

        if (needsHtml && status >= 200 && status < 300) {
          final html = await _readCappedBody(streamed);
          foundFtid ??= extractGoogleFeatureId(html);
          if (foundFtid != null && !attemptedPreviewFtids.contains(foundFtid)) {
            attemptedPreviewFtids.add(foundFtid);
            final fromPreview = await _fetchGooglePreviewPlace(
              foundFtid,
              fallbackName: sharedNameHint ?? extractedUrlName,
            );
            if (fromPreview != null && fromPreview.hasCoordinates) {
              return fromPreview;
            }
          }
          // Capture og:title / address even if HTML omits coordinates.
          final rawTitle = _extractMetaContent(html, 'property', 'og:title') ??
              _extractMetaContent(html, 'itemprop', 'name') ??
              '';
          if (!_isGenericGmapsTitle(rawTitle)) {
            final split = splitPlaceNameAndAddress(rawTitle);
            htmlName = split.name;
            htmlAddress = split.address;
          }

          final fromHtml = parseGoogleMapsHtml(
            html,
            fallbackUrl: currentUri.toString(),
            fallbackName: sharedNameHint ?? extractedUrlName,
          );
          if (fromHtml != null && fromHtml.hasCoordinates) {
            final finalName = !_isGenericGmapsTitle(fromHtml.name) &&
                    fromHtml.name != _genericGmapsName
                ? fromHtml.name
                : (bestUrlCandidate != null &&
                        bestUrlCandidate.name != _genericGmapsName
                    ? bestUrlCandidate.name
                    : fromHtml.name);
            final finalAddr = fromHtml.address.isNotEmpty
                ? fromHtml.address
                : (bestUrlCandidate?.address.isNotEmpty == true
                    ? bestUrlCandidate!.address
                    : sharedAddrHint);
            return fromHtml.copyWith(
              name: finalName,
              address: finalAddr,
              brandId: PlaceIconResolver.matchBrandId(finalName),
            );
          }
        } else {
          unawaited(streamed.stream.drain<void>());
        }
        break;
      }
    } catch (_) {
      // Keep any candidate already extracted from redirect URLs.
    }

    // If redirect ended with an ftid/cid before HTTP 200 completed, still try preview.
    if (foundFtid != null &&
        !attemptedPreviewFtids.contains(foundFtid) &&
        (!bestHasExactPin ||
            bestUrlCandidate == null ||
            bestUrlCandidate.address.isEmpty)) {
      attemptedPreviewFtids.add(foundFtid);
      final fromPreview = await _fetchGooglePreviewPlace(
        foundFtid,
        fallbackName: sharedNameHint ?? extractedUrlName,
      );
      if (fromPreview != null && fromPreview.hasCoordinates) {
        return fromPreview;
      }
    }

    if (bestUrlCandidate != null) {
      final bestAddr = bestUrlCandidate.address.isNotEmpty
          ? bestUrlCandidate.address
          : (htmlAddress.isNotEmpty ? htmlAddress : sharedAddrHint);
      final bestName = bestUrlCandidate.name != _genericGmapsName
          ? bestUrlCandidate.name
          : (htmlName.isNotEmpty ? htmlName : bestUrlCandidate.name);
      return bestUrlCandidate.copyWith(
        name: bestName,
        address: bestAddr,
        brandId: PlaceIconResolver.matchBrandId(bestName),
      );
    }

    // 4. Verified fallback ONLY when Steps 1-3 yielded no coordinates.
    // Never fall back to blind fuzzy ArcGIS search (prevents wrong-province matches).
    final fallbackName = htmlName.isNotEmpty
        ? htmlName
        : (sharedNameHint ?? extractedUrlName ?? '').trim();
    final fallbackAddr =
        htmlAddress.isNotEmpty ? htmlAddress : sharedAddrHint.trim();
    final placesQuery = fallbackAddr.isNotEmpty && fallbackName.isNotEmpty
        ? '$fallbackName, $fallbackAddr'
        : (fallbackAddr.isNotEmpty ? fallbackAddr : fallbackName);

    if (placesQuery.length >= 2) {
      final apiKey = _googlePlacesApiKeyProvider();
      if (apiKey != null && apiKey.isNotEmpty) {
        final gp = await searchGooglePlaces(
          query: placesQuery,
          apiKey: apiKey,
          biasLat: biasLat,
          biasLng: biasLng,
        );
        if (gp.isNotEmpty) {
          return gp.first.copyWith(source: 'gmaps');
        }
      }
    }

    if (fallbackAddr.isNotEmpty) {
      final geoHits = await _searchAndroidGeocoder(
        query: fallbackAddr,
        biasLat: biasLat,
        biasLng: biasLng,
      );
      final addrTokens = normalizeText(fallbackAddr)
          .split(RegExp(r'[,;\s]+'))
          .where((t) => t.length >= 3)
          .toList();
      for (final hit in geoHits) {
        final within50Km = (biasLat == null ||
                biasLng == null ||
                !hit.hasCoordinates)
            ? false
            : distanceMeters(biasLat, biasLng, hit.lat!, hit.lng!) <= 50000;
        final hitAddrNorm = normalizeText(hit.address);
        final tokenMatches = addrTokens.isNotEmpty &&
            addrTokens.any((t) => hitAddrNorm.contains(t));
        if (within50Km || tokenMatches) {
          return hit.copyWith(
            name: fallbackName.isNotEmpty ? fallbackName : hit.name,
            address: fallbackAddr,
            source: 'gmaps',
            brandId: PlaceIconResolver.matchBrandId(
              fallbackName.isNotEmpty ? fallbackName : hit.name,
            ),
          );
        }
      }
    }

    return null;
  }

  /// Parses Google Places API (New) `places:searchText` / `places:searchNearby`
  /// JSON response. Strictly requests Pro SKU fields only (`displayName`,
  /// `formattedAddress`, `location`) — 5,000 free requests/month.
  static List<PoiSuggestion> parseGooglePlacesJson(
    String body, {
    double? biasLat,
    double? biasLng,
  }) {
    final decoded = jsonDecode(body);
    final places = decoded is Map ? decoded['places'] : null;
    if (places is! List) return const [];
    final out = <PoiSuggestion>[];
    for (final p in places.whereType<Map>()) {
      final dn = p['displayName'];
      final name = (dn is Map ? dn['text'] : dn)?.toString().trim() ?? '';
      final loc = p['location'];
      if (name.isEmpty || loc is! Map) continue;
      final lat = (loc['latitude'] as num?)?.toDouble();
      final lng = (loc['longitude'] as num?)?.toDouble();
      if (!_isValidLatLng(lat, lng)) continue;
      final addr = (p['formattedAddress'] ?? '').toString().trim();
      final dist = (biasLat != null && biasLng != null)
          ? distanceMeters(biasLat, biasLng, lat!, lng!)
          : null;
      out.add(PoiSuggestion(
        name: name,
        address: addr,
        lat: lat,
        lng: lng,
        source: 'google_places',
        brandId: PlaceIconResolver.matchBrandId(name),
        distanceMeters: dist,
      ));
    }
    return out;
  }

  /// Keyless ArcGIS reverse-geocode fallback when Android native Geocoder is
  /// unavailable or offline-cached empty.
  Future<String?> reverseGeocodeFallback({
    required double lat,
    required double lng,
  }) async {
    final uri = Uri.https(
      'geocode.arcgis.com',
      '/arcgis/rest/services/World/GeocodeServer/reverseGeocode',
      <String, String>{
        'location': '$lng,$lat',
        'langCode': 'vi',
        'f': 'json',
      },
    );
    try {
      final res = await _client
          .get(uri, headers: const <String, String>{'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final addr = decoded is Map ? decoded['address'] : null;
      if (addr is! Map) return null;
      final formatted = formatVietnameseAddress(
        street: (addr['Address'] ?? '').toString(),
        ward: (addr['Neighborhood'] ?? addr['District'] ?? '').toString(),
        district: (addr['Subregion'] ?? '').toString(),
        province: (addr['City'] ?? addr['Region'] ?? '').toString(),
        rawLine: (addr['Match_addr'] ?? addr['LongLabel'] ?? '').toString(),
      );
      return formatted.isEmpty ? null : formatted;
    } catch (_) {
      return null;
    }
  }

  /// Optional BYOK Google Places API (New) Text Search (Pro SKU only).
  Future<List<PoiSuggestion>> searchGooglePlaces({
    required String query,
    required String apiKey,
    double? biasLat,
    double? biasLng,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty || query.trim().isEmpty) return const [];
    final uri = Uri.https('places.googleapis.com', '/v1/places:searchText');
    final payload = <String, dynamic>{
      'textQuery': query.trim(),
      'languageCode': 'vi',
      'regionCode': 'VN',
      'maxResultCount': 8,
      if (biasLat != null && biasLng != null)
        'locationBias': <String, dynamic>{
          'circle': <String, dynamic>{
            'center': <String, dynamic>{
              'latitude': biasLat,
              'longitude': biasLng,
            },
            'radius': 15000.0,
          },
        },
    };
    try {
      final res = await _client
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': trimmedKey,
              'X-Goog-FieldMask':
                  'places.displayName,places.formattedAddress,places.location',
            },
            body: jsonEncode(payload),
          )
          .timeout(_timeout);
      if (res.statusCode != 200) return const [];
      return parseGooglePlacesJson(
        utf8.decode(res.bodyBytes),
        biasLat: biasLat,
        biasLng: biasLng,
      );
    } catch (_) {
      return const [];
    }
  }

  /// Optional BYOK Google Places API (New) Nearby Search (Pro SKU only).
  Future<List<PoiSuggestion>> fetchGooglePlacesNearby({
    required double lat,
    required double lng,
    required String apiKey,
    double radiusMeters = 250.0,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) return const [];
    final uri = Uri.https('places.googleapis.com', '/v1/places:searchNearby');
    final payload = <String, dynamic>{
      'languageCode': 'vi',
      'maxResultCount': 12,
      'locationRestriction': <String, dynamic>{
        'circle': <String, dynamic>{
          'center': <String, dynamic>{
            'latitude': lat,
            'longitude': lng,
          },
          'radius': radiusMeters.clamp(50.0, 5000.0),
        },
      },
    };
    try {
      final res = await _client
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': trimmedKey,
              'X-Goog-FieldMask':
                  'places.displayName,places.formattedAddress,places.location',
            },
            body: jsonEncode(payload),
          )
          .timeout(_timeout);
      if (res.statusCode != 200) return const [];
      return parseGooglePlacesJson(
        utf8.decode(res.bodyBytes),
        biasLat: lat,
        biasLng: lng,
      );
    } catch (_) {
      return const [];
    }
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
      final rawName =
          (attrs['PlaceName'] ?? c['address'] ?? '').toString().trim();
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
      if (dist != null &&
          dist > 150000 &&
          !normalizeText(name).contains(normQ)) {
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

  /// Parallel multi-source search ranked by proximity + source priority + text match.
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

    if (allowRemote && looksLikeMapsLinkOrCoords(trimmed)) {
      final gmaps = await tryParseGoogleMapsUrl(
        trimmed,
        biasLat: biasLat,
        biasLng: biasLng,
      );
      if (token != _activeSearchToken) return const [];
      if (gmaps != null) {
        final d = (biasLat != null && biasLng != null && gmaps.hasCoordinates)
            ? distanceMeters(biasLat, biasLng, gmaps.lat!, gmaps.lng!)
            : null;
        return <PoiSuggestion>[gmaps.withDistance(d)];
      }
      return const [];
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

    final apiKey = _googlePlacesApiKeyProvider();
    final hasPlacesKey = apiKey != null && apiKey.isNotEmpty;

    final results = await Future.wait<List<PoiSuggestion>>(
        <Future<List<PoiSuggestion>>>[
      if (hasPlacesKey)
        searchGooglePlaces(
          query: trimmed,
          apiKey: apiKey,
          biasLat: biasLat,
          biasLng: biasLng,
        )
      else
        Future<List<PoiSuggestion>>.value(const []),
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

    return _deduplicateAndRank(
      query: trimmed,
      local: local,
      remote: <PoiSuggestion>[
        ...results[0],
        ...results[1],
        ...results[2],
        ...results[3],
      ],
      biasLat: biasLat,
      biasLng: biasLng,
    );
  }

  /// On-demand nearby Vietnamese shops/places (local + optional Google Places + ArcGIS + Overpass).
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

    final apiKey = _googlePlacesApiKeyProvider();
    final hasPlacesKey = apiKey != null && apiKey.isNotEmpty;

    final fetched = await Future.wait<List<PoiSuggestion>>(
        <Future<List<PoiSuggestion>>>[
      if (hasPlacesKey)
        fetchGooglePlacesNearby(
          lat: lat,
          lng: lng,
          apiKey: apiKey,
          radiusMeters: radiusMeters.toDouble(),
        )
      else
        Future<List<PoiSuggestion>>.value(const []),
      _fetchArcGisNearby(lat: lat, lng: lng),
      _queryOverpassNearby(lat: lat, lng: lng, radiusMeters: radiusMeters),
    ]);

    final combined = <PoiSuggestion>[
      ...fetched[0],
      ...fetched[1],
      ...fetched[2],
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
        final d =
            hasBias ? distanceMeters(biasLat, biasLng, h.lat, h.lng) : null;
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
      var hits = hasBias
          ? await run(useTightExtent: true)
          : await run(useTightExtent: false);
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

    int sourceRank(PoiSuggestion s) {
      switch (s.source) {
        case 'google_places':
          return 0;
        case 'gmaps':
          return 0;
        case 'geocoder':
          return 1;
        case 'arcgis':
          return 2;
        case 'overpass':
          return 3;
        default:
          return 4;
      }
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
      final srA = sourceRank(a);
      final srB = sourceRank(b);
      if (srA != srB) return srA.compareTo(srB);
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

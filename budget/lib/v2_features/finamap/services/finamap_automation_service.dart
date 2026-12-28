import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:flutter/foundation.dart';

/// Result of local-only Vietnamese venue cue detection from a voice transcript.
@immutable
class VoiceVenueCueResult {
  final FinaMapPlace? matchedPlace;
  final String? extractedQuery;
  final String? unmatchedNotice;

  const VoiceVenueCueResult({
    this.matchedPlace,
    this.extractedQuery,
    this.unmatchedNotice,
  });

  bool get hasMatch => matchedPlace != null;
  bool get hasUnmatchedCue => matchedPlace == null && unmatchedNotice != null;
}

/// Stage 3 automation helpers for FinaMap:
/// - Durable notification location hint capture (`np:<pendingId>`) executed
///   strictly BEFORE `ackPendingNotifications` so Android queue items are never
///   lost before their hint is stored.
/// - Pure local Vietnamese venue cue extraction for Voice transactions (never
///   touches `VoiceTransactionParser.parseLocal` and never sends saved places
///   to any AI provider).
class FinaMapAutomationService {
  FinaMapAutomationService._();

  static const String kUnmatchedVoiceLocationNotice =
      'Chưa ghi nhận được địa điểm - Hãy nhập nơi bạn giao dịch';

  static const double kNearestPlaceMatchMeters = 150.0;

  static const List<String> _onlineOnlyKeywords = <String>[
    'shopee',
    'lazada',
    'tiki',
    'tiktok shop',
    'tiktokshop',
    'grabfood',
    'shopeefood',
    'baemin',
    'be food',
    'befood',
    'netflix',
    'spotify',
    'google play',
    'app store',
    'apple.com',
    'icloud',
    'vnpay qr online',
    'nap the',
    'nạp thẻ',
    'nạp tiền điện thoại',
    'nap tien dien thoai',
    'chuyen khoan online',
    'youtube premium',
    'chatgpt',
    'openai',
    'sendo',
  ];

  static final List<RegExp> _venueCuePatterns = <RegExp>[
    RegExp(
      r'(?:^|\s)(?:ở|o|tại|tai|quán|quan|ghé|ghe|chỗ|cho)\s+([^\.,;!?]+)',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:^|\s)(?:đi|di)\s+((?:quán|tiệm|nhà hàng|cửa hàng|chợ|siêu thị|trung tâm|rạp|cà phê|cafe|coffee|highlands|phúc long|starbucks|kfc|lotte|winmart|circle k)\s*[^\.,;!?]*)',
      caseSensitive: false,
    ),
  ];

  static final RegExp _trailingClauseSplitter = RegExp(
    r'\s+(?:hết|het|mất|mat|giá|gia|là|la|bằng|bang|qua|với|voi|trả|tra|thanh toán|thanh toan|lúc|luc|hôm|hom|ngày|ngay|tiền|tien|tổng|tong|\d+\s*(?:k|nghìn|nghin|ngàn|ngan|tr|triệu|trieu|đ|đồng|dong|vnd))\b.*$',
    caseSensitive: false,
  );

  static bool isOnlineOnlyMerchant(String merchantOrTitle, String snippet) {
    final combined = MultiSourcePoiService.normalizeText(
      '$merchantOrTitle $snippet',
    );
    if (combined.isEmpty) return false;
    for (final kw in _onlineOnlyKeywords) {
      final normKw = MultiSourcePoiService.normalizeText(kw);
      if (normKw.isNotEmpty && combined.contains(normKw)) {
        return true;
      }
    }
    return false;
  }

  /// Captures a durable `np:<pendingId>` location hint for a physical-merchant
  /// expense notification. Must be called BEFORE `ackPendingNotifications`.
  static Future<bool> captureNotificationLocationHintBeforeAck({
    required FinanceDatabase db,
    required String pendingId,
    required String direction,
    required String merchantOrTitle,
    required String snippet,
    String? queueId,
    Future<FinaMapRawFix?> Function()? fetchCurrentFix,
    bool? captureAllowedOverride,
    bool? suggestFromNotiOverride,
  }) async {
    if (pendingId.trim().isEmpty) return false;
    if (direction.toLowerCase() != 'expense') return false;
    if (isOnlineOnlyMerchant(merchantOrTitle, snippet)) return false;

    final captureAllowed =
        captureAllowedOverride ?? FinaMapRuntime.instance.isLocationCaptureAllowed;
    if (!captureAllowed) return false;

    bool suggestEnabled;
    if (suggestFromNotiOverride != null) {
      suggestEnabled = suggestFromNotiOverride;
    } else {
      try {
        suggestEnabled =
            sharedPreferences.getBool(kFinaMapPrefSuggestFromNoti) ?? true;
      } catch (_) {
        suggestEnabled = true;
      }
    }
    if (!suggestEnabled) return false;

    final fix = fetchCurrentFix != null
        ? await fetchCurrentFix()
        : await FinaMapNativeBridge.getCurrentLocation(timeoutMs: 3500);
    if (fix == null || !fix.lat.isFinite || !fix.lng.isFinite) {
      return false;
    }

    final repo = FinaMapStorageRepository(db);
    final places = await repo.listPlaces();
    FinaMapPlace? nearest;
    double bestDist = double.infinity;
    for (final place in places) {
      if (!place.hasCoordinates) continue;
      final d = _haversineMeters(
        fix.lat,
        fix.lng,
        place.lat!,
        place.lng!,
      );
      if (d <= kNearestPlaceMatchMeters && d < bestDist) {
        bestDist = d;
        nearest = place;
      }
    }

    final hint = FinaMapPendingSuggestion(
      suggestionId: 'noti_$pendingId',
      queueId: queueId,
      pendingId: pendingId,
      suggestedPlaceId: nearest?.placeId,
      suggestedName: nearest?.name ?? merchantOrTitle.trim(),
      lat: nearest?.lat ?? fix.lat,
      lng: nearest?.lng ?? fix.lng,
      source: 'notification',
      createdAt: DateTime.now().toUtc(),
    );
    await repo.savePendingHint(hint);
    return true;
  }

  /// Purely local Vietnamese venue cue extractor. Never mutates or calls AI.
  static VoiceVenueCueResult extractVenueHintFromText(
    String rawText,
    List<FinaMapPlace> savedPlaces,
  ) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const VoiceVenueCueResult();

    // 1. Direct normalized substring match against saved places (>= 3 chars).
    final normFull = MultiSourcePoiService.normalizeText(trimmed);
    FinaMapPlace? directBest;
    int directBestLen = 0;
    for (final place in savedPlaces) {
      final normPlace = MultiSourcePoiService.normalizeText(place.name);
      if (normPlace.length < 3) continue;
      if (normFull.contains(normPlace) && normPlace.length > directBestLen) {
        directBest = place;
        directBestLen = normPlace.length;
      }
    }
    if (directBest != null) {
      return VoiceVenueCueResult(
        matchedPlace: directBest,
        extractedQuery: directBest.name,
      );
    }

    // 2. Check explicit Vietnamese venue cue keywords.
    String? candidate;
    for (final pattern in _venueCuePatterns) {
      final match = pattern.firstMatch(trimmed);
      if (match != null) {
        final rawGroup = (match.group(1) ?? '').trim();
        final cleaned =
            rawGroup.replaceFirst(_trailingClauseSplitter, '').trim();
        if (cleaned.length >= 2) {
          candidate = cleaned;
          break;
        }
      }
    }

    if (candidate == null || candidate.isEmpty) {
      return const VoiceVenueCueResult();
    }

    final normCandidate = MultiSourcePoiService.normalizeText(candidate);
    if (normCandidate.isEmpty || _isNonVenuePhrase(normCandidate)) {
      return const VoiceVenueCueResult();
    }

    // 3. Fuzzy match extracted phrase against saved places.
    for (final place in savedPlaces) {
      final normPlace = MultiSourcePoiService.normalizeText(place.name);
      if (normPlace.isEmpty) continue;
      if (normPlace.contains(normCandidate) ||
          normCandidate.contains(normPlace)) {
        return VoiceVenueCueResult(
          matchedPlace: place,
          extractedQuery: candidate,
        );
      }
    }

    return VoiceVenueCueResult(
      extractedQuery: candidate,
      unmatchedNotice: kUnmatchedVoiceLocationNotice,
    );
  }

  static bool _isNonVenuePhrase(String normalized) {
    const ignored = <String>{
      'nha',
      'ngoai',
      'day',
      'kia',
      'do',
      'tren mang',
      'online',
      'app',
      'web',
      'ngay',
      'hom qua',
      'hom nay',
      'sang',
      'trua',
      'toi',
      'chieu',
      'cho ban',
      'vo',
      'chong',
      'me',
      'ba',
      'con',
    };
    return ignored.contains(normalized);
  }

  static double _haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double earthRadiusM = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadiusM * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}

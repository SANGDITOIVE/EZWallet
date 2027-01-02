import 'package:flutter/foundation.dart';

/// Explicit 5-state lifecycle machine for FinaMap (per plan Section 4.1).
enum FinaMapLifecycleState {
  notInstalled,
  enabledReady,
  missingFiles,
  disabled,
  invalidOrIncompatible,
}

@immutable
class FinaMapPlace {
  final String placeId;
  final String name;
  final String address;
  final double? lat;
  final double? lng;
  final String? brandId;
  final String categoryTag;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// True once at least one transaction has ever been linked to this place.
  /// Used to distinguish a freshly created empty place from a place whose
  /// final linked transaction was deleted (which triggers auto-removal).
  final bool hadLinkedTransactions;
  final bool nudgeMuted;
  final int visitCount;
  final DateTime? lastVisitedAt;
  final int schemaV;
  final bool deleted;

  const FinaMapPlace({
    required this.placeId,
    required this.name,
    this.address = '',
    this.lat,
    this.lng,
    this.brandId,
    this.categoryTag = 'other',
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.hadLinkedTransactions = false,
    this.nudgeMuted = false,
    this.visitCount = 0,
    this.lastVisitedAt,
    this.schemaV = 1,
    this.deleted = false,
  });

  bool get hasCoordinates =>
      lat != null && lng != null && lat!.isFinite && lng!.isFinite;

  FinaMapPlace copyWith({
    String? name,
    String? address,
    double? lat,
    double? lng,
    bool clearCoordinates = false,
    String? brandId,
    bool clearBrandId = false,
    String? categoryTag,
    String? note,
    DateTime? updatedAt,
    bool? hadLinkedTransactions,
    bool? nudgeMuted,
    int? visitCount,
    DateTime? lastVisitedAt,
    bool? deleted,
  }) {
    return FinaMapPlace(
      placeId: placeId,
      name: name ?? this.name,
      address: address ?? this.address,
      lat: clearCoordinates ? null : (lat ?? this.lat),
      lng: clearCoordinates ? null : (lng ?? this.lng),
      brandId: clearBrandId ? null : (brandId ?? this.brandId),
      categoryTag: categoryTag ?? this.categoryTag,
      note: note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hadLinkedTransactions:
          hadLinkedTransactions ?? this.hadLinkedTransactions,
      nudgeMuted: nudgeMuted ?? this.nudgeMuted,
      visitCount: visitCount ?? this.visitCount,
      lastVisitedAt: lastVisitedAt ?? this.lastVisitedAt,
      schemaV: schemaV,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'place_id': placeId,
        'name': name,
        'address': address,
        'lat': lat,
        'lng': lng,
        'brand_id': brandId,
        'category_tag': categoryTag,
        'note': note,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'had_linked_tx': hadLinkedTransactions,
        'nudge_muted': nudgeMuted,
        'visit_count': visitCount,
        if (lastVisitedAt != null)
          'last_visited_at': lastVisitedAt!.toUtc().toIso8601String(),
        'schema_v': schemaV,
        'deleted': deleted,
      };

  factory FinaMapPlace.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return FinaMapPlace(
      placeId: (json['place_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      brandId: json['brand_id']?.toString(),
      categoryTag: (json['category_tag'] ?? 'other').toString(),
      note: (json['note'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString())
              ?.toUtc() ??
          now,
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString())
              ?.toUtc() ??
          now,
      hadLinkedTransactions: json['had_linked_tx'] == true,
      nudgeMuted: json['nudge_muted'] == true,
      visitCount: (json['visit_count'] as num?)?.toInt() ?? 0,
      lastVisitedAt: json['last_visited_at'] != null
          ? DateTime.tryParse(json['last_visited_at'].toString())?.toUtc()
          : null,
      schemaV: (json['schema_v'] as num?)?.toInt() ?? 1,
      deleted: json['deleted'] == true,
    );
  }
}

/// Strictly 1 transaction -> at most 1 place (`lk:<transactionPk>`).
@immutable
class FinaMapTxLink {
  final String transactionPk;
  final String placeId;
  final DateTime linkedAt;
  final DateTime updatedAt;
  final String source;
  final bool deleted;

  const FinaMapTxLink({
    required this.transactionPk,
    required this.placeId,
    required this.linkedAt,
    required this.updatedAt,
    this.source = 'manual',
    this.deleted = false,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'transaction_pk': transactionPk,
        'place_id': placeId,
        'linked_at': linkedAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'source': source,
        'deleted': deleted,
      };

  factory FinaMapTxLink.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return FinaMapTxLink(
      transactionPk: (json['transaction_pk'] ?? '').toString(),
      placeId: (json['place_id'] ?? '').toString(),
      linkedAt:
          DateTime.tryParse((json['linked_at'] ?? '').toString())?.toUtc() ??
              now,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString())?.toUtc() ??
              now,
      source: (json['source'] ?? 'manual').toString(),
      deleted: json['deleted'] == true,
    );
  }
}

@immutable
class FinaMapManualRegion {
  final String regionCode;
  final String regionType; // 'vn_province' | 'country'
  final String source; // 'manual' | 'gps'
  final DateTime markedAt;
  final DateTime updatedAt;
  final bool deleted;

  const FinaMapManualRegion({
    required this.regionCode,
    required this.regionType,
    this.source = 'manual',
    required this.markedAt,
    required this.updatedAt,
    this.deleted = false,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'region_code': regionCode,
        'region_type': regionType,
        'source': source,
        'marked_at': markedAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  factory FinaMapManualRegion.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return FinaMapManualRegion(
      regionCode: (json['region_code'] ?? '').toString(),
      regionType: (json['region_type'] ?? 'vn_province').toString(),
      source: (json['source'] ?? 'manual').toString(),
      markedAt:
          DateTime.tryParse((json['marked_at'] ?? '').toString())?.toUtc() ??
              now,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString())?.toUtc() ??
              now,
      deleted: json['deleted'] == true,
    );
  }
}

@immutable
class FinaMapClearEpoch {
  final int epoch;
  final DateTime updatedAt;

  const FinaMapClearEpoch({
    required this.epoch,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'epoch': epoch,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory FinaMapClearEpoch.fromJson(Map<String, dynamic> json) {
    return FinaMapClearEpoch(
      epoch: (json['epoch'] as num?)?.toInt() ?? 0,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString())?.toUtc() ??
              DateTime.now().toUtc(),
    );
  }
}

@immutable
class FinaMapPixelCell {
  final int x;
  final int y;
  final int firstVisitedDay;

  const FinaMapPixelCell({
    required this.x,
    required this.y,
    required this.firstVisitedDay,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FinaMapPixelCell &&
          other.x == x &&
          other.y == y &&
          other.firstVisitedDay == firstVisitedDay;

  @override
  int get hashCode => Object.hash(x, y, firstVisitedDay);
}

@immutable
class FinaMapPixelBucket {
  final String deviceId;
  final int epoch;
  final int year;
  final int part;
  final bool frozen;
  final int zoomBase;
  final String cellsEncoded;
  final int cellCount;
  final DateTime updatedAt;

  const FinaMapPixelBucket({
    required this.deviceId,
    required this.epoch,
    required this.year,
    required this.part,
    required this.frozen,
    required this.zoomBase,
    required this.cellsEncoded,
    required this.cellCount,
    required this.updatedAt,
  });

  String get storageKey => 'px:$deviceId:e$epoch:y$year:$part';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'device_id': deviceId,
        'epoch': epoch,
        'year': year,
        'part': part,
        'frozen': frozen,
        'zoom_base': zoomBase,
        'cells_encoded': cellsEncoded,
        'cell_count': cellCount,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory FinaMapPixelBucket.fromJson(Map<String, dynamic> json) {
    return FinaMapPixelBucket(
      deviceId: (json['device_id'] ?? '').toString(),
      epoch: (json['epoch'] as num?)?.toInt() ?? 0,
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      part: (json['part'] as num?)?.toInt() ?? 0,
      frozen: json['frozen'] == true,
      zoomBase: (json['zoom_base'] as num?)?.toInt() ?? 20,
      cellsEncoded: (json['cells_encoded'] ?? '').toString(),
      cellCount: (json['cell_count'] as num?)?.toInt() ?? 0,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString())?.toUtc() ??
              DateTime.now().toUtc(),
    );
  }
}

@immutable
class FinaMapPendingSuggestion {
  final String suggestionId;
  final String? queueId;
  final String? pendingId;
  final String? transactionPk;
  final String? suggestedPlaceId;
  final String suggestedName;
  final double? lat;
  final double? lng;
  final String source; // 'notification' | 'voice' | 'unmapped'
  final DateTime createdAt;
  final bool dismissed;

  const FinaMapPendingSuggestion({
    required this.suggestionId,
    this.queueId,
    this.pendingId,
    this.transactionPk,
    this.suggestedPlaceId,
    required this.suggestedName,
    this.lat,
    this.lng,
    this.source = 'notification',
    required this.createdAt,
    this.dismissed = false,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'suggestion_id': suggestionId,
        'queue_id': queueId,
        'pending_id': pendingId,
        'transaction_pk': transactionPk,
        'suggested_place_id': suggestedPlaceId,
        'suggested_name': suggestedName,
        'lat': lat,
        'lng': lng,
        'source': source,
        'created_at': createdAt.toUtc().toIso8601String(),
        'dismissed': dismissed,
      };

  factory FinaMapPendingSuggestion.fromJson(Map<String, dynamic> json) {
    return FinaMapPendingSuggestion(
      suggestionId: (json['suggestion_id'] ?? '').toString(),
      queueId: json['queue_id']?.toString(),
      pendingId: json['pending_id']?.toString(),
      transactionPk: json['transaction_pk']?.toString(),
      suggestedPlaceId: json['suggested_place_id']?.toString(),
      suggestedName: (json['suggested_name'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      source: (json['source'] ?? 'notification').toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString())?.toUtc() ??
              DateTime.now().toUtc(),
      dismissed: json['dismissed'] == true,
    );
  }
}

@immutable
class PlaceSpendingSummary {
  final double grossExpensePrimary;
  final int transactionCount;
  final bool includesRefundDeduction;

  const PlaceSpendingSummary({
    required this.grossExpensePrimary,
    required this.transactionCount,
    this.includesRefundDeduction = false,
  });
}

@immutable
class FinaMapRegionInfo {
  final String code;
  final String nameVi;
  final String nameEn;
  final String group; // region or continent
  final double lat;
  final double lng;
  final String type; // 'vn_province' | 'country'

  const FinaMapRegionInfo({
    required this.code,
    required this.nameVi,
    required this.nameEn,
    required this.group,
    required this.lat,
    required this.lng,
    required this.type,
  });
}

/// Bump-style detected dwell/stay awaiting user confirmation (`st:<stayId>`).
@immutable
class FinaMapPendingStay {
  final String stayId;
  final double lat;
  final double lng;
  final DateTime arrivedAt;
  final DateTime departedAt;
  final int durationMinutes;
  final List<String> suggestedPois;
  final String status; // 'pending' | 'saved' | 'skipped'

  const FinaMapPendingStay({
    required this.stayId,
    required this.lat,
    required this.lng,
    required this.arrivedAt,
    required this.departedAt,
    required this.durationMinutes,
    this.suggestedPois = const [],
    this.status = 'pending',
  });

  bool get isPending => status == 'pending';

  FinaMapPendingStay copyWith({
    double? lat,
    double? lng,
    DateTime? departedAt,
    int? durationMinutes,
    List<String>? suggestedPois,
    String? status,
  }) {
    return FinaMapPendingStay(
      stayId: stayId,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      arrivedAt: arrivedAt,
      departedAt: departedAt ?? this.departedAt,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      suggestedPois: suggestedPois ?? this.suggestedPois,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'stay_id': stayId,
        'lat': lat,
        'lng': lng,
        'arrived_at': arrivedAt.toUtc().toIso8601String(),
        'departed_at': departedAt.toUtc().toIso8601String(),
        'duration_minutes': durationMinutes,
        'suggested_pois': suggestedPois,
        'status': status,
      };

  factory FinaMapPendingStay.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final rawPois = json['suggested_pois'];
    return FinaMapPendingStay(
      stayId: (json['stay_id'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      arrivedAt:
          DateTime.tryParse((json['arrived_at'] ?? '').toString())?.toUtc() ??
              now,
      departedAt:
          DateTime.tryParse((json['departed_at'] ?? '').toString())?.toUtc() ??
              now,
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 0,
      suggestedPois: rawPois is List
          ? rawPois.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
          : const [],
      status: (json['status'] ?? 'pending').toString(),
    );
  }
}

/// Lightweight chronological track point stored in chunked `tr:` buckets for
/// smooth Bump-style Cinematic Replay.
@immutable
class FinaMapTrackPoint {
  final DateTime timestamp;
  final double lat;
  final double lng;
  final double accuracy;

  const FinaMapTrackPoint({
    required this.timestamp,
    required this.lat,
    required this.lng,
    this.accuracy = 20.0,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        't': timestamp.toUtc().millisecondsSinceEpoch,
        'la': double.parse(lat.toStringAsFixed(6)),
        'ln': double.parse(lng.toStringAsFixed(6)),
        'a': double.parse(accuracy.toStringAsFixed(1)),
      };

  factory FinaMapTrackPoint.fromJson(Map<String, dynamic> json) {
    final tMs = (json['t'] as num?)?.toInt() ??
        DateTime.now().toUtc().millisecondsSinceEpoch;
    return FinaMapTrackPoint(
      timestamp: DateTime.fromMillisecondsSinceEpoch(tMs, isUtc: true),
      lat: (json['la'] as num?)?.toDouble() ?? 0.0,
      lng: (json['ln'] as num?)?.toDouble() ?? 0.0,
      accuracy: (json['a'] as num?)?.toDouble() ?? 20.0,
    );
  }
}

@immutable
class FinaMapTrackBucket {
  final String deviceId;
  final int epoch;
  final int year;
  final int part;
  final bool frozen;
  final List<FinaMapTrackPoint> points;
  final DateTime updatedAt;

  const FinaMapTrackBucket({
    required this.deviceId,
    required this.epoch,
    required this.year,
    required this.part,
    required this.frozen,
    required this.points,
    required this.updatedAt,
  });

  String get storageKey => 'tr:$deviceId:e$epoch:y$year:$part';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'device_id': deviceId,
        'epoch': epoch,
        'year': year,
        'part': part,
        'frozen': frozen,
        'points': points.map((p) => p.toJson()).toList(growable: false),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory FinaMapTrackBucket.fromJson(Map<String, dynamic> json) {
    final rawPts = json['points'];
    return FinaMapTrackBucket(
      deviceId: (json['device_id'] ?? '').toString(),
      epoch: (json['epoch'] as num?)?.toInt() ?? 0,
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      part: (json['part'] as num?)?.toInt() ?? 0,
      frozen: json['frozen'] == true,
      points: rawPts is List
          ? rawPts
              .whereType<Map>()
              .map((m) => FinaMapTrackPoint.fromJson(Map<String, dynamic>.from(m)))
              .toList(growable: false)
          : const [],
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString())?.toUtc() ??
              DateTime.now().toUtc(),
    );
  }
}

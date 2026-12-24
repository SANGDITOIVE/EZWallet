import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;

import 'hlc_clock.dart';

class DeltaOp {
  final String opId;
  final String deviceId;
  final String entityType; // transaction | wallet | category | pending_transaction | merchant_rule | ignore_rule
  final String entityId;
  final String opType; // upsert | delete
  final Map<String, dynamic> payload;
  final String hlcTimestamp;

  const DeltaOp({
    required this.opId,
    required this.deviceId,
    required this.entityType,
    required this.entityId,
    required this.opType,
    required this.payload,
    required this.hlcTimestamp,
  });

  String get compositeKey => '$entityType:$entityId';

  String get driveFileName => '${deviceId}_${hlcTimestamp}_$opId.json';

  Map<String, dynamic> toJson() => {
        'op_id': opId,
        'device_id': deviceId,
        'entity_type': entityType,
        'entity_id': entityId,
        'op_type': opType,
        'payload': payload,
        'hlc_timestamp': hlcTimestamp,
      };

  factory DeltaOp.fromJson(Map<String, dynamic> json) {
    return DeltaOp(
      opId: json['op_id'].toString(),
      deviceId: json['device_id'].toString(),
      entityType: json['entity_type'].toString(),
      entityId: json['entity_id'].toString(),
      opType: json['op_type'].toString(),
      payload: Map<String, dynamic>.from(json['payload'] as Map? ?? const {}),
      hlcTimestamp: json['hlc_timestamp'].toString(),
    );
  }
}

class SyncEntityRecord {
  final String entityType;
  final String entityId;
  final String hlcTimestamp;
  final String opId;
  final bool deleted;
  final Map<String, dynamic> data;

  const SyncEntityRecord({
    required this.entityType,
    required this.entityId,
    required this.hlcTimestamp,
    required this.opId,
    required this.deleted,
    required this.data,
  });

  String get compositeKey => '$entityType:$entityId';

  /// Deterministic LWW comparison: (hlcTimestamp, opId).
  bool winsOver(SyncEntityRecord existing) {
    final hlcNew = HlcTimestamp.parse(hlcTimestamp);
    final hlcOld = HlcTimestamp.parse(existing.hlcTimestamp);
    final cmp = hlcNew.compareTo(hlcOld);
    if (cmp != 0) return cmp > 0;
    return opId.compareTo(existing.opId) > 0;
  }

  Map<String, dynamic> toJson() => {
        'entity_type': entityType,
        'entity_id': entityId,
        'hlc_timestamp': hlcTimestamp,
        'op_id': opId,
        'deleted': deleted,
        'data': data,
      };

  factory SyncEntityRecord.fromJson(Map<String, dynamic> json) {
    return SyncEntityRecord(
      entityType: json['entity_type'].toString(),
      entityId: json['entity_id'].toString(),
      hlcTimestamp: json['hlc_timestamp'].toString(),
      opId: json['op_id'].toString(),
      deleted: json['deleted'] == true,
      data: Map<String, dynamic>.from(json['data'] as Map? ?? const {}),
    );
  }

  factory SyncEntityRecord.fromDeltaOp(DeltaOp op) {
    return SyncEntityRecord(
      entityType: op.entityType,
      entityId: op.entityId,
      hlcTimestamp: op.hlcTimestamp,
      opId: op.opId,
      deleted: op.opType == 'delete',
      data: op.payload,
    );
  }
}

class LedgerSnapshot {
  final int version;
  final DateTime compactedAt;
  final String lastHlc;
  final Map<String, SyncEntityRecord> entities;

  const LedgerSnapshot({
    required this.version,
    required this.compactedAt,
    required this.lastHlc,
    required this.entities,
  });

  factory LedgerSnapshot.empty({DateTime? now}) {
    return LedgerSnapshot(
      version: 1,
      compactedAt: (now ?? DateTime.now().toUtc()),
      lastHlc: '',
      entities: const {},
    );
  }

  LedgerSnapshot applyOps(Iterable<DeltaOp> ops, {DateTime? compactedAt}) {
    final merged = Map<String, SyncEntityRecord>.from(entities);
    var maxHlc = lastHlc;
    for (final op in ops) {
      final candidate = SyncEntityRecord.fromDeltaOp(op);
      final existing = merged[candidate.compositeKey];
      if (existing == null || candidate.winsOver(existing)) {
        merged[candidate.compositeKey] = candidate;
      }
      if (maxHlc.isEmpty ||
          HlcTimestamp.parse(op.hlcTimestamp)
                  .compareTo(HlcTimestamp.parse(maxHlc)) >
              0) {
        maxHlc = op.hlcTimestamp;
      }
    }
    return LedgerSnapshot(
      version: version,
      compactedAt: compactedAt ?? this.compactedAt,
      lastHlc: maxHlc,
      entities: merged,
    );
  }

  List<SyncEntityRecord> activeByType(String entityType) {
    return entities.values
        .where((e) => e.entityType == entityType && !e.deleted)
        .toList();
  }

  String toJsonString() => jsonEncode({
        'version': version,
        'compacted_at': compactedAt.toUtc().toIso8601String(),
        'last_hlc': lastHlc,
        'entities': {
          for (final entry in entities.entries) entry.key: entry.value.toJson(),
        },
      });

  Future<String> toJsonStringAsync() => compute(_encodeLedgerSnapshot, this);

  static Future<LedgerSnapshot> fromJsonStringAsync(String raw) =>
      compute(_decodeLedgerSnapshot, raw);

  factory LedgerSnapshot.fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final rawEntities =
        decoded['entities'] as Map<String, dynamic>? ?? const {};
    final parsed = <String, SyncEntityRecord>{};
    for (final entry in rawEntities.entries) {
      parsed[entry.key] =
          SyncEntityRecord.fromJson(Map<String, dynamic>.from(entry.value as Map));
    }
    return LedgerSnapshot(
      version: (decoded['version'] as num?)?.toInt() ?? 1,
      compactedAt:
          DateTime.tryParse((decoded['compacted_at'] ?? '').toString())
                  ?.toUtc() ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      lastHlc: (decoded['last_hlc'] ?? '').toString(),
      entities: parsed,
    );
  }
}

String _encodeLedgerSnapshot(LedgerSnapshot snapshot) =>
    snapshot.toJsonString();

LedgerSnapshot _decodeLedgerSnapshot(String raw) =>
    LedgerSnapshot.fromJsonString(raw);

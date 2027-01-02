import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// Reserved core storage namespace synced automatically via `plugin_storage`
/// in Google Drive Delta Sync and full `.sqlite` Backup/Restore.
const String kCashFlowCoreStorageId = 'ezwallet-core-cashflow';

@immutable
class CashFlowCustomEvent {
  final String id;
  final String title;
  final int amountMinor; // positive VND integer
  final bool isIncome;
  final DateTime date;
  final String note;
  final String source; // 'manual' | 'ics'
  final String recurrence; // 'none' | 'monthly'
  final DateTime updatedAt;

  const CashFlowCustomEvent({
    required this.id,
    required this.title,
    required this.amountMinor,
    required this.isIncome,
    required this.date,
    this.note = '',
    this.source = 'manual',
    this.recurrence = 'none',
    required this.updatedAt,
  });

  double get signedAmount =>
      isIncome ? amountMinor.abs().toDouble() : -amountMinor.abs().toDouble();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'amountMinor': amountMinor.abs(),
        'isIncome': isIncome,
        'date': DateTime(date.year, date.month, date.day).toIso8601String(),
        'note': note,
        'source': source,
        'recurrence': recurrence,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory CashFlowCustomEvent.fromJson(Map<String, dynamic> json) {
    final parsedDate =
        DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now();
    return CashFlowCustomEvent(
      id: (json['id']?.toString() ?? '').trim(),
      title: (json['title']?.toString() ?? '').trim(),
      amountMinor: (json['amountMinor'] as num?)?.round().abs() ?? 0,
      isIncome: json['isIncome'] == true,
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      note: (json['note']?.toString() ?? '').trim(),
      source: json['source'] == 'ics' ? 'ics' : 'manual',
      recurrence: json['recurrence'] == 'monthly' ? 'monthly' : 'none',
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
    );
  }
}

/// Persists custom Cash Flow Calendar events in `plugin_storage` under
/// [kCashFlowCoreStorageId], inheriting automatic Drive Delta Sync + Backup.
class CashFlowEventRepository {
  static const _uuid = Uuid();
  static const String _prefix = 'ev:';

  final FinanceDatabase db;

  CashFlowEventRepository(this.db);

  Future<List<CashFlowCustomEvent>> listEvents() async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kCashFlowCoreStorageId,
      _prefix,
    );
    final events = <CashFlowCustomEvent>[];
    for (final row in rows) {
      try {
        final decoded = jsonDecode(row.valueJson);
        if (decoded is Map<String, dynamic>) {
          final ev = CashFlowCustomEvent.fromJson(decoded);
          if (ev.id.isNotEmpty && ev.title.isNotEmpty) {
            events.add(ev);
          }
        }
      } catch (_) {
        // Skip malformed legacy entries safely.
      }
    }
    events.sort((a, b) => a.date.compareTo(b.date));
    return events;
  }

  Future<CashFlowCustomEvent> saveEvent({
    String? id,
    required String title,
    required int amountMinor,
    required bool isIncome,
    required DateTime date,
    String note = '',
    String source = 'manual',
    String recurrence = 'none',
  }) async {
    final cleanId = (id != null && id.trim().isNotEmpty) ? id.trim() : _uuid.v4();
    final event = CashFlowCustomEvent(
      id: cleanId,
      title: title.trim(),
      amountMinor: amountMinor.abs(),
      isIncome: isIncome,
      date: DateTime(date.year, date.month, date.day),
      note: note.trim(),
      source: source == 'ics' ? 'ics' : 'manual',
      recurrence: recurrence == 'monthly' ? 'monthly' : 'none',
      updatedAt: DateTime.now().toUtc(),
    );
    await db.setPluginStorageValueAtomic(
      kCashFlowCoreStorageId,
      '$_prefix${event.id}',
      jsonEncode(event.toJson()),
    );
    return event;
  }

  Future<void> upsertRaw(CashFlowCustomEvent event) async {
    await db.setPluginStorageValueAtomic(
      kCashFlowCoreStorageId,
      '$_prefix${event.id}',
      jsonEncode(event.toJson()),
    );
  }

  Future<bool> deleteEvent(String id) async {
    final deleted = await db.removePluginStorageKey(
      kCashFlowCoreStorageId,
      '$_prefix${id.trim()}',
    );
    return deleted > 0;
  }
}

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Event item shared between EZWallet Cash Flow Calendar, Tax deadlines, and
/// device Calendar / `.ics` import-export.
@immutable
class CashFlowCalendarExportItem {
  final String uid;
  final String title;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final String description;

  const CashFlowCalendarExportItem({
    required this.uid,
    required this.title,
    required this.start,
    this.end,
    this.allDay = true,
    this.description = '',
  });
}

@immutable
class ParsedIcsEvent {
  final String uid;
  final String title;
  final DateTime date;
  final String description;

  const ParsedIcsEvent({
    required this.uid,
    required this.title,
    required this.date,
    this.description = '',
  });
}

/// Zero-permission bridge to the user's device Calendar app via Android
/// `Intent.ACTION_INSERT` plus pure-Dart RFC-5545 `.ics` export/import helpers.
class DeviceCalendarBridge {
  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/calendar');

  static Future<bool> openInsertEvent({
    required String title,
    required DateTime start,
    DateTime? end,
    bool allDay = true,
    String description = '',
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final resolvedEnd = end ??
          (allDay
              ? start.add(const Duration(days: 1))
              : start.add(const Duration(hours: 1)));
      final ok = await _channel.invokeMethod<bool>(
        'insertEvent',
        <String, dynamic>{
          'title': title.trim(),
          'description': description.trim(),
          'startEpochMs': start.millisecondsSinceEpoch,
          'endEpochMs': resolvedEnd.millisecondsSinceEpoch,
          'allDay': allDay,
        },
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openInsertEventFromMap(Map<String, dynamic> map) async {
    final title = (map['title']?.toString() ?? '').trim();
    if (title.isEmpty) return false;
    final description = (map['description']?.toString() ?? '').trim();
    final startMs = (map['startEpochMs'] as num?)?.toInt();
    final start = startMs != null
        ? DateTime.fromMillisecondsSinceEpoch(startMs)
        : (DateTime.tryParse(map['start']?.toString() ?? '') ?? DateTime.now());
    final endMs = (map['endEpochMs'] as num?)?.toInt();
    final end = endMs != null
        ? DateTime.fromMillisecondsSinceEpoch(endMs)
        : DateTime.tryParse(map['end']?.toString() ?? '');
    final allDay = map['allDay'] != false;
    return openInsertEvent(
      title: title,
      start: start,
      end: end,
      allDay: allDay,
      description: description,
    );
  }

  static String _escapeIcs(String raw) {
    return raw
        .replaceAll(r'\', r'\\')
        .replaceAll('\r\n', r'\n')
        .replaceAll('\n', r'\n')
        .replaceAll(';', r'\;')
        .replaceAll(',', r'\,');
  }

  static String _unescapeIcs(String raw) {
    return raw
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\N', '\n')
        .replaceAll(r'\;', ';')
        .replaceAll(r'\,', ',')
        .replaceAll(r'\\', r'\');
  }

  static String _formatDateBasic(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  static String _formatUtcStamp(DateTime dt) {
    final u = dt.toUtc();
    final y = u.year.toString().padLeft(4, '0');
    final m = u.month.toString().padLeft(2, '0');
    final d = u.day.toString().padLeft(2, '0');
    final h = u.hour.toString().padLeft(2, '0');
    final min = u.minute.toString().padLeft(2, '0');
    final s = u.second.toString().padLeft(2, '0');
    return '$y$m${d}T$h$min${s}Z';
  }

  /// Generates RFC-5545 compliant `VCALENDAR` content with CRLF line endings.
  static String buildIcsContent(
    List<CashFlowCalendarExportItem> items, {
    DateTime? now,
    String calendarName = 'EZWallet Cash Flow',
  }) {
    final stamp = _formatUtcStamp(now ?? DateTime.now().toUtc());
    final buf = StringBuffer();
    buf.write('BEGIN:VCALENDAR\r\n');
    buf.write('VERSION:2.0\r\n');
    buf.write('PRODID:-//EZWallet//Cash Flow Calendar//VI\r\n');
    buf.write('CALSCALE:GREGORIAN\r\n');
    buf.write('X-WR-CALNAME:${_escapeIcs(calendarName)}\r\n');

    for (final item in items) {
      buf.write('BEGIN:VEVENT\r\n');
      buf.write('UID:${_escapeIcs(item.uid)}@ezwallet.local\r\n');
      buf.write('DTSTAMP:$stamp\r\n');
      if (item.allDay) {
        final startDay = DateTime(item.start.year, item.start.month, item.start.day);
        final endDay = item.end != null
            ? DateTime(item.end!.year, item.end!.month, item.end!.day)
            : startDay.add(const Duration(days: 1));
        buf.write('DTSTART;VALUE=DATE:${_formatDateBasic(startDay)}\r\n');
        buf.write('DTEND;VALUE=DATE:${_formatDateBasic(endDay)}\r\n');
      } else {
        final end = item.end ?? item.start.add(const Duration(hours: 1));
        buf.write('DTSTART:${_formatUtcStamp(item.start)}\r\n');
        buf.write('DTEND:${_formatUtcStamp(end)}\r\n');
      }
      buf.write('SUMMARY:${_escapeIcs(item.title)}\r\n');
      if (item.description.trim().isNotEmpty) {
        buf.write('DESCRIPTION:${_escapeIcs(item.description.trim())}\r\n');
      }
      buf.write('END:VEVENT\r\n');
    }

    buf.write('END:VCALENDAR\r\n');
    return buf.toString();
  }

  /// Writes `.ics` file to temporary storage and opens the system share sheet.
  static Future<bool> exportIcsFile(
    List<CashFlowCalendarExportItem> items, {
    String fileName = 'ezwallet_cashflow.ics',
    String calendarName = 'EZWallet Cash Flow',
  }) async {
    if (items.isEmpty) return false;
    try {
      final dir = await getTemporaryDirectory();
      final safeName =
          fileName.endsWith('.ics') ? fileName : '$fileName.ics';
      final file = File('${dir.path}/$safeName');
      await file.writeAsString(
        buildIcsContent(items, calendarName: calendarName),
        flush: true,
      );
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/calendar')],
        text: calendarName,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Parses RFC-5545 `VEVENT` entries from an `.ics` string (supports line folding,
  /// `VALUE=DATE`, UTC `Z` timestamps, and local timestamps).
  static List<ParsedIcsEvent> parseIcsEvents(String rawIcs) {
    final unfolded = rawIcs
        .replaceAll('\r\n ', '')
        .replaceAll('\r\n\t', '')
        .replaceAll('\n ', '')
        .replaceAll('\n\t', '');
    final lines = unfolded.split(RegExp(r'\r?\n'));

    final events = <ParsedIcsEvent>[];
    bool inEvent = false;
    String uid = '';
    String summary = '';
    String description = '';
    DateTime? startDate;

    void flush() {
      if (summary.trim().isNotEmpty && startDate != null) {
        events.add(
          ParsedIcsEvent(
            uid: uid.trim().isNotEmpty
                ? uid.trim()
                : '${startDate!.millisecondsSinceEpoch}_${summary.hashCode}',
            title: _unescapeIcs(summary.trim()),
            date: DateTime(startDate!.year, startDate!.month, startDate!.day),
            description: _unescapeIcs(description.trim()),
          ),
        );
      }
      uid = '';
      summary = '';
      description = '';
      startDate = null;
    }

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line == 'BEGIN:VEVENT') {
        inEvent = true;
        uid = '';
        summary = '';
        description = '';
        startDate = null;
        continue;
      }
      if (line == 'END:VEVENT') {
        if (inEvent) flush();
        inEvent = false;
        continue;
      }
      if (!inEvent) continue;

      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final propKey = line.substring(0, colonIdx).toUpperCase();
      final value = line.substring(colonIdx + 1);
      final baseKey = propKey.split(';').first;

      if (baseKey == 'UID') {
        uid = value;
      } else if (baseKey == 'SUMMARY') {
        summary = value;
      } else if (baseKey == 'DESCRIPTION') {
        description = value;
      } else if (baseKey == 'DTSTART') {
        startDate = _parseIcsDate(value);
      }
    }

    events.sort((a, b) => a.date.compareTo(b.date));
    return events;
  }

  static DateTime? _parseIcsDate(String raw) {
    final clean = raw.trim();
    final dateOnly = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(clean);
    if (dateOnly != null) {
      final y = int.parse(dateOnly.group(1)!);
      final m = int.parse(dateOnly.group(2)!);
      final d = int.parse(dateOnly.group(3)!);
      return DateTime(y, m, d);
    }
    final dateTimeMatch = RegExp(
      r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z)?$',
    ).firstMatch(clean);
    if (dateTimeMatch != null) {
      final y = int.parse(dateTimeMatch.group(1)!);
      final m = int.parse(dateTimeMatch.group(2)!);
      final d = int.parse(dateTimeMatch.group(3)!);
      final h = int.parse(dateTimeMatch.group(4)!);
      final min = int.parse(dateTimeMatch.group(5)!);
      final s = int.parse(dateTimeMatch.group(6)!);
      final isUtc = dateTimeMatch.group(7) == 'Z';
      return isUtc
          ? DateTime.utc(y, m, d, h, min, s).toLocal()
          : DateTime(y, m, d, h, min, s);
    }
    return DateTime.tryParse(clean);
  }
}

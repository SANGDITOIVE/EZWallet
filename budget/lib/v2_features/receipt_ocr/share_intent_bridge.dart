import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../v2_data/parsers/local_category_matcher.dart';
import '../../v2_data/parsers/native_queue_bridge.dart';
import '../../v2_data/parsers/notification_sanitizer.dart';
import '../../v2_data/sync/hlc_clock.dart';
import 'receipt_ocr_factory.dart';
import 'receipt_ocr_provider.dart';
import 'vn_receipt_post_processor.dart';

class OcrIngestionResult {
  final PendingTransactionEntry entry;
  final ParsedReceiptResult parsed;

  const OcrIngestionResult({
    required this.entry,
    required this.parsed,
  });
}

/// Phase 5 offline 0-token Receipt OCR pipeline + Android Share Intent bridge.
/// Pushes `source = 'ocr'` into `pending_transactions` (never straight to main ledger).
class ReceiptOcrPipeline {
  static const MethodChannel shareChannel =
      MethodChannel('com.sangditoive.ezwallet/v2_share_intent');
  static const _uuid = Uuid();

  final FinanceDatabase db;
  final ReceiptOcrProvider provider;
  final HlcClock clock;
  final String deviceId;
  final VoidCallback? onLocalMutation;
  final DateTime Function() _now;

  ReceiptOcrPipeline({
    required this.db,
    required this.provider,
    HlcClock? clock,
    this.deviceId = 'local_device',
    this.onLocalMutation,
    DateTime Function()? now,
  })  : clock = clock ?? HlcClock(deviceId: deviceId),
        _now = now ?? (() => DateTime.now().toUtc());

  Future<List<OcrIngestionResult>> drainPendingSharedImages() async {
    if (kIsWeb) return const [];
    List<dynamic> paths = const [];
    try {
      paths = await shareChannel
              .invokeMethod<List<dynamic>>('consumePendingSharedImages') ??
          const [];
    } catch (_) {
      return const [];
    }
    if (paths.isEmpty) return const [];

    final results = <OcrIngestionResult>[];
    for (final rawPath in paths) {
      final path = rawPath?.toString().trim() ?? '';
      if (path.isEmpty) continue;
      final ingested = await processImageToPending(path);
      if (ingested != null) {
        results.add(ingested);
      }
    }
    return results;
  }

  Future<OcrIngestionResult?> processImageToPending(String imagePath) async {
    final ocrRaw = await provider.recognizeImage(imagePath);
    final nowUtc = _now().toUtc();
    final parsed = VnReceiptPostProcessor.parse(ocrRaw, now: nowUtc.toLocal());

    final rules = await db.select(db.merchantCategoryRules).get();
    final suggestion = LocalCategoryMatcher.suggest(
      merchantOrTitle: parsed.merchantOrTitle,
      snippet: parsed.sanitizedSnippet,
      learnedRules: rules,
    );

    final amountMinor = parsed.amountMinor ?? 0;
    final dedupeHash = amountMinor > 0
        ? NotificationSanitizer.computeDedupeHash(
            packageName: 'ocr_receipt',
            direction: 'expense',
            amountMinor: amountMinor,
            occurredAt: parsed.occurredAt,
            merchantOrTitle: parsed.merchantOrTitle,
          )
        : 'ocr_manual_${nowUtc.microsecondsSinceEpoch}_${_uuid.v4().substring(0, 8)}';

    final existing = await (db.select(db.pendingTransactions)
          ..where((t) => t.dedupeHash.equals(dedupeHash)))
        .getSingleOrNull();
    if (existing != null) {
      return OcrIngestionResult(entry: existing, parsed: parsed);
    }

    final id = _uuid.v4();
    final walletId = suggestion?.walletId ?? '0';
    final categoryId = suggestion?.categoryId ?? 'other';
    final occurredUtc = parsed.occurredAt.toUtc();

    final companion = PendingTransactionsCompanion.insert(
      id: id,
      source: 'ocr',
      rawAppPkg: const Value('ocr.local'),
      merchantOrTitle: parsed.merchantOrTitle,
      amountMinor: amountMinor,
      direction: 'expense',
      suggestedWalletId: Value(walletId),
      suggestedCategoryId: Value(categoryId),
      confidence: Value(parsed.confidence),
      dedupeHash: dedupeHash,
      status: const Value('pending'),
      occurredAt: occurredUtc,
      createdAt: nowUtc,
      sanitizedSnippet: parsed.sanitizedSnippet,
    );

    await db.into(db.pendingTransactions).insert(companion);

    await db.into(db.syncChangelog).insert(
          SyncChangelogCompanion.insert(
            opId: _uuid.v4(),
            deviceId: deviceId,
            entityType: 'pending_transaction',
            entityId: id,
            opType: 'upsert',
            payloadJson: jsonEncode({
              'id': id,
              'source': 'ocr',
              'raw_app_pkg': 'ocr.local',
              'merchant_or_title': parsed.merchantOrTitle,
              'amount_minor': amountMinor,
              'direction': 'expense',
              'paired_pending_id': null,
              'suggested_wallet_id': walletId,
              'suggested_category_id': categoryId,
              'confidence': parsed.confidence,
              'dedupe_hash': dedupeHash,
              'status': 'pending',
              'occurred_at': occurredUtc.toIso8601String(),
              'created_at': nowUtc.toIso8601String(),
              'sanitized_snippet': parsed.sanitizedSnippet,
            }),
            hlcTimestamp: clock.tick().serialize(),
          ),
        );

    if (amountMinor > 0) {
      await NativeQueueBridge(db).detectAndLinkTransferPairs();
    }

    onLocalMutation?.call();

    final inserted = await (db.select(db.pendingTransactions)
          ..where((t) => t.id.equals(id)))
        .getSingle();

    return OcrIngestionResult(entry: inserted, parsed: parsed);
  }
}

final receiptOcrProvider = Provider<ReceiptOcrProvider>((ref) {
  final provider = createPlatformReceiptOcrProvider();
  ref.onDispose(provider.dispose);
  return provider;
});

final v2LastOcrResultProvider = StateProvider<OcrIngestionResult?>((ref) => null);

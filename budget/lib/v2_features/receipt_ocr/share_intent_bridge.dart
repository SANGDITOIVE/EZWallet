import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../v2_core/ai/ai_receipt_scanner.dart';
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
  final ReceiptDocumentKind documentKind;
  final String direction;
  final bool usedAi;
  final String? providerLabel;

  const OcrIngestionResult({
    required this.entry,
    required this.parsed,
    this.documentKind = ReceiptDocumentKind.shoppingReceipt,
    this.direction = 'expense',
    this.usedAi = false,
    this.providerLabel,
  });
}

/// Hybrid OCR pipeline (80% AI Vision/Text + 20% offline ML Kit/Regex fallback)
/// supporting BOTH bank transfer bills and shopping receipts.
/// Pushes `source = 'ocr'` into `pending_transactions` (never straight to main ledger).
class ReceiptOcrPipeline {
  static const MethodChannel shareChannel =
      MethodChannel('com.sangditoive.ezwallet/v2_share_intent');
  static const _uuid = Uuid();

  final FinanceDatabase db;
  final ReceiptOcrProvider provider;
  final SharedPreferences? prefs;
  final AiReceiptScanner? aiScanner;
  final HlcClock clock;
  final String deviceId;
  final VoidCallback? onLocalMutation;
  final DateTime Function() _now;

  ReceiptOcrPipeline({
    required this.db,
    required this.provider,
    this.prefs,
    this.aiScanner,
    HlcClock? clock,
    this.deviceId = 'local_device',
    this.onLocalMutation,
    DateTime Function()? now,
  })  : clock = clock ?? HlcClock(deviceId: deviceId),
        _now = now ?? (() => DateTime.now().toUtc());

  AiReceiptScanner get _resolvedScanner {
    if (aiScanner != null) return aiScanner!;
    return AiReceiptScanner.fromPrefs(prefs);
  }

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

  Future<OcrIngestionResult?> processImageToPending(
    String imagePath, {
    ReceiptScanHint hint = ReceiptScanHint.auto,
    Uint8List? preloadedImageBytes,
    void Function(String statusLabel)? onStage,
  }) async {
    onStage?.call('Đang đọc văn bản trên hóa đơn...');
    final ocrRaw = provider.supportsOfflineOcr
        ? await provider.recognizeImage(imagePath)
        : ReceiptOcrRawResult(
            fullText: '',
            lines: const [],
            requiresManualEntry: false,
            imagePath: imagePath,
          );
    final nowUtc = _now().toUtc();

    final categories = await db.select(db.categories).get();
    final wallets = await db.select(db.wallets).get();

    final scanResult = await _resolvedScanner.scan(
      imagePath: imagePath,
      localOcrRaw: ocrRaw,
      hint: hint,
      categoryNames: categories.map((c) => c.name).toList(),
      walletNames: wallets.map((w) => w.name).toList(),
      preloadedImageBytes: preloadedImageBytes,
      onStage: onStage,
    );
    final parsed = scanResult.parsed;
    final direction = scanResult.direction == 'income' ? 'income' : 'expense';
    final docKind = scanResult.documentKind;

    final rules = await db.select(db.merchantCategoryRules).get();
    final suggestion = LocalCategoryMatcher.suggest(
      merchantOrTitle: parsed.merchantOrTitle,
      snippet: parsed.sanitizedSnippet,
      learnedRules: rules,
      userWallets: wallets.isNotEmpty ? wallets : null,
    );

    final matchedAiCategoryPk = _matchCategoryPkByName(
      scanResult.suggestedCategoryHint,
      categories,
      isIncome: direction == 'income',
    );

    final amountMinor = parsed.amountMinor ?? 0;
    final dedupeHash = amountMinor > 0
        ? NotificationSanitizer.computeDedupeHash(
            packageName: docKind == ReceiptDocumentKind.transferBill
                ? 'ocr_transfer'
                : 'ocr_receipt',
            direction: direction,
            amountMinor: amountMinor,
            occurredAt: parsed.occurredAt,
            merchantOrTitle: parsed.merchantOrTitle,
          )
        : 'ocr_manual_${nowUtc.microsecondsSinceEpoch}_${_uuid.v4().substring(0, 8)}';

    final existing = await (db.select(db.pendingTransactions)
          ..where((t) => t.dedupeHash.equals(dedupeHash)))
        .getSingleOrNull();
    if (existing != null) {
      return OcrIngestionResult(
        entry: existing,
        parsed: parsed,
        documentKind: docKind,
        direction: direction,
        usedAi: scanResult.usedAi,
        providerLabel: scanResult.providerLabel,
      );
    }

    final id = _uuid.v4();
    final walletId = suggestion?.walletId ??
        (wallets.isNotEmpty ? wallets.first.walletPk : '0');
    final categoryId = matchedAiCategoryPk ?? suggestion?.categoryId ?? 'other';
    final occurredUtc = parsed.occurredAt.toUtc();
    final rawAppPkg = docKind == ReceiptDocumentKind.transferBill
        ? 'ocr.transfer'
        : 'ocr.receipt';

    final companion = PendingTransactionsCompanion.insert(
      id: id,
      source: 'ocr',
      rawAppPkg: Value(rawAppPkg),
      merchantOrTitle: parsed.merchantOrTitle,
      amountMinor: amountMinor,
      direction: direction,
      suggestedWalletId: Value(walletId),
      suggestedCategoryId: Value(categoryId),
      confidence: Value(parsed.confidence),
      dedupeHash: dedupeHash,
      status: const Value('pending'),
      occurredAt: occurredUtc,
      createdAt: nowUtc,
      sanitizedSnippet: scanResult.displayNote,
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
              'raw_app_pkg': rawAppPkg,
              'merchant_or_title': parsed.merchantOrTitle,
              'amount_minor': amountMinor,
              'direction': direction,
              'paired_pending_id': null,
              'suggested_wallet_id': walletId,
              'suggested_category_id': categoryId,
              'confidence': parsed.confidence,
              'dedupe_hash': dedupeHash,
              'status': 'pending',
              'occurred_at': occurredUtc.toIso8601String(),
              'created_at': nowUtc.toIso8601String(),
              'sanitized_snippet': scanResult.displayNote,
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

    return OcrIngestionResult(
      entry: inserted,
      parsed: parsed,
      documentKind: docKind,
      direction: direction,
      usedAi: scanResult.usedAi,
      providerLabel: scanResult.providerLabel,
    );
  }

  static String? _matchCategoryPkByName(
    String? hint,
    List<TransactionCategory> categories, {
    required bool isIncome,
  }) {
    final target = (hint ?? '').trim().toLowerCase();
    if (target.isEmpty) return null;
    for (final c in categories) {
      if (c.name.trim().toLowerCase() == target) return c.categoryPk;
    }
    for (final c in categories) {
      if (c.income == isIncome &&
          (c.name.toLowerCase().contains(target) ||
              target.contains(c.name.toLowerCase()))) {
        return c.categoryPk;
      }
    }
    return null;
  }
}

final receiptOcrProvider = Provider<ReceiptOcrProvider>((ref) {
  final provider = createPlatformReceiptOcrProvider();
  ref.onDispose(provider.dispose);
  return provider;
});

final v2LastOcrResultProvider = StateProvider<OcrIngestionResult?>((ref) => null);

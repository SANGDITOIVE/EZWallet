import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../ai/multi_ai_client.dart';
import '../brands/brand_catalog.dart';
import 'voice_model_manager.dart';
import 'voice_transaction_parser.dart';

/// Persists offline voice drafts into `PendingTransactions` (`source = 'voice_pending_ai'`)
/// and runs deferred AI review when connectivity returns.
class VoiceOfflineSyncService {
  const VoiceOfflineSyncService._();

  static const String sourceVoice = 'voice';
  static const String sourceVoicePendingAi = 'voice_pending_ai';

  static const _uuid = Uuid();
  static bool _isSyncing = false;

  /// Fast connectivity check that avoids blocking when offline.
  static Future<bool> hasInternetConnection() async {
    try {
      final result = await InternetAddress.lookup('one.one.one.one')
          .timeout(const Duration(seconds: 2));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Stores an offline voice draft in Tab Duyệt (`pending_transactions`).
  static Future<PendingTransactionEntry> saveOfflineDraft({
    required FinanceDatabase db,
    required VoiceParsedTransaction parsed,
    String? rawTranscriptOverride,
  }) async {
    final now = DateTime.now();
    final raw = (rawTranscriptOverride ?? parsed.rawTranscript).trim();
    final snippetClean = parsed.note.trim().isNotEmpty
        ? parsed.note.trim()
        : (raw.isNotEmpty ? raw : parsed.cleanedTranscript);
    final snippetWithBrand =
        BrandTagCodec.encodeNoteWithBrand(snippetClean, parsed.brandId);

    final id = _uuid.v4();
    final hashInput = '$sourceVoicePendingAi|${now.millisecondsSinceEpoch}|$raw|${parsed.amountMinor}';
    final dedupeHash = sha256.convert(utf8.encode(hashInput)).toString();

    final entry = PendingTransactionEntry(
      id: id,
      source: sourceVoicePendingAi,
      rawAppPkg: raw.isEmpty ? null : 'voice_raw:$raw',
      merchantOrTitle: parsed.title,
      amountMinor: parsed.amountMinor,
      direction: parsed.kind.directionValue,
      pairedPendingId: null,
      suggestedWalletId: parsed.walletId,
      suggestedCategoryId: parsed.categoryId,
      confidence: 0.65,
      dedupeHash: dedupeHash,
      status: 'pending',
      occurredAt: now,
      createdAt: now,
      sanitizedSnippet: snippetWithBrand,
    );

    await db.into(db.pendingTransactions).insert(
          PendingTransactionsCompanion.insert(
            id: entry.id,
            source: entry.source,
            rawAppPkg: Value(entry.rawAppPkg),
            merchantOrTitle: entry.merchantOrTitle,
            amountMinor: entry.amountMinor,
            direction: entry.direction,
            pairedPendingId: Value(entry.pairedPendingId),
            suggestedWalletId: Value(entry.suggestedWalletId),
            suggestedCategoryId: Value(entry.suggestedCategoryId),
            confidence: Value(entry.confidence),
            dedupeHash: entry.dedupeHash,
            status: Value(entry.status),
            occurredAt: entry.occurredAt,
            createdAt: entry.createdAt,
            sanitizedSnippet: entry.sanitizedSnippet,
          ),
          mode: InsertMode.insertOrReplace,
        );

    return entry;
  }

  /// Syncs any pending offline voice rows (`source == 'voice_pending_ai'`).
  /// Returns the number of rows upgraded by AI.
  static Future<int> syncPendingIfOnline(
    FinanceDatabase db, {
    SharedPreferences? prefs,
    MultiAiClient? aiClient,
    bool skipConnectivityCheck = false,
  }) async {
    if (_isSyncing) return 0;
    _isSyncing = true;
    try {
      final pendingRows = await (db.select(db.pendingTransactions)
            ..where(
              (t) =>
                  t.status.equals('pending') &
                  t.source.equals(sourceVoicePendingAi),
            ))
          .get();

      if (pendingRows.isEmpty) return 0;

      final sp = prefs ?? await SharedPreferences.getInstance();
      final client = aiClient ??
          MultiAiClient.fromPrefs(sp, timeout: const Duration(seconds: 12));
      if (!client.isConfigured) return 0;

      if (!skipConnectivityCheck) {
        final online = await hasInternetConnection();
        if (!online) return 0;
      }

      final categories = await (db.select(db.categories)
            ..orderBy([(c) => OrderingTerm.asc(c.order)]))
          .get();
      final wallets = await (db.select(db.wallets)
            ..orderBy([(w) => OrderingTerm.asc(w.order)]))
          .get();
      final rules = await db.select(db.merchantCategoryRules).get();
      final autoApprove =
          await VoiceModelManager.instance.getOfflineAutoApprove(sp);

      int processed = 0;
      for (final row in pendingRows) {
        final rawText = (row.rawAppPkg != null &&
                row.rawAppPkg!.startsWith('voice_raw:'))
            ? row.rawAppPkg!.substring('voice_raw:'.length).trim()
            : BrandTagCodec.stripBrandTagFromNote(row.sanitizedSnippet);

        if (rawText.isEmpty) continue;

        final parsed = await VoiceTransactionParser.parseOnline(
          rawTranscript: rawText,
          categories: categories,
          wallets: wallets,
          learnedRules: rules,
          prefs: sp,
          aiClient: client,
          fallbackWalletPk: row.suggestedWalletId,
        );

        final snippetWithBrand = BrandTagCodec.encodeNoteWithBrand(
          parsed.note.trim().isNotEmpty
              ? parsed.note.trim()
              : BrandTagCodec.stripBrandTagFromNote(row.sanitizedSnippet),
          parsed.brandId ?? BrandTagCodec.extractBrandIdFromNote(row.sanitizedSnippet),
        );

        final effectiveWalletId = parsed.walletId ??
            row.suggestedWalletId ??
            (wallets.isNotEmpty ? wallets.first.walletPk : '0');
        final effectiveCatId = parsed.categoryId ??
            row.suggestedCategoryId ??
            (categories.isNotEmpty ? categories.first.categoryPk : '0');
        final effectiveAmount =
            parsed.amountMinor > 0 ? parsed.amountMinor : row.amountMinor;

        if (autoApprove &&
            effectiveAmount > 0 &&
            parsed.kind != VoiceTxKind.transfer) {
          final isIncome = parsed.kind == VoiceTxKind.income;
          final txPk = _uuid.v4();
          await db.into(db.transactions).insert(
                TransactionsCompanion.insert(
                  transactionPk: Value(txPk),
                  name: parsed.title,
                  amount: VndAmountMapper.toCashewSignedDouble(
                    effectiveAmount,
                    isIncome: isIncome,
                  ),
                  note: snippetWithBrand,
                  categoryFk: effectiveCatId,
                  walletFk: Value(effectiveWalletId),
                  dateCreated: Value(row.occurredAt),
                  dateTimeModified: Value(DateTime.now()),
                  income: Value(isIncome),
                  paid: const Value(true),
                ),
              );
          await (db.update(db.pendingTransactions)
                ..where((t) => t.id.equals(row.id)))
              .write(
            PendingTransactionsCompanion(
              source: const Value(sourceVoice),
              merchantOrTitle: Value(parsed.title),
              amountMinor: Value(effectiveAmount),
              direction: Value(parsed.kind.directionValue),
              suggestedWalletId: Value(effectiveWalletId),
              suggestedCategoryId: Value(effectiveCatId),
              confidence: Value(parsed.usedAi ? 0.92 : 0.7),
              sanitizedSnippet: Value(snippetWithBrand),
              status: const Value('approved'),
            ),
          );
          processed++;
        } else {
          // Default OFF: keep in Tab Duyệt for manual approval, upgraded with AI results
          await (db.update(db.pendingTransactions)
                ..where((t) => t.id.equals(row.id)))
              .write(
            PendingTransactionsCompanion(
              source: const Value(sourceVoice),
              merchantOrTitle: Value(parsed.title),
              amountMinor: Value(effectiveAmount),
              direction: Value(parsed.kind.directionValue),
              suggestedWalletId: Value(effectiveWalletId),
              suggestedCategoryId: Value(effectiveCatId),
              confidence: Value(parsed.usedAi ? 0.92 : 0.7),
              sanitizedSnippet: Value(snippetWithBrand),
            ),
          );
          processed++;
        }
      }

      return processed;
    } catch (_) {
      return 0;
    } finally {
      _isSyncing = false;
    }
  }
}

import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../v2_core/ai/ai_notification_reviewer.dart';
import '../../v2_features/finamap/services/finamap_automation_service.dart';
import '../sync/v2_changelog_recorder.dart';
import 'local_category_matcher.dart';
import 'local_rule_learner.dart';
import 'notification_sanitizer.dart';
import 'rules_ota_updater.dart';
import 'transfer_pair_detector.dart';
import 'vn_bank_regex_parser.dart';

class AndroidPermissionStatuses {
  final bool notificationListenerEnabled;
  final bool ignoringBatteryOptimizations;
  final bool postNotificationsEnabled;
  final int androidSdkInt;
  final String manufacturer;

  const AndroidPermissionStatuses({
    this.notificationListenerEnabled = false,
    this.ignoringBatteryOptimizations = false,
    this.postNotificationsEnabled = false,
    this.androidSdkInt = 0,
    this.manufacturer = '',
  });

  static const List<String> _oemAutoStartBrands = <String>[
    'xiaomi',
    'redmi',
    'poco',
    'oppo',
    'realme',
    'oneplus',
    'vivo',
    'iqoo',
    'huawei',
    'honor',
    'samsung',
    'asus',
  ];

  bool get hasOemAutoStart {
    final normalized = manufacturer.toLowerCase();
    if (normalized.isEmpty) return false;
    return _oemAutoStartBrands.any(normalized.contains);
  }

  int get grantedCoreCount =>
      (notificationListenerEnabled ? 1 : 0) +
      (ignoringBatteryOptimizations ? 1 : 0);

  bool get isCoreReady =>
      notificationListenerEnabled && ignoringBatteryOptimizations;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AndroidPermissionStatuses &&
          notificationListenerEnabled == other.notificationListenerEnabled &&
          ignoringBatteryOptimizations == other.ignoringBatteryOptimizations &&
          postNotificationsEnabled == other.postNotificationsEnabled &&
          androidSdkInt == other.androidSdkInt &&
          manufacturer == other.manufacturer;

  @override
  int get hashCode => Object.hash(
        notificationListenerEnabled,
        ignoringBatteryOptimizations,
        postNotificationsEnabled,
        androidSdkInt,
        manufacturer,
      );
}

class NativeQueuedItem {
  final String queueId;
  final String packageName;
  final String title;
  final String sanitizedBody;
  final DateTime postedAt;

  const NativeQueuedItem({
    required this.queueId,
    required this.packageName,
    required this.title,
    required this.sanitizedBody,
    required this.postedAt,
  });

  factory NativeQueuedItem.fromMap(Map<dynamic, dynamic> map) {
    final ms = (map['postedAtMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return NativeQueuedItem(
      queueId: (map['queueId'] ?? '').toString(),
      packageName: (map['packageName'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      sanitizedBody: (map['sanitizedBody'] ?? '').toString(),
      postedAt: DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }
}

/// Bridges Android `NativePendingQueueStore` -> 0-token Regex Parser -> Drift `PendingTransactions`.
/// Never inserts directly into the main `Transactions` table!
class NativeQueueBridge {
  static const MethodChannel channel =
      MethodChannel('com.sangditoive.ezwallet/v2_native_queue');
  static const _uuid = Uuid();
  static Future<void>? _activeDrain;

  final FinanceDatabase db;
  final SharedPreferences? prefs;
  final AiNotificationReviewer? aiReviewer;

  NativeQueueBridge(
    this.db, {
    this.prefs,
    this.aiReviewer,
  });

  AiNotificationReviewer? get _resolvedReviewer {
    if (aiReviewer != null) return aiReviewer;
    if (prefs != null) {
      final reviewer = AiNotificationReviewer.fromPrefs(prefs);
      return reviewer.isAvailable ? reviewer : null;
    }
    return null;
  }

  static Future<AndroidPermissionStatuses> fetchAndroidPermissionStatuses() async {
    if (kIsWeb) {
      return const AndroidPermissionStatuses(
        notificationListenerEnabled: false,
        ignoringBatteryOptimizations: true,
        postNotificationsEnabled: false,
        androidSdkInt: 0,
      );
    }
    try {
      final raw = await channel
          .invokeMapMethod<String, dynamic>('getAndroidPermissionStatuses');
      if (raw != null) {
        return AndroidPermissionStatuses(
          notificationListenerEnabled: raw['notificationListenerEnabled'] == true,
          ignoringBatteryOptimizations:
              raw['ignoringBatteryOptimizations'] == true,
          postNotificationsEnabled: raw['postNotificationsEnabled'] == true,
          androidSdkInt: (raw['androidSdkInt'] as num?)?.toInt() ?? 0,
          manufacturer: (raw['manufacturer'] ?? '').toString(),
        );
      }
    } catch (_) {
      // Fallback to legacy boolean channel if platform only exposes the single flag.
    }
    try {
      final legacy =
          await channel.invokeMethod<bool>('isNotificationListenerEnabled');
      return AndroidPermissionStatuses(
        notificationListenerEnabled: legacy ?? false,
      );
    } catch (_) {
      return const AndroidPermissionStatuses();
    }
  }

  static Future<void> openBatteryOptimizationSettingsStatic() async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod('openBatteryOptimizationSettings');
    } catch (_) {
      await openAppDetailsSettingsStatic();
    }
  }

  static Future<void> openNotificationListenerSettingsStatic() async {
    if (kIsWeb) return;
    await channel.invokeMethod('openNotificationListenerSettings');
  }

  static Future<void> openAppDetailsSettingsStatic() async {
    if (kIsWeb) return;
    await channel.invokeMethod('openAppDetailsSettings');
  }

  static Future<void> openAutoStartSettingsStatic() async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod('openAutoStartSettings');
    } catch (_) {
      await openAppDetailsSettingsStatic();
    }
  }

  Future<AndroidPermissionStatuses> getAndroidPermissionStatuses() {
    return fetchAndroidPermissionStatuses();
  }

  Future<bool> isNotificationListenerEnabled() async {
    final statuses = await getAndroidPermissionStatuses();
    return statuses.notificationListenerEnabled;
  }

  Future<void> openBatteryOptimizationSettings() {
    return openBatteryOptimizationSettingsStatic();
  }

  Future<void> openNotificationListenerSettings() {
    return openNotificationListenerSettingsStatic();
  }

  Future<void> openAppDetailsSettings() {
    return openAppDetailsSettingsStatic();
  }

  Future<bool> enqueueSimulatedNotification({
    required String packageName,
    required String title,
    required String body,
    DateTime? postedAt,
    bool notify = true,
  }) async {
    try {
      final res = await channel.invokeMethod<bool>(
        'enqueueSimulatedNotification',
        {
          'packageName': packageName,
          'title': title,
          'body': body,
          'postedAtMs':
              (postedAt ?? DateTime.now()).millisecondsSinceEpoch,
          'notify': notify,
        },
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Drains native Android queue into Drift `pending_transactions`, then runs
  /// `TransferPairDetector` to link matching internal transfers (`<= 3 min`).
  /// Serialized across concurrent callers so push events, lifecycle resumes,
  /// and demo buttons cannot race on `dedupeHash` or acks.
  Future<int> drainNativeQueueIntoPending() async {
    while (_activeDrain != null) {
      await _activeDrain;
    }
    final completer = Completer<void>();
    _activeDrain = completer.future;
    try {
      return await _drainNativeQueueUnlocked();
    } finally {
      _activeDrain = null;
      completer.complete();
    }
  }

  Future<int> _drainNativeQueueUnlocked() async {
    List<dynamic> rawList = const [];
    try {
      rawList = await channel
              .invokeMethod<List<dynamic>>('readPendingNotifications') ??
          const [];
    } catch (_) {
      return 0;
    }
    if (rawList.isEmpty) return 0;

    final items = rawList
        .whereType<Map<dynamic, dynamic>>()
        .map(NativeQueuedItem.fromMap)
        .toList();

    final inserted = await ingestItems(items);
    final ackIds = items.map((e) => e.queueId).where((id) => id.isNotEmpty).toList();
    if (ackIds.isNotEmpty) {
      try {
        await channel.invokeMethod('ackPendingNotifications', {'ids': ackIds});
      } catch (_) {}
    }
    return inserted;
  }

  /// Pure ingestion method usable both by native channel drain and unit tests / simulator.
  Future<int> ingestItems(List<NativeQueuedItem> items) async {
    if (items.isEmpty) return 0;

    final rules = await db.select(db.merchantCategoryRules).get();
    final userWallets = await (db.select(db.wallets)
          ..orderBy([(w) => OrderingTerm.asc(w.order)]))
        .get();
    final ignoreEntries = await (db.select(db.ignoreRules)
          ..where((t) => t.enabled.equals(true)))
        .get();
    final ignoreRegexes = <RegExp>[];
    for (final r in ignoreEntries) {
      try {
        ignoreRegexes.add(RegExp(r.keywordRegex, caseSensitive: false));
      } catch (_) {}
    }

    await RulesOtaUpdater.initialize(prefs);
    final localLearnedRules = LocalRuleLearner.loadRules(prefs);

    final drafts = <({
      NativeQueuedItem item,
      ParsedVnTransaction parsed,
      String tempId,
    })>[];

    for (final item in items) {
      final parsed = VnBankRegexParser.parse(
        packageName: item.packageName,
        title: item.title,
        body: item.sanitizedBody,
        occurredAt: item.postedAt,
        extraIgnoreRegexes: ignoreRegexes,
        localFallbackMatcher: localLearnedRules.isEmpty
            ? null
            : ({required String packageName, required String bodyWithoutBalance}) =>
                LocalRuleLearner.matchFromRules(
                  rules: localLearnedRules,
                  packageName: packageName,
                  bodyWithoutBalance: bodyWithoutBalance,
                ),
      );
      if (parsed == null) continue;
      drafts.add((
        item: item,
        parsed: parsed,
        tempId: item.queueId.isNotEmpty ? item.queueId : _uuid.v4(),
      ));
    }

    if (drafts.isEmpty) return 0;

    final insertedRecords = <({
      String pendingId,
      String tempId,
      NativeQueuedItem item,
      ParsedVnTransaction parsed,
      String? walletId,
      String? categoryId,
      double baseConfidence,
      DateTime createdAt,
    })>[];

    // Instant local DB insert (0ms network/AI blocking) so demo & real-time
    // notifications show up in InboxSwipePage and Home badge immediately.
    var insertedCount = 0;
    for (final draft in drafts) {
      final parsed = draft.parsed;
      final existing = await (db.select(db.pendingTransactions)
            ..where((t) => t.dedupeHash.equals(parsed.dedupeHash)))
          .getSingleOrNull();
      if (existing != null) continue;

      final suggestion = LocalCategoryMatcher.suggest(
        merchantOrTitle: parsed.merchantOrTitle,
        snippet: parsed.sanitizedSnippet,
        learnedRules: rules,
        packageName: parsed.packageName,
        userWallets: userWallets.isNotEmpty ? userWallets : null,
      );

      final pendingId = _uuid.v4();
      final createdAt = DateTime.now().toUtc();
      final confidence = suggestion?.confidence ?? parsed.confidence;
      await db.into(db.pendingTransactions).insert(
            PendingTransactionsCompanion.insert(
              id: pendingId,
              source: 'notification',
              rawAppPkg: Value(parsed.packageName),
              merchantOrTitle: parsed.merchantOrTitle,
              amountMinor: parsed.amountMinor,
              direction: parsed.direction,
              suggestedWalletId: Value(suggestion?.walletId),
              suggestedCategoryId: Value(suggestion?.categoryId),
              confidence: Value(confidence),
              dedupeHash: parsed.dedupeHash,
              status: const Value('pending'),
              occurredAt: parsed.occurredAt,
              createdAt: createdAt,
              sanitizedSnippet: parsed.sanitizedSnippet,
            ),
          );
      await V2ChangelogRecorder.recordPendingTransactionUpsert(
        db,
        id: pendingId,
        source: 'notification',
        rawAppPkg: parsed.packageName,
        merchantOrTitle: parsed.merchantOrTitle,
        amountMinor: parsed.amountMinor,
        direction: parsed.direction,
        suggestedWalletId: suggestion?.walletId,
        suggestedCategoryId: suggestion?.categoryId,
        confidence: confidence,
        dedupeHash: parsed.dedupeHash,
        status: 'pending',
        occurredAt: parsed.occurredAt,
        createdAt: createdAt,
        sanitizedSnippet: parsed.sanitizedSnippet,
        notify: false,
      );
      insertedRecords.add((
        pendingId: pendingId,
        tempId: draft.tempId,
        item: draft.item,
        parsed: parsed,
        walletId: suggestion?.walletId,
        categoryId: suggestion?.categoryId,
        baseConfidence: confidence,
        createdAt: createdAt,
      ));
      insertedCount++;
    }

    final linkedCount = await detectAndLinkTransferPairs();
    // Capture durable FinaMap notification location hints (`np:<pendingId>`)
    // strictly BEFORE `_drainNativeQueueUnlocked` calls `ackPendingNotifications`.
    for (final rec in insertedRecords) {
      try {
        final persistedRow = await (db.select(db.pendingTransactions)
              ..where((t) => t.id.equals(rec.pendingId)))
            .getSingleOrNull();
        if (persistedRow == null) continue;
        await FinaMapAutomationService.captureNotificationLocationHintBeforeAck(
          db: db,
          pendingId: rec.pendingId,
          queueId: rec.item.queueId,
          direction: persistedRow.direction,
          merchantOrTitle: persistedRow.merchantOrTitle,
          snippet: persistedRow.sanitizedSnippet,
        );
      } catch (_) {}
    }
    if (insertedCount > 0 || linkedCount > 0) {
      V2ChangelogRecorder.notifyMutation();
    }

    // Fire-and-forget AI review enrichment in background (never blocks UI).
    final reviewer = _resolvedReviewer;
    if (reviewer != null && reviewer.isAvailable && insertedRecords.isNotEmpty) {
      unawaited(
        _enrichInsertedWithAi(
          reviewer: reviewer,
          records: insertedRecords,
          rules: rules,
          userWallets: userWallets,
        ),
      );
    }

    return insertedCount;
  }

  Future<void> _enrichInsertedWithAi({
    required AiNotificationReviewer reviewer,
    required List<({
      String pendingId,
      String tempId,
      NativeQueuedItem item,
      ParsedVnTransaction parsed,
      String? walletId,
      String? categoryId,
      double baseConfidence,
      DateTime createdAt,
    })> records,
    required List<MerchantCategoryRuleEntry> rules,
    required List<TransactionWallet> userWallets,
  }) async {
    try {
      final categories = await db.select(db.categories).get();
      final catNames = categories.map((c) => c.name).toList();
      final candidates = records
          .map(
            (r) => NotificationReviewCandidate(
              id: r.tempId,
              packageName: r.item.packageName,
              rawTitle: r.item.title,
              sanitizedBody: r.item.sanitizedBody,
              draftTitle: r.parsed.merchantOrTitle,
              draftAmountMinor: r.parsed.amountMinor,
              draftDirection: r.parsed.direction,
              draftNote: r.parsed.sanitizedSnippet,
              draftConfidence: r.parsed.confidence,
            ),
          )
          .toList();
      final aiDecisions = await reviewer.reviewBatch(
        candidates,
        categoryNames: catNames,
      );
      if (aiDecisions.isEmpty) return;

      var updatedAny = false;
      for (final r in records) {
        final ai = aiDecisions[r.tempId];
        if (ai == null) continue;

        final currentRow = await (db.select(db.pendingTransactions)
              ..where((t) => t.id.equals(r.pendingId)))
            .getSingleOrNull();
        // Skip if user already approved, dismissed, or deleted this row.
        if (currentRow == null || currentRow.status != 'pending') continue;

        if (ai.shouldIgnore) {
          await (db.update(db.pendingTransactions)
                ..where((t) => t.id.equals(r.pendingId)))
              .write(const PendingTransactionsCompanion(
            status: Value('dismissed'),
          ));
          await V2ChangelogRecorder.recordPendingTransactionUpsert(
            db,
            id: r.pendingId,
            source: currentRow.source,
            rawAppPkg: currentRow.rawAppPkg,
            merchantOrTitle: currentRow.merchantOrTitle,
            amountMinor: currentRow.amountMinor,
            direction: currentRow.direction,
            pairedPendingId: currentRow.pairedPendingId,
            suggestedWalletId: currentRow.suggestedWalletId,
            suggestedCategoryId: currentRow.suggestedCategoryId,
            confidence: currentRow.confidence,
            dedupeHash: currentRow.dedupeHash,
            status: 'dismissed',
            occurredAt: currentRow.occurredAt,
            createdAt: currentRow.createdAt,
            sanitizedSnippet: currentRow.sanitizedSnippet,
            notify: false,
          );
          updatedAny = true;
          continue;
        }

        final finalTitle =
            (ai.cleanTitle != null && ai.cleanTitle!.trim().isNotEmpty)
                ? ai.cleanTitle!.trim()
                : r.parsed.merchantOrTitle;
        final finalAmountMinor = ai.verifiedAmountMinor ?? r.parsed.amountMinor;
        final finalDirection = ai.direction ?? r.parsed.direction;
        final finalSnippet =
            (ai.cleanNote != null && ai.cleanNote!.trim().isNotEmpty)
                ? ai.cleanNote!.trim()
                : r.parsed.sanitizedSnippet;
        final candidateHash = (finalAmountMinor != r.parsed.amountMinor ||
                finalDirection != r.parsed.direction ||
                finalTitle != r.parsed.merchantOrTitle)
            ? NotificationSanitizer.computeDedupeHash(
                packageName: r.parsed.packageName,
                direction: finalDirection,
                amountMinor: finalAmountMinor,
                occurredAt: r.parsed.occurredAt,
                merchantOrTitle: finalTitle,
              )
            : r.parsed.dedupeHash;
        String finalDedupeHash = currentRow.dedupeHash;
        if (candidateHash != currentRow.dedupeHash) {
          final collision = await (db.select(db.pendingTransactions)
                ..where((t) =>
                    t.dedupeHash.equals(candidateHash) &
                    t.id.equals(r.pendingId).not()))
              .getSingleOrNull();
          if (collision != null) {
            // Semantic duplicate detected after AI normalization: dismiss this
            // row so we never violate the UNIQUE dedupeHash constraint or show
            // duplicate pending cards.
            await (db.update(db.pendingTransactions)
                  ..where((t) => t.id.equals(r.pendingId)))
                .write(const PendingTransactionsCompanion(
              status: Value('dismissed'),
            ));
            await V2ChangelogRecorder.recordPendingTransactionUpsert(
              db,
              id: r.pendingId,
              source: currentRow.source,
              rawAppPkg: currentRow.rawAppPkg,
              merchantOrTitle: currentRow.merchantOrTitle,
              amountMinor: currentRow.amountMinor,
              direction: currentRow.direction,
              pairedPendingId: currentRow.pairedPendingId,
              suggestedWalletId: currentRow.suggestedWalletId,
              suggestedCategoryId: currentRow.suggestedCategoryId,
              confidence: currentRow.confidence,
              dedupeHash: currentRow.dedupeHash,
              status: 'dismissed',
              occurredAt: currentRow.occurredAt,
              createdAt: currentRow.createdAt,
              sanitizedSnippet: currentRow.sanitizedSnippet,
              notify: false,
            );
            updatedAny = true;
            continue;
          }
          finalDedupeHash = candidateHash;
        }
        final suggestion = LocalCategoryMatcher.suggest(
          merchantOrTitle: finalTitle,
          snippet: finalSnippet,
          learnedRules: rules,
          packageName: r.parsed.packageName,
          userWallets: userWallets.isNotEmpty ? userWallets : null,
        );
        final confidence =
            ((r.baseConfidence + ai.confidence) / 2.0).clamp(0.0, 0.99);

        await (db.update(db.pendingTransactions)
              ..where((t) => t.id.equals(r.pendingId)))
            .write(PendingTransactionsCompanion(
          merchantOrTitle: Value(finalTitle),
          amountMinor: Value(finalAmountMinor),
          direction: Value(finalDirection),
          suggestedWalletId: Value(suggestion?.walletId ?? currentRow.suggestedWalletId),
          suggestedCategoryId:
              Value(suggestion?.categoryId ?? currentRow.suggestedCategoryId),
          confidence: Value(confidence),
          dedupeHash: Value(finalDedupeHash),
          sanitizedSnippet: Value(finalSnippet),
        ));
        await V2ChangelogRecorder.recordPendingTransactionUpsert(
          db,
          id: r.pendingId,
          source: currentRow.source,
          rawAppPkg: currentRow.rawAppPkg,
          merchantOrTitle: finalTitle,
          amountMinor: finalAmountMinor,
          direction: finalDirection,
          pairedPendingId: currentRow.pairedPendingId,
          suggestedWalletId: suggestion?.walletId ?? currentRow.suggestedWalletId,
          suggestedCategoryId:
              suggestion?.categoryId ?? currentRow.suggestedCategoryId,
          confidence: confidence,
          dedupeHash: finalDedupeHash,
          status: currentRow.status,
          occurredAt: currentRow.occurredAt,
          createdAt: currentRow.createdAt,
          sanitizedSnippet: finalSnippet,
          notify: false,
        );
        updatedAny = true;
      }

      if (updatedAny) {
        await detectAndLinkTransferPairs();
        V2ChangelogRecorder.notifyMutation();
      }
    } catch (_) {
      // Fail-safe: background AI enrichment must never break local ingestion.
    }
  }

  Future<int> detectAndLinkTransferPairs() async {
    final pending = await (db.select(db.pendingTransactions)
          ..where((t) => t.status.equals('pending')))
        .get();
    final pairs = TransferPairDetector.findMatches(pending);
    for (final pair in pairs) {
      await (db.update(db.pendingTransactions)
            ..where((t) => t.id.equals(pair.outgoingExpense.id)))
          .write(PendingTransactionsCompanion(
        direction: const Value('transfer'),
        pairedPendingId: Value(pair.incomingIncome.id),
      ));
      await V2ChangelogRecorder.recordPendingTransactionUpsert(
        db,
        id: pair.outgoingExpense.id,
        source: pair.outgoingExpense.source,
        rawAppPkg: pair.outgoingExpense.rawAppPkg,
        merchantOrTitle: pair.outgoingExpense.merchantOrTitle,
        amountMinor: pair.outgoingExpense.amountMinor,
        direction: 'transfer',
        pairedPendingId: pair.incomingIncome.id,
        suggestedWalletId: pair.outgoingExpense.suggestedWalletId,
        suggestedCategoryId: pair.outgoingExpense.suggestedCategoryId,
        confidence: pair.outgoingExpense.confidence,
        dedupeHash: pair.outgoingExpense.dedupeHash,
        status: pair.outgoingExpense.status,
        occurredAt: pair.outgoingExpense.occurredAt,
        createdAt: pair.outgoingExpense.createdAt,
        sanitizedSnippet: pair.outgoingExpense.sanitizedSnippet,
        notify: false,
      );
      await (db.update(db.pendingTransactions)
            ..where((t) => t.id.equals(pair.incomingIncome.id)))
          .write(PendingTransactionsCompanion(
        direction: const Value('transfer'),
        pairedPendingId: Value(pair.outgoingExpense.id),
      ));
      await V2ChangelogRecorder.recordPendingTransactionUpsert(
        db,
        id: pair.incomingIncome.id,
        source: pair.incomingIncome.source,
        rawAppPkg: pair.incomingIncome.rawAppPkg,
        merchantOrTitle: pair.incomingIncome.merchantOrTitle,
        amountMinor: pair.incomingIncome.amountMinor,
        direction: 'transfer',
        pairedPendingId: pair.outgoingExpense.id,
        suggestedWalletId: pair.incomingIncome.suggestedWalletId,
        suggestedCategoryId: pair.incomingIncome.suggestedCategoryId,
        confidence: pair.incomingIncome.confidence,
        dedupeHash: pair.incomingIncome.dedupeHash,
        status: pair.incomingIncome.status,
        occurredAt: pair.incomingIncome.occurredAt,
        createdAt: pair.incomingIncome.createdAt,
        sanitizedSnippet: pair.incomingIncome.sanitizedSnippet,
        notify: false,
      );
    }
    return pairs.length;
  }
}

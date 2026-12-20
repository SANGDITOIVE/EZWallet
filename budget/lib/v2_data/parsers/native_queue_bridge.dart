import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../database/tables.dart';
import '../../v2_core/ai/ai_notification_reviewer.dart';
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

  const AndroidPermissionStatuses({
    this.notificationListenerEnabled = false,
    this.ignoringBatteryOptimizations = false,
    this.postNotificationsEnabled = false,
    this.androidSdkInt = 0,
  });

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
          androidSdkInt == other.androidSdkInt;

  @override
  int get hashCode => Object.hash(
        notificationListenerEnabled,
        ignoringBatteryOptimizations,
        postNotificationsEnabled,
        androidSdkInt,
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
  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/v2_native_queue');
  static const _uuid = Uuid();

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
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('getAndroidPermissionStatuses');
      if (raw != null) {
        return AndroidPermissionStatuses(
          notificationListenerEnabled: raw['notificationListenerEnabled'] == true,
          ignoringBatteryOptimizations:
              raw['ignoringBatteryOptimizations'] == true,
          postNotificationsEnabled: raw['postNotificationsEnabled'] == true,
          androidSdkInt: (raw['androidSdkInt'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (_) {
      // Fallback to legacy boolean channel if platform only exposes the single flag.
    }
    try {
      final legacy =
          await _channel.invokeMethod<bool>('isNotificationListenerEnabled');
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
      await _channel.invokeMethod('openBatteryOptimizationSettings');
    } catch (_) {
      await openAppDetailsSettingsStatic();
    }
  }

  static Future<void> openNotificationListenerSettingsStatic() async {
    if (kIsWeb) return;
    await _channel.invokeMethod('openNotificationListenerSettings');
  }

  static Future<void> openAppDetailsSettingsStatic() async {
    if (kIsWeb) return;
    await _channel.invokeMethod('openAppDetailsSettings');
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
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'enqueueSimulatedNotification',
        {
          'packageName': packageName,
          'title': title,
          'body': body,
          'postedAtMs':
              (postedAt ?? DateTime.now()).millisecondsSinceEpoch,
        },
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Drains native Android queue into Drift `pending_transactions`, then runs
  /// `TransferPairDetector` to link matching internal transfers (`<= 3 min`).
  Future<int> drainNativeQueueIntoPending() async {
    List<dynamic> rawList = const [];
    try {
      rawList = await _channel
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
        await _channel.invokeMethod('ackPendingNotifications', {'ids': ackIds});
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

    // Final-stage (~15%) AI review to verify title, amount, direction & note
    // before writing into pending_transactions (fail-safe if offline/disabled).
    final reviewer = _resolvedReviewer;
    Map<String, NotificationReviewDecision> aiDecisions = const {};
    if (reviewer != null && reviewer.isAvailable) {
      final categories = await db.select(db.categories).get();
      final catNames = categories.map((c) => c.name).toList();
      final candidates = drafts
          .map(
            (d) => NotificationReviewCandidate(
              id: d.tempId,
              packageName: d.item.packageName,
              rawTitle: d.item.title,
              sanitizedBody: d.item.sanitizedBody,
              draftTitle: d.parsed.merchantOrTitle,
              draftAmountMinor: d.parsed.amountMinor,
              draftDirection: d.parsed.direction,
              draftNote: d.parsed.sanitizedSnippet,
              draftConfidence: d.parsed.confidence,
            ),
          )
          .toList();
      aiDecisions = await reviewer.reviewBatch(
        candidates,
        categoryNames: catNames,
      );
    }

    var insertedCount = 0;
    for (final draft in drafts) {
      final parsed = draft.parsed;
      final ai = aiDecisions[draft.tempId];
      if (ai != null && ai.shouldIgnore) continue;

      final finalTitle =
          (ai?.cleanTitle != null && ai!.cleanTitle!.trim().isNotEmpty)
              ? ai.cleanTitle!.trim()
              : parsed.merchantOrTitle;
      final finalAmountMinor = ai?.verifiedAmountMinor ?? parsed.amountMinor;
      final finalDirection = ai?.direction ?? parsed.direction;
      final finalSnippet =
          (ai?.cleanNote != null && ai!.cleanNote!.trim().isNotEmpty)
              ? ai.cleanNote!.trim()
              : parsed.sanitizedSnippet;
      final finalDedupeHash = (finalAmountMinor != parsed.amountMinor ||
              finalDirection != parsed.direction ||
              finalTitle != parsed.merchantOrTitle)
          ? NotificationSanitizer.computeDedupeHash(
              packageName: parsed.packageName,
              direction: finalDirection,
              amountMinor: finalAmountMinor,
              occurredAt: parsed.occurredAt,
              merchantOrTitle: finalTitle,
            )
          : parsed.dedupeHash;

      final existing = await (db.select(db.pendingTransactions)
            ..where((t) =>
                t.dedupeHash.equals(finalDedupeHash) |
                t.dedupeHash.equals(parsed.dedupeHash)))
          .getSingleOrNull();
      if (existing != null) continue;

      final suggestion = LocalCategoryMatcher.suggest(
        merchantOrTitle: finalTitle,
        snippet: finalSnippet,
        learnedRules: rules,
        packageName: parsed.packageName,
        userWallets: userWallets.isNotEmpty ? userWallets : null,
      );

      final pendingId = _uuid.v4();
      final createdAt = DateTime.now().toUtc();
      final baseConf = suggestion?.confidence ?? parsed.confidence;
      final confidence =
          ai != null ? ((baseConf + ai.confidence) / 2.0).clamp(0.0, 0.99) : baseConf;
      await db.into(db.pendingTransactions).insert(
            PendingTransactionsCompanion.insert(
              id: pendingId,
              source: 'notification',
              rawAppPkg: Value(parsed.packageName),
              merchantOrTitle: finalTitle,
              amountMinor: finalAmountMinor,
              direction: finalDirection,
              suggestedWalletId: Value(suggestion?.walletId),
              suggestedCategoryId: Value(suggestion?.categoryId),
              confidence: Value(confidence),
              dedupeHash: finalDedupeHash,
              status: const Value('pending'),
              occurredAt: parsed.occurredAt,
              createdAt: createdAt,
              sanitizedSnippet: finalSnippet,
            ),
          );
      await V2ChangelogRecorder.recordPendingTransactionUpsert(
        db,
        id: pendingId,
        source: 'notification',
        rawAppPkg: parsed.packageName,
        merchantOrTitle: finalTitle,
        amountMinor: finalAmountMinor,
        direction: finalDirection,
        suggestedWalletId: suggestion?.walletId,
        suggestedCategoryId: suggestion?.categoryId,
        confidence: confidence,
        dedupeHash: finalDedupeHash,
        status: 'pending',
        occurredAt: parsed.occurredAt,
        createdAt: createdAt,
        sanitizedSnippet: finalSnippet,
        notify: false,
      );
      insertedCount++;
    }

    final linkedCount = await detectAndLinkTransferPairs();
    if (insertedCount > 0 || linkedCount > 0) {
      V2ChangelogRecorder.notifyMutation();
    }
    return insertedCount;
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

import 'dart:convert';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/voice/voice_intent_router.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_subscription_audit_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_context_export_service.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_geofence_nudge_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_stay_detector.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../plugins/finamap_test_helpers.dart';

Future<void> _seedBasicWalletAndCategory(FinanceDatabase db) async {
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w1'),
          name: 'Main',
          colour: const Value('0xff000000'),
          iconName: const Value('wallet'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: Value(DateTime(2026, 1, 1)),
          order: 0,
          currency: const Value('vnd'),
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('c1'),
          name: 'Entertainment',
          colour: const Value('0xff0000ff'),
          iconName: const Value('tv'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: Value(DateTime(2026, 1, 1)),
          order: 0,
          income: const Value(false),
        ),
      );
}

Future<AllWallets> _loadAllWallets(FinanceDatabase db) async {
  final list = await db.getAllWallets();
  return AllWallets(
    list: list,
    indexedByPk: {for (final w in list) w.walletPk: w},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupWindowsSqliteForTests);

  group('Phase 1 — DailyBrief narrative invalidation', () {
    test('invalidateCachedNarrative clears cached brief', () async {
      SharedPreferences.setMockInitialValues({
        kAiCopilotPrefDailyBriefCache: jsonEncode({
          'dateKey': '2027-01-02',
          'slot': 'morning',
          'statusLevel': 'warn',
          'hasBudget': true,
          'budgetLimit': 3000000,
          'monthSpent': 1500000,
          'budgetRemaining': 1500000,
          'safeDailyAllowance': 50000,
          'todaySpent': 0,
          'todayRemaining': 50000,
          'daysLeftInPeriod': 30,
          'headline': 'Hóa đơn YouTube quá hạn',
          'advice': 'Hãy thanh toán ngay các hóa đơn quá hạn.',
          'usedAi': true,
          'tokensUsed': 100,
          'updatedAt': '2027-01-02T01:00:00Z',
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      expect(DailyBriefService.loadCachedBrief(prefs), isNotNull);
      await DailyBriefService.invalidateCachedNarrative(prefs);
      expect(DailyBriefService.loadCachedBrief(prefs), isNull);
    });
  });

  group('Phase 1 — Subscription Audit Engine', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedBasicWalletAndCategory(db);
    });

    tearDown(() => db.close());

    test('detects shadow monthly subscription, price creep, and overlap', () async {
      final now = DateTime(2027, 1, 2, 12, 0);
      Future<void> addTx(String pk, String name, double amt, DateTime dt,
          {TransactionSpecialType? type}) async {
        await db.into(db.transactions).insert(
              TransactionsCompanion.insert(
                transactionPk: Value(pk),
                name: name,
                amount: -amt.abs(),
                note: '',
                categoryFk: 'c1',
                walletFk: const Value('w1'),
                dateCreated: Value(dt),
                dateTimeModified: Value(dt),
                income: const Value(false),
                paid: const Value(true),
                skipPaid: const Value(false),
                type: Value(type),
              ),
            );
      }

      // Shadow monthly Spotify with 20% price creep (60k -> 72k)
      await addTx('t1', 'Spotify Family', 60000, DateTime(2026, 11, 2));
      await addTx('t2', 'Spotify Family', 72000, DateTime(2026, 12, 2));
      // Tracked Apple Music in same 'music' cluster -> overlap
      await addTx('t3', 'Apple Music', 65000, DateTime(2026, 12, 5),
          type: TransactionSpecialType.subscription);

      final aw = await _loadAllWallets(db);
      final report = await AiSubscriptionAuditEngine.audit(
        db,
        aw,
        lookbackDays: 180,
        now: now,
        settings: const {'selectedCurrency': 'VND'},
      );

      expect(report.shadowFindings, isNotEmpty);
      expect(report.priceCreepFindings, isNotEmpty);
      expect(report.overlapFindings, isNotEmpty);
      expect(report.monthlyBurn, closeTo(72000 + 65000, 1));
      expect(report.annualizedBurn, closeTo((72000 + 65000) * 12, 1));
      final guide =
          AiSubscriptionAuditEngine.getCancelGuide('spotify', isVi: true);
      expect(guide.steps, isNotEmpty);
    });
  });

  group('Phase 1 — Plugin manifest & VietQR image proxy', () {
    test('ocr.receipt.read requires official signature', () {
      final manifest = PluginManifest.fromJson(const {
        'id': 'split-bill-test',
        'name': 'Split Bill Test',
        'version': '1.1.0',
        'entry': 'index.html',
        'permissions': ['storage.own', 'network.public', 'ocr.receipt.read'],
        'networkDomains': ['img.vietqr.io'],
      });
      expect(manifest.hasOcrReceiptAccess, isTrue);
      expect(manifest.requiresOfficialSignature, isTrue);
    });

    test('getImageDataUrl blocks non-allowlisted domains', () async {
      final proxy = PluginNetworkProxy(allowedDomains: const ['img.vietqr.io']);
      expect(
        () => proxy.getImageDataUrl('https://evil.example/a.png'),
        throwsA(isA<PluginNetworkException>()
            .having((e) => e.code, 'code', 'DOMAIN_NOT_ALLOWED')),
      );
    });

    test('getImageDataUrl blocks private DNS targets', () async {
      final proxy = PluginNetworkProxy(
        allowedDomains: const ['img.vietqr.io'],
        dnsLookup: (_) async => [InternetAddress('127.0.0.1')],
      );
      expect(
        () => proxy.getImageDataUrl(
            'https://img.vietqr.io/image/VCB-123-compact2.png'),
        throwsA(isA<PluginNetworkException>()
            .having((e) => e.code, 'code', 'PRIVATE_IP_BLOCKED')),
      );
    });
  });

  group('Phase 1 — FinaMap Stay Detector, Geofence Nudge & Delta Sync', () {
    late FinanceDatabase db;
    late FinaMapStorageRepository repo;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedBasicWalletAndCategory(db);
      repo = FinaMapStorageRepository(
        db,
        deviceIdProvider: () async => 'dev-test-1',
      );
    });

    tearDown(() => db.close());

    test('detects >=10m dwell within 80m, persists st: & tr: with changelog', () async {
      final t0 = DateTime.utc(2027, 1, 2, 2, 0);
      final fixes = [
        FinaMapTrackPoint(timestamp: t0, lat: 10.7769, lng: 106.7009, accuracy: 12),
        FinaMapTrackPoint(
          timestamp: t0.add(const Duration(minutes: 6)),
          lat: 10.7770,
          lng: 106.7010,
          accuracy: 10,
        ),
        FinaMapTrackPoint(
          timestamp: t0.add(const Duration(minutes: 14)),
          lat: 10.77695,
          lng: 106.70095,
          accuracy: 10,
        ),
        // Move away > 300m
        FinaMapTrackPoint(
          timestamp: t0.add(const Duration(minutes: 25)),
          lat: 10.7810,
          lng: 106.7040,
          accuracy: 15,
        ),
      ];

      final res = await FinaMapStayDetector.processFixes(
        repo: repo,
        fixes: fixes,
      );
      expect(res.newPendingStays, 1);
      expect(res.matchedPlaces, 0);

      final pending = await repo.listPendingStays();
      expect(pending.length, 1);
      expect(pending.first.durationMinutes, greaterThanOrEqualTo(10));

      // Verify compressed track points persisted and Delta Sync changelog recorded.
      final added = await repo.appendTrackPoints(fixes, yearOverride: 2027);
      expect(added, greaterThanOrEqualTo(2));
      final loaded = await repo.loadAllTrackPoints();
      expect(loaded.length, added);

      // Save place with nudgeMuted and verify round-trip.
      final savedPlace = await repo.savePlace(
        FinaMapPlace(
          placeId: 'p1',
          name: 'Highlands Coffee',
          lat: 10.7769,
          lng: 106.7009,
          nudgeMuted: true,
          visitCount: 3,
          createdAt: t0,
          updatedAt: t0,
        ),
      );
      final fetched = await repo.getPlace(savedPlace.placeId);
      expect(fetched?.nudgeMuted, isTrue);
      expect(fetched?.visitCount, 3);

      // Subsequent stay at the saved place increments visitCount instead of creating pending stay.
      final secondFixes = [
        FinaMapTrackPoint(
          timestamp: t0.add(const Duration(hours: 3)),
          lat: 10.7769,
          lng: 106.7009,
          accuracy: 10,
        ),
        FinaMapTrackPoint(
          timestamp: t0.add(const Duration(hours: 3, minutes: 15)),
          lat: 10.77692,
          lng: 106.70092,
          accuracy: 10,
        ),
      ];
      final res2 = await FinaMapStayDetector.processFixes(
        repo: repo,
        fixes: secondFixes,
      );
      expect(res2.matchedPlaces, 1);
      expect(res2.newPendingStays, 0);
      expect((await repo.getPlace('p1'))?.visitCount, 4);

      // Verify Delta Sync changelog captures st:, tr:, and pl: writes.
      final logs = await db.select(db.syncChangelog).get();
      final keys = logs.map((e) => e.entityId).toList();
      expect(keys.any((k) => k.contains(kFinaMapPrefixPendingStay)), isTrue);
      expect(keys.any((k) => k.contains(kFinaMapPrefixTrackBucket)), isTrue);
      expect(keys.any((k) => k.contains('${kFinaMapPrefixPlace}p1')), isTrue);
    });

    test('Geofence Nudge enforces spend/visit threshold, radius, cooldown, and mute', () {
      final now = DateTime.utc(2027, 1, 2, 5, 0);
      final place = FinaMapPlace(
        placeId: 'cafe1',
        name: 'Phúc Long',
        lat: 10.7769,
        lng: 106.7009,
        visitCount: 2,
        createdAt: now,
        updatedAt: now,
      );

      // Within 120m -> triggers
      expect(
        FinaMapGeofenceNudgeService.findTriggerPlace(
          lat: 10.7773,
          lng: 106.7009,
          places: [place],
          spend60dByPlace: const {},
          lastNotifiedMsByPlace: const {},
          now: now,
        )?.placeId,
        'cafe1',
      );

      // Cooldown < 12h -> suppressed
      expect(
        FinaMapGeofenceNudgeService.findTriggerPlace(
          lat: 10.7769,
          lng: 106.7009,
          places: [place],
          spend60dByPlace: const {},
          lastNotifiedMsByPlace: {
            'cafe1': now.subtract(const Duration(hours: 6)).millisecondsSinceEpoch,
          },
          now: now,
        ),
        isNull,
      );

      // Muted -> suppressed
      expect(
        FinaMapGeofenceNudgeService.findTriggerPlace(
          lat: 10.7769,
          lng: 106.7009,
          places: [place.copyWith(nudgeMuted: true)],
          spend60dByPlace: const {'cafe1': 900000},
          lastNotifiedMsByPlace: const {},
          now: now,
        ),
        isNull,
      );
    });
  });

  group('Phase 1 — AI Context Export & Voice Intent Router', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      await _seedBasicWalletAndCategory(db);
    });

    tearDown(() => db.close());

    test('keeps notes by default and strips when hideSensitiveNotes=true', () async {
      final now = DateTime(2027, 1, 2, 10, 0);
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_note'),
              name: 'Coffee',
              amount: -45000,
              note: 'SECRET_NOTE_ABC',
              categoryFk: 'c1',
              walletFk: const Value('w1'),
              dateCreated: Value(now),
              dateTimeModified: Value(now),
              income: const Value(false),
              paid: const Value(true),
            ),
          );
      final aw = await _loadAllWallets(db);

      final defaultBundle = await AiContextExportService.buildBundle(
        db,
        aw,
        days: 30,
        format: AiContextExportFormat.markdown,
        now: now,
        settings: const {'selectedCurrency': 'VND'},
      );
      expect(defaultBundle.hideSensitiveNotes, isFalse);
      expect(defaultBundle.content, contains('SECRET_NOTE_ABC'));
      expect(defaultBundle.estimatedTokens, greaterThan(0));

      final hiddenBundle = await AiContextExportService.buildBundle(
        db,
        aw,
        days: 30,
        format: AiContextExportFormat.json,
        hideSensitiveNotes: true,
        now: now,
        settings: const {'selectedCurrency': 'VND'},
      );
      expect(hiddenBundle.content, isNot(contains('SECRET_NOTE_ABC')));
      expect(jsonDecode(hiddenBundle.content), isA<Map>());
    });

    test('VoiceIntentRouter classifies VI/EN intents with 0 tokens', () {
      expect(
        VoiceIntentRouter.route('rà soát gói định kỳ').kind,
        VoiceIntentKind.subscriptionAudit,
      );
      expect(
        VoiceIntentRouter.route('chia bill lẩu tối nay').kind,
        VoiceIntentKind.splitBill,
      );
      expect(
        VoiceIntentRouter.route('export AI context markdown').kind,
        VoiceIntentKind.exportAiContext,
      );
      final mute = VoiceIntentRouter.route('tắt nhắc chi tiêu tại Highlands Coffee');
      expect(mute.kind, VoiceIntentKind.finamapMutePlace);
      expect(mute.targetPlace, 'Highlands Coffee');
      final unmute = VoiceIntentRouter.route('unmute alerts at Phúc Long');
      expect(unmute.kind, VoiceIntentKind.finamapUnmutePlace);
      expect(unmute.targetPlace, 'Phúc Long');
      expect(
        VoiceIntentRouter.route('ăn trưa 45k').kind,
        VoiceIntentKind.transaction,
      );
    });
  });
}

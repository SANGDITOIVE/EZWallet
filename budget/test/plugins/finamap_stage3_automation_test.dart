import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_automation_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_batch_create_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finamap_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupWindowsSqliteForTests();

  late FinanceDatabase db;
  late FinaMapStorageRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sharedPreferences = await SharedPreferences.getInstance();
    db = FinanceDatabase(NativeDatabase.memory());
    database = db;
    repo = FinaMapStorageRepository(db, deviceIdProvider: () async => 'dev-s3');
  });

  tearDown(() async {
    await db.close();
  });

  test('Stage 3.1: durable notification hint saved for physical expense only',
      () async {
    final now = DateTime.now().toUtc();
    await repo.savePlace(
      FinaMapPlace(
        placeId: 'p-highlands',
        name: 'Highlands Coffee',
        lat: 10.7769,
        lng: 106.7009,
        createdAt: now,
        updatedAt: now,
      ),
    );

    Future<FinaMapRawFix?> fakeFix() async => FinaMapRawFix(
          id: 'fix-1',
          lat: 10.7770,
          lng: 106.7010,
          accuracyMeters: 8,
          capturedAt: now,
        );

    // Physical expense -> saved and matched within 150m
    final saved =
        await FinaMapAutomationService.captureNotificationLocationHintBeforeAck(
      db: db,
      pendingId: 'pend-exp-1',
      queueId: 'q-1',
      direction: 'expense',
      merchantOrTitle: 'HIGHLANDS COFFEE',
      snippet: 'Thanh toan 55.000 VND',
      fetchCurrentFix: fakeFix,
      captureAllowedOverride: true,
      suggestFromNotiOverride: true,
    );
    expect(saved, isTrue);
    final hint = await repo.getPendingHint('pend-exp-1');
    expect(hint, isNotNull);
    expect(hint?.suggestedPlaceId, 'p-highlands');
    expect(hint?.queueId, 'q-1');

    // Transfer / Income / Online-only / Toggle OFF -> skipped
    expect(
      await FinaMapAutomationService.captureNotificationLocationHintBeforeAck(
        db: db,
        pendingId: 'pend-trf',
        direction: 'transfer',
        merchantOrTitle: 'Chuyen khoan',
        snippet: '',
        fetchCurrentFix: fakeFix,
        captureAllowedOverride: true,
        suggestFromNotiOverride: true,
      ),
      isFalse,
    );
    expect(
      await FinaMapAutomationService.captureNotificationLocationHintBeforeAck(
        db: db,
        pendingId: 'pend-inc',
        direction: 'income',
        merchantOrTitle: 'Luong thang 12',
        snippet: '',
        fetchCurrentFix: fakeFix,
        captureAllowedOverride: true,
        suggestFromNotiOverride: true,
      ),
      isFalse,
    );
    expect(
      await FinaMapAutomationService.captureNotificationLocationHintBeforeAck(
        db: db,
        pendingId: 'pend-online',
        direction: 'expense',
        merchantOrTitle: 'SHOPEE PAY',
        snippet: 'Thanh toan don hang Shopee',
        fetchCurrentFix: fakeFix,
        captureAllowedOverride: true,
        suggestFromNotiOverride: true,
      ),
      isFalse,
    );
    expect(
      await FinaMapAutomationService.captureNotificationLocationHintBeforeAck(
        db: db,
        pendingId: 'pend-off',
        direction: 'expense',
        merchantOrTitle: 'Phuc Long',
        snippet: '',
        fetchCurrentFix: fakeFix,
        captureAllowedOverride: true,
        suggestFromNotiOverride: false,
      ),
      isFalse,
    );
  });

  test('Stage 3.2: Voice Vietnamese venue cue extractor works locally', () {
    final now = DateTime.now().toUtc();
    final savedPlaces = [
      FinaMapPlace(
        placeId: 'p-1',
        name: 'Highlands Nguyen Hue',
        lat: 10.7745,
        lng: 106.7034,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final matched = FinaMapAutomationService.extractVenueHintFromText(
      'Cà phê sáng ở Highlands Nguyễn Huệ hết 55k',
      savedPlaces,
    );
    expect(matched.hasMatch, isTrue);
    expect(matched.matchedPlace?.placeId, 'p-1');
    expect(matched.unmatchedNotice, isNull);

    final unmatched = FinaMapAutomationService.extractVenueHintFromText(
      'Ăn phở tại quán Phở Hùng 123 hết 60k',
      savedPlaces,
    );
    expect(unmatched.hasMatch, isFalse);
    expect(unmatched.hasUnmatchedCue, isTrue);
    expect(
      unmatched.unmatchedNotice,
      'Chưa ghi nhận được địa điểm - Hãy nhập nơi bạn giao dịch',
    );

    final plain = FinaMapAutomationService.extractVenueHintFromText(
      'Mua bánh mì 20k',
      savedPlaces,
    );
    expect(plain.hasMatch, isFalse);
    expect(plain.hasUnmatchedCue, isFalse);
    expect(plain.unmatchedNotice, isNull);
  });

  test('Stage 3.3: FinaMapBatchCreateSheet.executeRows validates per-row',
      () async {
    final now = DateTime.now().toUtc();
    final place = await repo.savePlace(
      FinaMapPlace(
        placeId: 'p-batch',
        name: 'Circle K',
        lat: 10.77,
        lng: 106.70,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final outcome = await FinaMapBatchCreateSheet.executeRows(
      db: db,
      place: place,
      rows: [
        (title: 'Nước suối', amount: 12000),
        (title: '', amount: 25000), // invalid: missing title
        (title: 'Bánh bao', amount: 0), // invalid: <= 0
        (title: 'Cà phê lon', amount: 18000),
      ],
      walletPk: '0',
      categoryPk: '1',
    );

    expect(outcome.createdCount, 2);
    expect(outcome.failedRowMessages.length, 2);
    final links = await repo.listLinksForPlace('p-batch');
    expect(links.length, 2);
  });

  test(
      'Stage 3.4: AndroidManifest configures opt-in background auto-scratch and FinaMapTrackingService',
      () async {
    final manifest =
        await File('android/app/src/main/AndroidManifest.xml').readAsString();
    expect(manifest.contains('ACCESS_BACKGROUND_LOCATION'), isTrue);
    expect(manifest.contains('FinaMapBackgroundLocationReceiver'), isTrue);
    expect(manifest.contains('FinaMapBootReceiver'), isTrue);
    expect(manifest.contains('FOREGROUND_SERVICE_LOCATION'), isTrue);
    expect(manifest.contains('FinaMapTrackingService'), isTrue);
    expect(manifest.contains('foregroundServiceType="location"'), isTrue);
  });
}

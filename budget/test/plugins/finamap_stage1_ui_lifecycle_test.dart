import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/settings_auto/customize_nav_bar_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finamap_test_helpers.dart';

Uint8List _buildFeatureModuleZip({
  String pluginId = 'fina-map',
  String version = '1.0.0',
}) {
  final archive = Archive();
  void addText(String name, String text) {
    final bytes = utf8.encode(text);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addText(
    'manifest.json',
    jsonEncode({
      'id': pluginId,
      'name': 'FinaMap',
      'version': version,
      'kind': 'feature_module',
      'entry': 'module.json',
      'permissions': ['location.foreground'],
    }),
  );
  addText(
    'module.json',
    jsonEncode({
      'moduleId': 'finamap',
      'regionsFile': 'vn_34_provinces_qd19_2025.json',
      'countriesFile': 'world_countries.json',
    }),
  );
  addText('vn_34_provinces_qd19_2025.json', jsonEncode({'items': []}));
  addText('world_countries.json', jsonEncode({'items': []}));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupWindowsSqliteForTests();

  late FinanceDatabase db;
  late FinaMapStorageRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = <String, dynamic>{
      'customNavBarShortcut0': 'home',
      'customNavBarShortcut1': 'transactions',
      'customNavBarShortcut2': kFinaMapTabKey,
    };
    db = FinanceDatabase(NativeDatabase.memory());
    database = db;
    repo = FinaMapStorageRepository(db, deviceIdProvider: () async => 'dev-s1');
  });

  tearDown(() async {
    FinaMapRuntime.instance.setTestState(const FinaMapRuntimeState());
    await db.close();
  });

  test('Stage 1.1: 5-state lifecycle matrix evaluates accurately', () async {
    // 1. Not installed
    expect(
      (await FinaMapRuntime.evaluateRow(null)).lifecycle,
      FinaMapLifecycleState.notInstalled,
    );

    final validManifest = jsonEncode({
      'id': kFinaMapPluginId,
      'name': 'FinaMap',
      'version': '1.0.0',
      'kind': 'feature_module',
      'entry': 'module.json',
      'permissions': ['location.foreground'],
    });
    final now = DateTime.now().toUtc();

    // 2. Invalid / unsigned official signature
    final unsignedRow = InstalledPlugin(
      pluginId: kFinaMapPluginId,
      name: 'FinaMap',
      activeVersion: '1.0.0',
      manifestJson: validManifest,
      enabled: true,
      installState: 'active',
      activeVerified: true,
      isOfficialSigned: false,
      packageSha256: 'deadbeef',
      installedAt: now,
      updatedAt: now,
    );
    expect(
      (await FinaMapRuntime.evaluateRow(unsignedRow)).lifecycle,
      FinaMapLifecycleState.invalidOrIncompatible,
    );

    // 3. Disabled
    final disabledRow = unsignedRow.copyWith(
      isOfficialSigned: true,
      enabled: false,
    );
    expect(
      (await FinaMapRuntime.evaluateRow(disabledRow)).lifecycle,
      FinaMapLifecycleState.disabled,
    );

    // 4. Missing files -> tab readable, capture blocked
    final missingRow = unsignedRow.copyWith(
      isOfficialSigned: true,
      enabled: true,
      installState: 'missing_files',
    );
    final missingState = await FinaMapRuntime.evaluateRow(missingRow);
    expect(missingState.lifecycle, FinaMapLifecycleState.missingFiles);
    expect(missingState.isTabVisible, isTrue);
    expect(missingState.isLocationPickerAvailable, isTrue);
    expect(missingState.isLocationCaptureAllowed, isFalse);

    // 5. Enabled & active (without manager dir check)
    final activeRow = unsignedRow.copyWith(
      isOfficialSigned: true,
      enabled: true,
      installState: 'active',
    );
    final activeState = await FinaMapRuntime.evaluateRow(activeRow);
    expect(activeState.lifecycle, FinaMapLifecycleState.enabledReady);
    expect(activeState.isTabVisible, isTrue);
    expect(activeState.isLocationCaptureAllowed, isTrue);
  });

  test('Stage 1.2: unsigned feature_module is rejected by PluginManager',
      () async {
    final manager = PluginManager(db);
    final unsignedZip = _buildFeatureModuleZip();

    expect(
      () => manager.installFromBytes(
        unsignedZip,
        isOfficialSigned: false,
      ),
      throwsA(
        isA<PluginInstallException>().having(
          (e) => e.code,
          'code',
          'OFFICIAL_SIGNATURE_REQUIRED',
        ),
      ),
    );
  });

  test('Stage 1.3: dynamic nav tab visibility and cleanup on uninstall',
      () async {
    FinaMapRuntime.instance.setTestState(
      const FinaMapRuntimeState(lifecycle: FinaMapLifecycleState.enabledReady),
    );
    expect(
      getAvailableCustomizableNavBarTabs().contains(kFinaMapTabKey),
      isTrue,
    );

    await FinaMapRuntime.instance.handlePluginUninstalled(kFinaMapPluginId);
    expect(FinaMapRuntime.instance.isTabVisible, isFalse);
    expect(
      getAvailableCustomizableNavBarTabs().contains(kFinaMapTabKey),
      isFalse,
    );
    expect(appStateSettings['customNavBarShortcut2'], '');
  });

  test('Stage 1.4: unmapped offline place creation and re-pinning', () async {
    final now = DateTime.now().toUtc();
    final saved = await repo.savePlace(
      FinaMapPlace(
        placeId: 'p-offline-1',
        name: 'Quán phở không GPS',
        address: 'Hẻm 123 Nguyễn Trãi',
        lat: null,
        lng: null,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(saved.hasCoordinates, isFalse);

    final repinned = await repo.savePlace(
      saved.copyWith(lat: 10.7685, lng: 106.6881),
    );
    expect(repinned.hasCoordinates, isTrue);
    final fetched = await repo.getPlace('p-offline-1');
    expect(fetched?.lat, closeTo(10.7685, 1e-6));
    expect(fetched?.lng, closeTo(106.6881, 1e-6));
  });

  test('Stage 1.5: delete place unlink-only vs delete linked transactions',
      () async {
    final now = DateTime.now();
    await db.into(db.transactions).insert(
          Transaction(
            transactionPk: 'tx-keep-1',
            name: 'Cà phê sáng',
            amount: -45000,
            note: '',
            categoryFk: '1',
            walletFk: '0',
            dateCreated: now,
            dateTimeModified: now,
            income: false,
            paid: true,
            skipPaid: false,
            upcomingTransactionNotification: false,
            createdAnotherFutureTransaction: false,
          ),
        );
    final placeA = await repo.savePlace(
      FinaMapPlace(
        placeId: 'place-a',
        name: 'Highlands A',
        lat: 10.77,
        lng: 106.70,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      ),
    );
    await repo.linkTransactionToPlace(
      transactionPk: 'tx-keep-1',
      placeId: placeA.placeId,
    );

    // Unlink-only preserves transaction
    await repo.deletePlace(placeA.placeId, deleteLinkedTransactions: false);
    expect(await repo.getPlace(placeA.placeId), isNull);
    expect(await repo.getLinkForTransaction('tx-keep-1'), isNull);
    final remainingTx = await (db.select(db.transactions)
          ..where((t) => t.transactionPk.equals('tx-keep-1')))
        .getSingleOrNull();
    expect(remainingTx, isNotNull);

    // Delete with linked transactions removes both place and transaction
    final placeB = await repo.savePlace(
      FinaMapPlace(
        placeId: 'place-b',
        name: 'Phúc Long B',
        lat: 10.78,
        lng: 106.71,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      ),
    );
    await repo.linkTransactionToPlace(
      transactionPk: 'tx-keep-1',
      placeId: placeB.placeId,
    );
    await repo.deletePlace(placeB.placeId, deleteLinkedTransactions: true);
    expect(await repo.getPlace(placeB.placeId), isNull);
    final deletedTx = await (db.select(db.transactions)
          ..where((t) => t.transactionPk.equals('tx-keep-1')))
        .getSingleOrNull();
    expect(deletedTx, isNull);
  });

  testWidgets('Stage 1.6: PlaceIconResolver renders unmapped fallback cleanly',
      (tester) async {
    final now = DateTime.now().toUtc();
    final place = FinaMapPlace(
      placeId: 'p-icon',
      name: 'Địa điểm chưa rõ loại',
      categoryTag: 'unknown_xyz',
      lat: null,
      lng: null,
      createdAt: now,
      updatedAt: now,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => PlaceIconResolver.buildPlaceAvatar(
              context: context,
              place: place,
              size: 36,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(Container), findsWidgets);
  });
}

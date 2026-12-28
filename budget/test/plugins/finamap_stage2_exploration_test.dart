import 'dart:convert';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_regions_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_pixel_layer.dart';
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
    repo = FinaMapStorageRepository(db, deviceIdProvider: () async => 'dev-s2');
    FinaMapRegionsService.clearCache();
  });

  tearDown(() async {
    FinaMapRuntime.instance.setTestState(const FinaMapRuntimeState());
    await db.close();
  });

  test('Stage 2.1: vn_34_provinces_qd19_2025.json has 34 unique provinces',
      () async {
    final file = File('plugin_samples/fina_map/vn_34_provinces_qd19_2025.json');
    expect(file.existsSync(), isTrue);
    final raw = await file.readAsString();
    final parsed = jsonDecode(raw) as Map<String, dynamic>;
    expect(parsed['effectiveDate'], '2025-07-01');
    expect(parsed['count'], 34);

    final provinces = FinaMapRegionsService.parseRegionsJson(
      raw,
      type: 'vn_province',
    );
    expect(provinces.length, 34);
    expect(provinces.map((p) => p.code).toSet().length, 34);
    expect(provinces.any((p) => p.code == '79' && p.nameVi.contains('Hồ Chí Minh')), isTrue);
    expect(provinces.any((p) => p.code == '01' && p.nameVi.contains('Hà Nội')), isTrue);
    expect(provinces.any((p) => p.code == '46' && p.nameVi.contains('Huế')), isTrue);

    final countriesFile = File('plugin_samples/fina_map/world_countries.json');
    expect(countriesFile.existsSync(), isTrue);
    final countries = FinaMapRegionsService.parseRegionsJson(
      await countriesFile.readAsString(),
      type: 'country',
    );
    expect(countries.length, greaterThanOrEqualTo(20));
    expect(countries.any((c) => c.code == 'VN'), isTrue);
  });

  test('Stage 2.2: manual region unlock/toggle persists via mu: keys', () async {
    await repo.setRegionMarked(
      regionCode: '79',
      regionType: 'vn_province',
      marked: true,
    );
    await repo.setRegionMarked(
      regionCode: 'JP',
      regionType: 'country',
      marked: true,
    );

    final marked = await repo.listManualRegions();
    expect(marked.map((r) => r.regionCode).toSet(), {'79', 'JP'});

    await repo.setRegionMarked(
      regionCode: '79',
      regionType: 'vn_province',
      marked: false,
    );
    final after = await repo.listManualRegions();
    expect(after.map((r) => r.regionCode).toSet(), {'JP'});
  });

  test('Stage 2.3: daily replay filter is monotonic non-decreasing', () {
    final cells = <FinaMapPixelCell>[
      const FinaMapPixelCell(x: 100, y: 200, firstVisitedDay: 10),
      const FinaMapPixelCell(x: 101, y: 200, firstVisitedDay: 12),
      const FinaMapPixelCell(x: 102, y: 200, firstVisitedDay: 12),
      const FinaMapPixelCell(x: 103, y: 200, firstVisitedDay: 20),
    ];

    expect(FinaMapPixelLayer.filterByReplayDay(const [], 10), isEmpty);
    expect(FinaMapPixelLayer.filterByReplayDay(cells, 9).length, 0);
    final d10 = FinaMapPixelLayer.filterByReplayDay(cells, 10).length;
    final d12 = FinaMapPixelLayer.filterByReplayDay(cells, 12).length;
    final d20 = FinaMapPixelLayer.filterByReplayDay(cells, 20).length;
    final all = FinaMapPixelLayer.filterByReplayDay(cells, null).length;

    expect(d10, 1);
    expect(d12, 3);
    expect(d20, 4);
    expect(all, 4);
    expect(d10 <= d12 && d12 <= d20, isTrue);
  });

  test('Stage 2.4: pixel append & clearEpoch prunes stale epoch buckets',
      () async {
    final day1 = PixelGridEngine.acceptFix(
      lat: 10.7769,
      lng: 106.7009,
      accuracyMeters: 10,
      capturedAt: DateTime(2026, 12, 20),
    )!;
    final day2 = PixelGridEngine.acceptFix(
      lat: 10.7775,
      lng: 106.7015,
      accuracyMeters: 12,
      capturedAt: DateTime(2026, 12, 21),
    )!;

    await repo.appendPixelCells([day1, day2], yearOverride: 2026);
    expect((await repo.loadAllActivePixels()).length, 2);

    final nextEpoch = await repo.clearAllPixelHistory();
    expect(nextEpoch, 1);
    expect(await repo.loadAllActivePixels(), isEmpty);
  });

  test('Stage 2.5: missingFiles blocks capture while allowing read/picker', () {
    for (final state in FinaMapLifecycleState.values) {
      FinaMapRuntime.instance.setTestState(
        FinaMapRuntimeState(lifecycle: state),
      );
      if (state == FinaMapLifecycleState.enabledReady) {
        expect(FinaMapRuntime.instance.isLocationCaptureAllowed, isTrue);
        expect(FinaMapRuntime.instance.isTabVisible, isTrue);
      } else if (state == FinaMapLifecycleState.missingFiles) {
        expect(FinaMapRuntime.instance.isLocationCaptureAllowed, isFalse);
        expect(FinaMapRuntime.instance.isTabVisible, isTrue);
        expect(FinaMapRuntime.instance.isLocationPickerAvailable, isTrue);
      } else {
        expect(FinaMapRuntime.instance.isLocationCaptureAllowed, isFalse);
        expect(FinaMapRuntime.instance.isTabVisible, isFalse);
      }
    }
  });
}

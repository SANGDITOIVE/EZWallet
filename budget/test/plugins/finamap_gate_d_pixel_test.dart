import 'dart:convert';
import 'dart:math';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finamap_test_helpers.dart';

void main() {
  setUpAll(setupWindowsSqliteForTests);

  setUp(() {
    FinaMapSyncPolicy.setTestOverride(false);
  });
  tearDown(() {
    FinaMapSyncPolicy.setTestOverride(null);
  });

  group('Gate D — PixelGridEngine & Bucket Budget Proof', () {
    test('D1: Ground cell sizes account for latitude distortion & negative parent floor division',
        () {
      final eq = PixelGridEngine.groundMetersAtLat(0);
      final hcmc = PixelGridEngine.groundMetersAtLat(10.7769);
      final hanoi = PixelGridEngine.groundMetersAtLat(21.0285);
      expect(eq, closeTo(38.22, 0.2));
      expect(hcmc, lessThan(eq));
      expect(hanoi, lessThan(hcmc));
      expect(hanoi, inInclusiveRange(34.0, 37.0));

      // Floor division for negative coordinates (never rounds toward 0).
      expect(PixelGridEngine.parentCoord(-1, 1), -1);
      expect(PixelGridEngine.parentCoord(-2, 1), -1);
      expect(PixelGridEngine.parentCoord(-3, 1), -2);
    });

    test('D2: Clamp ±85.05112878°, wrap ±180°, accuracy filter & no interpolation',
        () {
      expect(PixelGridEngine.clampLat(90.0), PixelGridEngine.maxMercatorLat);
      expect(PixelGridEngine.clampLat(-90.0), -PixelGridEngine.maxMercatorLat);
      expect(PixelGridEngine.wrapLng(181.0), closeTo(-179.0, 1e-9));
      expect(PixelGridEngine.wrapLng(-181.0), closeTo(179.0, 1e-9));

      final rejected = PixelGridEngine.acceptFix(
        lat: 10.77,
        lng: 106.70,
        accuracyMeters: 120.0,
        capturedAt: DateTime(2026, 12, 28, 12, 0),
      );
      expect(rejected, isNull);

      final accepted = PixelGridEngine.acceptFix(
        lat: 10.77,
        lng: 106.70,
        accuracyMeters: 12.0,
        capturedAt: DateTime(2026, 12, 28, 12, 0),
      );
      expect(accepted, isNotNull);
    });

    test('D3: Bucket append-only freezes at byte budget and splits cleanly without losing cells',
        () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      final repo = FinaMapStorageRepository(
        db,
        deviceIdProvider: () async => 'bench-device-uuid',
      );

      // Use deterministic pseudo-random cells so gzip cannot trivially collapse the pattern.
      final rng = Random(42);
      final seen = <String>{};
      final largeCells = <FinaMapPixelCell>[];
      while (largeCells.length < 1500) {
        final x = 800000 + rng.nextInt(150000);
        final y = 450000 + rng.nextInt(150000);
        final k = '$x:$y';
        if (seen.add(k)) {
          largeCells.add(FinaMapPixelCell(
            x: x,
            y: y,
            firstVisitedDay: rng.nextInt(2000),
          ));
        }
      }
      await repo.appendPixelCells(largeCells, yearOverride: 2026, maxBucketBytes: 2048);

      final rows = await db.listPluginStorageEntriesByPrefix(
        kFinaMapPluginId,
        'px:bench-device-uuid:e0:y2026:',
      );
      expect(rows.length, greaterThan(1),
          reason: 'rows=${rows.map((r) => '${r.storageKey}:${r.byteSize}').toList()}');
      for (final row in rows) {
        expect(utf8.encode(row.valueJson).length, lessThanOrEqualTo(2048));
      }
      final allMerged = await repo.loadAllActivePixels();
      expect(allMerged.length, largeCells.length);

      await db.close();
    });
  });
}

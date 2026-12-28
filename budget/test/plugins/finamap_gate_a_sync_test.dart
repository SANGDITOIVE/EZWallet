import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_data/sync/drive_sync_gateway.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finamap_test_helpers.dart';

class _InMemoryDriveGateway implements DriveSyncGateway {
  LedgerSnapshot? snapshot;
  final Map<String, String> files = {};

  @override
  Future<LedgerSnapshot?> readLatestSnapshot() async => snapshot;

  @override
  Future<void> writeAtomicSnapshot(LedgerSnapshot next) async {
    snapshot = LedgerSnapshot.fromJsonString(next.toJsonString());
  }

  @override
  Future<List<DriveSyncFile>> listChangelogFiles() async {
    return files.entries
        .map((e) => DriveSyncFile(
              id: e.key,
              name: e.key,
              modifiedTime: DateTime.now().toUtc(),
              content: e.value,
            ))
        .toList();
  }

  @override
  Future<void> uploadChangelogFile(String fileName, String content) async {
    files[fileName] = content;
  }

  @override
  Future<void> deleteChangelogFiles(List<String> fileIds) async {
    for (final id in fileIds) {
      files.remove(id);
    }
  }

  @override
  Future<List<DriveSyncFile>> listMcpInboxFiles() async => const [];

  @override
  Future<void> markMcpInboxProcessed(DriveSyncFile file) async {}
}

FinanceDatabase _openMemDb() => FinanceDatabase(NativeDatabase.memory());

void main() {
  setUpAll(setupWindowsSqliteForTests);

  setUp(() {
    FinaMapSyncPolicy.setTestOverride(true);
  });

  tearDown(() {
    FinaMapSyncPolicy.setTestOverride(null);
  });

  group('Gate A — FinaMap Sync Proof', () {
    test('A1: Concurrent offline adds on two devices merge cleanly without loss',
        () async {
      final dbA = _openMemDb();
      final dbB = _openMemDb();
      final gateway = _InMemoryDriveGateway();

      final clockA = HlcClock(deviceId: 'device_a_uuid_0001');
      final clockB = HlcClock(deviceId: 'device_b_uuid_0002');
      final engineA = DeltaSyncEngine(
        localStore: DriftLocalDeltaStore(dbA, clock: clockA),
        gateway: gateway,
        clock: clockA,
      );
      final engineB = DeltaSyncEngine(
        localStore: DriftLocalDeltaStore(dbB, clock: clockB),
        gateway: gateway,
        clock: clockB,
      );

      final repoA = FinaMapStorageRepository(
        dbA,
        deviceIdProvider: () async => 'device-a-full-uuid-0001',
      );
      final repoB = FinaMapStorageRepository(
        dbB,
        deviceIdProvider: () async => 'device-b-full-uuid-0002',
      );

      V2ChangelogRecorder.attachClock(clockA);
      await repoA.savePlace(FinaMapPlace(
        placeId: 'place_a',
        name: 'Cà phê A',
        lat: 10.77,
        lng: 106.70,
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));

      V2ChangelogRecorder.attachClock(clockB);
      await repoB.savePlace(FinaMapPlace(
        placeId: 'place_b',
        name: 'Phở B',
        lat: 21.02,
        lng: 105.85,
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));

      await engineA.syncNow();
      await engineB.syncNow();
      await engineA.syncNow();

      final placesA = await repoA.listPlaces();
      final placesB = await repoB.listPlaces();
      expect(placesA.map((e) => e.placeId).toSet(), {'place_a', 'place_b'});
      expect(placesB.map((e) => e.placeId).toSet(), {'place_a', 'place_b'});

      await dbA.close();
      await dbB.close();
    });

    test('A2/A3: Concurrent edit & offline delete vs later edit follow HLC LWW',
        () {
      final now = DateTime.utc(2026, 12, 10);
      final clockA = HlcClock(
        deviceId: 'dev_a',
        nowMs: () => now.millisecondsSinceEpoch,
      );
      final clockB = HlcClock(
        deviceId: 'dev_b',
        nowMs: () => now.millisecondsSinceEpoch + 5000,
      );

      final t0 = clockA.tick().serialize();
      final tDelete = clockA.tick().serialize();
      final tLaterEdit = clockB.tick().serialize();

      final initial = LedgerSnapshot.empty(now: now).applyOps([
        DeltaOp(
          opId: 'op1',
          deviceId: 'dev_a',
          entityType: 'plugin_storage',
          entityId: '$kFinaMapPluginId::pl:x',
          opType: 'upsert',
          payload: {'value_json': '{"place_id":"x","name":"V1"}'},
          hlcTimestamp: t0,
        ),
      ]);

      // Delete at tDelete, offline edit at tLaterEdit > tDelete -> edit wins (documented LWW rule).
      final merged = initial.applyOps([
        DeltaOp(
          opId: 'op2',
          deviceId: 'dev_a',
          entityType: 'plugin_storage',
          entityId: '$kFinaMapPluginId::pl:x',
          opType: 'delete',
          payload: const {},
          hlcTimestamp: tDelete,
        ),
        DeltaOp(
          opId: 'op3',
          deviceId: 'dev_b',
          entityType: 'plugin_storage',
          entityId: '$kFinaMapPluginId::pl:x',
          opType: 'upsert',
          payload: {'value_json': '{"place_id":"x","name":"V2"}'},
          hlcTimestamp: tLaterEdit,
        ),
      ]);

      final rec = merged.entities['plugin_storage:$kFinaMapPluginId::pl:x']!;
      expect(rec.deleted, isFalse);
      expect(rec.data['value_json'], contains('V2'));
    });

    test('A4: clearEpoch ignores and prunes stale old-epoch shards from offline device',
        () async {
      final db = _openMemDb();
      final repo = FinaMapStorageRepository(
        db,
        deviceIdProvider: () async => 'device-a-full-uuid',
      );

      final c1 = FinaMapPixelCell(x: 100, y: 200, firstVisitedDay: 10);
      await repo.appendPixelCells([c1], yearOverride: 2026);
      expect((await repo.loadAllActivePixels()).length, 1);

      final nextEpoch = await repo.clearAllPixelHistory();
      expect(nextEpoch, 1);
      expect(await repo.loadAllActivePixels(), isEmpty);

      // Simulate an offline device uploading an epoch-0 shard AFTER clear.
      final staleBucket = FinaMapPixelBucket(
        deviceId: 'offline-device-b-uuid',
        epoch: 0,
        year: 2026,
        part: 0,
        frozen: true,
        zoomBase: kFinaMapBaseZoom,
        cellsEncoded: PixelGridEngine.encodeCells([
          const FinaMapPixelCell(x: 101, y: 201, firstVisitedDay: 5),
        ]),
        cellCount: 1,
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      await db.setPluginStorageValueAtomic(
        kFinaMapPluginId,
        staleBucket.storageKey,
        jsonEncode(staleBucket.toJson()),
      );

      final loadedAfterStale = await repo.loadAllActivePixels();
      expect(loadedAfterStale, isEmpty);
      expect(
        await db.getPluginStorageValue(kFinaMapPluginId, staleBucket.storageKey),
        isNull,
      );

      // New cell written under epoch 1 IS preserved.
      await repo.appendPixelCells(
        [const FinaMapPixelCell(x: 200, y: 300, firstVisitedDay: 12)],
        yearOverride: 2026,
      );
      expect((await repo.loadAllActivePixels()).length, 1);

      await db.close();
    });

    test('A5: Old LWW client compaction does NOT clobber sibling per-entity keys',
        () async {
      final db = _openMemDb();
      final gateway = _InMemoryDriveGateway();
      final clockNew = HlcClock(deviceId: 'new_client');
      final engineNew = DeltaSyncEngine(
        localStore: DriftLocalDeltaStore(db, clock: clockNew),
        gateway: gateway,
        clock: clockNew,
      );

      V2ChangelogRecorder.attachClock(clockNew);
      final repo = FinaMapStorageRepository(
        db,
        deviceIdProvider: () async => 'new-client-uuid',
      );
      await repo.savePlace(FinaMapPlace(
        placeId: 'keep_y',
        name: 'Quán Y',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));
      await repo.savePlace(FinaMapPlace(
        placeId: 'edit_x',
        name: 'Quán X v1',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));
      await engineNew.syncNow();

      // Simulate an old client that only knows full-key LWW editing `pl:edit_x`
      // and forcing compaction + deleting changelog files.
      final oldClock = HlcClock(deviceId: 'old_client');
      final baseSnap = gateway.snapshot ??
          await DriftLocalDeltaStore(db, clock: clockNew).readLocalSnapshot();
      if (baseSnap.lastHlc.isNotEmpty) {
        oldClock.receive(HlcTimestamp.parse(baseSnap.lastHlc));
      }
      final updatedSnap = baseSnap.applyOps([
        DeltaOp(
          opId: 'old_op_1',
          deviceId: 'old_client',
          entityType: 'plugin_storage',
          entityId: '$kFinaMapPluginId::pl:edit_x',
          opType: 'upsert',
          payload: {
            'plugin_id': kFinaMapPluginId,
            'storage_key': 'pl:edit_x',
            'value_json': jsonEncode(FinaMapPlace(
              placeId: 'edit_x',
              name: 'Quán X v2',
              createdAt: DateTime.utc(2026, 12, 1),
              updatedAt: DateTime.utc(2026, 12, 2),
            ).toJson()),
            'byte_size': 120,
            'updated_at': DateTime.utc(2026, 12, 2).toIso8601String(),
          },
          hlcTimestamp: oldClock.tick().serialize(),
        ),
      ]);
      await gateway.writeAtomicSnapshot(updatedSnap);
      gateway.files.clear();

      await engineNew.syncNow();
      final places = await repo.listPlaces();
      expect(places.map((p) => p.placeId).toSet(), {'keep_y', 'edit_x'});
      expect(
        places.firstWhere((p) => p.placeId == 'edit_x').name,
        'Quán X v2',
      );
      expect(
        places.firstWhere((p) => p.placeId == 'keep_y').name,
        'Quán Y',
      );

      await db.close();
    });

    test('A6: Transactional outbox writes plugin row and changelog atomically',
        () async {
      final db = _openMemDb();
      final clock = HlcClock(deviceId: 'atomic_dev');
      V2ChangelogRecorder.attachClock(clock);

      await db.setPluginStorageValueAtomic(
        kFinaMapPluginId,
        'pl:atomic_1',
        jsonEncode({'place_id': 'atomic_1', 'name': 'Test Atomic'}),
      );

      final val = await db.getPluginStorageValue(kFinaMapPluginId, 'pl:atomic_1');
      final ops = await (db.select(db.syncChangelog)
            ..where((t) => t.entityId.equals('$kFinaMapPluginId::pl:atomic_1')))
          .get();
      expect(val, isNotNull);
      expect(ops.length, 1);
      expect(ops.first.opType, 'upsert');

      await db.removePluginStorageKeyAtomic(kFinaMapPluginId, 'pl:atomic_1');
      final valAfter =
          await db.getPluginStorageValue(kFinaMapPluginId, 'pl:atomic_1');
      final allOps = await (db.select(db.syncChangelog)
            ..where((t) => t.entityId.equals('$kFinaMapPluginId::pl:atomic_1')))
          .get();
      expect(valAfter, isNull);
      expect(allOps.any((o) => o.opType == 'delete'), isTrue);

      await db.close();
    });

    test('A7: Repeated syncs are idempotent (no duplication of places or pixels)',
        () async {
      final db = _openMemDb();
      final gateway = _InMemoryDriveGateway();
      final clock = HlcClock(deviceId: 'idem_dev');
      V2ChangelogRecorder.attachClock(clock);

      final repo = FinaMapStorageRepository(
        db,
        deviceIdProvider: () async => 'idem-device-uuid',
      );
      await repo.savePlace(FinaMapPlace(
        placeId: 'p1',
        name: 'Quán 1',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ));
      await repo.appendPixelCells([
        const FinaMapPixelCell(x: 10, y: 20, firstVisitedDay: 5),
        const FinaMapPixelCell(x: 10, y: 20, firstVisitedDay: 9),
      ], yearOverride: 2026);

      final engine = DeltaSyncEngine(
        localStore: DriftLocalDeltaStore(db, clock: clock),
        gateway: gateway,
        clock: clock,
      );
      await engine.syncNow();
      await engine.syncNow();
      await engine.syncNow();

      expect((await repo.listPlaces()).length, 1);
      final pixels = await repo.loadAllActivePixels();
      expect(pixels.length, 1);
      expect(pixels.values.first.firstVisitedDay, 5);

      await db.close();
    });
  });
}

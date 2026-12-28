import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/settings.dart';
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
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  Future<List<DriveSyncFile>> listChangelogFiles() async => files.entries
      .map((e) => DriveSyncFile(
            id: e.key,
            name: e.key,
            modifiedTime: DateTime.now().toUtc(),
            content: e.value,
          ))
      .toList();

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

void main() {
  setUpAll(setupWindowsSqliteForTests);

  tearDown(() {
    FinaMapSyncPolicy.setTestOverride(null);
  });

  group('Gate B — Privacy & Backup Isolation', () {
    test('B1: Delta Sync OFF blocks upload, backfill, remote apply, and preserves remote keys during compaction',
        () async {
      final dbB = FinanceDatabase(NativeDatabase.memory());
      final gateway = _InMemoryDriveGateway();
      final clockB = HlcClock(deviceId: 'dev_b');
      V2ChangelogRecorder.attachClock(clockB);

      // Seed Drive with Device A's FinaMap data.
      final clockA = HlcClock(deviceId: 'dev_a');
      final remotePlaceJson = jsonEncode(FinaMapPlace(
        placeId: 'remote_a_place',
        name: 'From Device A',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ).toJson());
      gateway.snapshot = LedgerSnapshot.empty(now: DateTime.utc(2026, 12, 1))
          .applyOps([
        DeltaOp(
          opId: 'remote_op_a',
          deviceId: 'dev_a',
          entityType: 'plugin_storage',
          entityId: '$kFinaMapPluginId::pl:remote_a_place',
          opType: 'upsert',
          payload: {
            'plugin_id': kFinaMapPluginId,
            'storage_key': 'pl:remote_a_place',
            'value_json': remotePlaceJson,
            'byte_size': utf8.encode(remotePlaceJson).length,
            'updated_at': DateTime.utc(2026, 12, 1).toIso8601String(),
          },
          hlcTimestamp: clockA.tick().serialize(),
        ),
      ]);

      // Disable FinaMap Delta Sync on Device B.
      FinaMapSyncPolicy.setTestOverride(false);

      final repoB = FinaMapStorageRepository(
        dbB,
        deviceIdProvider: () async => 'dev-b-uuid',
      );
      await repoB.savePlace(FinaMapPlace(
        placeId: 'secret_b_place',
        name: 'Private Home',
        lat: 10.77,
        lng: 106.69,
        createdAt: DateTime.utc(2026, 12, 2),
        updatedAt: DateTime.utc(2026, 12, 2),
      ));

      // No changelog op should have been written for FinaMap.
      final opsB = await dbB.select(dbB.syncChangelog).get();
      expect(
        opsB.where((o) =>
            FinaMapSyncPolicy.isFinaMapEntity(o.entityType, o.entityId)),
        isEmpty,
      );

      // Run full sync with forced compaction on Device B (>50 changelog files triggers compaction).
      final engineB = DeltaSyncEngine(
        localStore: DriftLocalDeltaStore(dbB, clock: clockB),
        gateway: gateway,
        clock: clockB,
      );
      for (int i = 0; i < DeltaSyncEngine.compactionFileThreshold + 1; i++) {
        gateway.files['trigger_$i.json'] = jsonEncode(DeltaOp(
          opId: 'op_other_$i',
          deviceId: 'dev_a',
          entityType: 'ignore_rule',
          entityId: 'ign_$i',
          opType: 'upsert',
          payload: {
            'id': 'ign_$i',
            'package_name': 'com.test',
            'keyword_regex': 'otp',
            'hit_count': 1,
            'enabled': true,
          },
          hlcTimestamp: clockA.tick().serialize(),
        ).toJson());
      }

      await engineB.syncNow();

      // 1) Device B's secret place must NEVER appear in Drive snapshot or files.
      expect(
        gateway.snapshot!.entities
            .containsKey('plugin_storage:$kFinaMapPluginId::pl:secret_b_place'),
        isFalse,
      );
      expect(
        gateway.files.values.any((c) => c.contains('secret_b_place')),
        isFalse,
      );

      // 2) Device A's remote place must NOT be pulled down onto Device B.
      expect(
        await dbB.getPluginStorageValue(kFinaMapPluginId, 'pl:remote_a_place'),
        isNull,
      );

      // 3) Device A's remote place MUST remain intact in Drive compacted snapshot.
      expect(
        gateway.snapshot!.entities
            .containsKey('plugin_storage:$kFinaMapPluginId::pl:remote_a_place'),
        isTrue,
      );

      await dbB.close();
    });

    test('B2: finamap_device_* SharedPreferences are excluded from backup & restore',
        () async {
      SharedPreferences.setMockInitialValues({
        'finamap_device_delta_sync_enabled': false,
        'finamap_device_suggest_from_noti': true,
        'finamap_device_recording_active': true,
        kFinaMapPrefHideAmountsOnMap: true,
        kFinaMapPrefVectorTileUrl: 'https://tiles.openfreemap.org/planet/test/{z}/{x}/{y}.pbf',
        'theme': 'dark',
      });
      final prefs = await SharedPreferences.getInstance();
      final exported = exportExtraSharedPreferences(prefs);

      expect(exported.containsKey('finamap_device_delta_sync_enabled'), isFalse);
      expect(exported.containsKey('finamap_device_suggest_from_noti'), isFalse);
      expect(exported.containsKey('finamap_device_recording_active'), isFalse);
      expect(exported.containsKey(kFinaMapPrefHideAmountsOnMap), isFalse);
      expect(exported.containsKey(kFinaMapPrefVectorTileUrl), isFalse);
      expect(exported.containsKey('theme'), isTrue);

      // Verify restore also drops any injected finamap_device_* keys.
      SharedPreferences.setMockInitialValues({});
      final freshPrefs = await SharedPreferences.getInstance();
      await restoreExtraSharedPreferences(freshPrefs, {
        'finamap_device_recording_active': {'t': 'b', 'v': true},
        kFinaMapPrefHideAmountsOnMap: {'t': 'b', 'v': true},
        kFinaMapPrefVectorTileUrl: {'t': 's', 'v': 'https://example.com/{z}/{x}/{y}.pbf'},
        'theme': {'t': 's', 'v': 'light'},
      });
      expect(freshPrefs.getBool('finamap_device_recording_active'), isNull);
      expect(freshPrefs.getBool(kFinaMapPrefHideAmountsOnMap), isNull);
      expect(freshPrefs.getString(kFinaMapPrefVectorTileUrl), isNull);
      expect(freshPrefs.getString('theme'), 'light');
    });
  });
}

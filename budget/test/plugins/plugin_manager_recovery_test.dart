import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/open.dart';

Uint8List _makePluginZip({
  String id = 'demo-note',
  String version = '1.0.0',
  String body = 'v1',
}) {
  final manifest = jsonEncode({
    'id': id,
    'name': 'Demo Note',
    'version': version,
    'description': 'Offline note',
    'entry': 'index.html',
    'permissions': ['storage.own', 'theme.read'],
    'networkDomains': [],
    'author': 'Test',
  });
  final archive = Archive()
    ..addFile(ArchiveFile('manifest.json', manifest.length, utf8.encode(manifest)))
    ..addFile(ArchiveFile(
      'index.html',
      utf8.encode('<html><body>$body</body></html>').length,
      utf8.encode('<html><body>$body</body></html>'),
    ));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  setUpAll(() {
    if (Platform.isWindows) {
      final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
      if (winSqlite.existsSync()) {
        open.overrideFor(
          OperatingSystem.windows,
          () => DynamicLibrary.open(winSqlite.path),
        );
      }
    }
  });

  late FinanceDatabase db;
  late Directory tempRoot;
  late PluginManager manager;

  setUp(() async {
    db = FinanceDatabase(NativeDatabase.memory());
    tempRoot = await Directory.systemTemp.createTemp('ezwallet_plugin_mgr_');
    manager = PluginManager(db, rootDirProvider: () async => tempRoot);
  });

  tearDown(() async {
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('installs plugin, rejects duplicate version, uninstalls keeping orphan data', () async {
    final installed = await manager.installFromBytes(_makePluginZip(version: '1.0.0'));
    expect(installed.pluginId, 'demo-note');
    expect(installed.activeVersion, '1.0.0');
    expect(installed.activeVerified, isFalse);

    // Reject duplicate version overwrite.
    await expectLater(
      () => manager.installFromBytes(_makePluginZip(version: '1.0.0', body: 'tamper')),
      throwsA(
        isA<PluginInstallException>()
            .having((e) => e.code, 'code', 'VERSION_ALREADY_EXISTS'),
      ),
    );

    // Store private plugin data.
    await db.setPluginStorageValue('demo-note', 'k1', '{"hello":"world"}');

    // Uninstall keeping data.
    await manager.uninstall('demo-note', deleteData: false);
    expect(await db.getInstalledPlugin('demo-note'), isNull);
    expect(Directory(p.join(tempRoot.path, 'demo-note')).existsSync(), isFalse);

    final orphans = await db.listOrphanedPluginStorageSummaries();
    expect(orphans, hasLength(1));
    expect(orphans.single.pluginId, 'demo-note');
    expect(orphans.single.entryCount, 1);

    // User deletes orphaned storage.
    await db.clearPluginStorage('demo-note');
    expect(await db.listOrphanedPluginStorageSummaries(), isEmpty);
  });

  test('reconcile cleans first-time install crash (installing + .staging)', () async {
    final stagingDir = Directory(p.join(tempRoot.path, '.staging', 'tmp-1'));
    final partialDir = Directory(p.join(tempRoot.path, 'demo-note', '1.0.0'));
    await stagingDir.create(recursive: true);
    await partialDir.create(recursive: true);
    await File(p.join(partialDir.path, 'index.html')).writeAsString('partial');

    await db.upsertInstalledPlugin(
      const InstalledPluginsCompanion(
        pluginId: Value('demo-note'),
        name: Value('Demo'),
        activeVersion: Value('1.0.0'),
        pendingVersion: Value('1.0.0'),
        installState: Value('installing'),
        activeVerified: Value(false),
        manifestJson: Value('{}'),
        packageSha256: Value('abc'),
      ),
    );

    final report = await manager.reconcile();
    expect(report.removedStagingDirs, 1);
    expect(report.cleanedInstallingRows, 1);
    expect(await db.getInstalledPlugin('demo-note'), isNull);
    expect(stagingDir.parent.existsSync(), isFalse);
    expect(partialDir.existsSync(), isFalse);
  });

  test('reconcile resets interrupted update before commit', () async {
    await manager.installFromBytes(_makePluginZip(version: '1.0.0'));
    await manager.markLaunchVerified('demo-note');

    final orphanNewDir = Directory(p.join(tempRoot.path, 'demo-note', '1.1.0'));
    await orphanNewDir.create(recursive: true);
    await db.updateInstalledPluginFields(
      'demo-note',
      const InstalledPluginsCompanion(
        pendingVersion: Value('1.1.0'),
        installState: Value('updating'),
      ),
    );

    final report = await manager.reconcile();
    expect(report.resetUpdatingRows, 1);
    final row = await db.getInstalledPlugin('demo-note');
    expect(row!.installState, 'active');
    expect(row.activeVersion, '1.0.0');
    expect(row.pendingVersion, isNull);
    expect(orphanNewDir.existsSync(), isFalse);
  });

  test('reconcile rolls back unverified update on launch failure and cleans old version after verify', () async {
    await manager.installFromBytes(_makePluginZip(version: '1.0.0', body: 'v1'));
    await manager.markLaunchVerified('demo-note');

    // Update to 1.1.0 (not yet verified -> 1.0.0 kept on disk).
    await manager.installFromBytes(_makePluginZip(version: '1.1.0', body: 'v2'));
    expect(Directory(p.join(tempRoot.path, 'demo-note', '1.0.0')).existsSync(), isTrue);
    expect(Directory(p.join(tempRoot.path, 'demo-note', '1.1.0')).existsSync(), isTrue);

    // Explicit rollback when 1.1.0 fails to start.
    final rollbackReport = await manager.reconcile(rollbackUnverified: true);
    expect(rollbackReport.rolledBackPlugins, 1);
    var row = await db.getInstalledPlugin('demo-note');
    expect(row!.activeVersion, '1.0.0');
    expect(row.previousVersion, isNull);
    expect(row.activeVerified, isTrue);
    expect(Directory(p.join(tempRoot.path, 'demo-note', '1.1.0')).existsSync(), isFalse);

    // Update to 1.2.0 and verify -> reconcile cleans up 1.0.0.
    await manager.installFromBytes(_makePluginZip(version: '1.2.0', body: 'v3'));
    await manager.markLaunchVerified('demo-note');
    final cleanupReport = await manager.reconcile();
    expect(cleanupReport.cleanedPreviousVersions, 1);
    row = await db.getInstalledPlugin('demo-note');
    expect(row!.activeVersion, '1.2.0');
    expect(row.previousVersion, isNull);
    expect(Directory(p.join(tempRoot.path, 'demo-note', '1.0.0')).existsSync(), isFalse);
    expect(Directory(p.join(tempRoot.path, 'demo-note', '1.2.0')).existsSync(), isTrue);
  });

  test('reconcile marks missing_files on missing directory OR checksum mismatch while preserving storage', () async {
    await manager.installFromBytes(_makePluginZip(version: '1.0.0', body: 'orig'));
    await manager.markLaunchVerified('demo-note');
    await db.setPluginStorageValue('demo-note', 'note', '"keep-me"');

    // Case 1: Tampered file (checksum mismatch).
    final indexFile = File(p.join(tempRoot.path, 'demo-note', '1.0.0', 'index.html'));
    await indexFile.writeAsString('<html><body>TAMPERED</body></html>');

    var report = await manager.reconcile();
    expect(report.markedMissingFiles, 1);
    var row = await db.getInstalledPlugin('demo-note');
    expect(row!.installState, 'missing_files');
    expect(await db.getPluginStorageValue('demo-note', 'note'), '"keep-me"');

    // Allow reinstall of the exact missing version.
    await manager.installFromBytes(
      _makePluginZip(version: '1.0.0', body: 'orig'),
      allowReinstallMissing: true,
    );
    row = await db.getInstalledPlugin('demo-note');
    expect(row!.installState, 'active');

    // Case 2: Files missing entirely (e.g. DB restored on another device).
    await Directory(p.join(tempRoot.path, 'demo-note', '1.0.0')).delete(recursive: true);
    report = await manager.reconcile();
    expect(report.markedMissingFiles, 1);
    row = await db.getInstalledPlugin('demo-note');
    expect(row!.installState, 'missing_files');
    expect(await db.getPluginStorageValue('demo-note', 'note'), '"keep-me"');
  });

  test('enforces anti-exfiltration for unsigned combined network+ledger and clears receipts on uninstall', () async {
    final comboManifest = jsonEncode({
      'id': 'combo-plugin',
      'name': 'Combo',
      'version': '1.0.0',
      'entry': 'index.html',
      'permissions': ['storage.own', 'network.public', 'ledger.summary.read'],
      'networkDomains': ['api.binance.com'],
    });
    final archive = Archive()
      ..addFile(ArchiveFile('manifest.json', utf8.encode(comboManifest).length, utf8.encode(comboManifest)))
      ..addFile(ArchiveFile('index.html', utf8.encode('<html></html>').length, utf8.encode('<html></html>')));
    final comboBytes = Uint8List.fromList(ZipEncoder().encode(archive)!);

    await expectLater(
      () => manager.installFromBytes(comboBytes, isOfficialSigned: false),
      throwsA(
        isA<PluginInstallException>()
            .having((e) => e.code, 'code', 'COMBINED_NETWORK_LEDGER_FORBIDDEN'),
      ),
    );

    final installed =
        await manager.installFromBytes(comboBytes, isOfficialSigned: true);
    expect(installed.isOfficialSigned, isTrue);

    await db.insertPluginProposalReceipt(
      PluginProposalReceiptsCompanion.insert(
        pluginId: 'combo-plugin',
        idempotencyKey: 'rec-1',
        targetType: 'transaction',
        targetId: 'tx-1',
      ),
    );
    await manager.uninstall('combo-plugin', deleteData: true);
    expect(await db.getPluginProposalReceipt('combo-plugin', 'rec-1'), isNull);
  });
}

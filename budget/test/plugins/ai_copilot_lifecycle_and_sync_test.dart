import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finamap_test_helpers.dart';

InstalledPlugin _makeRow({
  bool enabled = true,
  bool isOfficialSigned = true,
  String installState = 'active',
  String kind = 'feature_module',
}) {
  final manifest = jsonEncode({
    'id': kAiCopilotPluginId,
    'name': 'AI Copilot',
    'version': '1.0.0',
    'kind': kind,
    'entry': 'module.json',
    'description': 'Test',
    'author': 'EZWallet',
    'permissions': ['storage.own', 'theme.read', 'ai.invoke'],
    'networkDomains': [],
  });
  return InstalledPlugin(
    pluginId: kAiCopilotPluginId,
    name: 'AI Copilot',
    activeVersion: '1.0.0',
    enabled: enabled,
    activeVerified: true,
    isOfficialSigned: isOfficialSigned,
    installState: installState,
    manifestJson: manifest,
    packageSha256: 'abc',
    installedAt: DateTime(2027, 1, 1),
    updatedAt: DateTime(2027, 1, 1),
  );
}

Uint8List _zipDir(Directory dir, {Set<String> exclude = const {}}) {
  final archive = Archive();
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File) continue;
    final rel = entity.path
        .substring(dir.path.length + 1)
        .replaceAll(r'\', '/');
    if (exclude.contains(rel)) continue;
    final bytes = entity.readAsBytesSync();
    archive.addFile(ArchiveFile(rel, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupWindowsSqliteForTests();
  });

  group('AiCopilotRuntime 5-state lifecycle', () {
    test('evaluates all 5 lifecycle states accurately', () async {
      final notInstalled = await AiCopilotRuntime.evaluateRow(null);
      expect(notInstalled.lifecycle, AiCopilotLifecycleState.notInstalled);
      expect(notInstalled.isTabVisible, isFalse);
      expect(notInstalled.isAvailable, isFalse);

      final unsigned = await AiCopilotRuntime.evaluateRow(
        _makeRow(isOfficialSigned: false),
      );
      expect(unsigned.lifecycle, AiCopilotLifecycleState.invalidOrIncompatible);
      expect(unsigned.isTabVisible, isFalse);

      final wrongKind = await AiCopilotRuntime.evaluateRow(
        _makeRow(kind: 'app'),
      );
      expect(wrongKind.lifecycle, AiCopilotLifecycleState.invalidOrIncompatible);

      final disabled = await AiCopilotRuntime.evaluateRow(
        _makeRow(enabled: false),
      );
      expect(disabled.lifecycle, AiCopilotLifecycleState.disabled);
      expect(disabled.isTabVisible, isFalse);

      final missing = await AiCopilotRuntime.evaluateRow(
        _makeRow(installState: 'missing_files'),
      );
      expect(missing.lifecycle, AiCopilotLifecycleState.missingFiles);
      expect(missing.isTabVisible, isTrue);
      expect(missing.isAvailable, isFalse);

      final ready = await AiCopilotRuntime.evaluateRow(_makeRow());
      expect(ready.lifecycle, AiCopilotLifecycleState.enabledReady);
      expect(ready.isTabVisible, isTrue);
      expect(ready.isAvailable, isTrue);
    });
  });

  group('PluginPackageValidator for ai-copilot', () {
    test('accepts valid plugin_samples/ai_copilot archive and rejects missing agentsFile',
        () {
      final sampleDir = Directory('plugin_samples/ai_copilot');
      expect(sampleDir.existsSync(), isTrue);

      final validZip = _zipDir(sampleDir);
      final validated = PluginPackageValidator.validateZipBytes(validZip);
      expect(validated.manifest.id, kAiCopilotPluginId);
      expect(validated.files.containsKey('default_agents.json'), isTrue);

      final missingAgentsZip =
          _zipDir(sampleDir, exclude: {'default_agents.json'});
      expect(
        () => PluginPackageValidator.validateZipBytes(missingAgentsZip),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('AiCopilotStorageRepository & Delta Sync Policy', () {
    late FinanceDatabase db;
    late AiCopilotStorageRepository repo;

    setUp(() {
      AiCopilotSyncPolicy.setTestOverride(true);
      db = FinanceDatabase(NativeDatabase.memory());
      repo = AiCopilotStorageRepository(db);
    });

    tearDown(() async {
      AiCopilotSyncPolicy.setTestOverride(null);
      await db.close();
    });

    test('CRUD for profile, agents, reports, chat sessions & messages', () async {
      // Profile
      await repo.saveProfile(
        AiFinancialProfile(
          monthlyIncomeTarget: 25000000,
          savingsRateTargetPct: 30,
          monthlySpendingCap: 15000000,
          personalRules: 'Không ăn ngoài quá 2 lần/tuần',
          updatedAt: DateTime(2027, 1, 1),
        ),
      );
      final profile = await repo.getProfile();
      expect(profile.monthlyIncomeTarget, 25000000);
      expect(profile.savingsRateTargetPct, 30);

      // Agents (6 built-in + 1 custom)
      final initialAgents = await repo.listAgents();
      expect(initialAgents.length, 6);
      final custom = await repo.saveAgent(
        AiAgentConfig(
          agentId: 'custom_coffee',
          name: 'Soi tiền cà phê',
          instructions: 'Chỉ kiểm tra chi tiêu cà phê',
          allowedModules: const ['transactions'],
          updatedAt: DateTime(2027, 1, 1),
        ),
      );
      expect((await repo.listAgents()).length, 7);
      expect(await repo.deleteCustomAgent('master_copilot'), isFalse);
      expect(await repo.deleteCustomAgent(custom.agentId), isTrue);
      expect((await repo.listAgents()).length, 6);

      // Reports (pin + delete)
      final r1 = await repo.saveReport(
        AiSavedReport(
          reportId: 'r1',
          type: 'summary',
          title: 'Báo cáo tháng 12',
          headline: 'Tốt',
          summary: 'Tiết kiệm được 25%',
          createdAt: DateTime(2027, 1, 1),
        ),
      );
      final toggled = await repo.togglePinReport(r1.reportId);
      expect(toggled?.pinned, isTrue);
      await repo.deleteReport(r1.reportId);
      expect(await repo.listReports(), isEmpty);

      // Chat sessions & messages
      final s1 = await repo.saveSession(
        AiChatSession(
          sessionId: 's1',
          agentId: 'master_copilot',
          title: 'Hỏi chi tháng 12',
          createdAt: DateTime(2027, 1, 1),
          updatedAt: DateTime(2027, 1, 1),
        ),
      );
      await repo.appendMessage(
        AiChatMessage(
          messageId: 'm1',
          sessionId: s1.sessionId,
          role: 'user',
          content: 'Tháng này tiêu bao nhiêu?',
          createdAt: DateTime(2027, 1, 1, 8, 0),
        ),
      );
      expect((await repo.listMessages(s1.sessionId)).length, 1);
      await repo.deleteSession(s1.sessionId);
      expect(await repo.listMessages(s1.sessionId), isEmpty);
      expect(await repo.listSessions(), isEmpty);
    });

    test('Delta Sync Policy blocks outbox & remote apply when disabled and preserves remote snapshot',
        () async {
      // Enabled -> writes changelog ops
      await repo.saveProfile(
        AiFinancialProfile(
          monthlyIncomeTarget: 20000000,
          updatedAt: DateTime(2027, 1, 1),
        ),
      );
      final opsWhenEnabled = await db.select(db.syncChangelog).get();
      expect(
        opsWhenEnabled.any((o) =>
            o.entityType == 'plugin_storage' &&
            o.entityId == '$kAiCopilotPluginId::$kAiCopilotKeyProfile'),
        isTrue,
      );

      // Disable -> no new outbox op and snapshot preserves previous remote entry
      AiCopilotSyncPolicy.setTestOverride(false);
      await repo.saveAgent(
        AiAgentConfig(
          agentId: 'local_only_agent',
          name: 'Local only',
          updatedAt: DateTime(2027, 1, 2),
        ),
      );
      final opsAfterDisable = await db.select(db.syncChangelog).get();
      expect(
        opsAfterDisable.any(
          (o) => o.entityId.contains('local_only_agent'),
        ),
        isFalse,
      );

      final store = DriftLocalDeltaStore(db, clock: HlcClock(deviceId: 'd1'));
      final prevRemote = LedgerSnapshot.empty().applyOps([
        DeltaOp(
          opId: 'remote_op',
          deviceId: 'd2',
          entityType: 'plugin_storage',
          entityId: '$kAiCopilotPluginId::rp:remote_1',
          opType: 'upsert',
          payload: const {
            'plugin_id': kAiCopilotPluginId,
            'storage_key': 'rp:remote_1',
            'value_json': '{"reportId":"remote_1","title":"Remote"}',
            'byte_size': 40,
          },
          hlcTimestamp: HlcClock(deviceId: 'd2').tick().serialize(),
        ),
      ]);

      final built = await store.buildCleanSnapshotFromLocal(
        HlcClock(deviceId: 'd1'),
        previousRemoteSnapshot: prevRemote,
      );
      expect(
        built.entities.containsKey(
          'plugin_storage:$kAiCopilotPluginId::rp:remote_1',
        ),
        isTrue,
      );
      expect(
        built.entities['plugin_storage:$kAiCopilotPluginId::rp:remote_1']
            ?.deleted,
        isFalse,
      );
      // Local-only agent must NOT be emitted into snapshot while sync is OFF
      expect(
        built.entities.containsKey(
          'plugin_storage:$kAiCopilotPluginId::ag:local_only_agent',
        ),
        isFalse,
      );

      // Remote apply while sync is OFF must NOT write into local DB
      await store.applyMergedSnapshot(prevRemote);
      final localRemoteRow = await db.getPluginStorageValue(
        kAiCopilotPluginId,
        'rp:remote_1',
      );
      expect(localRemoteRow, isNull);
    });

    test('ai_copilot_device_* prefs are excluded from backup JSON', () async {
      SharedPreferences.setMockInitialValues({
        kAiCopilotPrefDeltaSyncEnabled: false,
        kAiCopilotPrefDailyBriefCache: '{"cached":true}',
        'normal_user_pref': 'keep_me',
      });
      final prefs = await SharedPreferences.getInstance();
      final exported = exportExtraSharedPreferences(prefs);
      expect(exported.containsKey(kAiCopilotPrefDeltaSyncEnabled), isFalse);
      expect(exported.containsKey(kAiCopilotPrefDailyBriefCache), isFalse);
      expect(exported.containsKey('normal_user_pref'), isTrue);
    });

    test('execution mode and dismissed issues persist and sync via Delta Sync',
        () async {
      await repo.setExecutionMode(AiExecutionMode.turbo);
      expect(await repo.getExecutionMode(), AiExecutionMode.turbo);

      await repo.dismissIssue(
        kind: 'bill_dup',
        rawKey: 'youtube|79000',
        label: 'YouTube',
      );
      await repo.dismissIssue(
        kind: 'audit',
        rawKey: 'dup_tx1_tx2',
        label: 'Highlands',
      );
      expect(await repo.listDismissedRawKeys('bill_dup'), {'youtube|79000'});
      expect(await repo.listDismissedRawKeys('audit'), {'dup_tx1_tx2'});

      final ops = await db.select(db.syncChangelog).get();
      expect(
        ops.any((o) =>
            o.entityType == 'plugin_storage' &&
            o.entityId == '$kAiCopilotPluginId::$kAiCopilotKeyExecutionMode'),
        isTrue,
      );
      expect(
        ops.any((o) =>
            o.entityType == 'plugin_storage' &&
            o.entityId.contains('$kAiCopilotPluginId::di:bill_dup:')),
        isTrue,
      );

      // Simulate sync to a second device
      final srcStore =
          DriftLocalDeltaStore(db, clock: HlcClock(deviceId: 'dev_a'));
      final snapshot =
          await srcStore.buildCleanSnapshotFromLocal(HlcClock(deviceId: 'dev_a'));

      final dstDb = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() async => dstDb.close());
      final dstStore =
          DriftLocalDeltaStore(dstDb, clock: HlcClock(deviceId: 'dev_b'));
      await dstStore.applyMergedSnapshot(snapshot);

      final dstRepo = AiCopilotStorageRepository(dstDb);
      expect(await dstRepo.getExecutionMode(), AiExecutionMode.turbo);
      expect(await dstRepo.listDismissedRawKeys('bill_dup'), {'youtube|79000'});
      expect(await dstRepo.listDismissedRawKeys('audit'), {'dup_tx1_tx2'});

      // Restore removes entry
      await repo.restoreDismissedIssue(kind: 'bill_dup', rawKey: 'youtube|79000');
      expect(await repo.listDismissedRawKeys('bill_dup'), isEmpty);
    });
  });
}

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

/// Faithful replica of the pre-Phase-1 `_applyAppPrefsRecord` parser to verify
/// older app versions safely ignore the new `ginger_cat_unlocked` field.
Map<String, dynamic> _parseWithLegacyAppPrefsParser(SyncEntityRecord rec) {
  final iconId = (rec.data['active_icon_pack_id'] ?? '').toString();
  final fontId = (rec.data['active_font_pack_id'] ?? '').toString();
  final rawDecor = rec.data['active_decor_pack_ids'];
  final decorIds = rawDecor is List
      ? (rawDecor
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList()
        ..sort())
      : ((rawDecor?.toString() ?? '')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList()
        ..sort());
  return <String, dynamic>{
    kSettingActiveIconPackId: iconId,
    kSettingActiveFontPackId: fontId,
    kSettingActiveDecorPackIds: decorIds.join(','),
  };
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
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

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    tempRoot = Directory.systemTemp.createTempSync('ezwallet_ginger_sync_');
    appStateSettings = <String, dynamic>{
      'font': 'Inter',
      'fontSize': 1.0,
      'theme': 'system',
      'locale': 'System',
      'username': 'Tester',
      'selectedWalletPk': '0',
      kSettingActiveIconPackId: '',
      kSettingActiveFontPackId: '',
      kSettingActiveDecorPackIds: '',
      kSettingGingerCatUnlocked: false,
    };
    AssetPackRuntime.gingerCatUnlocked.value = false;
    AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
    AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
  });

  tearDown(() {
    AssetPackRuntime.gingerCatUnlocked.value = false;
    AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
    AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  group('Mèo GINGER Delta Sync round-trip & compatibility (mock DB only)', () {
    test('default preferences include gingerCatUnlocked = false', () async {
      final defaults = await getDefaultPreferences();
      expect(defaults.containsKey(kSettingGingerCatUnlocked), isTrue);
      expect(defaults[kSettingGingerCatUnlocked], isFalse);
    });

    test('round-trips gingerCatUnlocked and activeDecorPackPluginIds between two mock devices', () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      final storeA = DriftLocalDeltaStore(dbA, deviceId: 'mock-device-a');
      final storeB = DriftLocalDeltaStore(dbB, deviceId: 'mock-device-b');
      addTearDown(() async {
        await dbA.close();
        await dbB.close();
      });

      // Device A unlocks GINGER Cat and enables it alongside Festive Fun
      appStateSettings[kSettingGingerCatUnlocked] = true;
      appStateSettings[kSettingActiveDecorPackIds] =
          '$kPluginIdGingerCat,$kPluginIdFestiveFun';
      appStateSettings[kSettingActiveIconPackId] = kPluginIdClassicColor;
      appStateSettings[kSettingActiveFontPackId] = 'font-pack-dm-sans';

      await V2ChangelogRecorder.recordAssetPackPrefsUpsert(
        dbA,
        activeIconPackId: kPluginIdClassicColor,
        activeFontPackId: 'font-pack-dm-sans',
        activeDecorPackIds: [kPluginIdFestiveFun, kPluginIdGingerCat],
        gingerCatUnlocked: true,
        notify: false,
      );

      final clockA = HlcClock(deviceId: 'mock-device-a');
      final snapshotA = await storeA.buildCleanSnapshotFromLocal(clockA);
      final wireJson = snapshotA.toJsonString();
      final decodedOnB = LedgerSnapshot.fromJsonString(wireJson);

      final changelogRows = await dbA.select(dbA.syncChangelog).get();
      final assetPackOp = changelogRows.firstWhere(
        (r) => r.entityType == 'app_prefs' && r.entityId == 'asset_packs',
      );
      final opPayload =
          jsonDecode(assetPackOp.payloadJson) as Map<String, dynamic>;
      expect(opPayload['ginger_cat_unlocked'], isTrue);

      final rec = decodedOnB.entities['app_prefs:asset_packs'];
      expect(rec, isNotNull);
      expect(rec!.data['ginger_cat_unlocked'], isTrue);
      expect(
        rec.data['active_decor_pack_ids'],
        equals([kPluginIdGingerCat, kPluginIdFestiveFun]),
      );

      // Reset local prefs to simulate fresh Device B before applying remote snapshot
      appStateSettings[kSettingGingerCatUnlocked] = false;
      appStateSettings[kSettingActiveDecorPackIds] = '';
      appStateSettings[kSettingActiveIconPackId] = '';
      appStateSettings[kSettingActiveFontPackId] = '';
      AssetPackRuntime.gingerCatUnlocked.value = false;

      await storeB.applyMergedSnapshot(decodedOnB);

      expect(appStateSettings[kSettingGingerCatUnlocked], isTrue);
      expect(AssetPackRuntime.gingerCatUnlocked.value, isTrue);
      expect(
        appStateSettings[kSettingActiveDecorPackIds],
        equals('$kPluginIdGingerCat,$kPluginIdFestiveFun'),
      );
      expect(
        appStateSettings[kSettingActiveIconPackId],
        equals(kPluginIdClassicColor),
      );
      expect(
        appStateSettings[kSettingActiveFontPackId],
        equals('font-pack-dm-sans'),
      );
    });

    test('OLD app version safely handles NEW sync payload and NEW userSettings backup JSON', () async {
      final dbEmpty = FinanceDatabase(NativeDatabase.memory());
      final manager =
          PluginManager(dbEmpty, rootDirProvider: () async => tempRoot);
      addTearDown(() async => dbEmpty.close());

      final clock = HlcClock(deviceId: 'new-device');
      final newSnapshot = LedgerSnapshot.empty().applyOps([
        DeltaOp(
          opId: 'op-new-prefs',
          deviceId: 'new-device',
          entityType: 'app_prefs',
          entityId: 'asset_packs',
          opType: 'upsert',
          payload: const {
            'active_icon_pack_id': kPluginIdClassicColor,
            'active_font_pack_id': 'font-pack-dm-sans',
            'active_decor_pack_ids': [kPluginIdGingerCat, kPluginIdPro3d],
            'ginger_cat_unlocked': true,
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
      ]);

      final newRec = newSnapshot.entities['app_prefs:asset_packs']!;
      // Legacy parser ignores unknown `ginger_cat_unlocked` without throwing
      final legacyParsed = _parseWithLegacyAppPrefsParser(newRec);
      expect(legacyParsed[kSettingActiveIconPackId], kPluginIdClassicColor);
      expect(legacyParsed[kSettingActiveFontPackId], 'font-pack-dm-sans');
      expect(
        legacyParsed[kSettingActiveDecorPackIds],
        '$kPluginIdGingerCat,$kPluginIdPro3d',
      );

      // New userSettings JSON decoded via getUserSettings() keeps all existing keys intact
      final newUserSettings = <String, dynamic>{
        'username': 'Minh',
        'theme': 'dark',
        'locale': 'vi',
        'selectedWalletPk': 'wallet-1',
        'gingerCatUnlocked': true,
        'activeDecorPackPluginIds': '$kPluginIdGingerCat,$kPluginIdPro3d',
      };
      await sharedPreferences.setString(
        'userSettings',
        jsonEncode(newUserSettings),
      );
      final loaded = await getUserSettings();
      expect(loaded['username'], 'Minh');
      expect(loaded['theme'], 'dark');
      expect(loaded['selectedWalletPk'], 'wallet-1');
      expect(loaded['gingerCatUnlocked'], isTrue);

      // Missing plugin files on a device without decor-ginger-cat installed does not crash
      appStateSettings[kSettingActiveDecorPackIds] = kPluginIdGingerCat;
      await AssetPackRuntime.restoreFromSettings(db: dbEmpty, manager: manager);
      expect(AssetPackRuntime.activeDecorations.value, isEmpty);
    });

    test('NEW app preserves unlock flag on OLD sync payload and restores OLD backup with zero loss', () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      final store = DriftLocalDeltaStore(db, deviceId: 'mock-device-a');
      addTearDown(() async => db.close());

      // Device already unlocked GINGER Cat
      appStateSettings[kSettingGingerCatUnlocked] = true;
      AssetPackRuntime.gingerCatUnlocked.value = true;

      final oldClock = HlcClock(deviceId: 'old-device');
      final oldSnapshot = LedgerSnapshot.empty().applyOps([
        DeltaOp(
          opId: 'op-old-prefs',
          deviceId: 'old-device',
          entityType: 'app_prefs',
          entityId: 'asset_packs',
          opType: 'upsert',
          // NO `ginger_cat_unlocked` key in legacy payload
          payload: const {
            'active_icon_pack_id': kPluginIdMaterialSymbols,
            'active_font_pack_id': '',
            'active_decor_pack_ids': [kPluginIdFestiveFun],
          },
          hlcTimestamp: oldClock.tick().serialize(),
        ),
      ]);

      await store.applyMergedSnapshot(oldSnapshot);

      // Icon & decor updated cleanly, AND unlock flag was NOT revoked
      expect(appStateSettings[kSettingActiveIconPackId], kPluginIdMaterialSymbols);
      expect(appStateSettings[kSettingActiveDecorPackIds], kPluginIdFestiveFun);
      expect(appStateSettings[kSettingGingerCatUnlocked], isTrue);
      expect(AssetPackRuntime.gingerCatUnlocked.value, isTrue);

      // Explicit remote `false` also never revokes local unlock (monotonic)
      final falseSnapshot = LedgerSnapshot.empty().applyOps([
        DeltaOp(
          opId: 'op-false-prefs',
          deviceId: 'other-device',
          entityType: 'app_prefs',
          entityId: 'asset_packs',
          opType: 'upsert',
          payload: const {
            'active_icon_pack_id': '',
            'active_font_pack_id': '',
            'active_decor_pack_ids': <String>[],
            'ginger_cat_unlocked': false,
          },
          hlcTimestamp: oldClock.tick().serialize(),
        ),
      ]);
      await store.applyMergedSnapshot(falseSnapshot);
      expect(appStateSettings[kSettingGingerCatUnlocked], isTrue);
      expect(AssetPackRuntime.gingerCatUnlocked.value, isTrue);

      // Restoring an OLD backup JSON (missing new keys) preserves every old pref & extra pref
      final oldBackupSettings = <String, dynamic>{
        'username': 'LegacyUser',
        'theme': 'light',
        'locale': 'vi',
        'selectedWalletPk': 'main-wallet',
        'accentColor': '#0075DE',
        'showWalletSwitcher': true,
        'showNetWorth': false,
        'billSplitterMultiplierAmount': 1.15,
        '_ezwalletExtraPrefs': {
          'customFlag': {'t': 'b', 'v': true},
          'legacyNote': {'t': 's', 'v': 'keep-me'},
        },
      };
      final decodedBackup = Map<String, dynamic>.from(oldBackupSettings);
      final extra = decodedBackup.remove('_ezwalletExtraPrefs');
      await sharedPreferences.setString(
        'userSettings',
        jsonEncode(decodedBackup),
      );
      final restoredExtraCount =
          await restoreExtraSharedPreferences(sharedPreferences, extra);
      final merged = await getUserSettings();

      expect(restoredExtraCount, 2);
      expect(sharedPreferences.getBool('customFlag'), isTrue);
      expect(sharedPreferences.getString('legacyNote'), 'keep-me');
      expect(merged['username'], 'LegacyUser');
      expect(merged['theme'], 'light');
      expect(merged['locale'], 'vi');
      expect(merged['selectedWalletPk'], 'main-wallet');
      expect(merged['showNetWorth'], isFalse);
      expect(merged['billSplitterMultiplierAmount'], 1.15);
      // New key defaults safely to false when absent from old backup
      expect(merged[kSettingGingerCatUnlocked], isFalse);
    });
  });
}

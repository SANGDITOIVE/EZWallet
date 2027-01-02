import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/aboutPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/ginger_cat_unlock_service.dart';
import 'package:budget/v2_features/plugins/services/official_plugin_trust.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

class _FakeVerifier implements PluginSignatureVerifier {
  final bool shouldPass;
  const _FakeVerifier(this.shouldPass);

  @override
  Future<bool> verify({
    required String publicKeySpkiBase64,
    required Uint8List payloadBytes,
    required String signatureDerBase64,
  }) async =>
      shouldPass;
}

Uint8List _buildSyntheticGingerZip(String version, {String mode = 'placeholder'}) {
  final archive = Archive();
  final manifestJson = jsonEncode({
    'id': kPluginIdGingerCat,
    'name': 'Mèo GINGER',
    'version': version,
    'kind': 'icon_pack',
    'description': 'Mèo GINGER đi dạo và nghịch lời chào trên màn hình Trang chủ.',
    'author': "GINGER's Lab",
    'entry': 'pack.json',
    'permissions': const <String>[],
    'networkDomains': const <String>[],
    'pack': {
      'style': 'images',
      'assetDir': 'clips',
      'mappingFile': 'pack.json',
    },
  });
  final packJson = jsonEncode({
    'schemaVersion': 1,
    'mode': mode,
    'style': 'images',
    'clips': const <String, dynamic>{},
  });
  final manifestBytes = utf8.encode(manifestJson);
  final packBytes = utf8.encode(packJson);
  archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));
  archive.addFile(ArchiveFile('pack.json', packBytes.length, packBytes));
  final encoded = ZipEncoder().encode(archive)!;
  return Uint8List.fromList(encoded);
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

  late Directory tempRoot;
  late FinanceDatabase db;
  late PluginManager manager;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    tempRoot = Directory.systemTemp.createTempSync('ezwallet_ginger_p1_');
    db = FinanceDatabase(NativeDatabase.memory());
    manager = PluginManager(db, rootDirProvider: () async => tempRoot);

    appStateSettings['font'] = 'Inter';
    appStateSettings['fontSize'] = 1.0;
    appStateSettings['materialYou'] = false;
    appStateSettings['outlinedIcons'] = false;
    appStateSettings['hapticFeedback'] = false;
    appStateSettings[kSettingGingerCatUnlocked] = false;
    appStateSettings[kSettingActiveDecorPackIds] = '';
    appStateSettings[kSettingActiveIconPackId] = '';
    AssetPackRuntime.gingerCatUnlocked.value = false;
    AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
    AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
  });

  tearDown(() async {
    AssetPackRuntime.gingerCatUnlocked.value = false;
    AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
    AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
    await db.close();
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  group('decor-ginger-cat v1.1.0 package & catalog metadata', () {
    test('real signed .ezplugin v1.1.0 validates and matches registry.json', () {
      final zipFile = File('../plugins/packages/decor-ginger-cat-1.1.0.ezplugin');
      expect(zipFile.existsSync(), isTrue);
      final bytes = zipFile.readAsBytesSync();
      final validated = PluginPackageValidator.validateZipBytes(bytes);
      expect(validated.manifest.id, kPluginIdGingerCat);
      expect(validated.manifest.version, '1.1.0');
      expect(validated.manifest.kind, PluginKind.iconPack);
      expect(validated.manifest.permissions, isEmpty);

      final regRaw = File('../plugins/registry.json').readAsStringSync();
      final regJson = jsonDecode(regRaw) as Map<String, dynamic>;
      final plugins = (regJson['payload'] as Map<String, dynamic>)['plugins']
          as List<dynamic>;
      final entry = plugins
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['id'] == kPluginIdGingerCat);
      expect(entry['version'], '1.1.0');
      expect(entry['kind'], 'icon_pack');
      expect(
        entry['archiveSha256'],
        sha256.convert(bytes).toString().toLowerCase(),
      );
      expect(entry['packageSha256'], validated.packageSha256);
    });

    test('metadata is hidden in catalog, marked as asset pack, reuses existing cat PNG', () {
      expect(PluginCatalogMeta.isHiddenInCatalog(kPluginIdGingerCat), isTrue);
      expect(PluginCatalogMeta.isAssetPackId(kPluginIdGingerCat), isTrue);
      expect(PluginCatalogMeta.categoryOf(kPluginIdGingerCat),
          PluginStoreCategory.decor);
      expect(
        PluginCatalogMeta.previewImageUrlOf(kPluginIdGingerCat),
        endsWith('/decor-ginger-cat.webp'),
      );
      final artPath = PluginCatalogMeta.artAssetPathOf(kPluginIdGingerCat);
      expect(artPath, 'assets/images/ginger_lab_cat.png');
      expect(File(artPath!).existsSync(), isTrue);
    });

    test('decor-ginger-cat does NOT trigger hasCombinedVisualOverlays warning', () {
      expect(classifyPackRole(kPluginIdGingerCat, PluginKind.iconPack),
          AssetPackRole.gingerCat);

      AssetPackRuntime.activeDecorations.value = {
        kPluginIdGingerCat: const ActiveDecorationPackState(
          pluginId: kPluginIdGingerCat,
          name: 'Mèo GINGER',
          version: '1.0.0',
          role: AssetPackRole.gingerCat,
          versionDirPath: '.',
        ),
      };
      expect(AssetPackRuntime.hasCombinedVisualOverlays, isFalse);

      // Combined with Festive Fun -> still NO warning
      AssetPackRuntime.activeDecorations.value = {
        ...AssetPackRuntime.activeDecorations.value,
        kPluginIdFestiveFun: const ActiveDecorationPackState(
          pluginId: kPluginIdFestiveFun,
          name: 'Trang Trí Lễ Hội',
          version: '1.0.0',
          role: AssetPackRole.festive,
          versionDirPath: '.',
        ),
      };
      expect(AssetPackRuntime.hasCombinedVisualOverlays, isFalse);

      // Combined with custom category icon pack -> still NO warning if only GINGER Cat
      AssetPackRuntime.activeDecorations.value = {
        kPluginIdGingerCat: const ActiveDecorationPackState(
          pluginId: kPluginIdGingerCat,
          name: 'Mèo GINGER',
          version: '1.0.0',
          role: AssetPackRole.gingerCat,
          versionDirPath: '.',
        ),
      };
      AssetPackRuntime.activeIconPack.value = const ActiveIconPackState(
        pluginId: kPluginIdClassicColor,
        name: 'Classic Color',
        version: '1.0.0',
        style: 'images',
      );
      expect(AssetPackRuntime.hasCombinedVisualOverlays, isFalse);

      // Adding Pro 3D alongside Classic Color STILL triggers warning
      AssetPackRuntime.activeDecorations.value = {
        ...AssetPackRuntime.activeDecorations.value,
        kPluginIdPro3d: const ActiveDecorationPackState(
          pluginId: kPluginIdPro3d,
          name: 'Pro 3D',
          version: '1.0.0',
          role: AssetPackRole.pro3d,
          versionDirPath: '.',
        ),
      };
      expect(AssetPackRuntime.hasCombinedVisualOverlays, isTrue);
    });
  });

  group('ConsecutiveTapTracker & GingerLabAuthorCard 5-tap unlock', () {
    test('5 taps with < 2s gap reaches streak 5; gap >= 2s resets to 1', () {
      DateTime now = DateTime(2026, 12, 27, 12, 0, 0);
      final tracker = ConsecutiveTapTracker(
        requiredTaps: 5,
        maxGap: const Duration(seconds: 2),
        clock: () => now,
      );

      expect(tracker.recordTap(), 1);
      now = now.add(const Duration(milliseconds: 1500));
      expect(tracker.recordTap(), 2);
      now = now.add(const Duration(milliseconds: 1999));
      expect(tracker.recordTap(), 3);
      now = now.add(const Duration(milliseconds: 2000));
      expect(tracker.recordTap(), 1); // Reset at >= 2s!
      now = now.add(const Duration(milliseconds: 500));
      expect(tracker.recordTap(), 2);
      now = now.add(const Duration(milliseconds: 500));
      expect(tracker.recordTap(), 3);
      now = now.add(const Duration(milliseconds: 500));
      expect(tracker.recordTap(), 4);
      now = now.add(const Duration(milliseconds: 500));
      expect(tracker.recordTap(), 5);
    });

    testWidgets('5 fast taps unlocks once, plays light haptic, shows whisper; extra taps do not duplicate', (tester) async {
      final haptics = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments.toString());
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      DateTime now = DateTime(2026, 12, 27, 12, 0, 0);
      int unlockCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: GingerLabAuthorCard(
              containerColor: const Color(0xFFF2F2F0),
              isVi: true,
              isAndroidOverride: true,
              tapClockOverride: () => now,
              onUnlockGingerCatOverride: () async {
                unlockCalls++;
                appStateSettings[kSettingGingerCatUnlocked] = true;
                AssetPackRuntime.gingerCatUnlocked.value = true;
                return const GingerCatUnlockResult(
                  outcome: GingerCatUnlockOutcome.unlockedAndInstalled,
                );
              },
            ),
          ),
        ),
      );

      for (int i = 0; i < 4; i++) {
        await tester.tap(find.byType(GingerLabAuthorCard));
        await tester.pump(const Duration(milliseconds: 100));
        now = now.add(const Duration(milliseconds: 600));
      }
      expect(unlockCalls, 0);

      // 5th tap triggers unlock with light impact
      await tester.tap(find.byType(GingerLabAuthorCard));
      await tester.pump(const Duration(milliseconds: 200));
      expect(unlockCalls, 1);
      expect(haptics.last, 'HapticFeedbackType.lightImpact');
      expect(find.textContaining('Mèo GINGER đã sẵn sàng trên Trang chủ!'),
          findsOneWidget);

      // 5 more fast taps after unlock must NOT trigger duplicate install
      for (int i = 0; i < 5; i++) {
        now = now.add(const Duration(milliseconds: 400));
        await tester.tap(find.byType(GingerLabAuthorCard));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(unlockCalls, 1);
    });

    testWidgets('4 fast taps + 2.1s pause + 1 tap does NOT unlock', (tester) async {
      DateTime now = DateTime(2026, 12, 27, 12, 0, 0);
      int unlockCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: GingerLabAuthorCard(
              containerColor: const Color(0xFFF2F2F0),
              isVi: true,
              isAndroidOverride: true,
              tapClockOverride: () => now,
              onUnlockGingerCatOverride: () async {
                unlockCalls++;
                return const GingerCatUnlockResult(
                  outcome: GingerCatUnlockOutcome.unlockedAndInstalled,
                );
              },
            ),
          ),
        ),
      );

      for (int i = 0; i < 4; i++) {
        await tester.tap(find.byType(GingerLabAuthorCard));
        await tester.pump(const Duration(milliseconds: 100));
        now = now.add(const Duration(milliseconds: 500));
      }
      now = now.add(const Duration(milliseconds: 2100));
      await tester.tap(find.byType(GingerLabAuthorCard));
      await tester.pump(const Duration(milliseconds: 200));
      expect(unlockCalls, 0);
    });
  });

  group('GingerCatUnlockService & v1.0.0 -> v1.1.0 update flow', () {
    test('online unlock installs & activates v1.1.0; repeat call is idempotent', () async {
      final regRaw = File('../plugins/registry.json').readAsStringSync();
      final zipBytes =
          File('../plugins/packages/decor-ginger-cat-1.1.0.ezplugin')
              .readAsBytesSync();
      int downloads = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('registry.json')) {
          return http.Response.bytes(utf8.encode(regRaw), 200);
        }
        downloads++;
        return http.Response.bytes(zipBytes, 200);
      });
      final service = GingerCatUnlockService(
        manager: manager,
        registryService: PluginRegistryService(
          signatureVerifier: const _FakeVerifier(true),
          httpClient: client,
        ),
        isPlatformSupported: true,
      );

      final r1 = await service.unlockAndInstall();
      expect(r1.outcome, GingerCatUnlockOutcome.unlockedAndInstalled);
      expect(downloads, 1);
      expect(AssetPackRuntime.isGingerCatUnlocked, isTrue);
      expect(AssetPackRuntime.isGingerCatActive, isTrue);
      final row = await db.getInstalledPlugin(kPluginIdGingerCat);
      expect(row, isNotNull);
      expect(row!.activeVersion, '1.1.0');
      expect(row.activeVerified, isTrue);

      final r2 = await service.unlockAndInstall();
      expect(r2.outcome, GingerCatUnlockOutcome.alreadyInstalled);
      expect(downloads, 1);
    });

    test('offline unlock persists unlocked flag and supports later reinstall on missing_files', () async {
      final offlineService = GingerCatUnlockService(
        manager: manager,
        registryService: PluginRegistryService(
          signatureVerifier: const _FakeVerifier(true),
          httpClient: MockClient((_) async {
            throw const SocketException('No network');
          }),
        ),
        isPlatformSupported: true,
      );

      final offlineRes = await offlineService.unlockAndInstall();
      expect(offlineRes.outcome, GingerCatUnlockOutcome.unlockedOffline);
      expect(AssetPackRuntime.isGingerCatUnlocked, isTrue);
      expect(await db.getInstalledPlugin(kPluginIdGingerCat), isNull);

      // Now simulate online install & subsequent missing_files recovery
      final regRaw = File('../plugins/registry.json').readAsStringSync();
      final zipBytes =
          File('../plugins/packages/decor-ginger-cat-1.1.0.ezplugin')
              .readAsBytesSync();
      final onlineService = GingerCatUnlockService(
        manager: manager,
        registryService: PluginRegistryService(
          signatureVerifier: const _FakeVerifier(true),
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('registry.json')) {
              return http.Response.bytes(utf8.encode(regRaw), 200);
            }
            return http.Response.bytes(zipBytes, 200);
          }),
        ),
        isPlatformSupported: true,
      );
      final rOnline = await onlineService.unlockAndInstall();
      expect(rOnline.outcome, GingerCatUnlockOutcome.unlockedAndInstalled);

      // Delete files on disk -> reconcile marks missing_files -> service reinstalls cleanly
      final dirV1 = Directory(p.join(tempRoot.path, kPluginIdGingerCat, '1.1.0'));
      await dirV1.delete(recursive: true);
      final report = await manager.reconcile();
      expect(report.markedMissingFiles, 1);

      final rRecovered = await onlineService.unlockAndInstall();
      expect(rRecovered.outcome, GingerCatUnlockOutcome.unlockedAndInstalled);
      final recoveredRow = await db.getInstalledPlugin(kPluginIdGingerCat);
      expect(recoveredRow!.installState, 'active');
      expect(dirV1.existsSync(), isTrue);
    });

    test('v1.0.0 -> v1.1.0 updates atomically, reloads live state, and cleans old version dir', () async {
      final zipV10 = _buildSyntheticGingerZip('1.0.0', mode: 'placeholder');
      final zipV11 = _buildSyntheticGingerZip('1.1.0', mode: 'animated');

      final v10 = await manager.installFromBytes(zipV10, isOfficialSigned: true);
      await manager.markLaunchVerified(v10.pluginId);
      await AssetPackRuntime.toggleDecorationPack(v10, enable: true, manager: manager);
      expect(AssetPackRuntime.activeDecorations.value[kPluginIdGingerCat]?.version, '1.0.0');

      final v11 = await manager.installFromBytes(zipV11, isOfficialSigned: true);
      expect(v11.activeVersion, '1.1.0');
      expect(v11.previousVersion, '1.0.0');
      expect(v11.activeVerified, isFalse);

      await AssetPackRuntime.reloadInstalledPackIfActive(v11, manager: manager);
      expect(AssetPackRuntime.activeDecorations.value[kPluginIdGingerCat]?.version, '1.1.0');

      await manager.markLaunchVerified(v11.pluginId);
      final report = await manager.reconcile();
      expect(report.cleanedPreviousVersions, 1);
      expect(Directory(p.join(tempRoot.path, kPluginIdGingerCat, '1.0.0')).existsSync(), isFalse);
      expect(Directory(p.join(tempRoot.path, kPluginIdGingerCat, '1.1.0')).existsSync(), isTrue);
    });
  });
}

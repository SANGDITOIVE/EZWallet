import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_core/update/in_app_update_config.dart';
import 'package:budget/v2_core/update/in_app_update_controller.dart';
import 'package:budget/v2_core/update/in_app_update_dialog.dart';
import 'package:budget/v2_core/update/in_app_update_models.dart';
import 'package:budget/v2_core/update/in_app_update_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  group('RemoteAppRelease & InAppUpdateConfigStore', () {
    test('parses direct version.json manifest and compares versions', () {
      final sha = sha256.convert(utf8.encode('apk-bytes')).toString();
      final release = RemoteAppRelease.fromJson({
        'versionCode': 417,
        'versionName': '5.4.4',
        'apkUrl': 'https://example.com/ezwallet-5.4.4.apk',
        'sha256': sha.toUpperCase(),
        'changelog': '- Thêm splash intro\n- Sửa lỗi đồng bộ',
        'forceUpdate': false,
        'minSupportedVersionCode': 410,
      });

      expect(release.versionCode, 417);
      expect(release.versionName, '5.4.4');
      expect(release.sha256, sha);
      expect(release.isNewerThan(416), isTrue);
      expect(release.isNewerThan(417), isFalse);
      expect(release.isForceFor(416), isFalse);
      expect(release.isForceFor(409), isTrue);
    });

    test('parses GitHub Releases API JSON and prefers arm64 APK', () {
      final sha = sha256.convert(utf8.encode('gh-apk')).toString();
      final release = RemoteAppRelease.fromJson({
        'tag_name': 'v5.5.0+420',
        'name': 'EZwallet 5.5.0',
        'body': 'Cập nhật lớn\nsha256: $sha\nforceUpdate: true',
        'published_at': '2026-12-17T15:00:00Z',
        'assets': [
          {
            'name': 'app-armeabi-v7a-release.apk',
            'browser_download_url':
                'https://github.com/u/repo/releases/download/v5.5.0+420/app-v7.apk',
          },
          {
            'name': 'app-arm64-v8a-release.apk',
            'browser_download_url':
                'https://github.com/u/repo/releases/download/v5.5.0+420/app-arm64.apk',
          },
        ],
      });

      expect(release.versionCode, 420);
      expect(release.versionName, '5.5.0');
      expect(
        release.apkUrl,
        'https://github.com/u/repo/releases/download/v5.5.0+420/app-arm64.apk',
      );
      expect(release.sha256, sha);
      expect(release.forceUpdate, isTrue);
    });

    test('rejects invalid manifest fields cleanly', () {
      expect(
        () => RemoteAppRelease.fromJson({
          'versionCode': 0,
          'apkUrl': 'https://example.com/a.apk',
        }),
        throwsFormatException,
      );
      expect(
        () => RemoteAppRelease.fromJson({
          'versionCode': 417,
          'apkUrl': 'ftp://example.com/a.apk',
        }),
        throwsFormatException,
      );
      expect(
        () => RemoteAppRelease.fromJson({
          'versionCode': 417,
          'apkUrl': 'https://example.com/a.apk',
          'sha256': 'not-a-sha',
        }),
        throwsFormatException,
      );
    });

    test('normalizes GitHub repository URLs to latest releases API', () {
      expect(
        InAppUpdateConfigStore.normalizeUpdateSourceUrl(
          'https://github.com/myuser/ezwallet',
        ),
        'https://api.github.com/repos/myuser/ezwallet/releases/latest',
      );
      expect(
        InAppUpdateConfigStore.normalizeUpdateSourceUrl(
          'https://github.com/myuser/ezwallet/releases',
        ),
        'https://api.github.com/repos/myuser/ezwallet/releases/latest',
      );
      expect(
        InAppUpdateConfigStore.normalizeUpdateSourceUrl(
          'https://cdn.example.com/ezwallet/version.json',
        ),
        'https://cdn.example.com/ezwallet/version.json',
      );
    });
  });

  group('InAppUpdateService download & checksum verification', () {
    test('downloads APK atomically, verifies SHA-256, reuses cache, cleans old files',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ezwallet_upd_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final oldFile = File('${tempDir.path}/ezwallet-update-415.apk');
      await oldFile.writeAsString('stale-apk');

      final payloadBytes = utf8.encode('fake-signed-apk-binary-content-v417');
      final validSha = sha256.convert(payloadBytes).toString();
      var downloadCalls = 0;

      final service = InAppUpdateService(
        clientFactory: () => MockClient.streaming((request, bodyStream) async {
          downloadCalls++;
          return http.StreamedResponse(
            Stream.value(payloadBytes),
            200,
            contentLength: payloadBytes.length,
          );
        }),
      );

      final release = RemoteAppRelease(
        versionCode: 417,
        versionName: '5.4.4',
        apkUrl: 'https://example.com/ezwallet-417.apk',
        sha256: validSha,
      );

      var lastReceived = 0;
      final savedPath = await service.downloadApk(
        release,
        updatesDirectory: tempDir,
        onProgress: (received, total) {
          lastReceived = received;
        },
      );

      expect(downloadCalls, 1);
      expect(lastReceived, payloadBytes.length);
      expect(await File(savedPath).exists(), isTrue);
      expect(await oldFile.exists(), isFalse);

      // Second call reuses verified cached APK without re-downloading.
      final cachedPath = await service.downloadApk(
        release,
        updatesDirectory: tempDir,
      );
      expect(cachedPath, savedPath);
      expect(downloadCalls, 1);

      // Mismatched SHA-256 throws and never leaves broken APK behind.
      final tamperedRelease = RemoteAppRelease(
        versionCode: 418,
        versionName: '5.4.5',
        apkUrl: 'https://example.com/ezwallet-418.apk',
        sha256: '0' * 64,
      );
      await expectLater(
        () => service.downloadApk(
          tamperedRelease,
          updatesDirectory: tempDir,
        ),
        throwsFormatException,
      );
      expect(
        await File('${tempDir.path}/ezwallet-update-418.apk').exists(),
        isFalse,
      );
      expect(
        await File('${tempDir.path}/ezwallet-update-418.apk.part').exists(),
        isFalse,
      );
    });
  });

  group('InAppUpdateController & InAppUpdateDialog flow', () {
    test('checks update, handles needs_permission -> resume auto install', () async {
      SharedPreferences.setMockInitialValues({
        'v2_in_app_update_manifest_url': 'https://example.com/version.json',
      });
      final prefs = await SharedPreferences.getInstance();

      final tempDir = await Directory.systemTemp.createTemp('ezwallet_ctrl_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final apkBytes = utf8.encode('valid-apk-payload');
      final apkSha = sha256.convert(apkBytes).toString();
      var allowUnknownApps = false;
      var installIntentCalls = 0;

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(InAppUpdateService.channel, (call) async {
        switch (call.method) {
          case 'getInstalledVersion':
            return <String, Object>{
              'versionCode': 416,
              'versionName': '5.4.3',
            };
          case 'canRequestPackageInstalls':
            return allowUnknownApps;
          case 'installApk':
            if (!allowUnknownApps) {
              return <String, Object>{'status': 'needs_permission'};
            }
            installIntentCalls++;
            return <String, Object>{'status': 'launched'};
          default:
            return true;
        }
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(InAppUpdateService.channel, null);
      });

      final service = _TestUpdatesDirService(
        updatesDir: tempDir,
        clientFactory: () => MockClient.streaming((request, _) async {
          if (request.url.path.endsWith('/releases/latest')) {
            final jsonBody = utf8.encode(jsonEncode({
              'tag_name': 'v5.4.4+417',
              'body': 'sha256: $apkSha\nBổ sung in-app update',
              'assets': [
                {
                  'name': 'ezwallet-5.4.4+417.apk',
                  'browser_download_url': 'https://example.com/ezwallet-417.apk',
                },
              ],
            }));
            return http.StreamedResponse(Stream.value(jsonBody), 200);
          }
          if (request.url.path.endsWith('version.json')) {
            final jsonBody = utf8.encode(jsonEncode({
              'versionCode': 417,
              'versionName': '5.4.4',
              'apkUrl': 'https://example.com/ezwallet-417.apk',
              'sha256': apkSha,
              'changelog': 'Bổ sung in-app update',
            }));
            return http.StreamedResponse(Stream.value(jsonBody), 200);
          }
          return http.StreamedResponse(
            Stream.value(apkBytes),
            200,
            contentLength: apkBytes.length,
          );
        }),
      );

      final controller = InAppUpdateController(service, prefs: prefs);
      final hasUpdate = await controller.checkForUpdates(silent: true);
      expect(hasUpdate, isTrue);
      expect(controller.state.phase, UpdatePhase.available);

      // Permission denied initially -> enters needsPermission
      await controller.downloadAndInstall();
      expect(controller.state.phase, UpdatePhase.needsPermission);
      expect(installIntentCalls, 0);

      // User enables permission in Android settings and returns to app
      allowUnknownApps = true;
      await controller.syncPermissionStateOnResume();
      expect(installIntentCalls, 1);
      expect(controller.state.phase, UpdatePhase.readyToInstall);
    });

    testWidgets('InAppUpdateDialog renders without overflow on small phones',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final controller = InAppUpdateController(
        InAppUpdateService(),
        prefs: prefs,
      );
      controller.state = const InAppUpdateState(
        phase: UpdatePhase.available,
        installedVersion: InstalledAppVersion(
          versionCode: 416,
          versionName: '5.4.3',
        ),
        availableRelease: RemoteAppRelease(
          versionCode: 417,
          versionName: '5.4.4',
          apkUrl: 'https://example.com/ezwallet-417.apk',
          changelog: '- Cải thiện giao diện\n- Tự cập nhật giữ nguyên dữ liệu',
        ),
        manifestUrl: 'https://example.com/version.json',
      );

      for (final size in const [Size(320, 700), Size(360, 780)]) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              inAppUpdateControllerProvider.overrideWith((_) => controller),
            ],
            child: MaterialApp(
              theme: V2Theme.light(),
              home: const Scaffold(
                body: InAppUpdateDialog(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Có bản cập nhật mới'), findsOneWidget);
        expect(find.text('Cập nhật ngay'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}

class _TestUpdatesDirService extends InAppUpdateService {
  final Directory updatesDir;

  _TestUpdatesDirService({
    required this.updatesDir,
    super.clientFactory,
  });

  @override
  Future<Directory> getDefaultUpdatesDirectory() async => updatesDir;
}

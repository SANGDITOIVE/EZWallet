import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _buildZip(Map<String, List<int>> files, {Map<String, int>? modes}) {
  final archive = Archive();
  for (final entry in files.entries) {
    final data = Uint8List.fromList(entry.value);
    final file = ArchiveFile(entry.key, data.length, data);
    if (modes != null && modes.containsKey(entry.key)) {
      file.mode = modes[entry.key]!;
    }
    archive.addFile(file);
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

Map<String, List<int>> _validFiles({
  String id = 'test-plugin',
  String version = '1.0.0',
  String entry = 'index.html',
  List<String> permissions = const ['storage.own', 'theme.read'],
  List<String> networkDomains = const [],
}) {
  final manifest = jsonEncode({
    'id': id,
    'name': 'Test Plugin',
    'version': version,
    'description': 'Offline test',
    'entry': entry,
    'permissions': permissions,
    'networkDomains': networkDomains,
    'author': 'Tester',
  });
  return {
    'manifest.json': utf8.encode(manifest),
    entry: utf8.encode('<!doctype html><html><body>ok</body></html>'),
  };
}

void main() {
  group('PluginPackageValidator', () {
    test('accepts bundled offline_sandbox_demo.ezplugin', () {
      final zipFile = File('assets/plugins/offline_sandbox_demo.ezplugin');
      expect(zipFile.existsSync(), isTrue);
      final bytes = zipFile.readAsBytesSync();
      final pkg = PluginPackageValidator.validateZipBytes(bytes);

      expect(pkg.manifest.id, 'offline-sandbox-demo');
      expect(pkg.manifest.version, '1.2.0');
      expect(pkg.manifest.entry, 'index.html');
      expect(
        pkg.manifest.permissions,
        containsAll([
          'storage.own',
          'theme.read',
          'ledger.summary.read',
          'ledger.transactions.read',
          'ledger.draft.create',
          'ai.invoke',
        ]),
      );
      expect(pkg.manifest.networkDomains, isEmpty);
      expect(pkg.packageSha256, hasLength(64));
    });

    test('accepts valid archive with deterministic sha256', () {
      final zip = _buildZip(_validFiles());
      final pkg1 = PluginPackageValidator.validateZipBytes(zip);
      final pkg2 = PluginPackageValidator.validateZipBytes(zip);
      expect(pkg1.packageSha256, pkg2.packageSha256);
    });

    test('rejects Zip Slip traversal paths', () {
      for (final badPath in [
        '../evil.txt',
        'sub/../../evil.txt',
        '/etc/passwd',
        r'sub\..\..\evil.txt',
        'C:/Windows/win.ini',
      ]) {
        final files = _validFiles()..[badPath] = utf8.encode('bad');
        expect(
          () => PluginPackageValidator.validateZipBytes(_buildZip(files)),
          throwsA(
            isA<PluginValidationException>()
                .having((e) => e.code, 'code', 'ZIP_SLIP_DETECTED'),
          ),
          reason: 'Should reject $badPath',
        );
      }
    });

    test('rejects symlink entries', () {
      final files = _validFiles()..['link.txt'] = utf8.encode('target');
      final zip = _buildZip(files, modes: {'link.txt': 0xA1FF});
      expect(
        () => PluginPackageValidator.validateZipBytes(zip),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'SYMLINK_FORBIDDEN'),
        ),
      );
    });

    test('rejects archive exceeding 50 files', () {
      final files = _validFiles();
      for (int i = 0; i < 50; i++) {
        files['f$i.txt'] = utf8.encode('x');
      }
      expect(
        () => PluginPackageValidator.validateZipBytes(_buildZip(files)),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'TOO_MANY_FILES'),
        ),
      );
    });

    test('rejects single file exceeding 2 MB', () {
      final files = _validFiles()
        ..['big.bin'] = Uint8List(kMaxPluginSingleFileBytes + 1);
      expect(
        () => PluginPackageValidator.validateZipBytes(_buildZip(files)),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'FILE_TOO_LARGE'),
        ),
      );
    });

    test('rejects raw archive exceeding 5 MB', () {
      final oversized = Uint8List(kMaxPluginArchiveBytes + 1);
      expect(
        () => PluginPackageValidator.validateZipBytes(oversized),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'ARCHIVE_TOO_LARGE'),
        ),
      );
    });

    test('accepts Phase 1 crypto_price_tracker plugin package', () {
      final zipFile =
          File('../plugins/packages/crypto-price-tracker-1.2.1.ezplugin');
      expect(zipFile.existsSync(), isTrue);
      final bytes = zipFile.readAsBytesSync();
      final pkg = PluginPackageValidator.validateZipBytes(bytes);

      expect(pkg.manifest.id, 'crypto-price-tracker');
      expect(pkg.manifest.version, '1.2.1');
      expect(pkg.manifest.hasNetworkAccess, isTrue);
      expect(
        pkg.manifest.permissions,
        containsAll(['storage.own', 'theme.read', 'network.public']),
      );
      expect(
        pkg.manifest.networkDomains,
        containsAll(['api.binance.com', 'api.coingecko.com']),
      );
    });

    test('accepts all 8 new hybrid official plugins and matching art assets', () {
      const expected = <String>[
        'split-bill-group',
        'compound-fire-planner',
        'impulse-buy-blocker',
        'loan-installment-lab',
        'vn-salary-tax-calc',
        'financial-health-wrapped',
        'vehicle-utility-tracker',
        'gold-savings-vault',
      ];
      for (final id in expected) {
        final expectedVersion =
            (id == 'split-bill-group' || id == 'vn-salary-tax-calc')
                ? '1.1.0'
                : '1.0.1';
        final zipFile = File('../plugins/packages/$id-$expectedVersion.ezplugin');
        expect(zipFile.existsSync(), isTrue, reason: 'Missing package for $id');
        final pkg =
            PluginPackageValidator.validateZipBytes(zipFile.readAsBytesSync());
        expect(pkg.manifest.id, id);
        expect(pkg.manifest.version, expectedVersion);
        expect(pkg.files.containsKey('art.webp'), isTrue,
            reason: 'Missing embedded art.webp in $id');
        expect(File('assets/plugins/art/$id.webp').existsSync(), isTrue,
            reason: 'Missing native store art asset for $id');
      }
      expect(
        File('assets/plugins/art/crypto-price-tracker.webp').existsSync(),
        isTrue,
      );
      final elasticFile =
          File('../plugins/packages/elastic-income-jars-1.0.0.ezplugin');
      expect(elasticFile.existsSync(), isTrue);
      final elasticPkg =
          PluginPackageValidator.validateZipBytes(elasticFile.readAsBytesSync());
      expect(elasticPkg.manifest.id, 'elastic-income-jars');
      expect(elasticPkg.manifest.version, '1.0.0');
      expect(
        File('assets/plugins/art/elastic-income-jars.webp').existsSync(),
        isTrue,
      );
    });

    test('provides concise usage guides for all official plugins and 16:9 banners', () {
      const allIds = <String>[
        'split-bill-group',
        'compound-fire-planner',
        'impulse-buy-blocker',
        'loan-installment-lab',
        'vn-salary-tax-calc',
        'financial-health-wrapped',
        'vehicle-utility-tracker',
        'gold-savings-vault',
        'crypto-price-tracker',
        'offline-sandbox-demo',
        'fina-map',
        'ai-copilot',
        'unknown-custom-plugin',
      ];
      for (final id in allIds) {
        final guide = PluginCatalogMeta.guideFor(id, pluginName: id);
        expect(guide.intro.trim(), isNotEmpty, reason: 'Empty intro for $id');
        expect(
          guide.intro.toLowerCase().contains('mục đích'),
          isFalse,
          reason: 'Intro for $id should not contain label "Mục đích"',
        );
        expect(guide.steps.length, greaterThanOrEqualTo(3),
            reason: 'Expected >=3 steps for $id');
      }

      for (final id in const ['fina-map', 'ai-copilot']) {
        final artPath = PluginCatalogMeta.artAssetPathOf(id);
        expect(artPath, isNotNull, reason: 'Missing art path for $id');
        expect(
          File(artPath!).existsSync(),
          isTrue,
          reason: 'Missing bundled art asset $artPath',
        );
        final previewUrl = PluginCatalogMeta.previewImageUrlOf(id);
        expect(previewUrl, isNotNull, reason: 'Missing preview URL for $id');
        expect(previewUrl!, endsWith('/$id.webp'));
        expect(
          File('../plugins/previews/$id.webp').existsSync(),
          isTrue,
          reason: 'Missing GitHub preview asset for $id',
        );
        expect(
          PluginCatalogMeta.isAssetPackId(id),
          isFalse,
          reason: '$id is a feature_module, not an asset pack',
        );
      }

      for (final name in [
        'v6_plugin_banner_light.mp4',
        'v6_plugin_banner_light_poster.webp',
        'v6_plugin_banner_dark.mp4',
        'v6_plugin_banner_dark_poster.webp',
      ]) {
        expect(
          File('assets/onboarding/media/$name').existsSync(),
          isTrue,
          reason: 'Missing banner asset $name',
        );
      }
    });

    test('validates Phase 1 network permissions and domain allowlist rules', () {
      final p2Pkg = PluginPackageValidator.validateZipBytes(
        _buildZip(_validFiles(
          permissions: [
            'storage.own',
            'theme.read',
            'ledger.summary.read',
            'ledger.transactions.read',
            'ledger.draft.create',
            'ai.invoke',
          ],
        )),
      );
      expect(p2Pkg.manifest.hasLedgerReadAccess, isTrue);
      expect(p2Pkg.manifest.hasLedgerDraftAccess, isTrue);
      expect(p2Pkg.manifest.hasAiAccess, isTrue);
      expect(p2Pkg.manifest.combinesNetworkAndLedgerRead, isFalse);

      final badPerm = _buildZip(_validFiles(permissions: ['transactions.read']));
      expect(
        () => PluginPackageValidator.validateZipBytes(badPerm),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'UNSUPPORTED_PERMISSION'),
        ),
      );

      final missingNetPerm =
          _buildZip(_validFiles(networkDomains: ['api.binance.com']));
      expect(
        () => PluginPackageValidator.validateZipBytes(missingNetPerm),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'NETWORK_PERMISSION_REQUIRED'),
        ),
      );

      final emptyNetDomains = _buildZip(
        _validFiles(permissions: ['storage.own', 'network.public']),
      );
      expect(
        () => PluginPackageValidator.validateZipBytes(emptyNetDomains),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'EMPTY_NETWORK_DOMAINS'),
        ),
      );

      for (final badDomain in [
        'localhost',
        '127.0.0.1',
        '192.168.1.1',
        '*.binance.com',
        'router.local',
        'internal.lan',
        'https://api.binance.com',
        'api.binance.com:8443',
      ]) {
        final bad = _buildZip(
          _validFiles(
            permissions: ['storage.own', 'network.public'],
            networkDomains: [badDomain],
          ),
        );
        expect(
          () => PluginPackageValidator.validateZipBytes(bad),
          throwsA(
            isA<PluginValidationException>()
                .having((e) => e.code, 'code', 'INVALID_NETWORK_DOMAIN'),
          ),
          reason: 'Should reject domain: $badDomain',
        );
      }

      final tooMany = _buildZip(
        _validFiles(
          permissions: ['storage.own', 'network.public'],
          networkDomains: [
            'a.example.com',
            'b.example.com',
            'c.example.com',
            'd.example.com',
            'e.example.com',
            'f.example.com',
          ],
        ),
      );
      expect(
        () => PluginPackageValidator.validateZipBytes(tooMany),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'TOO_MANY_NETWORK_DOMAINS'),
        ),
      );
    });

    test('rejects invalid pluginId, version, and entry path', () {
      expect(
        () => PluginPackageValidator.validateZipBytes(
          _buildZip(_validFiles(id: 'Bad_ID!')),
        ),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'INVALID_PLUGIN_ID'),
        ),
      );
      expect(
        () => PluginPackageValidator.validateZipBytes(
          _buildZip(_validFiles(version: '1.0')),
        ),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'INVALID_VERSION'),
        ),
      );
      expect(
        () => PluginPackageValidator.validateZipBytes(
          _buildZip(_validFiles(entry: 'app.js')),
        ),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'INVALID_ENTRY'),
        ),
      );
    });
  });
}

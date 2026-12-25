import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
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
      expect(pkg.manifest.version, '1.0.0');
      expect(pkg.manifest.entry, 'index.html');
      expect(pkg.manifest.permissions, containsAll(['storage.own', 'theme.read']));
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

    test('rejects unsupported permissions and non-empty networkDomains in Phase 0', () {
      final badPerm = _buildZip(_validFiles(permissions: ['transactions.read']));
      expect(
        () => PluginPackageValidator.validateZipBytes(badPerm),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'UNSUPPORTED_PERMISSION'),
        ),
      );

      final badNet = _buildZip(_validFiles(networkDomains: ['example.com']));
      expect(
        () => PluginPackageValidator.validateZipBytes(badNet),
        throwsA(
          isA<PluginValidationException>()
              .having((e) => e.code, 'code', 'NETWORK_NOT_ALLOWED_IN_PHASE0'),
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

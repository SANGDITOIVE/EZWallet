import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/official_plugin_trust.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeVerifier implements PluginSignatureVerifier {
  final bool shouldPass;
  final List<String> verifiedPayloads = [];

  _FakeVerifier(this.shouldPass);

  @override
  Future<bool> verify({
    required String publicKeySpkiBase64,
    required Uint8List payloadBytes,
    required String signatureDerBase64,
  }) async {
    verifiedPayloads.add(utf8.decode(payloadBytes));
    return shouldPass;
  }
}

void main() {
  group('PluginRegistryService', () {
    late String realRegistryJson;
    late Uint8List realCryptoZip;

    setUpAll(() {
      realRegistryJson =
          File('../plugins/registry.json').readAsStringSync();
      final decoded = jsonDecode(realRegistryJson) as Map<String, dynamic>;
      final plugins = (decoded['payload'] as Map<String, dynamic>)['plugins']
          as List<dynamic>;
      final crypto = plugins
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['id'] == 'crypto-price-tracker');
      final fileName = Uri.parse(crypto['downloadUrl'] as String).pathSegments.last;
      realCryptoZip = File('../plugins/packages/$fileName').readAsBytesSync();
    });

    test('fetches and verifies real generated registry.json structure', () async {
      final verifier = _FakeVerifier(true);
      final client = MockClient((req) async {
        return http.Response.bytes(
          utf8.encode(realRegistryJson),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final service = PluginRegistryService(
        signatureVerifier: verifier,
        httpClient: client,
      );

      final reg = await service.fetchVerifiedRegistry();
      expect(reg.schemaVersion, 1);
      expect(reg.plugins.length, greaterThanOrEqualTo(2));
      expect(
        reg.plugins.any((e) => e.id == 'crypto-price-tracker'),
        isTrue,
      );
      expect(
        reg.plugins.any(
          (e) => e.id == 'ai-copilot' && e.kind == PluginKind.featureModule,
        ),
        isTrue,
      );
      expect(verifier.verifiedPayloads, hasLength(1));
    });

    test('rejects registry when signature verification fails', () async {
      final service = PluginRegistryService(
        signatureVerifier: _FakeVerifier(false),
        httpClient: MockClient(
          (_) async => http.Response.bytes(utf8.encode(realRegistryJson), 200),
        ),
      );
      await expectLater(
        service.fetchVerifiedRegistry,
        throwsA(
          isA<PluginRegistryException>()
              .having((e) => e.code, 'code', 'INVALID_REGISTRY_SIGNATURE'),
        ),
      );
    });

    test('verifies downloaded crypto package archiveSha256 + packageSha256 + signature', () async {
      final verifier = _FakeVerifier(true);
      final service = PluginRegistryService(
        signatureVerifier: verifier,
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('registry.json')) {
            return http.Response.bytes(utf8.encode(realRegistryJson), 200);
          }
          return http.Response.bytes(realCryptoZip, 200);
        }),
      );

      final reg = await service.fetchVerifiedRegistry();
      final crypto = reg.plugins.firstWhere((e) => e.id == 'crypto-price-tracker');
      final bytes = await service.downloadAndVerifyPlugin(crypto);
      expect(bytes.length, realCryptoZip.length);
      expect(verifier.verifiedPayloads, hasLength(2));
    });

    test('rejects tampered archive bytes and untrusted download URLs', () async {
      final service = PluginRegistryService(
        signatureVerifier: _FakeVerifier(true),
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('registry.json')) {
            return http.Response.bytes(utf8.encode(realRegistryJson), 200);
          }
          final tampered = Uint8List.fromList(realCryptoZip);
          tampered[0] ^= 0xFF;
          return http.Response.bytes(tampered, 200);
        }),
      );

      final reg = await service.fetchVerifiedRegistry();
      final crypto = reg.plugins.firstWhere((e) => e.id == 'crypto-price-tracker');
      await expectLater(
        () => service.downloadAndVerifyPlugin(crypto),
        throwsA(
          isA<PluginRegistryException>()
              .having((e) => e.code, 'code', 'ARCHIVE_SHA256_MISMATCH'),
        ),
      );

      expect(
        PluginRegistryService.isAllowedOfficialDownloadUrl(
          'https://raw.githubusercontent.com/SANGDITOIVE/EZWallet/main/plugins/packages/crypto-price-tracker-1.0.0.ezplugin',
        ),
        isTrue,
      );
      expect(
        PluginRegistryService.isAllowedOfficialDownloadUrl(
          'https://evil.example.com/SANGDITOIVE/EZWallet/main/plugins/p.ezplugin',
        ),
        isFalse,
      );
      expect(
        PluginRegistryService.isAllowedOfficialDownloadUrl(
          'http://raw.githubusercontent.com/SANGDITOIVE/EZWallet/main/p.ezplugin',
        ),
        isFalse,
      );
    });

    test('detects permission and domain escalation on updates', () {
      const installed = PluginManifest(
        id: 'crypto-price-tracker',
        name: 'Crypto',
        version: '1.0.0',
        description: '',
        entry: 'index.html',
        permissions: ['storage.own', 'theme.read'],
        networkDomains: [],
        author: 'EZWallet Official',
      );
      const candidate = OfficialPluginEntry(
        id: 'crypto-price-tracker',
        name: 'Crypto',
        version: '1.1.0',
        description: '',
        author: 'EZWallet Official',
        reviewedAt: '2026-12-25',
        permissions: ['network.public', 'storage.own', 'theme.read'],
        networkDomains: ['api.binance.com'],
        downloadUrl:
            'https://raw.githubusercontent.com/SANGDITOIVE/EZWallet/main/plugins/packages/crypto-price-tracker-1.1.0.ezplugin',
        archiveSha256: 'abc',
        packageSha256: 'def',
        sizeBytes: 100,
        signature: 'sig',
      );
      final diff = PluginRegistryService.computeEscalation(installed, candidate);
      expect(diff.hasEscalation, isTrue);
      expect(diff.addedPermissions, ['network.public']);
      expect(diff.addedDomains, ['api.binance.com']);
    });

    test('canonicalJsonEncode sorts keys recursively and matches compact JSON', () {
      final out = canonicalJsonEncode({
        'z': [2, {'b': true, 'a': 'xin chào'}],
        'a': 1,
      });
      expect(out, '{"a":1,"z":[2,{"a":"xin chào","b":true}]}');
    });
  });
}

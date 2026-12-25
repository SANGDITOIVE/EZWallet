import 'dart:convert';
import 'dart:typed_data';

import 'package:budget/v2_features/plugins/services/plugin_host_channel.dart';

const String kOfficialPluginRegistryUrl =
    'https://raw.githubusercontent.com/SANGDITOIVE/EZWallet/main/plugins/registry.json';

/// Pinned ECDSA P-256 (SPKI DER Base64) public key for verifying official
/// EZWallet plugin registries and release entries.
const String kOfficialPluginSigningPublicKeySpkiBase64 =
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEtt8JbZfakEIRLOFvNav1QH3GSgAXHO9fMmC+IaCdIIzh/kLzXdIy6Wx1mCclmWQ+Bc8jHC0wI7IMEQAcyaEi6g==';

/// Canonical JSON encoder matching Python:
/// `json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=False)`
///
/// Avoid floating-point numbers in signed registry payloads to guarantee exact
/// cross-language byte parity.
String canonicalJsonEncode(Object? value) {
  final buffer = StringBuffer();
  _writeCanonicalJson(value, buffer);
  return buffer.toString();
}

void _writeCanonicalJson(Object? value, StringBuffer buffer) {
  if (value == null || value is bool || value is num || value is String) {
    buffer.write(jsonEncode(value));
    return;
  }
  if (value is List) {
    buffer.write('[');
    for (int i = 0; i < value.length; i++) {
      if (i > 0) buffer.write(',');
      _writeCanonicalJson(value[i], buffer);
    }
    buffer.write(']');
    return;
  }
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    buffer.write('{');
    for (int i = 0; i < keys.length; i++) {
      if (i > 0) buffer.write(',');
      final key = keys[i];
      buffer.write(jsonEncode(key));
      buffer.write(':');
      _writeCanonicalJson(value[key], buffer);
    }
    buffer.write('}');
    return;
  }
  throw ArgumentError('Unsupported value type in canonical JSON: ${value.runtimeType}');
}

/// Builds the exact UTF-8 signing payload string verified for each official
/// plugin release entry (mirrors `sign_official_plugins.py`).
String buildReleaseSigningPayload({
  required String id,
  required String version,
  required String archiveSha256,
  required String packageSha256,
  required List<String> permissions,
  required List<String> networkDomains,
}) {
  final sortedPerms = (permissions
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList()
        ..sort())
      .join(',');
  final sortedDomains = (networkDomains
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList()
        ..sort())
      .join(',');
  return 'v1|release|$id|$version|$archiveSha256|$packageSha256|$sortedPerms|$sortedDomains';
}

abstract class PluginSignatureVerifier {
  Future<bool> verify({
    required String publicKeySpkiBase64,
    required Uint8List payloadBytes,
    required String signatureDerBase64,
  });
}

class AndroidHostSignatureVerifier implements PluginSignatureVerifier {
  const AndroidHostSignatureVerifier();

  @override
  Future<bool> verify({
    required String publicKeySpkiBase64,
    required Uint8List payloadBytes,
    required String signatureDerBase64,
  }) {
    return PluginHostChannel.verifyEcdsaP256(
      publicKeySpkiBase64: publicKeySpkiBase64,
      payloadBytes: payloadBytes,
      signatureDerBase64: signatureDerBase64,
    );
  }
}

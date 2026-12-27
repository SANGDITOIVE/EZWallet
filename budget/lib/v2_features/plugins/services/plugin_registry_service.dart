import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/official_plugin_trust.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

const int kMaxRegistryBytes = 256 * 1024; // 256 KB
const Duration kRegistryTimeout = Duration(seconds: 10);
const Duration kPackageDownloadTimeout = Duration(seconds: 20);

class PluginRegistryException implements Exception {
  final String code;
  final String message;

  const PluginRegistryException(this.code, this.message);

  @override
  String toString() => 'PluginRegistryException($code): $message';
}

class OfficialPluginEntry {
  final String id;
  final String name;
  final String version;
  final String description;
  final String author;
  final String reviewedAt;
  final List<String> permissions;
  final List<String> networkDomains;
  final String downloadUrl;
  final String archiveSha256;
  final String packageSha256;
  final int sizeBytes;
  final String signature;
  final PluginKind kind;

  const OfficialPluginEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.author,
    required this.reviewedAt,
    required this.permissions,
    required this.networkDomains,
    required this.downloadUrl,
    required this.archiveSha256,
    required this.packageSha256,
    required this.sizeBytes,
    required this.signature,
    this.kind = PluginKind.app,
  });

  bool get hasNetworkAccess =>
      permissions.contains('network.public') && networkDomains.isNotEmpty;

  bool get hasLedgerReadAccess =>
      permissions.contains('ledger.summary.read') ||
      permissions.contains('ledger.transactions.read');

  bool get hasLedgerDraftAccess => permissions.contains('ledger.draft.create');

  bool get hasAiAccess => permissions.contains('ai.invoke');

  bool get combinesNetworkAndLedgerRead =>
      hasNetworkAccess && hasLedgerReadAccess;

  factory OfficialPluginEntry.fromJson(Map<String, dynamic> json) {
    final id = _str(json, 'id');
    final version = _str(json, 'version');
    if (!PluginManifest.pluginIdPattern.hasMatch(id) ||
        !PluginManifest.semverPattern.hasMatch(version)) {
      throw PluginRegistryException(
        'INVALID_REGISTRY_ENTRY',
        'Mục plugin không hợp lệ trong danh mục: $id@$version',
      );
    }
    final permsRaw = json['permissions'];
    final domainsRaw = json['networkDomains'];
    final perms = (permsRaw is List ? permsRaw : const [])
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList()
      ..sort();
    final domains = (domainsRaw is List ? domainsRaw : const [])
        .whereType<String>()
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList()
      ..sort();

    return OfficialPluginEntry(
      id: id,
      name: _str(json, 'name'),
      version: version,
      description: json['description'] is String ? json['description'] as String : '',
      author: json['author'] is String ? json['author'] as String : 'EZWallet Official',
      reviewedAt: json['reviewedAt'] is String ? json['reviewedAt'] as String : '',
      permissions: List.unmodifiable(perms),
      networkDomains: List.unmodifiable(domains),
      downloadUrl: _str(json, 'downloadUrl'),
      archiveSha256: _str(json, 'archiveSha256').toLowerCase(),
      packageSha256: _str(json, 'packageSha256').toLowerCase(),
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      signature: _str(json, 'signature'),
      kind: PluginKind.fromWire(json['kind'] as String?),
    );
  }

  static String _str(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v is! String || v.trim().isEmpty) {
      throw PluginRegistryException(
        'INVALID_REGISTRY_ENTRY',
        'Thiếu trường "$key" trong danh mục plugin.',
      );
    }
    return v.trim();
  }
}

class RevokedPluginEntry {
  final String pluginId;

  /// Null or empty means all versions of [pluginId] are revoked.
  final String? version;
  final String reason;

  const RevokedPluginEntry({
    required this.pluginId,
    this.version,
    required this.reason,
  });

  bool matches(String id, String installedVersion) {
    if (pluginId != id) return false;
    if (version == null || version!.isEmpty) return true;
    return version == installedVersion;
  }

  factory RevokedPluginEntry.fromJson(Object? raw) {
    if (raw is String) {
      final parts = raw.split('@');
      return RevokedPluginEntry(
        pluginId: parts[0].trim(),
        version: parts.length > 1 ? parts[1].trim() : null,
        reason: 'Plugin đã bị thu hồi bởi EZWallet vì lý do an toàn.',
      );
    }
    if (raw is Map<String, dynamic>) {
      final id = (raw['pluginId'] as String? ?? raw['id'] as String? ?? '').trim();
      final ver = (raw['version'] as String?)?.trim();
      final reason = (raw['reason'] as String?)?.trim() ??
          'Plugin đã bị thu hồi bởi EZWallet vì lý do an toàn.';
      return RevokedPluginEntry(
        pluginId: id,
        version: (ver == null || ver.isEmpty) ? null : ver,
        reason: reason,
      );
    }
    throw const PluginRegistryException(
      'INVALID_REVOCATION_ENTRY',
      'Mục thu hồi plugin không hợp lệ.',
    );
  }
}

class OfficialPluginRegistry {
  final int schemaVersion;
  final String generatedAt;
  final List<RevokedPluginEntry> revokedPlugins;
  final List<OfficialPluginEntry> plugins;

  const OfficialPluginRegistry({
    required this.schemaVersion,
    required this.generatedAt,
    required this.revokedPlugins,
    required this.plugins,
  });

  RevokedPluginEntry? findRevocation(String pluginId, String version) {
    for (final r in revokedPlugins) {
      if (r.matches(pluginId, version)) return r;
    }
    return null;
  }
}

class PermissionEscalationDiff {
  final List<String> addedPermissions;
  final List<String> addedDomains;

  const PermissionEscalationDiff({
    required this.addedPermissions,
    required this.addedDomains,
  });

  bool get hasEscalation =>
      addedPermissions.isNotEmpty || addedDomains.isNotEmpty;
}

class PluginRegistryService {
  final String registryUrl;
  final String publicKeySpkiBase64;
  final PluginSignatureVerifier signatureVerifier;
  final http.Client _httpClient;

  PluginRegistryService({
    this.registryUrl = kOfficialPluginRegistryUrl,
    this.publicKeySpkiBase64 = kOfficialPluginSigningPublicKeySpkiBase64,
    PluginSignatureVerifier? signatureVerifier,
    http.Client? httpClient,
  })  : signatureVerifier =
            signatureVerifier ?? const AndroidHostSignatureVerifier(),
        _httpClient = httpClient ?? http.Client();

  Future<OfficialPluginRegistry> fetchVerifiedRegistry() async {
    final uri = Uri.tryParse(registryUrl);
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      throw const PluginRegistryException(
        'INVALID_REGISTRY_URL',
        'Địa chỉ danh mục plugin phải sử dụng HTTPS.',
      );
    }

    final Uint8List rawBytes = await _downloadWithCap(
      uri,
      maxBytes: kMaxRegistryBytes,
      timeout: kRegistryTimeout,
    );

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(rawBytes));
    } catch (e) {
      throw PluginRegistryException(
        'INVALID_REGISTRY_JSON',
        'Danh mục plugin không phải JSON hợp lệ: $e',
      );
    }

    if (decoded is! Map<String, dynamic> ||
        decoded['payload'] is! Map<String, dynamic> ||
        decoded['signature'] is! String) {
      throw const PluginRegistryException(
        'INVALID_REGISTRY_SCHEMA',
        'Danh mục plugin thiếu payload hoặc chữ ký số.',
      );
    }

    final payload = decoded['payload'] as Map<String, dynamic>;
    final signature = (decoded['signature'] as String).trim();
    final canonicalBytes = Uint8List.fromList(
      utf8.encode(canonicalJsonEncode(payload)),
    );

    final bool sigOk = await signatureVerifier.verify(
      publicKeySpkiBase64: publicKeySpkiBase64,
      payloadBytes: canonicalBytes,
      signatureDerBase64: signature,
    );
    if (!sigOk) {
      throw const PluginRegistryException(
        'INVALID_REGISTRY_SIGNATURE',
        'Chữ ký số của danh mục plugin chính thức không hợp lệ. Đã chặn tải xuống.',
      );
    }

    final schemaVersion = (payload['schemaVersion'] as num?)?.toInt() ?? 0;
    if (schemaVersion != 1) {
      throw PluginRegistryException(
        'UNSUPPORTED_REGISTRY_SCHEMA',
        'Phiên bản danh mục plugin ($schemaVersion) không được hỗ trợ.',
      );
    }

    final generatedAt =
        payload['generatedAt'] is String ? payload['generatedAt'] as String : '';

    final revokedRaw = payload['revokedPlugins'];
    final List<RevokedPluginEntry> revoked = [];
    if (revokedRaw is List) {
      for (final item in revokedRaw) {
        revoked.add(RevokedPluginEntry.fromJson(item));
      }
    }

    final pluginsRaw = payload['plugins'];
    final List<OfficialPluginEntry> plugins = [];
    if (pluginsRaw is List) {
      for (final item in pluginsRaw) {
        if (item is! Map<String, dynamic>) {
          throw const PluginRegistryException(
            'INVALID_REGISTRY_ENTRY',
            'Mục plugin trong danh mục phải là JSON object.',
          );
        }
        plugins.add(OfficialPluginEntry.fromJson(item));
      }
    }

    return OfficialPluginRegistry(
      schemaVersion: schemaVersion,
      generatedAt: generatedAt,
      revokedPlugins: List.unmodifiable(revoked),
      plugins: List.unmodifiable(plugins),
    );
  }

  /// Downloads an official `.ezplugin` archive and strictly verifies:
  /// 1. Download URL belongs to the official EZWallet GitHub repo over HTTPS
  /// 2. Archive size cap (5 MB) & exact `archiveSha256`
  /// 3. Full ZIP + manifest validation via [PluginPackageValidator]
  /// 4. Exact match of `id`, `version`, `packageSha256`, `permissions`, `networkDomains`
  /// 5. Official ECDSA P-256 release signature
  Future<Uint8List> downloadAndVerifyPlugin(OfficialPluginEntry entry) async {
    if (!isAllowedOfficialDownloadUrl(entry.downloadUrl)) {
      throw PluginRegistryException(
        'UNTRUSTED_DOWNLOAD_URL',
        'Nguồn tải plugin không thuộc kho chính thức EZWallet: ${entry.downloadUrl}',
      );
    }

    final uri = Uri.parse(entry.downloadUrl);
    final bytes = await _downloadWithCap(
      uri,
      maxBytes: kMaxPluginArchiveBytes,
      timeout: kPackageDownloadTimeout,
    );

    final actualArchiveSha = sha256.convert(bytes).toString().toLowerCase();
    if (actualArchiveSha != entry.archiveSha256) {
      throw const PluginRegistryException(
        'ARCHIVE_SHA256_MISMATCH',
        'Mã kiểm tra SHA-256 của gói tải về không khớp với danh mục đã ký.',
      );
    }

    final validated = PluginPackageValidator.validateZipBytes(bytes);
    final manifest = validated.manifest;

    final manifestPerms = manifest.permissions.toList()..sort();
    final manifestDomains = manifest.networkDomains.toList()..sort();
    final entryPerms = entry.permissions.toList()..sort();
    final entryDomains = entry.networkDomains.toList()..sort();

    if (manifest.id != entry.id ||
        manifest.version != entry.version ||
        validated.packageSha256.toLowerCase() != entry.packageSha256 ||
        !_listEquals(manifestPerms, entryPerms) ||
        !_listEquals(manifestDomains, entryDomains)) {
      throw const PluginRegistryException(
        'MANIFEST_MISMATCH',
        'Nội dung gói plugin không khớp với metadata đã ký trong danh mục.',
      );
    }

    final signingPayload = buildReleaseSigningPayload(
      id: entry.id,
      version: entry.version,
      archiveSha256: entry.archiveSha256,
      packageSha256: entry.packageSha256,
      permissions: entry.permissions,
      networkDomains: entry.networkDomains,
    );
    final bool sigOk = await signatureVerifier.verify(
      publicKeySpkiBase64: publicKeySpkiBase64,
      payloadBytes: Uint8List.fromList(utf8.encode(signingPayload)),
      signatureDerBase64: entry.signature,
    );
    if (!sigOk) {
      throw const PluginRegistryException(
        'INVALID_PACKAGE_SIGNATURE',
        'Chữ ký số của gói plugin không hợp lệ. Đã hủy cài đặt.',
      );
    }

    return bytes;
  }

  static bool isAllowedOfficialDownloadUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443)) {
      return false;
    }
    final host = uri.host.toLowerCase();
    final path = uri.path;
    final isOfficialRaw = host == 'raw.githubusercontent.com' &&
        path.startsWith('/SANGDITOIVE/EZWallet/');
    final isOfficialRelease =
        host == 'github.com' && path.startsWith('/SANGDITOIVE/EZWallet/');
    return isOfficialRaw || isOfficialRelease;
  }

  static PermissionEscalationDiff computeEscalation(
    PluginManifest? installed,
    OfficialPluginEntry candidate,
  ) {
    if (installed == null) {
      return const PermissionEscalationDiff(
        addedPermissions: [],
        addedDomains: [],
      );
    }
    final oldPerms = installed.permissions.toSet();
    final oldDomains = installed.networkDomains.map((d) => d.toLowerCase()).toSet();

    final addedPerms = candidate.permissions
        .where((p) => !oldPerms.contains(p))
        .toList()
      ..sort();
    final addedDomains = candidate.networkDomains
        .map((d) => d.toLowerCase())
        .where((d) => !oldDomains.contains(d))
        .toList()
      ..sort();

    return PermissionEscalationDiff(
      addedPermissions: addedPerms,
      addedDomains: addedDomains,
    );
  }

  /// Compares two strict semver strings (`MAJOR.MINOR.PATCH`).
  static int compareSemver(String a, String b) {
    final pa = a.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final pb = b.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    for (int i = 0; i < 3; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  Future<Uint8List> _downloadWithCap(
    Uri uri, {
    required int maxBytes,
    required Duration timeout,
  }) async {
    final request = http.Request('GET', uri);
    request.followRedirects = false;
    request.headers['User-Agent'] = 'EZWallet-PluginRegistry/1.0';
    final http.StreamedResponse response;
    try {
      response = await _httpClient.send(request).timeout(timeout);
    } on TimeoutException {
      throw const PluginRegistryException(
        'TIMEOUT',
        'Hết thời gian kết nối tới kho plugin chính thức.',
      );
    } catch (e) {
      throw PluginRegistryException(
        'NETWORK_ERROR',
        'Không thể tải dữ liệu từ kho plugin: $e',
      );
    }

    if (response.statusCode != 200) {
      throw PluginRegistryException(
        'HTTP_${response.statusCode}',
        'Máy chủ trả về mã lỗi HTTP ${response.statusCode}.',
      );
    }

    final builder = BytesBuilder(copy: false);
    int total = 0;
    try {
      await for (final chunk in response.stream.timeout(timeout)) {
        total += chunk.length;
        if (total > maxBytes) {
          throw PluginRegistryException(
            'DOWNLOAD_TOO_LARGE',
            'Dung lượng tải về vượt quá giới hạn $maxBytes bytes.',
          );
        }
        builder.add(chunk);
      }
    } on TimeoutException {
      throw const PluginRegistryException(
        'TIMEOUT',
        'Quá trình tải dữ liệu bị quá thời gian chờ.',
      );
    }
    return builder.takeBytes();
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

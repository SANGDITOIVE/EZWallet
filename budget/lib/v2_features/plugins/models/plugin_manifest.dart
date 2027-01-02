import 'dart:convert';

class PluginValidationException implements Exception {
  final String code;
  final String message;

  const PluginValidationException(this.code, this.message);

  @override
  String toString() => 'PluginValidationException($code): $message';
}

enum PluginKind {
  app('app'),
  iconPack('icon_pack'),
  fontPack('font_pack'),
  featureModule('feature_module');

  const PluginKind(this.wireValue);
  final String wireValue;

  static PluginKind fromWire(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'icon_pack':
        return PluginKind.iconPack;
      case 'font_pack':
        return PluginKind.fontPack;
      case 'feature_module':
        return PluginKind.featureModule;
      default:
        return PluginKind.app;
    }
  }
}

/// Strictly validated manifest for EZWallet plugins (app, icon_pack, font_pack).
/// Rules mirror `PluginPaths.kt` on Android.
class PluginManifest {
  static final RegExp pluginIdPattern =
      RegExp(r'^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$');
  static final RegExp semverPattern = RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+$');
  static final RegExp fqdnPattern = RegExp(
    r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$',
  );
  static final RegExp ipv4Pattern = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

  static const int maxNetworkDomains = 5;

  static const Set<String> phase0AllowedPermissions = {
    'storage.own',
    'theme.read',
  };

  static const Set<String> phase1AllowedPermissions = {
    'storage.own',
    'theme.read',
    'network.public',
  };

  static const Set<String> phase2AllowedPermissions = {
    'storage.own',
    'theme.read',
    'network.public',
    'ledger.summary.read',
    'ledger.transactions.read',
    'ledger.draft.create',
    'ai.invoke',
    'ocr.receipt.read',
    'location.foreground',
    'location.session',
    'location.background',
  };

  static const List<String> _blockedDomainSuffixes = [
    '.local',
    '.internal',
    '.lan',
    '.home',
    '.arpa',
    '.localhost',
  ];

  final String id;
  final String name;
  final String version;
  final String description;
  final String entry;
  final List<String> permissions;
  final List<String> networkDomains;
  final String author;
  final PluginKind kind;
  final Map<String, dynamic> pack;

  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.entry,
    required this.permissions,
    required this.networkDomains,
    required this.author,
    this.kind = PluginKind.app,
    this.pack = const <String, dynamic>{},
  });

  bool get isAssetPack =>
      kind == PluginKind.iconPack || kind == PluginKind.fontPack;

  bool get isFeatureModule => kind == PluginKind.featureModule;

  bool get hasLocationAccess =>
      permissions.contains('location.foreground') ||
      permissions.contains('location.session') ||
      permissions.contains('location.background');

  bool get hasOcrReceiptAccess => permissions.contains('ocr.receipt.read');

  bool get requiresOfficialSignature =>
      isFeatureModule || hasLocationAccess || hasOcrReceiptAccess;

  bool get hasNetworkAccess =>
      permissions.contains('network.public') && networkDomains.isNotEmpty;

  bool get hasLedgerReadAccess =>
      permissions.contains('ledger.summary.read') ||
      permissions.contains('ledger.transactions.read');

  bool get hasLedgerDraftAccess => permissions.contains('ledger.draft.create');

  bool get hasAiAccess => permissions.contains('ai.invoke');

  bool get combinesNetworkAndLedgerRead =>
      hasNetworkAccess && hasLedgerReadAccess;

  factory PluginManifest.fromJsonString(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (e) {
      throw PluginValidationException(
        'INVALID_MANIFEST_JSON',
        'manifest.json không phải JSON hợp lệ: $e',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const PluginValidationException(
        'INVALID_MANIFEST_SCHEMA',
        'manifest.json phải là JSON object.',
      );
    }
    return PluginManifest.fromJson(decoded);
  }

  factory PluginManifest.fromJson(Map<String, dynamic> json) {
    final id = _requireString(json, 'id').trim();
    if (!pluginIdPattern.hasMatch(id)) {
      throw PluginValidationException(
        'INVALID_PLUGIN_ID',
        'pluginId không hợp lệ ($id). Chỉ cho phép chữ thường, số và dấu gạch ngang (3–50 ký tự).',
      );
    }

    final version = _requireString(json, 'version').trim();
    if (!semverPattern.hasMatch(version)) {
      throw PluginValidationException(
        'INVALID_VERSION',
        'version không hợp lệ ($version). Cần định dạng MAJOR.MINOR.PATCH.',
      );
    }

    final name = _requireString(json, 'name').trim();
    if (name.length > 80) {
      throw const PluginValidationException(
        'INVALID_NAME',
        'Tên plugin không được vượt quá 80 ký tự.',
      );
    }

    final kind = PluginKind.fromWire(json['kind'] as String?);
    final rawEntry = json['entry'];
    final String entry;
    if (kind == PluginKind.app) {
      entry = normalizeEntryPath(_requireString(json, 'entry').trim());
      if (!entry.toLowerCase().endsWith('.html')) {
        throw PluginValidationException(
          'INVALID_ENTRY',
          'Tệp khởi chạy (entry) phải có đuôi .html ($entry).',
        );
      }
    } else if (kind == PluginKind.featureModule) {
      if (rawEntry is String && rawEntry.trim().isNotEmpty) {
        entry = normalizeEntryPath(rawEntry.trim());
      } else {
        entry = 'module.json';
      }
    } else if (rawEntry is String && rawEntry.trim().isNotEmpty) {
      entry = normalizeEntryPath(rawEntry.trim());
    } else {
      entry = 'pack.json';
    }

    final rawPack = json['pack'];
    final Map<String, dynamic> pack =
        rawPack is Map ? Map<String, dynamic>.from(rawPack) : const {};

    final rawDescription = json['description'];
    final description = rawDescription is String ? rawDescription.trim() : '';

    final rawAuthor = json['author'];
    final author = rawAuthor is String ? rawAuthor.trim() : '';

    final rawPerms = json['permissions'];
    final List<String> permissions = [];
    if (rawPerms != null) {
      if (rawPerms is! List) {
        throw const PluginValidationException(
          'INVALID_PERMISSIONS',
          'Trường permissions phải là danh sách chuỗi.',
        );
      }
      for (final p in rawPerms) {
        if (p is! String) {
          throw const PluginValidationException(
            'INVALID_PERMISSIONS',
            'Mỗi quyền trong permissions phải là chuỗi.',
          );
        }
        final trimmed = p.trim();
        if (!phase2AllowedPermissions.contains(trimmed)) {
          throw PluginValidationException(
            'UNSUPPORTED_PERMISSION',
            'Quyền "$trimmed" không được hỗ trợ.',
          );
        }
        if (!permissions.contains(trimmed)) {
          permissions.add(trimmed);
        }
      }
    }

    final rawDomains = json['networkDomains'];
    final List<String> networkDomains = [];
    if (rawDomains != null) {
      if (rawDomains is! List) {
        throw const PluginValidationException(
          'INVALID_NETWORK_DOMAINS',
          'Trường networkDomains phải là danh sách chuỗi.',
        );
      }
      for (final d in rawDomains) {
        if (d is! String) {
          throw const PluginValidationException(
            'INVALID_NETWORK_DOMAINS',
            'Mỗi phần tử trong networkDomains phải là chuỗi.',
          );
        }
        final normalized = d.trim().toLowerCase();
        if (normalized.isEmpty) continue;
        validatePublicDomain(normalized);
        if (!networkDomains.contains(normalized)) {
          networkDomains.add(normalized);
        }
      }
    }

    if (networkDomains.length > maxNetworkDomains) {
      throw PluginValidationException(
        'TOO_MANY_NETWORK_DOMAINS',
        'Số lượng tên miền tối đa là $maxNetworkDomains (nhận được ${networkDomains.length}).',
      );
    }

    final hasNetworkPerm = permissions.contains('network.public');
    if (networkDomains.isNotEmpty && !hasNetworkPerm) {
      throw const PluginValidationException(
        'NETWORK_PERMISSION_REQUIRED',
        'Plugin khai báo networkDomains phải kèm quyền "network.public".',
      );
    }
    if (hasNetworkPerm && networkDomains.isEmpty) {
      throw const PluginValidationException(
        'EMPTY_NETWORK_DOMAINS',
        'Plugin xin quyền "network.public" phải khai báo ít nhất 1 tên miền trong networkDomains.',
      );
    }

    return PluginManifest(
      id: id,
      name: name,
      version: version,
      description: description,
      entry: entry,
      permissions: List.unmodifiable(permissions),
      networkDomains: List.unmodifiable(networkDomains),
      author: author,
      kind: kind,
      pack: Map.unmodifiable(pack),
    );
  }

  /// Validates that [domain] is a concrete public FQDN (no scheme, path, port,
  /// wildcard, IP literal, localhost, or private/internal suffixes).
  static String validatePublicDomain(String rawDomain) {
    final domain = rawDomain.trim().toLowerCase();
    if (domain.isEmpty ||
        domain.length > 253 ||
        domain.contains('*') ||
        domain.contains('/') ||
        domain.contains(':') ||
        domain.contains(' ') ||
        domain == 'localhost' ||
        ipv4Pattern.hasMatch(domain) ||
        !fqdnPattern.hasMatch(domain)) {
      throw PluginValidationException(
        'INVALID_NETWORK_DOMAIN',
        'Tên miền "$rawDomain" không hợp lệ (chỉ chấp nhận tên miền công khai cụ thể).',
      );
    }
    for (final suffix in _blockedDomainSuffixes) {
      if (domain.endsWith(suffix)) {
        throw PluginValidationException(
          'INVALID_NETWORK_DOMAIN',
          'Không cho phép tên miền nội bộ/cục bộ: "$rawDomain".',
        );
      }
    }
    // Reject all-numeric TLD (e.g. malformed IPv4 like 999.999.999.999).
    final lastLabel = domain.split('.').last;
    if (RegExp(r'^\d+$').hasMatch(lastLabel)) {
      throw PluginValidationException(
        'INVALID_NETWORK_DOMAIN',
        'Tên miền không được là địa chỉ IP: "$rawDomain".',
      );
    }
    return domain;
  }

  static String normalizeEntryPath(String rawPath) {
    if (rawPath.isEmpty ||
        rawPath.startsWith('/') ||
        rawPath.startsWith(r'\') ||
        rawPath.contains(r'\') ||
        rawPath.contains('\u0000')) {
      throw PluginValidationException(
        'INVALID_ENTRY',
        'Đường dẫn entry không hợp lệ: $rawPath',
      );
    }
    for (int i = 0; i < rawPath.length; i++) {
      if (rawPath.codeUnitAt(i) < 0x20) {
        throw PluginValidationException(
          'INVALID_ENTRY',
          'Đường dẫn entry chứa ký tự điều khiển: $rawPath',
        );
      }
    }
    final segments = rawPath.split('/');
    for (final seg in segments) {
      if (seg.isEmpty || seg == '.' || seg == '..') {
        throw PluginValidationException(
          'INVALID_ENTRY',
          'Đường dẫn entry không được chứa ".", ".." hoặc dấu "/" kép: $rawPath',
        );
      }
    }
    return segments.join('/');
  }

  static String _requireString(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is! String || val.trim().isEmpty) {
      throw PluginValidationException(
        'MISSING_FIELD',
        'Thiếu hoặc sai kiểu trường bắt buộc "$key" trong manifest.json.',
      );
    }
    return val;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'version': version,
        'description': description,
        'entry': entry,
        'permissions': permissions,
        'networkDomains': networkDomains,
        'author': author,
        if (kind != PluginKind.app) 'kind': kind.wireValue,
        if (pack.isNotEmpty) 'pack': pack,
      };

  String toJsonString() => jsonEncode(toJson());
}

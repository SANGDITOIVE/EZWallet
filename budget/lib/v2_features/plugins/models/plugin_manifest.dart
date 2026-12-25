import 'dart:convert';

class PluginValidationException implements Exception {
  final String code;
  final String message;

  const PluginValidationException(this.code, this.message);

  @override
  String toString() => 'PluginValidationException($code): $message';
}

/// Strictly validated manifest for Phase 0 offline non-financial plugins.
/// Rules mirror `PluginPaths.kt` on Android.
class PluginManifest {
  static final RegExp pluginIdPattern = RegExp(r'^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$');
  static final RegExp semverPattern = RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+$');

  static const Set<String> phase0AllowedPermissions = {
    'storage.own',
    'theme.read',
  };

  final String id;
  final String name;
  final String version;
  final String description;
  final String entry;
  final List<String> permissions;
  final List<String> networkDomains;
  final String author;

  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.entry,
    required this.permissions,
    required this.networkDomains,
    required this.author,
  });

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

    final entry = normalizeEntryPath(_requireString(json, 'entry').trim());
    if (!entry.toLowerCase().endsWith('.html')) {
      throw PluginValidationException(
        'INVALID_ENTRY',
        'Tệp khởi chạy (entry) phải có đuôi .html ($entry).',
      );
    }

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
        if (!phase0AllowedPermissions.contains(trimmed)) {
          throw PluginValidationException(
            'UNSUPPORTED_PERMISSION',
            'Quyền "$trimmed" không được hỗ trợ trong Giai đoạn 0 (chỉ cho phép storage.own, theme.read).',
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
        final trimmed = d.trim();
        if (trimmed.isNotEmpty) {
          networkDomains.add(trimmed);
        }
      }
    }
    if (networkDomains.isNotEmpty) {
      throw const PluginValidationException(
        'NETWORK_NOT_ALLOWED_IN_PHASE0',
        'Plugin Giai đoạn 0 phải hoàn toàn offline (networkDomains phải rỗng).',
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
    );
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
      };

  String toJsonString() => jsonEncode(toJson());
}

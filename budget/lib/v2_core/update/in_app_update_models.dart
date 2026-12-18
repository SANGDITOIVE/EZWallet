import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';

enum UpdatePhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  needsPermission,
  installing,
  error,
}

enum ApkInstallStatus {
  launched,
  needsPermission,
  fileNotFound,
  unsupported,
  error,
}

class ApkInstallResult {
  final ApkInstallStatus status;
  final String? message;

  const ApkInstallResult({
    required this.status,
    this.message,
  });

  factory ApkInstallResult.fromPlatformMap(Map<Object?, Object?>? raw) {
    final statusRaw = raw?['status']?.toString() ?? 'error';
    final message = raw?['message']?.toString();
    switch (statusRaw) {
      case 'launched':
        return const ApkInstallResult(status: ApkInstallStatus.launched);
      case 'needs_permission':
        return const ApkInstallResult(status: ApkInstallStatus.needsPermission);
      case 'file_not_found':
        return ApkInstallResult(
          status: ApkInstallStatus.fileNotFound,
          message: message,
        );
      default:
        return ApkInstallResult(
          status: ApkInstallStatus.error,
          message: message,
        );
    }
  }
}

class InstalledAppVersion {
  final int versionCode;
  final String versionName;

  const InstalledAppVersion({
    required this.versionCode,
    required this.versionName,
  });

  String get displayLabel {
    if (versionName.isEmpty && versionCode <= 0) {
      return 'v2.common.unknown'.tr();
    }
    if (versionName.isEmpty) return 'build $versionCode';
    if (versionCode <= 0) return 'v$versionName';
    return 'v$versionName ($versionCode)';
  }
}

class RemoteAppRelease {
  final int versionCode;
  final String versionName;
  final String apkUrl;
  final String? sha256;
  final String changelog;
  final bool forceUpdate;
  final int? minSupportedVersionCode;
  final String? publishedAt;

  const RemoteAppRelease({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    this.sha256,
    this.changelog = '',
    this.forceUpdate = false,
    this.minSupportedVersionCode,
    this.publishedAt,
  });

  bool isNewerThan(int currentVersionCode) => versionCode > currentVersionCode;

  bool isForceFor(int currentVersionCode) {
    if (forceUpdate) return true;
    final minCode = minSupportedVersionCode;
    return minCode != null && currentVersionCode < minCode;
  }

  String get displayVersion => 'v$versionName ($versionCode)';

  /// Supports both:
  /// 1) Direct manifest JSON:
  ///    `{ "versionCode": 417, "versionName": "5.4.4", "apkUrl": "https://...", "sha256": "...", "changelog": "...", "forceUpdate": false }`
  /// 2) GitHub Releases API JSON (`/repos/{owner}/{repo}/releases/latest`)
  factory RemoteAppRelease.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('tag_name') && json['assets'] is List) {
      return _fromGithubReleaseJson(json);
    }

    final versionCode = _parseInt(
      json['versionCode'] ?? json['buildNumber'] ?? json['version_code'],
    );
    if (versionCode == null || versionCode <= 0) {
      throw FormatException(
        'v2.update.error_manifest_version_code'.tr(),
      );
    }

    final versionName = (json['versionName'] ??
            json['version_name'] ??
            json['version'] ??
            '$versionCode')
        .toString()
        .trim();

    final apkUrl =
        (json['apkUrl'] ?? json['apk_url'] ?? json['downloadUrl'] ?? '')
            .toString()
            .trim();
    _validateHttpUrl(apkUrl);

    final rawSha = (json['sha256'] ?? json['apkSha256'] ?? '').toString().trim();
    final sha256 = _normalizeSha256OrNull(rawSha);
    if (rawSha.isNotEmpty && sha256 == null) {
      throw FormatException('v2.update.error_invalid_sha256'.tr());
    }

    final minSupported = _parseInt(
      json['minSupportedVersionCode'] ?? json['min_supported_version_code'],
    );

    return RemoteAppRelease(
      versionCode: versionCode,
      versionName: versionName.isEmpty ? '$versionCode' : versionName,
      apkUrl: apkUrl,
      sha256: sha256,
      changelog: (json['changelog'] ?? json['releaseNotes'] ?? '').toString().trim(),
      forceUpdate: _parseBool(json['forceUpdate'] ?? json['force_update']),
      minSupportedVersionCode: minSupported,
      publishedAt: json['publishedAt']?.toString(),
    );
  }

  static RemoteAppRelease fromJsonString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('v2.update.error_invalid_json'.tr());
    }
    return RemoteAppRelease.fromJson(decoded);
  }

  static RemoteAppRelease _fromGithubReleaseJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] ?? '').toString().trim();
    final title = (json['name'] ?? '').toString().trim();
    final body = (json['body'] ?? '').toString();

    final versionCode = _extractVersionCodeFromText(tag) ??
        _extractVersionCodeFromText(title) ??
        _extractVersionCodeFromBody(body);
    if (versionCode == null || versionCode <= 0) {
      throw FormatException(
        'v2.update.error_github_missing_version_code'.tr(),
      );
    }

    final cleanVersionName = _extractVersionName(tag, title, versionCode);

    final assets = (json['assets'] as List).whereType<Map>();
    Map? selectedAsset;
    for (final asset in assets) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      final url = (asset['browser_download_url'] ?? '').toString().trim();
      if (!name.endsWith('.apk') || url.isEmpty) continue;
      if (name.contains('arm64')) {
        selectedAsset = asset;
        break;
      }
      selectedAsset ??= asset;
    }

    final apkUrl =
        (selectedAsset?['browser_download_url'] ?? '').toString().trim();
    if (apkUrl.isEmpty) {
      throw FormatException(
        'v2.update.error_github_no_apk'.tr(),
      );
    }
    _validateHttpUrl(apkUrl);

    final shaMatch = RegExp(
      r'sha256\s*[:=]\s*([a-fA-F0-9]{64})',
      caseSensitive: false,
    ).firstMatch(body);
    final forceMatch = RegExp(
      r'forceUpdate\s*[:=]\s*(true|1|yes)',
      caseSensitive: false,
    ).hasMatch(body);

    return RemoteAppRelease(
      versionCode: versionCode,
      versionName: cleanVersionName,
      apkUrl: apkUrl,
      sha256: shaMatch?.group(1)?.toLowerCase(),
      changelog: body.trim(),
      forceUpdate: forceMatch,
      publishedAt: json['published_at']?.toString(),
    );
  }

  static int? _extractVersionCodeFromText(String text) {
    if (text.isEmpty) return null;
    final plusMatch = RegExp(r'\+(\d+)$').firstMatch(text);
    if (plusMatch != null) return int.tryParse(plusMatch.group(1)!);

    final buildMatch = RegExp(
      r'(?:build|b|code)[-_ ]?(\d+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (buildMatch != null) return int.tryParse(buildMatch.group(1)!);

    return null;
  }

  static int? _extractVersionCodeFromBody(String body) {
    final match = RegExp(
      r'(?:versionCode|version_code|buildNumber|build)\s*[:=]\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(body);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static String _extractVersionName(String tag, String title, int fallbackCode) {
    var candidate = tag.isNotEmpty ? tag : title;
    candidate = candidate.replaceFirst(RegExp(r'^[vV]'), '');
    candidate = candidate.replaceFirst(RegExp(r'\+\d+$'), '').trim();
    return candidate.isEmpty ? '$fallbackCode' : candidate;
  }

  static int? _parseInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static bool _parseBool(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final lower = raw.trim().toLowerCase();
      return lower == 'true' || lower == '1' || lower == 'yes';
    }
    return false;
  }

  static String? _normalizeSha256OrNull(String raw) {
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(lower)) return null;
    return lower;
  }

  static void _validateHttpUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.isScheme('https') || uri.isScheme('http')) ||
        uri.host.isEmpty) {
      throw FormatException(
        'v2.update.error_invalid_apk_url'.tr(),
      );
    }
  }
}

class InAppUpdateState {
  final UpdatePhase phase;
  final InstalledAppVersion installedVersion;
  final RemoteAppRelease? availableRelease;
  final String manifestUrl;
  final bool autoCheckEnabled;
  final bool canInstallPackages;
  final String? downloadedApkPath;
  final int receivedBytes;
  final int? totalBytes;
  final String? message;
  final String? errorMessage;
  final DateTime? lastCheckedAt;

  const InAppUpdateState({
    this.phase = UpdatePhase.idle,
    this.installedVersion = const InstalledAppVersion(
      versionCode: 0,
      versionName: '',
    ),
    this.availableRelease,
    this.manifestUrl = '',
    this.autoCheckEnabled = true,
    this.canInstallPackages = true,
    this.downloadedApkPath,
    this.receivedBytes = 0,
    this.totalBytes,
    this.message,
    this.errorMessage,
    this.lastCheckedAt,
  });

  bool get hasManifestUrl => manifestUrl.trim().isNotEmpty;

  double? get downloadProgress {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }

  bool get hasUpdateAvailable =>
      availableRelease != null &&
      availableRelease!.isNewerThan(installedVersion.versionCode);

  InAppUpdateState copyWith({
    UpdatePhase? phase,
    InstalledAppVersion? installedVersion,
    RemoteAppRelease? availableRelease,
    bool clearAvailableRelease = false,
    String? manifestUrl,
    bool? autoCheckEnabled,
    bool? canInstallPackages,
    String? downloadedApkPath,
    bool clearDownloadedApkPath = false,
    int? receivedBytes,
    int? totalBytes,
    bool clearTotalBytes = false,
    String? message,
    bool clearMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    DateTime? lastCheckedAt,
  }) {
    return InAppUpdateState(
      phase: phase ?? this.phase,
      installedVersion: installedVersion ?? this.installedVersion,
      availableRelease: clearAvailableRelease
          ? null
          : (availableRelease ?? this.availableRelease),
      manifestUrl: manifestUrl ?? this.manifestUrl,
      autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
      canInstallPackages: canInstallPackages ?? this.canInstallPackages,
      downloadedApkPath: clearDownloadedApkPath
          ? null
          : (downloadedApkPath ?? this.downloadedApkPath),
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: clearTotalBytes ? null : (totalBytes ?? this.totalBytes),
      message: clearMessage ? null : (message ?? this.message),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

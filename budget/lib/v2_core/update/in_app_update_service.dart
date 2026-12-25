import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'in_app_update_config.dart';
import 'in_app_update_models.dart';

class UpdateDownloadCancelledException implements Exception {
  const UpdateDownloadCancelledException();
}

class InAppUpdateService {
  static const MethodChannel channel =
      MethodChannel('com.sangditoive.ezwallet/v2_in_app_update');

  static const Duration _manifestTimeout = Duration(seconds: 15);
  static const Duration _downloadHeaderTimeout = Duration(seconds: 30);

  final http.Client Function() _clientFactory;

  InAppUpdateService({http.Client Function()? clientFactory})
      : _clientFactory = clientFactory ?? http.Client.new;

  bool get isAndroidSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<InstalledAppVersion> getInstalledVersion() async {
    if (isAndroidSupported) {
      try {
        final raw =
            await channel.invokeMapMethod<Object?, Object?>('getInstalledVersion');
        if (raw != null) {
          final code = (raw['versionCode'] as num?)?.toInt() ?? 0;
          final name = (raw['versionName'] ?? '').toString().trim();
          if (code > 0 || name.isNotEmpty) {
            return InstalledAppVersion(versionCode: code, versionName: name);
          }
        }
      } on MissingPluginException {
        // Fallback below for widget/unit tests.
      } on PlatformException {
        // Fallback below.
      }
    }

    try {
      final info = await PackageInfo.fromPlatform();
      return InstalledAppVersion(
        versionCode: int.tryParse(info.buildNumber.trim()) ?? 0,
        versionName: info.version.trim(),
      );
    } catch (_) {
      return const InstalledAppVersion(versionCode: 0, versionName: '');
    }
  }

  Future<bool> canRequestPackageInstalls() async {
    if (!isAndroidSupported) return true;
    try {
      final granted =
          await channel.invokeMethod<bool>('canRequestPackageInstalls');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openInstallPermissionSettings() async {
    if (!isAndroidSupported) return false;
    try {
      final opened =
          await channel.invokeMethod<bool>('openInstallPermissionSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<ApkInstallResult> installApk(String filePath) async {
    if (!isAndroidSupported) {
      return ApkInstallResult(
        status: ApkInstallStatus.unsupported,
        message: 'v2.update.error_android_only'.tr(),
      );
    }
    try {
      final raw = await channel.invokeMapMethod<Object?, Object?>(
        'installApk',
        {'filePath': filePath},
      );
      return ApkInstallResult.fromPlatformMap(raw);
    } on MissingPluginException {
      return ApkInstallResult(
        status: ApkInstallStatus.unsupported,
        message: 'v2.update.error_channel_unavailable'.tr(),
      );
    } on PlatformException catch (e) {
      return ApkInstallResult(
        status: ApkInstallStatus.error,
        message: e.message ?? 'v2.update.error_open_installer'.tr(),
      );
    }
  }

  Future<RemoteAppRelease> fetchLatestRelease(String rawManifestUrl) async {
    final normalized =
        InAppUpdateConfigStore.normalizeUpdateSourceUrl(rawManifestUrl);
    InAppUpdateConfigStore.validateUpdateSourceUrl(normalized);

    final client = _clientFactory();
    try {
      final uri = Uri.parse(normalized);
      Uri? fallbackUri;
      if (uri.host.toLowerCase() == 'api.github.com') {
        final match = RegExp(r'^/repos/([^/]+)/([^/]+)/releases/latest/?$')
            .firstMatch(uri.path);
        if (match != null) {
          fallbackUri = Uri.parse(
            'https://raw.githubusercontent.com/${match.group(1)}/${match.group(2)}/main/version.json',
          );
        }
      }

      http.Response? response;
      TimeoutException? primaryTimeout;
      try {
        response = await client.get(
          uri,
          headers: const {
            'Accept': 'application/vnd.github+json, application/json',
            'Cache-Control': 'no-cache',
          },
        ).timeout(_manifestTimeout);
      } on TimeoutException catch (e) {
        primaryTimeout = e;
      }

      // Fallback to raw version.json on the repo's main branch if GitHub REST API
      // hits unauthenticated rate limiting (403/429), server errors (5xx), or timeouts.
      final shouldFallback = fallbackUri != null &&
          (response == null ||
              response.statusCode == 403 ||
              response.statusCode == 429 ||
              response.statusCode >= 500);
      if (shouldFallback) {
        try {
          final fallbackResp = await client.get(
            fallbackUri,
            headers: const {
              'Accept': 'application/json',
              'Cache-Control': 'no-cache',
            },
          ).timeout(_manifestTimeout);
          if (fallbackResp.statusCode >= 200 && fallbackResp.statusCode < 300) {
            response = fallbackResp;
          }
        } on TimeoutException {
          if (response == null) rethrow;
        }
      }

      if (response == null) {
        throw primaryTimeout ?? TimeoutException('Update check timed out');
      }

      if (response.statusCode == 404) {
        throw HttpException(
          'v2.update.error_http_404'.tr(),
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'v2.update.error_http_status'.tr(args: ['${response.statusCode}']),
        );
      }

      return RemoteAppRelease.fromJsonString(response.body);
    } on TimeoutException {
      throw HttpException(
        'v2.update.error_timeout'.tr(),
      );
    } finally {
      client.close();
    }
  }

  Future<Directory> getDefaultUpdatesDirectory() async {
    final tempDir = await getTemporaryDirectory();
    final updatesDir = Directory(p.join(tempDir.path, 'apk_updates'));
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    return updatesDir;
  }

  Future<String> downloadApk(
    RemoteAppRelease release, {
    Directory? updatesDirectory,
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final dir = updatesDirectory ?? await getDefaultUpdatesDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final targetFileName = 'ezwallet-update-${release.versionCode}.apk';
    final targetFile = File(p.join(dir.path, targetFileName));
    final partFile = File('${targetFile.path}.part');

    // Clean up older APK caches and leftover partial files before starting.
    await _cleanupOldFiles(dir, keepFileName: targetFileName);

    // Reuse verified cached APK if already downloaded completely.
    if (await targetFile.exists() && await targetFile.length() > 0) {
      final expectedSha = release.sha256;
      if (expectedSha == null) {
        final existingSize = await targetFile.length();
        onProgress?.call(existingSize, existingSize);
        return targetFile.path;
      }
      final existingSha = await computeFileSha256(targetFile);
      if (existingSha == expectedSha) {
        final existingSize = await targetFile.length();
        onProgress?.call(existingSize, existingSize);
        return targetFile.path;
      }
      await targetFile.delete();
    }

    if (await partFile.exists()) {
      await partFile.delete();
    }

    final client = _clientFactory();
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(release.apkUrl));
      request.headers['Accept'] =
          'application/vnd.android.package-archive, application/octet-stream, */*';
      final response = await client.send(request).timeout(_downloadHeaderTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'v2.update.error_download_http'.tr(args: ['${response.statusCode}']),
        );
      }

      final totalBytes =
          response.contentLength != null && response.contentLength! > 0
              ? response.contentLength
              : null;

      sink = partFile.openWrite();
      final digestSink = _SingleDigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      var receivedBytes = 0;

      await for (final chunk in response.stream) {
        if (isCancelled?.call() == true) {
          throw const UpdateDownloadCancelledException();
        }
        sink.add(chunk);
        hasher.add(chunk);
        receivedBytes += chunk.length;
        onProgress?.call(receivedBytes, totalBytes);
      }

      await sink.flush();
      await sink.close();
      sink = null;
      hasher.close();

      if (receivedBytes <= 0) {
        throw HttpException('v2.update.error_empty_apk'.tr());
      }
      if (totalBytes != null && receivedBytes != totalBytes) {
        throw HttpException(
          'v2.update.error_incomplete_apk'
              .tr(args: ['$receivedBytes', '$totalBytes']),
        );
      }

      final expectedSha = release.sha256;
      if (expectedSha != null) {
        final actualSha = digestSink.digest.toString().toLowerCase();
        if (actualSha != expectedSha) {
          throw FormatException(
            'v2.update.error_sha256_mismatch'.tr(),
          );
        }
      }

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetFile.path);
      return targetFile.path;
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  static Future<String> computeFileSha256(File file) async {
    final digestSink = _SingleDigestSink();
    final hasher = sha256.startChunkedConversion(digestSink);
    await for (final chunk in file.openRead()) {
      hasher.add(chunk);
    }
    hasher.close();
    return digestSink.digest.toString().toLowerCase();
  }

  Future<void> _cleanupOldFiles(
    Directory dir, {
    required String keepFileName,
  }) async {
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name != keepFileName) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
  }
}

class _SingleDigestSink implements Sink<Digest> {
  Digest? _digest;

  Digest get digest {
    final value = _digest;
    if (value == null) {
      throw StateError('SHA-256 digest chưa được hoàn tất.');
    }
    return value;
  }

  @override
  void add(Digest data) {
    _digest = data;
  }

  @override
  void close() {}
}

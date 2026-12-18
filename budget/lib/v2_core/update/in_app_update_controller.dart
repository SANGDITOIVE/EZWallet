import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'in_app_update_config.dart';
import 'in_app_update_models.dart';
import 'in_app_update_service.dart';

final inAppUpdateServiceProvider = Provider<InAppUpdateService>((ref) {
  return InAppUpdateService();
});

final inAppUpdateControllerProvider =
    StateNotifierProvider<InAppUpdateController, InAppUpdateState>((ref) {
  return InAppUpdateController(ref.watch(inAppUpdateServiceProvider));
});

class InAppUpdateController extends StateNotifier<InAppUpdateState> {
  final InAppUpdateService _service;
  final SharedPreferences? _injectedPrefs;

  bool _initialized = false;
  bool _downloadCancelled = false;
  InAppUpdateConfigStore? _storeCache;

  InAppUpdateController(
    this._service, {
    SharedPreferences? prefs,
  })  : _injectedPrefs = prefs,
        super(const InAppUpdateState());

  Future<InAppUpdateConfigStore> _getStore() async {
    if (_storeCache != null) return _storeCache!;
    if (_injectedPrefs != null) {
      _storeCache = InAppUpdateConfigStore(_injectedPrefs);
      return _storeCache!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      _storeCache = InAppUpdateConfigStore(prefs);
    } on MissingPluginException {
      _storeCache = const InAppUpdateConfigStore(null);
    } on PlatformException {
      _storeCache = const InAppUpdateConfigStore(null);
    }
    return _storeCache!;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await refreshLocalStatus();
  }

  Future<void> refreshLocalStatus() async {
    final store = await _getStore();
    final installed = await _service.getInstalledVersion();
    final canInstall = await _service.canRequestPackageInstalls();
    if (!mounted) return;
    state = state.copyWith(
      installedVersion: installed,
      manifestUrl: store.getManifestUrl(),
      autoCheckEnabled: store.getAutoCheckEnabled(),
      canInstallPackages: canInstall,
      lastCheckedAt: store.getLastCheckedAt(),
    );
  }

  Future<void> setAutoCheckEnabled(bool enabled) async {
    final store = await _getStore();
    await store.setAutoCheckEnabled(enabled);
    if (!mounted) return;
    state = state.copyWith(autoCheckEnabled: enabled);
  }

  Future<void> skipVersion(int versionCode) async {
    final store = await _getStore();
    await store.setSkippedVersionCode(versionCode);
    if (!mounted) return;
    if (state.phase == UpdatePhase.available) {
      state = state.copyWith(
        phase: UpdatePhase.idle,
        clearMessage: true,
      );
    }
  }

  /// Checks remote release info.
  /// Returns `true` when a promptable update is available.
  Future<bool> checkForUpdates({bool silent = false}) async {
    await initialize();
    final store = await _getStore();
    final url = store.getManifestUrl();

    if (silent && !store.getAutoCheckEnabled()) {
      return false;
    }

    if (url.isEmpty) {
      if (!silent && mounted) {
        state = state.copyWith(
          phase: UpdatePhase.error,
          errorMessage: 'v2.update.error_no_manifest_url'.tr(),
          clearMessage: true,
        );
      }
      return false;
    }

    if (silent) {
      final lastChecked = store.getLastCheckedAt();
      if (lastChecked != null &&
          DateTime.now().difference(lastChecked) < kAutoUpdateCheckCooldown) {
        return false;
      }
    }

    if (state.phase == UpdatePhase.checking ||
        state.phase == UpdatePhase.downloading) {
      return false;
    }

    if (!mounted) return false;
    state = state.copyWith(
      phase: UpdatePhase.checking,
      manifestUrl: url,
      clearErrorMessage: true,
      message: 'v2.update.msg_checking'.tr(),
    );

    try {
      final installed = await _service.getInstalledVersion();
      final canInstall = await _service.canRequestPackageInstalls();
      final release = await _service.fetchLatestRelease(url);
      final now = DateTime.now();
      await store.setLastCheckedAt(now);

      if (!mounted) return false;
      final hasNewer = release.isNewerThan(installed.versionCode);
      if (!hasNewer) {
        state = state.copyWith(
          phase: UpdatePhase.upToDate,
          installedVersion: installed,
          canInstallPackages: canInstall,
          clearAvailableRelease: true,
          lastCheckedAt: now,
          message: 'v2.update.msg_up_to_date'
              .tr(args: [installed.displayLabel]),
          clearErrorMessage: true,
        );
        return false;
      }

      final skippedCode = store.getSkippedVersionCode();
      final isSkipped = !release.isForceFor(installed.versionCode) &&
          skippedCode == release.versionCode;

      state = state.copyWith(
        phase: UpdatePhase.available,
        installedVersion: installed,
        canInstallPackages: canInstall,
        availableRelease: release,
        lastCheckedAt: now,
        message: 'v2.update.msg_available'.tr(args: [release.displayVersion]),
        clearErrorMessage: true,
      );

      if (silent && isSkipped) {
        return false;
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      if (silent) {
        // Stay silent on background startup checks if network is offline.
        state = state.copyWith(
          phase: UpdatePhase.idle,
          clearMessage: true,
          clearErrorMessage: true,
        );
      } else {
        state = state.copyWith(
          phase: UpdatePhase.error,
          errorMessage: _formatError(e),
          clearMessage: true,
        );
      }
      return false;
    }
  }

  Future<void> downloadAndInstall() async {
    final release = state.availableRelease;
    if (release == null) return;
    if (state.phase == UpdatePhase.downloading ||
        state.phase == UpdatePhase.installing) {
      return;
    }

    _downloadCancelled = false;
    state = state.copyWith(
      phase: UpdatePhase.downloading,
      receivedBytes: 0,
      clearTotalBytes: true,
      clearErrorMessage: true,
      message: 'v2.update.msg_downloading'.tr(args: [release.displayVersion]),
    );

    try {
      final apkPath = await _service.downloadApk(
        release,
        onProgress: (received, total) {
          if (!mounted || _downloadCancelled) return;
          state = state.copyWith(
            phase: UpdatePhase.downloading,
            receivedBytes: received,
            totalBytes: total,
          );
        },
        isCancelled: () => _downloadCancelled,
      );

      if (!mounted) return;
      state = state.copyWith(
        phase: UpdatePhase.readyToInstall,
        downloadedApkPath: apkPath,
        message: 'v2.update.msg_download_complete'.tr(),
      );

      await _triggerInstall(apkPath);
    } on UpdateDownloadCancelledException {
      if (!mounted) return;
      state = state.copyWith(
        phase: UpdatePhase.available,
        receivedBytes: 0,
        clearTotalBytes: true,
        message: 'v2.update.msg_download_cancelled'.tr(),
        clearErrorMessage: true,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        phase: UpdatePhase.error,
        errorMessage: _formatError(e),
        clearMessage: true,
      );
    }
  }

  void cancelDownload() {
    if (state.phase == UpdatePhase.downloading) {
      _downloadCancelled = true;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await _service.openInstallPermissionSettings();
  }

  Future<void> retryInstall() async {
    final apkPath = state.downloadedApkPath;
    if (apkPath == null || apkPath.isEmpty) {
      await downloadAndInstall();
      return;
    }
    await _triggerInstall(apkPath);
  }

  Future<void> syncPermissionStateOnResume() async {
    if (!mounted) return;
    final canInstall = await _service.canRequestPackageInstalls();
    if (!mounted) return;
    final wasWaitingPermission = state.phase == UpdatePhase.needsPermission;
    state = state.copyWith(canInstallPackages: canInstall);

    if (wasWaitingPermission &&
        canInstall &&
        state.downloadedApkPath != null) {
      await _triggerInstall(state.downloadedApkPath!);
    }
  }

  Future<void> _triggerInstall(String apkPath) async {
    if (!mounted) return;
    state = state.copyWith(
      phase: UpdatePhase.installing,
      clearErrorMessage: true,
    );

    final result = await _service.installApk(apkPath);
    if (!mounted) return;

    switch (result.status) {
      case ApkInstallStatus.launched:
        state = state.copyWith(
          phase: UpdatePhase.readyToInstall,
          canInstallPackages: true,
          message: 'v2.update.msg_installer_launched'.tr(),
          clearErrorMessage: true,
        );
        break;
      case ApkInstallStatus.needsPermission:
        state = state.copyWith(
          phase: UpdatePhase.needsPermission,
          canInstallPackages: false,
          message: 'v2.update.msg_needs_permission'.tr(),
          clearErrorMessage: true,
        );
        break;
      case ApkInstallStatus.fileNotFound:
        state = state.copyWith(
          phase: UpdatePhase.available,
          clearDownloadedApkPath: true,
          errorMessage: result.message ?? 'v2.update.error_apk_not_found'.tr(),
        );
        break;
      case ApkInstallStatus.unsupported:
      case ApkInstallStatus.error:
        state = state.copyWith(
          phase: UpdatePhase.error,
          errorMessage:
              result.message ?? 'v2.update.error_installer_failed'.tr(),
        );
        break;
    }
  }

  static String _formatError(Object error) {
    final text = error.toString();
    if (text.startsWith('FormatException: ')) {
      return text.substring('FormatException: '.length);
    }
    if (text.startsWith('HttpException: ')) {
      return text.substring('HttpException: '.length).split(', uri =').first;
    }
    return text;
  }
}

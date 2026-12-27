import 'dart:async';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/plugin_host_channel.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:flutter/foundation.dart';

enum GingerCatUnlockOutcome {
  unlockedAndInstalled,
  unlockedOffline,
  alreadyInstalled,
  unsupportedPlatform,
  error,
}

@immutable
class GingerCatUnlockResult {
  final GingerCatUnlockOutcome outcome;
  final String? message;
  final InstalledPlugin? plugin;

  const GingerCatUnlockResult({
    required this.outcome,
    this.message,
    this.plugin,
  });
}

/// Tracks consecutive taps whose inter-tap gap is strictly less than [maxGap].
class ConsecutiveTapTracker {
  final int requiredTaps;
  final Duration maxGap;
  final DateTime Function() _clock;

  int _streak = 0;
  DateTime? _lastTapAt;

  ConsecutiveTapTracker({
    this.requiredTaps = 5,
    this.maxGap = const Duration(seconds: 2),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  int get currentStreak => _streak;

  int recordTap() {
    final DateTime now = _clock();
    if (_lastTapAt != null && now.difference(_lastTapAt!) < maxGap) {
      _streak++;
    } else {
      _streak = 1;
    }
    _lastTapAt = now;
    return _streak;
  }

  void reset() {
    _streak = 0;
    _lastTapAt = null;
  }
}

/// Handles unlocking, verifying, downloading, installing, and activating the
/// hidden `decor-ginger-cat` Easter egg plugin without duplicate installs.
class GingerCatUnlockService {
  static const String kDebugBundledV110Asset = 'decor-ginger-cat-1.1.0.ezplugin';

  final PluginManager manager;
  final PluginRegistryService registryService;
  final bool isPlatformSupported;
  final bool allowDebugBundledFallback;
  final Future<void> Function() _markUnlockedCallback;

  bool _inFlight = false;

  GingerCatUnlockService({
    required this.manager,
    required this.registryService,
    bool? isPlatformSupported,
    this.allowDebugBundledFallback = false,
    Future<void> Function()? markUnlockedCallback,
  })  : isPlatformSupported =
            isPlatformSupported ?? (!kIsWeb && Platform.isAndroid),
        _markUnlockedCallback =
            markUnlockedCallback ?? AssetPackRuntime.markGingerCatUnlocked;

  /// Installs the locally bundled signed v1.1.0 archive in Android Debug builds
  /// (excluded completely from Release APKs via `src/debug/assets/`).
  Future<GingerCatUnlockResult> installDebugBundledV110() async {
    if (!kDebugMode || !isPlatformSupported) {
      return const GingerCatUnlockResult(
        outcome: GingerCatUnlockOutcome.unsupportedPlatform,
      );
    }
    final Uint8List? bytes =
        await PluginHostChannel.readDebugBundledAsset(kDebugBundledV110Asset);
    if (bytes == null || bytes.isEmpty) {
      return const GingerCatUnlockResult(
        outcome: GingerCatUnlockOutcome.error,
        message: 'Không tìm thấy gói debug cục bộ trong APK.',
      );
    }
    await _markUnlockedCallback();
    final InstalledPlugin? existing =
        await manager.db.getInstalledPlugin(kPluginIdGingerCat);
    if (existing != null &&
        existing.activeVersion == '1.1.0' &&
        existing.installState != 'missing_files') {
      await manager.db.setPluginEnabled(kPluginIdGingerCat, true);
      final effective =
          await manager.db.getInstalledPlugin(kPluginIdGingerCat) ?? existing;
      await AssetPackRuntime.toggleDecorationPack(
        effective,
        enable: true,
        manager: manager,
      );
      await AssetPackRuntime.reloadInstalledPackIfActive(
        effective,
        manager: manager,
      );
      return GingerCatUnlockResult(
        outcome: GingerCatUnlockOutcome.alreadyInstalled,
        plugin: effective,
      );
    }
    final InstalledPlugin installed = await manager.installFromBytes(
      bytes,
      allowReinstallMissing:
          existing != null && existing.installState == 'missing_files',
      isOfficialSigned: true,
    );
    await manager.markLaunchVerified(installed.pluginId);
    await AssetPackRuntime.toggleDecorationPack(
      installed,
      enable: true,
      manager: manager,
    );
    await AssetPackRuntime.reloadInstalledPackIfActive(
      installed,
      manager: manager,
    );
    return GingerCatUnlockResult(
      outcome: GingerCatUnlockOutcome.unlockedAndInstalled,
      plugin: installed,
    );
  }

  Future<GingerCatUnlockResult> unlockAndInstall({
    bool allowWhenAlreadyUnlocked = false,
  }) async {
    if (!isPlatformSupported) {
      return const GingerCatUnlockResult(
        outcome: GingerCatUnlockOutcome.unsupportedPlatform,
      );
    }
    if (_inFlight) {
      return const GingerCatUnlockResult(
        outcome: GingerCatUnlockOutcome.alreadyInstalled,
      );
    }
    _inFlight = true;
    try {
      final InstalledPlugin? existing =
          await manager.db.getInstalledPlugin(kPluginIdGingerCat);
      if (existing != null && existing.installState != 'missing_files') {
        await _markUnlockedCallback();
        InstalledPlugin effective = existing;
        if (!existing.enabled) {
          await manager.db.setPluginEnabled(kPluginIdGingerCat, true);
          effective =
              await manager.db.getInstalledPlugin(kPluginIdGingerCat) ?? existing;
        }
        if (!AssetPackRuntime.isGingerCatActive) {
          await AssetPackRuntime.toggleDecorationPack(
            effective,
            enable: true,
            manager: manager,
          );
        }
        return GingerCatUnlockResult(
          outcome: GingerCatUnlockOutcome.alreadyInstalled,
          plugin: effective,
        );
      }

      // Persist unlock flag BEFORE network call so offline unlocks survive restarts.
      await _markUnlockedCallback();

      try {
        final OfficialPluginRegistry registry =
            await registryService.fetchVerifiedRegistry();
        OfficialPluginEntry? entry;
        for (final candidate in registry.plugins) {
          if (candidate.id == kPluginIdGingerCat) {
            entry = candidate;
            break;
          }
        }
        if (entry == null) {
          if (kDebugMode && allowDebugBundledFallback) {
            return await installDebugBundledV110();
          }
          return const GingerCatUnlockResult(
            outcome: GingerCatUnlockOutcome.unlockedOffline,
            message: 'Chưa tìm thấy gói Mèo GINGER trên máy chủ lúc này.',
          );
        }
        if (registry.findRevocation(entry.id, entry.version) != null) {
          return const GingerCatUnlockResult(
            outcome: GingerCatUnlockOutcome.error,
            message: 'Gói Mèo GINGER hiện đang tạm khóa để bảo vệ an toàn.',
          );
        }

        final Uint8List bytes =
            await registryService.downloadAndVerifyPlugin(entry);
        final InstalledPlugin installed = await manager.installFromBytes(
          bytes,
          allowReinstallMissing:
              existing != null && existing.installState == 'missing_files',
          isOfficialSigned: true,
        );
        await manager.markLaunchVerified(installed.pluginId);
        await AssetPackRuntime.toggleDecorationPack(
          installed,
          enable: true,
          manager: manager,
        );
        return GingerCatUnlockResult(
          outcome: GingerCatUnlockOutcome.unlockedAndInstalled,
          plugin: installed,
        );
      } on PluginRegistryException catch (e) {
        return GingerCatUnlockResult(
          outcome: GingerCatUnlockOutcome.unlockedOffline,
          message: e.message,
        );
      } on SocketException {
        return const GingerCatUnlockResult(
          outcome: GingerCatUnlockOutcome.unlockedOffline,
          message: 'Không có kết nối mạng. Bạn có thể tải lại trong Tiện ích > Trạng thái.',
        );
      } on TimeoutException {
        return const GingerCatUnlockResult(
          outcome: GingerCatUnlockOutcome.unlockedOffline,
          message: 'Kết nối quá thời gian. Bạn có thể tải lại trong Tiện ích > Trạng thái.',
        );
      } catch (e) {
        return GingerCatUnlockResult(
          outcome: GingerCatUnlockOutcome.unlockedOffline,
          message: 'Chưa tải được gói Mèo GINGER lúc này: $e',
        );
      }
    } finally {
      _inFlight = false;
    }
  }
}

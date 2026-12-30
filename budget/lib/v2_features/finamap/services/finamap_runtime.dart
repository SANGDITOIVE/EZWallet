import 'dart:convert';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/main.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

@immutable
class FinaMapRuntimeState {
  final FinaMapLifecycleState lifecycle;
  final String? version;
  final String? versionDirPath;
  final String? errorReason;

  const FinaMapRuntimeState({
    this.lifecycle = FinaMapLifecycleState.notInstalled,
    this.version,
    this.versionDirPath,
    this.errorReason,
  });

  /// Tab and read/edit access to already synced data stay available in
  /// `enabledReady` and `missingFiles` (per plan Section 4.1).
  bool get isTabVisible =>
      lifecycle == FinaMapLifecycleState.enabledReady ||
      lifecycle == FinaMapLifecycleState.missingFiles;

  bool get isLocationPickerAvailable => isTabVisible;

  /// Only allow starting GPS capture or foreground tracking when all module
  /// resources are present, signed, and enabled.
  bool get isLocationCaptureAllowed =>
      lifecycle == FinaMapLifecycleState.enabledReady;

  bool get isMissingFiles => lifecycle == FinaMapLifecycleState.missingFiles;
}

/// Manages the 5-state FinaMap lifecycle (`notInstalled`, `enabledReady`,
/// `missingFiles`, `disabled`, `invalidOrIncompatible`) and coordinates safe
/// shutdown / nav bar removal when FinaMap is disabled or uninstalled.
class FinaMapRuntime {
  FinaMapRuntime._();
  static final FinaMapRuntime instance = FinaMapRuntime._();

  final ValueNotifier<FinaMapRuntimeState> state =
      ValueNotifier<FinaMapRuntimeState>(const FinaMapRuntimeState());

  final ValueNotifier<int> dataRevision = ValueNotifier<int>(0);
  void notifyDataChanged() {
    dataRevision.value++;
  }

  final ValueNotifier<String?> pendingSharedMapLink =
      ValueNotifier<String?>(null);
  void enqueueSharedMapLink(String rawText) {
    pendingSharedMapLink.value = rawText;
  }

  String? takePendingSharedMapLink() {
    final v = pendingSharedMapLink.value;
    pendingSharedMapLink.value = null;
    return v;
  }

  FinanceDatabase? _db;
  PluginManager? _manager;

  FinaMapLifecycleState get lifecycle => state.value.lifecycle;
  bool get isTabVisible => state.value.isTabVisible;
  bool get isLocationPickerAvailable => state.value.isLocationPickerAvailable;
  bool get isLocationCaptureAllowed => state.value.isLocationCaptureAllowed;

  /// Test helper to override runtime state deterministically in widget/unit tests.
  @visibleForTesting
  void setTestState(FinaMapRuntimeState next) {
    state.value = next;
  }

  Future<void> initialize({
    required FinanceDatabase db,
    required PluginManager manager,
  }) async {
    _db = db;
    _manager = manager;
    FinanceDatabase.onTransactionsDeleted = (database, txPks) async {
      await FinaMapStorageRepository(database).deleteTransactionsCleanup(txPks);
    };
    await refresh();
  }

  Future<void> refresh({
    FinanceDatabase? db,
    PluginManager? manager,
    bool allowNavCleanup = true,
  }) async {
    final activeDb = db ?? _db;
    final activeMgr = manager ?? _manager;
    if (activeDb == null) return;

    final row = await activeDb.getInstalledPlugin(kFinaMapPluginId);
    final next = await evaluateRow(row, manager: activeMgr);
    final prev = state.value;
    state.value = next;

    if (!next.isLocationCaptureAllowed) {
      await FinaMapNativeBridge.stopTrackingSession();
    }

    if (allowNavCleanup && prev.isTabVisible && !next.isTabVisible) {
      await _cleanupNavigationIfUnpinned();
    }
    if (allowNavCleanup && prev.lifecycle != next.lifecycle) {
      pageNavigationFrameworkKey.currentState?.refreshNavBar();
      settingsPageStateKey.currentState?.refreshState();
      tabletNavPrefsRevision.value++;
    }
  }

  /// Pure evaluation of the 5-state lifecycle table (directly unit-testable).
  static Future<FinaMapRuntimeState> evaluateRow(
    InstalledPlugin? row, {
    PluginManager? manager,
  }) async {
    if (row == null) {
      return const FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.notInstalled,
      );
    }

    if (!row.isOfficialSigned) {
      return const FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.invalidOrIncompatible,
        version: null,
        errorReason: 'Chữ ký chính thức không hợp lệ.',
      );
    }

    final PluginManifest manifest;
    try {
      manifest = PluginManifest.fromJsonString(row.manifestJson);
    } catch (e) {
      return FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.invalidOrIncompatible,
        version: row.activeVersion,
        errorReason: 'manifest.json không hợp lệ: $e',
      );
    }

    if (manifest.kind != PluginKind.featureModule) {
      return FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.invalidOrIncompatible,
        version: row.activeVersion,
        errorReason: 'Loại plugin không phải feature_module.',
      );
    }

    if (!row.enabled) {
      return FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.disabled,
        version: row.activeVersion,
      );
    }

    if (row.installState == 'missing_files') {
      return FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.missingFiles,
        version: row.activeVersion,
      );
    }

    if (row.installState != 'active') {
      return FinaMapRuntimeState(
        lifecycle: FinaMapLifecycleState.invalidOrIncompatible,
        version: row.activeVersion,
        errorReason: 'Trạng thái cài đặt không hợp lệ: ${row.installState}.',
      );
    }

    if (manager != null) {
      try {
        final root = await manager.getRootDir();
        final verDir = Directory(
          p.join(root.path, row.pluginId, row.activeVersion),
        );
        final moduleFile = File(p.join(verDir.path, manifest.entry));
        if (!await moduleFile.exists()) {
          return FinaMapRuntimeState(
            lifecycle: FinaMapLifecycleState.missingFiles,
            version: row.activeVersion,
          );
        }
        final moduleJson =
            jsonDecode(await moduleFile.readAsString()) as Map<String, dynamic>;
        final regionsName = (moduleJson['regionsFile'] ?? '').toString();
        final countriesName = (moduleJson['countriesFile'] ?? '').toString();
        if (regionsName.isNotEmpty &&
            !await File(p.join(verDir.path, regionsName)).exists()) {
          return FinaMapRuntimeState(
            lifecycle: FinaMapLifecycleState.missingFiles,
            version: row.activeVersion,
          );
        }
        if (countriesName.isNotEmpty &&
            !await File(p.join(verDir.path, countriesName)).exists()) {
          return FinaMapRuntimeState(
            lifecycle: FinaMapLifecycleState.missingFiles,
            version: row.activeVersion,
          );
        }
        return FinaMapRuntimeState(
          lifecycle: FinaMapLifecycleState.enabledReady,
          version: row.activeVersion,
          versionDirPath: verDir.path,
        );
      } catch (_) {
        return FinaMapRuntimeState(
          lifecycle: FinaMapLifecycleState.missingFiles,
          version: row.activeVersion,
        );
      }
    }

    return FinaMapRuntimeState(
      lifecycle: FinaMapLifecycleState.enabledReady,
      version: row.activeVersion,
    );
  }

  Future<void> handlePluginUninstalled(String pluginId) async {
    if (pluginId != kFinaMapPluginId) return;
    await FinaMapNativeBridge.stopTrackingSession();
    state.value = const FinaMapRuntimeState(
      lifecycle: FinaMapLifecycleState.notInstalled,
    );
    await _cleanupNavigationIfUnpinned();
  }

  Future<void> _cleanupNavigationIfUnpinned() async {
    for (int i = 0; i < 3; i++) {
      try {
        if (appStateSettings['customNavBarShortcut$i'] == kFinaMapTabKey) {
          await updateSettings(
            'customNavBarShortcut$i',
            '',
            updateGlobalState: false,
          );
        }
      } catch (_) {}
    }
    try {
      final navState = pageNavigationFrameworkKey.currentState;
      if (navState != null && navState.currentPage == kFinaMapPageIndex) {
        navState.changePage(0);
      }
      navState?.refreshNavBar();
      settingsPageStateKey.currentState?.refreshState();
      tabletNavPrefsRevision.value++;
    } catch (_) {}
  }
}

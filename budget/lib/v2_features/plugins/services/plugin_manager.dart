import 'dart:io';
import 'dart:typed_data';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/plugin_host_channel.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class PluginInstallException implements Exception {
  final String code;
  final String message;

  const PluginInstallException(this.code, this.message);

  @override
  String toString() => 'PluginInstallException($code): $message';
}

class PluginReconcileReport {
  final int removedStagingDirs;
  final int cleanedInstallingRows;
  final int resetUpdatingRows;
  final int rolledBackPlugins;
  final int cleanedPreviousVersions;
  final int markedMissingFiles;
  final int removedOrphanDirs;

  const PluginReconcileReport({
    this.removedStagingDirs = 0,
    this.cleanedInstallingRows = 0,
    this.resetUpdatingRows = 0,
    this.rolledBackPlugins = 0,
    this.cleanedPreviousVersions = 0,
    this.markedMissingFiles = 0,
    this.removedOrphanDirs = 0,
  });
}

/// Manages immutable versioned plugin directories, staging installs, uninstall,
/// and v3 crash/restore reconciliation on Android internal storage.
class PluginManager {
  static const String kSamplePluginAssetPath =
      'assets/plugins/offline_sandbox_demo.ezplugin';
  static const String kSamplePluginId = 'offline-sandbox-demo';
  static const String kStagingDirName = '.staging';

  final FinanceDatabase db;
  final Future<Directory> Function() _rootDirProvider;
  final Uuid _uuid = const Uuid();

  PluginManager(
    this.db, {
    Future<Directory> Function()? rootDirProvider,
  }) : _rootDirProvider = rootDirProvider ?? _defaultRootDirProvider;

  static Future<Directory> _defaultRootDirProvider() async {
    final String path = await PluginHostChannel.getPluginsRootDir();
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getRootDir() async {
    final dir = await _rootDirProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Implements the full Phase 0 v3 recovery decision table.
  Future<PluginReconcileReport> reconcile({
    bool rollbackUnverified = false,
  }) async {
    final rootDir = await getRootDir();

    int removedStagingDirs = 0;
    int cleanedInstallingRows = 0;
    int resetUpdatingRows = 0;
    int rolledBackPlugins = 0;
    int cleanedPreviousVersions = 0;
    int markedMissingFiles = 0;
    int removedOrphanDirs = 0;

    // 1. Always purge stale `.staging/` folder.
    final stagingDir = Directory(p.join(rootDir.path, kStagingDirName));
    if (await stagingDir.exists()) {
      await stagingDir.delete(recursive: true);
      removedStagingDirs++;
    }

    // 2. Reconcile every DB row against the filesystem.
    final rows = await db.getAllInstalledPlugins();
    final Map<String, Set<String>> referencedVersions = {};

    for (final row in rows) {
      final pluginDir = Directory(p.join(rootDir.path, row.pluginId));

      if (row.installState == 'installing') {
        if (row.pendingVersion != null && row.pendingVersion!.isNotEmpty) {
          await _deleteIfExists(
            Directory(p.join(pluginDir.path, row.pendingVersion!)),
          );
        }
        if (row.activeVersion.isNotEmpty) {
          await _deleteIfExists(
            Directory(p.join(pluginDir.path, row.activeVersion)),
          );
        }
        await db.deleteInstalledPlugin(row.pluginId);
        cleanedInstallingRows++;
        continue;
      }

      if (row.installState == 'updating') {
        if (row.pendingVersion != null && row.pendingVersion!.isNotEmpty) {
          await _deleteIfExists(
            Directory(p.join(pluginDir.path, row.pendingVersion!)),
          );
        }
        await db.updateInstalledPluginFields(
          row.pluginId,
          InstalledPluginsCompanion(
            installState: const Value('active'),
            pendingVersion: const Value(null),
            updatedAt: Value(DateTime.now()),
          ),
        );
        resetUpdatingRows++;
        referencedVersions
            .putIfAbsent(row.pluginId, () => {})
            .add(row.activeVersion);
        if (row.previousVersion != null) {
          referencedVersions[row.pluginId]!.add(row.previousVersion!);
        }
        continue;
      }

      String effectiveActiveVersion = row.activeVersion;
      String? effectivePreviousVersion = row.previousVersion;
      bool effectiveVerified = row.activeVerified;
      String effectiveSha256 = row.packageSha256;
      String effectiveManifestJson = row.manifestJson;
      String effectiveName = row.name;

      final activeDir =
          Directory(p.join(pluginDir.path, effectiveActiveVersion));
      bool activeIntegrityOk = await _verifyDirIntegrity(
        dir: activeDir,
        expectedId: row.pluginId,
        expectedVersion: effectiveActiveVersion,
        expectedSha256: effectiveSha256,
      );

      // 2a. Unverified update rollback (either explicit launch failure or missing/bad newVer).
      if (row.installState == 'active' &&
          !effectiveVerified &&
          effectivePreviousVersion != null &&
          effectivePreviousVersion.isNotEmpty &&
          (rollbackUnverified || !activeIntegrityOk)) {
        final prevDir =
            Directory(p.join(pluginDir.path, effectivePreviousVersion));
        final prevManifest = await _readValidManifestForDir(
          dir: prevDir,
          expectedId: row.pluginId,
          expectedVersion: effectivePreviousVersion,
        );
        if (prevManifest != null) {
          final prevSha =
              await PluginPackageValidator.computeDirectorySha256(prevDir);
          await _deleteIfExists(activeDir);
          effectiveActiveVersion = effectivePreviousVersion;
          effectivePreviousVersion = null;
          effectiveVerified = true;
          effectiveSha256 = prevSha;
          effectiveManifestJson = prevManifest.toJsonString();
          effectiveName = prevManifest.name;
          activeIntegrityOk = true;
          await db.updateInstalledPluginFields(
            row.pluginId,
            InstalledPluginsCompanion(
              name: Value(effectiveName),
              activeVersion: Value(effectiveActiveVersion),
              previousVersion: const Value(null),
              pendingVersion: const Value(null),
              installState: const Value('active'),
              activeVerified: const Value(true),
              manifestJson: Value(effectiveManifestJson),
              packageSha256: Value(effectiveSha256),
              updatedAt: Value(DateTime.now()),
            ),
          );
          rolledBackPlugins++;
        }
      }

      // 2b. Verified active version allows safe cleanup of `previousVersion`.
      if (row.installState == 'active' &&
          effectiveVerified &&
          effectivePreviousVersion != null &&
          effectivePreviousVersion.isNotEmpty) {
        final prevDir =
            Directory(p.join(pluginDir.path, effectivePreviousVersion));
        if (await prevDir.exists()) {
          await prevDir.delete(recursive: true);
        }
        effectivePreviousVersion = null;
        await db.updateInstalledPluginFields(
          row.pluginId,
          InstalledPluginsCompanion(
            previousVersion: const Value(null),
            updatedAt: Value(DateTime.now()),
          ),
        );
        cleanedPreviousVersions++;
      }

      // 2c. Final integrity check for active dir (covers DB restore onto new device or tamper).
      if (!activeIntegrityOk) {
        if (row.installState != 'missing_files') {
          await db.updateInstalledPluginFields(
            row.pluginId,
            InstalledPluginsCompanion(
              installState: const Value('missing_files'),
              updatedAt: Value(DateTime.now()),
            ),
          );
          markedMissingFiles++;
        }
      } else if (row.installState == 'missing_files') {
        await db.updateInstalledPluginFields(
          row.pluginId,
          InstalledPluginsCompanion(
            installState: const Value('active'),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }

      final refs = referencedVersions.putIfAbsent(row.pluginId, () => {});
      refs.add(effectiveActiveVersion);
      if (effectivePreviousVersion != null &&
          effectivePreviousVersion.isNotEmpty) {
        refs.add(effectivePreviousVersion);
      }
    }

    // 3. Sweep unreferenced plugin/version directories on disk.
    await for (final pluginEntry in rootDir.list(followLinks: false)) {
      if (pluginEntry is! Directory) continue;
      final pluginId = p.basename(pluginEntry.path);
      if (pluginId == kStagingDirName) continue;

      final allowedVersions = referencedVersions[pluginId];
      if (allowedVersions == null) {
        await pluginEntry.delete(recursive: true);
        removedOrphanDirs++;
        continue;
      }

      await for (final verEntry in pluginEntry.list(followLinks: false)) {
        if (verEntry is! Directory) continue;
        final verName = p.basename(verEntry.path);
        if (!allowedVersions.contains(verName)) {
          await verEntry.delete(recursive: true);
          removedOrphanDirs++;
        }
      }
    }

    return PluginReconcileReport(
      removedStagingDirs: removedStagingDirs,
      cleanedInstallingRows: cleanedInstallingRows,
      resetUpdatingRows: resetUpdatingRows,
      rolledBackPlugins: rolledBackPlugins,
      cleanedPreviousVersions: cleanedPreviousVersions,
      markedMissingFiles: markedMissingFiles,
      removedOrphanDirs: removedOrphanDirs,
    );
  }

  /// Validates, stages, extracts into an immutable `<pluginId>/<version>/`
  /// folder, and records the plugin in SQLite.
  Future<InstalledPlugin> installFromBytes(
    Uint8List zipBytes, {
    bool allowReinstallMissing = false,
    bool isOfficialSigned = false,
  }) async {
    final pkg = PluginPackageValidator.validateZipBytes(zipBytes);
    final manifest = pkg.manifest;
    if (manifest.requiresOfficialSignature && !isOfficialSigned) {
      throw const PluginInstallException(
        'OFFICIAL_SIGNATURE_REQUIRED',
        'Module tính năng hoặc plugin yêu cầu quyền vị trí bắt buộc phải có chữ ký chính thức ECDSA P-256 của EZWallet.',
      );
    }
    if (manifest.combinesNetworkAndLedgerRead && !isOfficialSigned) {
      throw const PluginInstallException(
        'COMBINED_NETWORK_LEDGER_FORBIDDEN',
        'Plugin chưa được ký chính thức không được phép kết hợp quyền đọc sổ tài chính với truy cập mạng.',
      );
    }
    final existing = await db.getInstalledPlugin(manifest.id);

    if (existing != null &&
        existing.activeVersion == manifest.version &&
        !(allowReinstallMissing && existing.installState == 'missing_files')) {
      throw PluginInstallException(
        'VERSION_ALREADY_EXISTS',
        'Phiên bản ${manifest.version} của "${manifest.name}" đã được cài đặt. Không cho phép ghi đè thư mục phiên bản bất biến.',
      );
    }

    final rootDir = await getRootDir();
    final stagingDir = Directory(
      p.join(rootDir.path, kStagingDirName, _uuid.v4()),
    );
    final pluginDir = Directory(p.join(rootDir.path, manifest.id));
    final targetVersionDir = Directory(p.join(pluginDir.path, manifest.version));

    try {
      await stagingDir.create(recursive: true);
      final canonicalStaging = p.normalize(stagingDir.path);

      for (final entry in pkg.files.entries) {
        final outFile = File(p.join(canonicalStaging, entry.key));
        final outNorm = p.normalize(outFile.path);
        if (!p.isWithin(canonicalStaging, outNorm)) {
          throw PluginInstallException(
            'PATH_ESCAPE',
            'Đường dẫn tệp vượt ra khỏi thư mục tạm: ${entry.key}',
          );
        }
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(entry.value, flush: true);
      }

      if (!await pluginDir.exists()) {
        await pluginDir.create(recursive: true);
      }

      if (await targetVersionDir.exists()) {
        if (allowReinstallMissing && existing?.installState == 'missing_files') {
          await targetVersionDir.delete(recursive: true);
        } else {
          throw PluginInstallException(
            'VERSION_ALREADY_EXISTS',
            'Thư mục phiên bản ${manifest.version} đã tồn tại trên thiết bị.',
          );
        }
      }

      await stagingDir.rename(targetVersionDir.path);

      final now = DateTime.now();
      final bool isUpdate = existing != null &&
          existing.activeVersion != manifest.version &&
          existing.installState != 'installing';

      final companion = InstalledPluginsCompanion(
        pluginId: Value(manifest.id),
        name: Value(manifest.name),
        activeVersion: Value(manifest.version),
        previousVersion: Value(isUpdate ? existing.activeVersion : null),
        pendingVersion: const Value(null),
        installState: const Value('active'),
        activeVerified: const Value(false),
        isOfficialSigned: Value(isOfficialSigned),
        enabled: Value(existing?.enabled ?? true),
        manifestJson: Value(manifest.toJsonString()),
        packageSha256: Value(pkg.packageSha256),
        installedAt: Value(existing?.installedAt ?? now),
        updatedAt: Value(now),
      );
      await db.upsertInstalledPlugin(companion);

      final saved = await db.getInstalledPlugin(manifest.id);
      if (saved == null) {
        throw const PluginInstallException(
          'DB_COMMIT_FAILED',
          'Không thể lưu thông tin plugin sau khi cài đặt.',
        );
      }
      return saved;
    } finally {
      await _deleteIfExists(stagingDir);
    }
  }

  Future<InstalledPlugin> installBundledSample({
    bool allowReinstallMissing = false,
  }) async {
    final byteData = await rootBundle.load(kSamplePluginAssetPath);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return installFromBytes(
      bytes,
      allowReinstallMissing: allowReinstallMissing,
      isOfficialSigned: true,
    );
  }

  Future<void> markLaunchVerified(String pluginId) async {
    await db.markPluginActiveVerified(pluginId);
  }

  Future<void> uninstall(
    String pluginId, {
    required bool deleteData,
  }) async {
    await AssetPackRuntime.handlePluginUninstalled(pluginId);
    await FinaMapRuntime.instance.handlePluginUninstalled(pluginId);
    await AiCopilotRuntime.instance.handlePluginUninstalled(pluginId);
    final rootDir = await getRootDir();
    await db.deleteInstalledPlugin(pluginId);
    final pluginDir = Directory(p.join(rootDir.path, pluginId));
    await _deleteIfExists(pluginDir);
    if (deleteData) {
      await db.clearPluginStorage(pluginId);
      await db.clearPluginProposalReceipts(pluginId);
    }
  }

  Future<bool> _verifyDirIntegrity({
    required Directory dir,
    required String expectedId,
    required String expectedVersion,
    required String expectedSha256,
  }) async {
    final manifest = await _readValidManifestForDir(
      dir: dir,
      expectedId: expectedId,
      expectedVersion: expectedVersion,
    );
    if (manifest == null) return false;
    final actualSha = await PluginPackageValidator.computeDirectorySha256(dir);
    return actualSha.isNotEmpty && actualSha == expectedSha256;
  }

  Future<PluginManifest?> _readValidManifestForDir({
    required Directory dir,
    required String expectedId,
    required String expectedVersion,
  }) async {
    if (!await dir.exists()) return null;
    final manifestFile = File(p.join(dir.path, 'manifest.json'));
    if (!await manifestFile.exists()) return null;
    try {
      final raw = await manifestFile.readAsString();
      final manifest = PluginManifest.fromJsonString(raw);
      if (manifest.id != expectedId || manifest.version != expectedVersion) {
        return null;
      }
      final entryFile = File(p.join(dir.path, manifest.entry));
      if (!await entryFile.exists()) return null;
      return manifest;
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteIfExists(Directory dir) async {
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }
}

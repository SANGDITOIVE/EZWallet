import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:drift/drift.dart';

const int kMaxPluginKeyLength = 128;
const int kMaxPluginValueBytes = 64 * 1024; // 64 KB UTF-8 per value
const int kMaxPluginKeys = 100;
const int kMaxPluginTotalBytes = 2 * 1024 * 1024; // 2 MB UTF-8 per plugin

class PluginQuotaException implements Exception {
  final String code;
  final String message;

  const PluginQuotaException(this.code, this.message);

  @override
  String toString() => 'PluginQuotaException($code): $message';
}

class OrphanedPluginStorageSummary {
  final String pluginId;
  final int entryCount;
  final int totalBytes;
  final DateTime? lastUpdatedAt;

  const OrphanedPluginStorageSummary({
    required this.pluginId,
    required this.entryCount,
    required this.totalBytes,
    required this.lastUpdatedAt,
  });
}

extension PluginDao on FinanceDatabase {
  Future<List<InstalledPlugin>> getAllInstalledPlugins() {
    return (select(installedPlugins)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Stream<List<InstalledPlugin>> watchAllInstalledPlugins() {
    return (select(installedPlugins)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<InstalledPlugin?> getInstalledPlugin(String pluginId) {
    return (select(installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .getSingleOrNull();
  }

  Future<void> upsertInstalledPlugin(InstalledPluginsCompanion entry) async {
    await into(installedPlugins).insertOnConflictUpdate(entry);
    final pluginId = entry.pluginId.present ? entry.pluginId.value : null;
    if (pluginId != null && pluginId.isNotEmpty) {
      final row = await getInstalledPlugin(pluginId);
      if (row != null) {
        await V2ChangelogRecorder.recordInstalledPluginUpsert(this, row);
      }
    }
  }

  Future<int> updateInstalledPluginFields(
    String pluginId,
    InstalledPluginsCompanion changes,
  ) async {
    final count = await (update(installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .write(changes);
    if (count > 0) {
      final row = await getInstalledPlugin(pluginId);
      if (row != null) {
        await V2ChangelogRecorder.recordInstalledPluginUpsert(this, row);
      }
    }
    return count;
  }

  Future<int> deleteInstalledPlugin(String pluginId) async {
    final count = await (delete(installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .go();
    if (count > 0) {
      await V2ChangelogRecorder.recordInstalledPluginDelete(this, pluginId);
    }
    return count;
  }

  Future<void> markPluginActiveVerified(String pluginId) async {
    await (update(installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .write(
      InstalledPluginsCompanion(
        activeVerified: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
    final row = await getInstalledPlugin(pluginId);
    if (row != null) {
      await V2ChangelogRecorder.recordInstalledPluginUpsert(this, row);
    }
  }

  Future<void> setPluginEnabled(String pluginId, bool enabled) async {
    await (update(installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .write(
      InstalledPluginsCompanion(
        enabled: Value(enabled),
        updatedAt: Value(DateTime.now()),
      ),
    );
    final row = await getInstalledPlugin(pluginId);
    if (row != null) {
      await V2ChangelogRecorder.recordInstalledPluginUpsert(this, row);
    }
  }

  Future<String?> getPluginStorageValue(String pluginId, String key) async {
    final row = await (select(pluginStorageEntries)
          ..where(
              (t) => t.pluginId.equals(pluginId) & t.storageKey.equals(key)))
        .getSingleOrNull();
    return row?.valueJson;
  }

  Future<List<String>> listPluginStorageKeys(String pluginId) async {
    final rows = await (select(pluginStorageEntries)
          ..where((t) => t.pluginId.equals(pluginId))
          ..orderBy([(t) => OrderingTerm.asc(t.storageKey)]))
        .get();
    return rows.map((r) => r.storageKey).toList(growable: false);
  }

  Future<int> removePluginStorageKey(String pluginId, String key) async {
    final count = await (delete(pluginStorageEntries)
          ..where(
              (t) => t.pluginId.equals(pluginId) & t.storageKey.equals(key)))
        .go();
    if (count > 0) {
      await V2ChangelogRecorder.recordPluginStorageDelete(
        this,
        pluginId,
        key,
      );
    }
    return count;
  }

  Future<int> clearPluginStorage(String pluginId) async {
    final keys = await listPluginStorageKeys(pluginId);
    final count = await (delete(pluginStorageEntries)
          ..where((t) => t.pluginId.equals(pluginId)))
        .go();
    if (count > 0) {
      for (final key in keys) {
        await V2ChangelogRecorder.recordPluginStorageDelete(
          this,
          pluginId,
          key,
        );
      }
    }
    return count;
  }

  /// Stores [valueJson] for ([pluginId], [key]) enforcing exact UTF-8 byte and
  /// key-count quotas atomically inside a Drift transaction.
  Future<void> setPluginStorageValue(
    String pluginId,
    String key,
    String valueJson,
  ) async {
    final trimmedKey = key.trim();
    if (trimmedKey.isEmpty ||
        trimmedKey != key ||
        key.length > kMaxPluginKeyLength) {
      throw const PluginQuotaException(
        'INVALID_KEY',
        'Storage key must be non-empty, trimmed, and <= $kMaxPluginKeyLength characters.',
      );
    }

    final int newBytes = utf8.encode(valueJson).length;
    if (newBytes > kMaxPluginValueBytes) {
      throw PluginQuotaException(
        'VALUE_TOO_LARGE',
        'Value size ($newBytes bytes) exceeds limit of $kMaxPluginValueBytes bytes.',
      );
    }

    await transaction(() async {
      final existingRows = await (select(pluginStorageEntries)
            ..where((t) => t.pluginId.equals(pluginId)))
          .get();

      int currentTotal = 0;
      int existingKeyBytes = 0;
      bool keyExists = false;
      for (final row in existingRows) {
        currentTotal += row.byteSize;
        if (row.storageKey == key) {
          keyExists = true;
          existingKeyBytes = row.byteSize;
        }
      }

      if (!keyExists && existingRows.length >= kMaxPluginKeys) {
        throw const PluginQuotaException(
          'KEY_LIMIT_EXCEEDED',
          'Plugin cannot store more than $kMaxPluginKeys keys.',
        );
      }

      final int projectedTotal = currentTotal - existingKeyBytes + newBytes;
      if (projectedTotal > kMaxPluginTotalBytes) {
        throw PluginQuotaException(
          'STORAGE_QUOTA_EXCEEDED',
          'Projected storage ($projectedTotal bytes) exceeds limit of $kMaxPluginTotalBytes bytes.',
        );
      }

      await into(pluginStorageEntries).insertOnConflictUpdate(
        PluginStorageEntriesCompanion(
          pluginId: Value(pluginId),
          storageKey: Value(key),
          valueJson: Value(valueJson),
          byteSize: Value(newBytes),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
    final row = await (select(pluginStorageEntries)
          ..where(
              (t) => t.pluginId.equals(pluginId) & t.storageKey.equals(key)))
        .getSingleOrNull();
    if (row != null) {
      await V2ChangelogRecorder.recordPluginStorageUpsert(this, row);
    }
  }

  Future<List<OrphanedPluginStorageSummary>>
      listOrphanedPluginStorageSummaries() async {
    final installed = await select(installedPlugins).get();
    final installedIds = installed.map((e) => e.pluginId).toSet();
    final allEntries = await select(pluginStorageEntries).get();

    final Map<String, List<PluginStorageEntry>> grouped = {};
    for (final entry in allEntries) {
      if (installedIds.contains(entry.pluginId)) continue;
      grouped.putIfAbsent(entry.pluginId, () => []).add(entry);
    }

    final List<OrphanedPluginStorageSummary> summaries = [];
    for (final item in grouped.entries) {
      int totalBytes = 0;
      DateTime? latest;
      for (final row in item.value) {
        totalBytes += row.byteSize;
        if (latest == null || row.updatedAt.isAfter(latest)) {
          latest = row.updatedAt;
        }
      }
      summaries.add(
        OrphanedPluginStorageSummary(
          pluginId: item.key,
          entryCount: item.value.length,
          totalBytes: totalBytes,
          lastUpdatedAt: latest,
        ),
      );
    }

    summaries.sort((a, b) => a.pluginId.compareTo(b.pluginId));
    return summaries;
  }

  Future<PluginProposalReceipt?> getPluginProposalReceipt(
    String pluginId,
    String idempotencyKey,
  ) {
    return (select(pluginProposalReceipts)
          ..where((t) =>
              t.pluginId.equals(pluginId) &
              t.idempotencyKey.equals(idempotencyKey)))
        .getSingleOrNull();
  }

  Future<void> insertPluginProposalReceipt(
    PluginProposalReceiptsCompanion entry,
  ) async {
    await into(pluginProposalReceipts).insertOnConflictUpdate(entry);
    final pluginId = entry.pluginId.present ? entry.pluginId.value : null;
    final key =
        entry.idempotencyKey.present ? entry.idempotencyKey.value : null;
    if (pluginId != null && key != null) {
      final row = await getPluginProposalReceipt(pluginId, key);
      if (row != null) {
        await V2ChangelogRecorder.recordPluginProposalReceiptUpsert(this, row);
      }
    }
  }

  Future<int> clearPluginProposalReceipts(String pluginId) {
    return (delete(pluginProposalReceipts)
          ..where((t) => t.pluginId.equals(pluginId)))
        .go();
  }
}

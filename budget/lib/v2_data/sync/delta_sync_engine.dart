import 'dart:async';
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../v2_core/auth/auth_service.dart';
import '../../v2_core/config/feature_flags.dart';
import '../../v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import '../../v2_features/finamap/services/finamap_sync_policy.dart';
import '../db/drift_delta_store.dart';
import '../db/v2_db_provider.dart';
import 'drive_sync_gateway.dart';
import 'hlc_clock.dart';
import 'ledger_snapshot.dart';
import 'v2_changelog_recorder.dart';

/// Per-device role for safe multi-device sync (`Primary` vs `Secondary`).
///
/// Stored strictly locally in [SharedPreferences] — never synced to Drive.
enum SyncDeviceRole {
  primary,
  secondary;

  String get storageValue => name;

  static SyncDeviceRole fromStorage(String? raw) {
    if (raw == 'primary') return SyncDeviceRole.primary;
    return SyncDeviceRole.secondary;
  }
}

class SyncDeviceRolePrefs {
  static const String storageKey = 'ezwallet_sync_device_role_v1';

  static SyncDeviceRole read(SharedPreferences? prefs) {
    if (prefs == null) return SyncDeviceRole.secondary;
    return SyncDeviceRole.fromStorage(prefs.getString(storageKey));
  }

  static Future<void> write(SharedPreferences prefs, SyncDeviceRole role) async {
    await prefs.setString(storageKey, role.storageValue);
  }
}

class SyncEntityCounts {
  final int wallets;
  final int transactions;
  final int objectives;
  final int stockTrades;

  const SyncEntityCounts({
    this.wallets = 0,
    this.transactions = 0,
    this.objectives = 0,
    this.stockTrades = 0,
  });

  factory SyncEntityCounts.fromSnapshot(LedgerSnapshot snapshot) {
    return SyncEntityCounts(
      wallets: snapshot.activeByType('wallet').length,
      transactions: snapshot.activeByType('transaction').length,
      objectives: snapshot.activeByType('objective').length,
      stockTrades: snapshot.activeByType('stock_trade').length,
    );
  }
}

class SyncComparisonReport {
  final SyncEntityCounts local;
  final SyncEntityCounts remote;
  final int changelogFilesCount;
  final DateTime? remoteCompactedAt;
  final bool hasRemoteSnapshot;

  const SyncComparisonReport({
    required this.local,
    required this.remote,
    required this.changelogFilesCount,
    this.remoteCompactedAt,
    required this.hasRemoteSnapshot,
  });

  /// Positive when local has fewer transactions than Drive (pushing a clean
  /// snapshot would emit delete tombstones for this many transactions).
  int get transactionsMissingLocally =>
      (remote.transactions - local.transactions) > 0
          ? (remote.transactions - local.transactions)
          : 0;

  bool get isLocalBehindRemote =>
      local.transactions < remote.transactions ||
      local.wallets < remote.wallets ||
      local.objectives < remote.objectives ||
      local.stockTrades < remote.stockTrades;
}

class SyncRunResult {
  final int pushedOps;
  final int pulledOps;
  final bool compacted;
  final int compactedFilesRemoved;
  final int mcpInboxConsumed;
  final LedgerSnapshot snapshot;

  const SyncRunResult({
    required this.pushedOps,
    required this.pulledOps,
    required this.compacted,
    required this.compactedFilesRemoved,
    required this.mcpInboxConsumed,
    required this.snapshot,
  });
}

/// Abstract local store for Delta Sync state so the engine runs cleanly
/// both against Drift SQLite in production and in-memory stores in tests.
abstract class LocalDeltaStore {
  Future<List<DeltaOp>> getUnsyncedOps();
  Future<void> appendLocalOp(DeltaOp op);
  Future<void> markOpsSynced(List<String> opIds, DateTime syncedAt);
  Future<void> applyMergedSnapshot(LedgerSnapshot snapshot);
  Future<LedgerSnapshot> readLocalSnapshot();
  Future<void> consumeMcpInboxPayload(Map<String, dynamic> payload);
  Future<void> ensureCatalogOps(HlcClock clock);
  Future<int> ensureMissingHistoryOps(
    HlcClock clock,
    LedgerSnapshot knownSnapshot,
  );
  Future<SyncEntityCounts> countLocalEntities();
  Future<LedgerSnapshot> buildCleanSnapshotFromLocal(
    HlcClock clock, {
    LedgerSnapshot? previousRemoteSnapshot,
  });
  Future<void> replaceWithCleanSnapshot(LedgerSnapshot snapshot);
}

class InMemoryLocalDeltaStore implements LocalDeltaStore {
  final List<DeltaOp> _pendingOps = [];
  final Set<String> _syncedOpIds = {};
  final List<Map<String, dynamic>> consumedMcpPayloads = [];
  LedgerSnapshot _snapshot = LedgerSnapshot.empty();

  @override
  Future<void> appendLocalOp(DeltaOp op) async {
    _pendingOps.add(op);
    _snapshot = _snapshot.applyOps([op]);
  }

  @override
  Future<List<DeltaOp>> getUnsyncedOps() async {
    return _pendingOps.where((op) => !_syncedOpIds.contains(op.opId)).toList();
  }

  @override
  Future<void> markOpsSynced(List<String> opIds, DateTime syncedAt) async {
    _syncedOpIds.addAll(opIds);
  }

  @override
  Future<void> applyMergedSnapshot(LedgerSnapshot snapshot) async {
    _snapshot = snapshot;
  }

  @override
  Future<LedgerSnapshot> readLocalSnapshot() async => _snapshot;

  @override
  Future<void> consumeMcpInboxPayload(Map<String, dynamic> payload) async {
    consumedMcpPayloads.add(payload);
  }

  @override
  Future<void> ensureCatalogOps(HlcClock clock) async {}

  @override
  Future<int> ensureMissingHistoryOps(
    HlcClock clock,
    LedgerSnapshot knownSnapshot,
  ) async =>
      0;

  @override
  Future<SyncEntityCounts> countLocalEntities() async =>
      SyncEntityCounts.fromSnapshot(_snapshot);

  @override
  Future<LedgerSnapshot> buildCleanSnapshotFromLocal(
    HlcClock clock, {
    LedgerSnapshot? previousRemoteSnapshot,
  }) async {
    return LedgerSnapshot(
      version: _snapshot.version,
      compactedAt: DateTime.now().toUtc(),
      lastHlc: clock.tick().serialize(),
      entities: Map<String, SyncEntityRecord>.from(_snapshot.entities),
    );
  }

  @override
  Future<void> replaceWithCleanSnapshot(LedgerSnapshot snapshot) async {
    _snapshot = snapshot;
    _syncedOpIds.addAll(_pendingOps.map((e) => e.opId));
  }
}

/// Phase 2 Delta Sync + Compaction engine (`kehoach.md` Section 4 Phase 2).
class DeltaSyncEngine {
  static const int compactionFileThreshold = 50;
  static const Duration compactionMaxAge = Duration(days: 7);
  static const int batchUploadThreshold = 20;
  static const int maxOpsPerBatchFile = 100;

  final DriveSyncGateway gateway;
  final LocalDeltaStore localStore;
  final HlcClock clock;
  final DateTime Function() _nowUtc;

  DeltaSyncEngine({
    required this.gateway,
    required this.localStore,
    required this.clock,
    DateTime Function()? nowUtc,
  }) : _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  bool _isSyncing = false;
  bool _resyncRequested = false;

  Future<SyncRunResult> syncNow() async {
    if (_isSyncing) {
      _resyncRequested = true;
      final snap = await localStore.readLocalSnapshot();
      return SyncRunResult(
        pushedOps: 0,
        pulledOps: 0,
        compacted: false,
        compactedFilesRemoved: 0,
        mcpInboxConsumed: 0,
        snapshot: snap,
      );
    }

    _isSyncing = true;
    try {
      SyncRunResult? lastResult;
      do {
        _resyncRequested = false;
        lastResult = await _syncNowPass();
      } while (_resyncRequested);
      return lastResult;
    } finally {
      _isSyncing = false;
    }
  }

  Future<SyncRunResult> _syncNowPass() async {
    final initialLocalSnapshot = await localStore.readLocalSnapshot();
    if (initialLocalSnapshot.lastHlc.isNotEmpty) {
      try {
        clock.receive(HlcTimestamp.parse(initialLocalSnapshot.lastHlc));
      } catch (_) {}
    }

    // 0. Ensure wallet/category/budget/objective/title/limit metadata ops exist
    // without resurrecting tombstoned entities.
    await localStore.ensureCatalogOps(clock);

    // 1. Push unsynced local changelog ops (append-only)
    final pushedOps = <DeltaOp>[];
    pushedOps.addAll(await _pushUnsyncedOps());

    // 2. Consume MCP Inbox items if present; push resulting DeltaOps BEFORE marking processed
    final mcpFiles = await gateway.listMcpInboxFiles();
    var mcpConsumed = 0;
    for (final file in mcpFiles) {
      try {
        final decoded = jsonDecode(file.content) as Map<String, dynamic>;
        await localStore.consumeMcpInboxPayload(decoded);
        pushedOps.addAll(await _pushUnsyncedOps());
        await gateway.markMcpInboxProcessed(file);
        mcpConsumed++;
      } catch (_) {
        // Leave malformed or mid-failure MCP file untouched rather than dropping data
      }
    }

    // 3. Pull remote snapshot + remote changelog
    final remoteSnapshot =
        await gateway.readLatestSnapshot() ?? LedgerSnapshot.empty(now: _nowUtc());
    final localSnapshot = await localStore.readLocalSnapshot();
    if (localSnapshot.lastHlc.isNotEmpty) {
      try {
        clock.receive(HlcTimestamp.parse(localSnapshot.lastHlc));
      } catch (_) {}
    }
    if (remoteSnapshot.lastHlc.isNotEmpty) {
      try {
        clock.receive(HlcTimestamp.parse(remoteSnapshot.lastHlc));
      } catch (_) {}
    }
    final changelogFiles = await gateway.listChangelogFiles();

    final remoteOps = <DeltaOp>[];
    for (final file in changelogFiles) {
      for (final op in _decodeChangelogFile(file.content)) {
        try {
          clock.receive(HlcTimestamp.parse(op.hlcTimestamp));
          remoteOps.add(op);
        } catch (_) {
          // Ignore corrupt single op timestamp rather than failing full sync
        }
      }
    }

    // Re-read any local unsynced ops created WHILE Drive network I/O was in flight
    // so mid-sync user edits are never overwritten by an older snapshot.
    // Note: ignore ops already pending from failed MCP uploads in this pass so we
    // never spin-loop synchronously when the network is down.
    bool isBlockedPluginEntity(String entityType, String entityId) {
      if (!FinaMapSyncPolicy.isDeltaSyncEnabled &&
          FinaMapSyncPolicy.isFinaMapEntity(entityType, entityId)) {
        return true;
      }
      if (!AiCopilotSyncPolicy.isDeltaSyncEnabled &&
          AiCopilotSyncPolicy.isAiCopilotEntity(entityType, entityId)) {
        return true;
      }
      return false;
    }

    final anyPluginSyncDisabled = !FinaMapSyncPolicy.isDeltaSyncEnabled ||
        !AiCopilotSyncPolicy.isDeltaSyncEnabled;

    final rawMidFlightUnsynced = await localStore.getUnsyncedOps();
    final midFlightUnsynced = !anyPluginSyncDisabled
        ? rawMidFlightUnsynced
        : rawMidFlightUnsynced
            .where((op) => !isBlockedPluginEntity(op.entityType, op.entityId))
            .toList(growable: false);

    // Filter out local entries for plugins whose Delta Sync is OFF,
    // while preserving remote entries verbatim during compaction.
    final filteredLocalSnapshot = !anyPluginSyncDisabled
        ? localSnapshot
        : LedgerSnapshot(
            version: localSnapshot.version,
            compactedAt: localSnapshot.compactedAt,
            lastHlc: localSnapshot.lastHlc,
            entities: Map<String, SyncEntityRecord>.fromEntries(
              localSnapshot.entities.entries.where((e) =>
                  !isBlockedPluginEntity(
                    e.value.entityType,
                    e.value.entityId,
                  )),
            ),
          );

    // Merge local + remote snapshot entities + remote, freshly-pushed, and mid-flight ops via LWW
    final baseMerged = _mergeSnapshots(filteredLocalSnapshot, remoteSnapshot);
    var finalMerged = baseMerged.applyOps([...remoteOps, ...pushedOps]);
    if (anyPluginSyncDisabled) {
      final remoteOnlyBlocked = remoteSnapshot.applyOps(
        remoteOps.where(
            (op) => isBlockedPluginEntity(op.entityType, op.entityId)),
      );
      final preservedEntities =
          Map<String, SyncEntityRecord>.from(finalMerged.entities);
      for (final entry in remoteOnlyBlocked.entities.entries) {
        if (isBlockedPluginEntity(
          entry.value.entityType,
          entry.value.entityId,
        )) {
          preservedEntities[entry.key] = entry.value;
        }
      }
      finalMerged = LedgerSnapshot(
        version: finalMerged.version,
        compactedAt: finalMerged.compactedAt,
        lastHlc: finalMerged.lastHlc,
        entities: preservedEntities,
      );
    }
    var safeLocalMerged = midFlightUnsynced.isEmpty
        ? finalMerged
        : finalMerged.applyOps(midFlightUnsynced);
    await localStore.applyMergedSnapshot(safeLocalMerged);

    // 3b. Safely backfill historical transactions/pending/rules that exist
    // locally but are completely absent from the merged snapshot (including
    // remote delete tombstones, so deleted records are NEVER resurrected).
    final backfilledCount =
        await localStore.ensureMissingHistoryOps(clock, safeLocalMerged);
    if (backfilledCount > 0) {
      final backfilledPushed = await _pushUnsyncedOps();
      if (backfilledPushed.isNotEmpty) {
        pushedOps.addAll(backfilledPushed);
        finalMerged = finalMerged.applyOps(backfilledPushed);
        safeLocalMerged = safeLocalMerged.applyOps(backfilledPushed);
        await localStore.applyMergedSnapshot(safeLocalMerged);
      }
    }

    // 4. Auto Compaction if > 50 files OR > 50 ops OR > 7 days since last compaction
    final age = _nowUtc().difference(remoteSnapshot.compactedAt);
    final needsCompaction =
        changelogFiles.length > compactionFileThreshold ||
            remoteOps.length > compactionFileThreshold ||
            (changelogFiles.isNotEmpty && age >= compactionMaxAge);

    var compacted = false;
    var removedCount = 0;
    if (needsCompaction) {
      final compactedSnapshot = LedgerSnapshot(
        version: finalMerged.version,
        compactedAt: _nowUtc(),
        lastHlc: finalMerged.lastHlc,
        entities: finalMerged.entities,
      );
      await gateway.writeAtomicSnapshot(compactedSnapshot);
      final idsToDelete = changelogFiles.map((e) => e.id).toList();
      await gateway.deleteChangelogFiles(idsToDelete);
      final postCompactLocal = midFlightUnsynced.isEmpty
          ? compactedSnapshot
          : compactedSnapshot.applyOps(midFlightUnsynced);
      await localStore.applyMergedSnapshot(postCompactLocal);
      compacted = true;
      removedCount = idsToDelete.length;
    }

    return SyncRunResult(
      pushedOps: pushedOps.length,
      pulledOps: remoteOps.length,
      compacted: compacted,
      compactedFilesRemoved: removedCount,
      mcpInboxConsumed: mcpConsumed,
      snapshot: await localStore.readLocalSnapshot(),
    );
  }

  /// Replaces the Drive snapshot and changelog with a clean authoritative snapshot
  /// built strictly from this device's current local SQLite database. Any entities
  /// present on remote that no longer exist locally are emitted as tombstones with
  /// a strictly newer HLC so other devices remove stale ghosts on their next sync.
  Future<SyncRunResult> forcePushCleanSnapshot() async {
    var waitCount = 0;
    while (_isSyncing && waitCount < 50) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      waitCount++;
    }
    _isSyncing = true;
    try {
      final remoteSnapshot = await gateway.readLatestSnapshot();
      final changelogFiles = await gateway.listChangelogFiles();
      final localBase = await localStore.readLocalSnapshot();
      if (localBase.lastHlc.isNotEmpty) {
        try {
          clock.receive(HlcTimestamp.parse(localBase.lastHlc));
        } catch (_) {}
      }
      if (remoteSnapshot != null && remoteSnapshot.lastHlc.isNotEmpty) {
        try {
          clock.receive(HlcTimestamp.parse(remoteSnapshot.lastHlc));
        } catch (_) {}
      }

      var mergedRemote =
          remoteSnapshot ?? LedgerSnapshot.empty(now: _nowUtc());
      final remoteOps = <DeltaOp>[];
      for (final file in changelogFiles) {
        for (final op in _decodeChangelogFile(file.content)) {
          try {
            clock.receive(HlcTimestamp.parse(op.hlcTimestamp));
            remoteOps.add(op);
          } catch (_) {}
        }
      }
      if (remoteOps.isNotEmpty) {
        mergedRemote = mergedRemote.applyOps(remoteOps);
      }

      final cleanSnapshot = await localStore.buildCleanSnapshotFromLocal(
        clock,
        previousRemoteSnapshot: mergedRemote,
      );
      await gateway.writeAtomicSnapshot(cleanSnapshot);
      final idsToDelete = changelogFiles.map((e) => e.id).toList();
      if (idsToDelete.isNotEmpty) {
        await gateway.deleteChangelogFiles(idsToDelete);
      }
      await localStore.replaceWithCleanSnapshot(cleanSnapshot);

      return SyncRunResult(
        pushedOps: cleanSnapshot.entities.length,
        pulledOps: 0,
        compacted: true,
        compactedFilesRemoved: idsToDelete.length,
        mcpInboxConsumed: 0,
        snapshot: cleanSnapshot,
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// Fetches read-only counts comparing this device's local SQLite database
  /// against the current Google Drive snapshot + pending changelog files.
  Future<SyncComparisonReport> compareLocalAndRemote() async {
    final localCounts = await localStore.countLocalEntities();
    final remoteSnapshot = await gateway.readLatestSnapshot();
    final changelogFiles = await gateway.listChangelogFiles();
    var mergedRemote =
        remoteSnapshot ?? LedgerSnapshot.empty(now: _nowUtc());
    final remoteOps = <DeltaOp>[];
    for (final file in changelogFiles) {
      remoteOps.addAll(_decodeChangelogFile(file.content));
    }
    if (remoteOps.isNotEmpty) {
      mergedRemote = mergedRemote.applyOps(remoteOps);
    }
    return SyncComparisonReport(
      local: localCounts,
      remote: SyncEntityCounts.fromSnapshot(mergedRemote),
      changelogFilesCount: changelogFiles.length,
      remoteCompactedAt: remoteSnapshot?.compactedAt,
      hasRemoteSnapshot: remoteSnapshot != null,
    );
  }

  /// Decodes either a legacy single-op changelog JSON file or a v1 batch file
  /// (`{"batch_version": 1, "ops": [...]}`).
  static List<DeltaOp> _decodeChangelogFile(String content) {
    try {
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) {
        final opsRaw = decoded['ops'];
        if (opsRaw is List) {
          final out = <DeltaOp>[];
          for (final item in opsRaw) {
            if (item is Map<String, dynamic>) {
              try {
                out.add(DeltaOp.fromJson(item));
              } catch (_) {}
            } else if (item is Map) {
              try {
                out.add(DeltaOp.fromJson(Map<String, dynamic>.from(item)));
              } catch (_) {}
            }
          }
          return out;
        }
        return [DeltaOp.fromJson(decoded)];
      }
    } catch (_) {
      // Ignore corrupt single changelog file rather than failing full sync.
    }
    return const [];
  }

  Future<List<DeltaOp>> _pushUnsyncedOps() async {
    final allUnsynced = await localStore.getUnsyncedOps();
    final unsynced = (FinaMapSyncPolicy.isDeltaSyncEnabled &&
            AiCopilotSyncPolicy.isDeltaSyncEnabled)
        ? allUnsynced
        : allUnsynced
            .where((op) =>
                (FinaMapSyncPolicy.isDeltaSyncEnabled ||
                    !FinaMapSyncPolicy.isFinaMapEntity(
                        op.entityType, op.entityId)) &&
                (AiCopilotSyncPolicy.isDeltaSyncEnabled ||
                    !AiCopilotSyncPolicy.isAiCopilotEntity(
                        op.entityType, op.entityId)))
            .toList(growable: false);
    if (unsynced.isEmpty) return const [];
    final pushed = <DeltaOp>[];
    final pushedIds = <String>[];

    if (unsynced.length >= batchUploadThreshold) {
      for (var i = 0; i < unsynced.length; i += maxOpsPerBatchFile) {
        final end = (i + maxOpsPerBatchFile < unsynced.length)
            ? i + maxOpsPerBatchFile
            : unsynced.length;
        final chunk = unsynced.sublist(i, end);
        final first = chunk.first;
        final last = chunk.last;
        final shortId = last.opId.length >= 8
            ? last.opId.substring(0, 8)
            : last.opId;
        final fileName =
            'batch_${first.hlcTimestamp}_${first.deviceId}_$shortId.json'
                .replaceAll(':', '-');
        final body = jsonEncode(<String, dynamic>{
          'batch_version': 1,
          'device_id': first.deviceId,
          'count': chunk.length,
          'ops': chunk.map((op) => op.toJson()).toList(growable: false),
        });
        await gateway.uploadChangelogFile(fileName, body);
        pushed.addAll(chunk);
        pushedIds.addAll(chunk.map((op) => op.opId));
      }
    } else {
      for (final op in unsynced) {
        await gateway.uploadChangelogFile(
          op.driveFileName,
          jsonEncode(op.toJson()),
        );
        pushed.add(op);
        pushedIds.add(op.opId);
      }
    }

    if (pushedIds.isNotEmpty) {
      await localStore.markOpsSynced(pushedIds, _nowUtc());
    }
    return pushed;
  }

  LedgerSnapshot _mergeSnapshots(LedgerSnapshot a, LedgerSnapshot b) {
    final merged = Map<String, SyncEntityRecord>.from(a.entities);
    for (final entry in b.entities.entries) {
      final existing = merged[entry.key];
      if (existing == null || entry.value.winsOver(existing)) {
        merged[entry.key] = entry.value;
      }
    }
    String latestHlc = a.lastHlc;
    if (b.lastHlc.isNotEmpty) {
      if (latestHlc.isEmpty ||
          HlcTimestamp.parse(b.lastHlc)
                  .compareTo(HlcTimestamp.parse(latestHlc)) >
              0) {
        latestHlc = b.lastHlc;
      }
    }
    final newerCompacted = a.compactedAt.isAfter(b.compactedAt)
        ? a.compactedAt
        : b.compactedAt;
    return LedgerSnapshot(
      version: a.version > b.version ? a.version : b.version,
      compactedAt: newerCompacted,
      lastHlc: latestHlc,
      entities: merged,
    );
  }
}

enum SyncUiPhase { idle, syncing, offline, needsReauth, error }

class SyncUiState {
  final SyncUiPhase phase;
  final DateTime? lastSyncedAt;
  final int pendingLocalOps;
  final int syncRevision;
  final String? message;

  const SyncUiState({
    required this.phase,
    this.lastSyncedAt,
    this.pendingLocalOps = 0,
    this.syncRevision = 0,
    this.message,
  });

  SyncUiState copyWith({
    SyncUiPhase? phase,
    DateTime? lastSyncedAt,
    int? pendingLocalOps,
    int? syncRevision,
    String? message,
    bool clearMessage = false,
  }) {
    return SyncUiState(
      phase: phase ?? this.phase,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      pendingLocalOps: pendingLocalOps ?? this.pendingLocalOps,
      syncRevision: syncRevision ?? this.syncRevision,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

/// Coordinates debounced change sync (5-10s), resume sync, pull-to-refresh,
/// and periodic WorkManager callbacks.
class SyncController extends StateNotifier<SyncUiState> {
  final DeltaSyncEngine _engine;
  final Duration debounceDuration;
  final bool Function()? canAutoSync;
  Timer? _debounceTimer;

  SyncController(
    this._engine, {
    this.debounceDuration = const Duration(seconds: 6),
    this.canAutoSync,
  }) : super(const SyncUiState(phase: SyncUiPhase.idle));

  void notifyLocalMutation() {
    if (canAutoSync != null && !canAutoSync!()) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounceDuration, () {
      if (canAutoSync != null && !canAutoSync!()) return;
      syncNow(trigger: 'debounced_mutation');
    });
  }

  Future<void> onAppResumed() async {
    if (canAutoSync != null && !canAutoSync!()) return;
    await syncNow(trigger: 'app_resumed');
  }

  Future<void> onPullToRefresh() => syncNow(trigger: 'pull_to_refresh');

  Future<void> onWorkManagerTick() async {
    if (canAutoSync != null && !canAutoSync!()) return;
    await syncNow(trigger: 'work_manager');
  }

  Future<SyncRunResult?> syncNow({String trigger = 'manual'}) async {
    state = state.copyWith(phase: SyncUiPhase.syncing, clearMessage: true);
    try {
      final result = await _engine.syncNow();
      final pending = await _engine.localStore.getUnsyncedOps();
      state = state.copyWith(
        phase: SyncUiPhase.idle,
        lastSyncedAt: DateTime.now().toUtc(),
        pendingLocalOps: pending.length,
        syncRevision: state.syncRevision + 1,
        message: result.compacted
            ? 'v2.sync.synced_and_compacted'
                .tr(args: ['${result.compactedFilesRemoved}'])
            : 'v2.sync.synced_with_trigger'.tr(args: [_triggerLabel(trigger)]),
      );
      return result;
    } on AuthReauthRequiredException catch (e) {
      state = state.copyWith(
        phase: SyncUiPhase.needsReauth,
        message: e.message,
      );
      return null;
    } on SyncNetworkException catch (e) {
      state = state.copyWith(
        phase: SyncUiPhase.offline,
        message: e.message,
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        phase: SyncUiPhase.error,
        message: e.toString(),
      );
      return null;
    }
  }

  Future<SyncRunResult?> forcePushCleanSnapshot({
    bool isVietnamese = false,
  }) async {
    _debounceTimer?.cancel();
    state = state.copyWith(phase: SyncUiPhase.syncing, clearMessage: true);
    try {
      final result = await _engine.forcePushCleanSnapshot();
      final pending = await _engine.localStore.getUnsyncedOps();
      state = state.copyWith(
        phase: SyncUiPhase.idle,
        lastSyncedAt: DateTime.now().toUtc(),
        pendingLocalOps: pending.length,
        syncRevision: state.syncRevision + 1,
        message: isVietnamese
            ? 'Đã đẩy snapshot sạch từ máy này (${result.compactedFilesRemoved} file cũ đã dọn).'
            : 'Pushed clean snapshot from this device (${result.compactedFilesRemoved} old changelog files cleared).',
      );
      return result;
    } on AuthReauthRequiredException catch (e) {
      state = state.copyWith(
        phase: SyncUiPhase.needsReauth,
        message: e.message,
      );
      return null;
    } on SyncNetworkException catch (e) {
      state = state.copyWith(
        phase: SyncUiPhase.offline,
        message: e.message,
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        phase: SyncUiPhase.error,
        message: e.toString(),
      );
      return null;
    }
  }

  static String _triggerLabel(String trigger) {
    switch (trigger) {
      case 'manual':
        return 'v2.sync.trigger_manual'.tr();
      case 'debounced_mutation':
        return 'v2.sync.trigger_auto'.tr();
      case 'app_resumed':
        return 'v2.sync.trigger_resume'.tr();
      case 'pull_to_refresh':
        return 'v2.sync.trigger_refresh'.tr();
      case 'work_manager':
        return 'v2.sync.trigger_background'.tr();
      default:
        return trigger;
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}

final v2HlcClockProvider = Provider<HlcClock>((ref) {
  final clock = HlcClock(deviceId: resolveV2DeviceId());
  V2ChangelogRecorder.attachClock(clock);
  return clock;
});

final localDeltaStoreProvider = Provider<LocalDeltaStore>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db != null) {
    return DriftLocalDeltaStore(db, clock: ref.watch(v2HlcClockProvider));
  }
  return InMemoryLocalDeltaStore();
});

final driveSyncGatewayProvider = Provider<DriveSyncGateway>((ref) {
  final authService = ref.watch(authServiceProvider);
  return GoogleDriveRestGateway(authService: authService);
});

final deltaSyncEngineProvider = Provider<DeltaSyncEngine>((ref) {
  return DeltaSyncEngine(
    gateway: ref.watch(driveSyncGatewayProvider),
    localStore: ref.watch(localDeltaStoreProvider),
    clock: ref.watch(v2HlcClockProvider),
  );
});

final syncControllerProvider =
    StateNotifierProvider<SyncController, SyncUiState>((ref) {
  return SyncController(
    ref.watch(deltaSyncEngineProvider),
    canAutoSync: () =>
        kEnableV2DeltaSync && ref.read(authControllerProvider).canSync,
  );
});

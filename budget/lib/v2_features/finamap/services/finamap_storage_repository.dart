import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_stay_detector.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:uuid/uuid.dart';

/// Per-entity repository for FinaMap backed by `PluginStorageEntries` and
/// transactional outbox writes (`setPluginStorageValueAtomic` /
/// `removePluginStorageKeyAtomic`).
///
/// Key layout:
/// - `pl:<placeId>` — saved place (coordinates nullable)
/// - `lk:<transactionPk>` — 1 tx -> at most 1 place
/// - `mu:<regionCode>` — manual / GPS mark for 34 VN provinces or countries
/// - `meta:clear_epoch` — global generation counter for clearing pixel history
/// - `px:<deviceId>:e<epoch>:y<YYYY>:<part>` — append-only immutable pixel bucket
/// - `np:<pendingId>` — durable notification/voice location hint (before ACK)
class FinaMapStorageRepository {
  static const Uuid _uuid = Uuid();

  final FinanceDatabase db;
  final Future<String> Function()? _deviceIdProvider;
  String? _cachedDeviceId;

  FinaMapStorageRepository(
    this.db, {
    Future<String> Function()? deviceIdProvider,
  }) : _deviceIdProvider = deviceIdProvider;

  static String placeKey(String placeId) => '$kFinaMapPrefixPlace$placeId';
  static String linkKey(String txPk) => '$kFinaMapPrefixTxLink$txPk';
  static String manualRegionKey(String regionCode) =>
      '$kFinaMapPrefixManualRegion$regionCode';
  static String pendingHintKey(String pendingId) =>
      '$kFinaMapPrefixPendingHint$pendingId';

  Future<String> resolveDeviceId() async {
    final cached = _cachedDeviceId;
    if (cached != null && cached.isNotEmpty) return cached;
    if (_deviceIdProvider != null) {
      final provided = (await _deviceIdProvider!()).trim();
      if (provided.isNotEmpty) {
        _cachedDeviceId = provided;
        return provided;
      }
    }
    _cachedDeviceId = _uuid.v4();
    return _cachedDeviceId!;
  }

  // ---------------------------------------------------------------------------
  // Places (`pl:<placeId>`)
  // ---------------------------------------------------------------------------

  Future<List<FinaMapPlace>> listPlaces({bool includeDeleted = false}) async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixPlace,
    );
    final out = <FinaMapPlace>[];
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final place = FinaMapPlace.fromJson(decoded);
      if (place.placeId.isEmpty) continue;
      if (!includeDeleted && place.deleted) continue;
      out.add(place);
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  Future<FinaMapPlace?> getPlace(String placeId) async {
    final raw = await db.getPluginStorageValue(
      kFinaMapPluginId,
      placeKey(placeId),
    );
    if (raw == null) return null;
    final decoded = _tryDecodeMap(raw);
    if (decoded == null) return null;
    final place = FinaMapPlace.fromJson(decoded);
    return place.deleted ? null : place;
  }

  Future<FinaMapPlace> savePlace(FinaMapPlace place) async {
    final safeId = place.placeId.trim().isEmpty ? _uuid.v4() : place.placeId;
    final normalized = FinaMapPlace(
      placeId: safeId,
      name: place.name.trim(),
      address: place.address.trim(),
      lat: place.hasCoordinates ? place.lat : null,
      lng: place.hasCoordinates ? place.lng : null,
      brandId: place.brandId,
      categoryTag: place.categoryTag,
      note: place.note.trim(),
      createdAt: place.createdAt.toUtc(),
      updatedAt: DateTime.now().toUtc(),
      hadLinkedTransactions: place.hadLinkedTransactions,
      nudgeMuted: place.nudgeMuted,
      visitCount: place.visitCount,
      lastVisitedAt: place.lastVisitedAt,
      schemaV: place.schemaV,
      deleted: place.deleted,
    );
    await db.setPluginStorageValueAtomic(
      kFinaMapPluginId,
      placeKey(safeId),
      jsonEncode(normalized.toJson()),
    );
    FinaMapRuntime.instance.notifyDataChanged();
    return normalized;
  }

  Future<void> _writePlaceTombstone(FinaMapPlace place) async {
    await db.removePluginStorageKeyAtomic(
      kFinaMapPluginId,
      placeKey(place.placeId),
    );
  }

  /// Deletes a place. Default safe mode only removes the place and its links.
  /// When [deleteLinkedTransactions] is `true`, the linked transactions are
  /// deleted explicitly as requested by the user.
  Future<int> deletePlace(
    String placeId, {
    required bool deleteLinkedTransactions,
  }) async {
    final links = await listLinksForPlace(placeId);
    final txPks = links.map((l) => l.transactionPk).toList(growable: false);

    // Remove all links first so transaction deletion hook does not double-process.
    for (final txPk in txPks) {
      await db.removePluginStorageKeyAtomic(
        kFinaMapPluginId,
        linkKey(txPk),
      );
    }

    int deletedTxCount = 0;
    if (deleteLinkedTransactions && txPks.isNotEmpty) {
      final res = await db.deleteTransactions(txPks);
      deletedTxCount = res is int ? res : txPks.length;
    }

    final existing = await getPlace(placeId);
    if (existing != null) {
      await _writePlaceTombstone(existing);
    } else {
      await db.removePluginStorageKeyAtomic(
        kFinaMapPluginId,
        placeKey(placeId),
      );
    }
    FinaMapRuntime.instance.notifyDataChanged();
    return deletedTxCount;
  }

  // ---------------------------------------------------------------------------
  // Links (`lk:<transactionPk>`) — strictly 1 tx -> at most 1 place
  // ---------------------------------------------------------------------------

  Future<List<FinaMapTxLink>> listAllLinks(
      {bool includeDeleted = false}) async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixTxLink,
    );
    final out = <FinaMapTxLink>[];
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final link = FinaMapTxLink.fromJson(decoded);
      if (link.transactionPk.isEmpty || link.placeId.isEmpty) continue;
      if (!includeDeleted && link.deleted) continue;
      out.add(link);
    }
    return out;
  }

  Future<FinaMapTxLink?> getLinkForTransaction(String transactionPk) async {
    final raw = await db.getPluginStorageValue(
      kFinaMapPluginId,
      linkKey(transactionPk),
    );
    if (raw == null) return null;
    final decoded = _tryDecodeMap(raw);
    if (decoded == null) return null;
    final link = FinaMapTxLink.fromJson(decoded);
    return link.deleted ? null : link;
  }

  Future<List<FinaMapTxLink>> listLinksForPlace(String placeId) async {
    final all = await listAllLinks();
    return all.where((l) => l.placeId == placeId).toList(growable: false);
  }

  Future<void> linkTransactionToPlace({
    required String transactionPk,
    required String placeId,
    String source = 'manual',
  }) async {
    final now = DateTime.now().toUtc();
    final previous = await getLinkForTransaction(transactionPk);

    final link = FinaMapTxLink(
      transactionPk: transactionPk,
      placeId: placeId,
      linkedAt: previous?.linkedAt ?? now,
      updatedAt: now,
      source: source,
    );
    await db.setPluginStorageValueAtomic(
      kFinaMapPluginId,
      linkKey(transactionPk),
      jsonEncode(link.toJson()),
    );

    final targetPlace = await getPlace(placeId);
    if (targetPlace != null && !targetPlace.hadLinkedTransactions) {
      await savePlace(targetPlace.copyWith(hadLinkedTransactions: true));
    }

    // If re-assigned away from another place that now has 0 transactions, auto-remove it.
    if (previous != null && previous.placeId != placeId) {
      await _autoCleanupIfEmptyPlace(previous.placeId);
    }
    FinaMapRuntime.instance.notifyDataChanged();
  }

  Future<void> linkTransactionsBatch({
    required List<String> transactionPks,
    required String placeId,
    String source = 'batch',
  }) async {
    for (final txPk in transactionPks.toSet()) {
      await linkTransactionToPlace(
        transactionPk: txPk,
        placeId: placeId,
        source: source,
      );
    }
  }

  Future<void> unlinkTransaction(String transactionPk) async {
    final existing = await getLinkForTransaction(transactionPk);
    if (existing == null) return;
    await db.removePluginStorageKeyAtomic(
      kFinaMapPluginId,
      linkKey(transactionPk),
    );
    await _autoCleanupIfEmptyPlace(existing.placeId);
    FinaMapRuntime.instance.notifyDataChanged();
  }

  /// Called when EZWallet deletes transactions anywhere in the app.
  /// Automatically removes places that previously had linked transactions and
  /// now drop to 0 remaining transactions (per plan Section 4.2).
  Future<void> deleteTransactionsCleanup(List<String> txPks) async {
    if (txPks.isEmpty) return;
    final affectedPlaceIds = <String>{};
    for (final txPk in txPks.toSet()) {
      final link = await getLinkForTransaction(txPk);
      if (link == null) continue;
      affectedPlaceIds.add(link.placeId);
      await db.removePluginStorageKeyAtomic(
        kFinaMapPluginId,
        linkKey(txPk),
      );
    }
    for (final placeId in affectedPlaceIds) {
      await _autoCleanupIfEmptyPlace(placeId);
    }
    if (affectedPlaceIds.isNotEmpty) {
      FinaMapRuntime.instance.notifyDataChanged();
    }
  }

  Future<void> _autoCleanupIfEmptyPlace(String placeId) async {
    final place = await getPlace(placeId);
    if (place == null || !place.hadLinkedTransactions) return;
    final remaining = await listLinksForPlace(placeId);
    if (remaining.isEmpty) {
      await _writePlaceTombstone(place);
    }
  }

  // ---------------------------------------------------------------------------
  // Manual / GPS Regions (`mu:<regionCode>`)
  // ---------------------------------------------------------------------------

  Future<List<FinaMapManualRegion>> listManualRegions() async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixManualRegion,
    );
    final out = <FinaMapManualRegion>[];
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final r = FinaMapManualRegion.fromJson(decoded);
      if (!r.deleted && r.regionCode.isNotEmpty) {
        out.add(r);
      }
    }
    return out;
  }

  Future<void> setRegionMarked({
    required String regionCode,
    required String regionType,
    required bool marked,
    String source = 'manual',
  }) async {
    final key = manualRegionKey(regionCode);
    if (!marked) {
      await db.removePluginStorageKeyAtomic(kFinaMapPluginId, key);
      FinaMapRuntime.instance.notifyDataChanged();
      return;
    }
    final now = DateTime.now().toUtc();
    final record = FinaMapManualRegion(
      regionCode: regionCode,
      regionType: regionType,
      source: source,
      markedAt: now,
      updatedAt: now,
    );
    await db.setPluginStorageValueAtomic(
      kFinaMapPluginId,
      key,
      jsonEncode(record.toJson()),
    );
    FinaMapRuntime.instance.notifyDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Clear Epoch (`meta:clear_epoch`) & Append-only Pixel Buckets (`px:...`)
  // ---------------------------------------------------------------------------

  Future<int> getClearEpoch() async {
    final raw = await db.getPluginStorageValue(
      kFinaMapPluginId,
      kFinaMapKeyClearEpoch,
    );
    if (raw == null) return 0;
    final decoded = _tryDecodeMap(raw);
    if (decoded == null) return 0;
    return FinaMapClearEpoch.fromJson(decoded).epoch;
  }

  Future<int> clearAllPixelHistory() async {
    final nextEpoch = (await getClearEpoch()) + 1;
    final meta = FinaMapClearEpoch(
      epoch: nextEpoch,
      updatedAt: DateTime.now().toUtc(),
    );
    await db.setPluginStorageValueAtomic(
      kFinaMapPluginId,
      kFinaMapKeyClearEpoch,
      jsonEncode(meta.toJson()),
    );
    await pruneOldEpochBuckets(minEpochInclusive: nextEpoch);
    FinaMapRuntime.instance.notifyDataChanged();
    return nextEpoch;
  }

  /// Removes all local pixel & track buckets belonging to `epoch < minEpochInclusive`.
  Future<int> pruneOldEpochBuckets({required int minEpochInclusive}) async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixPixelBucket,
    );
    int removed = 0;
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final bucket = FinaMapPixelBucket.fromJson(decoded);
      if (bucket.epoch < minEpochInclusive) {
        await db.removePluginStorageKeyAtomic(
          kFinaMapPluginId,
          row.storageKey,
        );
        removed++;
      }
    }
    final trackRows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixTrackBucket,
    );
    for (final row in trackRows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final bucket = FinaMapTrackBucket.fromJson(decoded);
      if (bucket.epoch < minEpochInclusive) {
        await db.removePluginStorageKeyAtomic(
          kFinaMapPluginId,
          row.storageKey,
        );
        removed++;
      }
    }
    return removed;
  }

  /// Appends [newCells] to this device's active unfrozen bucket for
  /// `(deviceId, clearEpoch, currentYear)`. When adding cells would exceed
  /// [maxBucketBytes], freezes the current bucket permanently and opens `part+1`.
  /// Never shuffles cells across already-written parts.
  Future<int> appendPixelCells(
    List<FinaMapPixelCell> newCells, {
    int? yearOverride,
    int maxBucketBytes = kFinaMapPixelBucketTargetBytes,
  }) async {
    if (newCells.isEmpty) return 0;
    final deviceId = await resolveDeviceId();
    final epoch = await getClearEpoch();
    final year = yearOverride ?? DateTime.now().year;
    final prefix = 'px:$deviceId:e$epoch:y$year:';

    final existingRows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      prefix,
    );

    FinaMapPixelBucket? activeBucket;
    int highestPart = -1;
    final knownKeys = <String>{};
    for (final row in existingRows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final b = FinaMapPixelBucket.fromJson(decoded);
      if (b.part > highestPart) highestPart = b.part;
      for (final c in PixelGridEngine.decodeCells(b.cellsEncoded)) {
        knownKeys.add(PixelGridEngine.cellKey(c.x, c.y));
      }
      if (!b.frozen && (activeBucket == null || b.part > activeBucket.part)) {
        activeBucket = b;
      }
    }

    // Deduplicate against already stored cells in this device/epoch/year.
    final pendingMap = <String, FinaMapPixelCell>{};
    for (final c in newCells) {
      final k = PixelGridEngine.cellKey(c.x, c.y);
      if (knownKeys.contains(k)) continue;
      final prev = pendingMap[k];
      if (prev == null || c.firstVisitedDay < prev.firstVisitedDay) {
        pendingMap[k] = c;
      }
    }
    if (pendingMap.isEmpty) return 0;

    final pending = pendingMap.values.toList();
    int addedCount = 0;
    int part = activeBucket?.part ?? (highestPart + 1);
    List<FinaMapPixelCell> currentCells = activeBucket != null
        ? PixelGridEngine.decodeCells(activeBucket.cellsEncoded).toList()
        : <FinaMapPixelCell>[];

    int cursor = 0;
    while (cursor < pending.length) {
      final startCursor = cursor;

      bool fitsCount(int take) {
        final batch = <FinaMapPixelCell>[
          ...currentCells,
          ...pending.sublist(startCursor, startCursor + take),
        ];
        final testBucket = FinaMapPixelBucket(
          deviceId: deviceId,
          epoch: epoch,
          year: year,
          part: part,
          frozen: false,
          zoomBase: kFinaMapBaseZoom,
          cellsEncoded: PixelGridEngine.encodeCells(batch),
          cellCount: batch.length,
          updatedAt: DateTime.now().toUtc(),
        );
        return PixelGridEngine.fitsWithinBucketBudget(
          testBucket.toJson(),
          maxBytes: maxBucketBytes,
        );
      }

      final remaining = pending.length - startCursor;
      int fitTake;
      if (fitsCount(remaining)) {
        fitTake = remaining;
      } else {
        int lo = 0;
        int hi = remaining;
        while (lo < hi) {
          final mid = (lo + hi + 1) >> 1;
          if (fitsCount(mid)) {
            lo = mid;
          } else {
            hi = mid - 1;
          }
        }
        fitTake = lo;
      }

      if (fitTake == 0 && currentCells.isNotEmpty) {
        // Freeze the existing bucket and spill into next part.
        final frozenBucket = FinaMapPixelBucket(
          deviceId: deviceId,
          epoch: epoch,
          year: year,
          part: part,
          frozen: true,
          zoomBase: kFinaMapBaseZoom,
          cellsEncoded: PixelGridEngine.encodeCells(currentCells),
          cellCount: currentCells.length,
          updatedAt: DateTime.now().toUtc(),
        );
        await db.setPluginStorageValueAtomic(
          kFinaMapPluginId,
          frozenBucket.storageKey,
          jsonEncode(frozenBucket.toJson()),
        );
        part++;
        currentCells = <FinaMapPixelCell>[];
        continue;
      }

      // Guard against a single impossibly large cell exceeding tiny test budgets.
      if (fitTake == 0 && currentCells.isEmpty) {
        fitTake = 1;
      }

      final candidateBatch = <FinaMapPixelCell>[
        ...currentCells,
        ...pending.sublist(startCursor, startCursor + fitTake),
      ];
      cursor = startCursor + fitTake;

      final hasMore = cursor < pending.length;
      final toSave = FinaMapPixelBucket(
        deviceId: deviceId,
        epoch: epoch,
        year: year,
        part: part,
        frozen: hasMore,
        zoomBase: kFinaMapBaseZoom,
        cellsEncoded: PixelGridEngine.encodeCells(candidateBatch),
        cellCount: candidateBatch.length,
        updatedAt: DateTime.now().toUtc(),
      );
      await db.setPluginStorageValueAtomic(
        kFinaMapPluginId,
        toSave.storageKey,
        jsonEncode(toSave.toJson()),
      );
      addedCount += fitTake;
      if (hasMore) {
        part++;
        currentCells = <FinaMapPixelCell>[];
      }
    }
    return addedCount;
  }

  /// Loads all active unlocked pixels whose `epoch >= meta:clear_epoch`.
  /// Automatically prunes stale old-epoch buckets synced back from offline devices.
  Future<Map<String, FinaMapPixelCell>> loadAllActivePixels({
    bool pruneStaleEpochs = true,
  }) async {
    final epoch = await getClearEpoch();
    if (pruneStaleEpochs) {
      await pruneOldEpochBuckets(minEpochInclusive: epoch);
    }
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixPixelBucket,
    );
    final merged = <String, FinaMapPixelCell>{};
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final bucket = FinaMapPixelBucket.fromJson(decoded);
      if (bucket.epoch < epoch) continue;
      for (final c in PixelGridEngine.decodeCells(bucket.cellsEncoded)) {
        final key = PixelGridEngine.cellKey(c.x, c.y);
        final existing = merged[key];
        if (existing == null || c.firstVisitedDay < existing.firstVisitedDay) {
          merged[key] = c;
        }
      }
    }
    return merged;
  }

  // ---------------------------------------------------------------------------
  // Bump-style Pending Stays (`st:<stayId>`)
  // ---------------------------------------------------------------------------

  static String pendingStayKey(String stayId) =>
      '$kFinaMapPrefixPendingStay$stayId';

  Future<void> savePendingStay(FinaMapPendingStay stay) async {
    final safeId = stay.stayId.trim().isEmpty ? _uuid.v4() : stay.stayId;
    final normalized = FinaMapPendingStay(
      stayId: safeId,
      lat: stay.lat,
      lng: stay.lng,
      arrivedAt: stay.arrivedAt.toUtc(),
      departedAt: stay.departedAt.toUtc(),
      durationMinutes: stay.durationMinutes,
      suggestedPois: stay.suggestedPois,
      status: stay.status,
    );
    await db.setPluginStorageValueAtomic(
      kFinaMapPluginId,
      pendingStayKey(safeId),
      jsonEncode(normalized.toJson()),
    );
    FinaMapRuntime.instance.notifyDataChanged();
  }

  Future<List<FinaMapPendingStay>> listPendingStays({
    bool pendingOnly = true,
  }) async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixPendingStay,
    );
    final out = <FinaMapPendingStay>[];
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final stay = FinaMapPendingStay.fromJson(decoded);
      if (stay.stayId.isEmpty) continue;
      if (pendingOnly && !stay.isPending) continue;
      out.add(stay);
    }
    out.sort((a, b) => b.arrivedAt.compareTo(a.arrivedAt));
    return out;
  }

  Future<void> updatePendingStayStatus(String stayId, String status) async {
    final raw = await db.getPluginStorageValue(
      kFinaMapPluginId,
      pendingStayKey(stayId),
    );
    if (raw == null) return;
    final decoded = _tryDecodeMap(raw);
    if (decoded == null) return;
    final stay = FinaMapPendingStay.fromJson(decoded);
    await savePendingStay(stay.copyWith(status: status));
  }

  Future<void> removePendingStay(String stayId) async {
    await db.removePluginStorageKeyAtomic(
      kFinaMapPluginId,
      pendingStayKey(stayId),
    );
    FinaMapRuntime.instance.notifyDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Chronological Track Points (`tr:<deviceId>:e<epoch>:y<YYYY>:<part>`)
  // ---------------------------------------------------------------------------

  Future<int> appendTrackPoints(
    List<FinaMapTrackPoint> incoming, {
    int? yearOverride,
    int maxBucketBytes = kFinaMapPixelBucketTargetBytes,
  }) async {
    if (incoming.isEmpty) return 0;
    final deviceId = await resolveDeviceId();
    final epoch = await getClearEpoch();
    final sorted = [...incoming]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final year = yearOverride ?? sorted.last.timestamp.toLocal().year;
    final prefix = '$kFinaMapPrefixTrackBucket$deviceId:e$epoch:y$year:';

    final existingRows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      prefix,
    );
    FinaMapTrackBucket? activeBucket;
    int highestPart = -1;
    for (final row in existingRows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final b = FinaMapTrackBucket.fromJson(decoded);
      if (b.part > highestPart) highestPart = b.part;
      if (!b.frozen && (activeBucket == null || b.part > activeBucket.part)) {
        activeBucket = b;
      }
    }

    int part = activeBucket?.part ?? (highestPart + 1);
    final currentPoints = activeBucket != null
        ? List<FinaMapTrackPoint>.from(activeBucket.points)
        : <FinaMapTrackPoint>[];
    FinaMapTrackPoint? lastPt = currentPoints.isNotEmpty ? currentPoints.last : null;

    final filtered = <FinaMapTrackPoint>[];
    for (final pt in sorted) {
      if (!pt.lat.isFinite || !pt.lng.isFinite) continue;
      if (pt.accuracy > 80.0) continue;
      if (lastPt != null) {
        final dist = FinaMapStayDetector.haversineMeters(
          lastPt.lat,
          lastPt.lng,
          pt.lat,
          pt.lng,
        );
        final dtSec = pt.timestamp.difference(lastPt.timestamp).inSeconds.abs();
        if (dist < 35.0 && dtSec < 120) continue;
      }
      filtered.add(pt);
      lastPt = pt;
    }
    if (filtered.isEmpty) return 0;

    int added = 0;
    int cursor = 0;
    while (cursor < filtered.length) {
      final takeBatch = <FinaMapTrackPoint>[...currentPoints];
      int taken = 0;
      while (cursor + taken < filtered.length) {
        takeBatch.add(filtered[cursor + taken]);
        if (takeBatch.length % 10 == 0 || cursor + taken == filtered.length - 1) {
          final probe = FinaMapTrackBucket(
            deviceId: deviceId,
            epoch: epoch,
            year: year,
            part: part,
            frozen: false,
            points: takeBatch,
            updatedAt: DateTime.now().toUtc(),
          );
          if (utf8.encode(jsonEncode(probe.toJson())).length > maxBucketBytes) {
            takeBatch.removeLast();
            break;
          }
        }
        taken++;
      }

      if (taken == 0 && currentPoints.isNotEmpty) {
        final frozenBucket = FinaMapTrackBucket(
          deviceId: deviceId,
          epoch: epoch,
          year: year,
          part: part,
          frozen: true,
          points: currentPoints,
          updatedAt: DateTime.now().toUtc(),
        );
        await db.setPluginStorageValueAtomic(
          kFinaMapPluginId,
          frozenBucket.storageKey,
          jsonEncode(frozenBucket.toJson()),
        );
        part++;
        currentPoints.clear();
        continue;
      }
      if (taken == 0) taken = 1;

      cursor += taken;
      final hasMore = cursor < filtered.length;
      final toSave = FinaMapTrackBucket(
        deviceId: deviceId,
        epoch: epoch,
        year: year,
        part: part,
        frozen: hasMore,
        points: takeBatch,
        updatedAt: DateTime.now().toUtc(),
      );
      await db.setPluginStorageValueAtomic(
        kFinaMapPluginId,
        toSave.storageKey,
        jsonEncode(toSave.toJson()),
      );
      added += taken;
      if (hasMore) {
        part++;
        currentPoints.clear();
      } else {
        currentPoints
          ..clear()
          ..addAll(takeBatch);
      }
    }
    return added;
  }

  Future<List<FinaMapTrackPoint>> loadAllTrackPoints() async {
    final epoch = await getClearEpoch();
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixTrackBucket,
    );
    final all = <FinaMapTrackPoint>[];
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final bucket = FinaMapTrackBucket.fromJson(decoded);
      if (bucket.epoch < epoch) continue;
      all.addAll(bucket.points);
    }
    all.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return all;
  }

  // ---------------------------------------------------------------------------
  // Durable Pending Notification / Voice Hints (`np:<pendingId>`)
  // ---------------------------------------------------------------------------

  Future<void> savePendingHint(FinaMapPendingSuggestion hint) async {
    final keyId = hint.pendingId ?? hint.suggestionId;
    await db.setPluginStorageValueAtomic(
      kFinaMapPluginId,
      pendingHintKey(keyId),
      jsonEncode(hint.toJson()),
      recordChangelog: false, // device-local transient inbox hint
    );
  }

  Future<FinaMapPendingSuggestion?> getPendingHint(String pendingId) async {
    final raw = await db.getPluginStorageValue(
      kFinaMapPluginId,
      pendingHintKey(pendingId),
    );
    if (raw == null) return null;
    final decoded = _tryDecodeMap(raw);
    if (decoded == null) return null;
    return FinaMapPendingSuggestion.fromJson(decoded);
  }

  Future<void> removePendingHint(String pendingId) async {
    await db.removePluginStorageKeyAtomic(
      kFinaMapPluginId,
      pendingHintKey(pendingId),
      recordChangelog: false,
    );
    FinaMapRuntime.instance.notifyDataChanged();
  }

  Future<List<FinaMapPendingSuggestion>> listPendingHints() async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixPendingHint,
    );
    final out = <FinaMapPendingSuggestion>[];
    for (final row in rows) {
      final decoded = _tryDecodeMap(row.valueJson);
      if (decoded == null) continue;
      final hint = FinaMapPendingSuggestion.fromJson(decoded);
      if (!hint.dismissed) out.add(hint);
    }
    return out;
  }

  /// Clears ALL places & tx links (keeps pixel exploration history).
  Future<int> clearAllPlacesAndLinks() async {
    int count = 0;
    for (final row in await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixTxLink,
    )) {
      await db.removePluginStorageKeyAtomic(kFinaMapPluginId, row.storageKey);
      count++;
    }
    for (final row in await db.listPluginStorageEntriesByPrefix(
      kFinaMapPluginId,
      kFinaMapPrefixPlace,
    )) {
      await db.removePluginStorageKeyAtomic(kFinaMapPluginId, row.storageKey);
      count++;
    }
    FinaMapRuntime.instance.notifyDataChanged();
    return count;
  }

  /// One-time safe cleanup for legacy data written before v5.38.0:
  /// 1. Removes broken links with empty or `"-1"` transactionPk (WITHOUT
  ///    deleting the place itself so e.g. "Nhà Trà" stays ready to re-link).
  /// 2. Splits legacy comma-stuffed place names into clean `name` + `address`
  ///    while preserving coordinates, timestamps, and metadata.
  Future<int> repairLegacyDanglingLinksAndNames() async {
    int repaired = 0;

    final links = await listAllLinks();
    for (final link in links) {
      final pk = link.transactionPk.trim();
      if (pk.isEmpty || pk == '-1') {
        await db.removePluginStorageKeyAtomic(
          kFinaMapPluginId,
          linkKey(link.transactionPk),
        );
        repaired++;
      }
    }

    final places = await listPlaces();
    for (final place in places) {
      if (!place.name.contains(',')) continue;
      final split = MultiSourcePoiService.splitPlaceNameAndAddress(
        place.name,
        existingAddress: place.address,
      );
      if (split.name.isNotEmpty && split.name != place.name) {
        await savePlace(
          FinaMapPlace(
            placeId: place.placeId,
            name: split.name,
            address: split.address,
            lat: place.lat,
            lng: place.lng,
            brandId: place.brandId,
            categoryTag: place.categoryTag,
            note: place.note,
            createdAt: place.createdAt,
            updatedAt: DateTime.now().toUtc(),
            hadLinkedTransactions: place.hadLinkedTransactions,
            nudgeMuted: place.nudgeMuted,
            visitCount: place.visitCount,
            lastVisitedAt: place.lastVisitedAt,
            schemaV: place.schemaV,
            deleted: place.deleted,
          ),
        );
        repaired++;
      }
    }

    if (repaired > 0) {
      FinaMapRuntime.instance.notifyDataChanged();
    }
    return repaired;
  }

  /// Emits delete tombstones for all FinaMap keys on Drive Delta Sync when the
  /// user switches Delta Sync OFF and explicitly selects "Delete remote data".
  Future<void> disableSyncWithChoice({
    required bool deleteRemoteDeltaSyncData,
    Future<void> Function()? runSyncNow,
  }) async {
    if (deleteRemoteDeltaSyncData) {
      final rows = await db.listPluginStorageEntriesByPrefix(
        kFinaMapPluginId,
        '',
      );
      await db.transaction(() async {
        for (final row in rows) {
          await db.into(db.syncChangelog).insert(
                // Keep local row intact, only emit remote delete tombstone!
                _buildRemoteDeleteOnly(row.storageKey),
              );
        }
      });
      if (runSyncNow != null) {
        await runSyncNow();
      }
    }
    await FinaMapSyncPolicy.setDeltaSyncEnabled(false);
  }

  SyncChangelogCompanion _buildRemoteDeleteOnly(String storageKey) {
    return V2ChangelogRecorder.buildPluginStorageDeleteCompanion(
      kFinaMapPluginId,
      storageKey,
    );
  }

  Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}

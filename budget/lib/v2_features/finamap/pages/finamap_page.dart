import 'dart:async';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_financial_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_regions_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_batch_create_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_batch_link_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_drag_pin_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_explore_tab.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_pixel_layer.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_place_detail_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_replay_bar.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_settings_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class FinaMapPage extends StatefulWidget {
  final bool showBackButton;

  const FinaMapPage({
    super.key,
    this.showBackButton = false,
  });

  @override
  State<FinaMapPage> createState() => _FinaMapPageState();
}

class _FinaMapPageState extends State<FinaMapPage> with WidgetsBindingObserver {
  static const LatLng _defaultCenter = LatLng(10.7769, 106.7009); // HCMC
  static const String _bundledAssetPath = 'assets/plugins/fina_map.ezplugin';
  static const String kReviewUnmappedLabel = 'Giao dịch cần ghim lại địa điểm';

  final MapController _mapController = MapController();
  late final FinaMapStorageRepository _repo;

  int _tabIndex = 0; // 0: Bản đồ, 1: Địa điểm, 2: Cần duyệt, 3: Khám phá
  double _currentZoom = 13.5;
  bool _loading = true;
  bool _reinstalling = false;
  bool _isRecording = false;
  bool _showReplay = false;
  bool _isReplayPlaying = false;
  int _replaySpeed = 1;
  int _replayDay = 0;
  int _minDay = 0;
  int _maxDay = 0;
  Timer? _replayTimer;
  String _placeSearchQuery = '';
  bool _syncDisclosed = true;

  List<FinaMapPlace> _places = const [];
  List<FinaMapTxLink> _links = const [];
  List<Transaction> _transactions = const [];
  Map<String, PlaceSpendingSummary> _spendingByPlace = const {};
  Map<String, FinaMapPixelCell> _pixels = const {};
  List<FinaMapPendingSuggestion> _pendingHints = const [];
  List<FinaMapRegionInfo> _provinces = const [];
  List<FinaMapRegionInfo> _countries = const [];
  Map<String, FinaMapManualRegion> _markedRegions = const {};
  String _primaryCurrency = 'VND';
  String _defaultWalletPk = '0';
  String _defaultCategoryPk = '0';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repo = FinaMapStorageRepository(
      database,
      deviceIdProvider: FinaMapNativeBridge.getOrCreateDeviceId,
    );
    _syncDisclosed = FinaMapSyncPolicy.isSyncDisclosed;
    FinaMapRuntime.instance.state.addListener(_onRuntimeChanged);
    FinaMapNativeBridge.attachFixListener(_onLiveLocationFix);
    unawaited(_initializeData());
  }

  @override
  void dispose() {
    _replayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    FinaMapRuntime.instance.state.removeListener(_onRuntimeChanged);
    FinaMapNativeBridge.attachFixListener(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_drainNativeFixesAndRefresh());
    }
  }

  void _onRuntimeChanged() {
    if (!mounted) return;
    setState(() {});
    unawaited(_loadData());
  }

  Future<void> _initializeData() async {
    await _drainNativeFixesAndRefresh();
    final perm = await FinaMapNativeBridge.getPermissionStatus();
    if (mounted) {
      setState(() => _isRecording = perm.serviceRunning);
    }
  }

  Future<void> _drainNativeFixesAndRefresh() async {
    if (FinaMapRuntime.instance.isLocationCaptureAllowed) {
      try {
        final buffered = await FinaMapNativeBridge.drainBufferedLocations();
        if (buffered.isNotEmpty) {
          final cells = <FinaMapPixelCell>[];
          final ids = <String>[];
          for (final fix in buffered) {
            if (fix.id.isNotEmpty) ids.add(fix.id);
            final accepted = PixelGridEngine.acceptFix(
              lat: fix.lat,
              lng: fix.lng,
              accuracyMeters: fix.accuracyMeters,
              capturedAt: fix.capturedAt.toLocal(),
            );
            if (accepted != null) cells.add(accepted);
          }
          if (cells.isNotEmpty) {
            await _repo.appendPixelCells(cells);
          }
          if (ids.isNotEmpty) {
            await FinaMapNativeBridge.ackBufferedLocations(ids);
          }
        }
      } catch (_) {
        // Non-fatal: keep buffered items intact for next retry.
      }
    }
    await _loadData();
  }

  Future<void> _onLiveLocationFix(FinaMapRawFix fix) async {
    if (!FinaMapRuntime.instance.isLocationCaptureAllowed) return;
    final accepted = PixelGridEngine.acceptFix(
      lat: fix.lat,
      lng: fix.lng,
      accuracyMeters: fix.accuracyMeters,
      capturedAt: fix.capturedAt.toLocal(),
    );
    if (accepted == null) return;
    await _repo.appendPixelCells([accepted]);
    if (fix.id.isNotEmpty) {
      await FinaMapNativeBridge.ackBufferedLocations([fix.id]);
    }
    if (mounted) {
      await _loadData();
    }
  }

  Future<void> _loadData() async {
    try {
      final places = await _repo.listPlaces();
      final links = await _repo.listAllLinks();
      final txRows = await database.select(database.transactions).get();
      final walletRows = await database.select(database.wallets).get();
      final catRows = await database.select(database.categories).get();
      final pixels = await _repo.loadAllActivePixels();
      final hints = await _repo.listPendingHints();
      final provinces = await FinaMapRegionsService.loadVnProvinces();
      final countries = await FinaMapRegionsService.loadWorldCountries();
      final manualRegions = await _repo.listManualRegions();

      final walletsByPk = {for (final w in walletRows) w.walletPk: w};
      final primaryCurrency =
          (appStateSettings['selectedCurrency'] ?? 'VND').toString();
      final spending = FinaMapFinancialService.computeSpendingByPlace(
        allTransactions: txRows,
        links: links,
        walletsByPk: walletsByPk,
        primaryCurrency: primaryCurrency,
      );

      int minDay = 0;
      int maxDay = 0;
      if (pixels.isNotEmpty) {
        final days = pixels.values.map((c) => c.firstVisitedDay).toList()..sort();
        minDay = days.first;
        maxDay = days.last;
      }

      if (!mounted) return;
      setState(() {
        _places = places;
        _links = links;
        _transactions = txRows;
        _primaryCurrency = primaryCurrency;
        _defaultWalletPk = walletRows.isNotEmpty
            ? walletRows.first.walletPk
            : (appStateSettings['selectedWalletPk']?.toString() ?? '0');
        _defaultCategoryPk = catRows.isNotEmpty ? catRows.first.categoryPk : '0';
        _spendingByPlace = spending;
        _pixels = pixels;
        _pendingHints = hints;
        _provinces = provinces;
        _countries = countries;
        _markedRegions = {for (final r in manualRegions) r.regionCode: r};
        _minDay = minDay;
        _maxDay = maxDay;
        if (!_showReplay || _replayDay < minDay || _replayDay > maxDay) {
          _replayDay = maxDay;
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reinstallMissingBundle() async {
    final t = FinaMapThemeHelper.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.bgElevated2,
        title: Text(
          'Tải lại gói dữ liệu FinaMap?',
          style: TextStyle(color: t.textPrimary, fontSize: 16),
        ),
        content: Text(
          'Khôi phục module bản đồ và danh sách 34 tỉnh/thành (QĐ 19/2025/QĐ-TTg) từ gói chính thức đi kèm ứng dụng. Địa điểm và lịch sử đã đồng bộ được giữ nguyên.',
          style: TextStyle(color: t.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Khôi phục'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _reinstalling = true);
    try {
      final byteData = await rootBundle.load(_bundledAssetPath);
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      final manager = PluginManager(database);
      await manager.installFromBytes(
        bytes,
        allowReinstallMissing: true,
        isOfficialSigned: true,
      );
      FinaMapRegionsService.clearCache();
      await FinaMapRuntime.instance.refresh(db: database, manager: manager);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã khôi phục gói dữ liệu FinaMap.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể khôi phục gói: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _reinstalling = false);
    }
  }

  Future<void> _toggleRecordingSession() async {
    if (!FinaMapRuntime.instance.isLocationCaptureAllowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể bắt đầu ghi khi gói dữ liệu bị thiếu hoặc plugin đã tắt.',
          ),
        ),
      );
      return;
    }

    if (_isRecording) {
      await FinaMapNativeBridge.stopTrackingSession();
      if (mounted) setState(() => _isRecording = false);
      return;
    }

    var perm = await FinaMapNativeBridge.getPermissionStatus();
    if (!perm.hasAnyLocationPermission) {
      perm = await FinaMapNativeBridge.requestForegroundPermission();
    }
    if (!perm.hasAnyLocationPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cần quyền vị trí foreground để ghi phiên di chuyển.'),
          ),
        );
      }
      return;
    }

    final started = await FinaMapNativeBridge.startTrackingSession();
    if (mounted) {
      setState(() => _isRecording = started);
      if (!started) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể khởi chạy phiên ghi vị trí.'),
          ),
        );
      }
    }
  }

  void _toggleReplay() {
    if (_pixels.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa có ô pixel nào để phát lại theo ngày.'),
        ),
      );
      return;
    }
    setState(() {
      _showReplay = !_showReplay;
      if (_showReplay) {
        _replayDay = _minDay;
        _isReplayPlaying = false;
      } else {
        _isReplayPlaying = false;
        _replayTimer?.cancel();
      }
    });
  }

  void _toggleReplayPlay() {
    if (_isReplayPlaying) {
      _replayTimer?.cancel();
      setState(() => _isReplayPlaying = false);
      return;
    }
    if (_replayDay >= _maxDay) {
      _replayDay = _minDay;
    }
    setState(() => _isReplayPlaying = true);
    _scheduleReplayTick();
  }

  void _scheduleReplayTick() {
    _replayTimer?.cancel();
    final intervalMs = (700 / _replaySpeed).round().clamp(80, 700);
    _replayTimer = Timer.periodic(Duration(milliseconds: intervalMs), (timer) {
      if (!mounted || !_isReplayPlaying) {
        timer.cancel();
        return;
      }
      if (_replayDay >= _maxDay) {
        timer.cancel();
        setState(() => _isReplayPlaying = false);
        return;
      }
      setState(() => _replayDay++);
    });
  }

  void _cycleReplaySpeed() {
    setState(() {
      _replaySpeed = _replaySpeed == 1
          ? 3
          : (_replaySpeed == 3 ? 10 : 1);
    });
    if (_isReplayPlaying) _scheduleReplayTick();
  }

  Future<void> _openAddPinSheet({FinaMapPlace? existing}) async {
    final result = await FinaMapDragPinSheet.show(
      context,
      savedPlaces: _places,
      initialPlaceId: existing?.placeId,
      initialName: existing?.name ?? '',
      initialAddress: existing?.address ?? '',
      initialLat: existing?.lat,
      initialLng: existing?.lng,
      initialCategoryTag: existing?.categoryTag ?? 'other',
      title: existing == null ? 'Ghim địa điểm mới' : 'Ghim lại / sửa địa điểm',
    );
    if (result == null) return;

    if (existing != null) {
      await _repo.savePlace(
        existing.copyWith(
          name: result.name.trim().isNotEmpty ? result.name.trim() : existing.name,
          address: result.address.trim(),
          lat: result.lat,
          lng: result.lng,
          clearCoordinates: !result.hasCoordinates,
          brandId: result.brandId,
          categoryTag: result.categoryTag,
        ),
      );
    } else if (result.existingPlaceId != null) {
      final target = await _repo.getPlace(result.existingPlaceId!);
      if (target != null) {
        await _repo.savePlace(
          target.copyWith(
            lat: result.lat,
            lng: result.lng,
            address: result.address.isNotEmpty ? result.address : target.address,
          ),
        );
      }
    } else {
      await _repo.savePlace(result.toNewPlace());
    }
    await _loadData();
    if (result.hasCoordinates && mounted && _tabIndex == 0) {
      _mapController.move(LatLng(result.lat!, result.lng!), 15.5);
    }
  }

  Future<void> _openPlaceDetail(FinaMapPlace place) async {
    final spending = _spendingByPlace[place.placeId] ??
        const PlaceSpendingSummary(grossExpensePrimary: 0, transactionCount: 0);
    final linkedCount =
        _links.where((l) => l.placeId == place.placeId && !l.deleted).length;

    final action = await FinaMapPlaceDetailSheet.show(
      context,
      place: place,
      spending: spending,
      linkedTxCount: linkedCount,
      primaryCurrency: _primaryCurrency,
    );
    if (action == null || !mounted) return;

    switch (action) {
      case PlaceDetailAction.dragPin:
        await _openAddPinSheet(existing: place);
        break;
      case PlaceDetailAction.linkExisting:
        final currentMap = {
          for (final l in _links)
            if (!l.deleted) l.transactionPk: l.placeId,
        };
        final pickedPks = await FinaMapBatchLinkSheet.show(
          context,
          place: place,
          allTransactions: _transactions,
          currentPlaceByTxPk: currentMap,
          primaryCurrency: _primaryCurrency,
        );
        if (pickedPks != null && pickedPks.isNotEmpty) {
          await _repo.linkTransactionsBatch(
            transactionPks: pickedPks,
            placeId: place.placeId,
          );
          await _loadData();
        }
        break;
      case PlaceDetailAction.batchCreate:
        final outcome = await FinaMapBatchCreateSheet.show(
          context,
          db: database,
          place: place,
          defaultWalletPk: _defaultWalletPk,
          defaultCategoryPk: _defaultCategoryPk,
        );
        if (outcome != null && outcome.createdCount > 0) {
          await _loadData();
        }
        break;
      case PlaceDetailAction.deletePlace:
        await _repo.deletePlace(
          place.placeId,
          deleteLinkedTransactions: false,
        );
        await _loadData();
        break;
      case PlaceDetailAction.deletePlaceAndTransactions:
        await _repo.deletePlace(
          place.placeId,
          deleteLinkedTransactions: true,
        );
        await _loadData();
        break;
    }
  }

  Future<void> _openSettings() async {
    await FinaMapSettingsSheet.show(
      context,
      repository: _repo,
      onDataChanged: () {
        unawaited(_loadData());
      },
      onClearLocalCache: () {
        setState(() {
          _pixels = const {};
        });
      },
    );
    if (mounted) {
      setState(() => _syncDisclosed = FinaMapSyncPolicy.isSyncDisclosed);
      await _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final runtime = FinaMapRuntime.instance.state.value;

    final unmappedCount = _places.where((p) => !p.hasCoordinates).length;
    final reviewBadge = unmappedCount + _pendingHints.length;

    return Scaffold(
      backgroundColor: t.bgBase,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(t, reviewBadge),
            if (runtime.isMissingFiles) _buildMissingFilesBanner(t),
            if (!_syncDisclosed) _buildSyncDisclosureBanner(t),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : IndexedStack(
                      index: _tabIndex,
                      children: [
                        _buildMapTab(t, runtime),
                        _buildPlacesTab(t),
                        _buildReviewTab(t),
                        FinaMapExploreTab(
                          provinces: _provinces,
                          countries: _countries,
                          markedByCode: _markedRegions,
                          isMissingFiles: runtime.isMissingFiles,
                          onToggleMark: (region, marked) async {
                            await _repo.setRegionMarked(
                              regionCode: region.code,
                              regionType: region.type,
                              marked: marked,
                            );
                            await _loadData();
                          },
                          onJumpToRegion: (region) {
                            setState(() => _tabIndex = 0);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              _mapController.move(
                                LatLng(region.lat, region.lng),
                                region.type == 'vn_province' ? 9.5 : 5.0,
                              );
                            });
                          },
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(dynamic t, int reviewBadge) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: t.bgBase,
        border: Border(bottom: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (widget.showBackButton)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(EzLucide.arrowLeft, size: 20, color: t.textPrimary),
                ),
              Icon(EzLucide.map, size: 19, color: t.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'FinaMap',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Cài đặt FinaMap',
                onPressed: _openSettings,
                icon: Icon(EzLucide.settings, size: 19, color: t.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _segTab(t, 0, 'Bản đồ'),
              const SizedBox(width: 6),
              _segTab(t, 1, 'Địa điểm'),
              const SizedBox(width: 6),
              _segTab(
                t,
                2,
                reviewBadge > 0 ? 'Cần duyệt ($reviewBadge)' : 'Cần duyệt',
              ),
              const SizedBox(width: 6),
              _segTab(t, 3, 'Khám phá'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segTab(dynamic t, int index, String label) {
    final active = _tabIndex == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _tabIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? t.accentSoft : t.bgElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? t.accent : t.borderSubtle,
              width: 0.75,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? t.accent : t.textSecondary,
              fontFeatures: FinaMapThemeHelper.tabularNums,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMissingFilesBanner(dynamic t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.warningSoft,
        border: Border(bottom: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      child: Row(
        children: [
          Icon(EzLucide.alertTriangle, size: 17, color: t.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Thiếu tệp gói dữ liệu. Đã tạm khóa ghi vị trí mới; vẫn xem và sửa dữ liệu đã đồng bộ.',
              style: TextStyle(fontSize: 12, color: t.warning),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _reinstalling ? null : _reinstallMissingBundle,
            child: Text(
              _reinstalling ? 'Đang tải...' : 'Tải lại gói',
              style: TextStyle(fontSize: 12, color: t.accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncDisclosureBanner(dynamic t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: t.accentSoft,
        border: Border(bottom: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      child: Row(
        children: [
          Icon(EzLucide.shieldCheck, size: 17, color: t.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'FinaMap mặc định đồng bộ qua Google Drive Delta Sync. Bạn có thể tắt trong Cài đặt bất cứ lúc nào.',
              style: TextStyle(fontSize: 12, color: t.textPrimary),
            ),
          ),
          TextButton(
            onPressed: _openSettings,
            child: Text('Cài đặt', style: TextStyle(fontSize: 12, color: t.accent)),
          ),
          TextButton(
            onPressed: () async {
              await FinaMapSyncPolicy.markSyncDisclosed();
              if (mounted) setState(() => _syncDisclosed = true);
            },
            child: Text(
              'Đã hiểu',
              style: TextStyle(fontSize: 12, color: t.textPrimary, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapTab(dynamic t, FinaMapRuntimeState runtime) {
    final mappedPlaces = _places.where((p) => p.hasCoordinates).toList();
    final markers = _buildMarkers(t, mappedPlaces);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final controlBottom = bottomInset > 56 ? bottomInset - 6 : bottomInset + 12;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            backgroundColor: t.bgBase,
            initialCenter: mappedPlaces.isNotEmpty
                ? LatLng(mappedPlaces.first.lat!, mappedPlaces.first.lng!)
                : _defaultCenter,
            initialZoom: _currentZoom,
            minZoom: 3,
            maxZoom: 19,
            onPositionChanged: (pos, _) {
              final z = pos.zoom;
              if (z != null && (z - _currentZoom).abs() >= 0.35 && mounted) {
                setState(() => _currentZoom = z);
              }
            },
          ),
          children: [
            FinaMapThemeHelper.buildBaseTileLayer(t),
            FinaMapPixelLayer(
              cells: _pixels.values,
              maxReplayDay: _showReplay ? _replayDay : null,
              fillColor: (t.accent as Color).withOpacity(0.28),
              borderColor: (t.accent as Color).withOpacity(0.55),
            ),
            MarkerLayer(markers: markers),
          ],
        ),
        Positioned(
          left: 10,
          bottom: _showReplay ? bottomInset + 122 : controlBottom,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: (t.surface as Color).withOpacity(0.88),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: t.borderSubtle, width: 0.75),
            ),
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 10.5, color: t.textTertiary),
            ),
          ),
        ),
        Positioned(
          left: 12,
          top: 12,
          child: Row(
            children: [
              Material(
                color: _isRecording ? t.accent : t.surface,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _toggleRecordingSession,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _isRecording ? t.accent : t.borderSubtle,
                        width: 0.75,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isRecording ? EzLucide.pause : EzLucide.navigation,
                          size: 15,
                          color: _isRecording ? Colors.white : t.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _isRecording ? 'Đang ghi phiên' : 'Ghi phiên',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _isRecording ? Colors.white : t.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: _showReplay ? t.accentSoft : t.surface,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _toggleReplay,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _showReplay ? t.accent : t.borderSubtle,
                        width: 0.75,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          EzLucide.history,
                          size: 15,
                          color: _showReplay ? t.accent : t.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Replay',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _showReplay ? t.accent : t.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 12,
          bottom: _showReplay ? bottomInset + 126 : controlBottom,
          child: FloatingActionButton.extended(
            heroTag: 'finamap_add_pin',
            backgroundColor: t.accent,
            foregroundColor: Colors.white,
            onPressed: () => _openAddPinSheet(),
            icon: const Icon(EzLucide.plus, size: 18),
            label: const Text(
              'Ghim địa điểm',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ),
        if (_showReplay)
          Positioned(
            left: 12,
            right: 12,
            bottom: bottomInset + 8,
            child: FinaMapReplayBar(
              minDay: _minDay,
              maxDay: _maxDay,
              currentDay: _replayDay,
              unlockedCount: FinaMapPixelLayer.filterByReplayDay(
                _pixels.values,
                _replayDay,
              ).length,
              isPlaying: _isReplayPlaying,
              speed: _replaySpeed,
              onDayChanged: (day) {
                setState(() => _replayDay = day.clamp(_minDay, _maxDay));
              },
              onTogglePlay: _toggleReplayPlay,
              onCycleSpeed: _cycleReplaySpeed,
              onClose: _toggleReplay,
            ),
          ),
      ],
    );
  }

  List<Marker> _buildMarkers(dynamic t, List<FinaMapPlace> mappedPlaces) {
    if (_currentZoom >= 14.0 || mappedPlaces.length <= 1) {
      return mappedPlaces
          .map(
            (place) => Marker(
              point: LatLng(place.lat!, place.lng!),
              width: 44,
              height: 44,
              child: GestureDetector(
                onTap: () => _openPlaceDetail(place),
                child: PlaceIconResolver.buildPlaceAvatar(
                  context: context,
                  place: place,
                  size: 36,
                ),
              ),
            ),
          )
          .toList(growable: false);
    }

    // Simple deterministic spatial grid clustering when zoom < 14.
    final cellDeg = _currentZoom >= 11
        ? 0.02
        : (_currentZoom >= 8 ? 0.15 : 1.0);
    final buckets = <String, List<FinaMapPlace>>{};
    for (final p in mappedPlaces) {
      final bx = (p.lat! / cellDeg).floor();
      final by = (p.lng! / cellDeg).floor();
      final key = '$bx:$by';
      buckets.putIfAbsent(key, () => <FinaMapPlace>[]).add(p);
    }

    final out = <Marker>[];
    for (final group in buckets.values) {
      if (group.length == 1) {
        final place = group.first;
        out.add(
          Marker(
            point: LatLng(place.lat!, place.lng!),
            width: 44,
            height: 44,
            child: GestureDetector(
              onTap: () => _openPlaceDetail(place),
              child: PlaceIconResolver.buildPlaceAvatar(
                context: context,
                place: place,
                size: 36,
              ),
            ),
          ),
        );
      } else {
        final avgLat = group.fold<double>(0, (s, e) => s + e.lat!) / group.length;
        final avgLng = group.fold<double>(0, (s, e) => s + e.lng!) / group.length;
        out.add(
          Marker(
            point: LatLng(avgLat, avgLng),
            width: 42,
            height: 42,
            child: GestureDetector(
              onTap: () {
                _mapController.move(
                  LatLng(avgLat, avgLng),
                  (_currentZoom + 2.5).clamp(14.0, 17.0),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  color: t.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.surface, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${group.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: FinaMapThemeHelper.tabularNums,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return out;
  }

  Widget _buildPlacesTab(dynamic t) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final normQ = MultiSourcePoiService.normalizeText(_placeSearchQuery);
    final filtered = _places.where((p) {
      if (normQ.isEmpty) return true;
      return MultiSourcePoiService.normalizeText(p.name).contains(normQ) ||
          MultiSourcePoiService.normalizeText(p.address).contains(normQ) ||
          MultiSourcePoiService.normalizeText(p.categoryTag).contains(normQ);
    }).toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: TextField(
            onChanged: (v) => setState(() => _placeSearchQuery = v),
            style: TextStyle(color: t.textPrimary, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'Tìm địa điểm, quán ăn, địa chỉ...',
              hintStyle: TextStyle(color: t.textTertiary, fontSize: 13),
              prefixIcon: Icon(EzLucide.search, size: 17, color: t.textSecondary),
              isDense: true,
              filled: true,
              fillColor: t.bgElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
              ),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Chưa có địa điểm nào. Chạm "Ghim địa điểm" trên bản đồ để bắt đầu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: t.textSecondary),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.only(bottom: bottomInset + 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => FinaMapThemeHelper.divider(t),
                  itemBuilder: (ctx, i) {
                    final place = filtered[i];
                    final spending = _spendingByPlace[place.placeId] ??
                        const PlaceSpendingSummary(
                          grossExpensePrimary: 0,
                          transactionCount: 0,
                        );
                    final linkedCount = _links
                        .where((l) => l.placeId == place.placeId && !l.deleted)
                        .length;
                    return InkWell(
                      onTap: () => _openPlaceDetail(place),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            PlaceIconResolver.buildPlaceAvatar(
                              context: context,
                              place: place,
                              size: 38,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    place.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: t.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    place.hasCoordinates
                                        ? (place.address.isNotEmpty
                                            ? place.address
                                            : '$linkedCount giao dịch gắn')
                                        : 'Chưa xác định trên bản đồ · $linkedCount giao dịch',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: place.hasCoordinates
                                          ? t.textSecondary
                                          : t.warning,
                                      fontFeatures: FinaMapThemeHelper.tabularNums,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  FinaMapThemeHelper.formatCurrency(
                                    spending.grossExpensePrimary,
                                    currency: _primaryCurrency,
                                  ),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: t.expense,
                                    fontFeatures: FinaMapThemeHelper.tabularNums,
                                  ),
                                ),
                                Text(
                                  '${spending.transactionCount} chi hợp lệ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: t.textTertiary,
                                    fontFeatures: FinaMapThemeHelper.tabularNums,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildReviewTab(dynamic t) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final unmappedPlaces = _places.where((p) => !p.hasCoordinates).toList();
    if (unmappedPlaces.isEmpty && _pendingHints.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Không có địa điểm hoặc gợi ý nào cần duyệt.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: t.textSecondary),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(14, 14, 14, bottomInset + 16),
      children: [
        if (unmappedPlaces.isNotEmpty) ...[
          Text(
            kReviewUnmappedLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: t.warning,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: FinaMapThemeHelper.cardDecoration(t),
            child: Column(
              children: [
                for (int i = 0; i < unmappedPlaces.length; i++) ...[
                  if (i > 0) FinaMapThemeHelper.divider(t),
                  _unmappedRow(t, unmappedPlaces[i]),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_pendingHints.isNotEmpty) ...[
          Text(
            'Gợi ý vị trí từ thông báo / giọng nói',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: FinaMapThemeHelper.cardDecoration(t),
            child: Column(
              children: [
                for (int i = 0; i < _pendingHints.length; i++) ...[
                  if (i > 0) FinaMapThemeHelper.divider(t),
                  _pendingHintRow(t, _pendingHints[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _unmappedRow(dynamic t, FinaMapPlace place) {
    final linkedCount =
        _links.where((l) => l.placeId == place.placeId && !l.deleted).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.location_off_outlined, size: 18, color: t.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                Text(
                  '$kReviewUnmappedLabel · $linkedCount giao dịch',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: t.textSecondary,
                    fontFeatures: FinaMapThemeHelper.tabularNums,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _openAddPinSheet(existing: place),
            child: Text(
              'Ghim ngay',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: t.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingHintRow(dynamic t, FinaMapPendingSuggestion hint) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(EzLucide.mapPin, size: 18, color: t.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hint.suggestedName,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                Text(
                  hint.source == 'notification'
                      ? 'Ghi nhận từ thông báo chi tiêu'
                      : 'Ghi nhận từ ${hint.source}',
                  style: TextStyle(fontSize: 11.5, color: t.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Bỏ qua gợi ý',
            onPressed: () async {
              await _repo.removePendingHint(hint.pendingId ?? hint.suggestionId);
              await _loadData();
            },
            icon: Icon(EzLucide.x, size: 16, color: t.textTertiary),
          ),
          TextButton(
            onPressed: () async {
              final saved = await _repo.savePlace(
                FinaMapPlace(
                  placeId: hint.suggestedPlaceId ?? '',
                  name: hint.suggestedName,
                  lat: hint.lat,
                  lng: hint.lng,
                  createdAt: hint.createdAt,
                  updatedAt: DateTime.now().toUtc(),
                ),
              );
              await _repo.removePendingHint(hint.pendingId ?? hint.suggestionId);
              await _loadData();
              if (mounted && saved.hasCoordinates) {
                setState(() => _tabIndex = 0);
                _mapController.move(LatLng(saved.lat!, saved.lng!), 15.5);
              }
            },
            child: Text(
              'Lưu',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: t.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

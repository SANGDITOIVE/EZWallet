import 'dart:async';
import 'dart:math' show Point;

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_financial_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_fog_geometry.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_pin_icon_renderer.dart';
import 'package:budget/v2_features/finamap/services/finamap_regions_service.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/services/finamap_vector_map_service.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_batch_create_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_batch_link_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_drag_pin_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_explore_tab.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_place_detail_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_replay_bar.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_settings_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_top_chrome.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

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

  static const String _fogSourceId = 'finamap-fog-source';
  static const String _fogLayerId = 'finamap-fog-layer';
  static const String _rimSourceId = 'finamap-rim-source';
  static const String _rimLayerId = 'finamap-rim-layer';
  static const String _farTrailSourceId = 'finamap-far-trail-source';
  static const String _farTrailLayerId = 'finamap-far-trail-layer';
  static const String _placesSourceId = 'finamap-places-source';
  static const String _placesIconLayerId = 'finamap-places-icon-layer';
  static const String _placesLabelLayerId = 'finamap-places-label-layer';

  MapLibreMapController? _mapController;
  bool _styleLoaded = false;
  bool _hasLocationPermission = false;
  String _activeStyleKey = '';
  final Set<String> _registeredPinImages = <String>{};
  PluginThemeSnapshot? _lastTheme;
  late final FinaMapStorageRepository _repo;

  int _tabIndex = 0; // 0: Bản đồ, 1: Địa điểm, 2: Cần duyệt, 3: Khám phá
  final double _currentZoom = 14.5;
  bool _loading = true;
  bool _reinstalling = false;
  bool _locating = false;
  bool _autoCenteredOnce = false;
  bool _showReplay = false;
  bool _isReplayPlaying = false;
  int _replaySpeed = 1;
  int _replayDay = 0;
  int _minDay = 0;
  int _maxDay = 0;
  Timer? _replayTimer;
  Timer? _refreshDebounce;
  bool _handlingSharedLink = false;
  String _placeSearchQuery = '';
  bool _syncDisclosed = true;
  bool _hideAmountsOnMap = false;

  // Live "My Location" state (used for camera recenter & foreground auto-scratch).
  LatLng? _livePosition;
  DateTime? _lastAccurateLiveAt;
  double? _lastAccurateLiveMeters;
  String? _lastAutoUnlockedCellKey;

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
    _readDevicePrefs();
    FinaMapRuntime.instance.state.addListener(_onRuntimeChanged);
    FinaMapRuntime.instance.dataRevision.addListener(_onExternalDataChanged);
    FinaMapRuntime.instance.pendingSharedMapLink
        .addListener(_onPendingSharedLinkChanged);
    FinaMapNativeBridge.attachFixListener(_onLiveLocationFix);
    FinaMapNativeBridge.attachLiveListeners(
      onLiveLocation: _onLivePreviewLocation,
      onHeading: _onLiveHeadingUpdate,
    );
    unawaited(_initializeData());
  }

  @override
  void dispose() {
    _replayTimer?.cancel();
    _refreshDebounce?.cancel();
    _mapController?.onFeatureTapped.remove(_onMapFeatureTapped);
    WidgetsBinding.instance.removeObserver(this);
    FinaMapRuntime.instance.state.removeListener(_onRuntimeChanged);
    FinaMapRuntime.instance.dataRevision.removeListener(_onExternalDataChanged);
    FinaMapRuntime.instance.pendingSharedMapLink
        .removeListener(_onPendingSharedLinkChanged);
    FinaMapNativeBridge.attachFixListener(null);
    FinaMapNativeBridge.attachLiveListeners(
      onLiveLocation: null,
      onHeading: null,
    );
    unawaited(FinaMapNativeBridge.stopLivePreview());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_drainNativeFixesAndRefresh());
      unawaited(_startLivePreviewIfAllowed());
    } else if (state == AppLifecycleState.paused) {
      unawaited(FinaMapNativeBridge.stopLivePreview());
    }
  }

  void _readDevicePrefs() {
    try {
      _hideAmountsOnMap =
          sharedPreferences.getBool(kFinaMapPrefHideAmountsOnMap) ?? false;
    } catch (_) {
      _hideAmountsOnMap = false;
    }
  }

  void _onRuntimeChanged() {
    if (!mounted) return;
    setState(() {});
    unawaited(_loadData());
  }

  void _onExternalDataChanged() {
    if (!mounted) return;
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) unawaited(_loadData());
    });
  }

  void _onPendingSharedLinkChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_consumePendingSharedMapLink());
    });
  }

  Future<void> _consumePendingSharedMapLink() async {
    if (_handlingSharedLink || !mounted) return;
    final link = FinaMapRuntime.instance.takePendingSharedMapLink();
    if (link == null || link.trim().isEmpty) return;

    _handlingSharedLink = true;
    try {
      if (_tabIndex != 0 && mounted) {
        setState(() => _tabIndex = 0);
      }
      final places = await _repo.listPlaces();
      if (!mounted) return;
      final result = await FinaMapDragPinSheet.show(
        context,
        savedPlaces: places,
        initialSharedLink: link,
        title: 'Lưu từ Google Maps',
      );
      if (result == null) return;
      await _repo.savePlace(result.toNewPlace());
      await _loadData();
      if (mounted) {
        if (result.hasCoordinates) {
          _animateCameraTo(LatLng(result.lat!, result.lng!), 16.5);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã lưu "${result.name}" lên FinaMap.')),
        );
      }
    } finally {
      _handlingSharedLink = false;
    }
  }

  Future<void> _initializeData() async {
    try {
      await _repo.repairLegacyDanglingLinksAndNames();
    } catch (_) {}
    await _drainNativeFixesAndRefresh();
    await _startLivePreviewIfAllowed();
    if (mounted) {
      unawaited(_consumePendingSharedMapLink());
    }
  }

  Future<void> _startLivePreviewIfAllowed() async {
    final perm = await FinaMapNativeBridge.getPermissionStatus();
    if (!mounted) return;
    if (perm.hasAnyLocationPermission != _hasLocationPermission) {
      setState(() => _hasLocationPermission = perm.hasAnyLocationPermission);
    }
    if (!FinaMapRuntime.instance.isLocationCaptureAllowed) return;
    if (!perm.hasAnyLocationPermission) return;
    await FinaMapNativeBridge.startLivePreview();
  }

  void _onLiveHeadingUpdate(double deg) {
    // Native MapLibre MyLocationRenderMode.compass drives the heading cone on GPU.
  }

  void _onMapLibreUserLocationUpdated(UserLocation loc) {
    if (!mounted) return;
    final pos = loc.position;
    if (!pos.latitude.isFinite || !pos.longitude.isFinite) return;
    if (pos.latitude == 0.0 && pos.longitude == 0.0) return;
    final acc = loc.horizontalAccuracy;
    if (acc != null && (!acc.isFinite || acc > kFinaMapMaxGpsAccuracyMeters)) {
      return;
    }
    _applyLiveCoordinate(
      pos,
      accuracyMeters: acc ?? 10.0,
      capturedAt: loc.timestamp,
    );
  }

  void _onLivePreviewLocation(FinaMapRawFix fix) {
    if (!mounted) return;
    if (!fix.lat.isFinite || !fix.lng.isFinite) return;
    if (fix.lat == 0.0 && fix.lng == 0.0) return;
    // Ignore coarse fixes when we already have a recent accurate GPS/blue-dot fix.
    final lastAt = _lastAccurateLiveAt;
    if (fix.accuracyMeters > kFinaMapMaxGpsAccuracyMeters &&
        lastAt != null &&
        DateTime.now().difference(lastAt) < const Duration(seconds: 30) &&
        (_lastAccurateLiveMeters ?? 999.0) <= kFinaMapMaxGpsAccuracyMeters) {
      return;
    }
    _applyLiveCoordinate(
      LatLng(fix.lat, fix.lng),
      accuracyMeters: fix.accuracyMeters,
      capturedAt: fix.capturedAt,
    );
  }

  void _applyLiveCoordinate(
    LatLng nextPos, {
    required double accuracyMeters,
    required DateTime capturedAt,
  }) {
    _livePosition = nextPos;
    if (accuracyMeters <= kFinaMapMaxGpsAccuracyMeters) {
      _lastAccurateLiveAt = DateTime.now();
      _lastAccurateLiveMeters = accuracyMeters;
    }

    if (!_autoCenteredOnce && _places.where((p) => p.hasCoordinates).isEmpty) {
      _autoCenteredOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _animateCameraTo(nextPos, 15.6);
      });
    }

    // Auto-scratch while the map is open (deduped by cell key, locked to blue dot).
    if (FinaMapRuntime.instance.isLocationCaptureAllowed) {
      final accepted = PixelGridEngine.acceptFix(
        lat: nextPos.latitude,
        lng: nextPos.longitude,
        accuracyMeters: accuracyMeters,
        capturedAt: capturedAt.toLocal(),
      );
      if (accepted != null) {
        final key = PixelGridEngine.cellKey(accepted.x, accepted.y);
        if (key != _lastAutoUnlockedCellKey) {
          _lastAutoUnlockedCellKey = key;
          unawaited(_appendUnlockedCell(accepted));
        }
      }
    }
  }

  Future<void> _appendUnlockedCell(FinaMapPixelCell cell) async {
    try {
      await _repo.appendPixelCells(<FinaMapPixelCell>[cell]);
      if (!mounted) return;
      final key = PixelGridEngine.cellKey(cell.x, cell.y);
      final existing = _pixels[key];
      if (existing == null || cell.firstVisitedDay < existing.firstVisitedDay) {
        final updated = Map<String, FinaMapPixelCell>.from(_pixels);
        updated[key] = cell;
        _pixels = updated;
        if (_minDay == 0 || cell.firstVisitedDay < _minDay) {
          _minDay = cell.firstVisitedDay;
        }
        if (cell.firstVisitedDay > _maxDay) {
          _maxDay = cell.firstVisitedDay;
          if (!_showReplay) _replayDay = _maxDay;
        }
        unawaited(_syncFogSources());
      }
    } catch (_) {}
  }

  void _animateCameraTo(LatLng target, double zoom) {
    final controller = _mapController;
    if (controller == null) return;
    unawaited(
      controller
          .animateCamera(CameraUpdate.newLatLngZoom(target, zoom))
          .catchError((_) => null),
    );
  }

  Future<void> _recenterOnMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      var perm = await FinaMapNativeBridge.getPermissionStatus();
      if (!perm.hasAnyLocationPermission) {
        perm = await FinaMapNativeBridge.requestForegroundPermission();
      }
      if (mounted && perm.hasAnyLocationPermission != _hasLocationPermission) {
        setState(() => _hasLocationPermission = perm.hasAnyLocationPermission);
      }
      if (!perm.hasAnyLocationPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Cần cấp quyền vị trí để hiển thị chấm xanh và tự cào bản đồ.',
              ),
            ),
          );
        }
        return;
      }

      await FinaMapNativeBridge.startLivePreview();
      final fix = await FinaMapNativeBridge.getCurrentLocation();
      if (!mounted) return;
      final target = fix != null ? LatLng(fix.lat, fix.lng) : _livePosition;
      if (fix != null) {
        _onLivePreviewLocation(fix);
      }
      if (target != null) {
        _autoCenteredOnce = true;
        _animateCameraTo(target, 16.0);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đang chờ tín hiệu GPS... Hãy thử lại sau vài giây.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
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
      if (_lastTheme != null) {
        unawaited(_syncMapSources(_lastTheme!));
      }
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

  void _toggleReplay() {
    if (_pixels.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa có vùng cào nào để phát lại theo ngày.'),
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
    unawaited(_syncFogSources());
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
      unawaited(_syncFogSources());
    });
  }

  void _cycleReplaySpeed() {
    setState(() {
      _replaySpeed = _replaySpeed == 1 ? 3 : (_replaySpeed == 3 ? 10 : 1);
    });
    if (_isReplayPlaying) _scheduleReplayTick();
  }

  Future<void> _openAddPinSheet({
    FinaMapPlace? existing,
    double? initialLat,
    double? initialLng,
    String? initialName,
    String? subtitleHint,
  }) async {
    final result = await FinaMapDragPinSheet.show(
      context,
      savedPlaces: _places,
      initialPlaceId: existing?.placeId,
      initialName: initialName ?? existing?.name ?? '',
      initialAddress: existing?.address ?? '',
      initialLat: initialLat ?? existing?.lat ?? _livePosition?.latitude,
      initialLng: initialLng ?? existing?.lng ?? _livePosition?.longitude,
      initialCategoryTag: existing?.categoryTag ?? 'other',
      title: existing == null ? 'Thêm địa điểm' : 'Sửa địa điểm',
      subtitleHint: subtitleHint,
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
      _animateCameraTo(LatLng(result.lat!, result.lng!), 16.0);
    }
  }

  Future<void> _openPendingHintReview(FinaMapPendingSuggestion hint) async {
    final timeStr = DateFormat('HH:mm · dd/MM').format(hint.createdAt.toLocal());
    final srcLabel = hint.source == 'notification'
        ? 'Từ thông báo chi tiêu'
        : 'Ghi nhận lúc';
    final result = await FinaMapDragPinSheet.show(
      context,
      savedPlaces: _places,
      initialPlaceId: hint.suggestedPlaceId,
      initialName: hint.suggestedName,
      initialLat: hint.lat ?? _livePosition?.latitude,
      initialLng: hint.lng ?? _livePosition?.longitude,
      title: 'Duyệt địa điểm',
      subtitleHint: '$srcLabel · $timeStr',
    );
    if (result == null) return;

    final saved = await _repo.savePlace(
      FinaMapPlace(
        placeId: result.existingPlaceId ?? hint.suggestedPlaceId ?? '',
        name: result.name,
        address: result.address,
        lat: result.lat,
        lng: result.lng,
        brandId: result.brandId,
        categoryTag: result.categoryTag,
        createdAt: hint.createdAt,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    await _repo.removePendingHint(hint.pendingId ?? hint.suggestionId);
    await _loadData();
    if (mounted && saved.hasCoordinates) {
      setState(() => _tabIndex = 0);
      _animateCameraTo(LatLng(saved.lat!, saved.lng!), 16.0);
    }
  }

  int _validLinkedCountForPlace(String placeId) {
    final validTxPks = _transactions.map((tx) => tx.transactionPk).toSet();
    return _links
        .where((l) =>
            l.placeId == placeId &&
            !l.deleted &&
            validTxPks.contains(l.transactionPk))
        .length;
  }

  Future<void> _openPlaceDetail(FinaMapPlace place) async {
    final spending = _spendingByPlace[place.placeId] ??
        const PlaceSpendingSummary(grossExpensePrimary: 0, transactionCount: 0);
    final linkedCount = _validLinkedCountForPlace(place.placeId);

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

  void _openGuide() {
    showPluginUsageGuideSheet(
      context,
      pluginId: kFinaMapPluginId,
      pluginName: 'FinaMap — Bản đồ Chi tiêu',
    );
  }

  Future<void> _openSettings() async {
    await FinaMapSettingsSheet.show(
      context,
      repository: _repo,
      onDataChanged: () {
        unawaited(_loadData());
      },
      onClearLocalCache: () {
        FinaMapPinIconRenderer.clearCache();
        unawaited(_loadData());
      },
    );
    if (mounted) {
      _readDevicePrefs();
      setState(() => _syncDisclosed = FinaMapSyncPolicy.isSyncDisclosed);
      await _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final runtime = FinaMapRuntime.instance.state.value;
    final topInset = MediaQuery.paddingOf(context).top;

    final unmappedCount = _places.where((p) => !p.hasCoordinates).length;
    final reviewBadge = unmappedCount + _pendingHints.length;

    return Scaffold(
      backgroundColor: t.bgBase,
      body: Stack(
        children: [
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else
            IndexedStack(
              index: _tabIndex,
              children: [
                _buildMapTab(t, runtime),
                _buildNonMapWrapper(t, topInset, _buildPlacesTab(t)),
                _buildNonMapWrapper(t, topInset, _buildReviewTab(t)),
                _buildNonMapWrapper(
                  t,
                  topInset,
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
                        _animateCameraTo(
                          LatLng(region.lat, region.lng),
                          region.type == 'vn_province' ? 9.5 : 5.0,
                        );
                      });
                    },
                  ),
                ),
              ],
            ),

          // Signature floating feathered pill + tilted trapezoid "FinaMap" signboard.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: FinaMapTopChrome(
              theme: t,
              activeIndex: _tabIndex,
              reviewBadgeCount: reviewBadge,
              showBackButton: widget.showBackButton,
              showSignboard: _tabIndex == 0,
              onTabSelected: (i) => setState(() => _tabIndex = i),
            ),
          ),

          // Floating compact circular Settings + Replay buttons (top-right).
          if (_tabIndex == 0)
            Positioned(
              right: 12,
              top: topInset + 64,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _floatingCircleBtn(
                    t,
                    icon: EzLucide.settings,
                    tooltip: 'Cài đặt FinaMap',
                    onTap: _openSettings,
                  ),
                  const SizedBox(height: 8),
                  _floatingCircleBtn(
                    t,
                    icon: EzLucide.history,
                    tooltip: 'Phát lại hành trình',
                    active: _showReplay,
                    onTap: _toggleReplay,
                  ),
                  const SizedBox(height: 8),
                  _floatingCircleBtn(
                    t,
                    icon: EzLucide.bookOpen,
                    tooltip: 'Hướng dẫn sử dụng',
                    onTap: _openGuide,
                  ),
                ],
              ),
            )
          else
            Positioned(
              right: 12,
              top: topInset + 56,
              child: _floatingCircleBtn(
                t,
                icon: EzLucide.settings,
                tooltip: 'Cài đặt FinaMap',
                size: 36,
                onTap: _openSettings,
              ),
            ),

          // Floating banners right below top chrome when active.
          if (runtime.isMissingFiles || !_syncDisclosed)
            Positioned(
              left: 12,
              right: 64,
              top: topInset + (_tabIndex == 0 ? 96 : 62),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (runtime.isMissingFiles) _buildMissingFilesBanner(t),
                  if (!_syncDisclosed) ...[
                    if (runtime.isMissingFiles) const SizedBox(height: 6),
                    _buildSyncDisclosureBanner(t),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNonMapWrapper(
    PluginThemeSnapshot t,
    double topInset,
    Widget child,
  ) {
    final bannerPad = (FinaMapRuntime.instance.state.value.isMissingFiles ||
            !_syncDisclosed)
        ? 56.0
        : 0.0;
    return Container(
      color: t.bgBase,
      padding: EdgeInsets.only(top: topInset + 58 + bannerPad),
      child: child,
    );
  }

  Widget _floatingCircleBtn(
    PluginThemeSnapshot t, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool active = false,
    bool loading = false,
    double size = 42,
    Color? activeBg,
    Color? activeFg,
  }) {
    final bg = active ? (activeBg ?? t.pillBg) : t.surface.withOpacity(0.94);
    final fg = active ? (activeFg ?? t.pillFg) : t.textPrimary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: CircleBorder(
          side: BorderSide(
            color: active ? bg : t.borderSubtle,
            width: 0.75,
          ),
        ),
        elevation: 3,
        shadowColor: Colors.black.withOpacity(t.isDark ? 0.35 : 0.14),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: loading ? null : onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: active ? fg : t.accent,
                      ),
                    )
                  : Icon(icon, size: size * 0.45, color: fg),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMissingFilesBanner(PluginThemeSnapshot t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: t.warningSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.borderSubtle, width: 0.75),
      ),
      child: Row(
        children: [
          Icon(EzLucide.alertTriangle, size: 15, color: t.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Thiếu tệp gói dữ liệu. Đã tạm khóa ghi vị trí mới.',
              style: TextStyle(fontSize: 11.5, color: t.warning),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            onPressed: _reinstalling ? null : _reinstallMissingBundle,
            child: Text(
              _reinstalling ? 'Đang tải...' : 'Khôi phục',
              style: TextStyle(
                fontSize: 11.5,
                color: t.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncDisclosureBanner(PluginThemeSnapshot t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: t.surface.withOpacity(0.95),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.borderSubtle, width: 0.75),
      ),
      child: Row(
        children: [
          Icon(EzLucide.shieldCheck, size: 15, color: t.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Dữ liệu FinaMap đang đồng bộ trên thiết bị của bạn.',
              style: TextStyle(fontSize: 11.2, color: t.textPrimary),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            onPressed: () async {
              await FinaMapSyncPolicy.markSyncDisclosed();
              if (mounted) setState(() => _syncDisclosed = true);
            },
            child: Text(
              'OK',
              style: TextStyle(
                fontSize: 11.5,
                color: t.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
    controller.onFeatureTapped.add(_onMapFeatureTapped);
  }

  void _onMapFeatureTapped(
    dynamic id,
    Point<double> point,
    LatLng coordinates,
  ) {
    final targetId = id?.toString() ?? '';
    if (targetId.isEmpty) return;
    FinaMapPlace? matched;
    for (final p in _places) {
      if (p.placeId == targetId && !p.deleted) {
        matched = p;
        break;
      }
    }
    if (matched != null && mounted) {
      unawaited(_openPlaceDetail(matched));
    }
  }

  Future<void> _onStyleLoaded(PluginThemeSnapshot t) async {
    final controller = _mapController;
    if (controller == null || !mounted) return;

    _lastTheme = t;
    _registeredPinImages.clear();

    final fogHex = FinaMapVectorMapService.cssHex(
      t.isDark
          ? Color.lerp(t.bgBase, t.info, 0.10)!
          : Color.lerp(t.bgElevated, t.info, 0.24)!,
    );
    final fogOpacity = t.isDark ? 0.56 : 0.42;
    final rimHex = FinaMapVectorMapService.cssHex(
      t.isDark ? t.accent : t.info,
    );

    final fogData = _buildFogData();
    final placesData = FinaMapPinIconRenderer.buildPlacesFeatureCollection(
      places: _places,
      spendingByPlace: _spendingByPlace,
      theme: t,
      primaryCurrency: _primaryCurrency,
      hideAmounts: _hideAmountsOnMap,
    );

    try {
      await _ensurePinImages(controller, t);

      await controller.addGeoJsonSource(
        _fogSourceId,
        fogData.fogFeatureCollection,
      );
      await controller.addFillLayer(
        _fogSourceId,
        _fogLayerId,
        FillLayerProperties(
          fillColor: fogHex,
          fillOpacity: fogOpacity,
          fillAntialias: true,
        ),
        enableInteraction: false,
      );

      await controller.addGeoJsonSource(
        _rimSourceId,
        fogData.rimFeatureCollection,
      );
      await controller.addLineLayer(
        _rimSourceId,
        _rimLayerId,
        LineLayerProperties(
          lineColor: rimHex,
          lineOpacity: t.isDark ? 0.48 : 0.55,
          lineJoin: 'round',
          lineCap: 'round',
          lineWidth: const <dynamic>[
            'interpolate',
            <dynamic>['linear'],
            <dynamic>['zoom'],
            10,
            1.4,
            15,
            2.4,
            18,
            3.0,
          ],
        ),
        enableInteraction: false,
      );

      await controller.addGeoJsonSource(
        _farTrailSourceId,
        fogData.farTrailFeatureCollection,
      );
      await controller.addCircleLayer(
        _farTrailSourceId,
        _farTrailLayerId,
        CircleLayerProperties(
          circleRadius: 3.5,
          circleColor: FinaMapVectorMapService.cssHex(t.accent),
          circleOpacity: 0.72,
          circleStrokeColor: FinaMapVectorMapService.cssHex(t.surface),
          circleStrokeWidth: 1.0,
        ),
        maxzoom: 12.2,
        enableInteraction: false,
      );

      await controller.addGeoJsonSource(
        _placesSourceId,
        placesData,
        promoteId: 'placeId',
      );
      await controller.addSymbolLayer(
        _placesSourceId,
        _placesIconLayerId,
        const SymbolLayerProperties(
          iconImage: <dynamic>['get', 'iconImage'],
          iconSize: 0.52,
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
        ),
        enableInteraction: true,
      );
      await controller.addSymbolLayer(
        _placesSourceId,
        _placesLabelLayerId,
        SymbolLayerProperties(
          textField: const <dynamic>['get', 'label'],
          textFont: const <String>['Noto Sans Bold'],
          textSize: 11.5,
          textOffset: const <double>[0, 1.85],
          textAnchor: 'top',
          textColor: FinaMapVectorMapService.cssHex(t.textPrimary),
          textHaloColor: FinaMapVectorMapService.cssHex(t.surface),
          textHaloWidth: 1.8,
          textMaxWidth: 12.0,
        ),
        minzoom: 15.0,
        enableInteraction: true,
      );

      if (mounted) _styleLoaded = true;
    } catch (_) {
      // Ignore transient errors if the map view was disposed mid-setup.
    }
  }

  FinaMapFogGeoJson _buildFogData() {
    final mappedPts = _places
        .where((p) => p.hasCoordinates && !p.deleted)
        .map((p) => (lat: p.lat!, lng: p.lng!));
    return FinaMapFogGeometry.build(
      cells: _pixels.values,
      maxReplayDay: _showReplay ? _replayDay : null,
      pinnedPoints: mappedPts,
    );
  }

  Future<void> _ensurePinImages(
    MapLibreMapController controller,
    PluginThemeSnapshot t,
  ) async {
    final needed = <(String key, String? brandId)>{};
    needed.add((
      FinaMapPinIconRenderer.imageKeyForPlace(
        FinaMapPlace(
          placeId: '',
          name: '',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        t,
      ),
      null,
    ));
    for (final p in _places) {
      if (!p.hasCoordinates || p.deleted) continue;
      final key = FinaMapPinIconRenderer.imageKeyForPlace(p, t);
      if (!_registeredPinImages.contains(key)) {
        needed.add((key, p.brandId));
      }
    }
    for (final entry in needed) {
      if (_registeredPinImages.contains(entry.$1)) continue;
      final bytes = await FinaMapPinIconRenderer.renderPinBytes(
        brandId: entry.$2,
        theme: t,
      );
      if (bytes.isNotEmpty) {
        await controller.addImage(entry.$1, bytes);
        _registeredPinImages.add(entry.$1);
      }
    }
  }

  Future<void> _syncFogSources() async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    try {
      final fogData = _buildFogData();
      await controller.setGeoJsonSource(
        _fogSourceId,
        fogData.fogFeatureCollection,
      );
      await controller.setGeoJsonSource(
        _rimSourceId,
        fogData.rimFeatureCollection,
      );
      await controller.setGeoJsonSource(
        _farTrailSourceId,
        fogData.farTrailFeatureCollection,
      );
    } catch (_) {}
  }

  Future<void> _syncMapSources(PluginThemeSnapshot t) async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    try {
      await _syncFogSources();
      await _ensurePinImages(controller, t);
      final placesData = FinaMapPinIconRenderer.buildPlacesFeatureCollection(
        places: _places,
        spendingByPlace: _spendingByPlace,
        theme: t,
        primaryCurrency: _primaryCurrency,
        hideAmounts: _hideAmountsOnMap,
      );
      await controller.setGeoJsonSource(_placesSourceId, placesData);
    } catch (_) {}
  }

  Widget _buildMapTab(PluginThemeSnapshot t, FinaMapRuntimeState runtime) {
    final mappedPlaces = _places.where((p) => p.hasCoordinates).toList();
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final controlBottom = bottomInset > 56 ? bottomInset - 2 : bottomInset + 14;
    final styleKey = FinaMapVectorMapService.themeStyleFingerprint(t);
    if (_activeStyleKey != styleKey) {
      _activeStyleKey = styleKey;
      _styleLoaded = false;
      _lastTheme = t;
    }

    final initialCenter = mappedPlaces.isNotEmpty
        ? LatLng(mappedPlaces.first.lat!, mappedPlaces.first.lng!)
        : (_livePosition ?? _defaultCenter);

    return Stack(
      children: [
        MapLibreMap(
          key: ValueKey<String>('finamap_gl_$styleKey'),
          styleString: FinaMapVectorMapService.buildMinimalStyleString(t),
          initialCameraPosition: CameraPosition(
            target: initialCenter,
            zoom: _currentZoom,
          ),
          minMaxZoomPreference: const MinMaxZoomPreference(3.0, 19.5),
          annotationOrder: const <AnnotationType>[],
          compassEnabled: false,
          rotateGesturesEnabled: true,
          tiltGesturesEnabled: false,
          myLocationEnabled: _hasLocationPermission,
          myLocationRenderMode: _hasLocationPermission
              ? MyLocationRenderMode.compass
              : MyLocationRenderMode.normal,
          myLocationTrackingMode: MyLocationTrackingMode.none,
          onUserLocationUpdated: _onMapLibreUserLocationUpdated,
          onMapCreated: _onMapCreated,
          onStyleLoadedCallback: () => unawaited(_onStyleLoaded(t)),
        ),

        // Compact map attribution bottom-left.
        if (!_showReplay)
          Positioned(
            left: 10,
            bottom: controlBottom + 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: t.surface.withOpacity(0.78),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: t.borderSubtle, width: 0.5),
              ),
              child: Text(
                FinaMapVectorMapService.vectorAttribution,
                style: TextStyle(fontSize: 9.5, color: t.textTertiary),
              ),
            ),
          ),

        // Bottom-right controls: circular My Location crosshair + compact "+ Ghim".
        Positioned(
          right: 12,
          bottom: _showReplay ? bottomInset + 128 : controlBottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _floatingCircleBtn(
                t,
                icon: Icons.my_location_rounded,
                tooltip: 'Vị trí của tôi',
                size: 46,
                loading: _locating,
                active: _livePosition != null && _locating,
                activeBg: t.info,
                activeFg: Colors.white,
                onTap: _recenterOnMyLocation,
              ),
              const SizedBox(height: 10),
              Material(
                color: t.pillBg,
                borderRadius: BorderRadius.circular(999),
                elevation: 3,
                shadowColor: Colors.black.withOpacity(t.isDark ? 0.35 : 0.16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _openAddPinSheet(),
                  child: SizedBox(
                    height: 44,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(EzLucide.plus, size: 17, color: t.pillFg),
                          const SizedBox(width: 6),
                          Text(
                            'Ghim',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: t.pillFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
              unlockedCount: FinaMapFogGeometry.filterByReplayDay(
                _pixels.values,
                _replayDay,
              ).length,
              isPlaying: _isReplayPlaying,
              speed: _replaySpeed,
              onDayChanged: (day) {
                setState(() => _replayDay = day.clamp(_minDay, _maxDay));
                unawaited(_syncFogSources());
              },
              onTogglePlay: _toggleReplayPlay,
              onCycleSpeed: _cycleReplaySpeed,
              onClose: _toggleReplay,
            ),
          ),
      ],
    );
  }

  Widget _buildPlacesTab(PluginThemeSnapshot t) {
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
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Chưa có địa điểm nào. Chạm "+ Ghim" trên bản đồ để bắt đầu.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: t.textSecondary),
                    ),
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
                    final linkedCount =
                        _validLinkedCountForPlace(place.placeId);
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
                                      fontFeatures:
                                          FinaMapThemeHelper.tabularNums,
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

  Widget _buildReviewTab(PluginThemeSnapshot t) {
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

  Widget _unmappedRow(PluginThemeSnapshot t, FinaMapPlace place) {
    final linkedCount = _validLinkedCountForPlace(place.placeId);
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

  Widget _pendingHintRow(PluginThemeSnapshot t, FinaMapPendingSuggestion hint) {
    return InkWell(
      onTap: () => _openPendingHintReview(hint),
      child: Padding(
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
                        ? 'Ghi nhận từ thông báo chi tiêu · Chạm để duyệt'
                        : 'Ghi nhận từ ${hint.source} · Chạm để duyệt',
                    style: TextStyle(fontSize: 11.5, color: t.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Bỏ qua gợi ý',
              onPressed: () async {
                await _repo
                    .removePendingHint(hint.pendingId ?? hint.suggestionId);
                await _loadData();
              },
              icon: Icon(EzLucide.x, size: 16, color: t.textTertiary),
            ),
            TextButton(
              onPressed: () => _openPendingHintReview(hint),
              child: Text(
                'Duyệt',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: t.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

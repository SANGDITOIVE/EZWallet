import 'dart:async';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_vector_map_service.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

/// Result returned from [FinaMapDragPinSheet].
/// `lat` and `lng` may be `null` when saving an unmapped offline place.
class FinaMapPinResult {
  final String? existingPlaceId;
  final String name;
  final String address;
  final double? lat;
  final double? lng;
  final String? brandId;
  final String categoryTag;
  final String source; // 'manual' | 'drag_pin'

  const FinaMapPinResult({
    this.existingPlaceId,
    required this.name,
    this.address = '',
    this.lat,
    this.lng,
    this.brandId,
    this.categoryTag = 'other',
    this.source = 'drag_pin',
  });

  bool get hasCoordinates => lat != null && lng != null;

  FinaMapPlace toNewPlace() {
    final now = DateTime.now().toUtc();
    return FinaMapPlace(
      placeId: existingPlaceId ?? const Uuid().v4(),
      name: name.trim(),
      address: address.trim(),
      lat: lat,
      lng: lng,
      brandId: brandId ?? PlaceIconResolver.matchBrandId(name),
      categoryTag: categoryTag,
      createdAt: now,
      updatedAt: now,
    );
  }
}

/// Interactive MapLibre check-in / pin / review sheet styled with EZWallet
/// theme tokens:
/// - Top 44% (non-overlapping `Column`): GPU vector map so geometric center
///   matches the center pin dot **pixel-for-pixel**.
/// - Bottom 56%: search bar (Vietnamese POIs + instant Google Maps link parser +
///   optional Google Places API (New)) + `+` custom form toggle, 1-tap quick
///   create, "Tìm trên Google Maps" shortcut, nearby/matching places with
///   distance, circular discard + primary CTA, and offline fallback.
class FinaMapDragPinSheet extends StatefulWidget {
  final List<FinaMapPlace> savedPlaces;
  final String? initialPlaceId;
  final String initialName;
  final String initialAddress;
  final double? initialLat;
  final double? initialLng;
  final String initialCategoryTag;
  final String title;
  final String? subtitleHint;
  final String? initialSharedLink;

  const FinaMapDragPinSheet({
    super.key,
    required this.savedPlaces,
    this.initialPlaceId,
    this.initialName = '',
    this.initialAddress = '',
    this.initialLat,
    this.initialLng,
    this.initialCategoryTag = 'other',
    this.title = 'Thêm địa điểm',
    this.subtitleHint,
    this.initialSharedLink,
  });

  static Future<FinaMapPinResult?> show(
    BuildContext context, {
    required List<FinaMapPlace> savedPlaces,
    String? initialPlaceId,
    String initialName = '',
    String initialAddress = '',
    double? initialLat,
    double? initialLng,
    String initialCategoryTag = 'other',
    String title = 'Thêm địa điểm',
    String? subtitleHint,
    String? initialSharedLink,
  }) {
    return showModalBottomSheet<FinaMapPinResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FinaMapDragPinSheet(
        savedPlaces: savedPlaces,
        initialPlaceId: initialPlaceId,
        initialName: initialName,
        initialAddress: initialAddress,
        initialLat: initialLat,
        initialLng: initialLng,
        initialCategoryTag: initialCategoryTag,
        title: title,
        subtitleHint: subtitleHint,
        initialSharedLink: initialSharedLink,
      ),
    );
  }

  @override
  State<FinaMapDragPinSheet> createState() => _FinaMapDragPinSheetState();
}

class _FinaMapDragPinSheetState extends State<FinaMapDragPinSheet> {
  static const LatLng _defaultCenter = LatLng(10.7769, 106.7009); // HCMC

  MapLibreMapController? _mapController;
  final MultiSourcePoiService _poiService = MultiSourcePoiService();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addrCtrl;
  final TextEditingController _searchCtrl = TextEditingController();

  Timer? _debounce;
  Timer? _nearbyDebounce;
  List<PoiSuggestion> _suggestions = const [];
  PoiSuggestion? _selectedPoi;
  String _resolvedHintAddress = '';
  String _resolvedAreaHint = '';
  String? _linkErrorMessage;
  bool _searching = false;
  bool _locating = false;
  bool _submitting = false;
  bool _hasLocationPermission = false;
  bool _userEditedAddress = false;
  bool _showCustomForm = false;
  late LatLng _pinCenter;
  LatLng? _lastNearbyCenter;
  bool _pinMoved = false;
  bool _pendingCameraFly = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _addrCtrl = TextEditingController(text: widget.initialAddress);
    if (widget.initialAddress.trim().isNotEmpty) {
      _userEditedAddress = true;
    }
    if (widget.initialLat != null && widget.initialLng != null) {
      _pinCenter = LatLng(widget.initialLat!, widget.initialLng!);
      _pinMoved = true;
    } else {
      _pinCenter = _defaultCenter;
    }
    _showCustomForm =
        widget.initialPlaceId != null && widget.initialName.trim().isNotEmpty;

    if (widget.initialName.trim().isNotEmpty) {
      _selectedPoi = PoiSuggestion(
        name: widget.initialName.trim(),
        address: widget.initialAddress.trim(),
        lat: widget.initialLat,
        lng: widget.initialLng,
        source: widget.initialPlaceId != null ? 'local' : 'geocoder',
        existingPlaceId: widget.initialPlaceId,
        brandId: PlaceIconResolver.matchBrandId(widget.initialName),
      );
    }

    final sharedLink = widget.initialSharedLink?.trim() ?? '';
    unawaited(_syncLocationPermission());
    if (sharedLink.isNotEmpty) {
      _searchCtrl.text = sharedLink;
      unawaited(_resolveAndApplyLink(sharedLink));
    } else if (widget.initialLat == null && widget.initialLng == null) {
      _seedNearbyPlaces();
      unawaited(_autoLocateOnOpen());
    } else {
      _seedNearbyPlaces();
      unawaited(
        _loadReverseGeocodeHint(
          _pinCenter,
          fillAddressIfEmpty: widget.initialAddress.trim().isEmpty,
        ),
      );
    }
  }

  Future<void> _syncLocationPermission() async {
    try {
      final status = await FinaMapNativeBridge.getPermissionStatus();
      if (!mounted) return;
      if (status.hasAnyLocationPermission != _hasLocationPermission) {
        setState(() {
          _hasLocationPermission = status.hasAnyLocationPermission;
        });
      }
    } catch (_) {}
  }

  Future<void> _autoLocateOnOpen() async {
    try {
      final status = await FinaMapNativeBridge.getPermissionStatus();
      if (!mounted) return;
      if (status.hasAnyLocationPermission != _hasLocationPermission) {
        setState(() {
          _hasLocationPermission = status.hasAnyLocationPermission;
        });
      }
      if (!status.hasAnyLocationPermission) {
        unawaited(_loadReverseGeocodeHint(_pinCenter, fillAddressIfEmpty: true));
        return;
      }
      setState(() => _locating = true);
      final fix = await FinaMapNativeBridge.getCurrentLocation(timeoutMs: 6000);
      if (!mounted) return;
      if (fix == null) {
        setState(() => _locating = false);
        unawaited(_loadReverseGeocodeHint(_pinCenter, fillAddressIfEmpty: true));
        return;
      }
      final next = LatLng(fix.lat, fix.lng);
      setState(() {
        _pinCenter = next;
        _lastNearbyCenter = next;
        _pinMoved = true;
        _locating = false;
      });
      _flyCameraTo(next, 16.8);
      unawaited(
        _loadReverseGeocodeHint(
          next,
          fillAddressIfEmpty: !_userEditedAddress,
        ),
      );
      unawaited(_fetchRemoteNearby(next));
    } catch (_) {
      if (mounted && _locating) setState(() => _locating = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _nearbyDebounce?.cancel();
    _mapController?.removeListener(_onMapControllerChanged);
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onMapControllerChanged() {
    final pos = _mapController?.cameraPosition?.target;
    if (pos == null) return;
    _pinCenter = pos;
  }

  void _seedNearbyPlaces() {
    final local = _poiService.searchLocalPlaces(
      '',
      widget.savedPlaces,
      nearLat: _pinCenter.latitude,
      nearLng: _pinCenter.longitude,
    );
    _suggestions = local;
    _lastNearbyCenter = _pinCenter;
    unawaited(_fetchRemoteNearby(_pinCenter));
  }

  Future<void> _fetchRemoteNearby(LatLng center) async {
    try {
      final hits = await _poiService.fetchNearbySuggestions(
        lat: center.latitude,
        lng: center.longitude,
        savedPlaces: widget.savedPlaces,
        radiusMeters: 250,
      );
      if (!mounted || _searchCtrl.text.trim().isNotEmpty) return;
      if (hits.isNotEmpty) {
        setState(() => _suggestions = hits);
      }
    } catch (_) {}
  }

  Future<String> _resolveFormattedAddress(LatLng center) async {
    try {
      final geo = await FinaMapNativeBridge.reverseGeocode(
        lat: center.latitude,
        lng: center.longitude,
      );
      if (geo != null && geo.address.trim().isNotEmpty) {
        return geo.address.trim();
      }
    } catch (_) {}
    try {
      final fb = await _poiService.reverseGeocodeFallback(
        lat: center.latitude,
        lng: center.longitude,
      );
      if (fb != null && fb.trim().isNotEmpty) {
        return fb.trim();
      }
    } catch (_) {}
    return '';
  }

  Future<void> _loadReverseGeocodeHint(
    LatLng center, {
    bool fillAddressIfEmpty = false,
    bool forceFillAddress = false,
  }) async {
    final resolvedAddress = await _resolveFormattedAddress(center);
    if (!mounted || resolvedAddress.isEmpty) return;

    final parts = resolvedAddress
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'việt nam')
        .toList();
    final area = parts.length >= 2
        ? parts.sublist(parts.length - 2).join(', ')
        : (parts.isNotEmpty ? parts.last : '');
    setState(() {
      _resolvedHintAddress = resolvedAddress;
      _resolvedAreaHint = area;
      final shouldFill = forceFillAddress ||
          (fillAddressIfEmpty &&
              (!_userEditedAddress || _addrCtrl.text.trim().isEmpty));
      if (shouldFill) {
        _addrCtrl.text = resolvedAddress;
        if (_selectedPoi != null &&
            (forceFillAddress || _selectedPoi!.address.isEmpty)) {
          _selectedPoi = _selectedPoi!.copyWith(address: resolvedAddress);
        }
      }
    });
  }

  void _onCameraIdle() {
    final pos = _mapController?.cameraPosition?.target;
    if (pos == null) return;
    _pinCenter = pos;
    if (!_pinMoved) {
      setState(() => _pinMoved = true);
    }

    final prev = _lastNearbyCenter;
    final movedMeters = prev == null
        ? double.infinity
        : MultiSourcePoiService.distanceMeters(
            prev.latitude,
            prev.longitude,
            pos.latitude,
            pos.longitude,
          );
    if (movedMeters >= 25) {
      _lastNearbyCenter = pos;
      _nearbyDebounce?.cancel();
      _nearbyDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        unawaited(
          _loadReverseGeocodeHint(
            pos,
            fillAddressIfEmpty: !_userEditedAddress,
          ),
        );
        if (_searchCtrl.text.trim().isEmpty) {
          unawaited(_fetchRemoteNearby(pos));
        }
      });
    }
  }

  Future<void> _resolveAndApplyLink(String rawInput) async {
    setState(() {
      _searching = true;
      _linkErrorMessage = null;
    });
    final resolved = await _poiService.tryParseGoogleMapsUrl(
      rawInput,
      biasLat: _pinCenter.latitude,
      biasLng: _pinCenter.longitude,
    );
    if (!mounted) return;
    if (resolved != null && resolved.hasCoordinates) {
      final d = MultiSourcePoiService.distanceMeters(
        _pinCenter.latitude,
        _pinCenter.longitude,
        resolved.lat!,
        resolved.lng!,
      );
      final withDist = resolved.withDistance(d);
      setState(() {
        _searching = false;
        _linkErrorMessage = null;
        _suggestions = <PoiSuggestion>[withDist];
        _searchCtrl.value = TextEditingValue(
          text: withDist.name,
          selection: TextSelection.collapsed(offset: withDist.name.length),
        );
      });
      _selectSuggestion(withDist, zoom: 17.2, fillAddressIfEmpty: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('Đã định vị "${withDist.name}" từ Google Maps.'),
          ),
        );
      }
      return;
    }

    setState(() {
      _searching = false;
      _suggestions = const [];
      _linkErrorMessage =
          'Không đọc được tọa độ từ link này. Hãy kiểm tra kết nối mạng hoặc bấm "Chia sẻ" lại từ Google Maps.';
    });
  }

  void _onSearchChanged(String raw) {
    final trimmed = raw.trim();
    final isLinkOrCoords =
        MultiSourcePoiService.looksLikeMapsLinkOrCoords(trimmed);
    setState(() {
      _linkErrorMessage = null;
    });
    _debounce?.cancel();

    final delay = isLinkOrCoords
        ? const Duration(milliseconds: 150)
        : const Duration(milliseconds: 420);

    _debounce = Timer(delay, () async {
      final q = _searchCtrl.text.trim();
      if (q.isEmpty) {
        if (!mounted) return;
        setState(() {
          _searching = false;
          _linkErrorMessage = null;
          _suggestions = _poiService.searchLocalPlaces(
            '',
            widget.savedPlaces,
            nearLat: _pinCenter.latitude,
            nearLng: _pinCenter.longitude,
          );
        });
        unawaited(_fetchRemoteNearby(_pinCenter));
        return;
      }

      if (MultiSourcePoiService.looksLikeMapsLinkOrCoords(q)) {
        await _resolveAndApplyLink(q);
        return;
      }

      setState(() => _searching = true);
      final hits = await _poiService.searchPlaces(
        query: q,
        savedPlaces: widget.savedPlaces,
        biasLat: _pinCenter.latitude,
        biasLng: _pinCenter.longitude,
        areaHint: _resolvedAreaHint.isNotEmpty ? _resolvedAreaHint : null,
        allowRemote: true,
      );
      if (!mounted) return;
      setState(() {
        _suggestions = hits;
        _searching = false;
      });
    });
  }

  void _applyQuickCreateFromQuery(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _nameCtrl.text = trimmed;
      if (_addrCtrl.text.trim().isEmpty && _resolvedHintAddress.isNotEmpty) {
        _addrCtrl.text = _resolvedHintAddress;
      }
      final currentTarget = _mapController?.cameraPosition?.target ?? _pinCenter;
      _pinCenter = currentTarget;
      _selectedPoi = PoiSuggestion(
        name: trimmed,
        address: _addrCtrl.text.trim(),
        lat: currentTarget.latitude,
        lng: currentTarget.longitude,
        source: 'manual',
        brandId: PlaceIconResolver.matchBrandId(trimmed),
      );
      _showCustomForm = false;
    });
  }

  Future<void> _openInGoogleMaps() async {
    final query = _searchCtrl.text.trim().isNotEmpty
        ? _searchCtrl.text.trim()
        : _nameCtrl.text.trim();
    final encodedQ = Uri.encodeComponent(
      query.isNotEmpty ? query : 'quán cà phê gần đây',
    );
    final lat = _pinCenter.latitude.toStringAsFixed(6);
    final lng = _pinCenter.longitude.toStringAsFixed(6);

    final geoUri = Uri.parse('geo:$lat,$lng?q=$encodedQ');
    final webUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encodedQ',
    );

    try {
      final launchedGeo = await launchUrl(
        geoUri,
        mode: LaunchMode.externalApplication,
      );
      if (launchedGeo) return;
    } catch (_) {}

    try {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không mở được Google Maps.')),
        );
      }
    }
  }

  Future<void> _jumpToCurrentLocation() async {
    setState(() => _locating = true);
    var status = await FinaMapNativeBridge.getPermissionStatus();
    if (!status.hasAnyLocationPermission) {
      status = await FinaMapNativeBridge.requestForegroundPermission();
    }
    if (mounted && status.hasAnyLocationPermission != _hasLocationPermission) {
      setState(() {
        _hasLocationPermission = status.hasAnyLocationPermission;
      });
    }
    if (!status.hasAnyLocationPermission) {
      if (mounted) {
        setState(() => _locating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa cấp quyền vị trí. Bạn vẫn có thể kéo bản đồ hoặc lưu chưa có tọa độ.',
            ),
          ),
        );
      }
      return;
    }

    final fix = await FinaMapNativeBridge.getCurrentLocation(timeoutMs: 8000);
    if (!mounted) return;
    if (fix == null) {
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không lấy được GPS hiện tại. Hãy kéo bản đồ thủ công.'),
        ),
      );
      return;
    }

    final next = LatLng(fix.lat, fix.lng);
    setState(() {
      _userEditedAddress = false;
      _pinCenter = next;
      _lastNearbyCenter = next;
      _pinMoved = true;
      _locating = false;
    });
    _flyCameraTo(next, 17.0);
    unawaited(_loadReverseGeocodeHint(next, forceFillAddress: true));
    unawaited(_fetchRemoteNearby(next));
  }

  void _flyCameraTo(LatLng target, double zoom) {
    final controller = _mapController;
    if (controller == null) {
      _pendingCameraFly = true;
      return;
    }
    _pendingCameraFly = false;
    unawaited(
      controller
          .animateCamera(CameraUpdate.newLatLngZoom(target, zoom))
          .catchError((_) => null),
    );
  }

  void _selectSuggestion(
    PoiSuggestion s, {
    double zoom = 16.8,
    bool fillAddressIfEmpty = false,
  }) {
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedPoi = s;
      _nameCtrl.text = s.name;
      if (s.address.isNotEmpty) {
        _addrCtrl.text = s.address;
      } else if (fillAddressIfEmpty) {
        _addrCtrl.clear();
      }
      _showCustomForm = false;
      if (s.hasCoordinates) {
        _pinCenter = LatLng(s.lat!, s.lng!);
        _lastNearbyCenter = _pinCenter;
        _pinMoved = true;
      }
    });
    if (s.hasCoordinates) {
      _flyCameraTo(_pinCenter, zoom);
      if (fillAddressIfEmpty || s.address.isEmpty) {
        unawaited(
          _loadReverseGeocodeHint(
            _pinCenter,
            fillAddressIfEmpty: fillAddressIfEmpty || s.address.isEmpty,
          ),
        );
      }
    }
  }

  Future<void> _submit({required bool includeCoordinates}) async {
    if (_submitting) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _showCustomForm = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn quán hoặc nhập tên địa điểm.'),
        ),
      );
      return;
    }
    // Always read the live camera target so rapid drag-and-tap never saves a stale coord.
    final liveTarget = _mapController?.cameraPosition?.target ?? _pinCenter;
    var finalAddress = _addrCtrl.text.trim().isNotEmpty
        ? _addrCtrl.text.trim()
        : (includeCoordinates ? _resolvedHintAddress.trim() : '');

    if (includeCoordinates && finalAddress.isEmpty) {
      setState(() => _submitting = true);
      try {
        finalAddress = await _resolveFormattedAddress(liveTarget)
            .timeout(const Duration(seconds: 2), onTimeout: () => '');
      } catch (_) {}
      if (!mounted) return;
      setState(() => _submitting = false);
    }

    Navigator.of(context).pop(
      FinaMapPinResult(
        existingPlaceId: _selectedPoi?.existingPlaceId ?? widget.initialPlaceId,
        name: name,
        address: finalAddress,
        lat: includeCoordinates ? liveTarget.latitude : null,
        lng: includeCoordinates ? liveTarget.longitude : null,
        brandId: _selectedPoi?.brandId ?? PlaceIconResolver.matchBrandId(name),
        categoryTag: widget.initialCategoryTag,
        source: includeCoordinates ? 'drag_pin' : 'manual',
      ),
    );
  }

  bool _isSelected(PoiSuggestion s) {
    final sel = _selectedPoi;
    if (sel == null) return false;
    if (sel.existingPlaceId != null && s.existingPlaceId != null) {
      return sel.existingPlaceId == s.existingPlaceId;
    }
    return sel.name.trim().toLowerCase() == s.name.trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenH = MediaQuery.sizeOf(context).height;
    final sheetH = (screenH * 0.90).clamp(520.0, 860.0);
    final mapH = (sheetH * 0.44).roundToDouble();
    final displayPlaceName = _nameCtrl.text.trim();
    final coordText =
        '${_pinCenter.latitude.toStringAsFixed(5)}, ${_pinCenter.longitude.toStringAsFixed(5)}';
    final headerSub = widget.subtitleHint ??
        (_resolvedHintAddress.isNotEmpty
            ? _resolvedHintAddress
            : (_pinMoved ? coordText : ''));
    final searchQuery = _searchCtrl.text.trim();
    final isLinkQuery =
        MultiSourcePoiService.looksLikeMapsLinkOrCoords(searchQuery);
    final showQuickCreate = searchQuery.isNotEmpty && !isLinkQuery;
    final showOpenGoogleMapsRow = searchQuery.isNotEmpty &&
        !isLinkQuery &&
        (_suggestions.length < 3 || !_searching);
    final totalRows = _suggestions.length + (showQuickCreate ? 1 : 0);

    return Container(
      height: sheetH,
      margin: EdgeInsets.only(bottom: bottomInset),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.bgBase,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      // Non-overlapping Column ensures MapLibreMap center == pin dot pixel-for-pixel!
      child: Column(
        children: [
          SizedBox(
            height: mapH,
            width: double.infinity,
            child: Stack(
              children: [
                MapLibreMap(
                  styleString:
                      FinaMapVectorMapService.buildMinimalStyleString(t),
                  initialCameraPosition: CameraPosition(
                    target: _pinCenter,
                    zoom: _pinMoved ? 16.5 : 13.5,
                  ),
                  minMaxZoomPreference: const MinMaxZoomPreference(3.0, 19.5),
                  annotationOrder: const <AnnotationType>[],
                  trackCameraPosition: true,
                  compassEnabled: false,
                  rotateGesturesEnabled: true,
                  tiltGesturesEnabled: false,
                  myLocationEnabled: _hasLocationPermission,
                  myLocationRenderMode: MyLocationRenderMode.normal,
                  myLocationTrackingMode: MyLocationTrackingMode.none,
                  gestureRecognizers: const <Factory<
                      OneSequenceGestureRecognizer>>{
                    Factory<EagerGestureRecognizer>(
                      EagerGestureRecognizer.new,
                    ),
                  },
                  onMapCreated: (c) {
                    _mapController = c;
                    c.addListener(_onMapControllerChanged);
                    if (_pendingCameraFly) {
                      _flyCameraTo(_pinCenter, 17.0);
                    }
                  },
                  onStyleLoadedCallback: () {
                    if (_pendingCameraFly) {
                      _flyCameraTo(_pinCenter, 17.0);
                    }
                  },
                  onCameraIdle: _onCameraIdle,
                ),

                // Soft translucent radius circle + center dot (aligned 1:1 with map center).
                IgnorePointer(
                  child: Center(
                    child: CustomPaint(
                      size: const Size(120, 120),
                      painter: _ZoneCirclePainter(
                        fillColor: t.accent.withOpacity(0.13),
                        strokeColor: t.accent.withOpacity(0.68),
                        dotColor: t.accent,
                        ringColor: t.surface,
                      ),
                    ),
                  ),
                ),

                // Floating selected-place pill right above the zone circle.
                IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -54),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 260),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: displayPlaceName.isNotEmpty
                              ? t.pillBg
                              : t.surface.withOpacity(0.94),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: displayPlaceName.isNotEmpty
                                ? t.pillBg
                                : t.borderStrong,
                            width: 0.75,
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withOpacity(
                                t.isDark ? 0.36 : 0.14,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (displayPlaceName.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Icon(
                                  EzLucide.mapPin,
                                  size: 14,
                                  color: t.pillFg,
                                ),
                              ),
                            Flexible(
                              child: Text(
                                displayPlaceName.isNotEmpty
                                    ? displayPlaceName
                                    : 'Kéo bản đồ để đặt vùng',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: displayPlaceName.isNotEmpty
                                      ? t.pillFg
                                      : t.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Top gradient scrim + title + subtitle + close & GPS controls.
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          t.bgBase.withOpacity(0.92),
                          t.bgBase.withOpacity(0.60),
                          t.bgBase.withOpacity(0.0),
                        ],
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _circleControl(
                          t,
                          icon: EzLucide.x,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: t.textPrimary,
                                ),
                              ),
                              if (headerSub.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  headerSub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: t.textSecondary,
                                    fontFeatures:
                                        FinaMapThemeHelper.tabularNums,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _circleControl(
                          t,
                          icon: Icons.my_location_rounded,
                          loading: _locating,
                          onTap: _jumpToCurrentLocation,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom 56% panel — sits strictly below the map (zero overlap!).
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: t.bgElevated2,
                border: Border(
                  top: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    // Search bar + circular "+" custom place button.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: _onSearchChanged,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Tìm quán hoặc dán link Google Maps...',
                                hintStyle: TextStyle(
                                  color: t.textTertiary,
                                  fontSize: 13.5,
                                ),
                                prefixIcon: Icon(
                                  EzLucide.search,
                                  size: 18,
                                  color: t.textTertiary,
                                ),
                                suffixIcon: _searching
                                    ? Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: t.accent,
                                          ),
                                        ),
                                      )
                                    : (_searchCtrl.text.isNotEmpty
                                        ? IconButton(
                                            icon: Icon(
                                              EzLucide.x,
                                              size: 16,
                                              color: t.textTertiary,
                                            ),
                                            onPressed: () {
                                              _searchCtrl.clear();
                                              _onSearchChanged('');
                                            },
                                          )
                                        : null),
                                filled: true,
                                fillColor: t.bgElevated,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(999),
                                  borderSide: BorderSide(
                                    color: t.borderSubtle,
                                    width: 0.75,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(999),
                                  borderSide: BorderSide(
                                    color: t.borderSubtle,
                                    width: 0.75,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(999),
                                  borderSide: BorderSide(
                                    color: t.accent,
                                    width: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: _showCustomForm ? t.accentSoft : t.bgElevated,
                            shape: CircleBorder(
                              side: BorderSide(
                                color: _showCustomForm
                                    ? t.accent
                                    : t.borderSubtle,
                                width: 0.75,
                              ),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => setState(
                                () => _showCustomForm = !_showCustomForm,
                              ),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  _showCustomForm
                                      ? EzLucide.chevronUp
                                      : EzLucide.plus,
                                  size: 20,
                                  color: t.accent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_showCustomForm) _buildCustomForm(t),

                    if (showOpenGoogleMapsRow) _buildOpenGoogleMapsRow(t),

                    // Scrollable nearby & matching places list (+ 1-tap create / link error).
                    Expanded(
                      child: _linkErrorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      EzLucide.alertTriangle,
                                      size: 22,
                                      color: t.warning,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _linkErrorMessage!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: t.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : (totalRows == 0
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Text(
                                      'Chưa có gợi ý quán gần đây. Chạm "+" để tự nhập hoặc mở Google Maps để chia sẻ về đây.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: t.textSecondary,
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  itemCount: totalRows,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 6),
                                  itemBuilder: (_, idx) {
                                    if (showQuickCreate && idx == 0) {
                                      return _buildQuickCreateRow(
                                        t,
                                        searchQuery,
                                      );
                                    }
                                    final s = _suggestions[
                                        idx - (showQuickCreate ? 1 : 0)];
                                    final selected = _isSelected(s);
                                    final distText =
                                        MultiSourcePoiService.formatDistance(
                                      s.distanceMeters,
                                    );
                                    final previewPlace = FinaMapPlace(
                                      placeId: s.existingPlaceId ?? '',
                                      name: s.name,
                                      address: s.address,
                                      lat: s.lat,
                                      lng: s.lng,
                                      brandId: s.brandId,
                                      createdAt: DateTime.utc(2026),
                                      updatedAt: DateTime.utc(2026),
                                    );
                                    return Material(
                                      color: selected
                                          ? t.accentSoft
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(14),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => _selectSuggestion(s),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                          child: Row(
                                            children: [
                                              PlaceIconResolver.buildPlaceAvatar(
                                                context: context,
                                                place: previewPlace,
                                                size: 36,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      s.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight: selected
                                                            ? FontWeight.w700
                                                            : FontWeight.w600,
                                                        color: t.textPrimary,
                                                      ),
                                                    ),
                                                    if (s.address.isNotEmpty)
                                                      Text(
                                                        s.address,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color:
                                                              t.textSecondary,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              if (selected)
                                                Icon(
                                                  EzLucide.checkCircle,
                                                  size: 20,
                                                  color: t.accent,
                                                )
                                              else if (distText.isNotEmpty)
                                                Text(
                                                  distText,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: t.textTertiary,
                                                    fontFeatures:
                                                        FinaMapThemeHelper
                                                            .tabularNums,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                )),
                    ),

                    // Bottom action bar: circular Trash/Cancel + stadium CTA + offline fallback.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
                      child: Row(
                        children: [
                          Material(
                            color: t.bgElevated,
                            shape: CircleBorder(
                              side: BorderSide(
                                color: t.borderSubtle,
                                width: 0.75,
                              ),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => Navigator.of(context).pop(),
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Icon(
                                  EzLucide.trash2,
                                  size: 19,
                                  color: t.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: t.pillBg,
                                  foregroundColor: t.pillFg,
                                  elevation: 0,
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () =>
                                    _submit(includeCoordinates: true),
                                child: Text(
                                  widget.initialPlaceId != null
                                      ? 'Lưu địa điểm'
                                      : 'Thêm lên bản đồ',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => _submit(includeCoordinates: false),
                        child: Text(
                          'Lưu chưa có tọa độ',
                          style: TextStyle(
                            fontSize: 12,
                            color: t.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpenGoogleMapsRow(PluginThemeSnapshot t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Material(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _openInGoogleMaps,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(EzLucide.externalLink, size: 15, color: t.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tìm trên Google Maps · Chia sẻ → EZwallet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                Icon(EzLucide.chevronRight, size: 16, color: t.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickCreateRow(PluginThemeSnapshot t, String query) {
    return Material(
      color: t.bgElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _applyQuickCreateFromQuery(query),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(EzLucide.plus, size: 18, color: t.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Dùng "$query" tại vị trí ghim này',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: t.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomForm(PluginThemeSnapshot t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.borderSubtle, width: 0.75),
        ),
        child: Column(
          children: [
            TextField(
              controller: _nameCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: t.textPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                labelText: 'Tên quán / địa điểm',
                labelStyle: TextStyle(color: t.textSecondary, fontSize: 12.5),
                isDense: true,
                filled: true,
                fillColor: t.bgElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _addrCtrl,
              onChanged: (_) => _userEditedAddress = true,
              style: TextStyle(color: t.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Địa chỉ (tùy chọn)',
                labelStyle: TextStyle(color: t.textSecondary, fontSize: 12.5),
                isDense: true,
                filled: true,
                fillColor: t.bgElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleControl(
    PluginThemeSnapshot t, {
    required IconData icon,
    required VoidCallback onTap,
    bool loading = false,
  }) {
    return Material(
      color: t.surface.withOpacity(0.94),
      shape: CircleBorder(
        side: BorderSide(color: t.borderSubtle, width: 0.75),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: loading ? null : onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: t.accent,
                    ),
                  )
                : Icon(icon, size: 18, color: t.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _ZoneCirclePainter extends CustomPainter {
  final Color fillColor;
  final Color strokeColor;
  final Color dotColor;
  final Color ringColor;

  const _ZoneCirclePainter({
    required this.fillColor,
    required this.strokeColor,
    required this.dotColor,
    required this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.44;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      center,
      8.0,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      5.5,
      Paint()
        ..color = dotColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _ZoneCirclePainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.dotColor != dotColor;
  }
}

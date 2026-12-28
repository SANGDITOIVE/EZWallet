import 'dart:async';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

/// Result returned from [FinaMapDragPinSheet].
/// `lat` and `lng` may be `null` when saving an unmapped offline place
/// (*"Chưa xác định trên bản đồ"*).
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

/// Bump Image 1 inspired check-in / pin / review sheet styled 100% with
/// EZWallet theme tokens:
/// - Top ~44%: interactive minimalist map with translucent zone circle,
///   center pin dot, floating selected-place pill banner, optional subtitle hint,
///   and circular close/GPS buttons.
/// - Bottom ~56%: elevated rounded card with search bar + circular `+` button
///   (toggles custom name/address form), nearby/matching place list with
///   checkmark, circular Trash/Discard button + bold `"Thêm lên bản đồ"` CTA,
///   plus offline fallback link (*"Lưu chưa có tọa độ"*).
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
      ),
    );
  }

  @override
  State<FinaMapDragPinSheet> createState() => _FinaMapDragPinSheetState();
}

class _FinaMapDragPinSheetState extends State<FinaMapDragPinSheet> {
  static const LatLng _defaultCenter = LatLng(10.7769, 106.7009); // HCMC

  final MapController _mapController = MapController();
  final MultiSourcePoiService _poiService = MultiSourcePoiService();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addrCtrl;
  final TextEditingController _searchCtrl = TextEditingController();

  Timer? _debounce;
  List<PoiSuggestion> _suggestions = const [];
  PoiSuggestion? _selectedPoi;
  String _resolvedHintAddress = '';
  bool _searching = false;
  bool _locating = false;
  bool _showCustomForm = false;
  late LatLng _pinCenter;
  bool _pinMoved = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _addrCtrl = TextEditingController(text: widget.initialAddress);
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

    _seedNearbyPlaces();
    if (_pinMoved) {
      unawaited(_loadReverseGeocodeHint(_pinCenter));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _seedNearbyPlaces() {
    final local = _poiService.searchLocalPlaces(
      '',
      widget.savedPlaces,
      nearLat: _pinCenter.latitude,
      nearLng: _pinCenter.longitude,
    );
    _suggestions = local;
    if (_pinMoved) {
      unawaited(_fetchRemoteNearby(_pinCenter));
    }
  }

  Future<void> _fetchRemoteNearby(LatLng center) async {
    try {
      final hits = await _poiService.searchPlaces(
        query: _nameCtrl.text.trim(),
        savedPlaces: widget.savedPlaces,
        biasLat: center.latitude,
        biasLng: center.longitude,
        allowRemote: true,
      );
      if (!mounted || _searchCtrl.text.trim().isNotEmpty) return;
      if (hits.isNotEmpty) {
        setState(() => _suggestions = hits);
      }
    } catch (_) {}
  }

  Future<void> _loadReverseGeocodeHint(LatLng center) async {
    try {
      final geo = await FinaMapNativeBridge.reverseGeocode(
        lat: center.latitude,
        lng: center.longitude,
      );
      if (!mounted || geo == null) return;
      if (geo.address.isNotEmpty) {
        setState(() => _resolvedHintAddress = geo.address);
      }
    } catch (_) {}
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () async {
      final q = raw.trim();
      if (q.isEmpty) {
        if (!mounted) return;
        setState(() {
          _searching = false;
          _suggestions = _poiService.searchLocalPlaces(
            '',
            widget.savedPlaces,
            nearLat: _pinCenter.latitude,
            nearLng: _pinCenter.longitude,
          );
        });
        return;
      }
      setState(() => _searching = true);
      final hits = await _poiService.searchPlaces(
        query: q,
        savedPlaces: widget.savedPlaces,
        biasLat: _pinCenter.latitude,
        biasLng: _pinCenter.longitude,
        allowRemote: true,
      );
      if (!mounted) return;
      setState(() {
        _suggestions = hits;
        _searching = false;
      });
    });
  }

  Future<void> _jumpToCurrentLocation() async {
    setState(() => _locating = true);
    var status = await FinaMapNativeBridge.getPermissionStatus();
    if (!status.hasAnyLocationPermission) {
      status = await FinaMapNativeBridge.requestForegroundPermission();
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

    final fix = await FinaMapNativeBridge.getCurrentLocation();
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
      _pinCenter = next;
      _pinMoved = true;
      _locating = false;
    });
    _mapController.move(next, 16.8);

    unawaited(_loadReverseGeocodeHint(next));
    unawaited(_fetchRemoteNearby(next));
  }

  void _selectSuggestion(PoiSuggestion s) {
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedPoi = s;
      _nameCtrl.text = s.name;
      if (s.address.isNotEmpty) _addrCtrl.text = s.address;
      _showCustomForm = false;
      if (s.hasCoordinates) {
        _pinCenter = LatLng(s.lat!, s.lng!);
        _pinMoved = true;
        _mapController.move(_pinCenter, 16.8);
      }
    });
  }

  void _submit({required bool includeCoordinates}) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _showCustomForm = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn quán hoặc nhập tên địa điểm.')),
      );
      return;
    }
    Navigator.of(context).pop(
      FinaMapPinResult(
        existingPlaceId: _selectedPoi?.existingPlaceId ?? widget.initialPlaceId,
        name: name,
        address: _addrCtrl.text.trim(),
        lat: includeCoordinates ? _pinCenter.latitude : null,
        lng: includeCoordinates ? _pinCenter.longitude : null,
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
    final displayPlaceName = _nameCtrl.text.trim();
    final headerSub = widget.subtitleHint ??
        (_resolvedHintAddress.isNotEmpty ? _resolvedHintAddress : '');

    return Container(
      height: sheetH,
      margin: EdgeInsets.only(bottom: bottomInset),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.bgBase,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      child: Stack(
        children: [
          // Top ~46% interactive map area.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: sheetH * 0.48,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    backgroundColor: t.bgBase,
                    initialCenter: _pinCenter,
                    initialZoom: _pinMoved ? 16.5 : 13.5,
                    onPositionChanged: (pos, hasGesture) {
                      if (pos.center != null) {
                        _pinCenter = pos.center!;
                        if (hasGesture && !_pinMoved) {
                          setState(() => _pinMoved = true);
                        }
                      }
                    },
                  ),
                  children: [
                    FinaMapThemeHelper.buildBaseTileLayer(t),
                  ],
                ),

                // Soft translucent radius circle + center dot (Bump Image 1).
                IgnorePointer(
                  child: Center(
                    child: CustomPaint(
                      size: const Size(124, 124),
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
                      offset: const Offset(0, -56),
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

          // Bottom ~56% elevated rounded card (Bump Image 1).
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: sheetH * 0.43,
            child: Container(
              decoration: BoxDecoration(
                color: t.bgElevated2,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withOpacity(t.isDark ? 0.40 : 0.10),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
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
                                hintText: 'Tìm quán, địa điểm...',
                                hintStyle: TextStyle(
                                  color: t.textTertiary,
                                  fontSize: 14,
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
                                    : null,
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

                    // Scrollable nearby & matching places list.
                    Expanded(
                      child: _suggestions.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Text(
                                  'Chưa có gợi ý quán gần đây. Chạm nút "+" để tự nhập tên địa điểm.',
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
                              itemCount: _suggestions.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, i) {
                                final s = _suggestions[i];
                                final selected = _isSelected(s);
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
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: t.textSecondary,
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
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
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
                          'Lưu chưa có tọa độ (khi mất mạng / GPS)',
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

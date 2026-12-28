import 'dart:async';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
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

/// Bottom sheet allowing the user to:
/// 1. Pan the map under a fixed center pin (**Drag Pin**).
/// 2. Search local saved places or Photon (debounced >= 400ms).
/// 3. Jump to current GPS location (if foreground permission is granted).
/// 4. Save manually **without coordinates** (*"Chưa xác định trên bản đồ"*) when
///    offline, no GPS, or geocoder unavailable.
class FinaMapDragPinSheet extends StatefulWidget {
  final List<FinaMapPlace> savedPlaces;
  final String? initialPlaceId;
  final String initialName;
  final String initialAddress;
  final double? initialLat;
  final double? initialLng;
  final String initialCategoryTag;
  final String title;

  const FinaMapDragPinSheet({
    super.key,
    required this.savedPlaces,
    this.initialPlaceId,
    this.initialName = '',
    this.initialAddress = '',
    this.initialLat,
    this.initialLng,
    this.initialCategoryTag = 'other',
    this.title = 'Chọn / Kéo ghim địa điểm',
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
    String title = 'Chọn / Kéo ghim địa điểm',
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
  bool _searching = false;
  bool _locating = false;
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
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () async {
      final q = raw.trim();
      if (q.isEmpty) {
        if (mounted) setState(() => _suggestions = const []);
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
              'Chưa cấp quyền vị trí. Bạn vẫn có thể kéo ghim hoặc lưu chưa có tọa độ.',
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
          content: Text('Không lấy được GPS hiện tại. Hãy kéo ghim thủ công.'),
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
    _mapController.move(next, 17);

    final geo = await FinaMapNativeBridge.reverseGeocode(
      lat: fix.lat,
      lng: fix.lng,
    );
    if (!mounted || geo == null) return;
    if (_addrCtrl.text.trim().isEmpty && geo.address.isNotEmpty) {
      _addrCtrl.text = geo.address;
    }
    if (_nameCtrl.text.trim().isEmpty && geo.name.isNotEmpty) {
      _nameCtrl.text = geo.name;
    }
  }

  void _selectSuggestion(PoiSuggestion s) {
    FocusScope.of(context).unfocus();
    setState(() {
      _nameCtrl.text = s.name;
      if (s.address.isNotEmpty) _addrCtrl.text = s.address;
      _suggestions = const [];
      _searchCtrl.clear();
      if (s.hasCoordinates) {
        _pinCenter = LatLng(s.lat!, s.lng!);
        _pinMoved = true;
        _mapController.move(_pinCenter, 17);
      }
    });
  }

  void _submit({required bool includeCoordinates}) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên quán hoặc địa điểm.')),
      );
      return;
    }
    Navigator.of(context).pop(
      FinaMapPinResult(
        existingPlaceId: widget.initialPlaceId,
        name: name,
        address: _addrCtrl.text.trim(),
        lat: includeCoordinates ? _pinCenter.latitude : null,
        lng: includeCoordinates ? _pinCenter.longitude : null,
        brandId: PlaceIconResolver.matchBrandId(name),
        categoryTag: widget.initialCategoryTag,
        source: includeCoordinates ? 'drag_pin' : 'manual',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height * 0.88;

    return Container(
      height: height,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: t.bgBase,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(EzLucide.x, size: 20, color: t.textSecondary),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              style: TextStyle(color: t.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Tìm quán đã lưu hoặc địa chỉ...',
                hintStyle: TextStyle(color: t.textTertiary, fontSize: 14),
                prefixIcon: Icon(EzLucide.search, size: 18, color: t.textTertiary),
                suffixIcon: _searching
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: t.accent,
                          ),
                        ),
                      )
                    : null,
                filled: true,
                fillColor: t.bgElevated,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.accent, width: 1),
                ),
              ),
            ),
          ),
          if (_suggestions.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              decoration: FinaMapThemeHelper.cardDecoration(t),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) => FinaMapThemeHelper.divider(t),
                itemBuilder: (_, i) {
                  final s = _suggestions[i];
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      s.source == 'local' ? EzLucide.bookmark : EzLucide.mapPin,
                      size: 16,
                      color: s.source == 'local' ? t.accent : t.textSecondary,
                    ),
                    title: Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      ),
                    ),
                    subtitle: s.address.isNotEmpty
                        ? Text(
                            s.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: t.textSecondary),
                          )
                        : null,
                    onTap: () => _selectSuggestion(s),
                  );
                },
              ),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(t.cardRadius),
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _pinCenter,
                        initialZoom: _pinMoved ? 16.5 : 13.0,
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
                        TileLayer(
                          urlTemplate: FinaMapThemeHelper.cartoTileUrl(t),
                          userAgentPackageName: 'com.sangditoive.ezwallet',
                        ),
                        RichAttributionWidget(
                          attributions: [
                            TextSourceAttribution('OpenStreetMap'),
                            TextSourceAttribution('CARTO'),
                          ],
                        ),
                      ],
                    ),
                    IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 30),
                          child: Icon(
                            EzLucide.mapPin,
                            size: 36,
                            color: t.accent,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 28,
                      child: Material(
                        color: t.surface,
                        shape: CircleBorder(
                          side: BorderSide(color: t.borderStrong, width: 0.75),
                        ),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _locating ? null : _jumpToCurrentLocation,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: _locating
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: t.accent,
                                    ),
                                  )
                                : Icon(
                                    Icons.my_location_rounded,
                                    size: 18,
                                    color: t.textPrimary,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: t.surface.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: t.borderSubtle, width: 0.75),
                        ),
                        child: Text(
                          'Kéo bản đồ để đặt ghim',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: t.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  style: TextStyle(color: t.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Tên quán / địa điểm',
                    labelStyle: TextStyle(color: t.textSecondary, fontSize: 13),
                    filled: true,
                    fillColor: t.bgElevated,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _addrCtrl,
                  style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'Địa chỉ (tùy chọn)',
                    labelStyle: TextStyle(color: t.textSecondary, fontSize: 13),
                    filled: true,
                    fillColor: t.bgElevated,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: t.textPrimary,
                            side: BorderSide(color: t.borderStrong, width: 0.75),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => _submit(includeCoordinates: false),
                          child: const Text(
                            'Chưa xác định',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: t.pillBg,
                            foregroundColor: t.pillFg,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => _submit(includeCoordinates: true),
                          child: const Text(
                            'Xác nhận ghim',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

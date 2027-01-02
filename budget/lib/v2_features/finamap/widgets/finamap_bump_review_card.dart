import 'dart:async';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum BumpReviewItemKind { stay, hint, unmappedPlace }

class BumpReviewItem {
  final String id;
  final BumpReviewItemKind kind;
  final String title;
  final String subtitle;
  final double? lat;
  final double? lng;
  final FinaMapPendingStay? stay;
  final FinaMapPendingSuggestion? hint;
  final FinaMapPlace? unmappedPlace;

  const BumpReviewItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.lat,
    this.lng,
    this.stay,
    this.hint,
    this.unmappedPlace,
  });

  bool get hasCoordinates =>
      lat != null && lng != null && lat!.isFinite && lng!.isFinite;
}

/// Floating Bump-style inline review card on the Map tab:
/// - Auto-expands when pending stays / hints / unmapped places exist
/// - Collapses cleanly to a `"N điểm mới"` pill button
/// - Queries nearby POIs from [MultiSourcePoiService] for 1-tap naming
/// - Save / Skip glides straight to the next stop
class FinaMapBumpReviewCard extends StatefulWidget {
  final List<BumpReviewItem> items;
  final List<FinaMapPlace> savedPlaces;
  final int activeIndex;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final Future<void> Function(
    BumpReviewItem item, {
    required String name,
    required String address,
    required String categoryTag,
    double? lat,
    double? lng,
  }) onSave;
  final Future<void> Function(BumpReviewItem item) onSkip;
  final ValueChanged<BumpReviewItem>? onOpenFullEditor;

  const FinaMapBumpReviewCard({
    super.key,
    required this.items,
    this.savedPlaces = const [],
    required this.activeIndex,
    required this.expanded,
    required this.onExpandedChanged,
    required this.onSave,
    required this.onSkip,
    this.onOpenFullEditor,
  });

  @override
  State<FinaMapBumpReviewCard> createState() => _FinaMapBumpReviewCardState();
}

class _FinaMapBumpReviewCardState extends State<FinaMapBumpReviewCard> {
  final _nameCtrl = TextEditingController();
  final _poiService = MultiSourcePoiService();
  String _selectedAddress = '';
  String _categoryTag = 'food';
  List<PoiSuggestion> _nearby = const [];
  bool _loadingPois = false;
  bool _saving = false;
  String? _loadedItemId;

  static const _categories = <({String key, String label})>[
    (key: 'food', label: 'Ăn uống'),
    (key: 'cafe', label: 'Cà phê'),
    (key: 'shopping', label: 'Mua sắm'),
    (key: 'home', label: 'Nhà'),
    (key: 'work', label: 'Công việc'),
    (key: 'other', label: 'Khác'),
  ];

  BumpReviewItem? get _current {
    if (widget.items.isEmpty) return null;
    final idx = widget.activeIndex.clamp(0, widget.items.length - 1);
    return widget.items[idx];
  }

  @override
  void initState() {
    super.initState();
    _syncCurrentItem();
  }

  @override
  void didUpdateWidget(covariant FinaMapBumpReviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final curId = _current?.id;
    if (curId != _loadedItemId) {
      _syncCurrentItem();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _syncCurrentItem() {
    final item = _current;
    _loadedItemId = item?.id;
    _selectedAddress = '';
    _nearby = const [];
    if (item == null) {
      _nameCtrl.text = '';
      return;
    }
    _nameCtrl.text = item.kind == BumpReviewItemKind.stay ? '' : item.title;
    _categoryTag = item.unmappedPlace?.categoryTag ?? 'food';
    if (item.hasCoordinates) {
      unawaited(_fetchNearby(item.id, item.lat!, item.lng!));
    }
  }

  Future<void> _fetchNearby(String itemId, double lat, double lng) async {
    setState(() => _loadingPois = true);
    try {
      final list = await _poiService.fetchNearbySuggestions(
        lat: lat,
        lng: lng,
        savedPlaces: widget.savedPlaces,
        radiusMeters: 200,
      );
      if (!mounted || _loadedItemId != itemId) return;
      setState(() {
        _nearby = list.take(5).toList(growable: false);
        _loadingPois = false;
      });
    } catch (_) {
      if (!mounted || _loadedItemId != itemId) return;
      setState(() => _loadingPois = false);
    }
  }

  Future<void> _handleSave(BumpReviewItem item) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      if (widget.onOpenFullEditor != null) {
        widget.onOpenFullEditor!(item);
      }
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        item,
        name: name,
        address: _selectedAddress,
        categoryTag: _categoryTag,
        lat: item.lat,
        lng: item.lng,
      );
      HapticService.instance.play(Haptic.success);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _current;
    if (item == null) return const SizedBox.shrink();
    final t = FinaMapThemeHelper.of(context);

    if (!widget.expanded) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Material(
          color: t.pillBg,
          borderRadius: BorderRadius.circular(999),
          elevation: 3,
          shadowColor: Colors.black.withOpacity(t.isDark ? 0.35 : 0.16),
          child: InkWell(
            key: const Key('finamap_bump_review_pill'),
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              HapticService.instance.play(Haptic.select);
              widget.onExpandedChanged(true);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EzLucide.mapPin, size: 15, color: t.pillFg),
                  const SizedBox(width: 6),
                  Text(
                    '${widget.items.length} điểm mới',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: t.pillFg,
                      fontFeatures: FinaMapThemeHelper.tabularNums,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final idx = widget.activeIndex.clamp(0, widget.items.length - 1);
    final timeNote = item.stay != null
        ? '${DateFormat('dd/MM · HH:mm').format(item.stay!.arrivedAt.toLocal())} · ${item.stay!.durationMinutes} phút'
        : item.subtitle;

    return Container(
      key: const Key('finamap_bump_review_card'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: FinaMapThemeHelper.cardDecoration(t).copyWith(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(t.isDark ? 0.42 : 0.16),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${idx + 1}/${widget.items.length}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: t.accent,
                    fontFeatures: FinaMapThemeHelper.tabularNums,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.kind == BumpReviewItemKind.stay
                          ? 'Bạn đã ghé đây?'
                          : (item.kind == BumpReviewItemKind.unmappedPlace
                              ? 'Chưa có vị trí'
                              : 'Xác nhận địa điểm'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                    Text(
                      timeNote,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: t.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Thu gọn',
                onPressed: () => widget.onExpandedChanged(false),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loadingPois)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: t.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Đang gợi ý địa điểm quanh đây...',
                    style: TextStyle(fontSize: 11.5, color: t.textSecondary),
                  ),
                ],
              ),
            )
          else if (_nearby.isNotEmpty) ...[
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _nearby.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final poi = _nearby[i];
                  final selected = _nameCtrl.text.trim() == poi.name.trim();
                  return ChoiceChip(
                    label: Text(
                      poi.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: selected,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      setState(() {
                        _nameCtrl.text = poi.name;
                        _selectedAddress = poi.address;
                      });
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _nameCtrl,
            style: TextStyle(fontSize: 13.5, color: t.textPrimary),
            decoration: InputDecoration(
              hintText: 'Tên địa điểm (VD: Highlands Coffee)...',
              hintStyle: TextStyle(fontSize: 12.5, color: t.textTertiary),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              filled: true,
              fillColor: t.bgElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 28,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final c = _categories[i];
                final selected = _categoryTag == c.key;
                return InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _categoryTag = c.key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? t.accentSoft : t.bgElevated,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected ? t.accent : t.borderSubtle,
                        width: 0.75,
                      ),
                    ),
                    child: Text(
                      c.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? t.accent : t.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton(
                onPressed: _saving ? null : () => widget.onSkip(item),
                child: Text(
                  'Bỏ qua',
                  style: TextStyle(color: t.textSecondary, fontSize: 13),
                ),
              ),
              if (widget.onOpenFullEditor != null)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => widget.onOpenFullEditor!(item),
                  child: Text(
                    'Chỉnh ghim',
                    style: TextStyle(color: t.textPrimary, fontSize: 12.5),
                  ),
                ),
              const Spacer(),
              FilledButton(
                key: const Key('finamap_bump_save_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: t.pillBg,
                  foregroundColor: t.pillFg,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  minimumSize: const Size(0, 36),
                ),
                onPressed: _saving ? null : () => _handleSave(item),
                child: Text(
                  item.hasCoordinates ? 'Lưu' : 'Ghim ngay',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

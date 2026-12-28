import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';

/// Explore tab displaying the 34 Vietnam provinces (Decision 19/2025/QĐ-TTg,
/// effective 01/07/2025) and world countries list with manual vs GPS badges.
/// Intentionally defers exact `m²` area percentage (per plan Section 4.4).
class FinaMapExploreTab extends StatefulWidget {
  final List<FinaMapRegionInfo> provinces;
  final List<FinaMapRegionInfo> countries;
  final Map<String, FinaMapManualRegion> markedByCode;
  final bool isMissingFiles;
  final Future<void> Function(FinaMapRegionInfo region, bool marked)
      onToggleMark;
  final ValueChanged<FinaMapRegionInfo> onJumpToRegion;

  const FinaMapExploreTab({
    super.key,
    required this.provinces,
    required this.countries,
    required this.markedByCode,
    required this.isMissingFiles,
    required this.onToggleMark,
    required this.onJumpToRegion,
  });

  @override
  State<FinaMapExploreTab> createState() => _FinaMapExploreTabState();
}

class _FinaMapExploreTabState extends State<FinaMapExploreTab> {
  int _subTab = 0; // 0 = 34 VN provinces, 1 = Countries
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final source = _subTab == 0 ? widget.provinces : widget.countries;
    final normQ = MultiSourcePoiService.normalizeText(_query);
    final filtered = source.where((r) {
      if (normQ.isEmpty) return true;
      return MultiSourcePoiService.normalizeText(r.nameVi).contains(normQ) ||
          MultiSourcePoiService.normalizeText(r.nameEn).contains(normQ) ||
          MultiSourcePoiService.normalizeText(r.group).contains(normQ);
    }).toList(growable: false);

    final markedProvinces = widget.provinces
        .where((r) => widget.markedByCode.containsKey(r.code))
        .length;
    final markedCountries = widget.countries
        .where((r) => widget.markedByCode.containsKey(r.code))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: _segBtn(
                  t,
                  label: '34 Tỉnh/TP ($markedProvinces/${widget.provinces.length})',
                  active: _subTab == 0,
                  onTap: () => setState(() => _subTab = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _segBtn(
                  t,
                  label: 'Quốc gia ($markedCountries)',
                  active: _subTab == 1,
                  onTap: () => setState(() => _subTab = 1),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            style: TextStyle(color: t.textPrimary, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: _subTab == 0
                  ? 'Tìm tỉnh/thành phố...'
                  : 'Tìm quốc gia...',
              hintStyle: TextStyle(color: t.textTertiary),
              prefixIcon:
                  Icon(EzLucide.search, size: 17, color: t.textTertiary),
              filled: true,
              fillColor: t.bgElevated,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Text(
            _subTab == 0
                ? 'Danh mục 34 tỉnh/TP theo QĐ 19/2025/QĐ-TTg (hiệu lực 01/07/2025). Chưa tính % diện tích m².'
                : 'Đánh dấu thủ công các quốc gia từng ghé thăm.',
            style: TextStyle(fontSize: 11.5, color: t.textTertiary),
          ),
        ),
        if (widget.isMissingFiles)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.warningSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Thiếu tệp tài nguyên ranh giới trên thiết bị. Vui lòng tải lại gói FinaMap trong Kho Plugin.',
                style: TextStyle(fontSize: 12.5, color: t.warning),
              ),
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Không có dữ liệu phù hợp.',
                    style: TextStyle(color: t.textSecondary, fontSize: 13.5),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom + 16,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => FinaMapThemeHelper.divider(t),
                  itemBuilder: (_, i) {
                    final r = filtered[i];
                    final mark = widget.markedByCode[r.code];
                    final isMarked = mark != null;
                    final isGps = mark?.source == 'gps';
                    return InkWell(
                      onTap: () => widget.onToggleMark(r, !isMarked),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isMarked
                                  ? EzLucide.circleCheck
                                  : Icons.radio_button_unchecked_rounded,
                              size: 20,
                              color: isMarked ? t.accent : t.textTertiary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.nameVi,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isMarked
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: t.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Text(
                                        r.group,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: t.textSecondary,
                                        ),
                                      ),
                                      if (isMarked) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: t.accentSoft,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            isGps ? 'GPS' : 'Tự đánh dấu',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: t.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Xem trên bản đồ',
                              onPressed: () => widget.onJumpToRegion(r),
                              icon: Icon(
                                EzLucide.navigation,
                                size: 17,
                                color: t.textSecondary,
                              ),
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

  Widget _segBtn(
    dynamic t, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? t.pillBg : t.bgElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? t.pillBg : t.borderSubtle,
            width: 0.75,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? t.pillFg : t.textSecondary,
            fontFeatures: FinaMapThemeHelper.tabularNums,
          ),
        ),
      ),
    );
  }
}

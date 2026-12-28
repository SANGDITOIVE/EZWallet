import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_drag_pin_sheet.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';

/// Compact cross-app location picker row embedded into AddTransactionPage,
/// QuickAdd / Voice / OCR confirmation popup, and Inbox Swipe review.
///
/// Automatically renders `SizedBox.shrink()` when FinaMap is not installed,
/// disabled, or invalid.
class TransactionLocationPickerBlock extends StatelessWidget {
  final FinaMapPinResult? selected;
  final ValueChanged<FinaMapPinResult?> onChanged;
  final String? unmatchedHintNotice;
  final String? initialSearchName;

  const TransactionLocationPickerBlock({
    super.key,
    required this.selected,
    required this.onChanged,
    this.unmatchedHintNotice,
    this.initialSearchName,
  });

  Future<void> _openPicker(BuildContext context) async {
    final repo = FinaMapStorageRepository(database);
    final places = await repo.listPlaces();
    if (!context.mounted) return;
    final picked = await FinaMapDragPinSheet.show(
      context,
      savedPlaces: places,
      initialPlaceId: selected?.existingPlaceId,
      initialName: selected?.name ?? initialSearchName ?? '',
      initialAddress: selected?.address ?? '',
      initialLat: selected?.lat,
      initialLng: selected?.lng,
      title: 'Gắn địa điểm diễn ra giao dịch',
    );
    if (picked != null) {
      onChanged(picked);
    }
  }

  /// Helper persisting a selected [FinaMapPinResult] after a transaction is saved.
  static Future<void> persistLinkForTransaction({
    required String transactionPk,
    required FinaMapPinResult? picked,
  }) async {
    if (picked == null || transactionPk.trim().isEmpty) return;
    final repo = FinaMapStorageRepository(database);
    String placeId;
    if (picked.existingPlaceId != null &&
        picked.existingPlaceId!.trim().isNotEmpty) {
      placeId = picked.existingPlaceId!;
      final existing = await repo.getPlace(placeId);
      if (existing != null && picked.hasCoordinates && !existing.hasCoordinates) {
        await repo.savePlace(existing.copyWith(
          lat: picked.lat,
          lng: picked.lng,
          address: picked.address.isNotEmpty ? picked.address : existing.address,
        ));
      }
    } else {
      final saved = await repo.savePlace(picked.toNewPlace());
      placeId = saved.placeId;
    }
    await repo.linkTransactionToPlace(
      transactionPk: transactionPk,
      placeId: placeId,
      source: picked.source,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<FinaMapRuntimeState>(
      valueListenable: FinaMapRuntime.instance.state,
      builder: (context, runtime, _) {
        if (!runtime.isLocationPickerAvailable) {
          return const SizedBox.shrink();
        }
        final t = FinaMapThemeHelper.of(context);
        final hasSelection = selected != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openPicker(context),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: t.bgElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: hasSelection ? t.accent : t.borderSubtle,
                    width: 0.75,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      hasSelection
                          ? (selected!.hasCoordinates
                              ? EzLucide.mapPin
                              : Icons.location_off_outlined)
                          : EzLucide.mapPin,
                      size: 17,
                      color: hasSelection
                          ? (selected!.hasCoordinates ? t.accent : t.warning)
                          : t.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasSelection
                                ? selected!.name
                                : 'Gắn địa điểm diễn ra giao dịch',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: hasSelection
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color:
                                  hasSelection ? t.textPrimary : t.textSecondary,
                            ),
                          ),
                          if (hasSelection && !selected!.hasCoordinates)
                            Text(
                              'Chưa xác định trên bản đồ',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: t.warning,
                              ),
                            )
                          else if (hasSelection && selected!.address.isNotEmpty)
                            Text(
                              selected!.address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: t.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (hasSelection)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onChanged(null),
                        icon: Icon(EzLucide.x, size: 16, color: t.textTertiary),
                      )
                    else
                      Icon(EzLucide.chevronRight,
                          size: 16, color: t.textTertiary),
                  ],
                ),
              ),
            ),
            if (!hasSelection &&
                unmatchedHintNotice != null &&
                unmatchedHintNotice!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: t.warningSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  unmatchedHintNotice!,
                  style: TextStyle(fontSize: 12, color: t.warning),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

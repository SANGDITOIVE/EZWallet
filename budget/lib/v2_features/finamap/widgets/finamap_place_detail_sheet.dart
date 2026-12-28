import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/place_icon_resolver.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';

enum PlaceDetailAction {
  dragPin,
  linkExisting,
  batchCreate,
  deletePlace,
  deletePlaceAndTransactions,
}

class FinaMapPlaceDetailSheet extends StatelessWidget {
  final FinaMapPlace place;
  final PlaceSpendingSummary spending;
  final int linkedTxCount;
  final String primaryCurrency;
  final bool isOffline;

  const FinaMapPlaceDetailSheet({
    super.key,
    required this.place,
    required this.spending,
    required this.linkedTxCount,
    this.primaryCurrency = 'VND',
    this.isOffline = false,
  });

  static Future<PlaceDetailAction?> show(
    BuildContext context, {
    required FinaMapPlace place,
    required PlaceSpendingSummary spending,
    required int linkedTxCount,
    String primaryCurrency = 'VND',
    bool isOffline = false,
  }) {
    return showModalBottomSheet<PlaceDetailAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FinaMapPlaceDetailSheet(
        place: place,
        spending: spending,
        linkedTxCount: linkedTxCount,
        primaryCurrency: primaryCurrency,
        isOffline: isOffline,
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final t = FinaMapThemeHelper.of(context);
    bool deleteTxToo = false;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          decoration: BoxDecoration(
            color: t.bgElevated2,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Xóa địa điểm "${place.name}"?',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  linkedTxCount > 0
                      ? 'Địa điểm này đang gắn $linkedTxCount giao dịch (tổng chi gộp ${FinaMapThemeHelper.formatCurrency(spending.grossExpensePrimary, currency: primaryCurrency)}). Mặc định chỉ xóa địa điểm và giữ nguyên giao dịch.'
                      : 'Địa điểm này chưa gắn giao dịch nào.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: t.textSecondary,
                    height: 1.4,
                    fontFeatures: FinaMapThemeHelper.tabularNums,
                  ),
                ),
                if (isOffline) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.warningSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Đang ngoại tuyến — thay đổi sẽ được đồng bộ khi có mạng trở lại.',
                      style: TextStyle(fontSize: 12.5, color: t.warning),
                    ),
                  ),
                ],
                if (linkedTxCount > 0) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setModalState(() => deleteTxToo = !deleteTxToo),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            deleteTxToo
                                ? Icons.check_box_outlined
                                : Icons.check_box_outline_blank_rounded,
                            size: 20,
                            color: deleteTxToo ? t.expense : t.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Xóa kèm $linkedTxCount giao dịch đang gắn',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: deleteTxToo ? t.expense : t.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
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
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Hủy'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: t.expense,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: Text(
                            deleteTxToo ? 'Xóa cả hai' : 'Xóa địa điểm',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed == true && context.mounted) {
      Navigator.of(context).pop(
        deleteTxToo
            ? PlaceDetailAction.deletePlaceAndTransactions
            : PlaceDetailAction.deletePlace,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: t.bgBase,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: t.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                PlaceIconResolver.buildPlaceAvatar(
                  context: context,
                  place: place,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        place.hasCoordinates
                            ? (place.address.isNotEmpty
                                ? place.address
                                : '${place.lat!.toStringAsFixed(5)}, ${place.lng!.toStringAsFixed(5)}')
                            : 'Chưa xác định trên bản đồ',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: place.hasCoordinates
                              ? t.textSecondary
                              : t.warning,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: FinaMapThemeHelper.cardDecoration(t),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tổng chi gộp đã xác nhận',
                    style: TextStyle(fontSize: 12, color: t.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        FinaMapThemeHelper.formatCurrency(
                          spending.grossExpensePrimary,
                          currency: primaryCurrency,
                        ),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: t.textPrimary,
                          fontFeatures: FinaMapThemeHelper.tabularNums,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${spending.transactionCount} giao dịch chi',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: t.textSecondary,
                          fontFeatures: FinaMapThemeHelper.tabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tổng chi gộp — MVP chưa tự trừ các khoản hoàn tiền.',
                    style: TextStyle(fontSize: 11.5, color: t.textTertiary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: FinaMapThemeHelper.cardDecoration(t),
              child: Column(
                children: [
                  _actionRow(
                    t,
                    icon: EzLucide.mapPin,
                    label: place.hasCoordinates
                        ? 'Kéo ghim / sửa địa điểm'
                        : 'Ghim lại trên bản đồ (Drag Pin)',
                    onTap: () =>
                        Navigator.of(context).pop(PlaceDetailAction.dragPin),
                  ),
                  FinaMapThemeHelper.divider(t),
                  _actionRow(
                    t,
                    icon: EzLucide.link,
                    label: 'Gắn giao dịch có sẵn (đơn hoặc nhiều)',
                    onTap: () => Navigator.of(context)
                        .pop(PlaceDetailAction.linkExisting),
                  ),
                  FinaMapThemeHelper.divider(t),
                  _actionRow(
                    t,
                    icon: EzLucide.layers,
                    label: 'Tạo nhiều giao dịch tại đây',
                    onTap: () => Navigator.of(context)
                        .pop(PlaceDetailAction.batchCreate),
                  ),
                  FinaMapThemeHelper.divider(t),
                  _actionRow(
                    t,
                    icon: EzLucide.trash2,
                    label: 'Xóa địa điểm',
                    color: t.expense,
                    onTap: () => _confirmDelete(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionRow(
    dynamic t, {
    required IconData icon,
    required String label,
    Color? color,
    required VoidCallback onTap,
  }) {
    final fg = color ?? t.textPrimary;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              Icon(EzLucide.chevronRight, size: 16, color: t.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

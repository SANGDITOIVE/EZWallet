import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Multi-select sheet allowing the user to link 1 or more existing transactions
/// to a FinaMap place in a single confirmation.
class FinaMapBatchLinkSheet extends StatefulWidget {
  final FinaMapPlace place;
  final List<Transaction> allTransactions;
  final Map<String, String> currentPlaceByTxPk;
  final String primaryCurrency;

  const FinaMapBatchLinkSheet({
    super.key,
    required this.place,
    required this.allTransactions,
    required this.currentPlaceByTxPk,
    this.primaryCurrency = 'VND',
  });

  static Future<List<String>?> show(
    BuildContext context, {
    required FinaMapPlace place,
    required List<Transaction> allTransactions,
    required Map<String, String> currentPlaceByTxPk,
    String primaryCurrency = 'VND',
  }) {
    return showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FinaMapBatchLinkSheet(
        place: place,
        allTransactions: allTransactions,
        currentPlaceByTxPk: currentPlaceByTxPk,
        primaryCurrency: primaryCurrency,
      ),
    );
  }

  @override
  State<FinaMapBatchLinkSheet> createState() => _FinaMapBatchLinkSheetState();
}

class _FinaMapBatchLinkSheetState extends State<FinaMapBatchLinkSheet> {
  final Set<String> _selected = <String>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final q = _query.trim().toLowerCase();
    final filtered = widget.allTransactions.where((tx) {
      if (tx.pairedTransactionFk != null &&
          tx.pairedTransactionFk!.trim().isNotEmpty) {
        return false;
      }
      if (q.isEmpty) return true;
      return tx.name.toLowerCase().contains(q) ||
          tx.note.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.82,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gắn giao dịch vào địa điểm',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        ),
                      ),
                      Text(
                        widget.place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                      ),
                    ],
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
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(color: t.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Lọc theo tên giao dịch...',
                hintStyle: TextStyle(color: t.textTertiary, fontSize: 14),
                prefixIcon:
                    Icon(EzLucide.search, size: 18, color: t.textTertiary),
                filled: true,
                fillColor: t.bgElevated,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'Không tìm thấy giao dịch phù hợp.',
                      style: TextStyle(color: t.textSecondary, fontSize: 13.5),
                    ),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => FinaMapThemeHelper.divider(t),
                    itemBuilder: (_, i) {
                      final tx = filtered[i];
                      final isChecked = _selected.contains(tx.transactionPk);
                      final linkedPlace =
                          widget.currentPlaceByTxPk[tx.transactionPk];
                      final dateStr =
                          DateFormat('dd/MM/yyyy').format(tx.dateCreated);
                      final amtStr = FinaMapThemeHelper.formatCurrency(
                        tx.amount.abs(),
                        currency: widget.primaryCurrency,
                      );
                      return InkWell(
                        onTap: () {
                          setState(() {
                            if (!isChecked) {
                              _selected.add(tx.transactionPk);
                            } else {
                              _selected.remove(tx.transactionPk);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isChecked
                                    ? EzLucide.circleCheck
                                    : Icons.radio_button_unchecked_rounded,
                                size: 20,
                                color: isChecked ? t.accent : t.textTertiary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.name.trim().isEmpty
                                          ? '(Không tên)'
                                          : tx.name,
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
                                      linkedPlace != null
                                          ? '$dateStr · Đã gắn nơi khác'
                                          : dateStr,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: t.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                tx.income ? '+$amtStr' : '-$amtStr',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: tx.income ? t.income : t.expense,
                                  fontFeatures: FinaMapThemeHelper.tabularNums,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.pillBg,
                    foregroundColor: t.pillFg,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.of(context).pop(_selected.toList()),
                  child: Text(
                    _selected.isEmpty
                        ? 'Chọn ít nhất 1 giao dịch'
                        : 'Gắn ${_selected.length} giao dịch',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: FinaMapThemeHelper.tabularNums,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

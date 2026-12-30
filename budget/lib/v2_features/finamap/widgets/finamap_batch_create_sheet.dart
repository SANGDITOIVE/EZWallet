import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

class BatchCreateDraftRow {
  final TextEditingController titleCtrl = TextEditingController();
  final TextEditingController amountCtrl = TextEditingController();
  String? error;

  void dispose() {
    titleCtrl.dispose();
    amountCtrl.dispose();
  }
}

class BatchCreateOutcome {
  final int createdCount;
  final List<String> failedRowMessages;

  const BatchCreateOutcome({
    required this.createdCount,
    required this.failedRowMessages,
  });
}

/// Stage 3 sheet allowing users to create 1..20 expense transactions bound to a
/// specific FinaMap place with explicit per-row error reporting (never corrupts
/// valid rows if one row fails validation).
class FinaMapBatchCreateSheet extends StatefulWidget {
  final FinanceDatabase db;
  final FinaMapPlace place;
  final String defaultWalletPk;
  final String defaultCategoryPk;

  const FinaMapBatchCreateSheet({
    super.key,
    required this.db,
    required this.place,
    required this.defaultWalletPk,
    required this.defaultCategoryPk,
  });

  static Future<BatchCreateOutcome?> show(
    BuildContext context, {
    required FinanceDatabase db,
    required FinaMapPlace place,
    required String defaultWalletPk,
    required String defaultCategoryPk,
  }) {
    return showModalBottomSheet<BatchCreateOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FinaMapBatchCreateSheet(
        db: db,
        place: place,
        defaultWalletPk: defaultWalletPk,
        defaultCategoryPk: defaultCategoryPk,
      ),
    );
  }

  /// Pure helper reusable in Stage 3 unit tests.
  static Future<BatchCreateOutcome> executeRows({
    required FinanceDatabase db,
    required FinaMapPlace place,
    required List<({String title, double amount})> rows,
    required String walletPk,
    required String categoryPk,
  }) async {
    final repo = FinaMapStorageRepository(db);
    final now = DateTime.now();
    int created = 0;
    final errors = <String>[];

    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.title.trim().isEmpty) {
        errors.add('Dòng ${i + 1}: thiếu tên giao dịch.');
        continue;
      }
      if (!row.amount.isFinite || row.amount <= 0) {
        errors.add('Dòng ${i + 1}: số tiền phải lớn hơn 0.');
        continue;
      }
      try {
        final txPk = const Uuid().v4();
        final insertedTx = Transaction(
          transactionPk: txPk,
          name: row.title.trim(),
          amount: -row.amount.abs(),
          note: 'Ghi từ FinaMap (${place.name})',
          categoryFk: categoryPk,
          walletFk: walletPk,
          dateCreated: now,
          dateTimeModified: now,
          income: false,
          paid: true,
          skipPaid: false,
          upcomingTransactionNotification: false,
          createdAnotherFutureTransaction: false,
        );
        await db.into(db.transactions).insert(insertedTx);
        await V2ChangelogRecorder.recordTransactionUpsert(
          db,
          insertedTx,
          entityId: txPk,
        );
        await repo.linkTransactionToPlace(
          transactionPk: txPk,
          placeId: place.placeId,
          source: 'batch',
        );
        created++;
      } catch (e) {
        errors.add('Dòng ${i + 1}: lỗi lưu ($e).');
      }
    }

    return BatchCreateOutcome(
      createdCount: created,
      failedRowMessages: errors,
    );
  }

  @override
  State<FinaMapBatchCreateSheet> createState() =>
      _FinaMapBatchCreateSheetState();
}

class _FinaMapBatchCreateSheetState extends State<FinaMapBatchCreateSheet> {
  final List<BatchCreateDraftRow> _rows = [BatchCreateDraftRow()];
  bool _saving = false;

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    if (_rows.length >= 20) return;
    setState(() => _rows.add(BatchCreateDraftRow()));
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    final payload = <({String title, double amount})>[];
    for (final r in _rows) {
      final rawAmt = r.amountCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '');
      final amt = double.tryParse(rawAmt) ?? 0;
      payload.add((title: r.titleCtrl.text, amount: amt));
    }

    final outcome = await FinaMapBatchCreateSheet.executeRows(
      db: widget.db,
      place: widget.place,
      rows: payload,
      walletPk: widget.defaultWalletPk,
      categoryPk: widget.defaultCategoryPk,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.78,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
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
                        'Tạo nhiều giao dịch',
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
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              itemCount: _rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final r = _rows[i];
                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: r.titleCtrl,
                        style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'Món / khoản ${i + 1}',
                          hintStyle: TextStyle(color: t.textTertiary),
                          filled: true,
                          fillColor: t.bgElevated,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                BorderSide(color: t.borderSubtle, width: 0.75),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: r.amountCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 13.5,
                          fontFeatures: FinaMapThemeHelper.tabularNums,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Số tiền',
                          hintStyle: TextStyle(color: t.textTertiary),
                          filled: true,
                          fillColor: t.bgElevated,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                BorderSide(color: t.borderSubtle, width: 0.75),
                          ),
                        ),
                      ),
                    ),
                    if (_rows.length > 1)
                      IconButton(
                        onPressed: () {
                          final removed = _rows.removeAt(i);
                          removed.dispose();
                          setState(() {});
                        },
                        icon: Icon(EzLucide.trash2, size: 17, color: t.expense),
                      ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      side: BorderSide(color: t.borderStrong, width: 0.75),
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: _rows.length >= 20 ? null : _addRow,
                    icon: const Icon(EzLucide.plus, size: 16),
                    label: const Text('Thêm dòng'),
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
                        onPressed: _saving ? null : _submit,
                        child: Text(
                          _saving ? 'Đang lưu...' : 'Lưu ${_rows.length} dòng',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

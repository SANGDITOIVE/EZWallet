import 'package:easy_localization/easy_localization.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/plugins/models/plugin_transaction_proposal.dart';
import 'package:budget/v2_features/plugins/services/plugin_ai_bridge_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String _formatVnd(num amount) {
  final fmt = NumberFormat('#,##0', 'vi_VN');
  return '${fmt.format(amount.round().abs())} đ';
}

/// Native Pro/Classic bottom sheet allowing user to review/edit and confirm
/// a single transaction proposal from a plugin before saving to the main ledger.
Future<PluginTransactionProposal?> showPluginSingleProposalSheet(
  BuildContext context, {
  required String pluginName,
  required PluginTransactionProposal proposal,
  required List<TransactionWallet> wallets,
  required List<TransactionCategory> categories,
}) {
  final t = PluginThemeBridge.fromContext(context);
  final titleCtrl = TextEditingController(text: proposal.title);
  final amountCtrl = TextEditingController(
    text: proposal.amount == proposal.amount.roundToDouble()
        ? proposal.amount.round().toString()
        : proposal.amount.toString(),
  );
  final noteCtrl = TextEditingController(text: proposal.note);

  String direction = proposal.direction;
  DateTime occurredAt = proposal.occurredAt;
  String? selectedWalletId = wallets.any((w) => w.walletPk == proposal.walletId)
      ? proposal.walletId
      : (wallets.isNotEmpty ? wallets.first.walletPk : null);
  String? selectedCategoryId =
      categories.any((c) => c.categoryPk == proposal.categoryId)
          ? proposal.categoryId
          : _matchCategoryHint(categories, proposal.categoryHint, direction);

  return showModalBottomSheet<PluginTransactionProposal>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.bgElevated2,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          final dirCategories = categories
              .where((c) => c.income == (direction == 'income'))
              .toList();
          if (selectedCategoryId != null &&
              !dirCategories.any((c) => c.categoryPk == selectedCategoryId)) {
            selectedCategoryId = dirCategories.isNotEmpty
                ? dirCategories.first.categoryPk
                : null;
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: t.bgElevated,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: Text(
                      'Đề xuất từ plugin $pluginName',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Xác nhận giao dịch',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _directionPill(
                          t,
                          label: 'plugins.proposal_expense'.tr(),
                          selected: direction == 'expense',
                          activeColor: t.expense,
                          activeBg: t.expenseSoft,
                          onTap: () {
                            HapticService.instance.play(Haptic.select);
                            setSheetState(() {
                              direction = 'expense';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _directionPill(
                          t,
                          label: 'plugins.proposal_income'.tr(),
                          selected: direction == 'income',
                          activeColor: t.income,
                          activeBg: t.incomeSoft,
                          onTap: () {
                            HapticService.instance.play(Haptic.select);
                            setSheetState(() {
                              direction = 'income';
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _sheetTextField(
                    t,
                    controller: titleCtrl,
                    label: 'plugins.proposal_title'.tr(),
                  ),
                  const SizedBox(height: 10),
                  _sheetTextField(
                    t,
                    controller: amountCtrl,
                    label: 'plugins.proposal_amount'.tr(),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    tabularNumbers: true,
                  ),
                  if (wallets.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _sheetDropdown<String>(
                      t,
                      label: 'plugins.proposal_wallet'.tr(),
                      value: selectedWalletId,
                      items: wallets
                          .map(
                            (w) => DropdownMenuItem<String>(
                              value: w.walletPk,
                              child: Text(
                                w.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.textPrimary),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setSheetState(() {
                        selectedWalletId = v;
                      }),
                    ),
                  ],
                  if (dirCategories.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _sheetDropdown<String>(
                      t,
                      label: 'plugins.proposal_category'.tr(),
                      value: selectedCategoryId,
                      items: dirCategories
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c.categoryPk,
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.textPrimary),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setSheetState(() {
                        selectedCategoryId = v;
                      }),
                    ),
                  ],
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: occurredAt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setSheetState(() {
                          occurredAt = DateTime(
                            picked.year,
                            picked.month,
                            picked.day,
                            occurredAt.hour,
                            occurredAt.minute,
                          );
                        });
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.borderSubtle),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Ngày giao dịch',
                            style: TextStyle(
                              fontSize: 13,
                              color: t.textSecondary,
                            ),
                          ),
                          Text(
                            DateFormat('dd/MM/yyyy').format(occurredAt),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: t.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _sheetTextField(
                    t,
                    controller: noteCtrl,
                    label: 'plugins.proposal_note_optional'.tr(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: t.textPrimary,
                              side: BorderSide(color: t.borderStrong),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () {
                              HapticService.instance.play(Haptic.tap);
                              Navigator.of(ctx).pop(null);
                            },
                            child: const Text(
                              'Hủy',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: t.pillBg,
                              foregroundColor: t.pillFg,
                              elevation: 0,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () {
                              final parsedAmt = double.tryParse(
                                amountCtrl.text
                                    .trim()
                                    .replaceAll(',', '')
                                    .replaceAll(' ', ''),
                              );
                              final cleanTitle = titleCtrl.text.trim();
                              if (cleanTitle.isEmpty ||
                                  parsedAmt == null ||
                                  parsedAmt <= 0) {
                                HapticService.instance.play(Haptic.warning);
                                return;
                              }
                              HapticService.instance.play(Haptic.success);
                              Navigator.of(ctx).pop(
                                proposal.copyWith(
                                  title: cleanTitle,
                                  amount: parsedAmt,
                                  direction: direction,
                                  occurredAt: occurredAt,
                                  walletId: selectedWalletId,
                                  categoryId: selectedCategoryId,
                                  note: noteCtrl.text.trim(),
                                ),
                              );
                            },
                            child: const Text(
                              'Lưu giao dịch',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  ).whenComplete(() {
    titleCtrl.dispose();
    amountCtrl.dispose();
    noteCtrl.dispose();
  });
}

String? _matchCategoryHint(
  List<TransactionCategory> categories,
  String? hint,
  String direction,
) {
  final isIncome = direction == 'income';
  final scoped = categories.where((c) => c.income == isIncome).toList();
  if (hint != null && hint.trim().isNotEmpty) {
    final needle = hint.trim().toLowerCase();
    for (final c in scoped) {
      if (c.name.toLowerCase() == needle) return c.categoryPk;
    }
    for (final c in scoped) {
      if (c.name.toLowerCase().contains(needle) ||
          needle.contains(c.name.toLowerCase())) {
        return c.categoryPk;
      }
    }
  }
  return scoped.isNotEmpty ? scoped.first.categoryPk : null;
}

/// Native confirmation bottom sheet for batch proposals queued into Inbox Swipe.
Future<bool> showPluginBatchProposalSheet(
  BuildContext context, {
  required String pluginName,
  required List<PluginTransactionProposal> proposals,
  required int duplicateCount,
}) async {
  final t = PluginThemeBridge.fromContext(context);
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.bgElevated2,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.78,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: t.bgElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: t.borderSubtle),
                  ),
                  child: Text(
                    'Đề xuất từ plugin $pluginName',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: t.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Gửi ${proposals.length} giao dịch vào Inbox',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                if (duplicateCount > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Đã bỏ qua $duplicateCount đề xuất trùng khóa.',
                    style: TextStyle(fontSize: 12.5, color: t.warning),
                  ),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: Container(
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: proposals.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 0.75,
                        thickness: 0.75,
                        color: t.borderSubtle,
                      ),
                      itemBuilder: (_, idx) {
                        final item = proposals[idx];
                        final amountColor =
                            item.isIncome ? t.income : t.expense;
                        final sign = item.isIncome ? '+' : '-';
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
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
                                      DateFormat('dd/MM/yyyy')
                                          .format(item.occurredAt),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: t.textTertiary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '$sign${_formatVnd(item.amount)}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: amountColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Các mục sẽ nằm trong Inbox chờ bạn quẹt duyệt, chưa cộng vào sổ chính.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: t.textTertiary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: t.textPrimary,
                            side: BorderSide(color: t.borderStrong),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            HapticService.instance.play(Haptic.tap);
                            Navigator.of(ctx).pop(false);
                          },
                          child: const Text(
                            'Hủy',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: t.pillBg,
                            foregroundColor: t.pillFg,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text(
                            'Gửi vào Inbox duyệt',
                            style: TextStyle(fontWeight: FontWeight.w600),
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
      );
    },
  );
  return result == true;
}

/// First-use per-session consent sheet for host-proxied AI calls.
Future<PluginAiConsentDecision> showPluginAiConsentSheet(
  BuildContext context, {
  required String pluginName,
  required String providerLabel,
  required String purpose,
}) async {
  final t = PluginThemeBridge.fromContext(context);
  final decision = await showModalBottomSheet<PluginAiConsentDecision>(
    context: context,
    backgroundColor: t.bgElevated2,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cho phép "$pluginName" dùng AI?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Plugin sẽ gửi nội dung văn bản qua kết nối $providerLabel bạn đã cấu hình. Plugin không bao giờ nhìn thấy API key của bạn.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: t.textSecondary,
                  height: 1.45,
                ),
              ),
              if (purpose.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mục đích',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: t.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        purpose,
                        style: TextStyle(
                          fontSize: 13,
                          color: t.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.pillBg,
                    foregroundColor: t.pillFg,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () =>
                      Navigator.of(ctx).pop(PluginAiConsentDecision.allowSession),
                  child: const Text(
                    'Cho phép trong phiên này',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.textPrimary,
                          side: BorderSide(color: t.borderStrong),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () =>
                            Navigator.of(ctx).pop(PluginAiConsentDecision.allowOnce),
                        child: const Text(
                          'Chỉ lần này',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.expense,
                          side: BorderSide(color: t.expense.withOpacity(0.45)),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () =>
                            Navigator.of(ctx).pop(PluginAiConsentDecision.deny),
                        child: const Text(
                          'Từ chối',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return decision ?? PluginAiConsentDecision.deny;
}

Widget _directionPill(
  PluginThemeSnapshot t, {
  required String label,
  required bool selected,
  required Color activeColor,
  required Color activeBg,
  required VoidCallback onTap,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(999),
    onTap: onTap,
    child: Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? activeBg : t.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected ? activeColor.withOpacity(0.55) : t.borderSubtle,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: selected ? activeColor : t.textSecondary,
        ),
      ),
    ),
  );
}

Widget _sheetTextField(
  PluginThemeSnapshot t, {
  required TextEditingController controller,
  required String label,
  TextInputType? keyboardType,
  bool tabularNumbers = false,
}) {
  return TextField(
    controller: controller,
    keyboardType: keyboardType,
    style: TextStyle(
      fontSize: 14,
      color: t.textPrimary,
      fontFeatures: tabularNumbers ? const [FontFeature.tabularFigures()] : null,
    ),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: TextStyle(fontSize: 13, color: t.textSecondary),
      filled: true,
      fillColor: t.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.borderStrong, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
  );
}

Widget _sheetDropdown<T>(
  PluginThemeSnapshot t, {
  required String label,
  required T? value,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?> onChanged,
}) {
  return DropdownButtonFormField<T>(
    value: value,
    dropdownColor: t.bgElevated2,
    items: items,
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      labelStyle: TextStyle(fontSize: 13, color: t.textSecondary),
      filled: true,
      fillColor: t.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.borderSubtle),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    ),
  );
}

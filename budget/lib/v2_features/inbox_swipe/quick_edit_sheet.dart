import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../v2_core/theme/v2_theme.dart';
import 'inbox_swipe_controller.dart';

class QuickEditResult {
  final String merchantOrTitle;
  final int amountMinor;
  final String direction;
  final String? walletId;
  final String? categoryId;
  final bool isRefund;

  const QuickEditResult({
    required this.merchantOrTitle,
    required this.amountMinor,
    required this.direction,
    this.walletId,
    this.categoryId,
    this.isRefund = false,
  });
}

class QuickEditSheet extends ConsumerStatefulWidget {
  final InboxCardItem item;

  const QuickEditSheet({super.key, required this.item});

  @override
  ConsumerState<QuickEditSheet> createState() => _QuickEditSheetState();
}

class _QuickEditSheetState extends ConsumerState<QuickEditSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String _direction;
  late String _categoryId;
  late String _walletId;
  late bool _isRefund;

  static List<(String, String)> _getDefaultCategories() => [
        ('coffee', 'v2.cat.coffee'.tr()),
        ('food', 'v2.cat.food'.tr()),
        ('transport', 'v2.cat.transport'.tr()),
        ('groceries', 'v2.cat.groceries'.tr()),
        ('bills', 'v2.cat.bills'.tr()),
        ('refund', 'v2.cat.refund'.tr()),
        ('other', 'v2.cat.other'.tr()),
      ];

  static List<(String, String)> _getDefaultWallets() => [
        ('0', 'v2.common.main_wallet'.tr()),
        ('wallet_bidv', 'BIDV'),
        ('wallet_vcb', 'Vietcombank'),
        ('wallet_mb', 'MB Bank'),
        ('wallet_momo', 'MoMo'),
        ('wallet_vnpay', 'VNPAY'),
        ('wallet_shopeepay', 'ShopeePay'),
      ];

  late List<(String, String)> _categories;
  late List<(String, String)> _wallets;

  @override
  void initState() {
    super.initState();
    _categories = _getDefaultCategories();
    _wallets = _getDefaultWallets();
    final p = widget.item.primary;
    _titleCtrl = TextEditingController(text: p.merchantOrTitle);
    _amountCtrl = TextEditingController(text: p.amountMinor.toString());
    _isRefund = widget.item.isRefund;
    _direction = _isRefund ? 'income' : p.direction;
    _categoryId = _isRefund ? 'refund' : (p.suggestedCategoryId ?? 'other');
    _walletId = p.suggestedWalletId ?? '0';
    _loadDbOptions();
  }

  Future<void> _loadDbOptions() async {
    final db = ref.read(v2DatabaseProvider);
    if (db == null) return;
    try {
      final dbCats = await db.select(db.categories).get();
      final dbWallets = await db.select(db.wallets).get();

      final catMap = {for (final c in _getDefaultCategories()) c.$1: c.$2};
      for (final c in dbCats) {
        catMap[c.categoryPk] = c.name;
      }

      final walletMap = {for (final w in _getDefaultWallets()) w.$1: w.$2};
      for (final w in dbWallets) {
        walletMap[w.walletPk] = w.name;
      }

      if (!mounted) return;
      setState(() {
        _categories = catMap.entries.map((e) => (e.key, e.value)).toList();
        _wallets = walletMap.entries.map((e) => (e.key, e.value)).toList();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text('v2.quick_edit.title'.tr(),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'v2.quick_edit.merchant_label'.tr(),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      style: V2Theme.tabularAmountStyle(context, fontSize: 17),
                      decoration: InputDecoration(
                        labelText: 'v2.quick_edit.amount_label'.tr(),
                        border: const OutlineInputBorder(),
                        suffixText: '₫',
                      ),
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                            value: 'expense',
                            label: Text('v2.common.expense'.tr())),
                        ButtonSegment(
                            value: 'income',
                            label: Text('v2.common.income'.tr())),
                        ButtonSegment(
                            value: 'transfer',
                            label: Text('v2.common.transfer'.tr())),
                      ],
                      selected: {_direction},
                      onSelectionChanged: (sel) {
                        setState(() {
                          _direction = sel.first;
                          if (_direction != 'income') {
                            _isRefund = false;
                            if (_categoryId == 'refund') _categoryId = 'other';
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: _isRefund
                            ? c.income.withOpacity(0.10)
                            : c.surfaceBase,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _isRefund ? c.income : c.borderSubtle,
                        ),
                      ),
                      child: SwitchListTile.adaptive(
                        value: _isRefund,
                        onChanged: (val) {
                          setState(() {
                            _isRefund = val;
                            if (val) {
                              _direction = 'income';
                              _categoryId = 'refund';
                            } else if (_categoryId == 'refund') {
                              _categoryId = 'other';
                            }
                          });
                        },
                        dense: true,
                        title: Text(
                          'v2.quick_edit.mark_refund'.tr(),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        subtitle: Text(
                          'v2.quick_edit.mark_refund_desc'.tr(),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('v2.quick_edit.category'.tr(),
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cat in _categories)
                          ChoiceChip(
                            label: Text(cat.$2),
                            selected: _categoryId == cat.$1,
                            onSelected: (_) => setState(() {
                              _categoryId = cat.$1;
                              if (cat.$1 == 'refund') {
                                _isRefund = true;
                                _direction = 'income';
                              } else if (_isRefund) {
                                _isRefund = false;
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('v2.quick_edit.wallet'.tr(),
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final w in _wallets)
                          ChoiceChip(
                            label: Text(w.$2),
                            selected: _walletId == w.$1,
                            onSelected: (_) =>
                                setState(() => _walletId = w.$1),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                final parsedAmount = int.tryParse(
                        _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
                    widget.item.primary.amountMinor;
                Navigator.of(context).pop(
                  QuickEditResult(
                    merchantOrTitle: _titleCtrl.text.trim().isEmpty
                        ? widget.item.primary.merchantOrTitle
                        : _titleCtrl.text.trim(),
                    amountMinor: parsedAmount,
                    direction: _isRefund ? 'income' : _direction,
                    walletId: _walletId,
                    categoryId: _isRefund ? 'refund' : _categoryId,
                    isRefund: _isRefund,
                  ),
                );
              },
              icon: const Icon(Icons.check_rounded),
              label: Text('v2.common.save_changes'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}

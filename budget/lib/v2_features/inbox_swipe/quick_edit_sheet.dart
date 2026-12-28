import 'package:drift/drift.dart' show OrderingTerm;
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_style.dart';
import '../../core/theme/category_icon_resolver.dart';
import '../../core/theme/pro_tokens.dart';
import '../../pages/demo/demo_tour_targets.dart';
import '../../v2_core/brands/brand_catalog.dart';
import '../../v2_core/brands/brand_widgets.dart';
import '../../v2_core/theme/notion_tokens.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/slide_to_confirm.dart';
import '../../v2_core/widgets/vapour_dissolve.dart';
import '../../v2_data/parsers/local_category_matcher.dart';
import '../finamap/services/finamap_runtime.dart';
import '../finamap/services/finamap_storage_repository.dart';
import '../finamap/widgets/finamap_drag_pin_sheet.dart';
import '../finamap/widgets/transaction_location_picker_block.dart';
import 'inbox_swipe_controller.dart';

class QuickEditResult {
  final String merchantOrTitle;
  final int amountMinor;
  final String direction;
  final String? walletId;
  final String? categoryId;
  final bool isRefund;
  final FinaMapPinResult? finaMapPin;

  const QuickEditResult({
    required this.merchantOrTitle,
    required this.amountMinor,
    required this.direction,
    this.walletId,
    this.categoryId,
    this.isRefund = false,
    this.finaMapPin,
  });
}

class QuickEditSheet extends ConsumerStatefulWidget {
  final InboxCardItem item;
  final bool approveOnSave;

  const QuickEditSheet({
    super.key,
    required this.item,
    this.approveOnSave = false,
  });

  @override
  ConsumerState<QuickEditSheet> createState() => _QuickEditSheetState();
}

class _QuickEditSheetState extends ConsumerState<QuickEditSheet> {
  final GlobalKey _sheetVapourKey = GlobalKey();
  bool _isVaporizingClose = false;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String _direction;
  late String _categoryId;
  late String _walletId;
  late bool _isRefund;
  bool _isCategoryExpanded = false;
  bool _isWalletExpanded = false;
  FinaMapPinResult? _selectedFinaMapPin;

  String get _selectedCategoryLabel {
    for (final cat in _categories) {
      if (cat.$1 == _categoryId) return cat.$2;
    }
    if (_categoryId.startsWith('demo-') ||
        _categoryId.contains('_') ||
        _categoryId.contains('-')) {
      return 'v2.cat.other'.tr();
    }
    return _categoryId;
  }

  ({String walletPk, String name, String? iconName}) get _selectedWallet {
    for (final w in _wallets) {
      if (w.walletPk == _walletId) return w;
    }
    return _wallets.isNotEmpty
        ? _wallets.first
        : (
            walletPk: _walletId,
            name: 'v2.common.main_wallet'.tr(),
            iconName: null,
          );
  }

  Widget _buildWalletIcon(String? iconName, {double size = 20, Color? accent}) {
    final brandId = BrandTagCodec.decodeWalletIcon(iconName);
    if (brandId != null) {
      return BrandIconWidget(brandId: brandId, size: size);
    }
    return Icon(
      Icons.account_balance_wallet_rounded,
      size: size,
      color: accent ?? Theme.of(context).colorScheme.primary,
    );
  }

  IconData _categoryIconFor(String catId, String label) {
    final pro = context.maybePro;
    return CategoryIconResolver.resolve(
      style: pro?.style ?? ProStyle.okx,
      iconName: catId,
      categoryName: label,
      isIncome: catId == 'refund' || _direction == 'income',
    ).icon;
  }

  static List<(String, String)> _getDefaultCategories() => [
        ('coffee', 'v2.cat.coffee'.tr()),
        ('food', 'v2.cat.food'.tr()),
        ('transport', 'v2.cat.transport'.tr()),
        ('groceries', 'v2.cat.groceries'.tr()),
        ('bills', 'v2.cat.bills'.tr()),
        ('refund', 'v2.cat.refund'.tr()),
        ('other', 'v2.cat.other'.tr()),
      ];

  static List<({String walletPk, String name, String? iconName})>
      _getFallbackWallets() => [
            (
              walletPk: '0',
              name: 'v2.common.main_wallet'.tr(),
              iconName: null,
            ),
          ];

  late List<(String, String)> _categories;
  late List<({String walletPk, String name, String? iconName})> _wallets;

  @override
  void initState() {
    super.initState();
    _categories = _getDefaultCategories();
    _wallets = _getFallbackWallets();
    final p = widget.item.primary;
    _titleCtrl = TextEditingController(text: p.merchantOrTitle);
    _amountCtrl = TextEditingController(
      text: _formatVndDigits(p.amountMinor.toString()),
    );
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
      final dbCats = await (db.select(db.categories)
            ..orderBy([(c) => OrderingTerm.asc(c.order)]))
          .get();
      final dbWallets = await (db.select(db.wallets)
            ..orderBy([(w) => OrderingTerm.asc(w.order)]))
          .get();

      final catMap = {for (final c in _getDefaultCategories()) c.$1: c.$2};
      for (final c in dbCats) {
        catMap[c.categoryPk] = c.name;
      }

      // Only show real wallets created by the user in SQLite — never inject
      // phantom bank/e-wallet entries (BIDV, MoMo, VCB, etc.).
      final realWallets = dbWallets.isNotEmpty
          ? dbWallets
              .map((w) => (
                    walletPk: w.walletPk,
                    name: w.name,
                    iconName: w.iconName,
                  ))
              .toList()
          : _getFallbackWallets();

      String resolvedWalletId = _walletId;
      if (dbWallets.isNotEmpty &&
          !dbWallets.any((w) => w.walletPk == resolvedWalletId)) {
        resolvedWalletId = LocalCategoryMatcher.matchExistingWalletPk(
              packageName: widget.item.primary.rawAppPkg,
              rawWalletIdOrHint: resolvedWalletId,
              userWallets: dbWallets,
            ) ??
            dbWallets.first.walletPk;
      }

      if (!mounted) return;
      setState(() {
        _categories = catMap.entries.map((e) => (e.key, e.value)).toList();
        _wallets = realWallets;
        _walletId = resolvedWalletId;
      });
      if (FinaMapRuntime.instance.isLocationPickerAvailable &&
          !widget.item.isTransferPair) {
        final hint = await FinaMapStorageRepository(db)
            .getPendingHint(widget.item.primary.id);
        if (hint != null && mounted) {
          setState(() {
            _selectedFinaMapPin = FinaMapPinResult(
              existingPlaceId: hint.suggestedPlaceId,
              name: hint.suggestedName,
              lat: hint.lat,
              lng: hint.lng,
              source: hint.source,
            );
          });
        }
      }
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    final canvasBg = isDark ? const Color(0xFF141414) : ProTokens.light.bgBase;
    final fieldBg = isDark ? const Color(0xFF1E1E1E) : ProTokens.light.surface;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.10)
        : ProTokens.light.borderSubtle;
    final titleColor = isDark ? Colors.white : ProTokens.light.textPrimary;
    final ProTokens? pro = context.maybePro;
    final Color accent = pro?.accent ?? Theme.of(context).colorScheme.primary;
    final Color accentSoft = accent.withOpacity(isDark ? 0.18 : 0.12);
    final bodyColor = isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary;

    InputDecoration notionFieldDecoration(String label, {String? suffix}) =>
        InputDecoration(
          labelText: label,
          suffixText: suffix,
          filled: true,
          fillColor: fieldBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
            borderSide: BorderSide(color: borderColor, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
            borderSide: BorderSide(color: borderColor, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
            borderSide: BorderSide(color: accent, width: 1.5),
          ),
        );

    return RepaintBoundary(
      key: _sheetVapourKey,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        decoration: BoxDecoration(
          color: canvasBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: borderColor, width: 1)),
        ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          NotionMetrics.screenPadding,
          12,
          NotionMetrics.screenPadding,
          16 + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.22)
                      : ProTokens.light.textPrimary.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(NotionMetrics.radiusPill),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.approveOnSave
                  ? (isVietnameseLocale(context)
                      ? 'Kiểm tra & lưu giao dịch'
                      : 'Review & Save Transaction')
                  : 'v2.quick_edit.title'.tr(),
              style: NotionTypography.sectionTitle(color: titleColor),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (BrandTagCodec.extractBrandIdFromNote(
                                widget.item.primary.sanitizedSnippet) !=
                            null ||
                        BrandTagCodec.stripBrandTagFromNote(
                          widget.item.primary.sanitizedSnippet,
                        ).isNotEmpty) ...[
                      Builder(builder: (_) {
                        final bId = BrandTagCodec.extractBrandIdFromNote(
                          widget.item.primary.sanitizedSnippet,
                        );
                        final cleanSnippet =
                            BrandTagCodec.stripBrandTagFromNote(
                          widget.item.primary.sanitizedSnippet,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: fieldBg,
                              borderRadius: BorderRadius.circular(
                                  NotionMetrics.radiusButton),
                              border: Border.all(color: borderColor, width: 1),
                            ),
                            child: Row(
                              children: [
                                if (bId != null) ...[
                                  BrandIconWidget(brandId: bId, size: 24),
                                  const SizedBox(width: 8),
                                ] else ...[
                                  Icon(
                                    Icons.notes_rounded,
                                    size: 16,
                                    color: bodyColor,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    cleanSnippet.isNotEmpty
                                        ? cleanSnippet
                                        : (BrandCatalogService.instance
                                                .byId(bId)
                                                ?.name ??
                                            bId!),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: NotionTypography.bodySm(
                                        color: bodyColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                    TextField(
                      controller: _titleCtrl,
                      decoration: notionFieldDecoration(
                        'v2.quick_edit.merchant_label'.tr(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [_VndThousandsDotFormatter()],
                      style: V2Theme.tabularAmountStyle(context, fontSize: 17),
                      decoration: notionFieldDecoration(
                        'v2.quick_edit.amount_label'.tr(),
                        suffix: '₫',
                      ),
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: 'expense',
                          label: Text('v2.common.expense'.tr()),
                        ),
                        ButtonSegment(
                          value: 'income',
                          label: Text('v2.common.income'.tr()),
                        ),
                        ButtonSegment(
                          value: 'transfer',
                          label: Text('v2.common.transfer'.tr()),
                        ),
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
                            ? ProTokens.light.income
                                .withOpacity(isDark ? 0.16 : 0.10)
                            : fieldBg,
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard),
                        border: Border.all(
                          color: _isRefund
                              ? ProTokens.light.income.withOpacity(0.45)
                              : borderColor,
                          width: 1,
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
                          style: NotionTypography.bodySm(color: titleColor)
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'v2.quick_edit.mark_refund_desc'.tr(),
                          style: NotionTypography.caption(color: bodyColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: fieldBg,
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard),
                        border: Border.all(
                          color: _isCategoryExpanded
                              ? accent.withOpacity(0.45)
                              : borderColor,
                          width: 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard - 1),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              onTap: () => setState(() {
                                _isCategoryExpanded = !_isCategoryExpanded;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: accentSoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        _categoryIconFor(
                                          _categoryId,
                                          _selectedCategoryLabel,
                                        ),
                                        size: 16,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'v2.quick_edit.category'.tr(),
                                            style: NotionTypography.caption(
                                              color: bodyColor,
                                            ).copyWith(
                                                fontWeight: FontWeight.w600),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _selectedCategoryLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: NotionTypography.bodySm(
                                              color: titleColor,
                                            ).copyWith(
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: _isCategoryExpanded ? 0.5 : 0.0,
                                      duration: NotionMetrics.motionFast,
                                      curve: Curves.easeOut,
                                      child: Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 22,
                                        color: bodyColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            AnimatedCrossFade(
                              firstChild: const SizedBox.shrink(),
                              secondChild: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: borderColor,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final cat in _categories)
                                          _NotionSelectChip(
                                            label: cat.$2,
                                            icon: _categoryIconFor(cat.$1, cat.$2),
                                            accent: accent,
                                            selected: _categoryId == cat.$1,
                                            isDark: isDark,
                                            onTap: () => setState(() {
                                              _categoryId = cat.$1;
                                              if (cat.$1 == 'refund') {
                                                _isRefund = true;
                                                _direction = 'income';
                                              } else if (_isRefund) {
                                                _isRefund = false;
                                              }
                                              _isCategoryExpanded = false;
                                            }),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              crossFadeState: _isCategoryExpanded
                                  ? CrossFadeState.showSecond
                                  : CrossFadeState.showFirst,
                              duration: NotionMetrics.motionFast,
                              sizeCurve: Curves.easeOutCubic,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: fieldBg,
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard),
                        border: Border.all(
                          color: _isWalletExpanded
                              ? accent.withOpacity(0.45)
                              : borderColor,
                          width: 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard - 1),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              onTap: () => setState(() {
                                _isWalletExpanded = !_isWalletExpanded;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: accentSoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: _buildWalletIcon(
                                        _selectedWallet.iconName,
                                        size: 20,
                                        accent: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'v2.quick_edit.wallet'.tr(),
                                            style: NotionTypography.caption(
                                              color: bodyColor,
                                            ).copyWith(
                                                fontWeight: FontWeight.w600),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _selectedWallet.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: NotionTypography.bodySm(
                                              color: titleColor,
                                            ).copyWith(
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: _isWalletExpanded ? 0.5 : 0.0,
                                      duration: NotionMetrics.motionFast,
                                      curve: Curves.easeOut,
                                      child: Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 22,
                                        color: bodyColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            AnimatedCrossFade(
                              firstChild: const SizedBox.shrink(),
                              secondChild: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: borderColor,
                                  ),
                                  for (final w in _wallets)
                                    InkWell(
                                      onTap: () => setState(() {
                                        _walletId = w.walletPk;
                                        _isWalletExpanded = false;
                                      }),
                                      child: Container(
                                        color: _walletId == w.walletPk
                                            ? accentSoft
                                            : Colors.transparent,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 10),
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: Center(
                                                child: _buildWalletIcon(
                                                  w.iconName,
                                                  size: 22,
                                                  accent: accent,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                w.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: NotionTypography.bodySm(
                                                  color: titleColor,
                                                ).copyWith(
                                                  fontWeight:
                                                      _walletId == w.walletPk
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            if (_walletId == w.walletPk)
                                              Icon(
                                                Icons.check_rounded,
                                                size: 18,
                                                color: accent,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              crossFadeState: _isWalletExpanded
                                  ? CrossFadeState.showSecond
                                  : CrossFadeState.showFirst,
                              duration: NotionMetrics.motionFast,
                              sizeCurve: Curves.easeOutCubic,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (FinaMapRuntime.instance.isLocationPickerAvailable &&
                        !widget.item.isTransferPair &&
                        _direction == 'expense') ...[
                      const SizedBox(height: 12),
                      TransactionLocationPickerBlock(
                        selected: _selectedFinaMapPin,
                        initialSearchName: _titleCtrl.text.trim(),
                        onChanged: (picked) {
                          setState(() => _selectedFinaMapPin = picked);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Material(
                  color: isDark
                      ? const Color(0xFF27272A)
                      : const Color(0xFFF4F4F5),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () async {
                      if (_isVaporizingClose) return;
                      _isVaporizingClose = true;
                      try {
                        await triggerVapourDissolve(context, _sheetVapourKey);
                        if (context.mounted) Navigator.of(context).pop();
                      } finally {
                        if (mounted) _isVaporizingClose = false;
                      }
                    },
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: Icon(
                        Icons.close_rounded,
                        size: 24,
                        color: isDark
                            ? const Color(0xFFF4F4F5)
                            : const Color(0xFF18181B),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DemoTourTarget(
                    id: DemoTourTargetIds.pendingQuickEditSave,
                    borderRadius: 30,
                    child: SlideToConfirm(
                      height: 60,
                      label: widget.approveOnSave
                          ? (isVietnameseLocale(context)
                              ? 'Trượt để xác nhận & lưu'
                              : 'Slide to confirm & save')
                          : (isVietnameseLocale(context)
                              ? 'Trượt để lưu thay đổi'
                              : 'Slide to save changes'),
                      confirmingLabel: isVietnameseLocale(context)
                          ? 'Đang lưu...'
                          : 'Saving...',
                      doneLabel: isVietnameseLocale(context)
                          ? 'Đã lưu'
                          : 'Saved',
                      resetAfter: null,
                      onConfirm: () async {
                        final parsedAmount = int.tryParse(
                              _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                            ) ??
                            widget.item.primary.amountMinor;
                        await Future<void>.delayed(
                            const Duration(milliseconds: 120));
                        if (!context.mounted) return;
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
                            finaMapPin: _selectedFinaMapPin,
                          ),
                        );
                      },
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
  }
}

class _NotionSelectChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color accent;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _NotionSelectChip({
    required this.label,
    required this.accent,
    required this.selected,
    required this.isDark,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? accent.withOpacity(isDark ? 0.22 : 0.14)
        : (isDark ? const Color(0xFF1E1E1E) : ProTokens.light.surface);
    final fg = selected
        ? accent
        : (isDark ? const Color(0xFFD0CEC9) : ProTokens.light.textPrimary);
    final border = selected
        ? accent.withOpacity(0.45)
        : (isDark
            ? Colors.white.withOpacity(0.10)
            : ProTokens.light.borderSubtle);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: NotionSurface.pillDecoration(
          backgroundColor: bg,
          borderColor: border,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: NotionTypography.caption(color: fg).copyWith(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


String _formatVndDigits(String rawDigits) {
  final digits = rawDigits.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buf.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buf.write('.');
    }
  }
  return buf.toString();
}

class _VndThousandsDotFormatter extends TextInputFormatter {
  const _VndThousandsDotFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = _formatVndDigits(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

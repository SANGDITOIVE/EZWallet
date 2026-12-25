import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/ai_receipt_scanner.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_board_colors.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:budget/v2_features/receipt_ocr/vn_stock_order_post_processor.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';

/// Opens the bottom sheet to add or edit a stock trade, dividend, adjustment,
/// or margin event. Supports optional prefill from OCR matched-order scan.
Future<bool?> showAddStockTradeSheet(
  BuildContext context, {
  String? walletPk,
  StockTradeSide initialSide = StockTradeSide.buy,
  String? initialSymbol,
  ParsedStockOrder? prefillOrder,
  StockTradeEntry? editingTrade,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => AddStockTradeSheet(
      walletPk: walletPk,
      initialSide: initialSide,
      initialSymbol: initialSymbol,
      prefillOrder: prefillOrder,
      editingTrade: editingTrade,
    ),
  );
}

class AddStockTradeSheet extends ConsumerStatefulWidget {
  final String? walletPk;
  final StockTradeSide initialSide;
  final String? initialSymbol;
  final ParsedStockOrder? prefillOrder;
  final StockTradeEntry? editingTrade;

  const AddStockTradeSheet({
    super.key,
    this.walletPk,
    this.initialSide = StockTradeSide.buy,
    this.initialSymbol,
    this.prefillOrder,
    this.editingTrade,
  });

  @override
  ConsumerState<AddStockTradeSheet> createState() => _AddStockTradeSheetState();
}

class _AddStockTradeSheetState extends ConsumerState<AddStockTradeSheet> {
  static const _uuid = Uuid();
  final GlobalKey _sheetVapourKey = GlobalKey();
  bool _isVaporizingClose = false;

  late String? _selectedWalletPk = widget.editingTrade?.walletFk ?? widget.walletPk;
  late StockTradeSide _side = widget.editingTrade != null
      ? StockTradeSide.fromWire(widget.editingTrade!.side)
      : widget.initialSide;

  final _symbolCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _grossCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  DateTime _executedAt = DateTime.now();
  bool _syncCash = true;
  bool _feeEditedManually = false;
  bool _taxEditedManually = false;
  bool _saving = false;

  List<StockSymbolCacheEntry> _symbolResults = const [];
  bool _showSuggestions = false;
  String? _selectedBoard;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingTrade;
    final prefill = widget.prefillOrder;
    if (edit != null) {
      _symbolCtrl.text = edit.symbol == kStockMarginSymbol ? '' : edit.symbol;
      if (edit.quantity > 0) _qtyCtrl.text = edit.quantity.toString();
      if (edit.priceVnd > 0) _priceCtrl.text = edit.priceVnd.toString();
      if (edit.grossAmountVnd > 0) _grossCtrl.text = edit.grossAmountVnd.toString();
      _feeCtrl.text = edit.feeVnd.toString();
      _taxCtrl.text = edit.taxVnd.toString();
      _feeEditedManually = true;
      _taxEditedManually = true;
      _syncCash = edit.syncCash;
      _executedAt = edit.executedAt;
      _noteCtrl.text = edit.note;
    } else if (prefill != null) {
      _applyParsedOrder(prefill);
    } else if ((widget.initialSymbol ?? '').isNotEmpty) {
      _symbolCtrl.text = widget.initialSymbol!.toUpperCase();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _prefillQuotePrice(_symbolCtrl.text);
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _symbolCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _grossCtrl.dispose();
    _feeCtrl.dispose();
    _taxCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _applyParsedOrder(ParsedStockOrder order) {
    _side = order.side == 'sell' ? StockTradeSide.sell : StockTradeSide.buy;
    if ((order.symbol ?? '').isNotEmpty) {
      _symbolCtrl.text = order.symbol!.toUpperCase();
    }
    if ((order.quantity ?? 0) > 0) {
      _qtyCtrl.text = order.quantity.toString();
    }
    if ((order.priceVnd ?? 0) > 0) {
      _priceCtrl.text = order.priceVnd.toString();
    }
    if (order.feeVnd != null) {
      _feeCtrl.text = order.feeVnd.toString();
      _feeEditedManually = true;
    }
    if (order.taxVnd != null) {
      _taxCtrl.text = order.taxVnd.toString();
      _taxEditedManually = true;
    }
    _executedAt = order.occurredAt;
    if ((order.brokerBrandId ?? '').isNotEmpty) {
      final configs = ref.read(walletStockConfigsProvider).valueOrNull ?? const {};
      for (final entry in configs.entries) {
        if ((entry.value.brokerBrandId ?? '').toLowerCase() ==
            order.brokerBrandId!.toLowerCase()) {
          _selectedWalletPk = entry.key;
          break;
        }
      }
    }
    _recomputeDefaults();
  }

  Future<void> _scanOrderWithCamera() async {
    final outcome = await OcrScannerPage.open(
      context,
      returnParsedOnly: true,
      initialHint: ReceiptScanHint.stockTradeOrder,
    );
    if (!mounted || outcome == null) return;
    final order = outcome.scanResult.stockOrder;
    final isVi = isVietnameseLocale(context);
    if (order != null) {
      setState(() => _applyParsedOrder(order));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã điền lệnh ${order.side == 'sell' ? 'Bán' : 'Mua'} ${order.symbol ?? ''} từ ảnh!'
                : 'Filled ${order.side == 'sell' ? 'Sell' : 'Buy'} ${order.symbol ?? ''} from image!',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Không nhận diện được thông tin lệnh khớp từ ảnh này.'
                : 'Could not detect matched order details from this image.',
          ),
        ),
      );
    }
  }

  void _onSymbolChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 120), () async {
      final db = ref.read(v2DatabaseProvider);
      if (db == null) return;
      final res = await db.searchStockSymbolsOffline(val, limit: 12);
      if (!mounted) return;
      setState(() {
        _symbolResults = res;
        _showSuggestions = true;
      });
    });
  }

  void _selectSymbol(StockSymbolCacheEntry entry) {
    setState(() {
      _symbolCtrl.text = entry.symbol;
      _selectedBoard = entry.board;
      _showSuggestions = false;
    });
    _prefillQuotePrice(entry.symbol);
  }

  Future<void> _prefillQuotePrice(String symbol) async {
    final quotes = ref.read(stockQuotesMapProvider).valueOrNull ?? const {};
    final q = quotes[symbol.toUpperCase()];
    if (q != null && q.price > 0 && _priceCtrl.text.trim().isEmpty) {
      setState(() {
        _priceCtrl.text = q.price.round().toString();
      });
      _recomputeDefaults();
    } else if (q == null) {
      unawaited(ref
          .read(stockMarketSyncControllerProvider.notifier)
          .refreshAll(force: false, extraSymbols: [symbol]));
    }
  }

  StockWalletConfigModel _activeConfig(Map<String, WalletStockConfigEntry> configs) {
    if (_selectedWalletPk != null && configs.containsKey(_selectedWalletPk)) {
      return StockDatabaseDao.configEntryToModel(configs[_selectedWalletPk]!);
    }
    if (configs.isNotEmpty) {
      return StockDatabaseDao.configEntryToModel(configs.values.first);
    }
    return StockWalletConfigModel(walletPk: _selectedWalletPk ?? '0');
  }

  int _parseInt(String s) {
    final cleaned = s.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(cleaned) ?? 0;
  }

  void _recomputeDefaults() {
    final configs = ref.read(walletStockConfigsProvider).valueOrNull ?? const {};
    final cfg = _activeConfig(configs);
    final qty = _parseInt(_qtyCtrl.text);
    final price = _parseInt(_priceCtrl.text);
    final gross = (_side == StockTradeSide.buy || _side == StockTradeSide.sell)
        ? qty * price
        : _parseInt(_grossCtrl.text);

    if (!_feeEditedManually) {
      final fee = _side == StockTradeSide.buy
          ? StockAccountingEngine.computeBuyFee(gross, cfg.buyFeeRatePct)
          : (_side == StockTradeSide.sell
              ? StockAccountingEngine.computeSellFee(gross, cfg.sellFeeRatePct)
              : 0);
      _feeCtrl.text = fee.toString();
    }
    if (!_taxEditedManually) {
      final tax = _side == StockTradeSide.sell
          ? StockAccountingEngine.computeSellTax(gross, cfg.sellTaxRatePct)
          : (_side == StockTradeSide.cashDividend
              ? StockAccountingEngine.computeDividendTax(gross, cfg.dividendTaxRatePct)
              : 0);
      _taxCtrl.text = tax.toString();
    }
    setState(() {});
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _executedAt,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_executedAt),
    );
    setState(() {
      _executedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _executedAt.hour,
        time?.minute ?? _executedAt.minute,
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final db = ref.read(v2DatabaseProvider);
    final configs = ref.read(walletStockConfigsProvider).valueOrNull ?? const {};
    final isVi = isVietnameseLocale(context);
    if (db == null || configs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Vui lòng tạo ví chứng khoán trước.'
                : 'Please create a securities wallet first.',
          ),
        ),
      );
      return;
    }

    final walletPk = (_selectedWalletPk != null && configs.containsKey(_selectedWalletPk))
        ? _selectedWalletPk!
        : configs.keys.first;
    final cfg = StockDatabaseDao.configEntryToModel(configs[walletPk]!);

    final isMargin = _side.isMarginEvent;
    final sym = isMargin ? kStockMarginSymbol : _symbolCtrl.text.trim().toUpperCase();
    if (!isMargin && sym.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Vui lòng nhập mã cổ phiếu.' : 'Please enter a stock ticker.',
          ),
        ),
      );
      return;
    }

    final qty = _parseInt(_qtyCtrl.text);
    final price = _parseInt(_priceCtrl.text);
    final gross = (_side == StockTradeSide.buy || _side == StockTradeSide.sell)
        ? qty * price
        : _parseInt(_grossCtrl.text);
    final fee = _parseInt(_feeCtrl.text);
    final tax = _parseInt(_taxCtrl.text);

    if ((_side == StockTradeSide.buy || _side == StockTradeSide.sell) &&
        (qty <= 0 || price <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Số lượng và giá khớp phải lớn hơn 0.'
                : 'Quantity and price must be greater than 0.',
          ),
        ),
      );
      return;
    }
    if (_side == StockTradeSide.stockDividend && qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Vui lòng nhập số lượng cổ phiếu thưởng/cổ tức.'
                : 'Please enter bonus/dividend share quantity.',
          ),
        ),
      );
      return;
    }
    if ((_side == StockTradeSide.cashDividend || isMargin) && gross <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Vui lòng nhập số tiền hợp lệ.'
                : 'Please enter a valid amount.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final nowUtc = DateTime.now().toUtc();
      final record = StockTradeRecord(
        id: widget.editingTrade?.id ?? _uuid.v4(),
        walletFk: walletPk,
        symbol: sym,
        side: _side,
        quantity: qty,
        priceVnd: price,
        grossAmountVnd: gross,
        feeVnd: fee,
        taxVnd: tax,
        syncCash: _side == StockTradeSide.stockDividend || _side == StockTradeSide.adjust
            ? false
            : _syncCash,
        executedAt: _executedAt,
        createdAt: widget.editingTrade?.createdAt ?? nowUtc,
        note: _noteCtrl.text.trim(),
      );
      await db.saveStockTradeWithOptionalCashTx(
        trade: record,
        config: cfg,
        existingLinkedTransactionFk: widget.editingTrade?.linkedTransactionFk,
      );
      if (!isMargin) {
        unawaited(ref
            .read(stockMarketSyncControllerProvider.notifier)
            .refreshAll(force: false, extraSymbols: [sym]));
      }
      if (mounted) {
        HapticService.instance.play(Haptic.success);
        final isInflow = _side == StockTradeSide.sell ||
            _side == StockTradeSide.cashDividend ||
            _side == StockTradeSide.stockDividend;
        showDistortionWaveOverlay(
          context,
          type: DistortionWaveType.vertical,
          palette: isInflow
              ? DistortionWavePalette.green
              : DistortionWavePalette.colorful,
          waveStyle: DistortionWaveStyle.subtle,
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi ? 'Không lưu được lệnh: $e' : 'Failed to save trade: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final configs = ref.watch(walletStockConfigsProvider).valueOrNull ?? const {};
    final allWallets =
        ref.watch(allWalletsStreamForStocksProvider).valueOrNull ?? const [];
    final walletNameMap = {for (final w in allWallets) w.walletPk: w.name};
    final valuation = ref.watch(portfolioValuationProvider);
    final quotes = ref.watch(stockQuotesMapProvider).valueOrNull ?? const {};

    final isVi = isVietnameseLocale(context);
    final cfg = _activeConfig(configs);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF15181F) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? Colors.white70 : const Color(0xFF64748B);

    final effectiveWalletPk =
        (_selectedWalletPk != null && configs.containsKey(_selectedWalletPk))
            ? _selectedWalletPk
            : (configs.isNotEmpty ? configs.keys.first : null);
    final symUpper = _symbolCtrl.text.trim().toUpperCase();
    final quote = quotes[symUpper];

    // Current holding info for warnings & avg cost preview
    HoldingPosition? existingPos;
    if (effectiveWalletPk != null && symUpper.isNotEmpty) {
      final sum = valuation.byWalletPk[effectiveWalletPk];
      if (sum != null) {
        for (final h in sum.holdings) {
          if (h.symbol == symUpper) {
            existingPos = h;
            break;
          }
        }
      }
    }

    final qty = _parseInt(_qtyCtrl.text);
    final price = _parseInt(_priceCtrl.text);
    final gross = (_side == StockTradeSide.buy || _side == StockTradeSide.sell)
        ? qty * price
        : _parseInt(_grossCtrl.text);
    final fee = _parseInt(_feeCtrl.text);
    final tax = _parseInt(_taxCtrl.text);
    final cashDelta = StockAccountingEngine.computeCashDeltaForTrade(
      side: _side,
      quantity: qty,
      priceVnd: price,
      grossAmountVnd: gross,
      feeVnd: fee,
      taxVnd: tax,
    );

    final isExceedingT25 = _side == StockTradeSide.sell &&
        existingPos != null &&
        qty > existingPos.availableQty;
    final isOutsideBand = (_side == StockTradeSide.buy || _side == StockTradeSide.sell) &&
        price > 0 &&
        quote != null &&
        quote.refPrice > 0 &&
        !VnBoardColors.isWithinPriceLimit(
          priceVnd: price,
          refPrice: quote.refPrice,
          ceilingPrice: quote.ceilingPrice,
          floorPrice: quote.floorPrice,
          board: _selectedBoard,
        );
    final isOddLot = (_side == StockTradeSide.buy || _side == StockTradeSide.sell) &&
        qty > 0 &&
        qty < 100;

    final settleAt = _side == StockTradeSide.buy
        ? VnTradingCalendar.computeSettleAt(_executedAt)
        : null;

    return RepaintBoundary(
      key: _sheetVapourKey,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle + header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
            child: Row(
              children: [
                Text(
                  widget.editingTrade != null
                      ? (isVi ? 'Sửa lệnh / sự kiện' : 'Edit trade / event')
                      : (isVi ? 'Thêm lệnh chứng khoán' : 'Add stock trade'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _scanOrderWithCamera,
                  icon: const Icon(Icons.document_scanner_rounded, size: 17),
                  label: Text(isVi ? 'Quét ảnh' : 'Scan'),
                ),
                IconButton(
                  onPressed: () async {
                    if (_isVaporizingClose) return;
                    _isVaporizingClose = true;
                    try {
                      await triggerVapourDissolve(context, _sheetVapourKey);
                      if (context.mounted) Navigator.of(context).pop();
                    } finally {
                      if (mounted) _isVaporizingClose = false;
                    }
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Trade side selector chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in StockTradeSide.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(isVi ? s.labelVi : s.labelEn),
                              selected: _side == s,
                              onSelected: (_) {
                                setState(() {
                                  _side = s;
                                  _feeEditedManually = false;
                                  _taxEditedManually = false;
                                  if (s == StockTradeSide.stockDividend ||
                                      s == StockTradeSide.adjust) {
                                    _syncCash = false;
                                  } else if (widget.editingTrade == null) {
                                    _syncCash = true;
                                  }
                                });
                                _recomputeDefaults();
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Wallet picker when > 1 securities wallet
                  if (configs.length > 1) ...[
                    DropdownButtonFormField<String>(
                      value: effectiveWalletPk,
                      decoration: InputDecoration(
                        labelText: isVi ? 'Ví chứng khoán' : 'Securities wallet',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final pk in configs.keys)
                          DropdownMenuItem(
                            value: pk,
                            child: Text(
                              walletNameMap[pk] ??
                                  (isVi ? 'Ví CK' : 'Securities'),
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedWalletPk = val);
                        _recomputeDefaults();
                      },
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Symbol search input (hidden for margin events)
                  if (!_side.isMarginEvent) ...[
                    TextField(
                      controller: _symbolCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: isVi
                            ? 'Mã cổ phiếu / ETF (VD: FPT, E1VFVN30)'
                            : 'Ticker / ETF (e.g. FPT, E1VFVN30)',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: quote != null && quote.price > 0
                            ? Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Center(
                                  widthFactor: 1,
                                  child: Text(
                                    VndAmountMapper.formatVnd(
                                      quote.price.round(),
                                      suffix: '₫',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: VnBoardColors.colorForPrice(
                                        price: quote.price,
                                        refPrice: quote.refPrice,
                                        ceilingPrice: quote.ceilingPrice,
                                        floorPrice: quote.floorPrice,
                                        brightness: Theme.of(context).brightness,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : null,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: _onSymbolChanged,
                    ),
                    if (_showSuggestions && _symbolResults.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        constraints: const BoxConstraints(maxHeight: 180),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1F2430) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _symbolResults.length,
                          itemBuilder: (_, idx) {
                            final item = _symbolResults[idx];
                            final typeUpper = item.stockType.toUpperCase();
                            final isFund =
                                typeUpper == 'ETF' || typeUpper == 'UNIT_TRUST';
                            return ListTile(
                              dense: true,
                              title: Row(
                                children: [
                                  Text(
                                    '${item.symbol}  ·  ${item.board}',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  if (isFund) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.indigo.withOpacity(0.16),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        typeUpper == 'ETF' ? 'ETF' : 'CCQ',
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.indigoAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Text(
                                item.organShortName.isNotEmpty
                                    ? item.organShortName
                                    : item.organName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _selectSymbol(item),
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],

                  // Quantity + Price row for Buy/Sell/Adjust/StockDividend
                  if (_side == StockTradeSide.buy ||
                      _side == StockTradeSide.sell ||
                      _side == StockTradeSide.adjust) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _qtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: _side == StockTradeSide.adjust
                                  ? (isVi ? 'Số lượng thực tế' : 'Actual quantity')
                                  : (isVi ? 'Số lượng (cp)' : 'Quantity (shares)'),
                              border: const OutlineInputBorder(),
                              isDense: true,
                              suffixIcon: (_side == StockTradeSide.sell &&
                                      existingPos != null &&
                                      existingPos.availableQty > 0)
                                  ? TextButton(
                                      onPressed: () {
                                        _qtyCtrl.text =
                                            existingPos!.availableQty.toString();
                                        _recomputeDefaults();
                                      },
                                      child: Text(
                                        isVi ? 'Hết' : 'All',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    )
                                  : null,
                            ),
                            onChanged: (_) => _recomputeDefaults(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: _side == StockTradeSide.adjust
                                  ? (isVi ? 'Giá vốn TB (₫)' : 'Avg cost (₫)')
                                  : (isVi ? 'Giá khớp (₫)' : 'Execution price (₫)'),
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => _recomputeDefaults(),
                          ),
                        ),
                      ],
                    ),
                    if (isOddLot)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          isVi
                              ? '• Lệnh lô lẻ (< 100 cp)'
                              : '• Odd-lot order (< 100 shares)',
                          style: TextStyle(fontSize: 11.5, color: Colors.amber.shade700),
                        ),
                      ),
                    if (isExceedingT25)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          isVi
                              ? '⚠ Khả dụng T+2.5 hiện có ${existingPos.availableQty} cp (chờ về ${existingPos.pendingQty} cp). Bạn vẫn có thể lưu nếu đã bán margin / nhập bù.'
                              : '⚠ T+2.5 available: ${existingPos.availableQty} sh (${existingPos.pendingQty} pending). You can still save for margin/backfill.',
                          style: TextStyle(fontSize: 11.5, color: Colors.orange.shade600),
                        ),
                      ),
                    if (isOutsideBand)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          isVi
                              ? '⚠ Giá nằm ngoài biên độ trần/sàn hôm nay (${VndAmountMapper.formatVnd(quote.floorPrice.round())} – ${VndAmountMapper.formatVnd(quote.ceilingPrice.round())}). Bỏ qua nếu là lệnh lịch sử.'
                              : '⚠ Price is outside today\'s floor/ceiling band (${VndAmountMapper.formatVnd(quote.floorPrice.round())} – ${VndAmountMapper.formatVnd(quote.ceilingPrice.round())}). Ignore for historical trades.',
                          style: TextStyle(fontSize: 11.5, color: Colors.orange.shade600),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ] else if (_side == StockTradeSide.stockDividend) ...[
                    TextField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isVi
                            ? 'Số lượng cổ phiếu nhận thêm'
                            : 'Bonus / dividend shares received',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    TextField(
                      controller: _grossCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: _side == StockTradeSide.cashDividend
                            ? (isVi
                                ? 'Tiền cổ tức gốc (₫, trước thuế)'
                                : 'Gross cash dividend (₫, pre-tax)')
                            : (isVi ? 'Số tiền (₫)' : 'Amount (₫)'),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => _recomputeDefaults(),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Fee + Tax row (editable)
                  if (_side == StockTradeSide.buy ||
                      _side == StockTradeSide.sell ||
                      _side == StockTradeSide.cashDividend) ...[
                    Row(
                      children: [
                        if (_side != StockTradeSide.cashDividend) ...[
                          Expanded(
                            child: TextField(
                              controller: _feeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText:
                                    '${isVi ? 'Phí' : 'Fee'} (${_side == StockTradeSide.buy ? cfg.buyFeeRatePct : cfg.sellFeeRatePct}%)',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (_) {
                                _feeEditedManually = true;
                                setState(() {});
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        if (_side == StockTradeSide.sell ||
                            _side == StockTradeSide.cashDividend)
                          Expanded(
                            child: TextField(
                              controller: _taxCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText:
                                    '${isVi ? 'Thuế' : 'Tax'} (${_side == StockTradeSide.sell ? cfg.sellTaxRatePct : cfg.dividendTaxRatePct}%)',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (_) {
                                _taxEditedManually = true;
                                setState(() {});
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Date & Time picker
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: isDark ? Colors.white24 : Colors.black26),
                    ),
                    leading: const Icon(Icons.calendar_today_rounded, size: 18),
                    title: Text(
                      DateFormat('dd/MM/yyyy • HH:mm').format(_executedAt),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: settleAt != null
                        ? Text(
                            '${isVi ? 'Dự kiến về T+2.5' : 'Est. T+2.5 settle'}: ${DateFormat('dd/MM HH:mm').format(VnTradingCalendar.toIctWallClock(settleAt))}',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                          )
                        : null,
                    trailing: const Icon(Icons.edit_rounded, size: 18),
                    onTap: _pickDateTime,
                  ),
                  const SizedBox(height: 10),

                  // Sync Cash toggle
                  if (_side != StockTradeSide.stockDividend &&
                      _side != StockTradeSide.adjust)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isVi ? 'Đồng bộ Tiền mặt khả dụng' : 'Sync available cash',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _syncCash
                            ? (isVi
                                ? 'Sẽ tự cộng/trừ tiền mặt trong ví CK (không tính vào Chi tiêu sinh hoạt).'
                                : 'Automatically adjusts cash in your securities wallet (excluded from living expenses).')
                            : (isVi
                                ? 'Tắt khi nhập cổ phiếu đang sở hữu sẵn để không lệch tiền mặt hiện tại.'
                                : 'Disable when backfilling existing holdings to avoid changing current cash.'),
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      value: _syncCash,
                      onChanged: (v) => setState(() => _syncCash = v),
                    ),

                  // Note
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Ghi chú (tùy chọn)' : 'Note (optional)',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Summary preview card
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.05)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              cashDelta < 0
                                  ? (isVi ? 'Tổng tiền thực trả' : 'Total payable')
                                  : (cashDelta > 0
                                      ? (isVi ? 'Tổng tiền thực nhận' : 'Net proceeds')
                                      : (isVi ? 'Biến động tiền' : 'Cash impact')),
                              style: TextStyle(fontSize: 12.5, color: textSecondary),
                            ),
                            Text(
                              VndAmountMapper.formatVnd(
                                cashDelta.abs(),
                                showSign: cashDelta != 0,
                                isIncome: cashDelta > 0,
                              ),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: VnBoardColors.colorForDelta(
                                  cashDelta.toDouble(),
                                  Theme.of(context).brightness,
                                ),
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        if (_side == StockTradeSide.buy && qty > 0 && price > 0) ...[
                          const SizedBox(height: 4),
                          Builder(
                            builder: (_) {
                              final oldQty = existingPos?.totalQty ?? 0;
                              final oldCost = existingPos?.costBasisVnd ?? 0;
                              final newAvg = (oldCost + gross + fee) / (oldQty + qty);
                              return Text(
                                isVi
                                    ? 'Giá vốn TB dự kiến: ${VndAmountMapper.formatVnd(newAvg.round())}/cp'
                                    : 'Est. avg cost: ${VndAmountMapper.formatVnd(newAvg.round())}/sh',
                                style: TextStyle(fontSize: 11.5, color: textSecondary),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Save CTA
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(
                  widget.editingTrade != null
                      ? (isVi ? 'Lưu thay đổi' : 'Save changes')
                      : (isVi ? 'Ghi nhận lệnh' : 'Record trade'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/stocks/vn_board_colors.dart';
import 'package:budget/v2_core/voice/voice_transaction_parser.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';

/// Confirmation sheet for voice-parsed Vietnam stock trades.
/// Automatically handles optional paired transfer between a normal bank/cash
/// wallet (e.g. BIDV) and the target securities wallet before recording the trade.
Future<bool?> showVoiceStockTradeConfirmSheet(
  BuildContext context, {
  required VoiceParsedStockTrade trade,
  String? rawTranscript,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _VoiceStockTradeConfirmSheet(
      initialTrade: trade,
      rawTranscript: rawTranscript,
    ),
  );
}

class _VoiceStockTradeConfirmSheet extends ConsumerStatefulWidget {
  final VoiceParsedStockTrade initialTrade;
  final String? rawTranscript;

  const _VoiceStockTradeConfirmSheet({
    required this.initialTrade,
    this.rawTranscript,
  });

  @override
  ConsumerState<_VoiceStockTradeConfirmSheet> createState() =>
      _VoiceStockTradeConfirmSheetState();
}

class _VoiceStockTradeConfirmSheetState
    extends ConsumerState<_VoiceStockTradeConfirmSheet> {
  static const _uuid = Uuid();
  final GlobalKey _sheetVapourKey = GlobalKey();
  bool _isVaporizingClose = false;

  late StockTradeSide _side = widget.initialTrade.side;
  late final _symbolCtrl =
      TextEditingController(text: widget.initialTrade.symbol);
  late final _qtyCtrl = TextEditingController(
    text: widget.initialTrade.quantity > 0
        ? widget.initialTrade.quantity.toString()
        : '',
  );
  late final _priceCtrl = TextEditingController(
    text: widget.initialTrade.priceVnd > 0
        ? widget.initialTrade.priceVnd.toString()
        : '',
  );

  late String? _securitiesWalletPk = widget.initialTrade.securitiesWalletPk;
  late String? _fundingWalletPk = widget.initialTrade.fundingWalletPk;
  late bool _autoTransfer = widget.initialTrade.fundingWalletPk != null;
  bool _saving = false;

  @override
  void dispose() {
    _symbolCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  int _parseInt(String raw) =>
      int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  Future<void> _confirmSave() async {
    if (_saving) return;
    final db = ref.read(v2DatabaseProvider);
    final configs = ref.read(walletStockConfigsProvider).valueOrNull ?? const {};
    final allWallets =
        ref.read(allWalletsStreamForStocksProvider).valueOrNull ?? const [];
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

    final secPk = (_securitiesWalletPk != null &&
            configs.containsKey(_securitiesWalletPk))
        ? _securitiesWalletPk!
        : configs.keys.first;
    final cfg = StockDatabaseDao.configEntryToModel(configs[secPk]!);

    final symbol = normalizeVnTickerAlias(_symbolCtrl.text);
    final qty = _parseInt(_qtyCtrl.text);
    final price = _parseInt(_priceCtrl.text);
    if (symbol.isEmpty || qty <= 0 || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Vui lòng kiểm tra mã, số lượng và giá khớp hợp lệ.'
                : 'Please verify ticker, quantity, and execution price.',
          ),
        ),
      );
      return;
    }

    final gross = qty * price;
    final fee = _side == StockTradeSide.buy
        ? StockAccountingEngine.computeBuyFee(gross, cfg.buyFeeRatePct)
        : StockAccountingEngine.computeSellFee(gross, cfg.sellFeeRatePct);
    final tax = _side == StockTradeSide.sell
        ? StockAccountingEngine.computeSellTax(gross, cfg.sellTaxRatePct)
        : 0;
    final netCashDelta = StockAccountingEngine.computeCashDeltaForTrade(
      side: _side,
      quantity: qty,
      priceVnd: price,
      grossAmountVnd: gross,
      feeVnd: fee,
      taxVnd: tax,
    );
    final transferAmount = netCashDelta.abs();

    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final nowUtc = now.toUtc();
      final walletMap = {for (final w in allWallets) w.walletPk: w};

      final canTransfer = _autoTransfer &&
          _fundingWalletPk != null &&
          _fundingWalletPk != secPk &&
          walletMap.containsKey(_fundingWalletPk) &&
          transferAmount > 0;

      if (canTransfer) {
        final fromPk = _side == StockTradeSide.buy ? _fundingWalletPk! : secPk;
        final toPk = _side == StockTradeSide.buy ? secPk : _fundingWalletPk!;
        final fromName = walletMap[fromPk]?.name ?? (isVi ? 'Ví' : 'Wallet');
        final toName = walletMap[toPk]?.name ?? (isVi ? 'Ví' : 'Wallet');
        final transferLabel = _side == StockTradeSide.buy
            ? (isVi
                ? 'Nạp tiền mua $symbol ($fromName → $toName)'
                : 'Fund $symbol buy ($fromName → $toName)')
            : (isVi
                ? 'Chuyển tiền bán $symbol ($fromName → $toName)'
                : 'Transfer $symbol sell proceeds ($fromName → $toName)');
        final transferNote = widget.rawTranscript ?? transferLabel;

        await db.transaction(() async {
          final outPk = _uuid.v4();
          final inPk = _uuid.v4();
          final outAmount = VndAmountMapper.toCashewSignedDouble(
            transferAmount,
            isIncome: false,
          );
          final inAmount = VndAmountMapper.toCashewSignedDouble(
            transferAmount,
            isIncome: true,
          );
          await db.into(db.transactions).insert(
                TransactionsCompanion.insert(
                  transactionPk: Value(outPk),
                  name: transferLabel,
                  amount: outAmount,
                  note: transferNote,
                  categoryFk: '0',
                  walletFk: Value(fromPk),
                  dateCreated: Value(now),
                  dateTimeModified: Value(nowUtc),
                  originalDateDue: Value(now),
                  income: const Value(false),
                  paid: const Value(true),
                  skipPaid: const Value(false),
                  budgetFksExclude: const Value([kTransferExcludedTag]),
                ),
              );
          await db.into(db.transactions).insert(
                TransactionsCompanion.insert(
                  transactionPk: Value(inPk),
                  name: transferLabel,
                  amount: inAmount,
                  note: transferNote,
                  categoryFk: '0',
                  walletFk: Value(toPk),
                  dateCreated: Value(now),
                  dateTimeModified: Value(nowUtc),
                  originalDateDue: Value(now),
                  income: const Value(true),
                  paid: const Value(true),
                  skipPaid: const Value(false),
                  budgetFksExclude: const Value([kTransferExcludedTag]),
                ),
              );
          final savedOut = await (db.select(db.transactions)
                ..where((t) => t.transactionPk.equals(outPk)))
              .getSingle();
          final savedIn = await (db.select(db.transactions)
                ..where((t) => t.transactionPk.equals(inPk)))
              .getSingle();
          await V2ChangelogRecorder.recordTransactionUpsert(
            db,
            savedOut,
            notify: false,
          );
          await V2ChangelogRecorder.recordTransactionUpsert(
            db,
            savedIn,
            notify: true,
          );
        });
      }

      final record = StockTradeRecord(
        id: _uuid.v4(),
        walletFk: secPk,
        symbol: symbol,
        side: _side,
        quantity: qty,
        priceVnd: price,
        grossAmountVnd: gross,
        feeVnd: fee,
        taxVnd: tax,
        syncCash: true,
        executedAt: now,
        createdAt: nowUtc,
        note: widget.rawTranscript ??
            (isVi ? 'Ghi nhận bằng giọng nói' : 'Recorded via voice'),
      );
      await db.saveStockTradeWithOptionalCashTx(
        trade: record,
        config: cfg,
      );

      unawaited(ref
          .read(stockMarketSyncControllerProvider.notifier)
          .refreshAll(force: false, extraSymbols: [symbol]));

      if (mounted) {
        HapticService.instance.play(Haptic.success);
        showDistortionWaveOverlay(
          context,
          type: DistortionWaveType.vertical,
          palette: _side == StockTradeSide.sell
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
    final normalWallets =
        allWallets.where((w) => !configs.containsKey(w.walletPk)).toList();
    final walletNameMap = {for (final w in allWallets) w.walletPk: w.name};

    final effectiveSecPk = (_securitiesWalletPk != null &&
            configs.containsKey(_securitiesWalletPk))
        ? _securitiesWalletPk
        : (configs.isNotEmpty ? configs.keys.first : null);
    final effectiveFundPk = (_fundingWalletPk != null &&
            normalWallets.any((w) => w.walletPk == _fundingWalletPk))
        ? _fundingWalletPk
        : (normalWallets.isNotEmpty ? normalWallets.first.walletPk : null);

    final cfg = (effectiveSecPk != null && configs.containsKey(effectiveSecPk))
        ? StockDatabaseDao.configEntryToModel(configs[effectiveSecPk]!)
        : StockWalletConfigModel(walletPk: effectiveSecPk ?? '0');

    final qty = _parseInt(_qtyCtrl.text);
    final price = _parseInt(_priceCtrl.text);
    final gross = qty * price;
    final fee = _side == StockTradeSide.buy
        ? StockAccountingEngine.computeBuyFee(gross, cfg.buyFeeRatePct)
        : StockAccountingEngine.computeSellFee(gross, cfg.sellFeeRatePct);
    final tax = _side == StockTradeSide.sell
        ? StockAccountingEngine.computeSellTax(gross, cfg.sellTaxRatePct)
        : 0;
    final totalCash = StockAccountingEngine.computeCashDeltaForTrade(
      side: _side,
      quantity: qty,
      priceVnd: price,
      grossAmountVnd: gross,
      feeVnd: fee,
      taxVnd: tax,
    ).abs();

    final isVi = isVietnameseLocale(context);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF15181F) : Colors.white;
    final isSell = _side == StockTradeSide.sell;
    final accent =
        isSell ? VnBoardColors.loss(brightness) : VnBoardColors.gain(brightness);

    return RepaintBoundary(
      key: _sheetVapourKey,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.mic_rounded, color: accent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isVi
                        ? 'Xác nhận lệnh CK từ giọng nói'
                        : 'Confirm voice stock trade',
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  onPressed: () async {
                    if (_isVaporizingClose) return;
                    _isVaporizingClose = true;
                    try {
                      await triggerVapourDissolve(context, _sheetVapourKey);
                      if (context.mounted) Navigator.of(context).pop(false);
                    } finally {
                      if (mounted) _isVaporizingClose = false;
                    }
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if ((widget.rawTranscript ?? '').isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '"${widget.rawTranscript}"',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
            Row(
              children: [
                ChoiceChip(
                  label: Text(isVi ? 'Mua' : 'Buy'),
                  selected: _side == StockTradeSide.buy,
                  onSelected: (_) => setState(() => _side = StockTradeSide.buy),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(isVi ? 'Bán' : 'Sell'),
                  selected: _side == StockTradeSide.sell,
                  onSelected: (_) => setState(() => _side = StockTradeSide.sell),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _symbolCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Mã CK / ETF' : 'Ticker / ETF',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Số lượng' : 'Quantity',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Giá (₫)' : 'Price (₫)',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (configs.isNotEmpty)
              DropdownButtonFormField<String>(
                value: effectiveSecPk,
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
                        walletNameMap[pk] ?? (isVi ? 'Ví CK' : 'Securities'),
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _securitiesWalletPk = v),
              ),
            if (normalWallets.isNotEmpty) ...[
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _autoTransfer,
                onChanged: (v) => setState(() {
                  _autoTransfer = v;
                  if (v && _fundingWalletPk == null) {
                    _fundingWalletPk = effectiveFundPk;
                  }
                }),
                title: Text(
                  isSell
                      ? (isVi
                          ? 'Tự động chuyển tiền bán về ví ngân hàng'
                          : 'Auto-transfer sell proceeds to bank wallet')
                      : (isVi
                          ? 'Tự động chuyển tiền từ ví ngân hàng vào ví CK'
                          : 'Auto-transfer funds from bank wallet to securities'),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _autoTransfer && effectiveFundPk != null
                      ? (isSell
                          ? '${walletNameMap[effectiveSecPk] ?? (isVi ? "Ví CK" : "Securities")} → ${walletNameMap[effectiveFundPk] ?? (isVi ? "Ví" : "Wallet")}: ${VndAmountMapper.formatVnd(totalCash)}'
                          : '${walletNameMap[effectiveFundPk] ?? (isVi ? "Ví" : "Wallet")} → ${walletNameMap[effectiveSecPk] ?? (isVi ? "Ví CK" : "Securities")}: ${VndAmountMapper.formatVnd(totalCash)}')
                      : (isVi
                          ? 'Chỉ ghi nhận lệnh bằng tiền sẵn có trong ví CK'
                          : 'Record trade using existing securities wallet cash only'),
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
              if (_autoTransfer)
                DropdownButtonFormField<String>(
                  value: effectiveFundPk,
                  decoration: InputDecoration(
                    labelText: isSell
                        ? (isVi ? 'Ví nhận tiền bán' : 'Destination wallet')
                        : (isVi ? 'Ví nguồn thanh toán' : 'Funding wallet'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    for (final w in normalWallets)
                      DropdownMenuItem(
                        value: w.walletPk,
                        child: Text(w.name),
                      ),
                  ],
                  onChanged: (v) => setState(() => _fundingWalletPk = v),
                ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isVi
                        ? 'Giá trị ${isSell ? 'thực nhận' : 'cần thanh toán'} (gồm phí/thuế)'
                        : '${isSell ? 'Net proceeds' : 'Total payable'} (incl. fees/tax)',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    VndAmountMapper.formatVnd(totalCash),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _confirmSave,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_rounded),
              label: Text(
                _autoTransfer && normalWallets.isNotEmpty
                    ? (isSell
                        ? (isVi
                            ? 'Ghi nhận bán & chuyển tiền về ví'
                            : 'Record sell & transfer proceeds')
                        : (isVi
                            ? 'Chuyển tiền & ghi nhận mua'
                            : 'Transfer & record buy'))
                    : (isVi ? 'Xác nhận ghi nhận lệnh' : 'Confirm & record trade'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

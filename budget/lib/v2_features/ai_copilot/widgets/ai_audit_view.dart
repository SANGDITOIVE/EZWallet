import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_fix_preview_sheet.dart';
import 'package:flutter/material.dart';

class AiAuditView extends StatefulWidget {
  final bool startInReconciliation;
  final ValueNotifier<bool>? reconcileModeNotifier;

  const AiAuditView({
    super.key,
    this.startInReconciliation = false,
    this.reconcileModeNotifier,
  });

  @override
  State<AiAuditView> createState() => _AiAuditViewState();
}

class _AiAuditViewState extends State<AiAuditView> {
  late bool _reconcileMode;
  int _lookbackDays = 30;
  AiAuditAnomalyType? _filterType;
  bool _scanning = false;
  bool _aiReviewing = false;
  AuditReport? _report;
  AiNarrativeResponse? _aiReview;

  List<TransactionWallet> _wallets = const [];
  String? _selectedWalletPk;
  final _actualBalanceCtrl = TextEditingController();
  ReconciliationResult? _recResult;
  AiNarrativeResponse? _recAi;
  ({String message, Future<void> Function() undo})? _lastUndoAction;

  static const List<AiAuditAnomalyType> _groupOrder = [
    AiAuditAnomalyType.duplicate,
    AiAuditAnomalyType.wrongSign,
    AiAuditAnomalyType.unlinkedTransfer,
    AiAuditAnomalyType.categoryMismatch,
    AiAuditAnomalyType.amountOutlier,
    AiAuditAnomalyType.abnormalRecurring,
  ];

  @override
  void initState() {
    super.initState();
    _reconcileMode =
        widget.reconcileModeNotifier?.value ?? widget.startInReconciliation;
    widget.reconcileModeNotifier?.addListener(_onModeTrigger);
    _init();
  }

  @override
  void didUpdateWidget(covariant AiAuditView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reconcileModeNotifier != widget.reconcileModeNotifier) {
      oldWidget.reconcileModeNotifier?.removeListener(_onModeTrigger);
      widget.reconcileModeNotifier?.addListener(_onModeTrigger);
      if (widget.reconcileModeNotifier != null) {
        _reconcileMode = widget.reconcileModeNotifier!.value;
      }
    }
  }

  @override
  void dispose() {
    widget.reconcileModeNotifier?.removeListener(_onModeTrigger);
    _actualBalanceCtrl.dispose();
    super.dispose();
  }

  void _onModeTrigger() {
    final next = widget.reconcileModeNotifier?.value;
    if (next == null || next == _reconcileMode || !mounted) return;
    setState(() => _reconcileMode = next);
  }

  Future<void> _init() async {
    final wallets = await database.getAllWallets();
    if (!mounted) return;
    setState(() {
      _wallets = wallets;
      _selectedWalletPk = wallets.isNotEmpty ? wallets.first.walletPk : null;
    });
    await _runAudit();
  }

  Future<AllWallets> _allWallets() async {
    final list = await database.getAllWallets();
    return AllWallets(
      list: list,
      indexedByPk: {for (final w in list) w.walletPk: w},
    );
  }

  Future<void> _runAudit() async {
    setState(() {
      _scanning = true;
      _aiReview = null;
    });
    try {
      final aw = await _allWallets();
      final report = await AiTransactionAuditorEngine.auditTransactions(
        database,
        aw,
        lookbackDays: _lookbackDays,
      );
      if (mounted) setState(() => _report = report);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _askAiAuditReview() async {
    final r = _report;
    if (r == null) return;
    setState(() => _aiReviewing = true);
    try {
      final agent =
          await AiCopilotStorageRepository(database).getAgent('tx_auditor');
      final res = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).reviewAuditFindings(report: r, agent: agent);
      if (mounted) setState(() => _aiReview = res);
    } finally {
      if (mounted) setState(() => _aiReviewing = false);
    }
  }

  Future<void> _applyFix(AiFixProposal proposal) async {
    final confirmed = await AiFixPreviewSheet.show(
      context,
      db: database,
      proposal: proposal,
    );
    if (!confirmed || !mounted) return;
    final res = await AiFixProposalExecutor(database).execute(proposal);
    if (!mounted) return;
    if (res.ok && res.undo != null) {
      setState(() => _lastUndoAction = (message: res.message, undo: res.undo!));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(res.message),
        action: res.undo != null
            ? SnackBarAction(
                label: 'Hoàn tác',
                onPressed: () async {
                  await res.undo!();
                  if (!mounted) return;
                  setState(() => _lastUndoAction = null);
                  if (_reconcileMode) {
                    await _runReconcile();
                  } else {
                    await _runAudit();
                  }
                },
              )
            : null,
      ),
    );
    if (res.ok) {
      if (_reconcileMode) {
        await _runReconcile();
      } else {
        await _runAudit();
      }
    }
  }

  Future<void> _runReconcile() async {
    final wPk = _selectedWalletPk;
    final raw = _actualBalanceCtrl.text.replaceAll(RegExp(r'[^0-9.\-]'), '');
    final actual = double.tryParse(raw);
    if (wPk == null || actual == null) return;
    setState(() {
      _scanning = true;
      _recAi = null;
    });
    try {
      final aw = await _allWallets();
      final res = await AiReconciliationEngine.reconcileWallet(
        database,
        aw,
        walletPk: wPk,
        actualBalance: actual,
      );
      if (mounted) setState(() => _recResult = res);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _askAiRecReview() async {
    final r = _recResult;
    if (r == null) return;
    setState(() => _aiReviewing = true);
    try {
      final agent =
          await AiCopilotStorageRepository(database).getAgent('tx_auditor');
      final res = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).reviewReconciliation(result: r, agent: agent);
      if (mounted) setState(() => _recAi = res);
    } finally {
      if (mounted) setState(() => _aiReviewing = false);
    }
  }

  String _typeLabel(AiAuditAnomalyType t) => switch (t) {
        AiAuditAnomalyType.duplicate => 'Trùng lặp',
        AiAuditAnomalyType.unlinkedTransfer => 'Chuyển ví',
        AiAuditAnomalyType.wrongSign => 'Sai thu/chi',
        AiAuditAnomalyType.categoryMismatch => 'Lệch danh mục',
        AiAuditAnomalyType.amountOutlier => 'Số tiền lạ',
        AiAuditAnomalyType.abnormalRecurring => 'Định kỳ',
      };

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              SegmentedButton<bool>(
                style: SegmentedButton.styleFrom(
                  backgroundColor: p.surface,
                  foregroundColor: p.textSecondary,
                  selectedBackgroundColor: p.pillSelectedBg,
                  selectedForegroundColor: p.pillSelectedFg,
                  side: BorderSide(color: p.border, width: 0.75),
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text('Dữ liệu')),
                  ButtonSegment(value: true, label: Text('Khớp số dư')),
                ],
                selected: {_reconcileMode},
                onSelectionChanged: (s) {
                  setState(() => _reconcileMode = s.first);
                  widget.reconcileModeNotifier?.value = s.first;
                },
              ),
              if (_lastUndoAction != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border, width: 0.75),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _lastUndoAction!.message,
                          style: TextStyle(fontSize: 12.5, color: p.textPrimary),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final undo = _lastUndoAction!.undo;
                          setState(() => _lastUndoAction = null);
                          await undo();
                          if (!mounted) return;
                          if (_reconcileMode) {
                            await _runReconcile();
                          } else {
                            await _runAudit();
                          }
                        },
                        child: const Text('Hoàn tác'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (!_reconcileMode)
                ..._buildAuditMode(p)
              else
                ..._buildReconcileMode(p),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFindingRow(AiCopilotPalette p, AuditFinding f) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: p.border, width: 0.75),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  f.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatAiMoney(f.amount),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: f.amount < 0 ? p.expense : p.income,
                  fontFeatures: kAiTabularNums,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            f.reason,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
          ),
          if (f.proposal != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _applyFix(f.proposal!),
              child: Text(f.proposal!.title),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showFilterAndAdviceSheet(AiCopilotPalette p) async {
    final report = _report;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        return AiCopilotThemeScope(
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              final sp = AiCopilotPalette.of(ctx);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Khoảng thời gian',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sp.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in const [30, 90, 180])
                          AiCopilotPillChip(
                            label: '$d ngày',
                            selected: _lookbackDays == d,
                            onTap: () {
                              setSheetState(() {});
                              setState(() => _lookbackDays = d);
                              _runAudit();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Loại mục',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sp.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AiCopilotPillChip(
                          label: 'Tất cả (${report?.findings.length ?? 0})',
                          selected: _filterType == null,
                          onTap: () {
                            setSheetState(() {});
                            setState(() => _filterType = null);
                          },
                        ),
                        for (final t in _groupOrder)
                          AiCopilotPillChip(
                            label:
                                '${_typeLabel(t)} (${report?.countByType(t) ?? 0})',
                            selected: _filterType == t,
                            onTap: () {
                              setSheetState(() {});
                              setState(() => _filterType = t);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(height: 1, thickness: 0.75, color: sp.border),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      key: const Key('data_filter_ai_advice_button'),
                      onPressed: (report != null &&
                              report.findings.isNotEmpty &&
                              !_aiReviewing)
                          ? () {
                              Navigator.of(ctx).pop();
                              _askAiAuditReview();
                            }
                          : null,
                      icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                      label: Text(
                        _aiReviewing
                            ? 'Đang xem...'
                            : 'Gợi ý rà soát của trợ lý EZ',
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  List<Widget> _buildAuditMode(AiCopilotPalette p) {
    final report = _report;
    final items = (report?.findings ?? const <AuditFinding>[])
        .where((f) => _filterType == null || f.type == _filterType)
        .toList();

    final grouped = <AiAuditAnomalyType, List<AuditFinding>>{};
    for (final f in items) {
      grouped.putIfAbsent(f.type, () => <AuditFinding>[]).add(f);
    }

    final filterLabel =
        _filterType == null ? 'Tất cả' : _typeLabel(_filterType!);

    return [
      Container(
        height: 44,
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.border, width: 0.75),
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                key: const Key('data_single_filter_block'),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(12),
                ),
                onTap: () => _showFilterAndAdviceSheet(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 16,
                        color: p.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '$_lookbackDays ngày · $filterLabel (${items.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                            fontFeatures: kAiTabularNums,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: p.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(width: 0.75, height: 22, color: p.border),
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                tooltip: 'Làm mới',
                onPressed: _scanning ? null : _runAudit,
                icon: _scanning
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: p.textSecondary,
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: p.textPrimary,
                      ),
              ),
            ),
          ],
        ),
      ),
      if (_aiReview != null) ...[
        const SizedBox(height: 10),
        _NarrativeBox(
          response: _aiReview!,
          palette: p,
          onRetry: _askAiAuditReview,
        ),
      ],
      const SizedBox(height: 10),
      if (_scanning)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (items.isEmpty)
        Container(
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(p.cardRadius),
            border: Border.all(color: p.border, width: 0.75),
          ),
          child: AiCopilotEmptyState(
            assetKey: 'ledger_clean',
            fallbackIcon: Icons.verified_user_outlined,
            message: 'Sổ giao dịch hiện chưa có lỗi cần xử lý.',
            buttonLabel: 'Khớp số dư ví',
            accentColor: p.income,
            useFilledButton: false,
            onPressed: () {
              setState(() => _reconcileMode = true);
              widget.reconcileModeNotifier?.value = true;
            },
          ),
        )
      else
        for (final type in _groupOrder)
          if (grouped.containsKey(type)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  _typeLabel(type),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.warningSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${grouped[type]!.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: p.warning,
                      fontFeatures: kAiTabularNums,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final f in grouped[type]!) _buildFindingRow(p, f),
          ],
    ];
  }

  List<Widget> _buildReconcileMode(AiCopilotPalette p) {
    final rec = _recResult;
    return [
      DropdownButtonFormField<String>(
        value: _selectedWalletPk,
        decoration: const InputDecoration(
          labelText: 'Chọn ví cần khớp',
          border: OutlineInputBorder(),
        ),
        items: _wallets
            .map((w) => DropdownMenuItem(value: w.walletPk, child: Text(w.name)))
            .toList(),
        onChanged: (v) => setState(() => _selectedWalletPk = v),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _actualBalanceCtrl,
        keyboardType:
            const TextInputType.numberWithOptions(decimal: true, signed: true),
        decoration: const InputDecoration(
          labelText: 'Số dư thực tế trên ngân hàng / tiền mặt',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 10),
      FilledButton(
        onPressed: _scanning ? null : _runReconcile,
        child: Text(_scanning ? 'Đang kiểm tra...' : 'Khớp số dư'),
      ),
      if (rec != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(p.smallCardRadius),
            border: Border.all(color: p.border, width: 0.75),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rec.isBalanced
                    ? 'Số dư khớp hoàn toàn'
                    : 'Chênh lệch: ${formatAiMoney(rec.delta)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: rec.isBalanced ? p.income : p.expense,
                  fontFeatures: kAiTabularNums,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sổ: ${formatAiMoney(rec.ledgerBalance)} · Thực tế: ${formatAiMoney(rec.actualBalance)}',
                style: TextStyle(
                  fontSize: 12,
                  color: p.textSecondary,
                  fontFeatures: kAiTabularNums,
                ),
              ),
              if (!rec.isBalanced) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _aiReviewing ? null : _askAiRecReview,
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 16),
                  label: Text(
                    _aiReviewing ? 'Đang xem...' : 'Xem nguyên nhân?',
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_recAi != null) ...[
          const SizedBox(height: 8),
          _NarrativeBox(
            response: _recAi!,
            palette: p,
            onRetry: _askAiRecReview,
          ),
        ],
        const SizedBox(height: 10),
        for (final h in rec.hypotheses)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.border, width: 0.75)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  h.title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  h.explanation,
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
                if (h.proposal != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => _applyFix(h.proposal!),
                    child: Text(h.proposal!.title),
                  ),
                ],
              ],
            ),
          ),
      ],
    ];
  }
}

class _NarrativeBox extends StatelessWidget {
  final AiNarrativeResponse response;
  final AiCopilotPalette palette;
  final VoidCallback? onRetry;

  const _NarrativeBox({
    required this.response,
    required this.palette,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final reason = response.fallbackReason;
    final needsSettings = reason == 'no_api_key' ||
        reason == 'ai_disabled' ||
        reason == 'all_slots_disabled' ||
        reason == 'auth_error';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(palette.smallCardRadius),
        border: Border.all(color: palette.border, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            response.headline,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            response.summary,
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
          ),
          for (final b in response.bullets)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '• $b',
                style: TextStyle(fontSize: 12, color: palette.textPrimary),
              ),
            ),
          if (response.actionTip.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              response.actionTip,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: response.usedAi ? palette.accent : palette.warning,
              ),
            ),
          ],
          if (!response.usedAi && reason != null) ...[
            const SizedBox(height: 8),
            if (reason == 'offline' && onRetry != null)
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Thử lại'),
              )
            else if (needsSettings)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AiAssistantHubPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.key_outlined, size: 15),
                label: const Text('Mở Cài đặt AI'),
              ),
          ],
        ],
      ),
    );
  }
}

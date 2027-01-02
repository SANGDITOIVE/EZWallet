import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/transactionsSearchPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_subscription_audit_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_context_export_service.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_fix_preview_sheet.dart';
import 'package:budget/widgets/openPopup.dart';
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
  SubscriptionAuditReport? _subReport;
  AiNarrativeResponse? _aiReview;

  List<TransactionWallet> _wallets = const [];
  String? _selectedWalletPk;
  final _actualBalanceCtrl = TextEditingController();
  ReconciliationResult? _recResult;
  AiNarrativeResponse? _recAi;
  ({String message, Future<void> Function() undo})? _lastUndoAction;
  final Map<String, GlobalKey> _findingRowKeys = <String, GlobalKey>{};
  final Set<String> _dissolvingIds = <String>{};
  final Set<String> _collapsingIds = <String>{};
  int _lastDataRev = -1;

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
    _lastDataRev = AiCopilotRuntime.instance.dataRevision.value;
    AiCopilotRuntime.instance.dataRevision.addListener(_onExternalDataChanged);
    _init();
  }

  void _onExternalDataChanged() {
    final rev = AiCopilotRuntime.instance.dataRevision.value;
    if (rev == _lastDataRev || !mounted || _scanning) return;
    _lastDataRev = rev;
    if (!_reconcileMode) {
      _runAudit();
    }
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
    AiCopilotRuntime.instance.dataRevision.removeListener(_onExternalDataChanged);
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
      final subReport = await AiSubscriptionAuditEngine.audit(
        database,
        aw,
        lookbackDays: 180,
      );
      if (mounted) {
        setState(() {
          _report = report;
          _subReport = subReport;
        });
      }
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

  Future<void> _runAppWideAiScan() async {
    if (_scanning || _aiReviewing) return;
    setState(() => _aiReviewing = true);
    try {
      final aw = await _allWallets();
      final report = await AiTransactionAuditorEngine.auditTransactions(
        database,
        aw,
        lookbackDays: _lookbackDays,
      );
      final subReport = await AiSubscriptionAuditEngine.audit(
        database,
        aw,
        lookbackDays: 180,
      );
      if (mounted) {
        setState(() {
          _report = report;
          _subReport = subReport;
        });
      }
      final agent =
          await AiCopilotStorageRepository(database).getAgent('tx_auditor');
      final res = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).scanAppWideIssues(
        allWallets: aw,
        localReport: report,
        agent: agent,
      );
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
      HapticService.instance.play(Haptic.success);
      setState(() => _lastUndoAction = (message: res.message, undo: res.undo!));
    } else if (!res.ok) {
      HapticService.instance.play(Haptic.warning);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(res.message),
        action: res.undo != null
            ? SnackBarAction(
                label: AiCopilotL10n.of(context).t('Hoàn tác', 'Undo'),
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

  String _typeLabel(AiCopilotL10n l, AiAuditAnomalyType t) => switch (t) {
        AiAuditAnomalyType.duplicate => l.t('Trùng lặp', 'Duplicates'),
        AiAuditAnomalyType.unlinkedTransfer => l.t('Chuyển ví', 'Transfers'),
        AiAuditAnomalyType.wrongSign => l.t('Sai thu/chi', 'Wrong sign'),
        AiAuditAnomalyType.categoryMismatch =>
          l.t('Lệch danh mục', 'Category mismatch'),
        AiAuditAnomalyType.amountOutlier => l.t('Số tiền lạ', 'Unusual amount'),
        AiAuditAnomalyType.abnormalRecurring => l.t('Định kỳ', 'Recurring'),
      };

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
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
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(l.t('Dữ liệu', 'Data')),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(l.t('Khớp số dư', 'Check balance')),
                  ),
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
                        child: Text(l.t('Hoàn tác', 'Undo')),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (!_reconcileMode)
                ..._buildAuditMode(p, l)
              else
                ..._buildReconcileMode(p, l),
            ],
          );
        },
      ),
    );
  }

  String _fmtDateTime(DateTime d) {
    final local = d.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm $hh:$min';
  }

  Future<void> _dismissFinding(AuditFinding f) async {
    if (_dissolvingIds.contains(f.findingId)) return;
    HapticService.instance.play(Haptic.warning);
    final l = AiCopilotL10n.of(context);
    final rowKey = _findingRowKeys[f.findingId];
    final skipAnim = MediaQuery.maybeOf(context)?.disableAnimations == true;
    if (rowKey != null && mounted && !skipAnim) {
      await triggerVapourDissolve(
        context,
        rowKey,
        duration: const Duration(milliseconds: 520),
      );
    }
    if (!mounted) return;
    setState(() => _dissolvingIds.add(f.findingId));
    if (!skipAnim) {
      await Future<void>.delayed(const Duration(milliseconds: 420));
      if (!mounted) return;
    }
    setState(() => _collapsingIds.add(f.findingId));
    if (!skipAnim) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!mounted) return;
    }
    final repo = AiCopilotStorageRepository(database);
    await repo.dismissIssue(kind: 'audit', rawKey: f.findingId, label: f.title);
    if (!mounted) return;
    final currentReport = _report;
    setState(() {
      _dissolvingIds.remove(f.findingId);
      _collapsingIds.remove(f.findingId);
      if (currentReport != null) {
        _report = AuditReport(
          lookbackDays: currentReport.lookbackDays,
          scannedCount: currentReport.scannedCount,
          findings: currentReport.findings
              .where((item) => item.findingId != f.findingId)
              .toList(growable: false),
          validTxIds: currentReport.validTxIds,
        );
      }
    });
    final msg = l.t(
      'Đã bỏ qua "${f.title}".',
      'Dismissed "${f.title}".',
    );
    Future<void> undoFn() async {
      await repo.restoreDismissedIssue(kind: 'audit', rawKey: f.findingId);
      if (mounted) await _runAudit();
    }

    setState(() => _lastUndoAction = (message: msg, undo: undoFn));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(msg),
        action: SnackBarAction(
          label: l.t('Hoàn tác', 'Undo'),
          onPressed: () async {
            setState(() => _lastUndoAction = null);
            await undoFn();
          },
        ),
      ),
    );
  }

  Future<void> _openFindingDetail(AuditFinding f) async {
    final wallets = await database.getAllWallets();
    final walletNameMap = {for (final w in wallets) w.walletPk: w.name};
    final cats = await database.getAllCategories(includeSubCategories: true);
    final catNameMap = {for (final c in cats) c.categoryPk: c.name};

    final txs = <Transaction>[];
    for (final pk in <String?>[f.primaryTxPk, f.secondaryTxPk]) {
      if (pk == null || pk.isEmpty) continue;
      try {
        txs.add(await database.getTransactionFromPk(pk));
      } catch (_) {}
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => AiCopilotThemeScope(
        child: Builder(
          builder: (ctx) {
            final sp = AiCopilotPalette.of(ctx);
            final sl = AiCopilotL10n.of(ctx);
            final dayStart = DateTime(
              f.occurredAt.year,
              f.occurredAt.month,
              f.occurredAt.day,
            );
            final dayEnd = DateTime(
              f.occurredAt.year,
              f.occurredAt.month,
              f.occurredAt.day,
              23,
              59,
              59,
            );
            final searchQuery = txs.isNotEmpty && txs.first.name.trim().isNotEmpty
                ? txs.first.name.trim()
                : null;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: sp.warningSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _typeLabel(sl, f.type),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: sp.warning,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatAiMoney(f.amount),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: f.amount < 0 ? sp.expense : sp.income,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    f.title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: sp.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    f.reason,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: sp.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (txs.isEmpty)
                    Text(
                      sl.t(
                        'Không tìm thấy giao dịch gốc trong sổ.',
                        'Original transaction not found in ledger.',
                      ),
                      style: TextStyle(fontSize: 12.5, color: sp.textSecondary),
                    )
                  else
                    for (final tx in txs)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: sp.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sp.border, width: 0.75),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tx.name.trim().isNotEmpty
                                        ? tx.name
                                        : sl.t('Giao dịch', 'Transaction'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: sp.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatAiMoney(tx.amount),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        tx.amount < 0 ? sp.expense : sp.income,
                                    fontFeatures: kAiTabularNums,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_fmtDateTime(tx.dateCreated)} · ${walletNameMap[tx.walletFk] ?? tx.walletFk} · ${catNameMap[tx.categoryFk] ?? sl.t('Khác', 'Other')}',
                              style: TextStyle(
                                fontSize: 12,
                                color: sp.textSecondary,
                              ),
                            ),
                            if (tx.note.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                tx.note.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sp.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  Navigator.of(ctx).pop();
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AddTransactionPage(
                                        transaction: tx,
                                        routesToPopAfterDelete:
                                            RoutesToPopAfterDelete.One,
                                      ),
                                    ),
                                  );
                                  if (mounted) await _runAudit();
                                },
                                icon: const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  sl.t('Mở giao dịch', 'Open transaction'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TransactionsSearchPage(
                            initialFilters: SearchFilters(
                              dateTimeRange: DateTimeRange(
                                start: dayStart,
                                end: dayEnd,
                              ),
                              searchQuery: searchQuery,
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.list_alt_rounded, size: 16),
                    label: Text(sl.t('Xem trong sổ', 'View in ledger')),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _dismissFinding(f);
                          },
                          icon: const Icon(Icons.close_rounded, size: 16),
                          label: Text(sl.t('Bỏ qua', 'Dismiss')),
                        ),
                      ),
                      if (f.proposal != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _applyFix(f.proposal!);
                            },
                            child: Text(
                              f.proposal!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFindingRow(
    AiCopilotPalette p,
    AiCopilotL10n l,
    AuditFinding f,
  ) {
    final hasPair = f.secondaryTxPk != null && f.secondaryTxPk!.isNotEmpty;
    final isDissolving = _dissolvingIds.contains(f.findingId);
    final isCollapsing = _collapsingIds.contains(f.findingId);
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: isCollapsing
          ? const SizedBox.shrink()
          : IgnorePointer(
              ignoring: isDissolving,
              child: Opacity(
                opacity: isDissolving ? 0.0 : 1.0,
                child: RepaintBoundary(
                  key: _findingRowKeys.putIfAbsent(f.findingId, GlobalKey.new),
                  child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.border, width: 0.75),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: Key('audit_finding_${f.findingId}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openFindingDetail(f),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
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
                      const SizedBox(width: 6),
                      Text(
                        formatAiMoney(f.amount),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: f.amount < 0 ? p.expense : p.income,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                      IconButton(
                        key: Key('audit_dismiss_${f.findingId}'),
                        visualDensity: VisualDensity.compact,
                        tooltip: l.t('Bỏ qua', 'Dismiss'),
                        onPressed: () => _dismissFinding(f),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${_fmtDateTime(f.occurredAt)} · ${f.walletName}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: p.textSecondary,
                            fontFeatures: kAiTabularNums,
                          ),
                        ),
                        if (hasPair)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: p.border, width: 0.75),
                            ),
                            child: Text(
                              l.t('2 giao dịch', '2 entries'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      f.reason,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (f.proposal != null) ...[
                          Flexible(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => _applyFix(f.proposal!),
                              child: Text(
                                f.proposal!.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ] else
                          const SizedBox.shrink(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l.t('Xem chi tiết', 'Inspect'),
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: p.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
                ),
              ),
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
              final sl = AiCopilotL10n.of(ctx);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      sl.t('Khoảng thời gian', 'Time range'),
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
                            label: sl.t('$d ngày', '$d days'),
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
                      sl.t('Loại mục', 'Issue type'),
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
                          label: sl.t(
                            'Tất cả (${report?.findings.length ?? 0})',
                            'All (${report?.findings.length ?? 0})',
                          ),
                          selected: _filterType == null,
                          onTap: () {
                            setSheetState(() {});
                            setState(() => _filterType = null);
                          },
                        ),
                        for (final t in _groupOrder)
                          AiCopilotPillChip(
                            label:
                                '${_typeLabel(sl, t)} (${report?.countByType(t) ?? 0})',
                            selected: _filterType == t,
                            onTap: () {
                              HapticService.instance.play(Haptic.select);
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
                            ? sl.t('Đang xem...', 'Reviewing...')
                            : sl.t(
                                'Gợi ý rà soát của trợ lý EZ',
                                'EZ Assistant review tips',
                              ),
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

  List<Widget> _buildAuditMode(AiCopilotPalette p, AiCopilotL10n l) {
    final report = _report;
    final items = (report?.findings ?? const <AuditFinding>[])
        .where((f) => _filterType == null || f.type == _filterType)
        .toList();

    final grouped = <AiAuditAnomalyType, List<AuditFinding>>{};
    for (final f in items) {
      grouped.putIfAbsent(f.type, () => <AuditFinding>[]).add(f);
    }

    final filterLabel =
        _filterType == null ? l.t('Tất cả', 'All') : _typeLabel(l, _filterType!);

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
                          '${l.t('$_lookbackDays ngày', '$_lookbackDays days')} · $filterLabel (${items.length})',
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
                tooltip: l.t('Làm mới', 'Refresh'),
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
      const SizedBox(height: 8),
      FilledButton.tonalIcon(
        key: const Key('data_scan_find_issues_button'),
        style: FilledButton.styleFrom(
          backgroundColor: p.pillSelectedBg,
          foregroundColor: p.pillSelectedFg,
          disabledBackgroundColor: p.pillSelectedBg.withOpacity(0.5),
          disabledForegroundColor: p.pillSelectedFg.withOpacity(0.7),
          minimumSize: const Size.fromHeight(42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: p.border, width: 0.75),
          ),
        ),
        onPressed: (_scanning || _aiReviewing)
            ? null
            : () {
                HapticService.instance.play(Haptic.tap);
                _runAppWideAiScan();
              },
        icon: _aiReviewing
            ? SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: p.pillSelectedFg,
                ),
              )
            : const Icon(Icons.manage_search_rounded, size: 18),
        label: Text(
          _aiReviewing
              ? l.t('Đang quét bằng AI...', 'Scanning with AI...')
              : l.t('Quét & Tìm các vấn đề', 'Scan & Find issues'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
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
      if (_subReport != null) ...[
        const SizedBox(height: 10),
        _buildSubscriptionAuditCard(p, l, _subReport!),
      ],
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const Key('export_ai_context_button'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(40),
          side: BorderSide(color: p.border, width: 0.75),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: () {
          HapticService.instance.play(Haptic.tap);
          AiContextExportService.showExportSheet(
            context,
            db: database,
          );
        },
        icon: Icon(Icons.file_upload_outlined, size: 17, color: p.textPrimary),
        label: Text(
          l.t('Xuất dữ liệu cho AI', 'Export AI context'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.textPrimary,
          ),
        ),
      ),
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
            message: l.t(
              'Sổ giao dịch hiện chưa có lỗi cần xử lý.',
              'No data issues found in your ledger.',
            ),
            buttonLabel: l.t('Khớp số dư ví', 'Check wallet balance'),
            accentColor: p.income,
            useFilledButton: false,
            onPressed: () {
              HapticService.instance.play(Haptic.select);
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
                  _typeLabel(l, type),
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
            for (final f in grouped[type]!) _buildFindingRow(p, l, f),
          ],
    ];
  }

  Widget _buildSubscriptionAuditCard(
    AiCopilotPalette p,
    AiCopilotL10n l,
    SubscriptionAuditReport sub,
  ) {
    final issueCount = sub.findings.length;
    return InkWell(
      key: const Key('subscription_audit_card'),
      borderRadius: BorderRadius.circular(p.cardRadius),
      onTap: () => _openSubscriptionAuditSheet(sub),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(p.cardRadius),
          border: Border.all(color: p.border, width: 0.75),
        ),
        child: Row(
          children: [
            Icon(
              Icons.autorenew_rounded,
              size: 18,
              color: issueCount > 0 ? p.warning : p.income,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.t('Rà soát gói định kỳ', 'Subscription Audit'),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l.t(
                      '${formatAiMoney(sub.monthlyBurn)}/tháng · ${formatAiMoney(sub.annualizedBurn)}/năm',
                      '${formatAiMoney(sub.monthlyBurn)}/mo · ${formatAiMoney(sub.annualizedBurn)}/yr',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                      fontFeatures: kAiTabularNums,
                    ),
                  ),
                ],
              ),
            ),
            if (issueCount > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: p.warningSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$issueCount',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.warning,
                    fontFeatures: kAiTabularNums,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            Icon(Icons.chevron_right_rounded, size: 18, color: p.textSecondary),
          ],
        ),
      ),
    );
  }

  Future<void> _openSubscriptionAuditSheet(SubscriptionAuditReport sub) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => AiCopilotThemeScope(
        child: Builder(
          builder: (ctx) {
            final sp = AiCopilotPalette.of(ctx);
            final sl = AiCopilotL10n.of(ctx);
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              maxChildSize: 0.92,
              minChildSize: 0.4,
              builder: (_, scrollCtrl) => ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  Text(
                    sl.t('Rà soát gói định kỳ', 'Subscription Audit'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: sp.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sl.t(
                      'Ước tính ${formatAiMoney(sub.monthlyBurn)}/tháng (${formatAiMoney(sub.annualizedBurn)}/năm) trong ${sub.lookbackDays} ngày qua.',
                      'Est. ${formatAiMoney(sub.monthlyBurn)}/mo (${formatAiMoney(sub.annualizedBurn)}/yr) across the last ${sub.lookbackDays} days.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: sp.textSecondary,
                      fontFeatures: kAiTabularNums,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (sub.findings.isEmpty && sub.tracked.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          sl.t(
                            'Chưa phát hiện gói đăng ký định kỳ nào.',
                            'No recurring subscriptions detected.',
                          ),
                          style: TextStyle(fontSize: 13, color: sp.textSecondary),
                        ),
                      ),
                    ),
                  if (sub.findings.isNotEmpty) ...[
                    Text(
                      sl.t('Cần chú ý (${sub.findings.length})', 'Flagged (${sub.findings.length})'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sp.warning,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final f in sub.findings) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: sp.border, width: 0.75),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    f.serviceName,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: sp.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${formatAiMoney(f.monthlyEquivalent)}/${sl.t('th', 'mo')}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: sp.expense,
                                    fontFeatures: kAiTabularNums,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              f.reason(sl),
                              style: TextStyle(fontSize: 12, color: sp.textSecondary),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _showCancelGuideSheet(
                                    f.serviceName,
                                    f.cancelGuideKey,
                                  ),
                                  icon: const Icon(Icons.menu_book_outlined, size: 15),
                                  label: Text(sl.t('Cách hủy', 'How to cancel')),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ok = await AiSubscriptionAuditEngine
                                        .scheduleCancelReminder(
                                      serviceName: f.serviceName,
                                      isVi: sl.isVi,
                                    );
                                    if (!ctx.mounted) return;
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          ok
                                              ? sl.t(
                                                  'Đã đặt nhắc hủy sau 3 ngày.',
                                                  'Reminder set for 3 days from now.',
                                                )
                                              : sl.t(
                                                  'Chưa hỗ trợ đặt nhắc trên thiết bị này.',
                                                  'Reminders are unavailable on this device.',
                                                ),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.notifications_none_rounded, size: 15),
                                  label: Text(sl.t('Nhắc sau 3 ngày', 'Remind in 3d')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  if (sub.tracked.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      sl.t('Đang theo dõi (${sub.tracked.length})', 'Tracked (${sub.tracked.length})'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sp.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final t in sub.tracked)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: sp.border, width: 0.75),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.name,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: sp.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${formatAiMoney(t.annualizedCost)}/${sl.t('năm', 'yr')}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: sp.textSecondary,
                                      fontFeatures: kAiTabularNums,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  _showCancelGuideSheet(t.name, t.cancelGuideKey),
                              child: Text(sl.t('Cách hủy', 'Cancel')),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showCancelGuideSheet(String name, String guideKey) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => AiCopilotThemeScope(
        child: Builder(
          builder: (ctx) {
            final sp = AiCopilotPalette.of(ctx);
            final sl = AiCopilotL10n.of(ctx);
            final guide = AiSubscriptionAuditEngine.getCancelGuide(
              guideKey,
              isVi: sl.isVi,
            );
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guide.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: sp.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    style: TextStyle(fontSize: 12.5, color: sp.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < guide.steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '${i + 1}. ${guide.steps[i]}',
                        style: TextStyle(
                          fontSize: 13,
                          color: sp.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildReconcileMode(AiCopilotPalette p, AiCopilotL10n l) {
    final rec = _recResult;
    return [
      DropdownButtonFormField<String>(
        value: _selectedWalletPk,
        decoration: InputDecoration(
          labelText: l.t('Chọn ví cần khớp', 'Select wallet'),
          border: const OutlineInputBorder(),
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
        decoration: InputDecoration(
          labelText: l.t(
            'Số dư thực tế trên ngân hàng / tiền mặt',
            'Actual bank or cash balance',
          ),
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 10),
      FilledButton(
        onPressed: _scanning ? null : _runReconcile,
        child: Text(
          _scanning
              ? l.t('Đang kiểm tra...', 'Checking...')
              : l.t('Khớp số dư', 'Check balance'),
        ),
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
                    ? l.t('Số dư khớp hoàn toàn', 'Balance matches exactly')
                    : l.t(
                        'Chênh lệch: ${formatAiMoney(rec.delta)}',
                        'Difference: ${formatAiMoney(rec.delta)}',
                      ),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: rec.isBalanced ? p.income : p.expense,
                  fontFeatures: kAiTabularNums,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l.t(
                  'Sổ: ${formatAiMoney(rec.ledgerBalance)} · Thực tế: ${formatAiMoney(rec.actualBalance)}',
                  'Ledger: ${formatAiMoney(rec.ledgerBalance)} · Actual: ${formatAiMoney(rec.actualBalance)}',
                ),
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
                    _aiReviewing
                        ? l.t('Đang xem...', 'Reviewing...')
                        : l.t('Xem nguyên nhân?', 'Why does it differ?'),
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
                label: Text(AiCopilotL10n.of(context).t('Thử lại', 'Retry')),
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
                label: Text(
                  AiCopilotL10n.of(context)
                      .t('Mở Cài đặt AI', 'Open AI Settings'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

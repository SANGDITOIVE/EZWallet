import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';

class AiAuditView extends StatefulWidget {
  final bool startInReconciliation;

  const AiAuditView({super.key, this.startInReconciliation = false});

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

  @override
  void initState() {
    super.initState();
    _reconcileMode = widget.startInReconciliation;
    _init();
  }

  @override
  void dispose() {
    _actualBalanceCtrl.dispose();
    super.dispose();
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
      final agent = await AiCopilotStorageRepository(database)
          .getAgent('tx_auditor');
      final res = await AiCopilotOrchestrator(db: database)
          .reviewAuditFindings(report: r, agent: agent);
      if (mounted) setState(() => _aiReview = res);
    } finally {
      if (mounted) setState(() => _aiReviewing = false);
    }
  }

  Future<void> _applyFix(AiFixProposal proposal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(proposal.title),
        content: Text(proposal.description),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final res = await AiFixProposalExecutor(database).execute(proposal);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        action: res.undo != null
            ? SnackBarAction(
                label: 'Hoàn tác',
                onPressed: () async {
                  await res.undo!();
                  if (mounted) await _runAudit();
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
      final agent = await AiCopilotStorageRepository(database)
          .getAgent('tx_auditor');
      final res = await AiCopilotOrchestrator(db: database)
          .reviewReconciliation(result: r, agent: agent);
      if (mounted) setState(() => _recAi = res);
    } finally {
      if (mounted) setState(() => _aiReviewing = false);
    }
  }

  String _typeLabel(AiAuditAnomalyType t) => switch (t) {
        AiAuditAnomalyType.duplicate => 'Trùng lặp',
        AiAuditAnomalyType.unlinkedTransfer => 'Chuyển khoản',
        AiAuditAnomalyType.wrongSign => 'Sai dấu',
        AiAuditAnomalyType.categoryMismatch => 'Lệch danh mục',
        AiAuditAnomalyType.amountOutlier => 'Bất thường',
        AiAuditAnomalyType.abnormalRecurring => 'Định kỳ',
      };

  @override
  Widget build(BuildContext context) {
    final p = AiCopilotPalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Kiểm tra 6 nhóm')),
            ButtonSegment(value: true, label: Text('Đối soát số dư')),
          ],
          selected: {_reconcileMode},
          onSelectionChanged: (s) => setState(() => _reconcileMode = s.first),
        ),
        const SizedBox(height: 12),
        if (!_reconcileMode) ..._buildAuditMode(p) else ..._buildReconcileMode(p),
      ],
    );
  }

  List<Widget> _buildAuditMode(AiCopilotPalette p) {
    final report = _report;
    final items = (report?.findings ?? const <AuditFinding>[])
        .where((f) => _filterType == null || f.type == _filterType)
        .toList();
    return [
      Row(
        children: [
          for (final d in const [30, 90, 180]) ...[
            ChoiceChip(
              label: Text('$d ngày'),
              selected: _lookbackDays == d,
              onSelected: (_) {
                setState(() => _lookbackDays = d);
                _runAudit();
              },
            ),
            const SizedBox(width: 6),
          ],
          const Spacer(),
          IconButton(
            onPressed: _scanning ? null : _runAudit,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ChoiceChip(
              label: Text('Tất cả (${report?.findings.length ?? 0})'),
              selected: _filterType == null,
              onSelected: (_) => setState(() => _filterType = null),
            ),
            const SizedBox(width: 6),
            for (final t in AiAuditAnomalyType.values) ...[
              ChoiceChip(
                label: Text('${_typeLabel(t)} (${report?.countByType(t) ?? 0})'),
                selected: _filterType == t,
                onSelected: (_) => setState(() => _filterType = t),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (report != null && report.findings.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _aiReviewing ? null : _askAiAuditReview,
            icon: const Icon(Icons.auto_awesome_outlined, size: 16),
            label: Text(
              _aiReviewing ? 'Đang phân tích...' : 'Nhờ AI rà soát ưu tiên',
            ),
          ),
        ),
      if (_aiReview != null) ...[
        const SizedBox(height: 8),
        _NarrativeBox(response: _aiReview!, palette: p),
      ],
      const SizedBox(height: 10),
      if (_scanning)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (items.isEmpty)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border, width: 0.75),
          ),
          child: Text(
            'Chưa phát hiện giao dịch bất thường trong nhóm này.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textSecondary, fontSize: 13),
          ),
        )
      else
        for (final f in items) ...[
          Container(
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
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      formatAiMoney(f.amount),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: f.amount < 0 ? p.expense : p.income,
                        fontFeatures: kAiTabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${_typeLabel(f.type)} · ${f.walletName} · ${f.reason}',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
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
          ),
        ],
    ];
  }

  List<Widget> _buildReconcileMode(AiCopilotPalette p) {
    final rec = _recResult;
    return [
      DropdownButtonFormField<String>(
        value: _selectedWalletPk,
        decoration: const InputDecoration(
          labelText: 'Chọn ví cần đối soát',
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
        child: Text(_scanning ? 'Đang đối soát...' : 'Đối soát ngay (0-token)'),
      ),
      if (rec != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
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
                  icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: Text(
                    _aiReviewing ? 'Đang hỏi AI...' : 'Nhờ AI giải thích lệch',
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_recAi != null) ...[
          const SizedBox(height: 8),
          _NarrativeBox(response: _recAi!, palette: p),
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

  const _NarrativeBox({required this.response, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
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
                color: palette.accent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

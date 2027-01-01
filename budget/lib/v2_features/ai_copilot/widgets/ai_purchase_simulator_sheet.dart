import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_purchase_simulator_engine.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';

class AiPurchaseSimulatorSheet extends StatefulWidget {
  const AiPurchaseSimulatorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const AiPurchaseSimulatorSheet(),
    );
  }

  @override
  State<AiPurchaseSimulatorSheet> createState() =>
      _AiPurchaseSimulatorSheetState();
}

class _AiPurchaseSimulatorSheetState extends State<AiPurchaseSimulatorSheet> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _feeCtrl = TextEditingController(text: '0');
  bool _isInstallment = false;
  int _months = 6;
  bool _busy = false;
  bool _aiBusy = false;
  PurchaseSimulationResult? _result;
  AiNarrativeResponse? _aiVerdict;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  double _parseAmount(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  Future<void> _simulate() async {
    final price = _parseAmount(_priceCtrl.text);
    if (price <= 0) return;
    setState(() {
      _busy = true;
      _aiVerdict = null;
    });
    try {
      final wallets = await database.getAllWallets();
      final aw = AllWallets(
        list: wallets,
        indexedByPk: {for (final w in wallets) w.walletPk: w},
      );
      final profile = await AiCopilotStorageRepository(database).getProfile();
      final sim = await AiPurchaseSimulatorEngine.simulatePurchase(
        database,
        aw,
        itemName: _nameCtrl.text,
        price: price,
        isInstallment: _isInstallment,
        installmentMonths: _months,
        installmentFeePercent: _parseAmount(_feeCtrl.text),
        profile: profile,
      );
      if (mounted) setState(() => _result = sim);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askAiVerdict() async {
    final sim = _result;
    if (sim == null) return;
    setState(() => _aiBusy = true);
    try {
      final repo = AiCopilotStorageRepository(database);
      final profile = await repo.getProfile();
      final agent = await repo.getAgent('purchase_advisor');
      final res = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).evaluatePurchase(
        sim: sim,
        profile: profile,
        agent: agent,
      );
      if (mounted) setState(() => _aiVerdict = res);
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final res = _result;
          final verdictColor = switch (res?.verdict) {
            PurchaseVerdict.safe => p.income,
            PurchaseVerdict.caution => p.warning,
            PurchaseVerdict.risky => p.expense,
            null => p.textSecondary,
          };
          final verdictLabel = switch (res?.verdict) {
            PurchaseVerdict.safe => 'An toàn',
            PurchaseVerdict.caution => 'Cần cân nhắc',
            PurchaseVerdict.risky => 'Rủi ro cao',
            null => '',
          };

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Có nên mua?',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên món đồ',
                      hintText: 'Ví dụ: Laptop, tai nghe...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Giá tiền',
                      hintText: 'Ví dụ: 15000000',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Mua trả góp',
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                    ),
                    value: _isInstallment,
                    onChanged: (v) => setState(() => _isInstallment = v),
                  ),
                  if (_isInstallment) ...[
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            value: _months,
                            decoration: const InputDecoration(
                              labelText: 'Kỳ hạn',
                              border: OutlineInputBorder(),
                            ),
                            items: const [3, 6, 9, 12, 18, 24]
                                .map((m) => DropdownMenuItem(
                                      value: m,
                                      child: Text('$m tháng'),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _months = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _feeCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Phí chuyển đổi (%)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton(
                    onPressed: _busy ? null : _simulate,
                    child: Text(_busy ? 'Đang tính...' : 'Tính thử'),
                  ),
                  if (res != null) ...[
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
                          Row(
                            children: [
                              Text(
                                verdictLabel,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: verdictColor,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                formatAiMoney(res.totalCost),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                  fontFeatures: kAiTabularNums,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _SimRow(
                            label: 'Tiền mặt sau hóa đơn 30 ngày',
                            value: formatAiMoney(res.cashAfterPurchaseAndBills),
                            color: res.cashAfterPurchaseAndBills < 0
                                ? p.expense
                                : p.textPrimary,
                            palette: p,
                          ),
                          if (res.isInstallment)
                            _SimRow(
                              label: 'Góp mỗi tháng (${res.installmentMonths} kỳ)',
                              value: formatAiMoney(res.monthlyPayment),
                              color: p.textPrimary,
                              palette: p,
                            ),
                          if (res.monthlyBudgetLimit > 0)
                            _SimRow(
                              label: 'Ngân sách tháng sau khi mua',
                              value:
                                  '${res.budgetUsedPctBefore.toStringAsFixed(0)}% → ${res.budgetUsedPctAfter.toStringAsFixed(0)}%',
                              color: res.budgetUsedPctAfter > 100
                                  ? p.expense
                                  : p.textPrimary,
                              palette: p,
                            ),
                          if (res.estimatedGoalDelayDays > 0)
                            _SimRow(
                              label: 'Trễ mục tiêu ước tính',
                              value: '+${res.estimatedGoalDelayDays} ngày',
                              color: p.warning,
                              palette: p,
                            ),
                          const SizedBox(height: 8),
                          for (final reason in res.reasons)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '• $reason',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _aiBusy ? null : _askAiVerdict,
                            icon:
                                const Icon(Icons.auto_awesome_outlined, size: 16),
                            label: Text(
                              _aiBusy ? 'Đang hỏi...' : 'Hỏi thêm trợ lý',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_aiVerdict != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(p.smallCardRadius),
                        border: Border.all(color: p.border, width: 0.75),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _aiVerdict!.headline,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _aiVerdict!.summary,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                          if (_aiVerdict!.actionTip.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              _aiVerdict!.actionTip,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _aiVerdict!.usedAi ? p.accent : p.warning,
                              ),
                            ),
                          ],
                          if (!_aiVerdict!.usedAi &&
                              _aiVerdict!.fallbackReason != null) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () {
                                if (_aiVerdict!.fallbackReason == 'offline') {
                                  _askAiVerdict();
                                } else {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const AiAssistantHubPage(),
                                    ),
                                  );
                                }
                              },
                              icon: Icon(
                                _aiVerdict!.fallbackReason == 'offline'
                                    ? Icons.refresh_rounded
                                    : Icons.key_outlined,
                                size: 15,
                              ),
                              label: Text(
                                _aiVerdict!.fallbackReason == 'offline'
                                    ? 'Thử lại'
                                    : 'Mở Cài đặt AI',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SimRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final AiCopilotPalette palette;

  const _SimRow({
    required this.label,
    required this.value,
    required this.color,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color,
              fontFeatures: kAiTabularNums,
            ),
          ),
        ],
      ),
    );
  }
}

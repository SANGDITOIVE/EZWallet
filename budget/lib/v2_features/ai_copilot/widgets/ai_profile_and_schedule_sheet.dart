import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';

class AiProfileAndScheduleSheet extends StatefulWidget {
  const AiProfileAndScheduleSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const AiProfileAndScheduleSheet(),
    );
  }

  @override
  State<AiProfileAndScheduleSheet> createState() =>
      _AiProfileAndScheduleSheetState();
}

class _AiProfileAndScheduleSheetState extends State<AiProfileAndScheduleSheet> {
  final _incomeCtrl = TextEditingController();
  final _savingsCtrl = TextEditingController();
  final _capCtrl = TextEditingController();
  final _rulesCtrl = TextEditingController();

  late DailyBriefScheduleConfig _schedule;
  bool _hideNotes = true;
  bool _tokenSaver = true;
  bool _deltaSync = true;
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _schedule = DailyBriefService.loadSchedule();
    _hideNotes = AiCopilotSyncPolicy.hideSensitiveNotes;
    _tokenSaver = AiCopilotSyncPolicy.tokenSaverEnabled;
    _deltaSync = AiCopilotSyncPolicy.isDeltaSyncEnabled;
    _loadProfile();
  }

  @override
  void dispose() {
    _incomeCtrl.dispose();
    _savingsCtrl.dispose();
    _capCtrl.dispose();
    _rulesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await AiCopilotStorageRepository(database).getProfile();
    if (!mounted) return;
    _incomeCtrl.text = profile.monthlyIncomeTarget > 0
        ? profile.monthlyIncomeTarget.round().toString()
        : '';
    _savingsCtrl.text = profile.savingsRateTargetPct.round().toString();
    _capCtrl.text = profile.monthlySpendingCap > 0
        ? profile.monthlySpendingCap.round().toString()
        : '';
    _rulesCtrl.text = profile.personalRules;
    setState(() => _loaded = true);
  }

  double _num(String s) =>
      double.tryParse(s.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

  Future<void> _pickTime({required bool isMorning}) async {
    final initial = isMorning
        ? TimeOfDay(
            hour: _schedule.morningHour,
            minute: _schedule.morningMinute,
          )
        : TimeOfDay(
            hour: _schedule.eveningHour,
            minute: _schedule.eveningMinute,
          );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() {
      _schedule = isMorning
          ? _schedule.copyWith(
              morningHour: picked.hour,
              morningMinute: picked.minute,
            )
          : _schedule.copyWith(
              eveningHour: picked.hour,
              eveningMinute: picked.minute,
            );
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = AiCopilotStorageRepository(database);
      await repo.saveProfile(
        AiFinancialProfile(
          monthlyIncomeTarget: _num(_incomeCtrl.text),
          savingsRateTargetPct: _num(_savingsCtrl.text).clamp(0, 100),
          monthlySpendingCap: _num(_capCtrl.text),
          personalRules: _rulesCtrl.text.trim(),
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      await DailyBriefService.saveSchedule(_schedule, syncNative: true);
      await AiCopilotSyncPolicy.setHideSensitiveNotes(_hideNotes);
      await AiCopilotSyncPolicy.setTokenSaverEnabled(_tokenSaver);
      if (_deltaSync) {
        await AiCopilotSyncPolicy.setDeltaSyncEnabled(true);
      } else {
        await repo.disableSyncWithChoice(deleteRemoteDeltaSyncData: false);
      }
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _hhmm(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
          if (!_loaded) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.t('Cài đặt trợ lý', 'Assistant settings'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _incomeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l.t('Thu nhập mỗi tháng', 'Monthly income'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _savingsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l.t('Tiết kiệm (%)', 'Savings (%)'),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _capCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l.t(
                              'Chi tối đa mỗi tháng',
                              'Monthly spending limit',
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _rulesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: l.t('Nguyên tắc chi tiêu', 'Spending rules'),
                      hintText: l.t(
                        'Ví dụ: Hạn chế trà sữa, ưu tiên tiết kiệm...',
                        'e.g. Limit dining out, prioritize savings...',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, thickness: 0.75, color: p.border),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l.t(
                        'Tự cập nhật sáng và tối',
                        'Auto-refresh morning and evening',
                      ),
                    ),
                    value: _schedule.enabled,
                    onChanged: (v) => setState(
                      () => _schedule = _schedule.copyWith(enabled: v),
                    ),
                  ),
                  if (_schedule.enabled) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickTime(isMorning: true),
                            child: Text(
                              '${l.t('Sáng', 'Morning')}: ${_hhmm(_schedule.morningHour, _schedule.morningMinute)}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickTime(isMorning: false),
                            child: Text(
                              '${l.t('Tối', 'Evening')}: ${_hhmm(_schedule.eveningHour, _schedule.eveningMinute)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l.t(
                          'Báo nhẹ khi có bản tin mới',
                          'Notify when a new brief is ready',
                        ),
                      ),
                      value: _schedule.notificationsEnabled,
                      onChanged: (v) => setState(
                        () => _schedule =
                            _schedule.copyWith(notificationsEnabled: v),
                      ),
                    ),
                  ],
                  Divider(height: 1, thickness: 0.75, color: p.border),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l.t(
                        'Ẩn ghi chú khi gửi AI',
                        'Hide notes when sending to AI',
                      ),
                    ),
                    subtitle: Text(
                      l.t(
                        'Không gửi ghi chú giao dịch ra ngoài máy.',
                        'Never sends transaction notes off your device.',
                      ),
                    ),
                    value: _hideNotes,
                    onChanged: (v) => setState(() => _hideNotes = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.t('Trả lời gọn', 'Compact replies')),
                    subtitle: Text(
                      l.t(
                        'Trả lời ngắn gọn, tập trung vào ý chính.',
                        'Short answers focused on key points.',
                      ),
                    ),
                    value: _tokenSaver,
                    onChanged: (v) => setState(() => _tokenSaver = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.t('Đồng bộ với Drive', 'Sync with Drive')),
                    subtitle: Text(
                      l.t(
                        'Đồng bộ cài đặt, trợ lý, báo cáo và lịch sử.',
                        'Sync settings, assistants, reports, and history.',
                      ),
                    ),
                    value: _deltaSync,
                    onChanged: (v) => setState(() => _deltaSync = v),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? l.t('Đang lưu...', 'Saving...')
                          : l.t('Lưu cài đặt', 'Save settings'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

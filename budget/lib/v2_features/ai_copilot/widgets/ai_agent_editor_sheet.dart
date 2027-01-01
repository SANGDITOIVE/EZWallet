import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';

class AiAgentEditorSheet extends StatefulWidget {
  final AiAgentConfig? existing;

  const AiAgentEditorSheet({super.key, this.existing});

  static Future<AiAgentConfig?> show(
    BuildContext context, {
    AiAgentConfig? existing,
  }) {
    return showModalBottomSheet<AiAgentConfig?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => AiAgentEditorSheet(existing: existing),
    );
  }

  @override
  State<AiAgentEditorSheet> createState() => _AiAgentEditorSheetState();
}

class _AiAgentEditorSheetState extends State<AiAgentEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _instCtrl;
  late String _iconKey;
  late String _tone;
  late bool _tokenSaver;
  late Set<String> _modules;
  bool _saving = false;

  static const List<String> _iconKeys = [
    'sparkles',
    'calendar',
    'shield',
    'chart',
    'bag',
    'trending',
    'wallet',
    'coffee',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _instCtrl = TextEditingController(text: e?.instructions ?? '');
    _iconKey = e?.iconKey ?? 'sparkles';
    _tone = e?.tone ?? 'concise';
    _tokenSaver = e?.tokenSaver ?? true;
    _modules = (e?.allowedModules ?? const ['summary', 'transactions', 'budgets'])
        .toSet();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _instCtrl.dispose();
    super.dispose();
  }

  String _moduleLabel(String m) => switch (m) {
        'summary' => 'Tổng quan',
        'transactions' => 'Giao dịch',
        'budgets' => 'Ngân sách',
        'wallets' => 'Ví',
        'upcoming' => 'Lịch hẹn',
        'goals' => 'Mục tiêu',
        'loans' => 'Vay/Nợ',
        'stocks' => 'Cổ phiếu',
        _ => m,
      };

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final repo = AiCopilotStorageRepository(database);
      final saved = await repo.saveAgent(
        AiAgentConfig(
          agentId: widget.existing?.agentId ?? '',
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          iconKey: _iconKey,
          colorHex: widget.existing?.colorHex ?? '#0075DE',
          instructions: _instCtrl.text.trim(),
          allowedModules: _modules.isEmpty
              ? const ['summary', 'transactions']
              : _modules.toList(),
          tone: _tone,
          tokenSaver: _tokenSaver,
          isBuiltIn: widget.existing?.isBuiltIn ?? false,
          pinned: widget.existing?.pinned ?? false,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      if (mounted) Navigator.of(context).pop(saved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e == null || e.isBuiltIn) return;
    await AiCopilotStorageRepository(database).deleteCustomAgent(e.agentId);
    if (mounted) Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) {
    final p = AiCopilotPalette.of(context);
    final isEdit = widget.existing != null;
    final canDelete = isEdit && !widget.existing!.isBuiltIn;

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
              isEdit ? 'Chỉnh sửa tác tử AI' : 'Tạo tác tử AI mới',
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
                labelText: 'Tên tác tử',
                hintText: 'Ví dụ: Soi chi tiêu ăn uống',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Mô tả ngắn',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _instCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Hướng dẫn riêng (System prompt)',
                hintText: 'Tập trung vào điều gì, tránh điều gì...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Biểu tượng',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: _iconKeys.map((k) {
                final selected = _iconKey == k;
                return ChoiceChip(
                  label: Icon(aiAgentIconData(k), size: 17),
                  selected: selected,
                  onSelected: (_) => setState(() => _iconKey = k),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Text(
              'Phạm vi dữ liệu được truy vấn',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: kAiCopilotAllModules.map((m) {
                final selected = _modules.contains(m);
                return FilterChip(
                  label: Text(_moduleLabel(m)),
                  selected: selected,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _modules.add(m);
                      } else {
                        _modules.remove(m);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _tone,
              decoration: const InputDecoration(
                labelText: 'Giọng điệu trả lời',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'concise', child: Text('Ngắn gọn')),
                DropdownMenuItem(value: 'detailed', child: Text('Chi tiết')),
                DropdownMenuItem(value: 'friendly', child: Text('Thân thiện')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _tone = v);
              },
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Chế độ Tiết kiệm Token'),
              value: _tokenSaver,
              onChanged: (v) => setState(() => _tokenSaver = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (canDelete) ...[
                  TextButton(
                    onPressed: _saving ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: p.expense),
                    child: const Text('Xóa'),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Đang lưu...' : 'Lưu tác tử'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

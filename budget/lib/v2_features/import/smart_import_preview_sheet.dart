import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/groq_config.dart';
import 'package:budget/v2_core/ai/groq_import_assistant.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_data/import/import_models.dart';
import 'package:budget/v2_data/import/smart_category_classifier.dart';
import 'package:budget/v2_data/import/smart_import_executor.dart';
import 'package:budget/v2_data/import/smart_import_parser.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/progressBar.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bottom sheet to configure up to 3 AI API slots across different providers
/// (Groq, Google Gemini, OpenAI, OpenRouter, Anthropic Claude, Custom OpenAI).
class GroqAiSettingsSheet extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback? onChanged;

  const GroqAiSettingsSheet({
    super.key,
    required this.prefs,
    this.onChanged,
  });

  @override
  State<GroqAiSettingsSheet> createState() => _GroqAiSettingsSheetState();
}

class _GroqAiSettingsSheetState extends State<GroqAiSettingsSheet> {
  late bool _aiEnabled = AiProviderConfig.isAiEnabled(widget.prefs);
  late List<AiApiSlot> _slots = List<AiApiSlot>.from(
    AiProviderConfig.loadSlots(widget.prefs),
  );

  bool _showAddForm = false;
  String? _editingSlotId;
  AiProviderType _selectedProvider = AiProviderType.gemini;
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _baseUrlController = TextEditingController();
  final TextEditingController _labelController = TextEditingController();

  String _statusMessage = '';
  bool _statusIsError = false;
  final Set<String> _testingSlotIds = {};

  @override
  void initState() {
    super.initState();
    _showAddForm = _slots.isEmpty;
    if (_slots.isNotEmpty) {
      _selectedProvider = _suggestNextProvider();
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    _modelController.dispose();
    _baseUrlController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  AiProviderType _suggestNextProvider() {
    final used = _slots.map((s) => s.provider).toSet();
    for (final p in [
      AiProviderType.groq,
      AiProviderType.gemini,
      AiProviderType.openai,
      AiProviderType.openrouter,
      AiProviderType.anthropic,
    ]) {
      if (!used.contains(p)) return p;
    }
    return AiProviderType.custom;
  }

  void _reloadSlots() {
    _slots = List<AiApiSlot>.from(AiProviderConfig.loadSlots(widget.prefs));
  }

  void _openAddForm() {
    if (_slots.length >= kMaxAiApiSlots) {
      setState(() {
        _statusMessage = 'Tối đa $kMaxAiApiSlots API AI khác nhau.';
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _editingSlotId = null;
      _selectedProvider = _suggestNextProvider();
      _keyController.clear();
      _modelController.clear();
      _baseUrlController.clear();
      _labelController.clear();
      _showAddForm = true;
      _statusMessage = '';
      _statusIsError = false;
    });
  }

  void _openEditForm(AiApiSlot slot) {
    setState(() {
      _editingSlotId = slot.id;
      _selectedProvider = slot.provider;
      _keyController.text = slot.apiKey;
      _modelController.text = slot.model;
      _baseUrlController.text = slot.baseUrl;
      _labelController.text = slot.label;
      _showAddForm = true;
      _statusMessage = '';
      _statusIsError = false;
    });
  }

  Future<void> _saveSlot() async {
    final key = _keyController.text.trim();
    final baseUrl = _baseUrlController.text.trim();
    if (key.isEmpty) {
      setState(() {
        _statusMessage = 'Vui lòng nhập API key trước khi lưu.';
        _statusIsError = true;
      });
      return;
    }
    if (_selectedProvider == AiProviderType.custom && baseUrl.isEmpty) {
      setState(() {
        _statusMessage = 'Vui lòng nhập Base URL cho Custom API.';
        _statusIsError = true;
      });
      return;
    }

    final slot = AiApiSlot(
      id: _editingSlotId ??
          'ai_${DateTime.now().microsecondsSinceEpoch}_${_selectedProvider.id}',
      provider: _selectedProvider,
      apiKey: key,
      model: _modelController.text.trim(),
      baseUrl: baseUrl,
      label: _labelController.text.trim(),
      enabled: true,
    );

    final ok = await AiProviderConfig.upsertSlot(widget.prefs, slot);
    if (!ok) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Đã đạt giới hạn tối đa $kMaxAiApiSlots API AI.';
        _statusIsError = true;
      });
      return;
    }
    await AiProviderConfig.setAiEnabled(widget.prefs, true);
    if (!mounted) return;
    setState(() {
      _aiEnabled = true;
      _reloadSlots();
      _showAddForm = false;
      _editingSlotId = null;
      _keyController.clear();
      _modelController.clear();
      _baseUrlController.clear();
      _labelController.clear();
      _statusMessage =
          'Đã lưu ${slot.effectiveLabel} (${AiProviderConfig.maskApiKey(slot.apiKey)})';
      _statusIsError = false;
    });
    widget.onChanged?.call();
  }

  Future<void> _testSlot(AiApiSlot slot) async {
    if (_testingSlotIds.contains(slot.id)) return;
    setState(() {
      _testingSlotIds.add(slot.id);
      _statusMessage = 'Đang kiểm tra ${slot.effectiveLabel}...';
      _statusIsError = false;
    });
    final res = await MultiAiClient(slots: [slot]).testSlot(slot);
    if (res.ok &&
        res.usedAutoFallback &&
        res.model != null &&
        res.model!.isNotEmpty &&
        slot.model.trim().isNotEmpty &&
        res.model != slot.model.trim()) {
      await AiProviderConfig.upsertSlot(
        widget.prefs,
        slot.copyWith(model: res.model!),
      );
      widget.onChanged?.call();
    }
    if (!mounted) return;
    setState(() {
      _testingSlotIds.remove(slot.id);
      if (res.ok && res.usedAutoFallback) {
        _reloadSlots();
      }
      _statusMessage = res.message;
      _statusIsError = !res.ok;
    });
  }

  Future<void> _toggleSlot(AiApiSlot slot, bool enabled) async {
    await AiProviderConfig.upsertSlot(
      widget.prefs,
      slot.copyWith(enabled: enabled),
    );
    if (!mounted) return;
    setState(_reloadSlots);
    widget.onChanged?.call();
  }

  Future<void> _deleteSlot(AiApiSlot slot) async {
    await AiProviderConfig.removeSlot(widget.prefs, slot.id);
    if (!mounted) return;
    setState(() {
      _reloadSlots();
      if (_editingSlotId == slot.id) {
        _editingSlotId = null;
        _showAddForm = _slots.isEmpty;
      }
      _statusMessage = 'Đã xóa ${slot.effectiveLabel}.';
      _statusIsError = false;
    });
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activeCount =
        _aiEnabled ? _slots.where((s) => s.enabled && s.isConfigured).length : 0;

    return PopupFramework(
      title: 'Cấu hình AI đa nhà cung cấp',
      subtitle:
          'Thêm tối đa $kMaxAiApiSlots API của nhiều AI khác nhau để tự dự phòng. AI xử lý 80% OCR hóa đơn/chuyển khoản và kiểm duyệt 15% khâu cuối thông báo.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Master enable toggle
          OutlinedContainer(
            borderRadius: 12,
            filled: activeCount > 0,
            child: SwitchListTile.adaptive(
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              title: const TextFont(
                text: 'Bật AI thông minh (OCR 80% • Duyệt TB 15%)',
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                maxLines: 2,
              ),
              subtitle: TextFont(
                text: _slots.isEmpty
                    ? 'Chưa có API nào — đang chạy 100% cục bộ'
                    : 'Đang kích hoạt $activeCount/${_slots.length} API (tối đa $kMaxAiApiSlots)',
                fontSize: 12.5,
                maxLines: 2,
                textColor: cs.onSurface.withOpacity(0.75),
              ),
              value: _aiEnabled,
              onChanged: (val) async {
                await AiProviderConfig.setAiEnabled(widget.prefs, val);
                if (!mounted) return;
                setState(() {
                  _aiEnabled = val;
                  _statusMessage = val
                      ? 'Đã bật hệ thống AI đa nhà cung cấp.'
                      : 'Đã tắt AI (chỉ dùng bộ lọc cục bộ).';
                  _statusIsError = false;
                });
                widget.onChanged?.call();
              },
            ),
          ),
          const SizedBox(height: 12),

          // Configured slots list (max 3)
          if (_slots.isNotEmpty) ...[
            Row(
              children: [
                TextFont(
                  text: 'Danh sách API (${_slots.length}/$kMaxAiApiSlots)',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
                const Spacer(),
                if (_slots.length < kMaxAiApiSlots && !_showAddForm)
                  TextButton.icon(
                    onPressed: _openAddForm,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const TextFont(
                      text: 'Thêm API AI',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < _slots.length; i++) ...[
              _buildSlotCard(context, cs, _slots[i], i + 1),
              const SizedBox(height: 8),
            ],
          ],

          // Add / Edit form
          if (_showAddForm) ...[
            const SizedBox(height: 6),
            OutlinedContainer(
              borderRadius: 14,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFont(
                      text: _editingSlotId != null
                          ? 'Chỉnh sửa API AI'
                          : 'Thêm API AI (${_slots.length + 1}/$kMaxAiApiSlots)',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in AiProviderType.values)
                          ChoiceChip(
                            label: Text(
                              p.displayName,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: _selectedProvider == p,
                            onSelected: (_) {
                              setState(() => _selectedProvider = p);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextInput(
                      labelText:
                          'API Key ${_selectedProvider.displayName} (${_selectedProvider.keyHint})',
                      padding: EdgeInsetsDirectional.zero,
                      controller: _keyController,
                      obscureText: true,
                      maxLines: 1,
                      onChanged: (val) {
                        final guessed =
                            AiProviderConfig.guessProviderFromKey(val);
                        if (guessed != null &&
                            guessed != _selectedProvider &&
                            _editingSlotId == null) {
                          setState(() => _selectedProvider = guessed);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    TextInput(
                      labelText: 'Tên gợi nhớ (tuỳ chọn)',
                      padding: EdgeInsetsDirectional.zero,
                      controller: _labelController,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 8),
                    TextInput(
                      labelText:
                          'Model tuỳ chọn (mặc định: ${_selectedProvider.defaultTextModel})',
                      padding: EdgeInsetsDirectional.zero,
                      controller: _modelController,
                      maxLines: 1,
                    ),
                    if (_selectedProvider == AiProviderType.custom) ...[
                      const SizedBox(height: 8),
                      TextInput(
                        labelText:
                            'Base URL (vd: https://api.example.com/v1)',
                        padding: EdgeInsetsDirectional.zero,
                        controller: _baseUrlController,
                        maxLines: 1,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        if (_slots.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _showAddForm = false;
                                _editingSlotId = null;
                              });
                            },
                            child: TextFont(
                              text: 'cancel'.tr(),
                              fontSize: 13,
                            ),
                          ),
                        Button(
                          label: _editingSlotId != null
                              ? 'Cập nhật API'
                              : 'Lưu API',
                          flexibleLayout: true,
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          onTap: _saveSlot,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else if (_slots.length < kMaxAiApiSlots) ...[
            OutlinedButton.icon(
              onPressed: _openAddForm,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: Text(
                'Thêm API AI (${_slots.length}/$kMaxAiApiSlots)',
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: cs.secondaryContainer.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const TextFont(
                text:
                    'Đã đạt tối đa 3 API AI. Xoá hoặc sửa 1 slot để đổi nhà cung cấp.',
                fontSize: 12.2,
                maxLines: 2,
              ),
            ),
          ],

          if (_statusMessage.isNotEmpty) ...[
            const SizedBox(height: 10),
            TextFont(
              text: _statusMessage,
              fontSize: 12.5,
              maxLines: 4,
              textColor: _statusIsError ? cs.error : cs.primary,
            ),
          ],
          const SizedBox(height: 12),
          Button(
            label: 'done'.tr(),
            flexibleLayout: true,
            color: cs.secondaryContainer,
            textColor: cs.onSecondaryContainer,
            onTap: () => popRoute(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotCard(
    BuildContext context,
    ColorScheme cs,
    AiApiSlot slot,
    int order,
  ) {
    final isTesting = _testingSlotIds.contains(slot.id);
    final roleBadge = order == 1 ? 'Chính' : 'Dự phòng ${order - 1}';

    return OutlinedContainer(
      borderRadius: 12,
      filled: slot.enabled && _aiEnabled,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primary.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    roleBadge,
                    style: TextStyle(
                      color: cs.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFont(
                    text: slot.effectiveLabel,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Switch.adaptive(
                  value: slot.enabled,
                  onChanged: (v) => _toggleSlot(slot, v),
                ),
              ],
            ),
            TextFont(
              text:
                  '${slot.provider.displayName} • ${AiProviderConfig.maskApiKey(slot.apiKey)}${slot.model.isNotEmpty ? ' • ${slot.model}' : ''}',
              fontSize: 12,
              maxLines: 2,
              textColor: cs.onSurface.withOpacity(0.72),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: isTesting ? null : () => _testSlot(slot),
                  icon: isTesting
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering_rounded, size: 16),
                  label: TextFont(
                    text: isTesting ? 'Đang thử...' : 'Kiểm tra',
                    fontSize: 12,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openEditForm(slot),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const TextFont(text: 'Sửa', fontSize: 12),
                ),
                TextButton.icon(
                  onPressed: () => _deleteSlot(slot),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: cs.error,
                  ),
                  label: TextFont(
                    text: 'Xóa',
                    fontSize: 12,
                    textColor: cs.error,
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

/// Interactive native-Cashew preview sheet for CSV, TSV, Google Sheets, and PDF imports.
class SmartImportPreviewSheet extends StatefulWidget {
  final SmartImportBundle bundle;
  final SharedPreferences? prefs;
  final Future<SmartImportExecutionSummary> Function(SmartImportBundle bundle)?
      onExecute;
  final Future<SmartImportBundle> Function(SmartImportBundle bundle)? onRunAi;
  final VoidCallback? onSwitchToManualColumns;
  final bool allowDatabaseCategoryPicker;

  const SmartImportPreviewSheet({
    super.key,
    required this.bundle,
    this.prefs,
    this.onExecute,
    this.onRunAi,
    this.onSwitchToManualColumns,
    this.allowDatabaseCategoryPicker = true,
  });

  @override
  State<SmartImportPreviewSheet> createState() =>
      _SmartImportPreviewSheetState();
}

class _SmartImportPreviewSheetState extends State<SmartImportPreviewSheet> {
  late SmartImportBundle _bundle = widget.bundle;
  bool _runningAi = false;
  int _txVisibleLimit = 25;

  bool get _hasAiKey =>
      AiProviderConfig.hasAnyApiKey(widget.prefs) ||
      GroqConfig.hasApiKey(widget.prefs);
  bool get _isAiEnabled => AiProviderConfig.isAiEnabled(widget.prefs);

  Future<void> _reAnalyzeWithAi() async {
    if (_runningAi) return;
    final assistant = GroqImportAssistant.fromPrefs(widget.prefs);
    if (!assistant.isConfigured && widget.onRunAi == null) {
      await _openAiSettings();
      return;
    }

    setState(() => _runningAi = true);
    try {
      SmartImportBundle updated;
      if (widget.onRunAi != null) {
        updated = await widget.onRunAi!(_bundle);
      } else {
        final categories =
            await database.getAllCategories(includeSubCategories: true);
        final wallets = await database.getAllWallets();
        final objectives = await database.getAllObjectivesWithoutType();
        final associatedTitles = await database.getAllAssociatedTitles();
        updated = await SmartImportParser.enhanceBundleWithAi(
          bundle: _bundle,
          groqAssistant: assistant,
          existingCategories: categories,
          existingWallets: wallets,
          associatedTitles: associatedTitles,
          existingObjectives: objectives,
        );
      }
      if (!mounted) return;
      setState(() {
        _bundle = updated;
      });
    } finally {
      if (mounted) {
        setState(() => _runningAi = false);
      }
    }
  }

  Future<void> _openAiSettings() async {
    final prefs = widget.prefs;
    if (prefs == null) return;
    await openBottomSheet(
      context,
      popupWithKeyboard: true,
      GroqAiSettingsSheet(
        prefs: prefs,
        onChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Future<void> _pickCategoryForTx(ImportedTransactionDraft tx) async {
    if (!widget.allowDatabaseCategoryPicker) return;
    TransactionCategory? currentMain;
    TransactionCategory? currentSub;
    try {
      if (tx.matchedCategoryPk != null) {
        currentMain = await database.getCategoryInstance(tx.matchedCategoryPk!);
      }
      if (tx.matchedSubCategoryPk != null) {
        currentSub =
            await database.getCategoryInstance(tx.matchedSubCategoryPk!);
      }
    } catch (_) {}

    if (!mounted) return;
    final selected = await selectCategorySequence(
      context,
      selectedCategory: currentMain,
      setSelectedCategory: (_) {},
      selectedSubCategory: currentSub,
      setSelectedSubCategory: (_) {},
      skipIfSet: false,
      selectedIncomeInitial: tx.isIncome,
    );
    if (!mounted || selected.main == null) return;
    setState(() {
      tx.categoryName = selected.main!.name;
      tx.matchedCategoryPk = selected.main!.categoryPk;
      tx.subCategoryName = selected.sub?.name;
      tx.matchedSubCategoryPk = selected.sub?.categoryPk;
      tx.iconName = selected.sub?.iconName ?? selected.main!.iconName;
      tx.categoryOrigin = CategoryMatchOrigin.manual;
      tx.confidence = 1.0;
    });
  }

  Future<void> _submitImport() async {
    if (_bundle.totalSelectedCount == 0) return;

    final progressNotifier = ValueNotifier<(double, String)>(
      (5, 'v2.import.preparing'.tr()),
    );

    if (widget.onExecute == null) {
      openPopupCustom(
        context,
        title: 'importing-loading'.tr(),
        barrierDismissible: false,
        child: ValueListenableBuilder<(double, String)>(
          valueListenable: progressNotifier,
          builder: (ctx, val, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProgressBar(
                  currentPercent: val.$1,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
                const SizedBox(height: 10),
                TextFont(
                  text: val.$2,
                  fontSize: 13.5,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                ),
              ],
            );
          },
        ),
      );
    }

    SmartImportExecutionSummary summary;
    try {
      if (widget.onExecute != null) {
        summary = await widget.onExecute!(_bundle);
      } else {
        final fallbackWalletPk =
            appStateSettings['selectedWalletPk']?.toString() ?? '0';
        summary = await SmartImportExecutor.execute(
          db: database,
          bundle: _bundle,
          fallbackWalletPk: fallbackWalletPk,
          onProgress: (pct, msg) {
            progressNotifier.value = (pct, msg);
          },
        );
      }
    } catch (e) {
      progressNotifier.dispose();
      if (!mounted) return;
      if (widget.onExecute == null) {
        popRoute(context); // close progress popup
      }
      openPopup(
        context,
        icon: appStateSettings['outlinedIcons'] == true
            ? Icons.error_outlined
            : Icons.error_rounded,
        title: 'csv-error'.tr(),
        description: e.toString(),
        onSubmitLabel: 'ok'.tr(),
        onSubmit: () => popRoute(context),
      );
      return;
    }
    progressNotifier.dispose();

    if (!mounted) return;
    if (widget.onExecute == null) {
      popRoute(context); // close progress popup
    }
    popRoute(context); // close preview sheet
    showDistortionWaveOverlay(
      context,
      type: DistortionWaveType.vertical,
      palette: DistortionWavePalette.ocean,
      waveStyle: DistortionWaveStyle.subtle,
    );

    final parts = <String>[
      if (summary.walletsCreated > 0)
        'v2.import.summary_wallets'.tr(args: ['${summary.walletsCreated}']),
      if (summary.categoriesCreated > 0)
        'v2.import.summary_categories'
            .tr(args: ['${summary.categoriesCreated}']),
      if (summary.goalsCreated > 0)
        'v2.import.summary_goals'.tr(args: ['${summary.goalsCreated}']),
      if (summary.loansCreated > 0)
        'v2.import.summary_loans'.tr(args: ['${summary.loansCreated}']),
      'v2.import.summary_transactions'
          .tr(args: ['${summary.transactionsInserted}']),
      if (summary.errors.isNotEmpty)
        'v2.import.summary_errors'.tr(args: ['${summary.errors.length}']),
    ];

    openPopup(
      context,
      icon: appStateSettings['outlinedIcons'] == true
          ? Icons.check_circle_outline_outlined
          : Icons.check_circle_outline_rounded,
      title: '${'done'.tr()}!',
      description: parts.join('\n'),
      onSubmitLabel: 'ok'.tr(),
      onSubmit: () => popRoute(context),
      barrierDismissible: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visibleTxCount = _bundle.transactions.length > _txVisibleLimit
        ? _txVisibleLimit
        : _bundle.transactions.length;

    return PopupFramework(
      title: 'v2.import.preview_title'.tr(),
      subtitle: _bundle.sourceLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopControlStrip(context, cs),
          if (_bundle.aiWarning != null ||
              _bundle.skippedWarnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildWarningCard(context, cs),
          ],
          if (_bundle.isEmpty) ...[
            const SizedBox(height: 14),
            OutlinedContainer(
              borderRadius: 12,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TextFont(
                  text: 'v2.import.empty_file_msg'.tr(),
                  fontSize: 14,
                  maxLines: 4,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
          if (_bundle.wallets.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSectionHeader(
              context: context,
              title: 'v2.import.section_wallets'
                  .tr(args: ['${_bundle.wallets.length}']),
              icon: Icons.account_balance_wallet_rounded,
              allSelected: _bundle.wallets.every((w) => w.selected),
              onToggleAll: (val) {
                setState(() {
                  for (final w in _bundle.wallets) {
                    w.selected = val;
                  }
                });
              },
            ),
            const SizedBox(height: 6),
            for (final w in _bundle.wallets) _buildWalletRow(context, cs, w),
          ],
          if (_bundle.goals.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSectionHeader(
              context: context,
              title: 'v2.import.section_goals'
                  .tr(args: ['${_bundle.goals.length}']),
              icon: Icons.savings_rounded,
              allSelected: _bundle.goals.every((g) => g.selected),
              onToggleAll: (val) {
                setState(() {
                  for (final g in _bundle.goals) {
                    g.selected = val;
                  }
                });
              },
            ),
            const SizedBox(height: 6),
            for (final g in _bundle.goals) _buildGoalRow(context, cs, g),
          ],
          if (_bundle.loans.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSectionHeader(
              context: context,
              title: 'v2.import.section_loans'
                  .tr(args: ['${_bundle.loans.length}']),
              icon: Icons.handshake_rounded,
              allSelected: _bundle.loans.every((l) => l.selected),
              onToggleAll: (val) {
                setState(() {
                  for (final l in _bundle.loans) {
                    l.selected = val;
                  }
                });
              },
            ),
            const SizedBox(height: 6),
            for (final l in _bundle.loans) _buildLoanRow(context, cs, l),
          ],
          if (_bundle.transactions.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSectionHeader(
              context: context,
              title: 'v2.import.section_transactions'
                  .tr(args: ['${_bundle.transactions.length}']),
              icon: Icons.receipt_long_rounded,
              allSelected: _bundle.transactions.every((t) => t.selected),
              onToggleAll: (val) {
                setState(() {
                  for (final t in _bundle.transactions) {
                    t.selected = val;
                  }
                });
              },
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < visibleTxCount; i++)
              _buildTransactionRow(context, cs, _bundle.transactions[i]),
            if (_bundle.transactions.length > _txVisibleLimit)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _txVisibleLimit += 40;
                    });
                  },
                  child: TextFont(
                    text: 'v2.import.show_more_tx'.tr(args: [
                      '${_bundle.transactions.length - _txVisibleLimit}'
                    ]),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    textColor: cs.primary,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Button(
            label: _bundle.totalSelectedCount > 0
                ? 'v2.import.import_selected_cta'
                    .tr(args: ['${_bundle.totalSelectedCount}'])
                : 'import'.tr(),
            flexibleLayout: true,
            disabled: _bundle.totalSelectedCount == 0 || _runningAi,
            onTap: _submitImport,
          ),
        ],
      ),
    );
  }

  Widget _buildTopControlStrip(BuildContext context, ColorScheme cs) {
    final aiLabel = _runningAi
        ? 'v2.import.ai_analyzing'.tr()
        : _bundle.aiAttempted
            ? 'v2.import.ai_enhanced'
                .tr(args: ['${_bundle.aiEnhancedCount}'])
            : (_isAiEnabled && _hasAiKey)
                ? 'v2.import.ai_ready'.tr()
                : 'v2.import.local_only'.tr();

    return OutlinedContainer(
      borderRadius: 12,
      filled: _bundle.aiAttempted,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: _hasAiKey && _isAiEnabled
                      ? cs.primary
                      : cs.onSurface.withOpacity(0.6),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: TextFont(
                    text: aiLabel,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if ((_hasAiKey && _isAiEnabled) || widget.onRunAi != null)
                  _CompactActionPill(
                    label: _runningAi
                        ? 'v2.import.ai_running'.tr()
                        : 'v2.import.ai_rerun'.tr(),
                    icon: Icons.refresh_rounded,
                    onTap: _runningAi ? null : _reAnalyzeWithAi,
                  ),
                if (widget.prefs != null)
                  _CompactActionPill(
                    label: 'v2.import.ai_settings'.tr(),
                    icon: Icons.tune_rounded,
                    onTap: _openAiSettings,
                  ),
                if (widget.onSwitchToManualColumns != null)
                  _CompactActionPill(
                    label: 'v2.import.map_columns'.tr(),
                    icon: Icons.table_rows_rounded,
                    onTap: () {
                      popRoute(context);
                      widget.onSwitchToManualColumns!();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningCard(BuildContext context, ColorScheme cs) {
    final msgs = <String>[
      if (_bundle.aiWarning != null)
        'v2.import.ai_unavailable_warning'.tr(args: [_bundle.aiWarning!]),
      ..._bundle.skippedWarnings.take(4),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.errorContainer.withOpacity(0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextFont(
        text: msgs.join('\n'),
        fontSize: 12.5,
        maxLines: 6,
        textColor: cs.onSurface,
      ),
    );
  }

  Widget _buildSectionHeader({
    required BuildContext context,
    required String title,
    required IconData icon,
    required bool allSelected,
    required ValueChanged<bool> onToggleAll,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: cs.primary),
        const SizedBox(width: 8),
        Expanded(
          child: TextFont(
            text: title,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(
          width: 34,
          height: 30,
          child: Checkbox(
            value: allSelected,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: (v) => onToggleAll(v ?? true),
          ),
        ),
      ],
    );
  }

  Widget _buildWalletRow(
    BuildContext context,
    ColorScheme cs,
    ImportedWalletDraft wallet,
  ) {
    final subtitleParts = <String>[
      wallet.currency.toUpperCase(),
      if (wallet.existingWalletPk != null)
        'v2.import.wallet_existing'.tr()
      else
        'v2.import.wallet_new'.tr(),
      if (wallet.initialBalance != null && wallet.initialBalance != 0)
        'v2.import.wallet_initial_balance'.tr(args: [
          VndAmountMapper.formatVnd(wallet.initialBalance!.round()),
        ]),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OutlinedContainer(
        borderRadius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: wallet.selected,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) =>
                      setState(() => wallet.selected = v ?? true),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFont(
                      text: wallet.name,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    TextFont(
                      text: subtitleParts.join(' • '),
                      fontSize: 12,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textColor: cs.onSurface.withOpacity(0.7),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoalRow(
    BuildContext context,
    ColorScheme cs,
    ImportedGoalDraft goal,
  ) {
    final kindLabel = goal.isSavingsGoal
        ? 'v2.import.goal_savings'.tr()
        : 'v2.import.goal_expense'.tr();
    final targetStr = VndAmountMapper.formatVnd(goal.targetAmount.round());
    final currentStr = goal.currentAmount > 0
        ? 'v2.import.goal_current_suffix'.tr(args: [
            VndAmountMapper.formatVnd(goal.currentAmount.round()),
          ])
        : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OutlinedContainer(
        borderRadius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: goal.selected,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) =>
                      setState(() => goal.selected = v ?? true),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFont(
                            text: goal.name,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _BadgePill(
                          label: goal.enhancedByAi ? '$kindLabel • AI' : kindLabel,
                          color: cs.secondaryContainer,
                          textColor: cs.onSecondaryContainer,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    TextFont(
                      text: 'v2.import.goal_detail_line'
                          .tr(args: [targetStr, currentStr, goal.walletName]),
                      fontSize: 12,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textColor: cs.onSurface.withOpacity(0.75),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoanRow(
    BuildContext context,
    ColorScheme cs,
    ImportedLoanDraft loan,
  ) {
    final badgeLabel = loan.isLent
        ? 'v2.import.loan_lent'.tr()
        : 'v2.import.loan_borrowed'.tr();
    final badgeBg = loan.isLent
        ? Colors.teal.withOpacity(0.16)
        : Colors.deepOrange.withOpacity(0.16);
    final badgeFg =
        loan.isLent ? Colors.teal.shade700 : Colors.deepOrange.shade800;
    final amountStr = VndAmountMapper.formatVnd(loan.principalAmount.round());

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OutlinedContainer(
        borderRadius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: loan.selected,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) =>
                      setState(() => loan.selected = v ?? true),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFont(
                            text: loan.name,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        TextFont(
                          text: amountStr,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          textColor: badgeFg,
                          maxLines: 1,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _BadgePill(
                          label: loan.enhancedByAi ? '$badgeLabel • AI' : badgeLabel,
                          color: badgeBg,
                          textColor: badgeFg,
                        ),
                        _CompactActionPill(
                          label: loan.asLongTermObjective
                              ? 'v2.import.loan_long_term'.tr()
                              : 'v2.import.loan_one_time'.tr(),
                          icon: Icons.swap_horiz_rounded,
                          onTap: () => setState(() {
                            loan.asLongTermObjective =
                                !loan.asLongTermObjective;
                          }),
                        ),
                        TextFont(
                          text: loan.walletName,
                          fontSize: 11.5,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textColor: cs.onSurface.withOpacity(0.7),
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
    );
  }

  Widget _buildTransactionRow(
    BuildContext context,
    ColorScheme cs,
    ImportedTransactionDraft tx,
  ) {
    final appColors = Theme.of(context).extension<AppColors>();
    final incomeColor = appColors?.colors['incomeAmount'] ?? Colors.green.shade700;
    final expenseColor =
        appColors?.colors['expenseAmount'] ?? Colors.red.shade700;
    final amountStr = VndAmountMapper.formatVnd(
      tx.signedAmount.round().abs(),
      showSign: true,
      isIncome: tx.isIncome,
    );
    final dateStr =
        DateFormat.yMd(safeLocaleOf(context).toString()).format(tx.date);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OutlinedContainer(
        borderRadius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: tx.selected,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) => setState(() => tx.selected = v ?? true),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFont(
                            text: tx.title,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 118),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: TextFont(
                              text: amountStr,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              textColor:
                                  tx.isIncome ? incomeColor : expenseColor,
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Tappable(
                          borderRadius: 8,
                          color: cs.secondaryContainer.withOpacity(0.65),
                          onTap: () => _pickCategoryForTx(tx),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            child: TextFont(
                              text: tx.subCategoryName != null
                                  ? '${tx.categoryName} › ${tx.subCategoryName} (${_originShortLabel(tx.categoryOrigin)})'
                                  : '${tx.categoryName} (${_originShortLabel(tx.categoryOrigin)})',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        TextFont(
                          text: '$dateStr • ${tx.walletName}',
                          fontSize: 11.5,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textColor: cs.onSurface.withOpacity(0.7),
                        ),
                      ],
                    ),
                    if (tx.note.trim().isNotEmpty &&
                        SmartCategoryClassifier.normalizeVi(tx.note) !=
                            SmartCategoryClassifier.normalizeVi(tx.title))
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: TextFont(
                          text: tx.note.trim(),
                          fontSize: 11.5,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textColor: cs.onSurface.withOpacity(0.62),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _originShortLabel(CategoryMatchOrigin origin) {
    switch (origin) {
      case CategoryMatchOrigin.fileExplicit:
      case CategoryMatchOrigin.fileAlias:
        return 'v2.import.origin_file'.tr();
      case CategoryMatchOrigin.userLearned:
        return 'v2.import.origin_learned'.tr();
      case CategoryMatchOrigin.localKeyword:
        return 'v2.import.origin_keyword'.tr();
      case CategoryMatchOrigin.groqAi:
        return 'v2.import.origin_ai'.tr();
      case CategoryMatchOrigin.manual:
        return 'v2.import.origin_manual'.tr();
      case CategoryMatchOrigin.fallback:
        return 'v2.import.origin_default'.tr();
    }
  }
}

class _BadgePill extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const _BadgePill({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextFont(
        text: label,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        textColor: textColor,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _CompactActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  const _CompactActionPill({
    required this.label,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tappable(
      borderRadius: 8,
      color: cs.secondaryContainer,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: cs.onSecondaryContainer),
            const SizedBox(width: 4),
            TextFont(
              text: label,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              textColor: cs.onSecondaryContainer,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

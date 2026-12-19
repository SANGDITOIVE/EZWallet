import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/ai/groq_config.dart';
import 'package:budget/v2_core/ai/groq_import_assistant.dart';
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

/// Bottom sheet to inspect/toggle Groq AI supplementary import settings & key.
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
  late bool _aiEnabled = GroqConfig.isAiEnabled(widget.prefs);
  late final TextEditingController _keyController = TextEditingController();
  String _statusMessage = '';

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  String get _currentKey => GroqConfig.resolveApiKey(widget.prefs);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activeKey = _currentKey;
    final hasKey = activeKey.isNotEmpty;

    return PopupFramework(
      title: 'v2.import.groq_title'.tr(),
      subtitle: 'v2.import.groq_subtitle'.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedContainer(
            borderRadius: 12,
            filled: _aiEnabled && hasKey,
            child: SwitchListTile.adaptive(
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              title: TextFont(
                text: 'v2.import.groq_enable_title'.tr(),
                fontSize: 15,
                fontWeight: FontWeight.w700,
                maxLines: 2,
              ),
              subtitle: TextFont(
                text: hasKey
                    ? 'v2.import.groq_current_key'
                        .tr(args: [GroqConfig.maskApiKey(activeKey)])
                    : 'v2.import.groq_no_key'.tr(),
                fontSize: 12.5,
                maxLines: 2,
                textColor: cs.onSurface.withOpacity(0.75),
              ),
              value: _aiEnabled,
              onChanged: (val) async {
                await GroqConfig.setAiEnabled(widget.prefs, val);
                if (!mounted) return;
                setState(() {
                  _aiEnabled = val;
                  _statusMessage = val
                      ? 'v2.import.groq_enabled_msg'.tr()
                      : 'v2.import.groq_disabled_msg'.tr();
                });
                widget.onChanged?.call();
              },
            ),
          ),
          const SizedBox(height: 12),
          TextInput(
            labelText: 'v2.import.groq_key_input_label'.tr(),
            padding: EdgeInsetsDirectional.zero,
            controller: _keyController,
            obscureText: true,
            maxLines: 1,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () async {
                  await GroqConfig.saveCustomApiKey(widget.prefs, '');
                  _keyController.clear();
                  if (!mounted) return;
                  setState(() {
                    _statusMessage = 'v2.import.groq_key_deleted'.tr();
                  });
                  widget.onChanged?.call();
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: TextFont(
                    text: 'v2.import.groq_delete_key'.tr(), fontSize: 13),
              ),
              Button(
                label: 'v2.import.groq_save_key'.tr(),
                flexibleLayout: true,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                onTap: () async {
                  final raw = _keyController.text.trim();
                  if (raw.isEmpty) {
                    setState(() {
                      _statusMessage = 'v2.import.groq_key_empty_error'.tr();
                    });
                    return;
                  }
                  await GroqConfig.saveCustomApiKey(widget.prefs, raw);
                  await GroqConfig.setAiEnabled(widget.prefs, true);
                  _keyController.clear();
                  if (!mounted) return;
                  setState(() {
                    _aiEnabled = true;
                    _statusMessage = 'v2.import.groq_key_saved'
                        .tr(args: [GroqConfig.maskApiKey(raw)]);
                  });
                  widget.onChanged?.call();
                },
              ),
            ],
          ),
          if (_statusMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            TextFont(
              text: _statusMessage,
              fontSize: 12.5,
              maxLines: 3,
              textColor: cs.primary,
            ),
          ],
          const SizedBox(height: 10),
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

  bool get _hasAiKey => GroqConfig.hasApiKey(widget.prefs);
  bool get _isAiEnabled => GroqConfig.isAiEnabled(widget.prefs);

  Future<void> _reAnalyzeWithAi() async {
    if (_runningAi) return;
    final key = GroqConfig.resolveApiKey(widget.prefs);
    if (key.isEmpty && widget.onRunAi == null) {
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
          groqAssistant: GroqImportAssistant(apiKey: key),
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

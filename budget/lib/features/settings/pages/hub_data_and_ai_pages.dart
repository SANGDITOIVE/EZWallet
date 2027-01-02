// Path: lib/features/settings/pages/hub_data_and_ai_pages.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/features/settings/pages/mcp_connect_page.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/ai_quota_service.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_core/auth/auth_service.dart';
import 'package:budget/v2_core/config/feature_flags.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_context_export_service.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_profile_and_schedule_sheet.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_page.dart';
import 'package:budget/v2_features/settings_auto/voice_settings_section.dart';
import 'package:budget/widgets/accountAndBackup.dart';
import 'package:budget/widgets/exportCSV.dart';
import 'package:budget/widgets/exportDB.dart';
import 'package:budget/widgets/importCSV.dart';
import 'package:budget/widgets/importDB.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hub 3: Data & Sync with 3 segmented tabs:
/// 0 = Sync (Google Drive Delta Sync)
/// 1 = Backup (Export / Import EZwallet Data File)
/// 2 = Import / Export (CSV, CSV/PDF, Google Sheet + link to AI Hub)
class DataSyncHubPage extends ConsumerStatefulWidget {
  const DataSyncHubPage({
    super.key,
    this.initialTab = 0,
    this.highlightSettingId,
  });

  final int initialTab;
  final String? highlightSettingId;

  @override
  ConsumerState<DataSyncHubPage> createState() => _DataSyncHubPageState();
}

class _DataSyncHubPageState extends ConsumerState<DataSyncHubPage> {
  late int _tabIndex = widget.initialTab.clamp(0, 2);
  late SyncDeviceRole _deviceRole =
      SyncDeviceRolePrefs.read(sharedPreferences);
  SyncComparisonReport? _comparisonReport;
  bool _isComparing = false;
  String? _compareError;

  bool _isHighlighted(String id) => widget.highlightSettingId == id;

  Future<void> _setDeviceRole(SyncDeviceRole nextRole) async {
    await SyncDeviceRolePrefs.write(sharedPreferences, nextRole);
    if (!mounted) return;
    setState(() => _deviceRole = nextRole);
  }

  Future<void> _runComparison() async {
    if (_isComparing) return;
    setState(() {
      _isComparing = true;
      _compareError = null;
    });
    try {
      final report =
          await ref.read(deltaSyncEngineProvider).compareLocalAndRemote();
      if (!mounted) return;
      setState(() => _comparisonReport = report);
    } catch (e) {
      if (!mounted) return;
      setState(() => _compareError = e.toString());
    } finally {
      if (mounted) setState(() => _isComparing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(
      title: 'settings_v3.hub.data_sync'.tr(),
      children: <Widget>[
        SettingsSegmentedTabs<int>(
          selected: _tabIndex,
          onSelected: (int next) => setState(() => _tabIndex = next),
          items: <({int value, String label})>[
            (value: 0, label: 'settings_v3.data.tab_sync'.tr()),
            (value: 1, label: 'settings_v3.data.tab_backup'.tr()),
            (value: 2, label: 'settings_v3.data.tab_transfer'.tr()),
          ],
        ),
        const SizedBox(height: 16),
        if (_tabIndex == 0) _buildSyncTab(context),
        if (_tabIndex == 1) _buildBackupTab(context),
        if (_tabIndex == 2) _buildTransferTab(context),
      ],
    );
  }

  Widget _buildSyncTab(BuildContext context) {
    final AuthViewState authState = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);

    final SettingStatusChip chip;
    if (!authState.isOAuthConfigured) {
      chip = SettingStatusChip(
        label: 'v2.auto.drive_not_configured'.tr(),
        tone: SettingChipTone.neutral,
        icon: Icons.cloud_off_rounded,
      );
    } else if (authState.needsOneTapReauth) {
      chip = SettingStatusChip(
        label: 'v2.auto.drive_needs_reauth'.tr(),
        tone: SettingChipTone.warning,
        icon: Icons.refresh_rounded,
      );
    } else if (authState.canSync) {
      chip = SettingStatusChip(
        label: 'v2.auto.drive_connected'.tr(),
        tone: SettingChipTone.healthy,
        icon: Icons.cloud_done_rounded,
      );
    } else {
      chip = SettingStatusChip(
        label: 'v2.auto.drive_signed_out'.tr(),
        tone: SettingChipTone.neutral,
        icon: Icons.cloud_queue_rounded,
      );
    }

    final String subtitle = authState.isOAuthConfigured
        ? (authState.session?.email.isNotEmpty == true
            ? authState.session!.email
            : authState.platformLabel)
        : 'v2.auto.oauth_not_configured'.tr();

    final bool isVi = isVietnameseLocale(context);
    final bool isPrimary = _deviceRole == SyncDeviceRole.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SettingGroupCard(
          title: 'settings_v3.data.tab_sync'.tr(),
          children: <Widget>[
            SettingRow(
              title: 'v2.auto.drive_sync_title'.tr(),
              description: subtitle,
              icon: Icons.cloud_sync_outlined,
              trailing: chip,
              highlighted: _isHighlighted('sync.drive_account'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (syncState.message != null &&
                      syncState.message!.isNotEmpty) ...<Widget>[
                    Text(
                      syncState.message!,
                      style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (authState.needsOneTapReauth)
                    SettingsButton(
                      label: 'v2.auto.reauth_one_tap'.tr(),
                      icon: Icons.refresh_rounded,
                      role: SettingsButtonRole.primary,
                      onPressed: () => ref
                          .read(authControllerProvider.notifier)
                          .reauthenticateOneTap(),
                    )
                  else if (authState.status == AuthStatus.unauthenticated ||
                      authState.status == AuthStatus.error)
                    SettingsButton(
                      label: 'v2.auto.sign_in_drive'.tr(),
                      icon: Icons.login_rounded,
                      role: SettingsButtonRole.primary,
                      onPressed: () =>
                          ref.read(authControllerProvider.notifier).signIn(),
                    )
                  else ...<Widget>[
                    SettingsButton(
                      label: syncState.phase == SyncUiPhase.syncing
                          ? 'v2.auto.syncing'.tr()
                          : 'v2.auto.sync_now'.tr(),
                      icon: Icons.sync_rounded,
                      role: SettingsButtonRole.primary,
                      isBusy: syncState.phase == SyncUiPhase.syncing,
                      onPressed: () async {
                        await ref
                            .read(syncControllerProvider.notifier)
                            .onPullToRefresh();
                        if (mounted && authState.canSync) {
                          await _runComparison();
                        }
                      },
                    ),
                    if (authState.canSync) ...<Widget>[
                      const SizedBox(height: 10),
                      SettingsButton(
                        label: _isComparing
                            ? (isVi
                                ? 'Đang đối chiếu...'
                                : 'Comparing...')
                            : (isVi
                                ? 'Kiểm tra đối chiếu Drive'
                                : 'Compare with Google Drive'),
                        icon: Icons.compare_arrows_rounded,
                        role: SettingsButtonRole.secondary,
                        isBusy: _isComparing,
                        onPressed: _isComparing ? null : _runComparison,
                      ),
                      const SizedBox(height: 10),
                      SettingsButton(
                        label: isVi
                            ? (isPrimary
                                ? 'Đẩy lại snapshot sạch từ máy này'
                                : 'Đẩy snapshot sạch (đã khóa trên Máy phụ)')
                            : (isPrimary
                                ? 'Push clean snapshot from this device'
                                : 'Push clean snapshot (locked on Secondary)'),
                        icon: isPrimary
                            ? Icons.cleaning_services_outlined
                            : Icons.lock_outline_rounded,
                        role: SettingsButtonRole.secondary,
                        onPressed: (!isPrimary ||
                                syncState.phase == SyncUiPhase.syncing)
                            ? null
                            : () => _confirmForcePushCleanSnapshot(context),
                      ),
                      if (!isPrimary) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          isVi
                              ? 'Thiết bị này đang là Máy phụ để tránh vô tình ghi đè/xóa giao dịch cũ trên Drive. Chỉ bật Máy chính trên thiết bị giữ dữ liệu gốc đầy đủ.'
                              : 'This device is set to Secondary to prevent accidentally overwriting Drive history. Switch to Primary only on your main device.',
                          style: TextStyle(
                            fontSize: 12,
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ],
                  if (kEnableLegacyCashewSync) ...<Widget>[
                    const SizedBox(height: 12),
                    GoogleAccountLoginButton(
                      isOutlinedButton: false,
                      forceButtonName: 'google-drive'.tr(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SettingGroupCard(
          title: isVi ? 'Vai trò thiết bị đồng bộ' : 'Sync device role',
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SettingsSegmentedTabs<SyncDeviceRole>(
                    selected: _deviceRole,
                    onSelected: _setDeviceRole,
                    items: <({SyncDeviceRole value, String label})>[
                      (
                        value: SyncDeviceRole.primary,
                        label: isVi ? 'Máy chính' : 'Primary',
                      ),
                      (
                        value: SyncDeviceRole.secondary,
                        label: isVi ? 'Máy phụ' : 'Secondary',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isPrimary
                        ? (isVi
                            ? 'Máy chính giữ dữ liệu gốc đầy đủ (điện thoại chính). Có thể đẩy snapshot sạch lên Drive sau khi xác nhận đối chiếu.'
                            : 'Primary holds the authoritative dataset (main phone). Can push a clean snapshot to Drive after comparison check.')
                        : (isVi
                            ? 'Máy phụ (ví dụ máy tính bảng) chỉ đồng bộ hai chiều dạng delta op, không thể xóa hàng loạt lịch sử trên Drive.'
                            : 'Secondary (e.g. tablet) only performs safe two-way delta sync and cannot bulk-delete Drive history.'),
                    style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_comparisonReport != null || _compareError != null) ...<Widget>[
          const SizedBox(height: 16),
          SettingGroupCard(
            title: isVi
                ? 'Đối chiếu: Máy này vs Google Drive'
                : 'Comparison: Local vs Google Drive',
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: _compareError != null
                    ? Text(
                        _compareError!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      )
                    : _buildComparisonTable(context, _comparisonReport!, isVi),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildComparisonTable(
    BuildContext context,
    SyncComparisonReport report,
    bool isVi,
  ) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Color errorColor = Theme.of(context).colorScheme.error;

    Widget row(String label, int localVal, int remoteVal) {
      final bool behind = localVal < remoteVal;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: t.textPrimary),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                '$localVal',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: behind ? errorColor : t.textPrimary,
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                '$remoteVal',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                isVi ? 'Loại dữ liệu' : 'Entity',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                isVi ? 'Máy này' : 'Local',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                'Drive',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const Divider(height: 12),
        row(isVi ? 'Ví / Tài khoản' : 'Wallets', report.local.wallets,
            report.remote.wallets),
        row(isVi ? 'Giao dịch' : 'Transactions', report.local.transactions,
            report.remote.transactions),
        row(isVi ? 'Khoản vay / Mục tiêu' : 'Loans / Goals',
            report.local.objectives, report.remote.objectives),
        row(isVi ? 'Lệnh chứng khoán' : 'Stock trades',
            report.local.stockTrades, report.remote.stockTrades),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'File changelog đang chờ trên Drive: ${report.changelogFilesCount}'
              : 'Pending changelog files on Drive: ${report.changelogFilesCount}',
          style: TextStyle(fontSize: 12, color: t.textSecondary),
        ),
        if (report.transactionsMissingLocally > 0) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            isVi
                ? 'Cảnh báo: Máy này đang thiếu ${report.transactionsMissingLocally} giao dịch so với Drive. Hãy bấm "Đồng bộ ngay" để kéo đủ dữ liệu trước.'
                : 'Warning: This device is missing ${report.transactionsMissingLocally} transactions compared to Drive. Tap "Sync now" first.',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: errorColor,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _confirmForcePushCleanSnapshot(BuildContext context) async {
    final bool isVi = isVietnameseLocale(context);
    if (_deviceRole != SyncDeviceRole.primary) return;

    // Always compare local vs Drive counts before allowing a destructive push.
    await _runComparison();
    if (!mounted) return;
    final SyncComparisonReport? report = _comparisonReport;
    final int missingTx = report?.transactionsMissingLocally ?? 0;
    final bool hasRisk = report != null && report.isLocalBehindRemote;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final Color errorColor = Theme.of(dialogContext).colorScheme.error;
        return AlertDialog(
          title: Text(
            hasRisk
                ? (isVi
                    ? 'Cảnh báo: Máy này đang ít dữ liệu hơn Drive!'
                    : 'Warning: Local has fewer items than Drive!')
                : (isVi
                    ? 'Đẩy lại snapshot sạch?'
                    : 'Push clean snapshot?'),
            style: hasRisk ? TextStyle(color: errorColor) : null,
          ),
          content: Text(
            hasRisk
                ? (isVi
                    ? 'Máy này có ${report.local.transactions} giao dịch trong khi Drive có ${report.remote.transactions} giao dịch (thiếu $missingTx).\n\nNếu tiếp tục, $missingTx giao dịch cũ trên Drive sẽ bị đánh dấu XÓA (tombstone) và lan sang tất cả thiết bị khác!\n\nBạn có chắc chắn muốn ghi đè không?'
                    : 'This device has ${report.local.transactions} transactions while Drive has ${report.remote.transactions} ($missingTx missing).\n\nContinuing will mark $missingTx transactions on Drive as DELETED across all devices!\n\nAre you sure you want to overwrite Drive?')
                : (isVi
                    ? 'Toàn bộ dữ liệu hiện tại trên thiết bị này sẽ trở thành bản gốc mới trên Google Drive, đồng thời dọn sạch các file changelog cũ. Các thiết bị khác sẽ tự động bỏ các mục ma khi đồng bộ lại.'
                    : 'All current data on this device will replace the baseline snapshot on Google Drive and clear old changelog files. Other devices will remove stale ghost items on their next sync.'),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isVi ? 'Hủy' : 'Cancel'),
            ),
            FilledButton(
              style: hasRisk
                  ? FilledButton.styleFrom(backgroundColor: errorColor)
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                hasRisk
                    ? (isVi ? 'Vẫn ghi đè (nguy hiểm)' : 'Overwrite anyway')
                    : (isVi ? 'Đẩy lại ngay' : 'Push now'),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(syncControllerProvider.notifier)
        .forcePushCleanSnapshot(isVietnamese: isVi);
    if (mounted) {
      await _runComparison();
    }
  }

  Widget _buildBackupTab(BuildContext context) {
    return SettingGroupCard(
      title: 'settings_v3.data.tab_backup'.tr(),
      children: const <Widget>[
        ExportDB(),
        ImportDB(),
      ],
    );
  }

  Widget _buildTransferTab(BuildContext context) {
    final int activeAiCount =
        AiProviderConfig.activeSlots(sharedPreferences).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SettingGroupCard(
          title: 'settings_v3.data.tab_transfer'.tr(),
          children: const <Widget>[
            ExportCSV(),
            ImportCSV(),
          ],
        ),
        const SizedBox(height: 16),
        SettingGroupCard(
          children: <Widget>[
            SettingRow.nav(
              title: 'settings_v3.hub.ai_assistant'.tr(),
              description: 'settings_v3.data.ai_shortcut_desc'.tr(),
              icon: Icons.auto_awesome_outlined,
              valueText: activeAiCount > 0
                  ? 'settings_v3.status.api_keys_count'
                      .tr(args: <String>['$activeAiCount'])
                  : 'settings_v3.status.local_mode'.tr(),
              onTap: () {
                Navigator.of(context).push(
                  ProPageRoute<void>(
                    builder: (_) => const AiAssistantHubPage(),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Hub 4: Multi-provider AI Assistant (100% localized, single home for all AI
/// configuration: enable toggle, up to 3 API slots, add/edit/test/delete).
class AiAssistantHubPage extends StatefulWidget {
  const AiAssistantHubPage({
    super.key,
    this.highlightSettingId,
  });

  final String? highlightSettingId;

  @override
  State<AiAssistantHubPage> createState() => _AiAssistantHubPageState();
}

class _AiAssistantHubPageState extends State<AiAssistantHubPage> {
  late bool _aiEnabled = AiProviderConfig.isAiEnabled(sharedPreferences);
  late List<AiApiSlot> _slots =
      List<AiApiSlot>.from(AiProviderConfig.loadSlots(sharedPreferences));

  bool _showForm = false;
  String? _editingSlotId;
  AiProviderType _selectedProvider = AiProviderType.gemini;
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _baseUrlController = TextEditingController();

  String _statusMessage = '';
  bool _statusIsError = false;
  final Set<String> _testingIds = <String>{};
  final Set<String> _checkingQuotaIds = <String>{};
  final Map<String, AiQuotaSnapshot> _quotaBySlotId =
      <String, AiQuotaSnapshot>{};

  @override
  void initState() {
    super.initState();
    _showForm = _slots.isEmpty;
    if (_slots.isNotEmpty) {
      _selectedProvider = _suggestNextProvider();
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    _labelController.dispose();
    _modelController.dispose();
    _baseUrlController.dispose();
    super.dispose();
  }

  AiProviderType _suggestNextProvider() {
    final Set<AiProviderType> used =
        _slots.map((AiApiSlot s) => s.provider).toSet();
    for (final AiProviderType p in const <AiProviderType>[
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
    _slots = List<AiApiSlot>.from(AiProviderConfig.loadSlots(sharedPreferences));
  }

  void _openAddForm() {
    if (_slots.length >= kMaxAiApiSlots) {
      setState(() {
        _statusMessage = 'settings_v3.ai.err_max_slots'.tr();
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _editingSlotId = null;
      _selectedProvider = _suggestNextProvider();
      _keyController.clear();
      _labelController.clear();
      _modelController.clear();
      _baseUrlController.clear();
      _showForm = true;
      _statusMessage = '';
      _statusIsError = false;
    });
  }

  void _openEditForm(AiApiSlot slot) {
    setState(() {
      _editingSlotId = slot.id;
      _selectedProvider = slot.provider;
      _keyController.text = slot.apiKey;
      _labelController.text = slot.label;
      _modelController.text = slot.model;
      _baseUrlController.text = slot.baseUrl;
      _showForm = true;
      _statusMessage = '';
      _statusIsError = false;
    });
  }

  Future<void> _saveSlot() async {
    final String key = _keyController.text.trim();
    final String baseUrl = _baseUrlController.text.trim();
    if (key.isEmpty) {
      setState(() {
        _statusMessage = 'settings_v3.ai.err_key_empty'.tr();
        _statusIsError = true;
      });
      return;
    }
    if (_selectedProvider == AiProviderType.custom && baseUrl.isEmpty) {
      setState(() {
        _statusMessage = 'settings_v3.ai.err_base_url'.tr();
        _statusIsError = true;
      });
      return;
    }

    final AiApiSlot slot = AiApiSlot(
      id: _editingSlotId ??
          'ai_${DateTime.now().microsecondsSinceEpoch}_${_selectedProvider.id}',
      provider: _selectedProvider,
      apiKey: key,
      model: _modelController.text.trim(),
      baseUrl: baseUrl,
      label: _labelController.text.trim(),
      enabled: true,
    );

    final bool ok = await AiProviderConfig.upsertSlot(sharedPreferences, slot);
    if (!ok) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'settings_v3.ai.err_max_slots'.tr();
        _statusIsError = true;
      });
      return;
    }
    await AiProviderConfig.setAiEnabled(sharedPreferences, true);
    if (!mounted) return;
    setState(() {
      _aiEnabled = true;
      _reloadSlots();
      _showForm = false;
      _editingSlotId = null;
      _keyController.clear();
      _labelController.clear();
      _modelController.clear();
      _baseUrlController.clear();
      _statusMessage = 'settings_v3.ai.msg_saved'.tr(args: <String>[
        slot.effectiveLabel,
        AiProviderConfig.maskApiKey(slot.apiKey),
      ]);
      _statusIsError = false;
    });
  }

  Future<void> _testSlot(AiApiSlot slot) async {
    if (_testingIds.contains(slot.id)) return;
    setState(() {
      _testingIds.add(slot.id);
      _statusMessage =
          'settings_v3.ai.msg_testing'.tr(args: <String>[slot.effectiveLabel]);
      _statusIsError = false;
    });
    final res = await MultiAiClient(slots: <AiApiSlot>[slot], usagePrefs: sharedPreferences).testSlot(slot);
    if (res.ok &&
        res.usedAutoFallback &&
        res.model != null &&
        res.model!.isNotEmpty &&
        slot.model.trim().isNotEmpty &&
        res.model != slot.model.trim()) {
      await AiProviderConfig.upsertSlot(
        sharedPreferences,
        slot.copyWith(model: res.model!),
      );
    }
    if (!mounted) return;
    setState(() {
      _testingIds.remove(slot.id);
      if (res.ok && res.usedAutoFallback) _reloadSlots();
      _statusMessage = res.message;
      _statusIsError = !res.ok;
    });
  }

  Future<void> _checkSlotQuota(AiApiSlot slot) async {
    if (_checkingQuotaIds.contains(slot.id)) return;
    setState(() => _checkingQuotaIds.add(slot.id));
    final snap = await const AiQuotaService()
        .checkSlotQuota(slot, prefs: sharedPreferences);
    if (!mounted) return;
    setState(() {
      _checkingQuotaIds.remove(slot.id);
      _quotaBySlotId[slot.id] = snap;
    });
  }

  Future<void> _toggleSlot(AiApiSlot slot, bool enabled) async {
    await AiProviderConfig.upsertSlot(
      sharedPreferences,
      slot.copyWith(enabled: enabled),
    );
    if (mounted) setState(_reloadSlots);
  }

  Future<void> _deleteSlot(AiApiSlot slot) async {
    await AiProviderConfig.removeSlot(sharedPreferences, slot.id);
    if (!mounted) return;
    setState(() {
      _reloadSlots();
      if (_editingSlotId == slot.id) {
        _editingSlotId = null;
        _showForm = _slots.isEmpty;
      }
      _statusMessage =
          'settings_v3.ai.msg_deleted'.tr(args: <String>[slot.effectiveLabel]);
      _statusIsError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final int activeCount = _aiEnabled
        ? _slots.where((AiApiSlot s) => s.enabled && s.isConfigured).length
        : 0;

    final bool isVi = isVietnameseLocale(context);
    return SettingsScaffold(
      title: 'settings_v3.hub.ai_assistant'.tr(),
      children: <Widget>[
        FeatureAmbientBanner(
          title: isVi ? 'Trợ lý AI & Giọng nói' : 'AI & Offline Voice',
          subtitle: activeCount > 0
              ? (isVi
                  ? 'Đang bật $activeCount kết nối AI cho hóa đơn và giọng nói.'
                  : '$activeCount active AI slot(s) ready for receipts and voice.')
              : (isVi
                  ? 'Thêm API key của bạn để quét hóa đơn & phân tích nâng cao.'
                  : 'Add your own API key to enable advanced receipt & voice parsing.'),
          trailing: SettingStatusChip(
            label: activeCount > 0
                ? (isVi ? '$activeCount hoạt động' : '$activeCount active')
                : (isVi ? 'Chưa cấu hình' : 'Not set'),
            tone: activeCount > 0
                ? SettingChipTone.healthy
                : SettingChipTone.neutral,
          ),
        ),
        const SizedBox(height: 16),
        SettingGroupCard(
          children: <Widget>[
            SettingRow.toggle(
              title: 'settings_v3.ai.enable_title'.tr(),
              description: _slots.isEmpty
                  ? 'settings_v3.ai.enable_desc_empty'.tr()
                  : 'settings_v3.ai.enable_desc_active'.tr(args: <String>[
                      '$activeCount',
                      '${_slots.length}',
                    ]),
              infoBody: 'settings_v3.ai.subtitle'.tr(),
              icon: Icons.auto_awesome_outlined,
              value: _aiEnabled,
              highlighted:
                  widget.highlightSettingId == 'ai.multi_provider_config',
              onChanged: (bool val) async {
                await AiProviderConfig.setAiEnabled(sharedPreferences, val);
                if (!mounted) return;
                setState(() {
                  _aiEnabled = val;
                  _statusMessage = val
                      ? 'settings_v3.ai.msg_enabled'.tr()
                      : 'settings_v3.ai.msg_disabled'.tr();
                  _statusIsError = false;
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder<AiCopilotRuntimeState>(
          valueListenable: AiCopilotRuntime.instance.state,
          builder: (context, copilotState, _) {
            if (!copilotState.isTabVisible) {
              return SettingGroupCard(
                children: <Widget>[
                  SettingRow.nav(
                    title: isVi
                        ? 'Plugin AI Copilot (Tùy chọn)'
                        : 'AI Copilot Plugin (Optional)',
                    description: isVi
                        ? 'Cài đặt từ Kho Plugin để mở Bản tin sáng/tối, kiểm toán & hỏi đáp'
                        : 'Install from Plugin Store for Daily Brief, audit & Q&A',
                    icon: Icons.extension_outlined,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PluginsHubPage(),
                      ),
                    ),
                  ),
                ],
              );
            }
            return SettingGroupCard(
              title: 'AI Copilot',
              children: <Widget>[
                SettingRow.nav(
                  title: isVi ? 'Mở AI Copilot' : 'Open AI Copilot',
                  description: isVi
                      ? 'Bản tin ngày, hỏi đáp đa tác tử, kiểm toán & tối ưu'
                      : 'Daily Brief, multi-agent Q&A, audit & optimization',
                  icon: Icons.auto_awesome_outlined,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const AiCopilotHubPage(showBackButton: true),
                    ),
                  ),
                ),
                SettingRow.nav(
                  title: isVi
                      ? 'Hồ sơ, Lịch trình & Quyền riêng tư'
                      : 'Profile, Schedule & Privacy',
                  description: AiCopilotSyncPolicy.isDeltaSyncEnabled
                      ? (isVi ? 'Delta Sync: Bật' : 'Delta Sync: On')
                      : (isVi ? 'Delta Sync: Tắt' : 'Delta Sync: Off'),
                  icon: Icons.tune_rounded,
                  onTap: () => AiProfileAndScheduleSheet.show(context),
                ),
                SettingRow.nav(
                  title: isVi
                      ? 'Xuất dữ liệu cho AI'
                      : 'Export AI Context Pack',
                  description: isVi
                      ? 'Markdown / JSON gọn để dán vào AI cá nhân'
                      : 'Clean Markdown / JSON bundle for personal AI tools',
                  icon: Icons.file_upload_outlined,
                  onTap: () => AiContextExportService.showExportSheet(
                    context,
                    db: database,
                  ),
                ),
                SettingRow.nav(
                  title: isVi
                      ? 'Kết nối AI bên ngoài (MCP)'
                      : 'External AI (MCP)',
                  description: 'Claude · Cursor · Antigravity · Gemini CLI',
                  icon: Icons.hub_outlined,
                  highlighted: widget.highlightSettingId == 'ai.mcp_connect',
                  onTap: () {
                    HapticService.instance.play(Haptic.tap);
                    Navigator.of(context).push(
                      ProPageRoute<void>(
                        builder: (_) => const McpConnectPage(),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
        if (_statusMessage.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          t.buildCardSurface(
            radius: t.smallRadius,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            borderColorOverride:
                (_statusIsError ? t.danger : t.healthy).withOpacity(0.45),
            child: Text(
              _statusMessage,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _statusIsError ? t.danger : t.healthy,
              ),
            ),
          ),
        ],
        if (_slots.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          SettingGroupCard(
            title: 'settings_v3.ai.slots_header'
                .tr(args: <String>['${_slots.length}']),
            footer: (_slots.length < kMaxAiApiSlots && !_showForm)
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SettingsButton(
                      label: 'settings_v3.ai.add_btn'.tr(),
                      icon: Icons.add_rounded,
                      role: SettingsButtonRole.text,
                      onPressed: _openAddForm,
                    ),
                  )
                : null,
            children: <Widget>[
              for (final AiApiSlot slot in _slots)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  slot.effectiveLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: t.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${slot.provider.displayName} · ${AiProviderConfig.maskApiKey(slot.apiKey)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: t.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DetentSwitch(
                            value: slot.enabled,
                            onChanged: (bool v) => _toggleSlot(slot, v),
                            semanticsLabel: slot.effectiveLabel,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          SettingsButton(
                            label: 'settings_v3.ai.test_btn'.tr(),
                            icon: Icons.bolt_rounded,
                            role: SettingsButtonRole.secondary,
                            isBusy: _testingIds.contains(slot.id),
                            onPressed: () => _testSlot(slot),
                          ),
                          SettingsButton(
                            label: isVi ? 'Hạn mức' : 'Quota',
                            icon: Icons.speed_rounded,
                            role: SettingsButtonRole.secondary,
                            isBusy: _checkingQuotaIds.contains(slot.id),
                            onPressed: () => _checkSlotQuota(slot),
                          ),
                          SettingsButton(
                            label: 'edit'.tr(),
                            icon: Icons.edit_outlined,
                            role: SettingsButtonRole.text,
                            onPressed: () => _openEditForm(slot),
                          ),
                          SettingsButton(
                            label: 'delete'.tr(),
                            icon: Icons.delete_outline_rounded,
                            role: SettingsButtonRole.text,
                            isDestructive: true,
                            onPressed: () => _deleteSlot(slot),
                          ),
                        ],
                      ),
                      if (_quotaBySlotId[slot.id] != null) ...<Widget>[
                        const SizedBox(height: 10),
                        _buildQuotaCard(
                          context,
                          t,
                          _quotaBySlotId[slot.id]!,
                          isVi,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (_showForm) ...<Widget>[
          const SizedBox(height: 16),
          SettingGroupCard(
            title: _editingSlotId != null
                ? 'settings_v3.ai.edit_title'.tr()
                : 'settings_v3.ai.add_title'
                    .tr(args: <String>['${_slots.length + 1}']),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final AiProviderType p in AiProviderType.values)
                          ChoiceChip(
                            label: Text(
                              p.displayName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _selectedProvider == p
                                    ? t.primaryButtonFg
                                    : t.textPrimary,
                              ),
                            ),
                            selected: _selectedProvider == p,
                            selectedColor: t.primaryButtonBg,
                            backgroundColor: t.surfaceElevated,
                            side: BorderSide(color: t.borderSubtle),
                            onSelected: (_) =>
                                setState(() => _selectedProvider = p),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _TokenTextField(
                      controller: _keyController,
                      label:
                          'API Key ${_selectedProvider.displayName} (${_selectedProvider.keyHint})',
                      obscureText: true,
                      onChanged: (String val) {
                        final AiProviderType? guessed =
                            AiProviderConfig.guessProviderFromKey(val);
                        if (guessed != null &&
                            guessed != _selectedProvider &&
                            _editingSlotId == null) {
                          setState(() => _selectedProvider = guessed);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    _TokenTextField(
                      controller: _labelController,
                      label: 'settings_v3.ai.label_hint'.tr(),
                    ),
                    const SizedBox(height: 10),
                    _TokenTextField(
                      controller: _modelController,
                      label: 'settings_v3.ai.model_hint'.tr(
                        args: <String>[_selectedProvider.defaultTextModel],
                      ),
                    ),
                    if (_selectedProvider == AiProviderType.custom) ...<Widget>[
                      const SizedBox(height: 10),
                      _TokenTextField(
                        controller: _baseUrlController,
                        label: 'settings_v3.ai.base_url_hint'.tr(),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        if (_slots.isNotEmpty) ...<Widget>[
                          SettingsButton(
                            label: 'cancel'.tr(),
                            role: SettingsButtonRole.text,
                            onPressed: () {
                              setState(() {
                                _showForm = false;
                                _editingSlotId = null;
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                        ],
                        SettingsButton(
                          label: 'settings_v3.ai.save_btn'.tr(),
                          icon: Icons.check_rounded,
                          role: SettingsButtonRole.primary,
                          onPressed: _saveSlot,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        SettingGroupCard(
          title: 'voice.section_title'.tr(),
          children: const <Widget>[
            Padding(
              padding: EdgeInsets.all(16),
              child: VoiceSettingsSection(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuotaCard(
    BuildContext context,
    SettingsVisualTokens t,
    AiQuotaSnapshot snap,
    bool isVi,
  ) {
    final String chipLabel;
    final SettingChipTone chipTone;
    switch (snap.status) {
      case AiQuotaStatus.ok:
        chipLabel = isVi ? 'Còn hạn mức' : 'Healthy';
        chipTone = SettingChipTone.healthy;
        break;
      case AiQuotaStatus.rateLimited:
        chipLabel = isVi ? 'Chạm giới hạn' : 'Rate limited';
        chipTone = SettingChipTone.warning;
        break;
      case AiQuotaStatus.quotaExceeded:
        chipLabel = isVi ? 'Hết hạn mức' : 'Quota exceeded';
        chipTone = SettingChipTone.danger;
        break;
      case AiQuotaStatus.authError:
        chipLabel = isVi ? 'Key lỗi' : 'Auth error';
        chipTone = SettingChipTone.danger;
        break;
      case AiQuotaStatus.demoMode:
        chipLabel = 'Demo';
        chipTone = SettingChipTone.neutral;
        break;
      case AiQuotaStatus.error:
        chipLabel = isVi ? 'Không rõ' : 'Error';
        chipTone = SettingChipTone.warning;
        break;
    }

    final timeStr =
        '${snap.checkedAt.hour.toString().padLeft(2, '0')}:${snap.checkedAt.minute.toString().padLeft(2, '0')}';

    Widget progressRow(String label, int rem, int limit, String? reset) {
      final double ratio =
          limit > 0 ? (rem / limit).clamp(0.0, 1.0) : 0.0;
      final Color barColor = ratio < 0.15
          ? t.danger
          : (ratio < 0.35 ? t.warning : t.healthy);
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: t.textSecondary),
                ),
                Text(
                  reset != null
                      ? '$rem / $limit ($reset)'
                      : '$rem / $limit',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                backgroundColor: t.borderSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SettingStatusChip(label: chipLabel, tone: chipTone),
              const SizedBox(width: 8),
              if (snap.modelUsed != null && snap.modelUsed!.isNotEmpty)
                Expanded(
                  child: Text(
                    snap.modelUsed!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: t.textSecondary),
                  ),
                )
              else
                const Spacer(),
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 11.5,
                  color: t.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            snap.summaryMessage,
            style: TextStyle(fontSize: 12.5, color: t.textPrimary),
          ),
          if (snap.creditLimitUsd != null && snap.creditLimitUsd! > 0) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ((snap.creditRemainingUsd ?? 0) / snap.creditLimitUsd!)
                    .clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: t.borderSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(
                  (snap.creditRemainingUsd ?? 0) <= 0 ? t.danger : t.healthy,
                ),
              ),
            ),
          ],
          if (snap.requestsLimit != null && snap.requestsRemaining != null)
            progressRow(
              isVi ? 'Requests còn' : 'Requests left',
              snap.requestsRemaining!,
              snap.requestsLimit!,
              snap.requestsReset,
            ),
          if (snap.tokensLimit != null && snap.tokensRemaining != null)
            progressRow(
              isVi ? 'Tokens còn' : 'Tokens left',
              snap.tokensRemaining!,
              snap.tokensLimit!,
              snap.tokensReset,
            ),
          if (snap.retryAfter != null) ...[
            const SizedBox(height: 6),
            Text(
              isVi
                  ? 'Thử lại sau: ${snap.retryAfter}'
                  : 'Retry after: ${snap.retryAfter}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: t.warning,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            isVi
                ? 'EZWallet hôm nay: ${snap.localTodayRequests} lượt · ${snap.localTodayTokens} token'
                : 'EZWallet today: ${snap.localTodayRequests} req · ${snap.localTodayTokens} tokens',
            style: TextStyle(
              fontSize: 11.5,
              color: t.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _TokenTextField extends StatelessWidget {
  const _TokenTextField({
    required this.controller,
    required this.label,
    this.obscureText = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final bool obscureText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    return TextField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
      style: TextStyle(fontSize: 14, color: t.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: 13, color: t.textSecondary),
        filled: true,
        fillColor: t.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

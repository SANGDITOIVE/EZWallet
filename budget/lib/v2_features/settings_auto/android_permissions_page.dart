import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../struct/databaseGlobal.dart';
import '../../v2_core/ai/ai_provider_config.dart';
import '../../v2_core/auth/auth_service.dart';
import '../../widgets/openBottomSheet.dart';
import '../import/smart_import_preview_sheet.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/update/in_app_update_controller.dart';
import '../../v2_core/update/in_app_update_dialog.dart';
import '../../v2_core/update/in_app_update_models.dart';
import '../../v2_core/voice/voice_model_manager.dart';
import '../../v2_data/parsers/native_queue_bridge.dart';
import '../../v2_data/sync/delta_sync_engine.dart';
import '../inbox_swipe/inbox_swipe_controller.dart';

class AndroidPermissionStatusesController
    extends StateNotifier<AndroidPermissionStatuses> {
  AndroidPermissionStatusesController()
      : super(const AndroidPermissionStatuses());

  Future<AndroidPermissionStatuses> refresh() async {
    final next = await NativeQueueBridge.fetchAndroidPermissionStatuses();
    if (mounted) {
      state = next;
    }
    return next;
  }

  void setForTest(AndroidPermissionStatuses statuses) {
    state = statuses;
  }
}

final androidPermissionStatusesProvider = StateNotifierProvider<
    AndroidPermissionStatusesController, AndroidPermissionStatuses>((ref) {
  return AndroidPermissionStatusesController();
});

/// Unified 0-Token automation permissions & Google Drive Delta Sync settings view.
class AndroidPermissionsAndSyncPage extends ConsumerStatefulWidget {
  final bool embeddedInCashew;

  const AndroidPermissionsAndSyncPage({
    super.key,
    this.embeddedInCashew = false,
  });

  @override
  ConsumerState<AndroidPermissionsAndSyncPage> createState() =>
      _AndroidPermissionsAndSyncPageState();
}

class _AndroidPermissionsAndSyncPageState
    extends ConsumerState<AndroidPermissionsAndSyncPage>
    with WidgetsBindingObserver {
  String? _simFeedback;
  bool _checkingPermissions = false;
  bool _voiceAutoApprove = false;
  VoiceLanguage _voiceDefaultLang = VoiceLanguage.vi;
  int _voiceCacheBytes = 0;
  bool _clearingVoiceCache = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() async {
      await _refreshPermissions();
      await _loadVoiceSettings();
      if (mounted) {
        await ref.read(inAppUpdateControllerProvider.notifier).initialize();
      }
    });
  }

  Future<void> _loadVoiceSettings() async {
    final autoApprove =
        await VoiceModelManager.instance.getOfflineAutoApprove();
    final defaultLang = await VoiceModelManager.instance.getDefaultLanguage();
    final cacheBytes =
        await VoiceModelManager.instance.getTotalCacheSizeBytes();
    if (!mounted) return;
    setState(() {
      _voiceAutoApprove = autoApprove;
      _voiceDefaultLang = defaultLang;
      _voiceCacheBytes = cacheBytes;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
      ref
          .read(inAppUpdateControllerProvider.notifier)
          .syncPermissionStateOnResume();
    }
  }

  Future<void> _refreshPermissions() async {
    if (_checkingPermissions || !mounted) return;
    setState(() => _checkingPermissions = true);
    try {
      await ref.read(androidPermissionStatusesProvider.notifier).refresh();
    } finally {
      if (mounted) {
        setState(() => _checkingPermissions = false);
      }
    }
  }

  Future<void> _simulateTestNotifications() async {
    final db = ref.read(v2DatabaseProvider);
    if (db == null) return;
    final bridge = NativeQueueBridge(db, prefs: sharedPreferences);
    final now = DateTime.now();
    var inserted = 0;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.vnpay.bidv',
        title: 'BIDV SmartBanking',
        body:
            'TK 123456789012 thay doi -500,000 VND. ND: Chuyen tien sang MoMo. SD: 4,200,000 VND',
        postedAt: now,
      );
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Bạn đã nhận được +500.000đ từ BIDV',
        postedAt: now.add(const Duration(seconds: 25)),
      );
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        body: 'SD TK 001122334455 -55,000 VND tai HIGHLANDS COFFEE',
        postedAt: now.add(const Duration(seconds: 40)),
      );
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.VCB',
        title: 'VCB OTP',
        body: 'Ma xac thuc OTP cua quy khach la 482910. Khong chia se ma nay.',
        postedAt: now.add(const Duration(seconds: 45)),
      );
      inserted = await bridge.drainNativeQueueIntoPending();
    } else {
      inserted = await bridge.ingestItems([
        NativeQueuedItem(
          queueId: 'sim_bidv_${now.millisecondsSinceEpoch}',
          packageName: 'com.vnpay.bidv',
          title: 'BIDV SmartBanking',
          sanitizedBody:
              'TK ****9012 thay doi -500,000 VND. ND: Chuyen tien sang MoMo. SD: 4,200,000 VND',
          postedAt: now,
        ),
        NativeQueuedItem(
          queueId: 'sim_momo_${now.millisecondsSinceEpoch}',
          packageName: 'com.mservice.momotransfer',
          title: 'MoMo',
          sanitizedBody: 'Bạn đã nhận được +500.000đ từ BIDV',
          postedAt: now.add(const Duration(seconds: 25)),
        ),
        NativeQueuedItem(
          queueId: 'sim_highlands_${now.millisecondsSinceEpoch}',
          packageName: 'com.VCB',
          title: 'VCB Digibank',
          sanitizedBody: 'SD TK ****4455 -55,000 VND tai HIGHLANDS COFFEE',
          postedAt: now.add(const Duration(seconds: 40)),
        ),
        NativeQueuedItem(
          queueId: 'sim_otp_${now.millisecondsSinceEpoch}',
          packageName: 'com.VCB',
          title: 'VCB OTP',
          sanitizedBody:
              'Ma xac thuc OTP cua quy khach la 482910. Khong chia se ma nay.',
          postedAt: now.add(const Duration(seconds: 45)),
        ),
      ]);
    }

    await ref.read(inboxSwipeControllerProvider.notifier).refresh();
    if (mounted) {
      setState(() {
        _simFeedback = 'v2.auto.sim_feedback'.tr(args: ['$inserted']);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final statuses = ref.watch(androidPermissionStatusesProvider);
    final updateState = ref.watch(inAppUpdateControllerProvider);
    final c = context.v2Colors;

    final items = <Widget>[
      if (!widget.embeddedInCashew) ...[
        Text(
          'v2.auto.page_title'.tr(),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
      ],
      _ReadinessBanner(statuses: statuses),
      const SizedBox(height: 12),
      _SectionCard(
        title: 'v2.auto.android_permissions_title'.tr(),
        statusChip: kIsWeb
            ? _StatusChip(
                label: 'v2.auto.web_pwa_badge'.tr(),
                color: c.transfer,
                icon: Icons.laptop_mac_rounded,
              )
            : _StatusChip(
                label: statuses.isCoreReady
                    ? 'v2.auto.status_complete'
                        .tr(args: ['${statuses.grantedCoreCount}'])
                    : 'v2.auto.status_missing'
                        .tr(args: ['${statuses.grantedCoreCount}']),
                color: statuses.isCoreReady ? c.income : c.warning,
                icon: statuses.isCoreReady
                    ? Icons.verified_rounded
                    : Icons.warning_amber_rounded,
              ),
        subtitle: kIsWeb
            ? 'v2.auto.android_permissions_web_desc'.tr()
            : 'v2.auto.android_permissions_desc'.tr(),
        actions: !kIsWeb
            ? [
                OutlinedButton.icon(
                  onPressed: _checkingPermissions ? null : _refreshPermissions,
                  icon: _checkingPermissions
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(_checkingPermissions
                      ? 'v2.auto.checking'.tr()
                      : 'v2.auto.recheck'.tr()),
                ),
              ]
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            _PermissionRowCard(
              icon: Icons.notifications_active_outlined,
              title: 'v2.auto.notif_access_title'.tr(),
              statusLabel: kIsWeb
                  ? 'v2.auto.android_only'.tr()
                  : (statuses.notificationListenerEnabled
                      ? 'v2.auto.granted'.tr()
                      : 'v2.auto.not_granted'.tr()),
              granted: !kIsWeb && statuses.notificationListenerEnabled,
              neutral: kIsWeb,
              description: statuses.notificationListenerEnabled
                  ? 'v2.auto.notif_access_granted_desc'.tr()
                  : 'v2.auto.notif_access_missing_desc'.tr(),
              actions: !kIsWeb
                  ? [
                      FilledButton.tonal(
                        onPressed: NativeQueueBridge
                            .openNotificationListenerSettingsStatic,
                        child: Text(statuses.notificationListenerEnabled
                            ? 'v2.auto.review_permission'.tr()
                            : 'v2.auto.open_notif_settings'.tr()),
                      ),
                      OutlinedButton(
                        onPressed:
                            NativeQueueBridge.openAppDetailsSettingsStatic,
                        child: Text('v2.auto.open_app_info'.tr()),
                      ),
                    ]
                  : const [],
            ),
            const SizedBox(height: 10),
            _PermissionRowCard(
              icon: Icons.battery_charging_full_rounded,
              title: 'v2.auto.battery_title'.tr(),
              statusLabel: kIsWeb
                  ? 'v2.auto.not_needed'.tr()
                  : (statuses.ignoringBatteryOptimizations
                      ? 'v2.auto.unrestricted'.tr()
                      : 'v2.auto.optimized'.tr()),
              granted: kIsWeb || statuses.ignoringBatteryOptimizations,
              neutral: kIsWeb,
              description: statuses.ignoringBatteryOptimizations
                  ? 'v2.auto.battery_granted_desc'.tr()
                  : 'v2.auto.battery_missing_desc'.tr(),
              actions: !kIsWeb
                  ? [
                      FilledButton.tonal(
                        onPressed: NativeQueueBridge
                            .openBatteryOptimizationSettingsStatic,
                        child: Text(statuses.ignoringBatteryOptimizations
                            ? 'v2.auto.battery_settings'.tr()
                            : 'v2.auto.disable_battery_opt'.tr()),
                      ),
                      OutlinedButton(
                        onPressed:
                            NativeQueueBridge.openAppDetailsSettingsStatic,
                        child: Text('v2.auto.open_app_info'.tr()),
                      ),
                    ]
                  : const [],
            ),
            if (!kIsWeb) ...[
              const SizedBox(height: 10),
              _PermissionRowCard(
                icon: Icons.notifications_none_rounded,
                title: 'v2.auto.post_notif_title'.tr(),
                statusLabel: statuses.postNotificationsEnabled
                    ? 'v2.auto.enabled'.tr()
                    : 'v2.auto.disabled'.tr(),
                granted: statuses.postNotificationsEnabled,
                description: statuses.postNotificationsEnabled
                    ? 'v2.auto.post_notif_enabled_desc'.tr()
                    : 'v2.auto.post_notif_disabled_desc'.tr(),
                actions: [
                  OutlinedButton(
                    onPressed: NativeQueueBridge.openAppDetailsSettingsStatic,
                    child: Text('v2.auto.open_app_info'.tr()),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      _SectionCard(
        title: 'v2.auto.drive_sync_title'.tr(),
        statusChip: _driveStatusChip(context, authState),
        subtitle: authState.isOAuthConfigured
            ? '${'v2.auto.platform_line'.tr(args: [
                authState.platformLabel,
                authState.session?.email.isNotEmpty == true
                    ? 'v2.auto.account_label'
                        .tr(args: [authState.session!.email])
                    : 'v2.auto.status_label'.tr(args: [authState.status.name]),
              ])}'
                '${syncState.message != null ? '\n${syncState.message}' : ''}'
            : 'v2.auto.oauth_not_configured'.tr(),
        actions: [
          if (authState.needsOneTapReauth)
            FilledButton(
              onPressed: () => ref
                  .read(authControllerProvider.notifier)
                  .reauthenticateOneTap(),
              child: Text('v2.auto.reauth_one_tap'.tr()),
            )
          else if (authState.status == AuthStatus.unauthenticated ||
              authState.status == AuthStatus.error)
            FilledButton.tonal(
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signIn(),
              child: Text('v2.auto.sign_in_drive'.tr()),
            )
          else
            OutlinedButton.icon(
              onPressed: syncState.phase == SyncUiPhase.syncing
                  ? null
                  : () => ref
                      .read(syncControllerProvider.notifier)
                      .onPullToRefresh(),
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: Text(syncState.phase == SyncUiPhase.syncing
                  ? 'v2.auto.syncing'.tr()
                  : 'v2.auto.sync_now'.tr()),
            ),
        ],
      ),
      const SizedBox(height: 12),
      _buildInAppUpdateSection(context, updateState),
      const SizedBox(height: 12),
      _buildMultiAiSection(context),
      const SizedBox(height: 12),
      _buildVoiceSection(context),
      const SizedBox(height: 12),
      _SectionCard(
        title: 'v2.auto.sim_title'.tr(),
        subtitle: 'v2.auto.sim_desc'.tr(),
        actions: [
          FilledButton.icon(
            onPressed: _simulateTestNotifications,
            icon: const Icon(Icons.notifications_active_outlined, size: 18),
            label: Text('v2.auto.sim_button'.tr()),
          ),
        ],
        child: _simFeedback != null
            ? Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _simFeedback!,
                  style: TextStyle(
                    color: c.income,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            : null,
      ),
      if (widget.embeddedInCashew) const SizedBox(height: 24),
    ];

    if (widget.embeddedInCashew) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: items,
    );
  }

  Widget _driveStatusChip(BuildContext context, AuthViewState authState) {
    final c = context.v2Colors;
    if (!authState.isOAuthConfigured) {
      return _StatusChip(
        label: 'v2.auto.drive_not_configured'.tr(),
        color: c.textSecondary,
        icon: Icons.cloud_off_rounded,
      );
    }
    if (authState.needsOneTapReauth) {
      return _StatusChip(
        label: 'v2.auto.drive_needs_reauth'.tr(),
        color: c.warning,
        icon: Icons.refresh_rounded,
      );
    }
    if (authState.canSync) {
      return _StatusChip(
        label: 'v2.auto.drive_connected'.tr(),
        color: c.income,
        icon: Icons.cloud_done_rounded,
      );
    }
    return _StatusChip(
      label: 'v2.auto.drive_signed_out'.tr(),
      color: c.textSecondary,
      icon: Icons.cloud_queue_rounded,
    );
  }

  Widget _buildVoiceSection(BuildContext context) {
    final c = context.v2Colors;
    final cacheMb = (_voiceCacheBytes / (1024 * 1024)).toStringAsFixed(1);
    return _SectionCard(
      title: 'Nhập giao dịch giọng nói',
      subtitle:
          'Nhận diện offline trên máy bằng Sherpa-ONNX (Silero VAD + Zipformer/Moonshine), tự kiểm tra bằng AI khi có mạng.',
      actions: [
        OutlinedButton.icon(
          onPressed: (_voiceCacheBytes <= 0 || _clearingVoiceCache)
              ? null
              : () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dlgCtx) => AlertDialog(
                      title: const Text('Xóa model giọng nói?'),
                      content: Text(
                        'Sẽ xóa $cacheMb MB dữ liệu model đã tải. Lần tới giữ nút mic ứng dụng sẽ tải lại.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dlgCtx).pop(false),
                          child: const Text('Hủy'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(dlgCtx).pop(true),
                          child: const Text('Xóa'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true || !mounted) return;
                  setState(() => _clearingVoiceCache = true);
                  try {
                    await VoiceModelManager.instance.clearAllModels();
                    await _loadVoiceSettings();
                  } finally {
                    if (mounted) setState(() => _clearingVoiceCache = false);
                  }
                },
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: Text(
            _clearingVoiceCache
                ? 'Đang xóa...'
                : 'Xóa model đã tải ($cacheMb MB)',
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _voiceAutoApprove,
            onChanged: (val) async {
              setState(() => _voiceAutoApprove = val);
              await VoiceModelManager.instance.setOfflineAutoApprove(val);
            },
            title: const Text('Tự động duyệt giao dịch giọng nói khi có mạng'),
            subtitle: Text(
              _voiceAutoApprove
                  ? 'Khi có mạng, AI tự duyệt và ghi thẳng vào sổ giao dịch.'
                  : 'Khi có mạng, AI chỉ cập nhật thẻ trong Tab Duyệt để bạn duyệt thủ công.',
              style: TextStyle(color: c.textSecondary, fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ngôn ngữ mặc định',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              SegmentedButton<VoiceLanguage>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment<VoiceLanguage>(
                    value: VoiceLanguage.vi,
                    label: Text('VI'),
                  ),
                  ButtonSegment<VoiceLanguage>(
                    value: VoiceLanguage.en,
                    label: Text('EN'),
                  ),
                ],
                selected: {_voiceDefaultLang},
                onSelectionChanged: (sel) async {
                  final next = sel.first;
                  setState(() => _voiceDefaultLang = next);
                  await VoiceModelManager.instance.setDefaultLanguage(next);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMultiAiSection(BuildContext context) {
    final c = context.v2Colors;
    final slots = AiProviderConfig.loadSlots(sharedPreferences);
    final activeCount =
        AiProviderConfig.activeSlots(sharedPreferences).length;

    return _SectionCard(
      title: 'Trợ lý AI đa nhà cung cấp',
      statusChip: _StatusChip(
        label: activeCount > 0
            ? '$activeCount/$kMaxAiApiSlots API bật'
            : '0/$kMaxAiApiSlots API',
        color: activeCount > 0 ? c.income : c.textSecondary,
        icon: activeCount > 0
            ? Icons.auto_awesome_rounded
            : Icons.auto_awesome_outlined,
      ),
      subtitle:
          'Thêm tối đa $kMaxAiApiSlots API của nhiều AI khác nhau (Groq, Gemini, OpenAI, OpenRouter, Claude, Custom). '
          'AI xử lý 80% quét OCR (bill chuyển khoản & mua sắm) và kiểm duyệt 15% khâu cuối thông báo ngân hàng.'
          '${slots.isNotEmpty ? '\nĐã lưu: ${slots.map((s) => s.effectiveLabel).join(', ')}' : ''}',
      actions: [
        FilledButton.tonalIcon(
          onPressed: () {
            openBottomSheet(
              context,
              popupWithKeyboard: true,
              GroqAiSettingsSheet(
                prefs: sharedPreferences,
                onChanged: () {
                  if (mounted) setState(() {});
                },
              ),
            );
          },
          icon: const Icon(Icons.key_rounded, size: 18),
          label: Text(
            slots.isEmpty ? 'Thêm API AI (tối đa 3)' : 'Quản lý API AI',
          ),
        ),
      ],
    );
  }

  Widget _buildInAppUpdateSection(
    BuildContext context,
    InAppUpdateState updateState,
  ) {
    final c = context.v2Colors;
    final updateCtrl = ref.read(inAppUpdateControllerProvider.notifier);
    final isChecking = updateState.phase == UpdatePhase.checking;
    final isBusy = isChecking ||
        updateState.phase == UpdatePhase.downloading ||
        updateState.phase == UpdatePhase.installing;

    final Widget statusChip;
    if (updateState.hasUpdateAvailable) {
      statusChip = _StatusChip(
        label: 'v2.update.chip_available'.tr(),
        color: c.accent,
        icon: Icons.system_update_rounded,
      );
    } else if (updateState.hasManifestUrl) {
      statusChip = _StatusChip(
        label: 'v2.update.chip_ready'.tr(),
        color: c.income,
        icon: Icons.verified_rounded,
      );
    } else {
      statusChip = _StatusChip(
        label: 'v2.update.chip_unavailable'.tr(),
        color: c.textSecondary,
        icon: Icons.link_off_rounded,
      );
    }

    final subtitleBuffer = StringBuffer()
      ..write('v2.update.current_version'
          .tr(args: [updateState.installedVersion.displayLabel]));
    if (updateState.hasManifestUrl) {
      subtitleBuffer.write('\n${'v2.update.official_source_note'.tr()}');
    } else {
      subtitleBuffer.write('\n${'v2.update.no_source_note'.tr()}');
    }
    if (!kIsWeb && !updateState.canInstallPackages) {
      subtitleBuffer.write('\n${'v2.update.install_perm_missing_note'.tr()}');
    }

    final feedbackText = updateState.errorMessage ?? updateState.message;
    final feedbackColor =
        updateState.errorMessage != null ? c.expense : c.income;

    return _SectionCard(
      title: 'v2.update.section_title'.tr(),
      statusChip: statusChip,
      subtitle: subtitleBuffer.toString(),
      actions: [
        FilledButton.tonalIcon(
          onPressed: isBusy
              ? null
              : () async {
                  final hasUpdate =
                      await updateCtrl.checkForUpdates(silent: false);
                  if (hasUpdate && context.mounted) {
                    await showInAppUpdateDialog(context);
                  }
                },
          icon: isChecking
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.system_update_alt_rounded, size: 18),
          label: Text(
            isChecking
                ? 'v2.auto.checking'.tr()
                : (updateState.hasUpdateAvailable
                    ? 'v2.update.view_update'.tr()
                    : 'v2.update.check_updates'.tr()),
          ),
        ),
        if (!kIsWeb && !updateState.canInstallPackages)
          OutlinedButton.icon(
            onPressed: updateCtrl.openInstallPermissionSettings,
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
            label: Text('v2.update.grant_install_perm'.tr()),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: updateState.autoCheckEnabled,
            onChanged: (val) => updateCtrl.setAutoCheckEnabled(val),
            title: Text('v2.update.auto_check_on_launch'.tr()),
          ),
          if (feedbackText != null && feedbackText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                feedbackText,
                style: TextStyle(
                  color: feedbackColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReadinessBanner extends StatelessWidget {
  final AndroidPermissionStatuses statuses;

  const _ReadinessBanner({required this.statuses});

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    if (kIsWeb) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.transfer.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.transfer.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: c.transfer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'v2.auto.web_banner_desc'.tr(),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    final ready = statuses.isCoreReady;
    final tint = ready ? c.income : c.warning;
    final missing = <String>[
      if (!statuses.notificationListenerEnabled)
        'v2.auto.missing_notif_access'.tr(),
      if (!statuses.ignoringBatteryOptimizations)
        'v2.auto.missing_battery_unrestricted'.tr(),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ready ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            color: tint,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ready
                      ? 'v2.auto.banner_ready_title'.tr()
                      : 'v2.auto.banner_incomplete_title'
                          .tr(args: ['${statuses.grantedCoreCount}']),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: tint,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  ready
                      ? 'v2.auto.banner_ready_desc'.tr()
                      : 'v2.auto.banner_incomplete_desc'
                          .tr(args: [missing.join(', ')]),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusChip({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionRowCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String statusLabel;
  final bool granted;
  final bool neutral;
  final String description;
  final List<Widget> actions;

  const _PermissionRowCard({
    required this.icon,
    required this.title,
    required this.statusLabel,
    required this.granted,
    required this.description,
    required this.actions,
    this.neutral = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final chipColor = neutral ? c.textSecondary : (granted ? c.income : c.warning);
    final chipIcon = neutral
        ? Icons.info_outline_rounded
        : (granted ? Icons.check_circle_rounded : Icons.schedule_rounded);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surfaceBase,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final chip = _StatusChip(
                label: statusLabel,
                color: chipColor,
                icon: chipIcon,
              );
              final titleRow = Row(
                children: [
                  Icon(icon, size: 20, color: granted ? c.income : c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  if (constraints.maxWidth >= 280) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: chip,
                    ),
                  ],
                ],
              );
              if (constraints.maxWidth >= 280) {
                return titleRow;
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleRow,
                  const SizedBox(height: 6),
                  chip,
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? statusChip;
  final List<Widget>? actions;
  final Widget? child;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    this.statusChip,
    this.actions,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return V2GlassContainer(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (statusChip == null || constraints.maxWidth >= 270) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (statusChip != null) ...[
                      const SizedBox(width: 8),
                      statusChip!,
                    ],
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  statusChip!,
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (actions != null && actions!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: actions!,
            ),
          ],
          if (child != null) child!,
        ],
      ),
    );
  }
}

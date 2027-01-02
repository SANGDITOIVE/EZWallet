// Path: lib/features/settings/pages/settings_control_center.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/features/settings/components/health_ring.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/features/settings/pages/hub_appearance_page.dart';
import 'package:budget/features/settings/pages/hub_automation_page.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/features/settings/pages/hub_other_pages.dart';
import 'package:budget/features/settings/pages/mcp_connect_page.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/aboutPage.dart';
import 'package:budget/struct/initializeBiometrics.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/auth/auth_service.dart';
import 'package:budget/v2_core/config/feature_flags.dart';
import 'package:budget/v2_core/update/in_app_update_controller.dart';
import 'package:budget/v2_core/update/in_app_update_dialog.dart';
import 'package:budget/v2_core/update/in_app_update_models.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_features/settings_auto/android_permissions_page.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens any setting hub or deep-links directly to a specific [settingId]
/// (selecting the right segmented tab and flashing the target row once).
Future<void> openSettingsHub(
  BuildContext context,
  SettingHub hub, {
  int initialTab = 0,
  String? highlightSettingId,
}) {
  final Widget page;
  switch (hub) {
    case SettingHub.appearance:
      page = AppearanceHubPage(
        initialTab: initialTab,
        highlightSettingId: highlightSettingId,
      );
      break;
    case SettingHub.automation:
      page = AutomationHubPage(highlightSettingId: highlightSettingId);
      break;
    case SettingHub.dataSync:
      page = DataSyncHubPage(
        initialTab: initialTab,
        highlightSettingId: highlightSettingId,
      );
      break;
    case SettingHub.aiAssistant:
      page = AiAssistantHubPage(highlightSettingId: highlightSettingId);
      break;
    case SettingHub.security:
      page = SecurityHubPage(highlightSettingId: highlightSettingId);
      break;
    case SettingHub.general:
      page = GeneralHubPage(
        initialTab: initialTab,
        highlightSettingId: highlightSettingId,
      );
      break;
    case SettingHub.tools:
      page = ToolsHubPage(highlightSettingId: highlightSettingId);
      break;
    case SettingHub.about:
      page = AboutHubPage(highlightSettingId: highlightSettingId);
      break;
  }

  return Navigator.of(context).push(
    ProPageRoute<void>(builder: (_) => page),
  );
}

/// Redesigned Settings Control Center (Trang chủ Cài đặt).
/// Fits search + recent chips + Health Ring strip + 8-Hub 2-column grid +
/// compact version/update footer cleanly without vertical bloat or duplication.
class SettingsControlCenter extends ConsumerStatefulWidget {
  const SettingsControlCenter({
    super.key,
    this.embedded = false,
  });

  /// When true, renders as a Column inside a parent scrollable (e.g. desktop
  /// side-navigation layout) instead of its own Scaffold.
  final bool embedded;

  @override
  ConsumerState<SettingsControlCenter> createState() =>
      _SettingsControlCenterState();
}

class _SettingsControlCenterState extends ConsumerState<SettingsControlCenter>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  List<String> _recentIds = const <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recentIds = SettingsRecentsStore.load(sharedPreferences);
    Future<void>.microtask(_refreshAllHealth);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAllHealth();
    }
  }

  Future<void> _refreshAllHealth() async {
    await ref.read(androidPermissionStatusesProvider.notifier).refresh();
    if (!mounted) return;
    await ref.read(inAppUpdateControllerProvider.notifier).initialize();
    if (mounted) {
      await ref
          .read(inAppUpdateControllerProvider.notifier)
          .syncPermissionStateOnResume();
    }
  }

  Future<void> _openDescriptor(SettingDescriptor descriptor) async {
    final List<String> updated =
        await SettingsRecentsStore.record(sharedPreferences, descriptor.id);
    if (mounted) {
      setState(() => _recentIds = updated);
    }
    if (!mounted) return;
    if (descriptor.id == 'ai.mcp_connect') {
      await Navigator.of(context).push(
        ProPageRoute<void>(builder: (_) => const McpConnectPage()),
      );
      if (mounted) {
        setState(() {});
        _refreshAllHealth();
      }
      return;
    }
    await openSettingsHub(
      context,
      descriptor.hub,
      initialTab: descriptor.tabIndex,
      highlightSettingId: descriptor.id,
    );
    if (mounted) {
      setState(() {});
      _refreshAllHealth();
    }
  }

  Future<void> _openHub(SettingHub hub) async {
    await openSettingsHub(context, hub);
    if (mounted) {
      setState(() {
        _recentIds = SettingsRecentsStore.load(sharedPreferences);
      });
      _refreshAllHealth();
    }
  }

  SettingVisibilityContext _visibilityContext(BuildContext context) {
    final AllWallets? wallets = ref.read(allWalletsAsyncProvider).valueOrNull;
    final InAppUpdateState updateState =
        ref.read(inAppUpdateControllerProvider);
    final bool isLocked = appStateSettings['requireAuth'] == true;
    return SettingVisibilityContext(
      isPro: true,
      isWeb: kIsWeb,
      isIOS: getPlatform() == PlatformOS.isIOS,
      isAndroid: getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid,
      isFullScreen: getIsFullScreen(context),
      biometricsAvailableOrLocked: authAvailable || isLocked,
      hasMultipleWallets: (wallets?.indexedByPk.length ?? 2) > 1,
      hasMultipleCurrencies: !(wallets?.allContainSameCurrency() ?? true),
      askForTransactionTitle:
          appStateSettings['askForTransactionTitle'] == true,
      notificationsEnabled: appStateSettings['notifications'] == true,
      canInstallPackages: updateState.canInstallPackages,
      legacyAutoEmailEnabled:
          !kZeroTokenLocalOnly && appStateSettings['emailScanning'] == true,
      legacyNotifDebugEnabled: !kZeroTokenLocalOnly &&
          appStateSettings['notificationScanningDebug'] == true,
    );
  }

  List<HealthSubsystem> _buildHealthSubsystems(BuildContext context) {
    final AndroidPermissionStatuses perms =
        ref.watch(androidPermissionStatusesProvider);
    final AuthViewState authState = ref.watch(authControllerProvider);
    final InAppUpdateState updateState =
        ref.watch(inAppUpdateControllerProvider);
    final int activeAiCount =
        AiProviderConfig.activeSlots(sharedPreferences).length;

    // 1. Auto-capture
    final HealthStatus autoStatus;
    final String autoText;
    final String autoAction;
    final VoidCallback autoCallback;
    if (kIsWeb) {
      autoStatus = HealthStatus.healthy;
      autoText = 'v2.auto.web_pwa_badge'.tr();
      autoAction = 'settings_v3.health_action_open'.tr();
      autoCallback = () => _openHub(SettingHub.automation);
    } else if (!perms.notificationListenerEnabled) {
      autoStatus = HealthStatus.error;
      autoText = 'v2.auto.missing_notif_access'.tr();
      autoAction = 'v2.auto.open_notif_settings'.tr();
      autoCallback = NativeQueueBridge.openNotificationListenerSettingsStatic;
    } else if (!perms.ignoringBatteryOptimizations) {
      autoStatus = HealthStatus.warning;
      autoText = 'v2.auto.missing_battery_unrestricted'.tr();
      autoAction = 'v2.auto.disable_battery_opt'.tr();
      autoCallback = NativeQueueBridge.openBatteryOptimizationSettingsStatic;
    } else {
      autoStatus = HealthStatus.healthy;
      autoText = 'settings_v3.status.ready_count'
          .tr(args: <String>['${perms.grantedCoreCount}']);
      autoAction = 'settings_v3.health_action_open'.tr();
      autoCallback = () => _openHub(SettingHub.automation);
    }

    // 2. Cloud sync
    final HealthStatus syncStatus;
    final String syncText;
    final String syncAction;
    if (authState.needsOneTapReauth) {
      syncStatus = HealthStatus.warning;
      syncText = 'v2.auto.drive_needs_reauth'.tr();
      syncAction = 'v2.auto.reauth_one_tap'.tr();
    } else if (authState.canSync) {
      syncStatus = HealthStatus.healthy;
      syncText = authState.session?.email ?? 'settings_v3.status.connected'.tr();
      syncAction = 'v2.auto.sync_now'.tr();
    } else {
      syncStatus = HealthStatus.healthy;
      syncText = 'settings_v3.status.not_connected'.tr();
      syncAction = 'settings_v3.health_action_open'.tr();
    }

    // 3. Backup
    final HealthSubsystem backupSub = HealthSubsystem(
      id: 'backup',
      label: 'settings_v3.health_backup'.tr(),
      statusText: 'settings_v3.health_status_backup_tip'.tr(),
      status: HealthStatus.healthy,
      icon: Icons.backup_outlined,
      actionLabel: 'settings_v3.health_action_open'.tr(),
      onAction: () => openSettingsHub(context, SettingHub.dataSync, initialTab: 1),
    );

    // 4. AI
    final HealthSubsystem aiSub = HealthSubsystem(
      id: 'ai',
      label: 'settings_v3.health_ai'.tr(),
      statusText: activeAiCount > 0
          ? 'settings_v3.status.api_keys_count'
              .tr(args: <String>['$activeAiCount'])
          : 'settings_v3.health_status_local_only'.tr(),
      status: HealthStatus.healthy,
      icon: Icons.auto_awesome_outlined,
      actionLabel: 'settings_v3.health_action_open'.tr(),
      onAction: () => _openHub(SettingHub.aiAssistant),
    );

    // 5. Update
    final HealthSubsystem updateSub = HealthSubsystem(
      id: 'update',
      label: 'settings_v3.health_update'.tr(),
      statusText: updateState.hasUpdateAvailable
          ? 'settings_v3.health_status_update_avail'.tr()
          : 'settings_v3.health_status_up_to_date'.tr(),
      status: updateState.hasUpdateAvailable
          ? HealthStatus.warning
          : HealthStatus.healthy,
      icon: Icons.system_update_outlined,
      actionLabel: updateState.hasUpdateAvailable
          ? 'v2.update.view_update'.tr()
          : 'settings_v3.health_action_open'.tr(),
      onAction: () {
        if (updateState.hasUpdateAvailable) {
          showInAppUpdateDialog(context);
        } else {
          _openHub(SettingHub.about);
        }
      },
    );

    return <HealthSubsystem>[
      HealthSubsystem(
        id: 'auto_capture',
        label: 'settings_v3.health_auto_capture'.tr(),
        statusText: autoText,
        status: autoStatus,
        icon: Icons.notifications_active_outlined,
        actionLabel: autoAction,
        onAction: autoCallback,
      ),
      HealthSubsystem(
        id: 'sync',
        label: 'settings_v3.health_sync'.tr(),
        statusText: syncText,
        status: syncStatus,
        icon: Icons.cloud_sync_outlined,
        actionLabel: syncAction,
        onAction: () =>
            openSettingsHub(context, SettingHub.dataSync, initialTab: 0),
      ),
      backupSub,
      aiSub,
      updateSub,
    ];
  }

  String _liveStatusForHub(BuildContext context, SettingHub hub) {
    switch (hub) {
      case SettingHub.appearance:
        final ProStyle proStyle =
            ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
        final AppBrightness b =
            AppBrightness.parse(appStateSettings[ProSettingKeys.appBrightness]);
        final String styleName = proStyle == ProStyle.pocketGlass
            ? 'settings_v3.status.pro_pocket'.tr()
            : 'settings_v3.status.pro_okx'.tr();
        final String brightName = switch (b) {
          AppBrightness.light => 'settings_v3.status.light'.tr(),
          AppBrightness.dark => 'settings_v3.status.dark'.tr(),
          AppBrightness.system => 'settings_v3.status.system'.tr(),
        };
        return '$styleName · $brightName';

      case SettingHub.automation:
        if (kIsWeb) return 'v2.auto.web_pwa_badge'.tr();
        final AndroidPermissionStatuses perms =
            ref.watch(androidPermissionStatusesProvider);
        return perms.isCoreReady
            ? 'settings_v3.status.ready_count'
                .tr(args: <String>['${perms.grantedCoreCount}'])
            : 'settings_v3.status.missing_perms'.tr();

      case SettingHub.dataSync:
        final AuthViewState authState = ref.watch(authControllerProvider);
        if (authState.needsOneTapReauth) {
          return 'v2.auto.drive_needs_reauth'.tr();
        }
        return authState.canSync
            ? 'settings_v3.status.connected'.tr()
            : 'settings_v3.status.not_connected'.tr();

      case SettingHub.aiAssistant:
        final int activeCount =
            AiProviderConfig.activeSlots(sharedPreferences).length;
        return activeCount > 0
            ? 'settings_v3.status.api_keys_count'
                .tr(args: <String>['$activeCount'])
            : 'settings_v3.status.local_mode'.tr();

      case SettingHub.security:
        final bool locked = appStateSettings['requireAuth'] == true;
        return locked
            ? 'settings_v3.status.locked'.tr()
            : 'settings_v3.status.unlocked'.tr();

      case SettingHub.general:
        final String lang =
            languageDisplayFilter(appStateSettings['locale'].toString());
        final AllWallets? wallets = ref.read(allWalletsAsyncProvider).valueOrNull;
        final String? currency = wallets
            ?.indexedByPk[appStateSettings['selectedWalletPk']]
            ?.currency
            ?.toUpperCase();
        return currency != null && currency.isNotEmpty
            ? '$lang · $currency'
            : lang;

      case SettingHub.tools:
        return 'settings_v3.status.bill_splitter'.tr();

      case SettingHub.about:
        final InAppUpdateState u = ref.watch(inAppUpdateControllerProvider);
        if (u.hasUpdateAvailable) {
          return 'settings_v3.health_status_update_avail'.tr();
        }
        return u.installedVersion.displayLabel;
    }
  }

  Color? _attentionColorForHub(BuildContext context, SettingHub hub) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    switch (hub) {
      case SettingHub.automation:
        if (kIsWeb) return null;
        final AndroidPermissionStatuses perms =
            ref.watch(androidPermissionStatusesProvider);
        if (!perms.notificationListenerEnabled) return t.danger;
        if (!perms.ignoringBatteryOptimizations) return t.warning;
        return null;
      case SettingHub.dataSync:
        final AuthViewState authState = ref.watch(authControllerProvider);
        return authState.needsOneTapReauth ? t.warning : null;
      case SettingHub.about:
        final InAppUpdateState u = ref.watch(inAppUpdateControllerProvider);
        return u.hasUpdateAvailable ? t.warning : null;
      default:
        return null;
    }
  }

  void _openHealthSheet(BuildContext context, List<HealthSubsystem> subsystems) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius)),
      ),
      builder: (_) => HealthSheet(
        subsystems: subsystems,
        onRefresh: _refreshAllHealth,
      ),
    );
  }

  List<Widget> _buildBodyBlocks(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final List<HealthSubsystem> subsystems = _buildHealthSubsystems(context);
    final InAppUpdateState updateState =
        ref.watch(inAppUpdateControllerProvider);
    final bool isCheckingUpdate = updateState.phase == UpdatePhase.checking;

    final bool showClassicRemovedNotice =
        appStateSettings[ProSettingKeys.classicRemovedNoticePending] == true &&
            appStateSettings[ProSettingKeys.classicRemovedNoticeDismissed] !=
                true;

    final List<Widget> blocks = <Widget>[
      if (showClassicRemovedNotice) ...<Widget>[
        t.buildCardSurface(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  'settings_v3.classic_removed_notice'.tr(),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: t.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  updateSettings(
                    ProSettingKeys.classicRemovedNoticePending,
                    false,
                    updateGlobalState: false,
                  );
                  updateSettings(
                    ProSettingKeys.classicRemovedNoticeDismissed,
                    true,
                    updateGlobalState: false,
                  );
                  if (mounted) setState(() {});
                },
                child: Text('settings_v3.classic_removed_dismiss'.tr()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      SettingsSearchField(
        controller: _searchController,
        onChanged: (String val) => setState(() => _query = val),
      ),
    ];

    if (_query.trim().isNotEmpty) {
      blocks.add(const SizedBox(height: 12));
      blocks.add(_buildSearchResults(context));
      return blocks;
    }

    // Recent chips (max 3)
    if (_recentIds.isNotEmpty) {
      blocks.add(const SizedBox(height: 10));
      blocks.add(
        Row(
          children: <Widget>[
            Text(
              'settings_v3.recent_title'.tr(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: t.textSecondary,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () async {
                HapticService.instance.play(Haptic.tap);
                await SettingsRecentsStore.clear(sharedPreferences);
                if (mounted) setState(() => _recentIds = const <String>[]);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'settings_v3.recent_clear'.tr(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: t.accent,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      blocks.add(const SizedBox(height: 6));
      blocks.add(
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String id in _recentIds)
              if (SettingsRegistry.byId(id) != null)
                ActionChip(
                  avatar: Icon(
                    SettingsRegistry.byId(id)!.hub.icon,
                    size: 15,
                    color: t.accent,
                  ),
                  label: Text(
                    SettingsRegistry.byId(id)!.titleKey.tr(),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                  backgroundColor: t.surface,
                  side: BorderSide(color: t.borderSubtle),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  onPressed: () =>
                      _openDescriptor(SettingsRegistry.byId(id)!),
                ),
          ],
        ),
      );
    }

    // Health Ring strip
    blocks.add(const SizedBox(height: 12));
    blocks.add(
      HealthStripCard(
        subsystems: subsystems,
        onOpenSheet: () => _openHealthSheet(context, subsystems),
      ),
    );

    // 2-column Hub Grid (Tools moved outside to Extended Utilities tab)
    blocks.add(const SizedBox(height: 16));
    final List<SettingHub> hubs = SettingHub.values
        .where((h) => h != SettingHub.tools)
        .toList(growable: false);
    for (int i = 0; i < hubs.length; i += 2) {
      if (i > 0) blocks.add(const SizedBox(height: 12));
      final SettingHub left = hubs[i];
      final SettingHub? right = i + 1 < hubs.length ? hubs[i + 1] : null;
      blocks.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: HubTile(
                  icon: left.icon,
                  title: left.titleKey.tr(),
                  liveStatus: _liveStatusForHub(context, left),
                  attentionColor: _attentionColorForHub(context, left),
                  allowGlass: i == 0,
                  onTap: () => _openHub(left),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: right != null
                    ? HubTile(
                        icon: right.icon,
                        title: right.titleKey.tr(),
                        liveStatus: _liveStatusForHub(context, right),
                        attentionColor: _attentionColorForHub(context, right),
                        allowGlass: i == 0,
                        onTap: () => _openHub(right),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    // Dedicated minimalist MCP Connect block
    final AuthViewState mcpAuth = ref.watch(authControllerProvider);
    final bool isVi = isVietnameseLocale(context);
    blocks.add(const SizedBox(height: 12));
    blocks.add(
      t.buildCardSurface(
        radius: t.smallRadius,
        padding: EdgeInsets.zero,
        child: InkWell(
          key: const Key('settings_mcp_connect_block'),
          borderRadius: BorderRadius.circular(t.smallRadius),
          onTap: () {
            HapticService.instance.play(Haptic.tap);
            Navigator.of(context).push(
              ProPageRoute<void>(builder: (_) => const McpConnectPage()),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: t.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.borderSubtle, width: 0.75),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.hub_outlined,
                    size: 19,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isVi ? 'Kết nối AI (MCP)' : 'Connect AI (MCP)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                SettingStatusChip(
                  label: mcpAuth.canSync
                      ? (isVi ? 'Sẵn sàng' : 'Ready')
                      : (isVi ? 'Chưa đồng bộ' : 'Not synced'),
                  tone: mcpAuth.canSync
                      ? SettingChipTone.healthy
                      : SettingChipTone.neutral,
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: t.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Compact footer: Version + Check update + Collapsible Danger Zone
    blocks.add(const SizedBox(height: 16));
    blocks.add(
      t.buildCardSurface(
        radius: t.smallRadius,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'settings_v3.footer.version'.tr(
                  args: <String>[updateState.installedVersion.displayLabel],
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
            SettingsButton(
              label: updateState.hasUpdateAvailable
                  ? 'v2.update.view_update'.tr()
                  : 'settings_v3.footer.check_update'.tr(),
              role: SettingsButtonRole.text,
              isBusy: isCheckingUpdate,
              onPressed: () async {
                final bool hasUpdate = await ref
                    .read(inAppUpdateControllerProvider.notifier)
                    .checkForUpdates(silent: false);
                if (hasUpdate && context.mounted) {
                  await showInAppUpdateDialog(context);
                } else if (context.mounted) {
                  _openHub(SettingHub.about);
                }
              },
            ),
          ],
        ),
      ),
    );
    blocks.add(const SizedBox(height: 12));
    blocks.add(
      DangerZone(
        actionLabel: 'delete-all-data'.tr(),
        onAction: () => deleteAllDataFlow(context),
      ),
    );

    return blocks;
  }

  Widget _buildSearchResults(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Map<SettingHub, List<SettingSearchHit>> grouped =
        SettingsRegistry.searchGrouped(
      _query,
      translate: (String key) => key.tr(),
      visibilityContext: _visibilityContext(context),
    );

    if (grouped.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: <Widget>[
            Icon(Icons.search_off_rounded, size: 36, color: t.textTertiary),
            const SizedBox(height: 8),
            Text(
              'settings_v3.search_empty'.tr(),
              style: TextStyle(fontSize: 14, color: t.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final MapEntry<SettingHub, List<SettingSearchHit>> entry
            in grouped.entries) ...<Widget>[
          SettingGroupCard(
            title: entry.key.titleKey.tr(),
            children: <Widget>[
              for (final SettingSearchHit hit in entry.value)
                SettingRow.nav(
                  title: hit.descriptor.titleKey.tr(),
                  description: hit.descriptor.descriptionKey?.tr(),
                  icon: entry.key.icon,
                  onTap: () => _openDescriptor(hit.descriptor),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    context.locale.toString();
    final List<Widget> blocks = _buildBodyBlocks(context);

    if (widget.embedded) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: blocks,
        ),
      );
    }

    return SettingsScaffold(
      title: 'settings'.tr(),
      onRefresh: _refreshAllHealth,
      children: blocks,
    );
  }
}

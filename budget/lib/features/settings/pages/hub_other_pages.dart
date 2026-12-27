// Path: lib/features/settings/pages/hub_other_pages.dart
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/aboutPage.dart';
import 'package:budget/pages/autoTransactionsPageEmail.dart';
import 'package:budget/pages/editAssociatedTitlesPage.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/config/feature_flags.dart';
import 'package:budget/v2_core/update/in_app_update_controller.dart';
import 'package:budget/v2_core/update/in_app_update_dialog.dart';
import 'package:budget/v2_core/update/in_app_update_models.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_page.dart';
import 'package:budget/v2_features/plugins/services/plugin_host_channel.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/ratingPopup.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hub 5: Security & Privacy (Biometric Lock + Collapsible Danger Zone).
class SecurityHubPage extends StatelessWidget {
  const SecurityHubPage({
    super.key,
    this.highlightSettingId,
  });

  final String? highlightSettingId;

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(
      title: 'settings_v3.hub.security'.tr(),
      children: <Widget>[
        const SettingGroupCard(
          children: <Widget>[
            BiometricsSettingToggle(),
          ],
        ),
        const SizedBox(height: 16),
        DangerZone(
          initiallyExpanded: highlightSettingId == 'danger.delete_all_data',
          actionLabel: 'delete-all-data'.tr(),
          onAction: () => deleteAllDataFlow(context),
        ),
      ],
    );
  }
}

/// Hub 6: General (4 segmented tabs: Format · Transactions · Accounts · More).
/// Preserves every single setting and storage key from MoreOptionsPagePreferences
/// while keeping each tab <= 6 items.
class GeneralHubPage extends StatefulWidget {
  const GeneralHubPage({
    super.key,
    this.initialTab = 0,
    this.highlightSettingId,
  });

  final int initialTab;
  final String? highlightSettingId;

  @override
  State<GeneralHubPage> createState() => _GeneralHubPageState();
}

class _GeneralHubPageState extends State<GeneralHubPage> {
  late int _tabIndex = widget.initialTab.clamp(0, 3);

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(
      title: 'settings_v3.hub.general'.tr(),
      children: <Widget>[
        SettingsSegmentedTabs<int>(
          selected: _tabIndex,
          onSelected: (int next) => setState(() => _tabIndex = next),
          items: <({int value, String label})>[
            (value: 0, label: 'settings_v3.general.tab_format'.tr()),
            (value: 1, label: 'settings_v3.general.tab_tx'.tr()),
            (value: 2, label: 'settings_v3.general.tab_accounts'.tr()),
            (value: 3, label: 'settings_v3.general.tab_more'.tr()),
          ],
        ),
        const SizedBox(height: 16),
        if (_tabIndex == 0) _buildFormatTab(context),
        if (_tabIndex == 1) _buildTransactionsTab(),
        if (_tabIndex == 2) _buildAccountsTab(),
        if (_tabIndex == 3) _buildMoreTab(),
      ],
    );
  }

  Widget _buildFormatTab(BuildContext context) {
    return SettingGroupCard(
      title: 'settings_v3.general.tab_format'.tr(),
      children: <Widget>[
        SettingRow.value(
          title: 'language'.tr(),
          icon: Icons.language_rounded,
          valueText:
              languageDisplayFilter(appStateSettings['locale'].toString()),
          highlighted: widget.highlightSettingId == 'general.language',
          onTap: () {
            openLanguagePicker(context);
          },
        ),
        const NumberFormattingSetting(),
        const PercentagePrecisionSetting(),
        const Time24HourFormatSetting(),
        const FirstDayOfWeekSetting(updateHomePage: true),
        const NumberPadFormatSetting(),
      ],
    );
  }

  Widget _buildTransactionsTab() {
    return SettingGroupCard(
      title: 'transactions'.tr(),
      children: const <Widget>[
        TransactionsSettings(),
      ],
    );
  }

  Widget _buildAccountsTab() {
    return SettingGroupCard(
      title: 'accounts'.tr(),
      children: const <Widget>[
        PrimaryCurrencySetting(),
        WalletsSettings(),
      ],
    );
  }

  Widget _buildMoreTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SettingGroupCard(
          title: '${'budgets'.tr()} & ${'goals'.tr()}',
          children: const <Widget>[
            BudgetSettings(),
            ObjectiveSettings(),
          ],
        ),
        const SizedBox(height: 16),
        SettingGroupCard(
          title: 'titles'.tr(),
          children: const <Widget>[
            TitlesSettings(),
          ],
        ),
        if (getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid) ...<Widget>[
          const SizedBox(height: 16),
          SettingGroupCard(
            title: 'widgets'.tr(),
            children: const <Widget>[
              WidgetSettings(),
            ],
          ),
        ],
      ],
    );
  }
}

/// Hub 7: Tools (Bill Splitter + conditional legacy tools).
class ToolsHubPage extends StatelessWidget {
  const ToolsHubPage({
    super.key,
    this.highlightSettingId,
  });

  final String? highlightSettingId;

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(
      title: 'settings_v3.hub.tools'.tr(),
      children: <Widget>[
        SettingGroupCard(
          children: <Widget>[
            if (PluginHostChannel.isSupportedPlatform)
              SettingRow.nav(
                title: 'plugins.hub_title'.tr(),
                icon: Icons.extension_rounded,
                highlighted: highlightSettingId == 'tools.bill_splitter',
                onTap: () {
                  Navigator.of(context).push(
                    ProPageRoute<void>(builder: (_) => const PluginsHubPage()),
                  );
                },
              ),
            if (!kZeroTokenLocalOnly && appStateSettings['emailScanning'] == true)
              SettingRow.nav(
                title: 'auto-email-transactions'.tr(),
                icon: Icons.mark_email_unread_outlined,
                highlighted: highlightSettingId == 'tools.auto_email_tx',
                onTap: () {
                  Navigator.of(context).push(
                    ProPageRoute<void>(
                      builder: (_) => const AutoTransactionsPageEmail(),
                    ),
                  );
                },
              ),
            if (!kZeroTokenLocalOnly &&
                appStateSettings['notificationScanningDebug'] == true &&
                getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid)
              SettingRow.nav(
                title: 'hc.notification-transactions'.tr(),
                icon: Icons.edit_notifications_outlined,
                highlighted: highlightSettingId == 'tools.auto_notif_debug',
                onTap: () {
                  Navigator.of(context).push(
                    ProPageRoute<void>(
                      builder: (_) => const AutoTransactionsPageNotifications(),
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

/// Hub 8: About & Support (In-App Updates + About EZwallet + Feedback).
class AboutHubPage extends ConsumerStatefulWidget {
  const AboutHubPage({
    super.key,
    this.highlightSettingId,
  });

  final String? highlightSettingId;

  @override
  ConsumerState<AboutHubPage> createState() => _AboutHubPageState();
}

class _AboutHubPageState extends ConsumerState<AboutHubPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(() {
      ref.read(inAppUpdateControllerProvider.notifier).initialize();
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
      ref
          .read(inAppUpdateControllerProvider.notifier)
          .syncPermissionStateOnResume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final InAppUpdateState updateState =
        ref.watch(inAppUpdateControllerProvider);
    final InAppUpdateController updateCtrl =
        ref.read(inAppUpdateControllerProvider.notifier);
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final bool isChecking = updateState.phase == UpdatePhase.checking;
    final bool isBusy = isChecking ||
        updateState.phase == UpdatePhase.downloading ||
        updateState.phase == UpdatePhase.installing;
    final String? feedbackText =
        updateState.errorMessage ?? updateState.message;

    return SettingsScaffold(
      title: 'settings_v3.hub.about'.tr(),
      children: <Widget>[
        SettingGroupCard(
          title: 'v2.update.section_title'.tr(),
          children: <Widget>[
            SettingRow(
              title: 'settings_v3.footer.version'.tr(
                args: <String>[updateState.installedVersion.displayLabel],
              ),
              description: updateState.hasManifestUrl
                  ? 'v2.update.official_source_note'.tr()
                  : 'v2.update.no_source_note'.tr(),
              icon: Icons.system_update_outlined,
              highlighted: widget.highlightSettingId == 'update.check_now',
              trailing: SettingStatusChip(
                label: updateState.hasUpdateAvailable
                    ? 'v2.update.chip_available'.tr()
                    : (updateState.hasManifestUrl
                        ? 'v2.update.chip_ready'.tr()
                        : 'v2.update.chip_unavailable'.tr()),
                tone: updateState.hasUpdateAvailable
                    ? SettingChipTone.warning
                    : (updateState.hasManifestUrl
                        ? SettingChipTone.healthy
                        : SettingChipTone.neutral),
              ),
            ),
            SettingRow.toggle(
              title: 'v2.update.auto_check_on_launch'.tr(),
              icon: Icons.autorenew_rounded,
              value: updateState.autoCheckEnabled,
              onChanged: (bool val) => updateCtrl.setAutoCheckEnabled(val),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      SettingsButton(
                        label: isChecking
                            ? 'v2.auto.checking'.tr()
                            : (updateState.hasUpdateAvailable
                                ? 'v2.update.view_update'.tr()
                                : 'v2.update.check_updates'.tr()),
                        icon: Icons.system_update_alt_rounded,
                        role: SettingsButtonRole.primary,
                        isBusy: isBusy,
                        onPressed: () async {
                          final bool hasUpdate =
                              await updateCtrl.checkForUpdates(silent: false);
                          if (hasUpdate && context.mounted) {
                            await showInAppUpdateDialog(context);
                          }
                        },
                      ),
                      if (!kIsWeb && !updateState.canInstallPackages)
                        SettingsButton(
                          label: 'v2.update.grant_install_perm'.tr(),
                          icon: Icons.admin_panel_settings_outlined,
                          role: SettingsButtonRole.secondary,
                          onPressed: updateCtrl.openInstallPermissionSettings,
                        ),
                    ],
                  ),
                  if (feedbackText != null &&
                      feedbackText.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      feedbackText,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: updateState.errorMessage != null
                            ? t.danger
                            : t.healthy,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SettingGroupCard(
          children: <Widget>[
            SettingRow.nav(
              title: 'about'.tr(),
              icon: Icons.info_outline_rounded,
              highlighted: widget.highlightSettingId == 'about.page',
              onTap: () {
                Navigator.of(context).push(
                  ProPageRoute<void>(builder: (_) => const AboutPage()),
                );
              },
            ),
            SettingRow.nav(
              title: 'feedback'.tr(),
              icon: Icons.rate_review_outlined,
              highlighted: widget.highlightSettingId == 'about.feedback',
              onTap: () {
                openBottomSheet(context, RatingPopup(), fullSnap: true);
              },
            ),
          ],
        ),
      ],
    );
  }
}

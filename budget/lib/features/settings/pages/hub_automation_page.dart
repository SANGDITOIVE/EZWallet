// Path: lib/features/settings/pages/hub_automation_page.dart
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/pages/activityPage.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/settings_auto/android_permissions_page.dart';
import 'package:budget/widgets/notificationsSettings.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hub 2: Auto-capture & Notifications.
/// Consolidates Android permissions (with a SINGLE Open App Info footer button,
/// auto-refresh on resume + pull-to-refresh), daily/upcoming app reminders,
/// Transaction Activity Log, and collapsible Test automatic capture.
class AutomationHubPage extends ConsumerStatefulWidget {
  const AutomationHubPage({
    super.key,
    this.highlightSettingId,
  });

  final String? highlightSettingId;

  @override
  ConsumerState<AutomationHubPage> createState() => _AutomationHubPageState();
}

class _AutomationHubPageState extends ConsumerState<AutomationHubPage>
    with WidgetsBindingObserver {
  bool _testExpanded = false;
  String? _simFeedback;
  bool _autoRuleImprovementEnabled =
      AutoRuleConsentPrefs.isEnabled(sharedPreferences);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.highlightSettingId == 'auto.test_capture') {
      _testExpanded = true;
    }
    Future<void>.microtask(_refreshStatuses);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatuses();
    }
  }

  Future<void> _refreshStatuses() async {
    await ref.read(androidPermissionStatusesProvider.notifier).refresh();
  }

  bool _isHighlighted(String id) => widget.highlightSettingId == id;

  Future<void> _simulateTestNotifications() async {
    final db = ref.read(v2DatabaseProvider);
    if (db == null) return;
    final NativeQueueBridge bridge =
        NativeQueueBridge(db, prefs: sharedPreferences);
    final DateTime now = DateTime.now();
    int inserted = 0;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.vnpay.bidv',
        title: 'BIDV SmartBanking',
        body:
            'TK 123456789012 thay doi -500,000 VND. ND: Chuyen tien sang MoMo. SD: 4,200,000 VND',
        postedAt: now,
        notify: false,
      );
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Bạn đã nhận được +500.000đ từ BIDV',
        postedAt: now.add(const Duration(seconds: 25)),
        notify: false,
      );
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        body: 'SD TK 001122334455 -55,000 VND tai HIGHLANDS COFFEE',
        postedAt: now.add(const Duration(seconds: 40)),
        notify: false,
      );
      await bridge.enqueueSimulatedNotification(
        packageName: 'com.VCB',
        title: 'VCB OTP',
        body: 'Ma xac thuc OTP cua quy khach la 482910. Khong chia se ma nay.',
        postedAt: now.add(const Duration(seconds: 45)),
        notify: false,
      );
      inserted = await bridge.drainNativeQueueIntoPending();
    } else {
      inserted = await bridge.ingestItems(<NativeQueuedItem>[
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
      ]);
    }

    await ref.read(inboxSwipeControllerProvider.notifier).refresh();
    if (mounted) {
      setState(() {
        _simFeedback = 'v2.auto.sim_feedback'.tr(args: <String>['$inserted']);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AndroidPermissionStatuses statuses =
        ref.watch(androidPermissionStatusesProvider);
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 200));

    final bool isVi = isVietnameseLocale(context);
    final int grantedCount = (statuses.notificationListenerEnabled ? 1 : 0) +
        (statuses.ignoringBatteryOptimizations ? 1 : 0) +
        (statuses.postNotificationsEnabled ? 1 : 0);
    final bool allReady = kIsWeb || grantedCount == 3;

    return SettingsScaffold(
      title: 'settings_v3.hub.automation'.tr(),
      onRefresh: _refreshStatuses,
      children: <Widget>[
        FeatureAmbientBanner(
          title: isVi ? 'Tự động đọc thông báo' : 'Auto-capture engine',
          subtitle: kIsWeb
              ? (isVi
                  ? 'Tính năng đọc thông báo ngân hàng chỉ hỗ trợ trên Android.'
                  : 'Bank notification capture is available on Android only.')
              : (allReady
                  ? (isVi
                      ? 'Tất cả quyền đã sẵn sàng để đưa giao dịch vào hàng chờ.'
                      : 'All permissions are ready to queue bank transactions.')
                  : (isVi
                      ? 'Hoàn tất cấp quyền để tự động nhận diện giao dịch ngân hàng.'
                      : 'Grant missing permissions to capture bank alerts automatically.')),
          trailing: SettingStatusChip(
            label: kIsWeb ? 'v2.auto.android_only'.tr() : '$grantedCount/3',
            tone: kIsWeb
                ? SettingChipTone.neutral
                : (allReady
                    ? SettingChipTone.healthy
                    : SettingChipTone.warning),
          ),
        ),
        const SizedBox(height: 16),
        // Group 1: Auto-capture permissions (1 single Open App Info at footer)
        SettingGroupCard(
          title: 'settings_v3.auto.group_perms'.tr(),
          footer: !kIsWeb
              ? Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SettingsButton(
                    label: 'v2.auto.open_app_info'.tr(),
                    icon: Icons.settings_applications_outlined,
                    role: SettingsButtonRole.text,
                    onPressed: NativeQueueBridge.openAppDetailsSettingsStatic,
                  ),
                )
              : null,
          children: <Widget>[
            SettingRow(
              title: 'v2.auto.notif_access_title'.tr(),
              description: statuses.notificationListenerEnabled
                  ? null
                  : 'v2.auto.notif_access_missing_desc'.tr(),
              infoBody: 'v2.auto.notif_access_granted_desc'.tr(),
              icon: Icons.notifications_active_outlined,
              highlighted: _isHighlighted('auto.notif_listener_perm'),
              onTap: kIsWeb
                  ? null
                  : NativeQueueBridge.openNotificationListenerSettingsStatic,
              trailing: SettingStatusChip(
                label: kIsWeb
                    ? 'v2.auto.android_only'.tr()
                    : (statuses.notificationListenerEnabled
                        ? 'v2.auto.granted'.tr()
                        : 'v2.auto.not_granted'.tr()),
                tone: kIsWeb
                    ? SettingChipTone.neutral
                    : (statuses.notificationListenerEnabled
                        ? SettingChipTone.healthy
                        : SettingChipTone.warning),
              ),
            ),
            SettingRow(
              title: 'v2.auto.battery_title'.tr(),
              description: statuses.ignoringBatteryOptimizations
                  ? null
                  : 'v2.auto.battery_missing_desc'.tr(),
              infoBody: 'v2.auto.battery_granted_desc'.tr(),
              icon: Icons.battery_charging_full_rounded,
              highlighted: _isHighlighted('auto.battery_opt_perm'),
              onTap: kIsWeb
                  ? null
                  : NativeQueueBridge.openBatteryOptimizationSettingsStatic,
              trailing: SettingStatusChip(
                label: kIsWeb
                    ? 'v2.auto.not_needed'.tr()
                    : (statuses.ignoringBatteryOptimizations
                        ? 'v2.auto.unrestricted'.tr()
                        : 'v2.auto.optimized'.tr()),
                tone: kIsWeb
                    ? SettingChipTone.neutral
                    : (statuses.ignoringBatteryOptimizations
                        ? SettingChipTone.healthy
                        : SettingChipTone.warning),
              ),
            ),
            if (!kIsWeb)
              SettingRow(
                title: 'v2.auto.post_notif_title'.tr(),
                description: statuses.postNotificationsEnabled
                    ? null
                    : 'v2.auto.post_notif_disabled_desc'.tr(),
                infoBody: 'v2.auto.post_notif_enabled_desc'.tr(),
                icon: Icons.notifications_none_rounded,
                highlighted: _isHighlighted('auto.post_notif_perm'),
                onTap: NativeQueueBridge.openAppDetailsSettingsStatic,
                trailing: SettingStatusChip(
                  label: statuses.postNotificationsEnabled
                      ? 'v2.auto.enabled'.tr()
                      : 'v2.auto.disabled'.tr(),
                  tone: statuses.postNotificationsEnabled
                      ? SettingChipTone.healthy
                      : SettingChipTone.warning,
                ),
              ),
          ],
        ),

        // Group 2: App reminders (Daily & Upcoming transactions)
        if (notificationsGlobalEnabled) ...<Widget>[
          const SizedBox(height: 16),
          SettingGroupCard(
            title: 'settings_v3.auto.group_alerts'.tr(),
            children: const <Widget>[
              DailyNotificationsSettings(),
              UpcomingTransactionsNotificationsSettings(),
            ],
          ),
        ],

        // Group 3: Activity Log + Collapsible Testing Tools
        const SizedBox(height: 16),
        SettingGroupCard(
          title: 'settings_v3.auto.group_diagnostics'.tr(),
          children: <Widget>[
            SettingRow(
              title: isVietnameseLocale(context)
                  ? 'Gửi thống kê ẩn danh'
                  : 'Share anonymous stats',
              description: isVietnameseLocale(context)
                  ? 'Đang bật sẵn, bạn có thể tắt bất cứ lúc nào trong Cài đặt. Khi tắt, EZWallet ngừng gửi thống kê ẩn danh ngay lập tức.'
                  : 'Enabled by default; you can turn this off anytime in Settings. Turning it off stops uploads immediately.',
              icon: Icons.auto_fix_high_outlined,
              onTap: () => showAutoRulePrivacyDetailsDialog(
                context,
                isVietnamese: isVietnameseLocale(context),
              ),
              trailing: Switch.adaptive(
                value: _autoRuleImprovementEnabled,
                onChanged: (bool value) async {
                  setState(() => _autoRuleImprovementEnabled = value);
                  await AutoRuleConsentPrefs.setEnabled(
                    sharedPreferences,
                    value,
                  );
                },
              ),
            ),
            SettingRow.nav(
              title: 'transaction-activity-log'.tr(),
              icon: Icons.ballot_outlined,
              highlighted: _isHighlighted('tools.activity_log'),
              onTap: () {
                Navigator.of(context).push(
                  ProPageRoute<void>(builder: (_) => const ActivityPage()),
                );
              },
            ),
            SettingRow(
              title: 'settings_v3.auto.test_section'.tr(),
              description: 'settings_v3.auto.test_section_desc'.tr(),
              icon: Icons.science_outlined,
              highlighted: _isHighlighted('auto.test_capture'),
              onTap: () => setState(() => _testExpanded = !_testExpanded),
              trailing: AnimatedRotation(
                turns: _testExpanded ? 0.5 : 0.0,
                duration: duration,
                child: Icon(Icons.expand_more_rounded, color: t.textSecondary),
              ),
            ),
            if (_testExpanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SettingsButton(
                      label: 'v2.auto.sim_button'.tr(),
                      icon: Icons.play_arrow_rounded,
                      role: SettingsButtonRole.secondary,
                      onPressed: _simulateTestNotifications,
                    ),
                    if (_simFeedback != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _simFeedback!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: t.healthy,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

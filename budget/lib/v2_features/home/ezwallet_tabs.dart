import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../functions.dart';
import '../../v2_core/theme/notion_tokens.dart';
import '../../widgets/framework/pageFramework.dart';
import '../../widgets/openBottomSheet.dart';
import '../charts/charts_dashboard_page.dart';
import '../inbox_swipe/inbox_swipe_page.dart';
import '../settings_auto/android_permissions_page.dart';

/// Native Cashew-integrated Review tab (Tab "Duyệt").
class EZwalletReviewTab extends StatelessWidget {
  const EZwalletReviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    final fullScreen = getIsFullScreen(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : NotionColors.paperWarmth,
      body: SafeArea(
        bottom: false,
        child: InboxSwipePage(
          embeddedInCashew: true,
          bottomListPadding: fullScreen ? 24 : 84,
        ),
      ),
    );
  }
}

/// Native Cashew-integrated Analytics tab (Tab "Biểu đồ").
class EZwalletAnalyticsTab extends StatelessWidget {
  const EZwalletAnalyticsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      title: 'v2.tabs.charts_title'.tr(),
      backButton: false,
      horizontalPaddingConstrained: true,
      listWidgets: const [
        ChartsDashboardPage(
          showHeaderTitle: false,
          embeddedInCashew: true,
        ),
        SizedBox(height: 80),
      ],
    );
  }
}

/// Unified Automation Permissions & Google Drive Delta Sync settings page
/// using Cashew's native `PageFramework`.
class EZwalletAutoSyncPage extends StatelessWidget {
  final bool showBackButton;

  const EZwalletAutoSyncPage({
    super.key,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      title: 'v2.tabs.auto_sync_title'.tr(),
      backButton: showBackButton,
      dragDownToDismiss: showBackButton,
      horizontalPaddingConstrained: true,
      listWidgets: [
        const AndroidPermissionsAndSyncPage(embeddedInCashew: true),
        SizedBox(
          height: getPlatform() == PlatformOS.isIOS ? 24 : 40,
        ),
      ],
    );
  }
}

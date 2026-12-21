import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../functions.dart';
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
    return Scaffold(
      backgroundColor: Colors.transparent,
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
    final bool isTablet = MediaQuery.sizeOf(context).width >= 600.0;
    final Widget body =
        const AndroidPermissionsAndSyncPage(embeddedInCashew: true);
    return PageFramework(
      title: 'v2.tabs.auto_sync_title'.tr(),
      backButton: showBackButton,
      dragDownToDismiss: showBackButton,
      // T7: Avoid ultra-narrow 1/5 column on wide tablets; keep phone unchanged.
      horizontalPaddingConstrained: !isTablet,
      listWidgets: [
        if (isTablet)
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840.0),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: body,
              ),
            ),
          )
        else
          body,
        SizedBox(
          height: getPlatform() == PlatformOS.isIOS ? 24 : 40,
        ),
      ],
    );
  }
}

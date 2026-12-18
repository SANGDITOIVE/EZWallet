import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../functions.dart';
import '../../v2_data/sync/delta_sync_engine.dart';
import '../../widgets/framework/pageFramework.dart';
import '../../widgets/framework/popupFramework.dart';
import '../../widgets/globalSnackbar.dart';
import '../../widgets/navigationFramework.dart';
import '../../widgets/openBottomSheet.dart';
import '../../widgets/openSnackbar.dart';
import '../../widgets/settingsContainers.dart';
import '../charts/charts_dashboard_page.dart';
import '../inbox_swipe/inbox_swipe_controller.dart';
import '../inbox_swipe/inbox_swipe_page.dart';
import '../receipt_ocr/share_intent_bridge.dart';
import '../settings_auto/android_permissions_page.dart';

/// Native Cashew-integrated Review tab (Tab "Duyệt").
class EZwalletReviewTab extends ConsumerWidget {
  const EZwalletReviewTab({super.key});

  Future<void> _pickAndScanReceipt(BuildContext context, WidgetRef ref) async {
    final db = ref.read(v2DatabaseProvider);
    final ocrProvider = ref.read(receiptOcrProvider);
    if (db == null) return;

    if (!ocrProvider.supportsOfflineOcr) {
      openSnackbar(
        SnackbarMessage(
          icon: Icons.document_scanner_outlined,
          title: 'v2.tabs.ocr_mobile_only_title'.tr(),
          description: 'v2.tabs.ocr_mobile_only_desc'.tr(),
        ),
      );
      return;
    }

    final dynamic source = await openBottomSheet(
      context,
      PopupFramework(
        title: 'v2.tabs.scan_receipt_title'.tr(),
        child: Builder(
          builder: (sheetCtx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SettingsContainer(
                title: 'v2.tabs.take_receipt_photo'.tr(),
                description: 'v2.tabs.take_receipt_photo_desc'.tr(),
                icon: Icons.camera_alt_rounded,
                enableBorderRadius: true,
                onTap: () => Navigator.of(sheetCtx).pop(ImageSource.camera),
              ),
              const SizedBox(height: 8),
              SettingsContainer(
                title: 'v2.tabs.pick_receipt_photo'.tr(),
                description: 'v2.tabs.pick_receipt_photo_desc'.tr(),
                icon: Icons.photo_library_rounded,
                enableBorderRadius: true,
                onTap: () => Navigator.of(sheetCtx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source is! ImageSource || !context.mounted) return;

    final picked =
        await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (picked == null || !context.mounted) return;

    loadingIndeterminateKey.currentState?.setVisibility(true);
    try {
      final pipeline = ReceiptOcrPipeline(
        db: db,
        provider: ocrProvider,
        onLocalMutation: () =>
            ref.read(syncControllerProvider.notifier).notifyLocalMutation(),
      );
      final res = await pipeline.processImageToPending(picked.path);
      await ref.read(inboxSwipeControllerProvider.notifier).refresh();
      if (!context.mounted) return;
      if (res != null) {
        ref.read(v2LastOcrResultProvider.notifier).state = res;
        openSnackbar(
          SnackbarMessage(
            icon: Icons.document_scanner_rounded,
            title: 'v2.tabs.receipt_added_title'.tr(),
            description: res.parsed.merchantOrTitle,
          ),
        );
      }
    } finally {
      loadingIndeterminateKey.currentState?.setVisibility(false);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fullScreen = getIsFullScreen(context);
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: SafeArea(
        bottom: false,
        child: InboxSwipePage(
          embeddedInCashew: true,
          bottomListPadding: fullScreen ? 24 : 84,
          onScanReceiptTap: () => _pickAndScanReceipt(context, ref),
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

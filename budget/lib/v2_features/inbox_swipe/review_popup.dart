import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/receipt_ocr/share_intent_bridge.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

bool _hasShownAutoReviewOnLaunch = false;

/// Automatically shows the pending review popup once on app launch if there
/// are pending items waiting for approval.
Future<void> maybeShowAutoReviewPopupOnLaunch(BuildContext context) async {
  if (_hasShownAutoReviewOnLaunch || !context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  await container.read(inboxSwipeControllerProvider.notifier).refresh();
  if (!context.mounted) return;
  final pendingCount = container.read(inboxSwipeControllerProvider).pendingCount;
  if (pendingCount > 0) {
    _hasShownAutoReviewOnLaunch = true;
    await showPendingReviewPopup(context, showRemindLater: true);
  }
}

/// Opens the Auto-Transaction Review Queue as a popup modal sheet
/// with an optional "Remind me later" button.
Future<void> showPendingReviewPopup(
  BuildContext context, {
  bool showRemindLater = true,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final bg = isDark
          ? const Color(0xFF14161D)
          : Theme.of(sheetCtx).colorScheme.background;
      return Container(
        height: MediaQuery.sizeOf(sheetCtx).height * 0.88,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
              child: Row(
                children: [
                  const Icon(Icons.fact_check_rounded, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'v2.tabs.review_title'.tr(),
                      style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (showRemindLater)
                    TextButton.icon(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.schedule_rounded, size: 17),
                      label: Text(
                        context.locale.languageCode == 'vi'
                            ? 'Nhắc tôi sau'
                            : 'Remind me later',
                      ),
                    )
                  else
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: InboxSwipePage(
                embeddedInCashew: true,
                bottomListPadding: 24,
                onScanReceiptTap: () => _scanFromPopup(sheetCtx),
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _scanFromPopup(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final db = container.read(v2DatabaseProvider);
  final ocrProvider = container.read(receiptOcrProvider);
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
  final source = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)
      ? ImageSource.camera
      : ImageSource.gallery;
  final picked =
      await ImagePicker().pickImage(source: source, imageQuality: 85);
  if (picked == null || !context.mounted) return;
  loadingIndeterminateKey.currentState?.setVisibility(true);
  try {
    final pipeline = ReceiptOcrPipeline(
      db: db,
      provider: ocrProvider,
      onLocalMutation: () =>
          container.read(syncControllerProvider.notifier).notifyLocalMutation(),
    );
    final res = await pipeline.processImageToPending(picked.path);
    await container.read(inboxSwipeControllerProvider.notifier).refresh();
    if (!context.mounted) return;
    if (res != null) {
      container.read(v2LastOcrResultProvider.notifier).state = res;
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

/// Small square icon button placed at the top-right of HomeScreen to open
/// the Auto-Transaction Review popup anytime.
class TopRightReviewSquareButton extends ConsumerWidget {
  const TopRightReviewSquareButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount = ref.watch(
      inboxSwipeControllerProvider.select((s) => s.pendingCount),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Tooltip(
      message: 'v2.tabs.review_title'.tr(),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () => showPendingReviewPopup(context, showRemindLater: true),
          child: Badge.count(
            count: pendingCount,
            isLabelVisible: pendingCount > 0,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                color: pendingCount > 0
                    ? primary.withOpacity(isDark ? 0.22 : 0.14)
                    : (isDark
                        ? Colors.white.withOpacity(0.08)
                        : Colors.black.withOpacity(0.05)),
                border: Border.all(
                  color: pendingCount > 0
                      ? primary.withOpacity(0.45)
                      : (isDark
                          ? Colors.white.withOpacity(0.16)
                          : Colors.black.withOpacity(0.10)),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.fact_check_outlined,
                size: 19,
                color: pendingCount > 0
                    ? primary
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

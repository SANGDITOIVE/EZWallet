import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Opens the Auto-Transaction Review Queue as a Notion-styled modal sheet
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
      final canvasBg = isDark ? const Color(0xFF121212) : NotionColors.paperWarmth;
      final borderColor = isDark
          ? Colors.white.withOpacity(0.10)
          : NotionColors.hairlineBorder;
      final handleColor = isDark
          ? Colors.white.withOpacity(0.22)
          : NotionColors.inkBlack.withOpacity(0.16);
      final mutedText = isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite;

      return Container(
        height: MediaQuery.sizeOf(sheetCtx).height * 0.90,
        decoration: BoxDecoration(
          color: canvasBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(
            top: BorderSide(color: borderColor, width: 1),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: handleColor,
                borderRadius: BorderRadius.circular(NotionMetrics.radiusPill),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
              child: Row(
                children: [
                  Text(
                    'Auto Box',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : NotionColors.inkBlack,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    constraints: const BoxConstraints(
                      minWidth: NotionMetrics.minTapTarget,
                      minHeight: NotionMetrics.minTapTarget,
                    ),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: mutedText,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: borderColor),
            const Expanded(
              child: InboxSwipePage(
                embeddedInCashew: true,
                bottomListPadding: 24,
              ),
            ),
          ],
        ),
      );
    },
  );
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
    final isVi = context.locale.languageCode == 'vi';

    return Tooltip(
      message: isVi ? 'Duyệt giao dịch' : 'Review Transactions',
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
          onTap: () => showPendingReviewPopup(context, showRemindLater: true),
          child: Badge.count(
            count: pendingCount,
            isLabelVisible: pendingCount > 0,
            backgroundColor: NotionColors.coral,
            textColor: NotionColors.pureWhite,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
                color: pendingCount > 0
                    ? (isDark
                        ? NotionColors.notionBlue.withOpacity(0.22)
                        : NotionColors.skyTint)
                    : (isDark
                        ? Colors.white.withOpacity(0.08)
                        : NotionColors.pureWhite),
                border: Border.all(
                  color: pendingCount > 0
                      ? NotionColors.notionBlue.withOpacity(0.35)
                      : (isDark
                          ? Colors.white.withOpacity(0.14)
                          : NotionColors.hairlineBorder),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.fact_check_outlined,
                size: 19,
                color: pendingCount > 0
                    ? NotionColors.notionBlue
                    : (isDark ? Colors.white70 : NotionColors.charcoal),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/inbox_swipe/tablet_review_panel.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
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
  if (DemoModeManager.isActive) {
    DemoTourController.instance.notifyEvent(DemoTourEvents.pendingQueueOpened);
  }
  // Tablet (>= 600dp): edge-to-edge bottom panel (max 55%, up to 2 cards side-by-side).
  // Phone (< 600dp): original modal sheet preserved 100% identically.
  if (isTabletWindowOf(context)) {
    await showTabletPendingReviewPanel(context);
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final canvasBg = isDark ? const Color(0xFF121212) : ProTokens.light.bgBase;
      final borderColor = isDark
          ? Colors.white.withOpacity(0.10)
          : ProTokens.light.borderSubtle;
      final handleColor = isDark
          ? Colors.white.withOpacity(0.22)
          : ProTokens.light.textPrimary.withOpacity(0.16);
      final mutedText = isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary;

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
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Consumer(
                      builder: (context, ref, _) {
                        final count = ref.watch(
                          inboxSwipeControllerProvider
                              .select((s) => s.pendingCount),
                        );
                        final isVi = isVietnameseLocale(context);
                        final subtitle = isVi
                            ? (count > 0
                                ? '$count giao dịch chờ duyệt'
                                : '0 chờ duyệt')
                            : (count > 0 ? '$count pending' : '0 pending');
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isVi ? 'Duyệt giao dịch' : 'Review Queue',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NotionTypography.pageTitle(
                                color: isDark
                                    ? Colors.white
                                    : ProTokens.light.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: NotionTypography.caption(color: mutedText),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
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
                showTitle: false,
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pro = context.maybePro;
    final isDark = theme.brightness == Brightness.dark;
    final isVi = isVietnameseLocale(context);
    final accent = pro?.accent ?? scheme.primary;
    final bgIdle = pro?.surface ??
        (isDark ? Colors.white.withOpacity(0.08) : scheme.surface);
    final borderIdle = pro?.borderSubtle ??
        (isDark ? Colors.white.withOpacity(0.14) : scheme.outlineVariant);
    final iconIdle = pro?.textSecondary ?? scheme.onSurfaceVariant;
    final bgActive = accent.withOpacity(isDark ? 0.22 : 0.14);
    final borderActive = accent.withOpacity(isDark ? 0.42 : 0.34);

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
            backgroundColor: pro?.expense ?? ProTokens.light.expense,
            textColor: ProTokens.light.surface,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
                color: pendingCount > 0 ? bgActive : bgIdle,
                border: Border.all(
                  color: pendingCount > 0 ? borderActive : borderIdle,
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.fact_check_outlined,
                size: 19,
                color: pendingCount > 0 ? accent : iconIdle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

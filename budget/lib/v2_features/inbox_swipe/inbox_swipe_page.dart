import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../v2_core/theme/notion_tokens.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/v2_shimmer_and_empty.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../receipt_ocr/share_intent_bridge.dart';
import 'inbox_swipe_controller.dart';
import 'quick_edit_sheet.dart';
import 'tinder_card_swiper.dart';

class InboxSwipePage extends ConsumerWidget {
  final bool showTitle;
  final bool embeddedInCashew;
  final double bottomListPadding;

  const InboxSwipePage({
    super.key,
    this.showTitle = true,
    this.embeddedInCashew = false,
    this.bottomListPadding = 16,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(inboxSwipeControllerProvider);
    final controller = ref.read(inboxSwipeControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVi = context.locale.languageCode == 'vi';
    final borderColor = isDark
        ? Colors.white.withOpacity(0.10)
        : NotionColors.hairlineBorder;
    final primaryText = isDark ? Colors.white : NotionColors.inkBlack;
    final secondaryText =
        isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite;

    ref.listen<OcrIngestionResult?>(v2LastOcrResultProvider, (prev, next) {
      if (next == null || !next.parsed.needsManualReview) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(v2LastOcrResultProvider.notifier).state = null;
        final items = ref.read(inboxSwipeControllerProvider).items;
        final match = items.where((e) => e.primary.id == next.entry.id).toList();
        if (match.isNotEmpty) {
          _openQuickEdit(context, controller, match.first);
        }
      });
    });

    return Padding(
      padding: EdgeInsets.fromLTRB(
        NotionMetrics.screenPadding,
        embeddedInCashew ? 14 : 16,
        NotionMetrics.screenPadding,
        embeddedInCashew ? 12 : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTitle) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVi ? 'Duyệt giao dịch' : 'Review Queue',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NotionTypography.pageTitle(color: primaryText),
                      ),
                      const SizedBox(height: 6),
                      _PendingCountPill(
                        count: state.pendingCount,
                        isDark: isDark,
                        isVi: isVi,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _NotionViewModeSwitcher(
                  viewMode: state.viewMode,
                  isDark: isDark,
                  isVi: isVi,
                  onChanged: controller.setViewMode,
                ),
              ],
            ),
            const SizedBox(height: NotionMetrics.cardGap),
          ] else ...[
            Align(
              alignment: Alignment.centerRight,
              child: _NotionViewModeSwitcher(
                viewMode: state.viewMode,
                isDark: isDark,
                isVi: isVi,
                onChanged: controller.setViewMode,
              ),
            ),
            const SizedBox(height: NotionMetrics.cardGap),
          ],
          if (state.items.isNotEmpty &&
              state.viewMode == InboxViewMode.tinderDeck) ...[
            _GestureGuideStrip(
              isDark: isDark,
              isVi: isVi,
              borderColor: borderColor,
              secondaryText: secondaryText,
            ),
            const SizedBox(height: NotionMetrics.cardGap),
          ],
          if (state.ignoreSuggestion != null) ...[
            _IgnoreSuggestionCallout(
              displayTitle: state.ignoreSuggestion!.displayTitle,
              isDark: isDark,
              isVi: isVi,
              onAccept: () =>
                  controller.acceptIgnoreSuggestion(state.ignoreSuggestion!),
              onDismiss: controller.dismissIgnoreSuggestionBanner,
            ),
            const SizedBox(height: NotionMetrics.cardGap),
          ],
          Expanded(
            child: state.isLoading
                ? const V2SkeletonList()
                : state.items.isEmpty
                    ? _NotionEmptyReviewState(
                        isDark: isDark,
                        isVi: isVi,
                      )
                    : state.viewMode == InboxViewMode.tinderDeck
                        ? Center(
                            child: TinderCardSwiper(
                              items: state.items,
                              onSwipeRight: (item) =>
                                  _handleApprove(context, controller, item),
                              onSwipeLeft: (item) =>
                                  controller.dismissLeft(item),
                              onSwipeUpOrTap: (item) =>
                                  _openQuickEdit(context, controller, item),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.only(bottom: bottomListPadding),
                            itemCount: state.items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: NotionMetrics.cardGap),
                            itemBuilder: (context, index) {
                              final item = state.items[index];
                              return _NotionCompactReviewTile(
                                item: item,
                                categoryLabel: _categoryDisplay(
                                  item.primary.suggestedCategoryId,
                                ),
                                isDark: isDark,
                                onTap: () =>
                                    _openQuickEdit(context, controller, item),
                                onDismiss: () => controller.dismissLeft(item),
                                onApprove: () =>
                                    _handleApprove(context, controller, item),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleApprove(
    BuildContext context,
    InboxSwipeController controller,
    InboxCardItem item,
  ) async {
    if (item.primary.amountMinor <= 0) {
      await _openQuickEdit(context, controller, item);
      return;
    }
    final undo = await controller.approveRight(item);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            'v2.inbox.approved_snackbar'.tr(args: [
              VndAmountMapper.formatVnd(item.primary.amountMinor),
              item.primary.merchantOrTitle,
            ]),
          ),
          action: SnackBarAction(
            label: 'v2.common.undo'.tr(),
            onPressed: () => controller.undoApprove(undo),
          ),
        ),
      );
  }

  String _categoryDisplay(String? id) {
    switch (id) {
      case 'coffee':
        return 'v2.cat.coffee'.tr();
      case 'food':
        return 'v2.cat.food'.tr();
      case 'transport':
        return 'v2.cat.transport'.tr();
      case 'groceries':
        return 'v2.cat.groceries'.tr();
      case 'bills':
        return 'v2.cat.bills'.tr();
      case 'refund':
        return 'v2.cat.refund'.tr();
      case null:
      case 'other':
        return 'v2.cat.other'.tr();
      default:
        return id;
    }
  }

  Future<void> _openQuickEdit(
    BuildContext context,
    InboxSwipeController controller,
    InboxCardItem item,
  ) async {
    final result = await showModalBottomSheet<QuickEditResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickEditSheet(item: item),
    );
    if (result != null) {
      await controller.quickEdit(
        item,
        merchantOrTitle: result.merchantOrTitle,
        amountMinor: result.amountMinor,
        direction: result.direction,
        walletId: result.walletId,
        categoryId: result.categoryId,
        isRefund: result.isRefund,
      );
    }
  }
}

class _PendingCountPill extends StatelessWidget {
  final int count;
  final bool isDark;
  final bool isVi;

  const _PendingCountPill({
    required this.count,
    required this.isDark,
    required this.isVi,
  });

  @override
  Widget build(BuildContext context) {
    final hasItems = count > 0;
    final bg = hasItems
        ? (isDark
            ? NotionColors.marigold.withOpacity(0.20)
            : NotionColors.marigold.withOpacity(0.18))
        : (isDark ? Colors.white.withOpacity(0.08) : NotionColors.paperRail);
    final fg = hasItems
        ? (isDark ? NotionColors.marigold : const Color(0xFF8A5A00))
        : (isDark ? const Color(0xFFB5B2AD) : NotionColors.stone);
    final dotColor = hasItems ? NotionColors.marigold : NotionColors.stone;

    final label = isVi
        ? (hasItems ? '$count giao dịch chờ duyệt' : '0 chờ duyệt')
        : (hasItems ? '$count pending' : '0 pending');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: NotionSurface.pillDecoration(backgroundColor: bg),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: NotionTypography.caption(color: fg)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _NotionViewModeSwitcher extends StatelessWidget {
  final InboxViewMode viewMode;
  final bool isDark;
  final bool isVi;
  final ValueChanged<InboxViewMode> onChanged;

  const _NotionViewModeSwitcher({
    required this.viewMode,
    required this.isDark,
    required this.isVi,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final railBg =
        isDark ? Colors.white.withOpacity(0.08) : NotionColors.paperRail;
    final activeBg = isDark ? const Color(0xFF222222) : NotionColors.pureWhite;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.12)
        : NotionColors.hairlineBorder;
    final activeFg = isDark ? Colors.white : NotionColors.inkBlack;
    final inactiveFg = isDark ? const Color(0xFFA09D98) : NotionColors.graphite;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: railBg,
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton + 2),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SwitchTab(
            selected: viewMode == InboxViewMode.tinderDeck,
            icon: Icons.style_outlined,
            label: isVi ? 'Thẻ' : 'Cards',
            activeBg: activeBg,
            borderColor: borderColor,
            activeFg: activeFg,
            inactiveFg: inactiveFg,
            onTap: () => onChanged(InboxViewMode.tinderDeck),
          ),
          const SizedBox(width: 2),
          _SwitchTab(
            selected: viewMode == InboxViewMode.compactList,
            icon: Icons.view_list_rounded,
            label: isVi ? 'Danh sách' : 'List',
            activeBg: activeBg,
            borderColor: borderColor,
            activeFg: activeFg,
            inactiveFg: inactiveFg,
            onTap: () => onChanged(InboxViewMode.compactList),
          ),
        ],
      ),
    );
  }
}

class _SwitchTab extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final Color activeBg;
  final Color borderColor;
  final Color activeFg;
  final Color inactiveFg;
  final VoidCallback onTap;

  const _SwitchTab({
    required this.selected,
    required this.icon,
    required this.label,
    required this.activeBg,
    required this.borderColor,
    required this.activeFg,
    required this.inactiveFg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: NotionMetrics.motionFast,
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(NotionMetrics.radiusButton - 1),
          border: selected ? Border.all(color: borderColor, width: 1) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? activeFg : inactiveFg,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: NotionTypography.caption(
                color: selected ? activeFg : inactiveFg,
              ).copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GestureGuideStrip extends StatelessWidget {
  final bool isDark;
  final bool isVi;
  final Color borderColor;
  final Color secondaryText;

  const _GestureGuideStrip({
    required this.isDark,
    required this.isVi,
    required this.borderColor,
    required this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: NotionSurface.cardDecoration(
        context,
        borderColor: borderColor,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _GestureHintItem(
            dotColor: NotionColors.coral,
            text: isVi ? '← Bỏ qua' : '← Dismiss',
            textColor: secondaryText,
          ),
          _GestureHintItem(
            dotColor: NotionColors.marigold,
            text: isVi ? '↑ Sửa nhanh' : '↑ Edit',
            textColor: secondaryText,
          ),
          _GestureHintItem(
            dotColor: NotionColors.notionBlue,
            text: isVi ? 'Duyệt →' : 'Approve →',
            textColor: secondaryText,
          ),
        ],
      ),
    );
  }
}

class _GestureHintItem extends StatelessWidget {
  final Color dotColor;
  final String text;
  final Color textColor;

  const _GestureHintItem({
    required this.dotColor,
    required this.text,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: NotionTypography.caption(color: textColor)
              .copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _IgnoreSuggestionCallout extends StatelessWidget {
  final String displayTitle;
  final bool isDark;
  final bool isVi;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  const _IgnoreSuggestionCallout({
    required this.displayTitle,
    required this.isDark,
    required this.isVi,
    required this.onAccept,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark
        ? NotionColors.marigold.withOpacity(0.14)
        : NotionColors.marigold.withOpacity(0.14);
    final border = NotionColors.marigold.withOpacity(0.45);
    final textColor = isDark ? Colors.white : NotionColors.charcoal;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.filter_alt_outlined,
            color: Color(0xFFB37400),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'v2.inbox.ignore_suggestion_prompt'.tr(args: [displayTitle]),
              style: NotionTypography.bodySm(color: textColor),
            ),
          ),
          TextButton(
            onPressed: onAccept,
            style: TextButton.styleFrom(
              foregroundColor: NotionColors.notionBlue,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 38),
            ),
            child: Text(
              isVi ? 'Chặn' : 'Block',
              style: NotionTypography.button(color: NotionColors.notionBlue),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.close_rounded, size: 18, color: textColor),
          ),
        ],
      ),
    );
  }
}

class _NotionEmptyReviewState extends StatelessWidget {
  final bool isDark;
  final bool isVi;

  const _NotionEmptyReviewState({
    required this.isDark,
    required this.isVi,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? Colors.white.withOpacity(0.10)
        : NotionColors.hairlineBorder;
    final titleColor = isDark ? Colors.white : NotionColors.inkBlack;
    final bodyColor = isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite;

    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: NotionSurface.cardDecoration(
            context,
            borderColor: borderColor,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: isDark
                          ? NotionColors.notionBlue.withOpacity(0.16)
                          : NotionColors.skyTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: NotionColors.notionBlue.withOpacity(0.22),
                        width: 1,
                      ),
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      size: 32,
                      color: NotionColors.notionBlue,
                    ),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: NotionColors.marigold,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF161616)
                              : NotionColors.pureWhite,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: NotionColors.inkBlack,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: NotionSurface.pillDecoration(
                  backgroundColor: isDark
                      ? NotionColors.incomeGreen.withOpacity(0.18)
                      : NotionColors.incomeGreen.withOpacity(0.10),
                ),
                child: Text(
                  isVi ? 'Tất cả đã gọn gàng' : 'All clear',
                  style: NotionTypography.caption(
                    color: isDark
                        ? const Color(0xFF6EE7A0)
                        : NotionColors.incomeGreen,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isVi ? 'Không có giao dịch chờ duyệt' : 'No pending transactions',
                textAlign: TextAlign.center,
                style: NotionTypography.sectionTitle(color: titleColor),
              ),
              const SizedBox(height: 8),
              Text(
                isVi
                    ? 'Biến động số dư ngân hàng và giao dịch tự động sẽ xuất hiện tại đây để bạn vuốt duyệt nhanh.'
                    : 'Bank balance alerts and automatic transactions will appear here for quick one-swipe review.',
                textAlign: TextAlign.center,
                style: NotionTypography.bodySm(color: bodyColor),
              ),
              const SizedBox(height: 20),
              Divider(height: 1, thickness: 1, color: borderColor),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _FeaturePill(
                    icon: Icons.account_balance_outlined,
                    label: isVi ? 'Ngân hàng' : 'Bank sync',
                    bg: isDark
                        ? NotionColors.notionBlue.withOpacity(0.16)
                        : NotionColors.skyTint,
                    fg: NotionColors.notionBlue,
                  ),
                  _FeaturePill(
                    icon: Icons.auto_awesome_outlined,
                    label: isVi ? 'Tự phân loại' : 'Auto-tag',
                    bg: isDark
                        ? NotionColors.marigold.withOpacity(0.18)
                        : NotionColors.marigold.withOpacity(0.16),
                    fg: isDark
                        ? NotionColors.marigold
                        : const Color(0xFF8A5A00),
                  ),
                  _FeaturePill(
                    icon: Icons.swipe_right_outlined,
                    label: isVi ? 'Vuốt 1 chạm' : '1-swipe',
                    bg: isDark
                        ? NotionColors.incomeGreen.withOpacity(0.18)
                        : NotionColors.incomeGreen.withOpacity(0.10),
                    fg: isDark
                        ? const Color(0xFF6EE7A0)
                        : NotionColors.incomeGreen,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  const _FeaturePill({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: NotionSurface.pillDecoration(backgroundColor: bg),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: NotionTypography.caption(color: fg)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _NotionCompactReviewTile extends StatelessWidget {
  final InboxCardItem item;
  final String categoryLabel;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final VoidCallback onApprove;

  const _NotionCompactReviewTile({
    required this.item,
    required this.categoryLabel,
    required this.isDark,
    required this.onTap,
    required this.onDismiss,
    required this.onApprove,
  });

  @override
  Widget build(BuildContext context) {
    final p = item.primary;
    final isExpense = p.direction == 'expense';
    final isTransfer = item.isTransferPair;
    final hasAmount = p.amountMinor > 0;
    final accentColor = !hasAmount
        ? NotionColors.marigold
        : (isTransfer
            ? NotionColors.signalBlue
            : (isExpense ? NotionColors.coral : NotionColors.incomeGreen));
    final titleColor = isDark ? Colors.white : NotionColors.inkBlack;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.10)
        : NotionColors.hairlineBorder;

    return Container(
      padding: const EdgeInsets.all(NotionMetrics.cardPadding),
      decoration: NotionSurface.cardDecoration(
        context,
        borderColor: borderColor,
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accentColor.withOpacity(isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isTransfer
                    ? Icons.swap_horiz_rounded
                    : (isExpense
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded),
                size: 19,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.merchantOrTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NotionTypography.body(color: titleColor)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _MiniTag(
                        label: item.sourceLabel,
                        isDark: isDark,
                      ),
                      _MiniTag(
                        label: categoryLabel,
                        isDark: isDark,
                        tintedBlue: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 100),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    hasAmount
                        ? VndAmountMapper.formatVnd(
                            p.amountMinor,
                            showSign: !isTransfer,
                            isIncome: p.direction == 'income',
                          )
                        : '—',
                    style: V2Theme.tabularAmountStyle(
                      context,
                      fontSize: 15,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius:
                        BorderRadius.circular(NotionMetrics.radiusButton),
                    onTap: onDismiss,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.06)
                            : NotionColors.paperWarmth,
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusButton),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: NotionColors.coral,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius:
                        BorderRadius.circular(NotionMetrics.radiusButton),
                    onTap: onApprove,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: NotionColors.notionBlue,
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusButton),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: NotionColors.pureWhite,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final bool isDark;
  final bool tintedBlue;

  const _MiniTag({
    required this.label,
    required this.isDark,
    this.tintedBlue = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = tintedBlue
        ? (isDark
            ? NotionColors.notionBlue.withOpacity(0.18)
            : NotionColors.skyTint)
        : (isDark ? Colors.white.withOpacity(0.08) : NotionColors.paperRail);
    final fg = tintedBlue
        ? (isDark ? const Color(0xFF7AC0FF) : NotionColors.notionBlue)
        : (isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: NotionSurface.pillDecoration(backgroundColor: bg),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: NotionTypography.caption(color: fg).copyWith(fontSize: 11),
      ),
    );
  }
}

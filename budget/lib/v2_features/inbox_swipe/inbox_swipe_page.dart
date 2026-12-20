import 'package:budget/core/theme/pro_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../v2_core/brands/brand_catalog.dart';
import '../../v2_core/brands/brand_widgets.dart';
import '../../v2_core/theme/notion_tokens.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/v2_shimmer_and_empty.dart';
import '../../v2_core/widgets/distortion_wave.dart';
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
    final isVi = isVietnameseLocale(context);
    final ProTokens? pro = context.maybePro;
    final primaryText = pro?.textPrimary ??
        (isDark ? Colors.white : NotionColors.inkBlack);
    final secondaryText = pro?.textSecondary ??
        (isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite);

    ref.listen<OcrIngestionResult?>(v2LastOcrResultProvider, (prev, next) {
      if (next == null || !next.parsed.needsManualReview) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(v2LastOcrResultProvider.notifier).state = null;
        final items = ref.read(inboxSwipeControllerProvider).items;
        final match = items.where((e) => e.primary.id == next.entry.id).toList();
        if (match.isNotEmpty) {
          _openReviewAndApprove(context, controller, match.first);
        }
      });
    });

    final pendingSummary = isVi
        ? (state.pendingCount > 0
            ? '${state.pendingCount} giao dịch chờ duyệt'
            : '0 chờ duyệt')
        : (state.pendingCount > 0
            ? '${state.pendingCount} pending'
            : '0 pending');

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final isDeckMode = state.viewMode == InboxViewMode.tinderDeck;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        NotionMetrics.screenPadding,
        embeddedInCashew ? 10 : 12,
        NotionMetrics.screenPadding,
        isDeckMode
            ? (bottomSafe > 0 ? bottomSafe : 8)
            : (embeddedInCashew ? 12 : 16),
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
                      const SizedBox(height: 4),
                      Text(
                        pendingSummary,
                        style: NotionTypography.bodySm(color: secondaryText)
                            .copyWith(fontWeight: FontWeight.w500),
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
            const SizedBox(height: 10),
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
            const SizedBox(height: 10),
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
                        ? TinderCardSwiper(
                            items: state.items,
                            resolveWalletName: (walletId, {packageName}) =>
                                state.resolveWalletLabel(
                              walletId,
                              packageName: packageName,
                              fallbackLabel: 'v2.common.main_wallet'.tr(),
                            ),
                            onSwipeRight: (item) => _openReviewAndApprove(
                                context, controller, item),
                            onSwipeLeft: (item) => controller.dismissLeft(item),
                            onSwipeUpOrTap: (item) => _openReviewAndApprove(
                                context, controller, item),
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
                                walletLabel: state.resolveWalletLabel(
                                  item.primary.suggestedWalletId,
                                  packageName: item.primary.rawAppPkg,
                                  fallbackLabel: 'v2.common.main_wallet'.tr(),
                                ),
                                categoryLabel: _categoryDisplay(
                                  item.primary.suggestedCategoryId,
                                  state.categoryNamesByPk,
                                ),
                                isDark: isDark,
                                onTap: () => _openReviewAndApprove(
                                    context, controller, item),
                                onDismiss: () => controller.dismissLeft(item),
                                onApprove: () => _openReviewAndApprove(
                                    context, controller, item),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  /// Opens full transaction review/edit sheet. Tapping Done once saves and
  /// approves directly into the ledger without returning to Auto Box to
  /// approve a second time.
  Future<void> _openReviewAndApprove(
    BuildContext context,
    InboxSwipeController controller,
    InboxCardItem item,
  ) async {
    final result = await showModalBottomSheet<QuickEditResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickEditSheet(
        item: item,
        approveOnSave: true,
      ),
    );
    if (result == null) return;
    final undo = await controller.editAndApprove(
      item,
      merchantOrTitle: result.merchantOrTitle,
      amountMinor: result.amountMinor,
      direction: result.direction,
      walletId: result.walletId,
      categoryId: result.categoryId,
      isRefund: result.isRefund,
    );
    if (!context.mounted) return;
    showDistortionWaveOverlay(
      context,
      type: DistortionWaveType.horizontal,
      palette: DistortionWavePalette.green,
      waveStyle: DistortionWaveStyle.subtle,
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            'v2.inbox.approved_snackbar'.tr(args: [
              VndAmountMapper.formatVnd(result.amountMinor),
              result.merchantOrTitle,
            ]),
          ),
          action: SnackBarAction(
            label: 'v2.common.undo'.tr(),
            onPressed: () => controller.undoApprove(undo),
          ),
        ),
      );
  }

  String _categoryDisplay(String? id, Map<String, String> dbCategories) {
    if (id != null && dbCategories.containsKey(id)) {
      return dbCategories[id]!;
    }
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
                    ? 'Biến động số dư ngân hàng và giao dịch tự động sẽ xuất hiện tại đây để bạn kiểm tra và lưu nhanh.'
                    : 'Bank balance alerts and automatic transactions will appear here for quick review and saving.',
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
                    icon: Icons.fact_check_outlined,
                    label: isVi ? 'Kiểm tra & Lưu' : 'Review & Save',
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
  final String walletLabel;
  final String categoryLabel;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final VoidCallback onApprove;

  const _NotionCompactReviewTile({
    required this.item,
    required this.walletLabel,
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
    final brandId = BrandTagCodec.extractBrandIdFromNote(p.sanitizedSnippet);
    final isVoice =
        p.source == 'voice' || p.source == 'voice_pending_ai';

    return Container(
      padding: const EdgeInsets.all(NotionMetrics.cardPadding),
      decoration: NotionSurface.cardDecoration(
        context,
        borderColor: borderColor,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onTap,
                child: brandId != null
                    ? BrandIconWidget(brandId: brandId, size: 40)
                    : Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isTransfer
                              ? Icons.swap_horiz_rounded
                              : (isVoice
                                  ? Icons.mic_rounded
                                  : (isExpense
                                      ? Icons.arrow_upward_rounded
                                      : Icons.arrow_downward_rounded)),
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
                          if (isVoice)
                            _MiniTag(
                              label: p.source == 'voice_pending_ai'
                                  ? 'Chờ AI'
                                  : 'Giọng nói',
                              isDark: isDark,
                              tintedBlue: true,
                            ),
                          _MiniTag(
                            label: walletLabel,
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
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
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
                      fontSize: 15.5,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ReviewCardActionButtons(
            onDismiss: onDismiss,
            onApprove: onApprove,
            height: 42,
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

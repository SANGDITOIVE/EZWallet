import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/features/settings/pages/settings_control_center.dart';
import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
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
import '../../v2_core/widgets/vapour_dissolve.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../finamap/services/finamap_runtime.dart';
import '../finamap/services/finamap_storage_repository.dart';
import '../finamap/widgets/transaction_location_picker_block.dart';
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
        (isDark ? Colors.white : ProTokens.light.textPrimary);
    final secondaryText = pro?.textSecondary ??
        (isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary);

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
                            resolveCategoryName: (categoryId) =>
                                _categoryDisplay(
                              categoryId,
                              state.categoryNamesByPk,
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
                                isFirstForTour: index == 0,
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
    if (FinaMapRuntime.instance.isLocationPickerAvailable) {
      try {
        if (result.finaMapPin != null && undo.createdTransactionPks.isNotEmpty) {
          await TransactionLocationPickerBlock.persistLinkForTransaction(
            transactionPk: undo.createdTransactionPks.first,
            picked: result.finaMapPin,
          );
        }
        await FinaMapStorageRepository(controller.db)
            .removePendingHint(item.primary.id);
      } catch (_) {}
    }
    if (!context.mounted) return;
    if (DemoModeManager.isActive) {
      DemoTourController.instance.notifyEvent(DemoTourEvents.pendingApproved);
    }
    showDistortionWaveOverlay(
      context,
      type: DistortionWaveType.horizontal,
      palette: DistortionWavePalette.green,
      waveStyle: DistortionWaveStyle.subtle,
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
        // Never leak internal DB/demo IDs such as `demo-cat-groceries`.
        if (id.startsWith('demo-') || id.contains('_') || id.contains('-')) {
          return 'v2.cat.other'.tr();
        }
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
        isDark ? Colors.white.withOpacity(0.08) : ProTokens.light.bgElevated;
    final activeBg = isDark ? const Color(0xFF222222) : ProTokens.light.surface;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.12)
        : ProTokens.light.borderSubtle;
    final activeFg = isDark ? Colors.white : ProTokens.light.textPrimary;
    final inactiveFg = isDark ? const Color(0xFFA09D98) : ProTokens.light.textSecondary;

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
        ? ProTokens.light.warning.withOpacity(0.14)
        : ProTokens.light.warning.withOpacity(0.14);
    final border = ProTokens.light.warning.withOpacity(0.45);
    final textColor = isDark ? Colors.white : ProTokens.light.textPrimary;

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
              foregroundColor: Color(0xFF0075DE),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 38),
            ),
            child: Text(
              isVi ? 'Chặn' : 'Block',
              style: NotionTypography.button(color: Color(0xFF0075DE)),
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
    final ProTokens pro = context.pro;
    final titleColor =
        pro.textPrimary;
    final bodyColor =
        pro.textSecondary;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FeatureSceneMedia(
                scene: OnboardingMediaScene.notifications,
                height: 184,
                borderRadius: BorderRadius.circular(20),
                showBottomScrim: true,
                alignment: const Alignment(0, -0.15),
                borderColor: pro.borderSubtle,
              ),
              const SizedBox(height: 16),
              Text(
                isVi ? 'Không có giao dịch chờ duyệt' : 'No pending transactions',
                textAlign: TextAlign.center,
                style: NotionTypography.sectionTitle(color: titleColor).copyWith(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isVi
                    ? 'Giao dịch tự động từ ngân hàng sẽ hiển thị ở đây.'
                    : 'Automatic bank transactions will appear here.',
                textAlign: TextAlign.center,
                style: NotionTypography.bodySm(color: bodyColor),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: pro.textPrimary,
                  side: BorderSide(color: pro.borderSubtle),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  shape: const StadiumBorder(),
                ),
                onPressed: () =>
                    openSettingsHub(context, SettingHub.automation),
                child: Text(
                  isVi ? 'Thiết lập tự động đọc' : 'Set up auto-capture',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotionCompactReviewTile extends StatefulWidget {
  final InboxCardItem item;
  final String walletLabel;
  final String categoryLabel;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final VoidCallback onApprove;
  final bool isFirstForTour;

  const _NotionCompactReviewTile({
    required this.item,
    required this.walletLabel,
    required this.categoryLabel,
    required this.isDark,
    required this.onTap,
    required this.onDismiss,
    required this.onApprove,
    this.isFirstForTour = false,
  });

  @override
  State<_NotionCompactReviewTile> createState() =>
      _NotionCompactReviewTileState();
}

class _NotionCompactReviewTileState extends State<_NotionCompactReviewTile> {
  final GlobalKey _tileVapourKey = GlobalKey();
  bool _dismissing = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final walletLabel = widget.walletLabel;
    final categoryLabel = widget.categoryLabel;
    final isDark = widget.isDark;
    final onTap = widget.onTap;
    final onDismiss = widget.onDismiss;
    final onApprove = widget.onApprove;
    final p = item.primary;
    final isExpense = p.direction == 'expense';
    final isTransfer = item.isTransferPair;
    final hasAmount = p.amountMinor > 0;
    final accentColor = !hasAmount
        ? ProTokens.light.warning
        : (isTransfer
            ? ProTokens.light.info
            : (isExpense ? ProTokens.light.expense : ProTokens.light.income));
    final titleColor = isDark ? Colors.white : ProTokens.light.textPrimary;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.10)
        : ProTokens.light.borderSubtle;
    final brandId = BrandTagCodec.extractBrandIdFromNote(p.sanitizedSnippet);
    final isVoice =
        p.source == 'voice' || p.source == 'voice_pending_ai';

    return RepaintBoundary(
      key: _tileVapourKey,
      child: Container(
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
            onDismiss: () async {
              if (_dismissing) return;
              _dismissing = true;
              await triggerVapourDissolve(context, _tileVapourKey);
              _dismissing = false;
              onDismiss();
            },
            onApprove: onApprove,
            highlightApproveForTour: widget.isFirstForTour,
            height: 42,
          ),
        ],
      ),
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
            ? Color(0xFF0075DE).withOpacity(0.18)
            : Color(0xFFE6F3FE))
        : (isDark ? Colors.white.withOpacity(0.08) : ProTokens.light.bgElevated);
    final fg = tintedBlue
        ? (isDark ? const Color(0xFF7AC0FF) : Color(0xFF0075DE))
        : (isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary);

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

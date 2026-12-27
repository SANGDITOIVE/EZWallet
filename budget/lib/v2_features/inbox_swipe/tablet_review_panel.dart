// Path: lib/v2_features/inbox_swipe/tablet_review_panel.dart
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/app_insets.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/quick_edit_sheet.dart';
import 'package:budget/v2_features/inbox_swipe/tinder_card_swiper.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shows the redesigned edge-to-edge **Tablet Review Queue Panel** (fixes E8).
///
/// Strictly called only on non-compact windows (`width >= 600dp`). Phone uses
/// the original `showModalBottomSheet` path untouched.
Future<void> showTabletPendingReviewPanel(BuildContext context) async {
  tabletDockSuppressionCount.value++;
  try {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color barrierColor = Colors.black.withOpacity(
      isDark
          ? DockTokens.panelScrimOpacityDark
          : DockTokens.panelScrimOpacityLight,
    );
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: false,
      enableDrag: true,
      isDismissible: true,
      backgroundColor: Colors.transparent,
      barrierColor: barrierColor,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      builder: (BuildContext sheetCtx) => const TabletReviewQueuePanel(),
    );
  } finally {
    tabletDockSuppressionCount.value =
        math.max(0, tabletDockSuppressionCount.value - 1);
  }
}

/// Edge-to-edge bottom panel for approving/dismissing pending transactions on
/// tablet: max 55% window height, compact ~224dp when empty, unified single-row
/// header (`Title + N pending` | `Cards/List + X`), up to 2 cards side-by-side.
class TabletReviewQueuePanel extends ConsumerWidget {
  const TabletReviewQueuePanel({
    super.key,
    this.itemsOverride,
    this.viewModeOverride,
    this.onViewModeChanged,
    this.onApproveOverride,
    this.onDismissOverride,
    this.onCloseOverride,
  });

  /// Optional test overrides so layout can be verified deterministically with
  /// 0 / 1 / 2 / 5 / 50 items without SQLite setup.
  final List<InboxCardItem>? itemsOverride;
  final InboxViewMode? viewModeOverride;
  final ValueChanged<InboxViewMode>? onViewModeChanged;
  final ValueChanged<InboxCardItem>? onApproveOverride;
  final ValueChanged<InboxCardItem>? onDismissOverride;
  final VoidCallback? onCloseOverride;

  Future<void> _openReviewAndApprove(
    BuildContext context,
    InboxSwipeController controller,
    InboxCardItem item,
  ) async {
    final QuickEditResult? result = await showModalBottomSheet<QuickEditResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickEditSheet(
        item: item,
        approveOnSave: true,
      ),
    );
    if (result == null) return;
    await controller.editAndApprove(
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool usingOverrides = itemsOverride != null;
    final InboxSwipeState? liveState =
        usingOverrides ? null : ref.watch(inboxSwipeControllerProvider);
    final InboxSwipeController? controller = usingOverrides
        ? null
        : ref.read(inboxSwipeControllerProvider.notifier);

    final List<InboxCardItem> items = itemsOverride ?? liveState!.items;
    final InboxViewMode viewMode =
        viewModeOverride ?? liveState?.viewMode ?? InboxViewMode.tinderDeck;
    final bool isLoading = usingOverrides ? false : liveState!.isLoading;
    final IgnoreRuleSuggestion? ignoreSuggestion =
        usingOverrides ? null : liveState!.ignoreSuggestion;

    final Size windowSize = MediaQuery.sizeOf(context);
    final AppInsets insets = AppInsetsBridge.of(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ProTokens? pro = context.maybePro;
    final DockSkin skin = DockSkin.of(context);
    final bool isVi = isVietnameseLocale(context);
    final bool shouldAnimate = ProExperienceScope.shouldAnimate(context);

    final Color canvasBg = pro?.bgElevated2 ??
        (isDark ? const Color(0xFF141418) : ProTokens.light.surface);
    final Color borderColor = pro?.borderSubtle ??
        (isDark
            ? Colors.white.withOpacity(0.12)
            : ProTokens.light.borderSubtle);
    final Color handleColor = pro?.textTertiary.withOpacity(0.45) ??
        (isDark
            ? Colors.white.withOpacity(0.24)
            : ProTokens.light.textPrimary.withOpacity(0.18));
    final Color primaryText = pro?.textPrimary ??
        (isDark ? Colors.white : ProTokens.light.textPrimary);
    final Color mutedText = pro?.textSecondary ??
        (isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary);

    final double maxPanelHeight =
        windowSize.height * DockTokens.reviewPanelMaxHeightRatio;
    final double bottomClearance = math.max(12.0, insets.bottom + 8.0);
    final bool isEmpty = !isLoading && items.isEmpty;
    final double targetHeight = isEmpty
        ? math.min(maxPanelHeight, DockTokens.reviewPanelEmptyHeight + insets.bottom)
        : maxPanelHeight;

    final String titleText = isVi ? 'Duyệt giao dịch' : 'Review Queue';
    final String subtitleText = isVi
        ? (items.isNotEmpty
            ? '${items.length} giao dịch chờ duyệt'
            : '0 chờ duyệt')
        : (items.isNotEmpty ? '${items.length} pending' : '0 pending');

    void handleClose() {
      if (onCloseOverride != null) {
        onCloseOverride!();
      } else {
        Navigator.of(context).maybePop();
      }
    }

    void handleModeChange(InboxViewMode next) {
      HapticService.instance.play(Haptic.select);
      if (onViewModeChanged != null) {
        onViewModeChanged!(next);
      } else {
        controller?.setViewMode(next);
      }
    }

    String resolveWallet(String? walletId, {String? packageName}) {
      if (liveState != null) {
        return liveState.resolveWalletLabel(
          walletId,
          packageName: packageName,
          fallbackLabel: 'v2.common.main_wallet'.tr(),
        );
      }
      return walletId ?? (isVi ? 'Ví chính' : 'Main wallet');
    }

    String resolveCategory(String? id) {
      if (liveState != null &&
          id != null &&
          liveState.categoryNamesByPk.containsKey(id)) {
        return liveState.categoryNamesByPk[id]!;
      }
      if (id == null ||
          id.startsWith('demo-') ||
          id.contains('_') ||
          id.contains('-')) {
        return isVi ? 'Khác' : 'Other';
      }
      return id;
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): handleClose,
      },
      child: Focus(
        autofocus: true,
        child: AnimatedContainer(
          duration: shouldAnimate ? const Duration(milliseconds: 220) : Duration.zero,
          curve: Curves.easeOutCubic,
          width: double.infinity,
          height: targetHeight,
          decoration: BoxDecoration(
            color: canvasBg,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(skin.panelRadius),
            ),
            border: Border(top: BorderSide(color: borderColor, width: 1.0)),
            boxShadow: skin.shadow,
          ),
          child: Column(
            children: <Widget>[
              const SizedBox(height: 10),
              // Drag handle
              Container(
                width: DockTokens.reviewPanelHandleWidth,
                height: DockTokens.reviewPanelHandleHeight,
                decoration: BoxDecoration(
                  color: handleColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              // Unified single-row header: Title + count (left) | Cards/List + Close (right)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  DockTokens.reviewPanelHorizontalPadding + insets.left,
                  10,
                  12 + insets.right,
                  10,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              titleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NotionTypography.cardTitle(color: primaryText)
                                  .copyWith(fontSize: 20, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: items.isNotEmpty
                                  ? (pro?.accentSoft ??
                                      Theme.of(context)
                                          .colorScheme
                                          .primaryContainer)
                                  : (isDark
                                      ? Colors.white.withOpacity(0.08)
                                      : ProTokens.light.bgElevated),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              subtitleText,
                              style: NotionTypography.caption(
                                color: items.isNotEmpty
                                    ? (pro?.brandLimeText ??
                                        Theme.of(context).colorScheme.primary)
                                    : mutedText,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _TabletViewModeSwitcher(
                      mode: viewMode,
                      isVi: isVi,
                      isDark: isDark,
                      pro: pro,
                      onChanged: handleModeChange,
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: isVi ? 'Đóng' : 'Close',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: handleClose,
                      icon: Icon(Icons.close_rounded, color: mutedText, size: 22),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: borderColor),
              // Suggestion banner if user dismissed the same merchant 2x
              if (ignoreSuggestion != null && controller != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    DockTokens.reviewPanelHorizontalPadding + insets.left,
                    10,
                    DockTokens.reviewPanelHorizontalPadding + insets.right,
                    0,
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    decoration: BoxDecoration(
                      color: ProTokens.light.warning.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: ProTokens.light.warning.withOpacity(0.45),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.filter_alt_outlined,
                          color: Color(0xFFB37400),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'v2.inbox.ignore_suggestion_prompt'
                                .tr(args: <String>[ignoreSuggestion.displayTitle]),
                            style: NotionTypography.bodySm(color: primaryText),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              controller.acceptIgnoreSuggestion(ignoreSuggestion),
                          child: Text(isVi ? 'Chặn' : 'Block'),
                        ),
                        IconButton(
                          onPressed: controller.dismissIgnoreSuggestionBanner,
                          icon: Icon(Icons.close_rounded,
                              size: 18, color: primaryText),
                        ),
                      ],
                    ),
                  ),
                ),
              // Main content area
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    DockTokens.reviewPanelHorizontalPadding + insets.left,
                    14,
                    DockTokens.reviewPanelHorizontalPadding + insets.right,
                    bottomClearance,
                  ),
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : isEmpty
                          ? _TabletEmptyReviewState(
                              isVi: isVi,
                              isDark: isDark,
                              primaryText: primaryText,
                              mutedText: mutedText,
                            )
                          : LayoutBuilder(
                              builder: (BuildContext context, BoxConstraints box) {
                                if (viewMode == InboxViewMode.tinderDeck) {
                                  final int maxVisible = box.maxWidth >=
                                          DockTokens.reviewPanelTwoCardMinWidth
                                      ? 2
                                      : 1;
                                  final List<InboxCardItem> visible =
                                      items.take(maxVisible).toList();
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      for (int i = 0; i < visible.length; i++) ...<Widget>[
                                        if (i > 0)
                                          const SizedBox(
                                            width: DockTokens.reviewPanelCardGap,
                                          ),
                                        Expanded(
                                          child: AnimatedSwitcher(
                                            duration: shouldAnimate
                                                ? const Duration(milliseconds: 240)
                                                : Duration.zero,
                                            transitionBuilder: (
                                              Widget child,
                                              Animation<double> anim,
                                            ) {
                                              return FadeTransition(
                                                opacity: anim,
                                                child: SlideTransition(
                                                  position: Tween<Offset>(
                                                    begin: const Offset(0.08, 0),
                                                    end: Offset.zero,
                                                  ).animate(
                                                    CurvedAnimation(
                                                      parent: anim,
                                                      curve: Curves.easeOutCubic,
                                                    ),
                                                  ),
                                                  child: child,
                                                ),
                                              );
                                            },
                                            child: _TabletReviewCard(
                                              key: ValueKey<String>(
                                                'tablet_review_card_${visible[i].primary.id}',
                                              ),
                                              item: visible[i],
                                              indexLabel:
                                                  '${i + 1}/${items.length}',
                                              walletLabel: resolveWallet(
                                                visible[i].primary.suggestedWalletId,
                                                packageName:
                                                    visible[i].primary.rawAppPkg,
                                              ),
                                              categoryLabel: resolveCategory(
                                                visible[i].primary.suggestedCategoryId,
                                              ),
                                              isDark: isDark,
                                              isVi: isVi,
                                              pro: pro,
                                              onApprove: () {
                                                HapticService.instance
                                                    .play(Haptic.press);
                                                if (onApproveOverride != null) {
                                                  onApproveOverride!(visible[i]);
                                                } else if (controller != null) {
                                                  _openReviewAndApprove(
                                                    context,
                                                    controller,
                                                    visible[i],
                                                  );
                                                }
                                              },
                                              onDismiss: () {
                                                HapticService.instance
                                                    .play(Haptic.tap);
                                                if (onDismissOverride != null) {
                                                  onDismissOverride!(visible[i]);
                                                } else {
                                                  controller
                                                      ?.dismissLeft(visible[i]);
                                                }
                                              },
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  );
                                }

                                // List mode: 2 columns on wide panels (>= 900dp), 1 column otherwise.
                                final bool twoCols = box.maxWidth >=
                                    DockTokens.reviewPanelTwoColListMinWidth;
                                if (!twoCols) {
                                  return ListView.separated(
                                    itemCount: items.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (BuildContext context, int i) {
                                      final InboxCardItem item = items[i];
                                      return _TabletReviewListRow(
                                        item: item,
                                        walletLabel: resolveWallet(
                                          item.primary.suggestedWalletId,
                                          packageName: item.primary.rawAppPkg,
                                        ),
                                        categoryLabel: resolveCategory(
                                          item.primary.suggestedCategoryId,
                                        ),
                                        isDark: isDark,
                                        pro: pro,
                                        onApprove: () {
                                          if (onApproveOverride != null) {
                                            onApproveOverride!(item);
                                          } else if (controller != null) {
                                            _openReviewAndApprove(
                                                context, controller, item);
                                          }
                                        },
                                        onDismiss: () {
                                          if (onDismissOverride != null) {
                                            onDismissOverride!(item);
                                          } else {
                                            controller?.dismissLeft(item);
                                          }
                                        },
                                      );
                                    },
                                  );
                                }

                                return GridView.builder(
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing:
                                        DockTokens.reviewPanelCardGap,
                                    mainAxisSpacing: 12,
                                    mainAxisExtent: 124,
                                  ),
                                  itemCount: items.length,
                                  itemBuilder: (BuildContext context, int i) {
                                    final InboxCardItem item = items[i];
                                    return _TabletReviewListRow(
                                      item: item,
                                      walletLabel: resolveWallet(
                                        item.primary.suggestedWalletId,
                                        packageName: item.primary.rawAppPkg,
                                      ),
                                      categoryLabel: resolveCategory(
                                        item.primary.suggestedCategoryId,
                                      ),
                                      isDark: isDark,
                                      pro: pro,
                                      onApprove: () {
                                        if (onApproveOverride != null) {
                                          onApproveOverride!(item);
                                        } else if (controller != null) {
                                          _openReviewAndApprove(
                                              context, controller, item);
                                        }
                                      },
                                      onDismiss: () {
                                        if (onDismissOverride != null) {
                                          onDismissOverride!(item);
                                        } else {
                                          controller?.dismissLeft(item);
                                        }
                                      },
                                    );
                                  },
                                );
                              },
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

class _TabletViewModeSwitcher extends StatelessWidget {
  const _TabletViewModeSwitcher({
    required this.mode,
    required this.isVi,
    required this.isDark,
    required this.pro,
    required this.onChanged,
  });

  final InboxViewMode mode;
  final bool isVi;
  final bool isDark;
  final ProTokens? pro;
  final ValueChanged<InboxViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final Color railBg = pro?.surface ??
        (isDark ? Colors.white.withOpacity(0.08) : ProTokens.light.bgElevated);
    final Color activeBg = pro?.bgElevated2 ??
        (isDark ? const Color(0xFF222228) : ProTokens.light.surface);
    final Color borderColor = pro?.borderSubtle ??
        (isDark
            ? Colors.white.withOpacity(0.12)
            : ProTokens.light.borderSubtle);
    final Color activeFg = pro?.textPrimary ??
        (isDark ? Colors.white : ProTokens.light.textPrimary);
    final Color inactiveFg = pro?.textSecondary ??
        (isDark ? const Color(0xFFA09D98) : ProTokens.light.textSecondary);

    Widget tab({
      required bool selected,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: selected ? Border.all(color: borderColor) : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 16, color: selected ? activeFg : inactiveFg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: NotionTypography.caption(
                    color: selected ? activeFg : inactiveFg,
                  ).copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: railBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          tab(
            selected: mode == InboxViewMode.tinderDeck,
            icon: Icons.style_outlined,
            label: isVi ? 'Thẻ' : 'Cards',
            onTap: () => onChanged(InboxViewMode.tinderDeck),
          ),
          const SizedBox(width: 2),
          tab(
            selected: mode == InboxViewMode.compactList,
            icon: Icons.view_list_rounded,
            label: isVi ? 'Danh sách' : 'List',
            onTap: () => onChanged(InboxViewMode.compactList),
          ),
        ],
      ),
    );
  }
}

class _TabletEmptyReviewState extends StatelessWidget {
  const _TabletEmptyReviewState({
    required this.isVi,
    required this.isDark,
    required this.primaryText,
    required this.mutedText,
  });

  final bool isVi;
  final bool isDark;
  final Color primaryText;
  final Color mutedText;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.06)
                  : Colors.black.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.inbox_outlined,
              size: 26,
              color: mutedText,
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isVi
                      ? 'Không có giao dịch chờ duyệt'
                      : 'No pending transactions',
                  style: NotionTypography.cardTitle(color: primaryText)
                      .copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  isVi
                      ? 'Giao dịch tự động từ ngân hàng sẽ hiển thị tại đây.'
                      : 'Automatic bank transactions will appear here.',
                  style: NotionTypography.bodySm(color: mutedText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletReviewCard extends StatefulWidget {
  const _TabletReviewCard({
    super.key,
    required this.item,
    required this.indexLabel,
    required this.walletLabel,
    required this.categoryLabel,
    required this.isDark,
    required this.isVi,
    required this.pro,
    required this.onApprove,
    required this.onDismiss,
  });

  final InboxCardItem item;
  final String indexLabel;
  final String walletLabel;
  final String categoryLabel;
  final bool isDark;
  final bool isVi;
  final ProTokens? pro;
  final VoidCallback onApprove;
  final VoidCallback onDismiss;

  @override
  State<_TabletReviewCard> createState() => _TabletReviewCardState();
}

class _TabletReviewCardState extends State<_TabletReviewCard> {
  final GlobalKey _cardVapourKey = GlobalKey();
  bool _dismissing = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final indexLabel = widget.indexLabel;
    final walletLabel = widget.walletLabel;
    final categoryLabel = widget.categoryLabel;
    final isDark = widget.isDark;
    final isVi = widget.isVi;
    final pro = widget.pro;
    final onApprove = widget.onApprove;
    final onDismiss = widget.onDismiss;
    final p = item.primary;
    final bool isExpense = p.direction == 'expense';
    final bool isTransfer = item.isTransferPair;
    final bool isRefund = item.isRefund;
    final bool hasAmount = p.amountMinor > 0;

    final Color accentColor = !hasAmount
        ? (pro?.warning ?? ProTokens.light.warning)
        : (isTransfer
            ? (pro?.info ?? ProTokens.light.info)
            : (isExpense
                ? (pro?.expense ?? ProTokens.light.expense)
                : (pro?.income ?? ProTokens.light.income)));

    final String directionLabel = !hasAmount
        ? (isVi ? 'CẦN NHẬP SỐ TIỀN' : 'AMOUNT REQUIRED')
        : (isTransfer
            ? (isVi ? 'CHUYỂN KHOẢN' : 'TRANSFER')
            : (isRefund
                ? (isVi ? 'HOÀN TIỀN' : 'REFUND')
                : (isExpense
                    ? (isVi ? 'CHI TIÊU' : 'EXPENSE')
                    : (isVi ? 'THU NHẬP' : 'INCOME'))));

    final String formattedAmount = hasAmount
        ? VndAmountMapper.formatVnd(
            p.amountMinor,
            showSign: !isTransfer,
            isIncome: !isExpense,
          )
        : 'v2.inbox.amount_required'.tr();

    final Color cardBg = pro?.surface ??
        (isDark ? const Color(0xFF1C1C22) : ProTokens.light.bgBase);
    final Color borderColor = pro?.borderSubtle ??
        (isDark
            ? Colors.white.withOpacity(0.10)
            : ProTokens.light.borderSubtle);
    final Color titleColor = pro?.textPrimary ??
        (isDark ? Colors.white : ProTokens.light.textPrimary);
    final Color mutedColor = pro?.textSecondary ??
        (isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary);
    final String? brandId =
        BrandTagCodec.extractBrandIdFromNote(p.sanitizedSnippet);
    final String snippet =
        BrandTagCodec.stripBrandTagFromNote(p.sanitizedSnippet);
    final bool showSnippet = snippet.isNotEmpty &&
        snippet.toLowerCase() != p.merchantOrTitle.trim().toLowerCase();

    return RepaintBoundary(
      key: _cardVapourKey,
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.0),
        ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(height: 4, color: accentColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withOpacity(isDark ? 0.20 : 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    directionLabel,
                                    style: NotionTypography.caption(color: accentColor)
                                        .copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  indexLabel,
                                  style: NotionTypography.caption(color: mutedColor)
                                      .copyWith(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formattedAmount,
                                style: V2Theme.tabularAmountStyle(
                                  context,
                                  fontSize: 28,
                                  color: accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                if (brandId != null) ...<Widget>[
                                  BrandIconWidget(brandId: brandId, size: 24),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    p.merchantOrTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: NotionTypography.cardTitle(color: titleColor)
                                        .copyWith(fontSize: 16),
                                  ),
                                ),
                              ],
                            ),
                            if (showSnippet) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                snippet,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: NotionTypography.caption(color: mutedColor),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: <Widget>[
                                _CompactTag(label: walletLabel, muted: mutedColor, isDark: isDark),
                                _CompactTag(label: categoryLabel, muted: mutedColor, isDark: isDark),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ReviewCardActionButtons(
                      onDismiss: () async {
                        if (_dismissing) return;
                        _dismissing = true;
                        await triggerVapourDissolve(context, _cardVapourKey);
                        _dismissing = false;
                        onDismiss();
                      },
                      onApprove: onApprove,
                      height: 48,
                    ),
                  ],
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

class _TabletReviewListRow extends StatefulWidget {
  const _TabletReviewListRow({
    required this.item,
    required this.walletLabel,
    required this.categoryLabel,
    required this.isDark,
    required this.pro,
    required this.onApprove,
    required this.onDismiss,
  });

  final InboxCardItem item;
  final String walletLabel;
  final String categoryLabel;
  final bool isDark;
  final ProTokens? pro;
  final VoidCallback onApprove;
  final VoidCallback onDismiss;

  @override
  State<_TabletReviewListRow> createState() => _TabletReviewListRowState();
}

class _TabletReviewListRowState extends State<_TabletReviewListRow> {
  final GlobalKey _rowVapourKey = GlobalKey();
  bool _dismissing = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final walletLabel = widget.walletLabel;
    final categoryLabel = widget.categoryLabel;
    final isDark = widget.isDark;
    final pro = widget.pro;
    final onApprove = widget.onApprove;
    final onDismiss = widget.onDismiss;
    final p = item.primary;
    final bool isExpense = p.direction == 'expense';
    final bool isTransfer = item.isTransferPair;
    final bool hasAmount = p.amountMinor > 0;
    final Color accentColor = !hasAmount
        ? (pro?.warning ?? ProTokens.light.warning)
        : (isTransfer
            ? (pro?.info ?? ProTokens.light.info)
            : (isExpense
                ? (pro?.expense ?? ProTokens.light.expense)
                : (pro?.income ?? ProTokens.light.income)));
    final Color bg = pro?.surface ??
        (isDark ? const Color(0xFF1C1C22) : ProTokens.light.bgBase);
    final Color border = pro?.borderSubtle ??
        (isDark
            ? Colors.white.withOpacity(0.10)
            : ProTokens.light.borderSubtle);
    final Color titleColor = pro?.textPrimary ??
        (isDark ? Colors.white : ProTokens.light.textPrimary);
    final Color mutedColor = pro?.textSecondary ??
        (isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary);

    return RepaintBoundary(
      key: _rowVapourKey,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      p.merchantOrTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NotionTypography.body(color: titleColor)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$walletLabel · $categoryLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NotionTypography.caption(color: mutedColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                hasAmount
                    ? VndAmountMapper.formatVnd(
                        p.amountMinor,
                        showSign: !isTransfer,
                        isIncome: !isExpense,
                      )
                    : '—',
                style: V2Theme.tabularAmountStyle(
                  context,
                  fontSize: 16,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ReviewCardActionButtons(
            onDismiss: () async {
              if (_dismissing) return;
              _dismissing = true;
              await triggerVapourDissolve(context, _rowVapourKey);
              _dismissing = false;
              onDismiss();
            },
            onApprove: onApprove,
            height: 40,
          ),
        ],
      ),
      ),
    );
  }
}

class _CompactTag extends StatelessWidget {
  const _CompactTag({
    required this.label,
    required this.muted,
    required this.isDark,
  });

  final String label;
  final Color muted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.08)
            : Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: NotionTypography.caption(color: muted).copyWith(fontSize: 11),
      ),
    );
  }
}

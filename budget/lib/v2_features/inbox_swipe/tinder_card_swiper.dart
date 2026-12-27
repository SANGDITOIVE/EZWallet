import 'package:budget/core/theme/pro_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';

import '../../v2_core/brands/brand_catalog.dart';
import '../../v2_core/brands/brand_widgets.dart';
import '../../v2_core/theme/notion_tokens.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/vapour_dissolve.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'inbox_swipe_controller.dart';

enum SwipeActionDirection { rightApprove, leftDismiss, upEdit }

/// Clean stacked review deck with explicit rectangular Dismiss (red X) and
/// Review & Approve (green check) buttons. Swipe gestures are intentionally
/// disabled for deliberate, mistake-free transaction review.
class TinderCardSwiper extends StatefulWidget {
  final List<InboxCardItem> items;
  final ValueChanged<InboxCardItem> onSwipeRight;
  final ValueChanged<InboxCardItem> onSwipeLeft;
  final ValueChanged<InboxCardItem> onSwipeUpOrTap;
  final String Function(String? walletId, {String? packageName})?
      resolveWalletName;
  final String Function(String? categoryId)? resolveCategoryName;

  const TinderCardSwiper({
    super.key,
    required this.items,
    required this.onSwipeRight,
    required this.onSwipeLeft,
    required this.onSwipeUpOrTap,
    this.resolveWalletName,
    this.resolveCategoryName,
  });

  @override
  State<TinderCardSwiper> createState() => _TinderCardSwiperState();
}

class _TinderCardSwiperState extends State<TinderCardSwiper> {
  final Map<String, GlobalKey> _cardKeys = <String, GlobalKey>{};
  String? _dismissingId;

  GlobalKey _keyFor(String id) =>
      _cardKeys.putIfAbsent(id, () => GlobalKey());

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final visible = items.take(3).toList();
    final totalCount = items.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double cardWidth = constraints.maxWidth.clamp(0.0, 480.0);
        final double cardHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 460.0;

        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: cardWidth,
            height: cardHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (int i = visible.length - 1; i >= 0; i--)
                  if (i == 0)
                    RepaintBoundary(
                      key: _keyFor(visible[0].primary.id),
                      child: _PendingCardView(
                        key: ValueKey('review_top_${visible[0].primary.id}'),
                        item: visible[0],
                        stackIndex: 1,
                        stackTotal: totalCount,
                        resolveWalletName: widget.resolveWalletName,
                        resolveCategoryName: widget.resolveCategoryName,
                        onApproveTap: () {
                          V2Motion.mediumHaptic();
                          widget.onSwipeRight(visible[0]);
                        },
                        onDismissTap: () async {
                          final item = visible[0];
                          if (_dismissingId == item.primary.id) return;
                          _dismissingId = item.primary.id;
                          V2Motion.lightHaptic();
                          await triggerVapourDissolve(
                            context,
                            _keyFor(item.primary.id),
                          );
                          _cardKeys.remove(item.primary.id);
                          _dismissingId = null;
                          widget.onSwipeLeft(item);
                        },
                      ),
                    )
                  else
                    IgnorePointer(
                      key: ValueKey('review_bg_${visible[i].primary.id}'),
                      child: AnimatedContainer(
                        duration: NotionMetrics.motionFast,
                        curve: Curves.easeOut,
                        transform: Matrix4.identity()
                          ..translate(0.0, -i * 4.0)
                          ..scale(1.0 - (i * 0.03)),
                        transformAlignment: Alignment.topCenter,
                        child: Opacity(
                          opacity: (1.0 - i * 0.24).clamp(0.45, 1.0),
                          child: _PendingCardView(
                            item: visible[i],
                            stackIndex: i + 1,
                            stackTotal: totalCount,
                            resolveWalletName: widget.resolveWalletName,
                            resolveCategoryName: widget.resolveCategoryName,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PendingCardView extends StatelessWidget {
  final InboxCardItem item;
  final int stackIndex;
  final int stackTotal;
  final VoidCallback? onApproveTap;
  final VoidCallback? onDismissTap;
  final String Function(String? walletId, {String? packageName})?
      resolveWalletName;
  final String Function(String? categoryId)? resolveCategoryName;

  const _PendingCardView({
    super.key,
    required this.item,
    required this.stackIndex,
    required this.stackTotal,
    this.onApproveTap,
    this.onDismissTap,
    this.resolveWalletName,
    this.resolveCategoryName,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVi = isVietnameseLocale(context);
    final p = item.primary;
    final isExpense = p.direction == 'expense';
    final isTransfer = item.isTransferPair;
    final isRefund = item.isRefund;
    final hasAmount = p.amountMinor > 0;

    final Color accentColor = !hasAmount
        ? ProTokens.light.warning
        : (isTransfer
            ? ProTokens.light.info
            : (isRefund
                ? ProTokens.light.income
                : (isExpense ? ProTokens.light.expense : ProTokens.light.income)));

    final String directionLabel = !hasAmount
        ? (isVi ? 'CẦN NHẬP SỐ TIỀN' : 'AMOUNT REQUIRED')
        : (isTransfer
            ? (isVi ? 'CHUYỂN KHOẢN' : 'TRANSFER')
            : (isRefund
                ? (isVi ? 'HOÀN TIỀN' : 'REFUND')
                : (isExpense
                    ? (isVi ? 'CHI TIÊU' : 'EXPENSE')
                    : (isVi ? 'THU NHẬP' : 'INCOME'))));

    final formattedAmount = hasAmount
        ? VndAmountMapper.formatVnd(
            p.amountMinor,
            showSign: !isTransfer,
            isIncome: !isExpense,
          )
        : 'v2.inbox.amount_required'.tr();

    String resolveWallet(String? id, String? pkg, String fallback) {
      if (resolveWalletName != null) {
        return resolveWalletName!(id, packageName: pkg);
      }
      if (id != null && id.isNotEmpty && !id.startsWith('wallet_')) {
        return id;
      }
      return fallback;
    }

    final walletLabel = (isTransfer && item.paired != null)
        ? '${resolveWallet(p.suggestedWalletId, p.rawAppPkg, 'v2.inbox.source_wallet'.tr())} → ${resolveWallet(item.paired!.suggestedWalletId, item.paired!.rawAppPkg, 'v2.inbox.dest_wallet'.tr())}'
        : resolveWallet(
            p.suggestedWalletId,
            p.rawAppPkg,
            'v2.common.main_wallet'.tr(),
          );

    final baseBorder = isDark
        ? Colors.white.withOpacity(0.10)
        : ProTokens.light.borderSubtle;
    final cardBg = isDark ? const Color(0xFF161616) : ProTokens.light.surface;
    final titleColor = isDark ? Colors.white : ProTokens.light.textPrimary;
    final bodyColor = isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary;
    final stoneColor = isDark ? const Color(0xFF8E8B86) : ProTokens.light.textTertiary;
    final calloutBg =
        isDark ? Colors.white.withOpacity(0.05) : ProTokens.light.bgBase;

    final brandId = BrandTagCodec.extractBrandIdFromNote(p.sanitizedSnippet);
    final snippet = BrandTagCodec.stripBrandTagFromNote(p.sanitizedSnippet);
    final showSnippet = snippet.isNotEmpty &&
        snippet.toLowerCase() != p.merchantOrTitle.trim().toLowerCase();
    final isVoice =
        p.source == 'voice' || p.source == 'voice_pending_ai';

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
        border: Border.all(color: baseBorder, width: 1.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(NotionMetrics.radiusCard - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 4, color: accentColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  NotionMetrics.cardPadding,
                  NotionMetrics.cardPadding,
                  NotionMetrics.cardPadding,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Row 1: Source tag + timestamp + stack index
                            Row(
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: NotionSurface.pillDecoration(
                                      backgroundColor: accentColor
                                          .withOpacity(isDark ? 0.20 : 0.12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isTransfer
                                              ? Icons.swap_horiz_rounded
                                              : (isVoice
                                                  ? Icons.mic_rounded
                                                  : (isRefund
                                                      ? Icons.replay_rounded
                                                      : Icons
                                                          .account_balance_outlined)),
                                          size: 13,
                                          color: accentColor,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            item.sourceLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: NotionTypography.caption(
                                              color: accentColor,
                                            ).copyWith(
                                                fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatTime(context, p.occurredAt),
                                  style: NotionTypography.caption(
                                      color: stoneColor),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: NotionSurface.pillDecoration(
                                    backgroundColor: isDark
                                        ? Colors.white.withOpacity(0.08)
                                        : ProTokens.light.bgElevated,
                                  ),
                                  child: Text(
                                    '$stackIndex/$stackTotal',
                                    style: NotionTypography.caption(
                                      color: bodyColor,
                                    ).copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            // Hero Amount Block
                            Text(
                              directionLabel,
                              style: NotionTypography.caption(color: stoneColor)
                                  .copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formattedAmount,
                                style: V2Theme.tabularAmountStyle(
                                  context,
                                  fontSize: 32,
                                  color: accentColor,
                                ).copyWith(letterSpacing: -0.8),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Divider(height: 1, thickness: 1, color: baseBorder),
                            const SizedBox(height: 14),
                            // Merchant title + optional brand logo
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (brandId != null) ...[
                                  BrandIconWidget(brandId: brandId, size: 28),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Text(
                                    p.merchantOrTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: NotionTypography.sectionTitle(
                                        color: titleColor),
                                  ),
                                ),
                              ],
                            ),
                            if (showSnippet) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: calloutBg,
                                  borderRadius: BorderRadius.circular(
                                      NotionMetrics.radiusButton),
                                  border:
                                      Border.all(color: baseBorder, width: 1),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Icon(
                                        Icons.notes_rounded,
                                        size: 14,
                                        color: stoneColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        snippet,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: NotionTypography.bodySm(
                                            color: bodyColor),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            // Metadata tags
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _TagPill(
                                  icon: isTransfer
                                      ? Icons.swap_horiz_rounded
                                      : Icons.account_balance_wallet_outlined,
                                  label: walletLabel,
                                  isDark: isDark,
                                ),
                                _TagPill(
                                  icon: Icons.sell_outlined,
                                  label: _categoryDisplay(p.suggestedCategoryId),
                                  isDark: isDark,
                                  tintedBlue: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (onApproveTap != null && onDismissTap != null)
                      // 2 equal-width rectangular icon-only buttons pinned to bottom:
                      // Left = big X on red, Right = big Check on green
                      ReviewCardActionButtons(
                        onDismiss: onDismissTap!,
                        onApprove: onApproveTap!,
                        highlightApproveForTour: stackIndex == 1,
                        height: 52,
                      )
                    else
                      const SizedBox(height: 52),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _categoryDisplay(String? id) {
    if (resolveCategoryName != null) {
      return resolveCategoryName!(id);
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

  String _formatTime(BuildContext context, DateTime dt) {
    final local = dt.toLocal();
    final locale = safeLocaleOf(context).toString();
    return DateFormat.Md(locale).add_Hm().format(local);
  }
}

/// Shared 2-button rectangular action bar for Auto Box cards:
/// Left = big white X on red background (no text)
/// Right = big white checkmark on green background (no text)
class ReviewCardActionButtons extends StatelessWidget {
  final VoidCallback onDismiss;
  final VoidCallback onApprove;
  final double height;
  final bool highlightApproveForTour;

  const ReviewCardActionButtons({
    super.key,
    required this.onDismiss,
    required this.onApprove,
    this.height = 48,
    this.highlightApproveForTour = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: height,
            child: Semantics(
              button: true,
              label: 'v2.inbox.dismiss'.tr(),
              child: Material(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onDismiss,
                  child: const Center(
                    child: Icon(
                      Icons.close_rounded,
                      size: 28,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DemoTourTarget(
            id: DemoTourTargetIds.pendingApproveBtn,
            enabled: highlightApproveForTour,
            borderRadius: 10,
            child: SizedBox(
              height: height,
              child: Semantics(
                button: true,
                label: 'v2.inbox.approve'.tr(),
                child: Material(
                  color: const Color(0xFF16A34A),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onApprove,
                    child: const Center(
                      child: Icon(
                        Icons.circle_outlined,
                        size: 25,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TagPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final bool tintedBlue;

  const _TagPill({
    required this.icon,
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
        : (isDark ? Colors.white.withOpacity(0.06) : ProTokens.light.bgBase);
    final fg = tintedBlue
        ? (isDark ? const Color(0xFF7AC0FF) : Color(0xFF0075DE))
        : (isDark ? const Color(0xFFB5B2AD) : ProTokens.light.textSecondary);
    final border = tintedBlue
        ? Color(0xFF0075DE).withOpacity(0.22)
        : (isDark
            ? Colors.white.withOpacity(0.10)
            : ProTokens.light.borderSubtle);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: NotionSurface.pillDecoration(
        backgroundColor: bg,
        borderColor: border,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NotionTypography.caption(color: fg)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

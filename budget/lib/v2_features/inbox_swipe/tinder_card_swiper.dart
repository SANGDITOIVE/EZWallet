import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../v2_core/theme/notion_tokens.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'inbox_swipe_controller.dart';

enum SwipeActionDirection { rightApprove, leftDismiss, upEdit }

/// 60/120fps physics-based Notion Editorial Card Stack.
class TinderCardSwiper extends StatefulWidget {
  final List<InboxCardItem> items;
  final ValueChanged<InboxCardItem> onSwipeRight;
  final ValueChanged<InboxCardItem> onSwipeLeft;
  final ValueChanged<InboxCardItem> onSwipeUpOrTap;

  const TinderCardSwiper({
    super.key,
    required this.items,
    required this.onSwipeRight,
    required this.onSwipeLeft,
    required this.onSwipeUpOrTap,
  });

  @override
  State<TinderCardSwiper> createState() => _TinderCardSwiperState();
}

class _TinderCardSwiperState extends State<TinderCardSwiper>
    with SingleTickerProviderStateMixin {
  Offset _dragOffset = Offset.zero;
  late final AnimationController _resetController;
  Animation<Offset>? _springAnim;
  bool _crossedThreshold = false;
  bool _isDragging = false;

  static const double _swipeThresholdX = 110.0;
  static const double _swipeThresholdY = -95.0;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (_springAnim != null) {
          setState(() => _dragOffset = _springAnim!.value);
        }
      });
  }

  @override
  void didUpdateWidget(covariant TinderCardSwiper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.isNotEmpty &&
        widget.items.isNotEmpty &&
        oldWidget.items.first.primary.id != widget.items.first.primary.id) {
      _resetController.stop();
      _dragOffset = Offset.zero;
      _crossedThreshold = false;
      _isDragging = false;
    }
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _animateBack() {
    _springAnim = _resetController.drive(
      Tween<Offset>(begin: _dragOffset, end: Offset.zero),
    );
    _resetController.animateWith(
      SpringSimulation(V2Motion.cardSpring, 0, 1, 0),
    );
  }

  void _onPanStart(DragStartDetails details) {
    _resetController.stop();
    setState(() => _isDragging = true);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    _resetController.stop();
    setState(() {
      _dragOffset += details.delta;
    });
    final nowCrossed = _dragOffset.dx.abs() >= _swipeThresholdX ||
        _dragOffset.dy <= _swipeThresholdY;
    if (nowCrossed && !_crossedThreshold) {
      _crossedThreshold = true;
      V2Motion.selectionHaptic();
    } else if (!nowCrossed && _crossedThreshold) {
      _crossedThreshold = false;
    }
  }

  void _onPanEnd(DragEndDetails details) {
    setState(() => _isDragging = false);
    if (widget.items.isEmpty) return;
    final top = widget.items.first;

    if (_dragOffset.dx >= _swipeThresholdX) {
      V2Motion.mediumHaptic();
      setState(() => _dragOffset = Offset.zero);
      widget.onSwipeRight(top);
      return;
    }
    if (_dragOffset.dx <= -_swipeThresholdX) {
      V2Motion.lightHaptic();
      setState(() => _dragOffset = Offset.zero);
      widget.onSwipeLeft(top);
      return;
    }
    if (_dragOffset.dy <= _swipeThresholdY) {
      V2Motion.selectionHaptic();
      _animateBack();
      widget.onSwipeUpOrTap(top);
      return;
    }
    _animateBack();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final visible = widget.items.take(3).toList();
    final totalCount = widget.items.length;

    return Stack(
      alignment: Alignment.center,
      children: [
        for (int i = visible.length - 1; i >= 0; i--)
          if (i == 0)
            MouseRegion(
              cursor: _isDragging
                  ? SystemMouseCursors.grabbing
                  : SystemMouseCursors.grab,
              child: GestureDetector(
                key: ValueKey('swipe_top_${visible[0].primary.id}'),
                onTap: () => widget.onSwipeUpOrTap(visible[0]),
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: Transform.translate(
                  offset: _dragOffset,
                  child: Transform.rotate(
                    angle: (_dragOffset.dx / 1100).clamp(-0.18, 0.18),
                    child: _PendingCardView(
                      item: visible[0],
                      dragOffset: _dragOffset,
                      stackIndex: 1,
                      stackTotal: totalCount,
                      onApproveTap: () {
                        V2Motion.mediumHaptic();
                        widget.onSwipeRight(visible[0]);
                      },
                      onDismissTap: () {
                        V2Motion.lightHaptic();
                        widget.onSwipeLeft(visible[0]);
                      },
                      onEditTap: () => widget.onSwipeUpOrTap(visible[0]),
                    ),
                  ),
                ),
              ),
            )
          else
            IgnorePointer(
              key: ValueKey('swipe_bg_${visible[i].primary.id}'),
              child: AnimatedContainer(
                duration: NotionMetrics.motionFast,
                curve: Curves.easeOut,
                transform: Matrix4.identity()
                  ..translate(0.0, i * 14.0)
                  ..scale(1.0 - (i * 0.04)),
                transformAlignment: Alignment.center,
                child: Opacity(
                  opacity: (1.0 - i * 0.24).clamp(0.45, 1.0),
                  child: _PendingCardView(
                    item: visible[i],
                    dragOffset: Offset.zero,
                    stackIndex: i + 1,
                    stackTotal: totalCount,
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _PendingCardView extends StatelessWidget {
  final InboxCardItem item;
  final Offset dragOffset;
  final int stackIndex;
  final int stackTotal;
  final VoidCallback? onApproveTap;
  final VoidCallback? onDismissTap;
  final VoidCallback? onEditTap;

  const _PendingCardView({
    required this.item,
    required this.dragOffset,
    required this.stackIndex,
    required this.stackTotal,
    this.onApproveTap,
    this.onDismissTap,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVi = context.locale.languageCode == 'vi';
    final p = item.primary;
    final isExpense = p.direction == 'expense';
    final isTransfer = item.isTransferPair;
    final isRefund = item.isRefund;
    final hasAmount = p.amountMinor > 0;

    final Color accentColor = !hasAmount
        ? NotionColors.marigold
        : (isTransfer
            ? NotionColors.signalBlue
            : (isRefund
                ? NotionColors.incomeGreen
                : (isExpense ? NotionColors.coral : NotionColors.incomeGreen)));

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

    final walletLabel = (isTransfer && item.paired != null)
        ? '${p.suggestedWalletId ?? 'v2.inbox.source_wallet'.tr()} → ${item.paired!.suggestedWalletId ?? 'v2.inbox.dest_wallet'.tr()}'
        : (p.suggestedWalletId ?? 'v2.common.main_wallet'.tr());

    final approveAlpha = (dragOffset.dx / 110).clamp(0.0, 1.0);
    final dismissAlpha = (-dragOffset.dx / 110).clamp(0.0, 1.0);
    final editAlpha = (-dragOffset.dy / 95).clamp(0.0, 1.0);

    final baseBorder = isDark
        ? Colors.white.withOpacity(0.10)
        : NotionColors.hairlineBorder;
    Color activeBorder = baseBorder;
    if (approveAlpha > 0.25) {
      activeBorder = NotionColors.notionBlue.withOpacity(0.55);
    } else if (dismissAlpha > 0.25) {
      activeBorder = NotionColors.coral.withOpacity(0.55);
    } else if (editAlpha > 0.25) {
      activeBorder = NotionColors.marigold.withOpacity(0.65);
    }

    final cardBg = isDark ? const Color(0xFF161616) : NotionColors.pureWhite;
    final titleColor = isDark ? Colors.white : NotionColors.inkBlack;
    final bodyColor = isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite;
    final stoneColor = isDark ? const Color(0xFF8E8B86) : NotionColors.stone;
    final calloutBg =
        isDark ? Colors.white.withOpacity(0.05) : NotionColors.paperWarmth;

    final snippet = p.sanitizedSnippet.trim();
    final showSnippet =
        snippet.isNotEmpty && snippet.toLowerCase() != p.merchantOrTitle.trim().toLowerCase();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440, minHeight: 330),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(NotionMetrics.radiusCard),
          border: Border.all(
            color: activeBorder,
            width: activeBorder == baseBorder ? 1.0 : 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(NotionMetrics.radiusCard - 1),
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top flat semantic accent bar (3px, no gradient)
                  Container(height: 4, color: accentColor),
                  Padding(
                    padding: const EdgeInsets.all(NotionMetrics.cardPadding),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row 1: Source pill + timestamp + stack index
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: NotionSurface.pillDecoration(
                                  backgroundColor:
                                      accentColor.withOpacity(isDark ? 0.20 : 0.12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isTransfer
                                          ? Icons.swap_horiz_rounded
                                          : (isRefund
                                              ? Icons.replay_rounded
                                              : Icons.account_balance_outlined),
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
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _formatTime(context, p.occurredAt),
                              style: NotionTypography.caption(color: stoneColor),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: NotionSurface.pillDecoration(
                                backgroundColor: isDark
                                    ? Colors.white.withOpacity(0.08)
                                    : NotionColors.paperRail,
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
                        // Merchant title
                        Text(
                          p.merchantOrTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: NotionTypography.sectionTitle(color: titleColor),
                        ),
                        if (showSnippet) ...[
                          const SizedBox(height: 10),
                          // Notion-style warm paper callout note
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: calloutBg,
                              borderRadius: BorderRadius.circular(
                                  NotionMetrics.radiusButton),
                              border: Border.all(color: baseBorder, width: 1),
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
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        NotionTypography.bodySm(color: bodyColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        // Metadata pill tags (9999px)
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
                        if (onApproveTap != null) ...[
                          const SizedBox(height: 18),
                          // Bottom tactile action bar (min 46px tap targets)
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: OutlinedButton.icon(
                                    onPressed: onDismissTap,
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: isDark
                                          ? Colors.white.withOpacity(0.04)
                                          : NotionColors.paperWarmth,
                                      foregroundColor: NotionColors.coral,
                                      side: BorderSide(
                                        color: baseBorder,
                                        width: 1,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                            NotionMetrics.radiusButton),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                    ),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: NotionColors.coral,
                                    ),
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'v2.inbox.dismiss'.tr(),
                                        style: NotionTypography.button(
                                          color: NotionColors.coral,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 46,
                                height: 46,
                                child: Tooltip(
                                  message: 'v2.inbox.quick_edit'.tr(),
                                  child: Material(
                                    color: isDark
                                        ? NotionColors.notionBlue
                                            .withOpacity(0.18)
                                        : NotionColors.skyTint,
                                    borderRadius: BorderRadius.circular(
                                        NotionMetrics.radiusButton),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(
                                          NotionMetrics.radiusButton),
                                      onTap: onEditTap,
                                      child: const Icon(
                                        Icons.edit_outlined,
                                        size: 19,
                                        color: NotionColors.notionBlue,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: FilledButton.icon(
                                    onPressed: onApproveTap,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: NotionColors.notionBlue,
                                      foregroundColor: NotionColors.pureWhite,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                            NotionMetrics.radiusButton),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                    ),
                                    icon: const Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                    ),
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'v2.inbox.approve'.tr(),
                                        style: NotionTypography.button(
                                          color: NotionColors.pureWhite,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              // Swipe Stamps
              if (approveAlpha > 0.15)
                Positioned(
                  top: 18,
                  left: 16,
                  child: Opacity(
                    opacity: approveAlpha,
                    child: Transform.rotate(
                      angle: -0.08,
                      child: _StampBadge(
                        label: 'v2.inbox.stamp_approve'.tr(),
                        color: NotionColors.notionBlue,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
              if (dismissAlpha > 0.15)
                Positioned(
                  top: 18,
                  right: 16,
                  child: Opacity(
                    opacity: dismissAlpha,
                    child: Transform.rotate(
                      angle: 0.08,
                      child: _StampBadge(
                        label: 'v2.inbox.stamp_dismiss'.tr(),
                        color: NotionColors.coral,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
              if (editAlpha > 0.20)
                Positioned(
                  bottom: 72,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Opacity(
                      opacity: editAlpha,
                      child: _StampBadge(
                        label: 'v2.inbox.stamp_edit'.tr(),
                        color: NotionColors.saffron,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
            ],
          ),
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

  String _formatTime(BuildContext context, DateTime dt) {
    final local = dt.toLocal();
    final locale = context.locale.toString();
    return DateFormat.Md(locale).add_Hm().format(local);
  }
}

class _StampBadge extends StatelessWidget {
  final String label;
  final Color color;
  final bool isDark;

  const _StampBadge({
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xEE161616) : const Color(0xF5FFFFFF),
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(NotionMetrics.radiusButton),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: NotionTypography.fontFamily,
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
        ),
      ),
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
            ? NotionColors.notionBlue.withOpacity(0.18)
            : NotionColors.skyTint)
        : (isDark ? Colors.white.withOpacity(0.06) : NotionColors.paperWarmth);
    final fg = tintedBlue
        ? (isDark ? const Color(0xFF7AC0FF) : NotionColors.notionBlue)
        : (isDark ? const Color(0xFFB5B2AD) : NotionColors.graphite);
    final border = tintedBlue
        ? NotionColors.notionBlue.withOpacity(0.22)
        : (isDark
            ? Colors.white.withOpacity(0.10)
            : NotionColors.hairlineBorder);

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

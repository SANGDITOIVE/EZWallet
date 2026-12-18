import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import 'inbox_swipe_controller.dart';

enum SwipeActionDirection { rightApprove, leftDismiss, upEdit }

/// 60/120fps physics-based Tinder Card Stack (`kehoach.md` Phase 4).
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
                    angle: (_dragOffset.dx / 1100).clamp(-0.22, 0.22),
                    child: _PendingCardView(
                      item: visible[0],
                      dragOffset: _dragOffset,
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
                duration: V2Motion.fast,
                curve: V2Motion.easeOut,
                transform: Matrix4.identity()
                  ..translate(0.0, i * 12.0)
                  ..scale(1.0 - (i * 0.04)),
                transformAlignment: Alignment.center,
                child: Opacity(
                  opacity: (1.0 - i * 0.22).clamp(0.4, 1.0),
                  child: _PendingCardView(
                    item: visible[i],
                    dragOffset: Offset.zero,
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
  final VoidCallback? onApproveTap;
  final VoidCallback? onDismissTap;
  final VoidCallback? onEditTap;

  const _PendingCardView({
    required this.item,
    required this.dragOffset,
    this.onApproveTap,
    this.onDismissTap,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final p = item.primary;
    final isExpense = p.direction == 'expense';
    final isTransfer = item.isTransferPair;
    final isRefund = item.isRefund;

    final hasAmount = p.amountMinor > 0;
    final amountColor = !hasAmount
        ? c.warning
        : (isTransfer ? c.transfer : (isExpense ? c.expense : c.income));
    final formattedAmount = hasAmount
        ? VndAmountMapper.formatVnd(
            p.amountMinor,
            showSign: !isTransfer,
            isIncome: !isExpense,
          )
        : 'v2.inbox.amount_required'.tr();

    final badgeColor = isTransfer
        ? c.transfer
        : (isRefund ? c.income : c.accent);

    final walletLabel = (isTransfer && item.paired != null)
        ? '${p.suggestedWalletId ?? 'v2.inbox.source_wallet'.tr()} → ${item.paired!.suggestedWalletId ?? 'v2.inbox.dest_wallet'.tr()}'
        : (p.suggestedWalletId ?? 'v2.common.main_wallet'.tr());

    final approveAlpha = (dragOffset.dx / 110).clamp(0.0, 1.0);
    final dismissAlpha = (-dragOffset.dx / 110).clamp(0.0, 1.0);
    final editAlpha = (-dragOffset.dy / 95).clamp(0.0, 1.0);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440, minHeight: 310),
      child: V2GlassContainer(
        padding: const EdgeInsets.all(20),
        child: Stack(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: badgeColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          item.sourceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatTime(context, p.occurredAt),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formattedAmount,
                    style: V2Theme.tabularAmountStyle(
                      context,
                      fontSize: 30,
                      color: amountColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  p.merchantOrTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  p.sanitizedSnippet,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TagPill(
                      icon: isTransfer
                          ? Icons.swap_horiz_rounded
                          : Icons.account_balance_wallet_outlined,
                      label: walletLabel,
                    ),
                    _TagPill(
                      icon: Icons.category_outlined,
                      label: _categoryDisplay(p.suggestedCategoryId),
                    ),
                  ],
                ),
                if (onApproveTap != null) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onDismissTap,
                          style: OutlinedButton.styleFrom(
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                          ),
                          icon: Icon(Icons.close_rounded,
                              color: c.expense, size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('v2.inbox.dismiss'.tr(),
                                style: TextStyle(color: c.expense)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        onPressed: onEditTap,
                        tooltip: 'v2.inbox.quick_edit'.tr(),
                        constraints:
                            const BoxConstraints(minWidth: 38, minHeight: 38),
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onApproveTap,
                          style: FilledButton.styleFrom(
                            backgroundColor: c.income,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                          ),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('v2.inbox.approve'.tr()),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            if (approveAlpha > 0.15)
              Positioned(
                top: 8,
                left: 8,
                child: Opacity(
                  opacity: approveAlpha,
                  child: _StampBadge(
                      label: 'v2.inbox.stamp_approve'.tr(), color: c.income),
                ),
              ),
            if (dismissAlpha > 0.15)
              Positioned(
                top: 8,
                right: 8,
                child: Opacity(
                  opacity: dismissAlpha,
                  child: _StampBadge(
                      label: 'v2.inbox.stamp_dismiss'.tr(), color: c.expense),
                ),
              ),
            if (editAlpha > 0.2)
              Positioned(
                bottom: 8,
                left: 0,
                right: 0,
                child: Center(
                  child: Opacity(
                    opacity: editAlpha,
                    child: _StampBadge(
                        label: 'v2.inbox.stamp_edit'.tr(), color: c.warning),
                  ),
                ),
              ),
          ],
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

  const _StampBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _TagPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surfaceBase,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: c.textSecondary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

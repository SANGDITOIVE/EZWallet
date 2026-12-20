// Path: lib/features/subscriptions/string_cut/subscription_string_screen.dart
import 'dart:async';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pocket_components.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/widgets/status_bar_progressive_blur.dart';
import 'package:flutter/material.dart';

import 'cancel_basket.dart';
import 'cancel_sheet.dart';
import 'hanging_card.dart';
import 'subscription_cancel_controller.dart';
import 'subscription_toast.dart';
import 'subscription_vm.dart';

/// Màn hình Subscriptions "Cắt dây" (String Cut):
/// dùng chung logic/cử chỉ/vật lý cho cả **OKX** và **Pocket Glass**,
/// chỉ khác skin qua [ProTokens] (`t.isPocket`).
class SubscriptionStringScreen extends StatefulWidget {
  const SubscriptionStringScreen({
    super.key,
    required this.items,
    required this.formatMoney,
    this.accountName,
    this.accountBalanceText,
    this.onConfirmCancel,
    this.onUndoCancel,
    this.onViewDetails,
    this.onSwitchToListView,
    this.onAddSubscription,
    this.isVi = true,
  });

  final List<SubscriptionVM> items;
  final String Function(double amount) formatMoney;
  final String? accountName;
  final String? accountBalanceText;
  final Future<void> Function(List<SubscriptionVM> items, CancelTiming timing)?
      onConfirmCancel;
  final Future<void> Function(List<SubscriptionVM> items, CancelTiming timing)?
      onUndoCancel;
  final void Function(SubscriptionVM item)? onViewDetails;
  final VoidCallback? onSwitchToListView;
  final VoidCallback? onAddSubscription;
  final bool isVi;

  @override
  State<SubscriptionStringScreen> createState() =>
      _SubscriptionStringScreenState();
}

class _SubscriptionStringScreenState extends State<SubscriptionStringScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final SubscriptionCancelController _controller;
  late final AnimationController _swayController;
  final ValueNotifier<double> _scrollImpulse = ValueNotifier<double>(0.0);
  final ScrollController _scrollController = ScrollController();

  CancelConfirmationResult? _toastResult;
  Timer? _toastTimer;
  double _lastScrollOffset = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = SubscriptionCancelController(
      initialItems: widget.items,
      onConfirm: widget.onConfirmCancel,
      onUndo: widget.onUndoCancel,
    );
    _swayController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant SubscriptionStringScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items != widget.items) {
      _controller.syncItems(widget.items);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _swayController.stop();
    } else if (state == AppLifecycleState.resumed &&
        ProExperienceScope.shouldAnimate(context)) {
      _swayController.repeat();
    }
  }

  void _onScroll() {
    final double delta = _scrollController.offset - _lastScrollOffset;
    _lastScrollOffset = _scrollController.offset;
    _scrollImpulse.value = (delta * 0.008).clamp(-0.08, 0.08);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _toastTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollImpulse.dispose();
    _swayController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openConfirmSheet() async {
    final List<SubscriptionVM> basket = _controller.basketItems;
    if (basket.isEmpty) return;
    final CancelTiming? chosen = await showSubscriptionCancelSheet(
      context: context,
      items: basket,
      formattedYearlySavings:
          widget.formatMoney(_controller.basketYearlySavings),
      initialTiming: _controller.timing,
      isVi: widget.isVi,
    );
    if (chosen == null || !mounted) return;
    _controller.setTiming(chosen);
    final CancelConfirmationResult? result = await _controller.confirmCancel();
    if (result == null || !mounted) return;
    HapticService.instance.play(Haptic.success);
    _showToast(result);
  }

  void _showToast(CancelConfirmationResult result) {
    _toastTimer?.cancel();
    setState(() => _toastResult = result);
    _toastTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _toastResult = null);
    });
  }

  Future<void> _handleUndo() async {
    _toastTimer?.cancel();
    setState(() => _toastResult = null);
    await _controller.undoLastConfirm();
    HapticService.instance.play(Haptic.tap);
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final bool isPocket = t.isPocket;

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? _) {
        final List<SubscriptionVM> hanging = _controller.hangingItems;
        final List<SubscriptionVM> basket = _controller.basketItems;
        final double monthlyTotal = _controller.activeMonthlyTotal;

        final double topInset = MediaQuery.paddingOf(context).top;
        final double bottomInset = MediaQuery.paddingOf(context).bottom;

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[t.bgBase, t.bgGradientBottom ?? t.bgBase],
            ),
          ),
          child: Stack(
            children: <Widget>[
              // Orb nhẹ tối đa 1 vị trí ở Pocket Glass (full-bleed, không bị cắt ở thanh trạng thái)
              if (isPocket)
                Positioned(
                  top: topInset - 54,
                  right: -46,
                  child: const ProIridescentOrb(size: 196),
                ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(height: topInset),
                  // Top header bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Row(
                        children: <Widget>[
                          if (Navigator.of(context).canPop())
                            IconButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 20,
                                color: t.textPrimary,
                              ),
                            )
                          else
                            const SizedBox(width: 8),
                          const Spacer(),
                          if (widget.onSwitchToListView != null)
                            TextButton.icon(
                              onPressed: widget.onSwitchToListView,
                              style: TextButton.styleFrom(
                                foregroundColor: t.textSecondary,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              icon: const Icon(Icons.view_list_rounded, size: 18),
                              label: Text(
                                widget.isVi ? 'Danh sách' : 'List',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (widget.onAddSubscription != null)
                            IconButton(
                              onPressed: widget.onAddSubscription,
                              tooltip: widget.isVi
                                  ? 'Thêm gói đăng ký'
                                  : 'Add subscription',
                              icon: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: isPocket
                                      ? t.pillSelectedBg
                                      : t.brandLime,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 20,
                                  color: isPocket
                                      ? t.pillSelectedFg
                                      : t.textOnAccent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Large editorial title + monthly total + active count dot
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 2, 22, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.isVi ? 'Gói đăng ký' : 'Subscriptions',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              height: 1.15,
                              color: t.textPrimary,
                              fontFamilyFallback: const <String>['Inter'],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  widget.isVi
                                      ? '${widget.formatMoney(monthlyTotal)} / tháng'
                                      : '${widget.formatMoney(monthlyTotal)} a month',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: t.textSecondary,
                                    fontFamilyFallback: const <String>['Inter'],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 6.5,
                                height: 6.5,
                                decoration: BoxDecoration(
                                  color: t.income,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                widget.isVi
                                    ? '${hanging.length} đang hoạt động'
                                    : '${hanging.length} active',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: t.textSecondary,
                                  fontFamilyFallback: const <String>['Inter'],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Account balance pill
                    if (widget.accountBalanceText != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: isPocket ? t.glassFill : t.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isPocket ? t.glassBorder : t.borderSubtle,
                              width: 1.0,
                            ),
                            boxShadow: <BoxShadow>[t.shadowAmbient],
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 17,
                                color: t.textPrimary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.accountName ??
                                    (widget.isVi
                                        ? 'Tài khoản chính'
                                        : 'Main account'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: t.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                widget.isVi
                                    ? 'Số dư ${widget.accountBalanceText}'
                                    : 'Balance ${widget.accountBalanceText}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: t.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    const SizedBox(height: 18),

                    // Rail line + hanging cards horizontal carousel
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        height: 2.0,
                        decoration: BoxDecoration(
                          color: t.borderStrong,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    Expanded(
                      child: hanging.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 46,
                                      color: t.textTertiary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      basket.isNotEmpty
                                          ? (widget.isVi
                                              ? 'Tất cả gói đang nằm trong giỏ huỷ'
                                              : 'All subscriptions are in the cancel basket')
                                          : (widget.isVi
                                              ? 'Không còn gói đăng ký nào đang hoạt động'
                                              : 'No active subscriptions left'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: t.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(
                                left: 16,
                                right: 56, // thẻ lấp ló gợi cuộn ngang
                              ),
                              itemCount: hanging.length,
                              itemBuilder: (BuildContext context, int index) {
                                final SubscriptionVM item = hanging[index];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: HangingCard(
                                    key: ValueKey<String>(item.id),
                                    item: item,
                                    phaseOffset: index * 0.9,
                                    swayListenable: _swayController,
                                    scrollImpulse: _scrollImpulse,
                                    formattedPrice:
                                        widget.formatMoney(item.price),
                                    isVi: widget.isVi,
                                    onCutComplete: () {
                                      _controller.markForCancel(item);
                                    },
                                    onViewDetails: widget.onViewDetails != null
                                        ? () => widget.onViewDetails!(item)
                                        : null,
                                  ),
                                );
                              },
                            ),
                    ),

                    // Minimal swipe-to-cut hint when rack has items and basket is empty
                    if (hanging.isNotEmpty && basket.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.content_cut_rounded,
                                size: 13,
                                color: t.textTertiary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                widget.isVi
                                    ? 'Quẹt cắt dây để huỷ'
                                    : 'Swipe string to cancel',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: t.textTertiary,
                                  fontFamilyFallback: const <String>['Inter'],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Cancel basket pinned cleanly above nav bar
                    Padding(
                      padding: EdgeInsets.only(bottom: bottomInset + 14),
                      child: CancelBasket(
                        items: basket,
                        formattedYearlySavings: widget
                            .formatMoney(_controller.basketYearlySavings),
                        isVi: widget.isVi,
                        onRestoreItem: (SubscriptionVM item) {
                          _controller.restoreFromBasket(item.id);
                        },
                        onCancelAll: _openConfirmSheet,
                      ),
                    ),
                  ],
                ),

                // Progressive status-bar blur/fade so top orb & status bar blend seamlessly
                StatusBarProgressiveBlur(baseColorOverride: t.bgBase),

                // Floating confirmation toast with Undo
                if (_toastResult != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: bottomInset + 92,
                    child: Center(
                      child: SubscriptionToast(
                        count: _toastResult!.items.length,
                        formattedYearlySavings:
                            widget.formatMoney(_toastResult!.yearlySavings),
                        isVi: widget.isVi,
                        onUndo: widget.onUndoCancel != null
                            ? _handleUndo
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
        );
      },
    );
  }
}

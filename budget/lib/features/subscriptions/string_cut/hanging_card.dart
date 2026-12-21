// Path: lib/features/subscriptions/string_cut/hanging_card.dart
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'cut_gesture_detector.dart';
import 'fall_simulation.dart';
import 'string_painter.dart';
import 'subscription_vm.dart';

/// Một thẻ gói đăng ký treo bằng dây có con lắc nhẹ, cử chỉ kéo cắt dây,
/// hiệu ứng co lại thành icon chip rồi rơi theo trọng lực vào giỏ huỷ,
/// cùng đầy đủ phương án truy cập thay thế cử chỉ (chevron menu, nhấn giữ, TalkBack).
class HangingCard extends StatefulWidget {
  const HangingCard({
    super.key,
    required this.item,
    required this.phaseOffset,
    required this.swayListenable,
    required this.scrollImpulse,
    required this.formattedPrice,
    required this.onCutComplete,
    this.onViewDetails,
    this.width = 166,
    this.stringHeight = 76,
    this.isVi = true,
  });

  final SubscriptionVM item;
  final double phaseOffset;
  final Animation<double> swayListenable;
  final ValueNotifier<double> scrollImpulse;
  final String formattedPrice;
  final VoidCallback onCutComplete;
  final VoidCallback? onViewDetails;
  final double width;
  final double stringHeight;
  final bool isVi;

  @override
  State<HangingCard> createState() => _HangingCardState();
}

class _HangingCardState extends State<HangingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cutController;
  bool _isCutting = false;
  double _cutYRatio = 0.55;
  Offset? _slashStart;
  Offset? _slashEnd;
  late final double _baseTiltRad;

  @override
  void initState() {
    super.initState();
    // Nghiêng tĩnh nhẹ ±2.8° ổn định theo hash id
    final int h = widget.item.id.hashCode;
    _baseTiltRad = (((h % 11) - 5) / 5.0) * 0.048;
    _cutController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void dispose() {
    _cutController.dispose();
    super.dispose();
  }

  Future<void> _triggerCut([Offset? localPoint]) async {
    if (_isCutting) return;
    _isCutting = true;
    if (localPoint != null) {
      _cutYRatio = (localPoint.dy / widget.stringHeight).clamp(0.2, 0.85);
    }
    _slashStart = null;
    _slashEnd = null;
    HapticService.instance.play(Haptic.press);

    final bool animate = ProExperienceScope.shouldAnimate(context);
    if (animate) {
      await _cutController.forward(from: 0.0);
    } else {
      _cutController.value = 1.0;
    }
    HapticService.instance.play(Haptic.snap);
    if (mounted) {
      widget.onCutComplete();
    }
  }

  void _showCardActions() {
    final ProTokens t = context.pro;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgElevated2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius)),
      ),
      builder: (BuildContext sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.borderStrong,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.item.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.formattedPrice,
                  style: TextStyle(fontSize: 13, color: t.textSecondary),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(Icons.content_cut_rounded, color: t.expense),
                  title: Text(
                    widget.isVi
                        ? 'Thêm vào danh sách huỷ'
                        : 'Add to cancel basket',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _triggerCut();
                  },
                ),
                if (widget.onViewDetails != null)
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(Icons.open_in_new_rounded, color: t.textSecondary),
                    title: Text(
                      widget.isVi ? 'Xem chi tiết' : 'View details',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      widget.onViewDetails!();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final bool isPocket = t.isPocket;
    final int days = widget.item.daysUntilRenewal();
    final bool soon = days <= 5;
    final String dueLabel = days < 0
        ? (widget.isVi
            ? 'Quá hạn ${days.abs()} ngày'
            : '${days.abs()}d overdue')
        : days == 0
            ? (widget.isVi ? 'Hôm nay' : 'Today')
            : (widget.isVi ? 'Còn $days ngày' : 'In ${days}d');

    final badge = CategoryIconResolver.resolveSubscriptionBadge(
      widget.item.name,
      fallbackBg: widget.item.badgeColor,
      style: isPocket ? ProStyle.pocketGlass : ProStyle.okx,
      categoryIconName: widget.item.categoryIconName,
    );

    final Color stringColor = isPocket
        ? (t.isDark ? const Color(0x66F5F3F6) : const Color(0x705E5863))
        : (t.isDark ? const Color(0x66D4D4D8) : const Color(0x664E4E5A));

    final FallSimulation fall = FallSimulation(
      dropDistance: 280.0,
      targetRotationRad: _baseTiltRad >= 0 ? 0.21 : -0.21,
    );

    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[
            widget.swayListenable,
            widget.scrollImpulse,
            _cutController,
          ]),
          builder: (BuildContext context, Widget? _) {
            final bool animate = ProExperienceScope.shouldAnimate(context);
            final double swayWave = animate
                ? math.sin(widget.swayListenable.value * math.pi * 2 +
                        widget.phaseOffset) *
                    0.032
                : 0.0;
            final double impulse =
                animate ? widget.scrollImpulse.value.clamp(-0.08, 0.08) : 0.0;
            final double angle =
                _isCutting ? _baseTiltRad : (_baseTiltRad + swayWave + impulse);

            final double cutT = _cutController.value;
            final fallState = fall.evaluate(cutT);
            final bool morphedToChip = cutT > 0.28;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Vùng dây + bắt cử chỉ cắt (cô lập khỏi cuộn ngang carousel)
                CutGestureDetector(
                  enabled: !_isCutting,
                  onCut: (Offset localPoint) => _triggerCut(localPoint),
                  onSlashTrailChanged: (Offset? s, Offset? e) {
                    if (mounted && (s != _slashStart || e != _slashEnd)) {
                      setState(() {
                        _slashStart = s;
                        _slashEnd = e;
                      });
                    }
                  },
                  child: SizedBox(
                    width: 84, // hit-area rộng dễ chạm cắt dây trên màn cảm ứng
                    height: widget.stringHeight,
                    child: CustomPaint(
                      painter: StringPainter(
                        color: stringColor,
                        ringColor: t.borderStrong,
                        cutProgress: _isCutting ? cutT : 0.0,
                        cutYRatio: _cutYRatio,
                        slashStart: _slashStart,
                        slashEnd: _slashEnd,
                      ),
                    ),
                  ),
                ),

                // Thân thẻ treo (xoay quanh đỉnh thẻ nơi gắn vòng khuyên)
                Transform.translate(
                  offset: Offset(0, _isCutting ? fallState.offsetY : 0),
                  child: Transform.rotate(
                    angle: _isCutting ? fallState.rotationRad : angle,
                    alignment: Alignment.topCenter,
                    child: Transform.scale(
                      scale: _isCutting ? fallState.scale : 1.0,
                      child: Opacity(
                        opacity: _isCutting
                            ? (1.0 - (cutT - 0.85).clamp(0.0, 0.15) / 0.15)
                            : 1.0,
                        child: Semantics(
                          label:
                              '${widget.item.name}, ${widget.formattedPrice}, $dueLabel',
                          customSemanticsActions:
                              <CustomSemanticsAction, VoidCallback>{
                            CustomSemanticsAction(
                              label: widget.isVi
                                  ? 'Thêm vào danh sách huỷ'
                                  : 'Add to cancel basket',
                            ): () => _triggerCut(),
                          },
                          child: GestureDetector(
                            onLongPress: _triggerCut,
                            onTap: widget.onViewDetails,
                            child: morphedToChip
                                ? Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      color: badge.bg,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 3,
                                      ),
                                      boxShadow: <BoxShadow>[t.shadowKey],
                                    ),
                                    child: Icon(
                                      widget.item.icon ?? badge.icon,
                                      size: 32,
                                      color: Colors.white,
                                    ),
                                  )
                                : Container(
                                    width: widget.width - 10,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      gradient: isPocket ? t.gradCard : null,
                                      color: isPocket ? null : t.surface,
                                      borderRadius: BorderRadius.circular(
                                        isPocket ? 24 : 18,
                                      ),
                                      border: Border.all(
                                        color: isPocket
                                            ? t.glassBorder
                                            : t.borderSubtle,
                                        width: 1.0,
                                      ),
                                      boxShadow: <BoxShadow>[
                                        t.shadowAmbient,
                                        t.shadowKey,
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: badge.bg,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  isPocket ? 14 : 11,
                                                ),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withOpacity(0.85),
                                                  width: 1.5,
                                                ),
                                              ),
                                              child: Icon(
                                                widget.item.icon ?? badge.icon,
                                                size: 20,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const Spacer(),
                                            Semantics(
                                              button: true,
                                              label: widget.isVi
                                                  ? 'Tuỳ chọn ${widget.item.name}'
                                                  : '${widget.item.name} options',
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                                onTap: _showCardActions,
                                                child: Container(
                                                  width: 26,
                                                  height: 26,
                                                  decoration: BoxDecoration(
                                                    color: t.bgElevated,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: t.borderSubtle,
                                                      width: 0.8,
                                                    ),
                                                  ),
                                                  child: Icon(
                                                    Icons.chevron_right_rounded,
                                                    size: 16,
                                                    color: t.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        Text(
                                          widget.item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: t.textPrimary,
                                            fontFamilyFallback: const <String>[
                                              'Inter',
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: <Widget>[
                                            Container(
                                              width: 6.5,
                                              height: 6.5,
                                              decoration: BoxDecoration(
                                                color: soon
                                                    ? t.warning
                                                    : t.income,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: Text(
                                                dueLabel,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: soon
                                                      ? t.warning
                                                      : t.textSecondary,
                                                  fontFamilyFallback:
                                                      const <String>['Inter'],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              widget.formattedPrice,
                                              style: TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.0,
                                                color: t.textPrimary,
                                                fontFamilyFallback:
                                                    const <String>['Inter'],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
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
          },
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Root-level overlay host for interactive Demo Mode coach marks (T1–T6).
///
/// Zero-overhead contract: when [DemoModeManager.isActive] is `false`, returns
/// `const SizedBox.shrink()` with zero listeners, tickers, or layout impact.
class DemoTourOverlayHost extends StatelessWidget {
  const DemoTourOverlayHost({
    super.key,
    this.controller,
  });

  final DemoTourController? controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DemoModeManager.activeNotifier,
      builder: (context, active, _) {
        if (!active && !DemoModeManager.isActive) {
          return const SizedBox.shrink();
        }
        return _DemoTourOverlayLayer(
          controller: controller ?? DemoTourController.instance,
        );
      },
    );
  }
}

class _DemoTourOverlayLayer extends StatefulWidget {
  const _DemoTourOverlayLayer({required this.controller});

  final DemoTourController controller;

  @override
  State<_DemoTourOverlayLayer> createState() => _DemoTourOverlayLayerState();
}

class _DemoTourOverlayLayerState extends State<_DemoTourOverlayLayer>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulseCtrl;
  late final AnimationController _shakeCtrl;

  DemoResolvedTarget? _resolvedTarget;
  int _lastWrongTapRevision = 0;
  String? _lastStepId;
  bool _remeasureScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    widget.controller.addListener(_onControllerChanged);
    DemoTourRegistry.instance.addListener(_scheduleRemeasure);
    _lastWrongTapRevision = widget.controller.state.wrongTapRevision;
    _lastStepId = widget.controller.currentStepId;
    _scheduleRemeasure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pulseCtrl.stop();
      _pulseCtrl.value = 0.0;
    } else if (!_pulseCtrl.isAnimating && widget.controller.isTourActive) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _scheduleRemeasure();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    DemoTourRegistry.instance.removeListener(_scheduleRemeasure);
    _pulseCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final st = widget.controller.state;
    if (st.wrongTapRevision != _lastWrongTapRevision) {
      _lastWrongTapRevision = st.wrongTapRevision;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _shakeCtrl.forward(from: 0.0);
      }
    }
    if (st.currentStep?.id != _lastStepId) {
      _lastStepId = st.currentStep?.id;
      _resolvedTarget = null;
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (st.currentStep != null && !st.showEndCard && !reduceMotion) {
      if (!_pulseCtrl.isAnimating) {
        _pulseCtrl.repeat(reverse: true);
      }
    } else {
      _pulseCtrl.stop();
    }
    if (mounted) {
      setState(() {});
      _scheduleRemeasure();
    }
  }

  void _scheduleRemeasure() {
    if (_remeasureScheduled || !mounted) return;
    _remeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _remeasureScheduled = false;
      if (!mounted) return;
      final size = MediaQuery.sizeOf(context);
      final viewport = Offset.zero & size;
      final next = widget.controller.resolveActiveTarget(
        viewportBounds: viewport,
      );
      if (next == null && widget.controller.isTourActive) {
        widget.controller.ensureMissingTargetTimerArmed();
      }
      final changed = (next == null) != (_resolvedTarget == null) ||
          (next != null &&
              _resolvedTarget != null &&
              (next.rect != _resolvedTarget!.rect ||
                  next.id != _resolvedTarget!.id));
      if (changed) {
        setState(() {
          _resolvedTarget = next;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.controller.state;
    if (!st.isVisible) {
      return const SizedBox.shrink();
    }
    final isVi = isVietnameseLocale(context);
    final pro = context.pro;
    final screenSize = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    final activeStep = st.currentStep;
    final target = _resolvedTarget ??
        widget.controller.resolveActiveTarget(
          viewportBounds: Offset.zero & screenSize,
        );
    final bool hasSpotlight = activeStep != null && !st.showEndCard && target != null;

    return Directionality(
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasSpotlight)
            _buildCoachMark(
              context: context,
              state: st,
              step: activeStep,
              target: target,
              isVi: isVi,
              pro: pro,
              screenSize: screenSize,
              padding: padding,
              viewInsets: viewInsets,
            ),
          if (st.showSampleNotifBanner)
            _SampleBankAlertBanner(
              isVi: isVi,
              pro: pro,
              topOffset: padding.top + 66,
              onTap: () => widget.controller.notifyEvent(
                DemoTourEvents.sampleNotifTapped,
              ),
            ),
          if (st.showEndCard)
            _TourCompletionEndCard(
              isVi: isVi,
              pro: pro,
              onTryFeatures: () async {
                widget.controller.closeEndCard();
                final nav = navigatorKey.currentState;
                if (nav != null && nav.canPop()) {
                  nav.popUntil((route) => route.isFirst);
                }
                final hostCtx = navigatorKey.currentContext ?? context;
                if (hostCtx.mounted) {
                  await showDemoFeatureListSheet(hostCtx);
                }
              },
              onBackToIntro: () async {
                widget.controller.closeEndCard();
                await DemoModeManager.exitDemoMode(startUsingApp: false);
              },
              onStartReal: () async {
                widget.controller.closeEndCard();
                await DemoModeManager.exitDemoMode(startUsingApp: true);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCoachMark({
    required BuildContext context,
    required DemoTourState state,
    required DemoTourStep step,
    required DemoResolvedTarget target,
    required bool isVi,
    required ProTokens pro,
    required Size screenSize,
    required EdgeInsets padding,
    required EdgeInsets viewInsets,
  }) {
    final spotlightRect = target.rect.inflate(6);
    final spotlightRadius = (target.borderRadius + 4).clamp(6.0, 48.0);
    final accentColor = pro.isPocket ? pro.accent : pro.brandLime;

    final double safeTop = padding.top + 12;
    final double safeBottom =
        screenSize.height - math.max(padding.bottom, viewInsets.bottom) - 12;
    final double maxBubbleWidth = math.min(360.0, screenSize.width - 32.0);
    const double estimatedBubbleHeight = 136.0;

    final bool placeBelow =
        (safeBottom - spotlightRect.bottom) >= estimatedBubbleHeight + 16 ||
            (spotlightRect.top - safeTop) < estimatedBubbleHeight + 16;

    final double bubbleTop = placeBelow
        ? (spotlightRect.bottom + 14)
            .clamp(safeTop, math.max(safeTop, safeBottom - estimatedBubbleHeight))
        : (spotlightRect.top - estimatedBubbleHeight - 14)
            .clamp(safeTop, math.max(safeTop, safeBottom - estimatedBubbleHeight));

    final double desiredLeft =
        spotlightRect.center.dx - (maxBubbleWidth / 2);
    final double bubbleLeft = desiredLeft.clamp(
      16.0,
      math.max(16.0, screenSize.width - maxBubbleWidth - 16.0),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // Scrim painter with even-odd rounded cutout + pulsing accent border.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[_pulseCtrl, _shakeCtrl]),
              builder: (context, _) {
                final shakeDx = _shakeCtrl.isAnimating
                    ? math.sin(_shakeCtrl.value * math.pi * 6) *
                        6.0 *
                        (1.0 - _shakeCtrl.value)
                    : 0.0;
                return CustomPaint(
                  painter: _SpotlightScrimPainter(
                    holeRect: spotlightRect.shift(Offset(shakeDx, 0)),
                    holeRadius: spotlightRadius,
                    accentColor: accentColor,
                    pulseProgress: _pulseCtrl.value,
                  ),
                );
              },
            ),
          ),
        ),

        // Hit-test blocker: passes pointers natively through spotlight when
        // !consumeTapToAdvance; blocks outside taps and shakes target.
        Positioned.fill(
          child: _SpotlightHitTestBlocker(
            spotlightRect: spotlightRect,
            passThroughSpotlight: !step.consumeTapToAdvance,
            onTapInside: step.consumeTapToAdvance
                ? () => widget.controller.handleObservationTap()
                : null,
            onTapOutside: () => widget.controller.registerWrongTap(),
          ),
        ),

        // Compact tooltip bubble (NO "Tiếp" button).
        Positioned(
          left: bubbleLeft,
          top: bubbleTop,
          width: maxBubbleWidth,
          child: _CoachMarkTooltip(
            stepNumber: state.stepIndex + 1,
            totalSteps: state.totalSteps,
            message: step.message(isVi, widget.controller),
            wrongTapHint: state.wrongTapHintVisible
                ? (isVi
                    ? 'Hãy bấm vào vùng đang sáng.'
                    : 'Tap the highlighted area.')
                : null,
            skipLabel: isVi ? 'Bỏ qua hướng dẫn' : 'Skip guide',
            isVi: isVi,
            pro: pro,
            onSkip: () => widget.controller.skipTour(),
          ),
        ),
      ],
    );
  }
}

class _CoachMarkTooltip extends StatelessWidget {
  const _CoachMarkTooltip({
    required this.stepNumber,
    required this.totalSteps,
    required this.message,
    required this.wrongTapHint,
    required this.skipLabel,
    required this.isVi,
    required this.pro,
    required this.onSkip,
  });

  final int stepNumber;
  final int totalSteps;
  final String message;
  final String? wrongTapHint;
  final String skipLabel;
  final bool isVi;
  final ProTokens pro;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final stepSemantics = isVi
        ? 'Bước hướng dẫn $stepNumber trên $totalSteps'
        : 'Guide step $stepNumber of $totalSteps';
    final skipSemantics =
        isVi ? 'Bỏ qua hướng dẫn hiện tại' : 'Skip current guide';

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
        decoration: BoxDecoration(
          color: pro.bgElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: pro.borderStrong, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(pro.isDark ? 0.42 : 0.16),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Semantics(
                  label: stepSemantics,
                  child: Text(
                    '$stepNumber/$totalSteps',
                    style: TextStyle(
                      color: pro.isPocket ? pro.accent : pro.brandLimeText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const Spacer(),
                Semantics(
                  button: true,
                  label: skipSemantics,
                  child: TextButton(
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: pro.textSecondary,
                      minimumSize: const Size(48, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    child: Text(
                      skipLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                message,
                style: TextStyle(
                  color: pro.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
            if (wrongTapHint != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  wrongTapHint!,
                  style: TextStyle(
                    color: pro.warning,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.holeRect,
    required this.holeRadius,
    required this.accentColor,
    required this.pulseProgress,
  });

  final Rect holeRect;
  final double holeRadius;
  final Color accentColor;
  final double pulseProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Path()..addRect(Offset.zero & size);
    final holeRRect = RRect.fromRectAndRadius(
      holeRect,
      Radius.circular(holeRadius),
    );
    final combined = Path.combine(
      PathOperation.difference,
      outer,
      Path()..addRRect(holeRRect),
    );
    canvas.drawPath(
      combined,
      Paint()..color = Colors.black.withOpacity(0.64),
    );

    final glowRRect = holeRRect.inflate(3.0 + pulseProgress * 3.0);
    canvas.drawRRect(
      glowRRect,
      Paint()
        ..color = accentColor.withOpacity(0.45 - pulseProgress * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    canvas.drawRRect(
      holeRRect,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.holeRect != holeRect ||
        oldDelegate.holeRadius != holeRadius ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.pulseProgress != pulseProgress;
  }
}

/// Custom hit-test blocker allowing taps AND drags inside [spotlightRect] to
/// reach the real widget beneath when [passThroughSpotlight] is `true`.
class _SpotlightHitTestBlocker extends SingleChildRenderObjectWidget {
  const _SpotlightHitTestBlocker({
    required this.spotlightRect,
    required this.passThroughSpotlight,
    required this.onTapOutside,
    this.onTapInside,
  });

  final Rect spotlightRect;
  final bool passThroughSpotlight;
  final VoidCallback onTapOutside;
  final VoidCallback? onTapInside;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderSpotlightHitTestBlocker(
      spotlightRect: spotlightRect,
      passThroughSpotlight: passThroughSpotlight,
      onTapOutside: onTapOutside,
      onTapInside: onTapInside,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderSpotlightHitTestBlocker renderObject,
  ) {
    renderObject
      ..spotlightRect = spotlightRect
      ..passThroughSpotlight = passThroughSpotlight
      ..onTapOutside = onTapOutside
      ..onTapInside = onTapInside;
  }
}

class _RenderSpotlightHitTestBlocker extends RenderProxyBox {
  _RenderSpotlightHitTestBlocker({
    required this.spotlightRect,
    required this.passThroughSpotlight,
    required this.onTapOutside,
    this.onTapInside,
  });

  Rect spotlightRect;
  bool passThroughSpotlight;
  VoidCallback onTapOutside;
  VoidCallback? onTapInside;

  @override
  bool hitTestSelf(Offset position) {
    final inside = spotlightRect.contains(position);
    if (inside && passThroughSpotlight) {
      return false;
    }
    return true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent) {
      if (spotlightRect.contains(event.position)) {
        if (!passThroughSpotlight) {
          onTapInside?.call();
        }
      } else {
        onTapOutside();
      }
    }
  }
}

class _SampleBankAlertBanner extends StatelessWidget {
  const _SampleBankAlertBanner({
    required this.isVi,
    required this.pro,
    required this.topOffset,
    required this.onTap,
  });

  final bool isVi;
  final ProTokens pro;
  final double topOffset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: topOffset,
      left: 14,
      right: 14,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: TweenAnimationBuilder<Offset>(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            tween: Tween<Offset>(
              begin: const Offset(0, -0.35),
              end: Offset.zero,
            ),
            builder: (context, offset, child) {
              return FractionalTranslation(
                translation: offset,
                child: child,
              );
            },
            child: DemoTourTarget(
              id: DemoTourTargetIds.demoSampleNotifBanner,
              borderRadius: 16,
              child: Material(
                color: pro.bgElevated,
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: pro.isPocket ? pro.accent : pro.brandLime,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: pro.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: pro.borderSubtle),
                          ),
                          child: Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                            color: pro.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isVi ? 'Ngân hàng mẫu' : 'Sample bank',
                                style: TextStyle(
                                  color: pro.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isVi
                                    ? 'Biến động -85.000₫ thanh toán cà phê sáng.'
                                    : 'Balance -85,000 VND for morning coffee.',
                                style: TextStyle(
                                  color: pro.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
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
    );
  }
}

class _TourCompletionEndCard extends StatelessWidget {
  const _TourCompletionEndCard({
    required this.isVi,
    required this.pro,
    required this.onTryFeatures,
    required this.onBackToIntro,
    required this.onStartReal,
  });

  final bool isVi;
  final ProTokens pro;
  final VoidCallback onTryFeatures;
  final VoidCallback onBackToIntro;
  final VoidCallback onStartReal;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: Colors.black.withOpacity(0.45),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, math.max(16, bottomPad + 12)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(
                color: pro.bgElevated,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: pro.borderStrong),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(pro.isDark ? 0.48 : 0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isVi
                        ? 'Xong rồi. Thử tính năng khác?'
                        : 'Done. Try another feature?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: pro.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: pro.pillSelectedBg,
                      foregroundColor: pro.pillSelectedFg,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onTryFeatures,
                    child: Text(
                      isVi ? 'Thử tính năng' : 'Try features',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: pro.textPrimary,
                      side: BorderSide(color: pro.borderStrong),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onBackToIntro,
                    child: Text(
                      isVi ? 'Quay lại giới thiệu' : 'Back to intro',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: pro.textSecondary,
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: onStartReal,
                    child: Text(
                      isVi ? 'Bắt đầu dùng thật' : 'Start for real',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

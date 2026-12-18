import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'splash_config.dart';
import 'splash_painters.dart';

/// Pure GPU vector splash overlay synchronized 1:1 with `splash.config.json`.
class SplashIntroOverlay extends StatefulWidget {
  final SplashConfig config;
  final VoidCallback? onCompleted;
  final Future<void>? appReadyFuture;
  final bool? enabledOverride;
  final bool? reducedMotionOverride;

  /// Test-only hook to freeze timeline at an exact millisecond (`e.g. 400`, `900`).
  final double? debugElapsedMsOverride;

  const SplashIntroOverlay({
    super.key,
    required this.config,
    this.onCompleted,
    this.appReadyFuture,
    this.enabledOverride,
    this.reducedMotionOverride,
    this.debugElapsedMsOverride,
  });

  static void resetColdStartFlagForTest() {
    _SplashIntroOverlayState._playedInColdStart = false;
  }

  @override
  State<SplashIntroOverlay> createState() => _SplashIntroOverlayState();
}

class _SplashIntroOverlayState extends State<SplashIntroOverlay>
    with TickerProviderStateMixin {
  static bool _playedInColdStart = false;

  late final WalletVectorGeometry _geometry;
  AnimationController? _mainController;
  AnimationController? _skipController;

  bool _started = false;
  bool _reducedMotion = false;
  bool _appReady = false;
  bool _timelineDone = false;
  bool _dismissed = false;
  bool _completionNotified = false;

  bool get _shouldPlay {
    if (widget.enabledOverride != null) return widget.enabledOverride!;
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void initState() {
    super.initState();
    _geometry = WalletVectorGeometry.fromConfig(widget.config);

    if (widget.debugElapsedMsOverride != null) {
      _timelineDone = false;
      _appReady = false;
      return;
    }

    if (!_shouldPlay || _playedInColdStart) {
      _dismissed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifyCompleted());
      return;
    }

    _playedInColdStart = true;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    final readyFuture = widget.appReadyFuture;
    if (readyFuture == null) {
      _appReady = true;
    } else {
      readyFuture.whenComplete(() {
        if (!mounted) return;
        _appReady = true;
        _maybeDismiss();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.debugElapsedMsOverride != null) {
      _reducedMotion = widget.reducedMotionOverride ??
          MediaQuery.disableAnimationsOf(context);
      return;
    }
    if (_dismissed || _started) return;
    _started = true;

    _reducedMotion = widget.reducedMotionOverride ??
        MediaQuery.disableAnimationsOf(context);

    final durationMs = _reducedMotion
        ? widget.config.reducedMotionDurationMs
        : widget.config.durationMs;

    final ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: durationMs),
    );
    _mainController = ctrl;
    ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _timelineDone = true;
        _maybeDismiss();
      }
    });
    ctrl.forward();
  }

  void _handleTapToSkip() {
    if (widget.debugElapsedMsOverride != null ||
        _dismissed ||
        _skipController != null ||
        _timelineDone) {
      return;
    }

    _mainController?.stop();
    final skipCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.config.skipFadeMs),
    );
    _skipController = skipCtrl;
    skipCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _timelineDone = true;
        _maybeDismiss();
      }
    });
    skipCtrl.forward();
  }

  void _maybeDismiss() {
    if (!mounted || _dismissed || !_timelineDone || !_appReady) return;
    setState(() {
      _dismissed = true;
    });
    _notifyCompleted();
  }

  void _notifyCompleted() {
    if (_completionNotified) return;
    _completionNotified = true;
    widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _mainController?.dispose();
    _skipController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) {
      return const SizedBox.shrink();
    }

    final mediaQuery = MediaQuery.of(context);
    final size = mediaQuery.size;
    final padding = mediaQuery.padding;
    final viewInsets = mediaQuery.viewInsets;

    final safeLeft = padding.left + viewInsets.left;
    final safeTop = padding.top + viewInsets.top;
    final safeRight = math.max(safeLeft, size.width - padding.right - viewInsets.right);
    final safeBottom =
        math.max(safeTop, size.height - padding.bottom - viewInsets.bottom);
    final safeRect = Rect.fromLTRB(safeLeft, safeTop, safeRight, safeBottom);

    final iconPx = (math.min(safeRect.width, safeRect.height) *
            widget.config.iconSizeRatio)
        .clamp(widget.config.iconMinPx, widget.config.iconMaxPx);
    final safeCenter = safeRect.center;

    final listenable = Listenable.merge([
      if (_mainController != null) _mainController!,
      if (_skipController != null) _skipController!,
    ]);

    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTapToSkip,
        child: AnimatedBuilder(
          animation: listenable,
          builder: (context, _) {
            final double elapsedMs;
            if (widget.debugElapsedMsOverride != null) {
              elapsedMs = widget.debugElapsedMsOverride!;
            } else if (_reducedMotion) {
              elapsedMs = (_mainController?.value ?? 0.0) *
                  widget.config.reducedMotionDurationMs;
            } else {
              elapsedMs =
                  (_mainController?.value ?? 0.0) * widget.config.durationMs;
            }

            final snapshot = SplashFrameSnapshot.evaluate(
              config: widget.config,
              elapsedMs: elapsedMs,
              reducedMotion: _reducedMotion,
              skipFadeProgress: _skipController?.value,
            );

            final iconDarkOnBg =
                elapsedMs >= widget.config.timings.bgTransition.startMs ||
                    _skipController != null;

            Widget iconLayer = CustomPaint(
              size: size,
              painter: WalletIconPainter(
                config: widget.config,
                geometry: _geometry,
                snapshot: snapshot,
                safeCenter: safeCenter,
                iconPx: iconPx,
              ),
            );

            if (snapshot.blurSigma > 0.05) {
              iconLayer = ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: snapshot.blurSigma,
                  sigmaY: snapshot.blurSigma,
                  tileMode: TileMode.decal,
                ),
                child: iconLayer,
              );
            }

            if (snapshot.totalIconOpacity < 0.999) {
              iconLayer = Opacity(
                opacity: snapshot.totalIconOpacity,
                child: iconLayer,
              );
            }

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                statusBarIconBrightness:
                    iconDarkOnBg ? Brightness.dark : Brightness.light,
                systemNavigationBarIconBrightness:
                    iconDarkOnBg ? Brightness.dark : Brightness.light,
                statusBarBrightness:
                    iconDarkOnBg ? Brightness.light : Brightness.dark,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: size,
                      painter: SplashBackgroundPainter(
                        config: widget.config,
                        snapshot: snapshot,
                        safeCenter: safeCenter,
                        iconPx: iconPx,
                      ),
                    ),
                  ),
                  if (snapshot.rainbowActive)
                    RepaintBoundary(
                      child: CustomPaint(
                        size: size,
                        painter: RainbowBeamPainter(
                          config: widget.config,
                          snapshot: snapshot,
                        ),
                      ),
                    ),
                  if (snapshot.totalIconOpacity > 0.001)
                    RepaintBoundary(child: iconLayer),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

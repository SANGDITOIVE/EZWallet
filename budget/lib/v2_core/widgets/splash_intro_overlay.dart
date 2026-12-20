import 'dart:async';
import 'dart:math' as math;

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
  final bool isPreview;

  /// Test-only hook to freeze timeline at an exact millisecond (`e.g. 400`, `900`).
  final double? debugElapsedMsOverride;

  const SplashIntroOverlay({
    super.key,
    required this.config,
    this.onCompleted,
    this.appReadyFuture,
    this.enabledOverride,
    this.reducedMotionOverride,
    this.isPreview = false,
    this.debugElapsedMsOverride,
  });

  static void resetColdStartFlagForTest() {
    _SplashIntroOverlayState._playedInColdStart = false;
  }

  /// Plays the intro animation fullscreen as an ephemeral overlay preview.
  static OverlayEntry? showPreview(
    BuildContext context, {
    required SplashConfig config,
    VoidCallback? onCompleted,
  }) {
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (overlayState == null) return null;
    late OverlayEntry entry;
    var removed = false;
    entry = OverlayEntry(
      builder: (_) => Stack(
        fit: StackFit.expand,
        children: [
          SplashIntroOverlay(
            config: config,
            enabledOverride: true,
            isPreview: true,
            onCompleted: () {
              if (!removed) {
                removed = true;
                entry.remove();
              }
              onCompleted?.call();
            },
          ),
        ],
      ),
    );
    overlayState.insert(entry);
    return entry;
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

    if (!widget.isPreview && (!_shouldPlay || _playedInColdStart)) {
      _dismissed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifyCompleted());
      return;
    }

    if (!widget.isPreview) {
      _playedInColdStart = true;
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }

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
              cachedCardSpring: _geometry.cardSpringSimulation,
            );

            // Single RepaintBoundary + single unified CustomPaint with zero
            // Opacity/saveLayer FBOs and zero inner RepaintBoundary reallocations,
            // keeping the zoom-out and veil dissolve locked at 60/120fps.
            final lightSystemIcons =
                widget.config.visualAccent?.lightSystemIcons == true;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                statusBarIconBrightness:
                    lightSystemIcons ? Brightness.dark : Brightness.light,
                systemNavigationBarIconBrightness:
                    lightSystemIcons ? Brightness.dark : Brightness.light,
                statusBarBrightness:
                    lightSystemIcons ? Brightness.light : Brightness.dark,
              ),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  isComplex: false,
                  willChange: true,
                  painter: _UnifiedSplashPainter(
                    config: widget.config,
                    geometry: _geometry,
                    snapshot: snapshot,
                    safeCenter: safeCenter,
                    iconPx: iconPx,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Renders background, rainbow beam, and wallet icon in a single GPU pass
/// without intermediate offscreen FBOs or redundant RepaintBoundary textures.
class _UnifiedSplashPainter extends CustomPainter {
  final SplashConfig config;
  final WalletVectorGeometry geometry;
  final SplashFrameSnapshot snapshot;
  final Offset safeCenter;
  final double iconPx;

  const _UnifiedSplashPainter({
    required this.config,
    required this.geometry,
    required this.snapshot,
    required this.safeCenter,
    required this.iconPx,
  });

  @override
  void paint(Canvas canvas, Size size) {
    SplashBackgroundPainter(
      config: config,
      snapshot: snapshot,
      safeCenter: safeCenter,
      iconPx: iconPx,
    ).paint(canvas, size);

    if (snapshot.rainbowActive) {
      RainbowBeamPainter(
        config: config,
        snapshot: snapshot,
      ).paint(canvas, size);
    }

    if (snapshot.totalIconOpacity > 0.001) {
      WalletIconPainter(
        config: config,
        geometry: geometry,
        snapshot: snapshot,
        safeCenter: safeCenter,
        iconPx: iconPx,
      ).paint(canvas, size);
    }
  }

  @override
  bool shouldRepaint(covariant _UnifiedSplashPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.safeCenter != safeCenter ||
        oldDelegate.iconPx != iconPx;
  }
}

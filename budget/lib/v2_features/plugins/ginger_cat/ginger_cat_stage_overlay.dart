import 'dart:io';
import 'dart:math' as math;

import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_config.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_debug_controls.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_effects_painter.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_sprite.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_state_machine.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/ginger_cat_unlock_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Overlay stage wrapping [HomePageUsername] to animate Mèo GINGER interacting
/// with the Home greeting (and Festive Hat when active on phone).
///
/// When `decor-ginger-cat` is inactive, returns [child] untouched with zero
/// overhead, zero tickers, and zero layout impact.
class GingerCatStageOverlay extends StatefulWidget {
  const GingerCatStageOverlay({
    super.key,
    required this.child,
    required this.animationControllerHeader,
    required this.animationControllerHeader2,
    required this.showUsername,
    required this.showGreeting,
    required this.username,
    this.scrollController,
    this.config = const GingerCatConfig(),
    this.randomSeed,
    this.isActiveOverride,
    this.reduceMotionOverride,
    this.poseFileResolverOverride,
    this.festiveHatFileOverride,
    this.nowOverride,
    this.showDebugControlsOverride,
    this.onInstallLocalV110,
  });

  final Widget child;
  final AnimationController animationControllerHeader;
  final AnimationController animationControllerHeader2;
  final bool showUsername;
  final bool showGreeting;
  final String username;
  final ScrollController? scrollController;
  final GingerCatConfig config;
  final int? randomSeed;
  final bool? isActiveOverride;
  final bool? reduceMotionOverride;
  final GingerCatPoseFileResolver? poseFileResolverOverride;
  final File? festiveHatFileOverride;
  final DateTime Function()? nowOverride;
  final bool? showDebugControlsOverride;
  final Future<String?> Function()? onInstallLocalV110;

  @override
  State<GingerCatStageOverlay> createState() => _GingerCatStageOverlayState();
}

class _GingerCatStageOverlayState extends State<GingerCatStageOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Ticker? _ticker;
  Duration? _lastTickElapsed;
  GingerCatStateMachine? _machine;
  final ValueNotifier<GingerCatFrameSnapshot?> _frameNotifier =
      ValueNotifier<GingerCatFrameSnapshot?>(null);

  double _speedMultiplier = 1.0;
  bool _pausedByScroll = false;
  bool _pausedByLifecycle = false;
  bool _pausedByNavigation = false;
  bool _isActiveCached = false;
  String? _lastPrecachedVersion;
  double? _lastLayoutWidth;
  Brightness? _lastBrightness;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AssetPackRuntime.activeDecorations.addListener(_onDecorationsChanged);
    widget.scrollController?.addListener(_onScrollChanged);
    tabletNavCurrentPageNotifier.addListener(_onNavOrRouteChanged);
    tabletNavRouteObserver.hasPopupOpen.addListener(_onNavOrRouteChanged);
    tabletNavRouteObserver.topRouteName.addListener(_onNavOrRouteChanged);
    _ticker = createTicker(_onTick);
    _syncActiveState(initial: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    final width = MediaQuery.sizeOf(context).width;
    final bool changed = (_lastBrightness != null && _lastBrightness != brightness) ||
        (_lastLayoutWidth != null && (_lastLayoutWidth! - width).abs() > 1.0);
    _lastBrightness = brightness;
    _lastLayoutWidth = width;
    if (changed && _machine != null) {
      _machine!.reset();
      _frameNotifier.value = _effectiveReduceMotion()
          ? _machine!.staticSnapshot()
          : _machine!.snapshot;
    }
    if (_isActiveCached) {
      _precacheSpritesIfNeeded();
      _syncTicker();
    }
  }

  @override
  void didUpdateWidget(covariant GingerCatStageOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScrollChanged);
      widget.scrollController?.addListener(_onScrollChanged);
    }
    final bool contentChanged = oldWidget.username != widget.username ||
        oldWidget.showUsername != widget.showUsername ||
        oldWidget.showGreeting != widget.showGreeting ||
        oldWidget.isActiveOverride != widget.isActiveOverride ||
        oldWidget.reduceMotionOverride != widget.reduceMotionOverride;
    if (contentChanged) {
      _syncActiveState();
      if (_machine != null) {
        _machine!.reset();
        _frameNotifier.value = _effectiveReduceMotion()
            ? _machine!.staticSnapshot()
            : _machine!.snapshot;
      }
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _ticker = null;
    WidgetsBinding.instance.removeObserver(this);
    AssetPackRuntime.activeDecorations.removeListener(_onDecorationsChanged);
    widget.scrollController?.removeListener(_onScrollChanged);
    tabletNavCurrentPageNotifier.removeListener(_onNavOrRouteChanged);
    tabletNavRouteObserver.hasPopupOpen.removeListener(_onNavOrRouteChanged);
    tabletNavRouteObserver.topRouteName.removeListener(_onNavOrRouteChanged);
    _frameNotifier.dispose();
    super.dispose();
  }

  bool get _isPluginActive =>
      widget.isActiveOverride ?? AssetPackRuntime.isGingerCatActive;

  bool _effectiveReduceMotion() {
    if (widget.reduceMotionOverride != null) {
      return widget.reduceMotionOverride!;
    }
    if (!mounted) return false;
    return MediaQuery.disableAnimationsOf(context);
  }

  void _onDecorationsChanged() {
    final nextActive = _isPluginActive;
    if (nextActive != _isActiveCached) {
      setState(() {
        _syncActiveState();
      });
    } else if (nextActive && mounted) {
      _precacheSpritesIfNeeded();
      setState(() {});
    }
  }

  void _syncActiveState({bool initial = false}) {
    _isActiveCached = _isPluginActive;
    if (!_isActiveCached) {
      _stopTicker();
      _frameNotifier.value = null;
      return;
    }
    if (!initial && mounted) {
      _precacheSpritesIfNeeded();
    }
    _syncNavState();
    _syncTicker();
  }

  void _syncNavState() {
    final bool onHomeTab = tabletNavCurrentPageNotifier.value == 0;
    final bool hasPopup = tabletNavRouteObserver.hasPopupOpen.value;
    final String? topRoute = tabletNavRouteObserver.topRouteName.value;
    final bool paused = !onHomeTab || hasPopup || (topRoute != null && topRoute.isNotEmpty);
    if (paused != _pausedByNavigation) {
      _pausedByNavigation = paused;
      if (paused) {
        _machine?.reset();
      }
      _pushSnapshot();
      _syncTicker();
    }
  }

  void _onNavOrRouteChanged() {
    if (!_isActiveCached) return;
    _syncNavState();
  }

  void _onScrollChanged() {
    if (!_isActiveCached) return;
    final sc = widget.scrollController;
    if (sc == null || !sc.hasClients) return;
    // Light scroll keeps animation running; only pause/reset when header is scrolled off-screen.
    final bool offscreen = sc.offset >= 185.0;
    if (offscreen != _pausedByScroll) {
      _pausedByScroll = offscreen;
      if (offscreen) {
        _machine?.reset();
      }
      _pushSnapshot();
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool paused = state != AppLifecycleState.resumed;
    if (paused != _pausedByLifecycle) {
      _pausedByLifecycle = paused;
      if (paused) {
        _machine?.reset();
      }
      _pushSnapshot();
      _syncTicker();
    }
  }

  bool get _shouldAnimate {
    if (!_isActiveCached || _machine == null) return false;
    if (_pausedByLifecycle || _pausedByNavigation || _pausedByScroll) {
      return false;
    }
    if (_effectiveReduceMotion()) return false;
    return true;
  }

  void _syncTicker() {
    final ticker = _ticker;
    if (ticker == null) return;
    if (_shouldAnimate) {
      if (!ticker.isActive) {
        _lastTickElapsed = null;
        ticker.start();
      }
    } else {
      _stopTicker();
    }
  }

  void _stopTicker() {
    final ticker = _ticker;
    if (ticker != null && ticker.isActive) {
      ticker.stop();
    }
    _lastTickElapsed = null;
  }

  void _onTick(Duration elapsed) {
    final machine = _machine;
    if (machine == null || !_shouldAnimate) {
      _stopTicker();
      return;
    }
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null) return;
    final double dt = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dt <= 0) return;
    machine.step(dt * _speedMultiplier);
    _frameNotifier.value = machine.snapshot;
  }

  void _pushSnapshot() {
    final machine = _machine;
    if (machine == null) return;
    _frameNotifier.value =
        _effectiveReduceMotion() ? machine.staticSnapshot() : machine.snapshot;
  }

  void _precacheSpritesIfNeeded() {
    if (!mounted) return;
    final pack = AssetPackRuntime.activeDecorations.value[kPluginIdGingerCat];
    final versionKey = pack == null ? null : '${pack.pluginId}@${pack.version}';
    if (versionKey == _lastPrecachedVersion) return;
    _lastPrecachedVersion = versionKey;
    for (final pose in GingerCatPose.values) {
      final File? file = widget.poseFileResolverOverride != null
          ? widget.poseFileResolverOverride!(pose.fileName)
          : AssetPackRuntime.resolveGingerCatImage(pose.fileName);
      if (file != null && file.existsSync()) {
        precacheImage(FileImage(file), context).catchError((_) {});
      }
    }
  }

  File? _resolveFestiveHatFile(bool isTablet) {
    if (isTablet) return null;
    if (widget.festiveHatFileOverride != null) {
      return widget.festiveHatFileOverride;
    }
    if (!AssetPackRuntime.isFestiveActive) return null;
    final DateTime now = (widget.nowOverride ?? DateTime.now)();
    final String hatIcon =
        (now.month == 12 && now.day >= 15 && now.day <= 30)
            ? 'santa-hat.png'
            : 'party-hat.png';
    return AssetPackRuntime.resolveFestiveImage(hatIcon);
  }

  Size _measureLine({
    required BuildContext context,
    required String text,
    required double fontSize,
    required FontWeight fontWeight,
    required bool applyTextScale,
  }) {
    final String fontFamily = AssetPackRuntime.effectiveFontFamily;
    final TextScaler scaler =
        applyTextScale ? MediaQuery.textScalerOf(context) : TextScaler.noScaling;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontWeight: fontWeight,
        ),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    return painter.size;
  }

  bool _hasRealSprites() {
    final File? f = widget.poseFileResolverOverride != null
        ? widget.poseFileResolverOverride!(GingerCatPose.sitFront.fileName)
        : AssetPackRuntime.resolveGingerCatImage(GingerCatPose.sitFront.fileName);
    return f != null && f.existsSync();
  }

  void _ensureMachineMetrics(GingerCatStageMetrics metrics) {
    if (_machine == null) {
      _machine = GingerCatStateMachine(
        metrics: metrics,
        config: widget.config,
        random: widget.randomSeed != null ? math.Random(widget.randomSeed) : null,
      );
      _pushSnapshot();
      _syncTicker();
      return;
    }
    final old = _machine!.metrics;
    final bool geomChanged = (old.availableWidth - metrics.availableWidth).abs() > 1.0 ||
        (old.textWidth - metrics.textWidth).abs() > 1.0 ||
        (old.textHeight - metrics.textHeight).abs() > 1.0 ||
        old.hasFestiveHat != metrics.hasFestiveHat ||
        old.isTablet != metrics.isTablet;
    if (geomChanged) {
      _machine!.updateMetrics(metrics, resetState: true);
      _pushSnapshot();
      _syncTicker();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isPluginActive) {
      return widget.child;
    }

    final t = context.appTokens;
    final bool isTablet = context.isTabletWindow;
    final bool showLine1 = widget.showUsername && widget.showGreeting;
    final String greetingText = getWelcomeMessage();
    final String nameText = !widget.showUsername ? "home".tr() : widget.username;
    final File? hatFile = _resolveFestiveHatFile(isTablet);
    final bool hasHat = hatFile != null;

    final Size line1Size = showLine1
        ? _measureLine(
            context: context,
            text: greetingText,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            applyTextScale: true,
          )
        : Size.zero;
    final Size line2Size = _measureLine(
      context: context,
      text: nameText,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      applyTextScale: false,
    );

    final double textWidth = math.max(line1Size.width, line2Size.width);
    final double greetingHeight = line1Size.height + line2Size.height;
    // Tablet adds a compact 13sp date/time line directly under the greeting (4px gap).
    final double tabletClockReserve = isTablet ? 22.0 : 0.0;
    const double textOriginX = 9.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 18.0;
        final double screenW = MediaQuery.sizeOf(context).width;
        final double catHeight = widget.config.computeCatHeight(screenW);
        final double catRenderWidth = widget.config.computeCatRenderWidth(catHeight);
        final double catBodyWidth = widget.config.computeCatBodyWidth(catHeight);
        final double stageHeight = math.max(greetingHeight + tabletClockReserve, catHeight * 0.96);
        final double baselineY = stageHeight - tabletClockReserve;

        final metrics = GingerCatStageMetrics(
          availableWidth: availableWidth,
          stageHeight: stageHeight,
          textWidth: textWidth,
          textHeight: greetingHeight,
          textOriginX: textOriginX,
          baselineY: baselineY,
          catHeight: catHeight,
          catBodyWidth: catBodyWidth,
          catRenderWidth: catRenderWidth,
          hasFestiveHat: hasHat,
          isTablet: isTablet,
        );
        _ensureMachineMetrics(metrics);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: availableWidth,
                maxWidth: availableWidth,
                minHeight: stageHeight,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomLeft,
                children: [
                  // Keep exact original layout height, Tappable hit-target, and Tablet clock line
                  widget.child,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: ValueListenableBuilder<GingerCatFrameSnapshot?>(
                          valueListenable: _frameNotifier,
                          builder: (context, snap, _) {
                            final frame = snap ??
                                (_effectiveReduceMotion()
                                    ? _machine!.staticSnapshot()
                                    : _machine!.snapshot);
                            final double hatSize = showLine1 ? 20.0 : 28.0;
                            final double textCenterX =
                                textOriginX + textWidth * 0.5;
                            final double textCenterY =
                                baselineY - greetingHeight * 0.5;

                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // Grounding shadow + dust puffs + teleport shimmer
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: GingerCatEffectsPainter(
                                      snapshot: frame,
                                      baselineY: baselineY,
                                      catBodyWidth: catBodyWidth,
                                      textCenterX: textCenterX,
                                      textCenterY: textCenterY,
                                      isDark: t.isDark,
                                      shimmerColor: t.accent,
                                    ),
                                  ),
                                ),

                                // Animated 2-line greeting clone (exact theme/font/scroll transforms)
                                Positioned(
                                  left: textOriginX,
                                  bottom: tabletClockReserve,
                                  child: Opacity(
                                    opacity: frame.textOpacity.clamp(0.0, 1.0),
                                    child: Transform(
                                      alignment: frame.textPivotRight
                                          ? Alignment.bottomRight
                                          : Alignment.bottomLeft,
                                      transform: Matrix4.identity()
                                        ..translate(
                                          frame.textOffsetX,
                                          frame.textOffsetY,
                                        )
                                        ..rotateZ(frame.textAngle)
                                        ..scale(
                                          frame.textScale,
                                          frame.textScale,
                                        ),
                                      child: _GreetingClone(
                                        animationControllerHeader:
                                            widget.animationControllerHeader,
                                        animationControllerHeader2:
                                            widget.animationControllerHeader2,
                                        showLine1: showLine1,
                                        greetingText: greetingText,
                                        nameText: nameText,
                                        tokens: t,
                                        attachedHatFile:
                                            (hasHat && !frame.hatDetached)
                                                ? hatFile
                                                : null,
                                        hatSize: hatSize,
                                      ),
                                    ),
                                  ),
                                ),

                                // Detached Festive Hat physics layer (phone only)
                                if (hasHat && frame.hatDetached)
                                  Positioned(
                                    left: frame.hatX,
                                    top: frame.hatY,
                                    child: Opacity(
                                      opacity: frame.hatOpacity.clamp(0.0, 1.0),
                                      child: Transform.rotate(
                                        angle: frame.hatAngle,
                                        child: Transform.scale(
                                          scale: frame.hatScale,
                                          child: Image.file(
                                            hatFile,
                                            width: hatSize,
                                            gaplessPlayback: true,
                                            errorBuilder: (_, __, ___) =>
                                                const SizedBox.shrink(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                // Cat sprite layer (bottom-center paws anchored at baselineY)
                                if (frame.catVisible)
                                  _buildCatLayer(
                                    frame: frame,
                                    baselineY: baselineY,
                                    catRenderWidth: catRenderWidth,
                                    catHeight: catHeight,
                                    catBodyWidth: catBodyWidth,
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<GingerCatFrameSnapshot?>(
              valueListenable: _frameNotifier,
              builder: (context, snap, _) {
                final frame = snap ?? _machine!.snapshot;
                return GingerCatDebugControls(
                  currentPhase: frame.phase,
                  isFullScript: frame.isFullScript,
                  speedMultiplier: _speedMultiplier,
                  usingSprites: _hasRealSprites(),
                  textWidth: textWidth,
                  catBodyWidth: catBodyWidth,
                  availableWidth: availableWidth,
                  forceShowForTest: widget.showDebugControlsOverride ?? false,
                  onJumpToPhase: (phase) {
                    _machine?.jumpToPhase(phase);
                    _pushSnapshot();
                    _syncTicker();
                  },
                  onToggleSpeed: () {
                    setState(() {
                      _speedMultiplier = _speedMultiplier > 1.0 ? 1.0 : 2.0;
                    });
                  },
                  onInstallLocalV110: widget.onInstallLocalV110 ??
                      (kDebugMode
                          ? () async {
                              final res = await GingerCatUnlockService(
                                manager: PluginManager(database),
                                registryService: PluginRegistryService(),
                              ).installDebugBundledV110();
                              if (mounted) {
                                _lastPrecachedVersion = null;
                                _precacheSpritesIfNeeded();
                                setState(() {});
                              }
                              return res.message ??
                                  (res.outcome ==
                                              GingerCatUnlockOutcome
                                                  .unlockedAndInstalled ||
                                          res.outcome ==
                                              GingerCatUnlockOutcome
                                                  .alreadyInstalled
                                      ? 'Đã cài và kích hoạt v1.1.0 cục bộ.'
                                      : 'Không cài được gói cục bộ.');
                            }
                          : null),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildCatLayer({
    required GingerCatFrameSnapshot frame,
    required double baselineY,
    required double catRenderWidth,
    required double catHeight,
    required double catBodyWidth,
  }) {
    final Widget catVisual = Opacity(
      opacity: frame.catOpacity.clamp(0.0, 1.0),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..rotateZ(frame.catAngle)
          ..scale(
            frame.catFacingRight ? frame.catScaleX : -frame.catScaleX,
            frame.catScaleY,
          ),
        child: GingerCatSprite(
          pose: frame.pose,
          renderWidth: catRenderWidth,
          renderHeight: catHeight,
          bodyWidth: catBodyWidth,
          fileResolver: widget.poseFileResolverOverride,
        ),
      ),
    );

    final Widget positioned = Positioned(
      left: frame.catCenterX - catRenderWidth * 0.5,
      top: baselineY + frame.catGroundOffsetY - catHeight,
      child: catVisual,
    );

    if (!frame.clipBelowBaseline) {
      return positioned;
    }

    // Clip below the greeting baseline during PEEK so only the head rises above the ledge.
    return Positioned.fill(
      child: ClipRect(
        clipper: _BaselineClipper(baselineY: baselineY),
        child: Stack(
          clipBehavior: Clip.none,
          children: [positioned],
        ),
      ),
    );
  }
}

class _BaselineClipper extends CustomClipper<Rect> {
  const _BaselineClipper({required this.baselineY});

  final double baselineY;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(-200.0, -300.0, size.width + 200.0, baselineY);
  }

  @override
  bool shouldReclip(covariant _BaselineClipper oldClipper) {
    return oldClipper.baselineY != baselineY;
  }
}

class _GreetingClone extends StatelessWidget {
  const _GreetingClone({
    required this.animationControllerHeader,
    required this.animationControllerHeader2,
    required this.showLine1,
    required this.greetingText,
    required this.nameText,
    required this.tokens,
    required this.attachedHatFile,
    required this.hatSize,
  });

  final AnimationController animationControllerHeader;
  final AnimationController animationControllerHeader2;
  final bool showLine1;
  final String greetingText;
  final String nameText;
  final AppThemeTokens tokens;
  final File? attachedHatFile;
  final double hatSize;

  Widget _wrapHat(Widget child, {required bool active}) {
    if (!active || attachedHatFile == null) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        PositionedDirectional(
          start: -7,
          top: -16.6,
          child: Transform.rotate(
            angle: -0.24,
            child: Image.file(
              attachedHatFile!,
              width: hatSize,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLine1)
          AnimatedBuilder(
            animation: animationControllerHeader,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, 20 - 20 * animationControllerHeader.value),
              child: child,
            ),
            child: FadeTransition(
              opacity: animationControllerHeader2,
              child: _wrapHat(
                TextFont(
                  text: greetingText,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  textColor: tokens.textSecondary,
                ),
                active: true,
              ),
            ),
          ),
        AnimatedBuilder(
          animation: animationControllerHeader,
          builder: (_, child) => Transform.scale(
            alignment: AlignmentDirectional.bottomStart,
            scale: animationControllerHeader.value < 0.5
                ? 0.5 * 0.4 + 0.6
                : animationControllerHeader.value * 0.4 + 0.6,
            child: child,
          ),
          child: MediaQuery.withNoTextScaling(
            child: _wrapHat(
              TextFont(
                text: nameText,
                fontWeight: FontWeight.w700,
                fontSize: 28,
                textColor: tokens.textPrimary,
              ),
              active: !showLine1,
            ),
          ),
        ),
      ],
    );
  }
}

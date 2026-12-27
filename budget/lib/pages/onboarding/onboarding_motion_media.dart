import 'dart:async';
import 'dart:io';

import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

/// Describes a full-bleed onboarding visual scene with paired dark (Web3 lime)
/// and light (Pocket Glass pink) looping MP4 videos and instant posters.
@immutable
class OnboardingMediaScene {
  const OnboardingMediaScene({
    required this.id,
    required this.darkAssetStem,
    required this.lightAssetStem,
    required this.fallbackIcon,
    this.darkFallbackPosterStem,
    this.lightFallbackPosterStem,
    this.fallbackAssetBuilder,
  });

  final String id;

  /// Filename stem inside `assets/onboarding/media/` (without extension).
  final String darkAssetStem;
  final String lightAssetStem;
  final String? darkFallbackPosterStem;
  final String? lightFallbackPosterStem;
  final IconData fallbackIcon;
  final String Function(ProAssets assets)? fallbackAssetBuilder;

  String stemFor({required bool isLight}) =>
      isLight ? lightAssetStem : darkAssetStem;

  String videoAssetPath({required bool isLight}) =>
      'assets/onboarding/media/${stemFor(isLight: isLight)}.mp4';

  String posterAssetPath({required bool isLight}) =>
      'assets/onboarding/media/${stemFor(isLight: isLight)}_poster.webp';

  String? fallbackPosterAssetPath({required bool isLight}) {
    final stem = isLight ? lightFallbackPosterStem : darkFallbackPosterStem;
    if (stem == null) return null;
    return 'assets/onboarding/media/${stem}_poster.webp';
  }

  static const OnboardingMediaScene welcome = OnboardingMediaScene(
    id: 'v0_welcome',
    darkAssetStem: 'v0_welcome_dark',
    lightAssetStem: 'v0_welcome_light',
    fallbackIcon: Icons.account_balance_wallet_rounded,
    fallbackAssetBuilder: _heroFallback,
  );

  static const OnboardingMediaScene voice = OnboardingMediaScene(
    id: 'v1_voice',
    darkAssetStem: 'v1_voice_dark',
    lightAssetStem: 'v1_voice_light',
    fallbackIcon: Icons.mic_rounded,
    fallbackAssetBuilder: _cashflowFallback,
  );

  static const OnboardingMediaScene notifications = OnboardingMediaScene(
    id: 'v2_notif',
    darkAssetStem: 'v2_notif_dark',
    lightAssetStem: 'v2_notif_light',
    fallbackIcon: Icons.notifications_active_rounded,
    fallbackAssetBuilder: _cashflowFallback,
  );

  static const OnboardingMediaScene receipt = OnboardingMediaScene(
    id: 'v3_receipt',
    darkAssetStem: 'v3_receipt_dark',
    lightAssetStem: 'v3_receipt_light',
    fallbackIcon: Icons.document_scanner_rounded,
    fallbackAssetBuilder: _overviewFallback,
  );

  static const OnboardingMediaScene multiWallet = OnboardingMediaScene(
    id: 'v4_wallet',
    darkAssetStem: 'v4_wallet_dark',
    lightAssetStem: 'v4_wallet_light',
    fallbackIcon: Icons.account_balance_wallet_outlined,
    fallbackAssetBuilder: _heroFallback,
  );

  static const OnboardingMediaScene stocks = OnboardingMediaScene(
    id: 'v5_stock',
    darkAssetStem: 'v5_stock_dark',
    lightAssetStem: 'v5_stock_light',
    fallbackIcon: Icons.candlestick_chart_rounded,
    fallbackAssetBuilder: _trendFallback,
  );

  static const OnboardingMediaScene plugins = OnboardingMediaScene(
    id: 'v6_plugin',
    darkAssetStem: 'v6_plugin_dark',
    lightAssetStem: 'v6_plugin_light',
    fallbackIcon: Icons.extension_rounded,
    fallbackAssetBuilder: _badgeFallback,
  );

  static const OnboardingMediaScene pluginsBanner = OnboardingMediaScene(
    id: 'v6_plugin_banner',
    darkAssetStem: 'v6_plugin_banner_dark',
    lightAssetStem: 'v6_plugin_banner_light',
    darkFallbackPosterStem: 'v6_plugin_dark',
    lightFallbackPosterStem: 'v6_plugin_light',
    fallbackIcon: Icons.extension_rounded,
    fallbackAssetBuilder: _badgeFallback,
  );

  static const OnboardingMediaScene formHeader = OnboardingMediaScene(
    id: 'v7_header',
    darkAssetStem: 'v7_header_dark',
    lightAssetStem: 'v7_header_light',
    darkFallbackPosterStem: 'v0_welcome_dark',
    lightFallbackPosterStem: 'v0_welcome_light',
    fallbackIcon: Icons.auto_awesome_rounded,
    fallbackAssetBuilder: _heroFallback,
  );

  static String _heroFallback(ProAssets a) => a.heroNetWorth;
  static String _cashflowFallback(ProAssets a) => a.bentoCashflow;
  static String _overviewFallback(ProAssets a) => a.bannerOverview;
  static String _trendFallback(ProAssets a) => a.bentoTrend;
  static String _badgeFallback(ProAssets a) => a.badgeEz;
}

/// Checks Android Battery Saver mode without adding any third-party plugin.
class PowerSaveModeDetector {
  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/v2_native_queue');

  @visibleForTesting
  static bool? overrideValue;

  static Future<bool> isPowerSaveMode() async {
    if (overrideValue != null) return overrideValue!;
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('isPowerSaveMode');
      return result == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

/// Bounded controller pool guaranteeing at most [maxLiveControllers] (2) active
/// [VideoPlayerController] instances at any time: active slide + preloaded next.
///
/// Keyed by asset path (`<stem>.mp4`), NOT by locale, so switching VN/UK flags
/// never tears down or reloads a playing video.
class OnboardingVideoPool extends ChangeNotifier {
  OnboardingVideoPool({
    this.maxLiveControllers = 2,
    this.enableVideo = true,
  });

  final int maxLiveControllers;
  final bool enableVideo;

  final Map<String, VideoPlayerController> _controllers =
      <String, VideoPlayerController>{};
  final Set<String> _initializing = <String>{};
  final Set<String> _failedAssets = <String>{};
  final List<String> _lruOrder = <String>[];

  String? _activeAsset;
  bool _pausedByLifecycle = false;
  bool _motionDisabled = false;
  bool _disposed = false;
  Set<String>? _manifestAssets;
  Future<Set<String>>? _manifestLoadFuture;

  @visibleForTesting
  int get liveControllerCount => _controllers.length;

  @visibleForTesting
  List<String> get liveAssetKeys => List<String>.unmodifiable(_controllers.keys);

  bool get shouldPlayVideo =>
      enableVideo && !_motionDisabled && !_pausedByLifecycle;

  /// Controls gentle poster float/breath motion when no MP4 video is playing.
  /// Tied to [enableVideo] so widget tests with `enableVideo: false` stay
  /// completely deterministic and `pumpAndSettle()` never hangs.
  bool get allowPosterMotion =>
      enableVideo && !_motionDisabled && !_pausedByLifecycle;

  VideoPlayerController? controllerFor(String assetPath) =>
      _controllers[assetPath];

  bool isInitialized(String assetPath) {
    final c = _controllers[assetPath];
    return c != null && c.value.isInitialized;
  }

  bool hasFailed(String assetPath) => _failedAssets.contains(assetPath);

  /// True only when no MP4 is available (missing from bundle or failed to
  /// initialize), so the poster should display gentle idle motion. While a
  /// bundled MP4 is initializing or ready, returns false so frame 0 of the
  /// poster and frame 0 of the video stay locked 1:1 with zero scale jump.
  bool isPosterOnlyFallback(String assetPath) =>
      _failedAssets.contains(assetPath);

  /// Lightweight swipe-time activation: switches active playback to an
  /// already-initialized controller and pauses others WITHOUT calling
  /// `dispose()` or `initialize()` mid-drag/fling.
  void activateDuringSwipe(String activeAsset) {
    if (_disposed) return;
    _activeAsset = activeAsset;
    if (!enableVideo || _motionDisabled) return;

    bool changed = false;
    for (final entry in _controllers.entries) {
      final c = entry.value;
      if (!c.value.isInitialized) continue;
      if (entry.key == activeAsset) {
        if (!_pausedByLifecycle && !c.value.isPlaying) {
          unawaited(c.play());
          changed = true;
        }
      } else if (c.value.isPlaying) {
        unawaited(c.pause());
      }
    }
    if (changed) _safeNotify();
  }

  void setMotionDisabled(bool disabled) {
    if (_motionDisabled == disabled) return;
    _motionDisabled = disabled;
    if (disabled) {
      _disposeAllControllers();
    } else if (_activeAsset != null && !_pausedByLifecycle) {
      _ensureLoaded(_activeAsset!, autoPlay: true);
    }
    _safeNotify();
  }

  void setLifecyclePaused(bool paused) {
    if (_pausedByLifecycle == paused) return;
    _pausedByLifecycle = paused;
    if (paused) {
      for (final c in _controllers.values) {
        if (c.value.isInitialized && c.value.isPlaying) {
          unawaited(c.pause());
        }
      }
    } else if (!_motionDisabled && _activeAsset != null) {
      final active = _controllers[_activeAsset!];
      if (active != null && active.value.isInitialized) {
        unawaited(active.play());
      } else {
        _ensureLoaded(_activeAsset!, autoPlay: true);
      }
    }
  }

  /// Focuses [activeAsset] for playback and optionally preloads [preloadAsset].
  /// Any other controllers beyond [maxLiveControllers] are immediately disposed.
  void focus({
    required String activeAsset,
    String? preloadAsset,
  }) {
    if (_disposed) return;
    _activeAsset = activeAsset;

    if (!enableVideo || _motionDisabled) {
      return;
    }

    // Pause non-active controllers immediately so only the visible clip runs.
    for (final entry in _controllers.entries) {
      if (entry.key != activeAsset &&
          entry.value.value.isInitialized &&
          entry.value.value.isPlaying) {
        unawaited(entry.value.pause());
      }
    }

    final keep = <String>{activeAsset};
    if (preloadAsset != null && preloadAsset != activeAsset) {
      keep.add(preloadAsset);
    }

    // Dispose controllers outside the active + next window right away.
    final toRemove = _controllers.keys.where((k) => !keep.contains(k)).toList();
    for (final key in toRemove) {
      _disposeKey(key);
    }

    _ensureLoaded(activeAsset, autoPlay: !_pausedByLifecycle);
    if (preloadAsset != null && preloadAsset != activeAsset) {
      _ensureLoaded(preloadAsset, autoPlay: false);
    }
  }

  void pauseAll() {
    for (final c in _controllers.values) {
      if (c.value.isInitialized && c.value.isPlaying) {
        unawaited(c.pause());
      }
    }
  }

  void _touchLru(String key) {
    _lruOrder.remove(key);
    _lruOrder.add(key);
  }

  void _evictIfNeeded(String protectedKey) {
    while (_controllers.length >= maxLiveControllers && _lruOrder.isNotEmpty) {
      final candidate = _lruOrder.firstWhere(
        (k) => k != protectedKey && k != _activeAsset,
        orElse: () => _lruOrder.first,
      );
      if (candidate == _activeAsset && _controllers.length < maxLiveControllers) {
        break;
      }
      _disposeKey(candidate);
    }
  }

  void _ensureLoaded(String assetPath, {required bool autoPlay}) {
    if (_disposed || !enableVideo || _motionDisabled) return;
    if (_failedAssets.contains(assetPath)) return;

    final existing = _controllers[assetPath];
    if (existing != null) {
      _touchLru(assetPath);
      if (existing.value.isInitialized) {
        if (autoPlay && !_pausedByLifecycle && assetPath == _activeAsset) {
          unawaited(existing.play());
        } else if (!autoPlay && existing.value.isPlaying) {
          unawaited(existing.pause());
        }
      }
      return;
    }

    if (_initializing.contains(assetPath)) return;
    _initializing.add(assetPath);

    unawaited(_initAsset(assetPath, autoPlay: autoPlay));
  }

  Future<bool> _assetExistsInBundle(String assetPath) async {
    try {
      final cached = _manifestAssets;
      if (cached != null) return cached.contains(assetPath);
      final future = _manifestLoadFuture ??= AssetManifest.loadFromAssetBundle(
        rootBundle,
      ).then((manifest) => manifest.listAssets().toSet());
      final assets = await future;
      _manifestAssets = assets;
      return assets.contains(assetPath);
    } catch (_) {
      // Safe fallback if AssetManifest is unavailable in a custom test bundle.
      try {
        await rootBundle.load(assetPath);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  Future<void> _initAsset(String assetPath, {required bool autoPlay}) async {
    VideoPlayerController? controller;
    try {
      // Silently skip assets not yet dropped into the bundle so posters render
      // cleanly with zero noisy decoder or missing-asset exceptions.
      final exists = await _assetExistsInBundle(assetPath);
      if (!exists) {
        _failedAssets.add(assetPath);
        _initializing.remove(assetPath);
        return;
      }
      if (_disposed || _motionDisabled) {
        _initializing.remove(assetPath);
        return;
      }

      _evictIfNeeded(assetPath);

      controller = VideoPlayerController.asset(
        assetPath,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await controller.initialize();
      if (_disposed || _motionDisabled) {
        await controller.dispose();
        _initializing.remove(assetPath);
        return;
      }

      // Discard if this asset fell out of focus while initializing.
      if (_activeAsset != null &&
          assetPath != _activeAsset &&
          _controllers.length >= maxLiveControllers) {
        await controller.dispose();
        _initializing.remove(assetPath);
        return;
      }

      await controller.setLooping(true);
      await controller.setVolume(0.0);

      _controllers[assetPath] = controller;
      _touchLru(assetPath);
      _initializing.remove(assetPath);

      if (autoPlay && !_pausedByLifecycle && assetPath == _activeAsset) {
        await controller.play();
      }
      _safeNotify();
    } catch (e) {
      debugPrint('OnboardingVideoPool fallback to poster for $assetPath: $e');
      _failedAssets.add(assetPath);
      _initializing.remove(assetPath);
      if (controller != null) {
        unawaited(controller.dispose());
      }
      _safeNotify();
    }
  }

  void _disposeKey(String key) {
    final c = _controllers.remove(key);
    _lruOrder.remove(key);
    if (c != null) {
      unawaited(c.dispose());
    }
  }

  void _disposeAllControllers() {
    final values = _controllers.values.toList();
    _controllers.clear();
    _lruOrder.clear();
    _initializing.clear();
    for (final c in values) {
      unawaited(c.dispose());
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _disposeAllControllers();
    super.dispose();
  }
}

/// Full-bleed background media surface showing the poster immediately (no black
/// flash) and crossfading into the muted looping video when initialized.
/// When no MP4 is bundled yet and motion is allowed, applies a gentle
/// compositor-only floating motion on the poster (auto-disabled under
/// reduce-motion, battery saver, or backgrounding).
class OnboardingMediaLayer extends StatefulWidget {
  const OnboardingMediaLayer({
    super.key,
    required this.scene,
    required this.pool,
    required this.isLight,
    this.parallaxOffset = 0.0,
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
    this.animatePosterFallback = true,
  });

  final OnboardingMediaScene scene;
  final OnboardingVideoPool pool;
  final bool isLight;
  final double parallaxOffset;
  final Alignment alignment;
  final BoxFit fit;

  /// When false, the fallback poster remains completely static (no repeating
  /// idle drift/scale animation). Use false for reusable in-app cards so
  /// widget tests and dense app screens never run idle repeating animations.
  final bool animatePosterFallback;

  @override
  State<OnboardingMediaLayer> createState() => _OnboardingMediaLayerState();
}

class _OnboardingMediaLayerState extends State<OnboardingMediaLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _posterMotionController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  late final Animation<double> _posterCurve = CurvedAnimation(
    parent: _posterMotionController,
    curve: Curves.easeInOutSine,
  );

  @override
  void initState() {
    super.initState();
    widget.pool.addListener(_syncPosterAnimation);
    _syncPosterAnimation();
  }

  @override
  void didUpdateWidget(covariant OnboardingMediaLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pool != widget.pool) {
      oldWidget.pool.removeListener(_syncPosterAnimation);
      widget.pool.addListener(_syncPosterAnimation);
    }
    _syncPosterAnimation();
  }

  void _syncPosterAnimation() {
    final videoPath = widget.scene.videoAssetPath(isLight: widget.isLight);
    final controller = widget.pool.controllerFor(videoPath);
    final videoReady = widget.pool.shouldPlayVideo &&
        controller != null &&
        controller.value.isInitialized;
    final shouldAnimatePoster = widget.animatePosterFallback &&
        widget.pool.allowPosterMotion &&
        !videoReady &&
        widget.pool.isPosterOnlyFallback(videoPath);

    if (shouldAnimatePoster) {
      if (!_posterMotionController.isAnimating) {
        _posterMotionController.repeat(reverse: true);
      }
    } else if (_posterMotionController.isAnimating ||
        _posterMotionController.value != 0.0) {
      _posterMotionController.stop();
      _posterMotionController.value = 0.0;
    }
  }

  @override
  void dispose() {
    widget.pool.removeListener(_syncPosterAnimation);
    _posterMotionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final assets = ProAssets.of(context);
    final videoPath = widget.scene.videoAssetPath(isLight: widget.isLight);
    final posterPath = widget.scene.posterAssetPath(isLight: widget.isLight);

    return ClipRect(
      child: ColoredBox(
        color: pro.bgBase,
        child: ListenableBuilder(
          listenable: widget.pool,
          builder: (context, _) {
            final controller = widget.pool.controllerFor(videoPath);
            final showVideo = widget.pool.shouldPlayVideo &&
                controller != null &&
                controller.value.isInitialized;
            final posterOnlyFallback =
                widget.pool.isPosterOnlyFallback(videoPath);

            final proAssetsFallback =
                widget.scene.fallbackAssetBuilder?.call(assets);
            Widget buildProOrIconFallback() {
              if (proAssetsFallback == null) {
                return _IconFallbackBackdrop(
                  icon: widget.scene.fallbackIcon,
                  pro: pro,
                );
              }
              return Image.asset(
                proAssetsFallback,
                fit: BoxFit.contain,
                alignment: const Alignment(0, -0.35),
                filterQuality: FilterQuality.high,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => _IconFallbackBackdrop(
                  icon: widget.scene.fallbackIcon,
                  pro: pro,
                ),
              );
            }

            final fallbackPosterPath = widget.scene.fallbackPosterAssetPath(
              isLight: widget.isLight,
            );
            final posterImage = Image.asset(
              posterPath,
              fit: widget.fit,
              alignment: widget.alignment,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) {
                if (fallbackPosterPath != null) {
                  return Image.asset(
                    fallbackPosterPath,
                    fit: widget.fit,
                    alignment: widget.alignment,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => buildProOrIconFallback(),
                  );
                }
                return buildProOrIconFallback();
              },
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Instant frame-0 poster locked 1:1 with video frame 0.
                // Gentle idle motion only activates when no MP4 is available.
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _posterCurve,
                    builder: (context, child) {
                      final active = widget.animatePosterFallback &&
                          widget.pool.allowPosterMotion &&
                          !showVideo &&
                          posterOnlyFallback;
                      if (!active) return child!;
                      final t = _posterCurve.value;
                      final driftY = (t - 0.5) * 12.0; // ±6px
                      final scale = 1.0 + 0.025 * t;
                      return Transform.translate(
                        offset: Offset(0, driftY),
                        child: Transform.scale(
                          scale: scale,
                          child: child,
                        ),
                      );
                    },
                    child: posterImage,
                  ),
                ),
                // 2. Looping muted video smoothly revealed at exact same scale.
                if (controller != null && controller.value.isInitialized)
                  AnimatedOpacity(
                    opacity: showVideo ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOut,
                    child: FittedBox(
                      fit: widget.fit,
                      alignment: widget.alignment,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: controller.value.size.width > 0
                            ? controller.value.size.width
                            : 720,
                        height: controller.value.size.height > 0
                            ? controller.value.size.height
                            : 1280,
                        child: VideoPlayer(controller),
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

class _IconFallbackBackdrop extends StatelessWidget {
  const _IconFallbackBackdrop({
    required this.icon,
    required this.pro,
  });

  final IconData icon;
  final ProTokens pro;

  @override
  Widget build(BuildContext context) {
    final glowColor =
        pro.isPocket ? const Color(0xFFD77BB0) : pro.brandLimeText;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            pro.bgElevated,
            pro.bgBase,
          ],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, -0.3),
        child: Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                glowColor.withOpacity(0.24),
                Colors.transparent,
              ],
            ),
          ),
          child: Icon(icon, size: 60, color: glowColor.withOpacity(0.9)),
        ),
      ),
    );
  }
}

/// Bottom scrim (~42% height) matching theme base color so text stays crisp
/// over bright or dark full-bleed motion scenes.
class OnboardingBottomScrim extends StatelessWidget {
  const OnboardingBottomScrim({super.key, this.coverage = 0.46});

  final double coverage;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final base = pro.bgBase;
    return IgnorePointer(
      child: FractionallySizedBox(
        heightFactor: coverage.clamp(0.32, 0.72),
        widthFactor: 1.0,
        alignment: Alignment.bottomCenter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.36, 0.72, 1.0],
              colors: [
                base.withOpacity(0.0),
                base.withOpacity(pro.isDark ? 0.62 : 0.74),
                base.withOpacity(pro.isDark ? 0.92 : 0.95),
                base,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Subtle top scrim under status bar / story progress bar so controls stay clear.
class OnboardingTopScrim extends StatelessWidget {
  const OnboardingTopScrim({super.key});

  @override
  Widget build(BuildContext context) {
    final base = context.pro.bgBase;
    return IgnorePointer(
      child: SizedBox(
        height: 112,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                base.withOpacity(0.58),
                base.withOpacity(0.0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared bleeding header media (~32–38% viewport height) for form steps
/// (Policy, Wallet, Permissions, Done), fading cleanly into the theme bg.
class OnboardingFormHeaderMedia extends StatelessWidget {
  const OnboardingFormHeaderMedia({
    super.key,
    required this.scene,
    required this.pool,
    required this.isLight,
    required this.height,
  });

  final OnboardingMediaScene scene;
  final OnboardingVideoPool pool;
  final bool isLight;
  final double height;

  @override
  Widget build(BuildContext context) {
    final base = context.pro.bgBase;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          OnboardingMediaLayer(
            scene: scene,
            pool: pool,
            isLight: isLight,
            alignment: const Alignment(0, -0.3),
            fit: BoxFit.cover,
          ),
          // Smooth fade into form background
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.42, 0.78, 1.0],
                  colors: [
                    base.withOpacity(0.32),
                    base.withOpacity(0.08),
                    base.withOpacity(0.72),
                    base,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared left-panel media for landscape tablet Split-View form steps.
/// Keeps the 16:9 `v7_header` artwork at its native aspect ratio (avoiding
/// ~3× zoom blur inside a tall portrait column) and blends all four edges
/// smoothly into `pro.bgBase`.
class OnboardingFormSideMedia extends StatelessWidget {
  const OnboardingFormSideMedia({
    super.key,
    required this.scene,
    required this.pool,
    required this.isLight,
  });

  final OnboardingMediaScene scene;
  final OnboardingVideoPool pool;
  final bool isLight;

  @override
  Widget build(BuildContext context) {
    final base = context.pro.bgBase;
    return ColoredBox(
      color: base,
      child: Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              OnboardingMediaLayer(
                scene: scene,
                pool: pool,
                isLight: isLight,
                alignment: Alignment.center,
                fit: BoxFit.cover,
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.14, 0.78, 1.0],
                      colors: [
                        base,
                        base.withOpacity(0.0),
                        base.withOpacity(0.0),
                        base,
                      ],
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.22, 0.78, 1.0],
                      colors: [
                        base,
                        base.withOpacity(0.0),
                        base.withOpacity(0.0),
                        base,
                      ],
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
}

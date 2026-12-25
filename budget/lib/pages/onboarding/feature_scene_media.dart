import 'dart:async';

import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';

/// Stateless 1080p WebP poster for an [OnboardingMediaScene] with **zero**
/// video decoders. Ideal for scrollable grids such as the Feature Discovery Hub.
class FeatureScenePoster extends StatelessWidget {
  const FeatureScenePoster({
    super.key,
    required this.scene,
    this.width,
    this.height,
    this.aspectRatio,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
    this.showBottomScrim = false,
    this.scrimOpacity = 0.78,
    this.overlayChild,
    this.borderColor,
  });

  final OnboardingMediaScene scene;
  final double? width;
  final double? height;
  final double? aspectRatio;
  final BorderRadius borderRadius;
  final Alignment alignment;
  final BoxFit fit;
  final bool showBottomScrim;
  final double scrimOpacity;
  final Widget? overlayChild;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final ProTokens pro = context.pro;
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final String posterPath = scene.posterAssetPath(isLight: isLight);
    final String? fallbackPosterPath =
        scene.fallbackPosterAssetPath(isLight: isLight);
    final String? proFallback =
        scene.fallbackAssetBuilder?.call(ProAssets.of(context));

    Widget buildFallback() {
      if (proFallback != null) {
        return Image.asset(
          proFallback,
          fit: BoxFit.contain,
          alignment: const Alignment(0, -0.25),
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _SceneIconBackdrop(
            icon: scene.fallbackIcon,
            pro: pro,
          ),
        );
      }
      return _SceneIconBackdrop(icon: scene.fallbackIcon, pro: pro);
    }

    Widget content = ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: pro.bgBase,
          borderRadius: borderRadius,
          border: borderColor != null ? Border.all(color: borderColor!) : null,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              posterPath,
              fit: fit,
              alignment: alignment,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) {
                if (fallbackPosterPath != null) {
                  return Image.asset(
                    fallbackPosterPath,
                    fit: fit,
                    alignment: alignment,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => buildFallback(),
                  );
                }
                return buildFallback();
              },
            ),
            if (showBottomScrim)
              _FeatureBottomScrim(
                baseColor: pro.bgBase,
                opacity: scrimOpacity,
                isDark: pro.isDark,
              ),
            if (overlayChild != null) overlayChild!,
          ],
        ),
      ),
    );

    if (aspectRatio != null) {
      content = AspectRatio(aspectRatio: aspectRatio!, child: content);
    }
    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }
    return content;
  }
}

/// Reusable in-app motion media surface backed by a single-controller
/// [OnboardingVideoPool] (`maxLiveControllers: 1`).
///
/// Automatically respects:
/// - App theme brightness (Dark Web3 lime / Light Pocket Glass pink)
/// - `TickerMode.of(context)` (pauses inside offstage `IndexedStack` tabs)
/// - `AppLifecycleState` (pauses when backgrounded)
/// - Reduce Motion (`MediaQuery.disableAnimationsOf`) & `ProSettingKeys.motionEnabled`
/// - Android Battery Saver (`PowerSaveModeDetector.isPowerSaveMode()`)
/// - Static poster fallback (`animatePosterFallback: false`) so cards never run
///   infinite idle animations when video is unavailable or disabled.
class FeatureSceneMedia extends StatefulWidget {
  const FeatureSceneMedia({
    super.key,
    required this.scene,
    this.width,
    this.height,
    this.aspectRatio,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
    this.playVideo = true,
    this.showBottomScrim = false,
    this.scrimOpacity = 0.78,
    this.overlayChild,
    this.borderColor,
  });

  final OnboardingMediaScene scene;
  final double? width;
  final double? height;
  final double? aspectRatio;
  final BorderRadius borderRadius;
  final Alignment alignment;
  final BoxFit fit;
  final bool playVideo;
  final bool showBottomScrim;
  final double scrimOpacity;
  final Widget? overlayChild;
  final Color? borderColor;

  /// Test hook to keep widget tests deterministic with zero video decoder init.
  @visibleForTesting
  static bool disableVideoForTesting = false;

  @override
  State<FeatureSceneMedia> createState() => _FeatureSceneMediaState();
}

class _FeatureSceneMediaState extends State<FeatureSceneMedia>
    with WidgetsBindingObserver {
  late final OnboardingVideoPool _pool;
  bool _powerSaveMode = false;
  bool _tickerEnabled = true;
  bool _appResumed = true;
  bool _reduceMotion = false;
  bool _isLight = false;
  String? _focusedAsset;

  bool get _shouldEnableVideo =>
      widget.playVideo &&
      !FeatureSceneMedia.disableVideoForTesting &&
      !_powerSaveMode &&
      !_reduceMotion &&
      appStateSettings[ProSettingKeys.motionEnabled] != false;

  @override
  void initState() {
    super.initState();
    _pool = OnboardingVideoPool(
      maxLiveControllers: 1,
      enableVideo: widget.playVideo && !FeatureSceneMedia.disableVideoForTesting,
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkPowerSave());
  }

  Future<void> _checkPowerSave() async {
    if (FeatureSceneMedia.disableVideoForTesting || !widget.playVideo) return;
    final bool saving = await PowerSaveModeDetector.isPowerSaveMode();
    if (!mounted || saving == _powerSaveMode) return;
    _powerSaveMode = saving;
    _syncPool();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool nextLight = Theme.of(context).brightness == Brightness.light;
    final bool nextTicker = TickerMode.of(context);
    final bool nextReduce = MediaQuery.disableAnimationsOf(context);
    final bool changed = nextLight != _isLight ||
        nextTicker != _tickerEnabled ||
        nextReduce != _reduceMotion;
    _isLight = nextLight;
    _tickerEnabled = nextTicker;
    _reduceMotion = nextReduce;
    if (changed || _focusedAsset == null) {
      _syncPool();
    }
  }

  @override
  void didUpdateWidget(covariant FeatureSceneMedia oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene.id != widget.scene.id ||
        oldWidget.playVideo != widget.playVideo) {
      _syncPool();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _pool.setLifecyclePaused(!_appResumed || !_tickerEnabled);
  }

  void _syncPool() {
    final bool allowMotion = _shouldEnableVideo;
    _pool.setMotionDisabled(!allowMotion);
    _pool.setLifecyclePaused(!_appResumed || !_tickerEnabled);

    if (!allowMotion) return;
    final String asset = widget.scene.videoAssetPath(isLight: _isLight);
    if (_focusedAsset != asset || !_pool.isInitialized(asset)) {
      _focusedAsset = asset;
      _pool.focus(activeAsset: asset);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pool.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens pro = context.pro;
    Widget content = ClipRRect(
      borderRadius: widget.borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: pro.bgBase,
          borderRadius: widget.borderRadius,
          border: widget.borderColor != null
              ? Border.all(color: widget.borderColor!)
              : null,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            OnboardingMediaLayer(
              scene: widget.scene,
              pool: _pool,
              isLight: _isLight,
              alignment: widget.alignment,
              fit: widget.fit,
              animatePosterFallback: false,
            ),
            if (widget.showBottomScrim)
              _FeatureBottomScrim(
                baseColor: pro.bgBase,
                opacity: widget.scrimOpacity,
                isDark: pro.isDark,
              ),
            if (widget.overlayChild != null) widget.overlayChild!,
          ],
        ),
      ),
    );

    if (widget.aspectRatio != null) {
      content = AspectRatio(aspectRatio: widget.aspectRatio!, child: content);
    }
    if (widget.width != null || widget.height != null) {
      content = SizedBox(
        width: widget.width,
        height: widget.height,
        child: content,
      );
    }
    return content;
  }
}

/// Compact ambient header banner using the 16:9 `v7_header` looping scene,
/// designed for Settings hubs (`AutomationHubPage`, `AiAssistantHubPage`).
class FeatureAmbientBanner extends StatelessWidget {
  const FeatureAmbientBanner({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.height = 116,
    this.scene = OnboardingMediaScene.formHeader,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final double height;
  final OnboardingMediaScene scene;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ProTokens pro = context.pro;
    final BorderRadius radius = BorderRadius.circular(18);

    final Widget banner = FeatureSceneMedia(
      scene: scene,
      height: height,
      borderRadius: radius,
      showBottomScrim: true,
      scrimOpacity: pro.isDark ? 0.88 : 0.90,
      borderColor: pro.borderSubtle,
      overlayChild: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: pro.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: pro.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
      ),
    );

    if (onTap == null) return banner;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: banner,
      ),
    );
  }
}

class _FeatureBottomScrim extends StatelessWidget {
  const _FeatureBottomScrim({
    required this.baseColor,
    required this.opacity,
    required this.isDark,
  });

  final Color baseColor;
  final double opacity;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final double midAlpha = (opacity * (isDark ? 0.45 : 0.58)).clamp(0.0, 1.0);
    final double endAlpha = opacity.clamp(0.0, 1.0);
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.42, 0.78, 1.0],
            colors: [
              baseColor.withOpacity(0.0),
              baseColor.withOpacity(midAlpha * 0.35),
              baseColor.withOpacity(midAlpha),
              baseColor.withOpacity(endAlpha),
            ],
          ),
        ),
      ),
    );
  }
}

class _SceneIconBackdrop extends StatelessWidget {
  const _SceneIconBackdrop({
    required this.icon,
    required this.pro,
  });

  final IconData icon;
  final ProTokens pro;

  @override
  Widget build(BuildContext context) {
    final Color glow =
        pro.isPocket ? const Color(0xFFD77BB0) : pro.brandLimeText;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [pro.bgElevated, pro.bgBase],
        ),
      ),
      child: Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [glow.withOpacity(0.24), Colors.transparent],
            ),
          ),
          child: Icon(icon, size: 32, color: glow.withOpacity(0.92)),
        ),
      ),
    );
  }
}

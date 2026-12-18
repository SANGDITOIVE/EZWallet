import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

/// Matches frame 0 background of `assets/videos/splash.mp4`.
const Color kSplashStartBg = Color(0xFF2F66BE);

/// Matches `APP_BG` final frame of `assets/videos/splash.mp4`.
const Color kSplashAppBg = Color(0xFFF4F7FD);

const String kSplashVideoAsset = 'assets/videos/splash.mp4';
const Duration kSplashFadeOutDuration = Duration(milliseconds: 150);

/// Plays the bundled splash motion video (`2160x2160`) edge-to-edge with
/// `BoxFit.cover`, preserves playback continuously across device rotations,
/// and fades out over 150ms into the app after the final `APP_BG` frame.
class SplashIntroOverlay extends StatefulWidget {
  final VoidCallback? onCompleted;
  final bool? enabledOverride;
  final VideoPlayerController Function(String assetPath)? controllerBuilder;

  const SplashIntroOverlay({
    super.key,
    this.onCompleted,
    this.enabledOverride,
    this.controllerBuilder,
  });

  @override
  State<SplashIntroOverlay> createState() => _SplashIntroOverlayState();
}

class _SplashIntroOverlayState extends State<SplashIntroOverlay> {
  VideoPlayerController? _controller;
  Timer? _safetyTimeout;
  bool _initialized = false;
  bool _fadingOut = false;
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
    if (!_shouldPlay) {
      _dismissed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifyCompleted());
      return;
    }

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _safetyTimeout = Timer(const Duration(seconds: 5), _beginFadeOut);
    _initVideo();
  }

  Future<void> _initVideo() async {
    final controller = widget.controllerBuilder != null
        ? widget.controllerBuilder!(kSplashVideoAsset)
        : VideoPlayerController.asset(
            kSplashVideoAsset,
            videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
          );
    _controller = controller;
    controller.addListener(_onVideoTick);

    try {
      await controller.initialize();
      if (!mounted || _dismissed) {
        await controller.dispose();
        return;
      }
      setState(() {
        _initialized = true;
      });
      await controller.setLooping(false);
      await controller.setVolume(0.0);
      await controller.play();
    } catch (_) {
      _beginFadeOut();
    }
  }

  void _onVideoTick() {
    final controller = _controller;
    if (controller == null || _fadingOut || _dismissed) return;
    final val = controller.value;
    if (!val.isInitialized) return;
    if (val.hasError) {
      _beginFadeOut();
      return;
    }
    final duration = val.duration;
    final completed = val.isCompleted ||
        (duration > Duration.zero &&
            val.position >= duration - const Duration(milliseconds: 16));
    if (completed) {
      _beginFadeOut();
    }
  }

  void _beginFadeOut() {
    if (!mounted || _fadingOut || _dismissed) return;
    _safetyTimeout?.cancel();
    setState(() {
      _fadingOut = true;
    });
  }

  void _onFadeCompleted() {
    if (!mounted || _dismissed) return;
    _disposeVideoController();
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

  void _disposeVideoController() {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onVideoTick);
      controller.dispose();
    }
  }

  @override
  void dispose() {
    _safetyTimeout?.cancel();
    _disposeVideoController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) {
      return const SizedBox.shrink();
    }

    final controller = _controller;
    final videoSize = (controller != null &&
            controller.value.isInitialized &&
            controller.value.size.width > 0 &&
            controller.value.size.height > 0)
        ? controller.value.size
        : const Size(2160, 2160);

    return Positioned.fill(
      child: IgnorePointer(
        ignoring: _fadingOut,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            statusBarIconBrightness:
                _fadingOut ? Brightness.dark : Brightness.light,
            systemNavigationBarIconBrightness:
                _fadingOut ? Brightness.dark : Brightness.light,
            statusBarBrightness:
                _fadingOut ? Brightness.light : Brightness.dark,
          ),
          child: AnimatedOpacity(
            opacity: _fadingOut ? 0.0 : 1.0,
            duration: kSplashFadeOutDuration,
            curve: Curves.easeOut,
            onEnd: () {
              if (_fadingOut) {
                _onFadeCompleted();
              }
            },
            child: ColoredBox(
              color: _fadingOut ? kSplashAppBg : kSplashStartBg,
              child: _initialized && controller != null
                  ? ClipRect(
                      child: SizedBox.expand(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          child: SizedBox(
                            width: videoSize.width,
                            height: videoSize.height,
                            child: VideoPlayer(controller),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

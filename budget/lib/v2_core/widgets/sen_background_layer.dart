import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Global cache for compiled SenUI [ui.FragmentProgram] instances so switching
/// themes or opening Settings previews never reloads shader assets.
class SenShaderCache {
  SenShaderCache._();

  static final Map<AppBackgroundThemeId, ui.FragmentProgram> _programs = {};
  static final Map<AppBackgroundThemeId, Future<ui.FragmentProgram?>>
      _inflight = {};

  static ui.FragmentProgram? getCached(AppBackgroundThemeId id) =>
      _programs[id];

  static Future<ui.FragmentProgram?> load(AppBackgroundThemeSpec spec) {
    final cached = _programs[spec.id];
    if (cached != null) return Future.value(cached);
    return _inflight.putIfAbsent(spec.id, () async {
      try {
        final program = await ui.FragmentProgram.fromAsset(spec.shaderAsset);
        _programs[spec.id] = program;
        return program;
      } catch (e) {
        debugPrint('SenShaderCache: failed to load ${spec.shaderAsset}: $e');
        return null;
      } finally {
        _inflight.remove(spec.id);
      }
    });
  }
}

/// Renders one of the 5 SenUI GLSL shaders with the vertical top-clear to
/// bottom-faded veil. In dark mode, the shader is gently dimmed and overlaid
/// with a dark gray-charcoal veil instead of the light veil.
class SenBackgroundLayer extends StatefulWidget {
  final AppBackgroundThemeSpec theme;
  final bool isPreview;
  final bool animate;
  final double staticTimeSeconds;
  final BorderRadius? borderRadius;

  const SenBackgroundLayer({
    super.key,
    required this.theme,
    this.isPreview = false,
    this.animate = true,
    this.staticTimeSeconds = 2.4,
    this.borderRadius,
  });

  @override
  State<SenBackgroundLayer> createState() => _SenBackgroundLayerState();
}

class _SenBackgroundLayerState extends State<SenBackgroundLayer>
    with SingleTickerProviderStateMixin {
  ui.FragmentProgram? _program;
  Ticker? _ticker;
  double _elapsedSeconds = 0.0;
  Duration _lastTick = Duration.zero;

  bool get _shouldAnimate {
    if (!widget.animate) return false;
    if (appStateSettings['batterySaver'] == true) return false;
    if (appStateSettings['appAnimations'] == AppAnimations.disabled.index) {
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _elapsedSeconds = widget.staticTimeSeconds;
    _loadProgram();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant SenBackgroundLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme.id != widget.theme.id) {
      _loadProgram();
    }
    if (oldWidget.animate != widget.animate) {
      _syncTicker();
    }
  }

  void _loadProgram() {
    final requestedId = widget.theme.id;
    final cached = SenShaderCache.getCached(requestedId);
    if (cached != null) {
      _program = cached;
      return;
    }
    _program = null;
    SenShaderCache.load(widget.theme).then((program) {
      if (!mounted || program == null) return;
      if (widget.theme.id == requestedId) {
        setState(() {
          _program = program;
        });
      }
    });
  }

  void _syncTicker() {
    if (_shouldAnimate) {
      _ticker ??= createTicker((elapsed) {
        if (!mounted) return;
        final dt = _lastTick == Duration.zero
            ? 0.0
            : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.08);
        _lastTick = elapsed;
        if (dt > 0) {
          setState(() {
            _elapsedSeconds += dt * (widget.isPreview ? 0.65 : 0.75);
          });
        }
      });
      if (!_ticker!.isActive) {
        _lastTick = Duration.zero;
        _ticker!.start();
      }
    } else {
      _ticker?.stop();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations && (_ticker?.isActive ?? false)) {
      _ticker?.stop();
    }

    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final surfaceBase = Theme.of(context).colorScheme.background;
    // In dark mode, use a dark neutral gray veil fading into the dark surface;
    // in light mode, use the warm light surface veil matching the reference images.
    final Color veilMid =
        isDark ? const Color(0xFF171A21) : surfaceBase;
    final Color veilBottom = surfaceBase;

    final Widget shaderVisual = _program != null
        ? CustomPaint(
            painter: _SenShaderPainter(
              program: _program!,
              theme: widget.theme,
              timeSeconds: _elapsedSeconds,
              devicePixelRatio: dpr,
              isPreview: widget.isPreview,
            ),
            size: Size.infinite,
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: widget.theme.fallbackColors,
              ),
            ),
          );

    final Widget layered = Stack(
      fit: StackFit.expand,
      children: [
        shaderVisual,
        if (isDark)
          ColoredBox(
            color: Colors.black.withOpacity(widget.theme.darkModeDimOpacity),
          ),
        // Top-clear -> progressively fading veil toward the bottom
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: widget.isPreview
                  ? const [0.0, 0.42, 0.76, 1.0]
                  : const [0.0, 0.24, 0.54, 0.80, 1.0],
              colors: widget.isPreview
                  ? (isDark
                      ? [
                          veilMid.withOpacity(0.06),
                          veilMid.withOpacity(0.24),
                          veilMid.withOpacity(0.72),
                          veilBottom.withOpacity(0.96),
                        ]
                      : [
                          veilMid.withOpacity(0.0),
                          veilMid.withOpacity(0.08),
                          veilMid.withOpacity(0.55),
                          veilBottom.withOpacity(0.94),
                        ])
                  : (isDark
                      ? [
                          veilMid.withOpacity(0.08),
                          veilMid.withOpacity(0.24),
                          veilMid.withOpacity(0.68),
                          veilBottom.withOpacity(0.94),
                          veilBottom,
                        ]
                      : [
                          veilMid.withOpacity(0.0),
                          veilMid.withOpacity(0.08),
                          veilMid.withOpacity(0.52),
                          veilBottom.withOpacity(0.90),
                          veilBottom,
                        ]),
            ),
          ),
        ),
      ],
    );

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: RepaintBoundary(child: layered),
      );
    }
    return RepaintBoundary(child: layered);
  }
}

class _SenShaderPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final AppBackgroundThemeSpec theme;
  final double timeSeconds;
  final double devicePixelRatio;
  final bool isPreview;

  _SenShaderPainter({
    required this.program,
    required this.theme,
    required this.timeSeconds,
    required this.devicePixelRatio,
    required this.isPreview,
  });

  static double _lin(int channel) =>
      math.pow(channel / 255.0, 2.2).toDouble();

  static void _setLinearColor(ui.FragmentShader s, int offset, Color c) {
    s.setFloat(offset, _lin(c.red));
    s.setFloat(offset + 1, _lin(c.green));
    s.setFloat(offset + 2, _lin(c.blue));
  }

  static void _setSrgbColor(ui.FragmentShader s, int offset, Color c) {
    s.setFloat(offset, c.red / 255.0);
    s.setFloat(offset + 1, c.green / 255.0);
    s.setFloat(offset + 2, c.blue / 255.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final shader = program.fragmentShader();
    final double loop = math.max(1.0, theme.loopSeconds);
    final double phase =
        (((timeSeconds / loop) % 1.0) + 1.0) % 1.0 * 6.2831853;
    const double seed = 1.0;
    const double kxDefault = ((seed * 0.618034) % 1.0) * 61.0;
    const double kyDefault = ((seed * 0.754878) % 1.0) * 47.0;

    switch (theme.id) {
      case AppBackgroundThemeId.aurora:
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, kxDefault);
        shader.setFloat(3, kyDefault);
        shader.setFloat(4, phase);
        shader.setFloat(5, 3.0); // bands = 3
        shader.setFloat(6, 1.0); // intensity = 1
        _setSrgbColor(shader, 7, const Color(0xFF05080F));
        _setLinearColor(shader, 10, const Color(0xFF3CF0A0));
        _setLinearColor(shader, 13, const Color(0xFF1FB8C9));
        _setLinearColor(shader, 16, const Color(0xFF6B4DFF));
        _setLinearColor(shader, 19, const Color(0xFFD94CFF));
        break;

      case AppBackgroundThemeId.lightRays:
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, kxDefault);
        shader.setFloat(3, kyDefault);
        shader.setFloat(4, 0.5); // origin top.x
        shader.setFloat(5, 1.22); // origin top.y
        shader.setFloat(6, phase);
        shader.setFloat(7, 1.0); // intensity = 1
        shader.setFloat(8, 0.5); // haze = 0.5
        _setSrgbColor(shader, 9, const Color(0xFF0B1220));
        _setLinearColor(shader, 12, const Color(0xFFFFF6E0));
        _setLinearColor(shader, 15, const Color(0xFFFFD9A0));
        _setLinearColor(shader, 18, const Color(0xFFFF9F6E));
        break;

      case AppBackgroundThemeId.grainGradient:
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, kxDefault);
        shader.setFloat(3, kyDefault);
        shader.setFloat(4, phase);
        shader.setFloat(5, 0.35); // grain = 0.35
        shader.setFloat(6, (loop * 24.0).roundToDouble());
        shader.setFloat(7, 0.0); // shape = linear
        _setLinearColor(shader, 8, const Color(0xFF1D2B64));
        _setLinearColor(shader, 11, const Color(0xFF7B5EA7));
        _setLinearColor(shader, 14, const Color(0xFFF8A46B));
        _setLinearColor(shader, 17, const Color(0xFFFDE2C4));
        break;

      case AppBackgroundThemeId.ditherGradient:
        final double ditherPixel =
            isPreview ? 2.5 : math.max(2.5, 3.0 * (devicePixelRatio.clamp(1.0, 2.0) * 0.65));
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, kxDefault);
        shader.setFloat(3, kyDefault);
        shader.setFloat(4, -10000.0); // pointer x
        shader.setFloat(5, -10000.0); // pointer y
        shader.setFloat(6, phase);
        shader.setFloat(7, ditherPixel); // S
        shader.setFloat(8, 0.0); // A (pointer glow)
        shader.setFloat(9, 0.0); // M (waves)
        _setSrgbColor(shader, 10, const Color(0xFF14102A));
        _setSrgbColor(shader, 13, const Color(0xFF4B2FD1));
        _setSrgbColor(shader, 16, const Color(0xFFFF6FA5));
        _setSrgbColor(shader, 19, const Color(0xFFFFE7C2));
        break;

      case AppBackgroundThemeId.leafShade:
        final kx = (((seed * 0.618034) % 1.0) * 97.0).floorToDouble();
        final ky = (((seed * 0.754878) % 1.0) * 89.0).floorToDouble();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, kx);
        shader.setFloat(3, ky);
        shader.setFloat(4, phase);
        shader.setFloat(5, 0.6); // density
        shader.setFloat(6, 0.35); // blur
        shader.setFloat(7, 0.5); // wind
        shader.setFloat(8, 1.0); // scale
        _setSrgbColor(shader, 9, const Color(0xFFEFC66B));
        _setSrgbColor(shader, 12, const Color(0xFF8A6544));
        break;

      case AppBackgroundThemeId.none:
        return;
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _SenShaderPainter oldDelegate) {
    return oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.theme.id != theme.id ||
        oldDelegate.program != program;
  }
}

/// Global full-screen background wrapper placed behind the active app routes.
/// Renders nothing (just returns [child]) when Solid Color mode (`none`) is selected.
class GlobalAppBackgroundHost extends StatelessWidget {
  final Widget child;

  const GlobalAppBackgroundHost({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final activeSpec = AppBackgroundThemes.activeSpec;
    if (activeSpec == null) {
      return child;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: SenBackgroundLayer(
              key: ValueKey('global-bg-${activeSpec.storageKey}'),
              theme: activeSpec,
              isPreview: false,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

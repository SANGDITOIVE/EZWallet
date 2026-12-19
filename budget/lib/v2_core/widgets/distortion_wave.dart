import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Direction/shape of the DistortionWave transition.
enum DistortionWaveType {
  /// Opens upward from a button/edge at the bottom.
  vertical,

  /// Opens rightward from a source along the left side.
  horizontal,

  /// Opens as an expanding radial ring from an avatar, icon, or swatch.
  center,
}

/// Built-in color palettes for the refracting rim and particles.
enum DistortionWavePalette {
  colorful,
  green,
  ocean,
  sunset,
  mono,
}

/// Tunable wave physics and shader look parameters.
class DistortionWaveStyle {
  final Duration duration;
  final double amplitude;
  final double lensWidth;
  final double aberration;
  final double rimWidth;
  final int particleCount;

  const DistortionWaveStyle({
    this.duration = const Duration(milliseconds: 620),
    this.amplitude = 0.048,
    this.lensWidth = 0.24,
    this.aberration = 0.011,
    this.rimWidth = 0.046,
    this.particleCount = 18,
  });

  static const DistortionWaveStyle subtle = DistortionWaveStyle(
    duration: Duration(milliseconds: 500),
    amplitude: 0.032,
    lensWidth: 0.19,
    aberration: 0.007,
    rimWidth: 0.034,
    particleCount: 12,
  );

  static const DistortionWaveStyle vibrant = DistortionWaveStyle(
    duration: Duration(milliseconds: 680),
    amplitude: 0.056,
    lensWidth: 0.26,
    aberration: 0.013,
    rimWidth: 0.052,
    particleCount: 24,
  );
}

/// Resolved 3-stop palette colors for the shader & particles.
class _WaveColors {
  final Color a;
  final Color b;
  final Color c;
  const _WaveColors(this.a, this.b, this.c);

  static _WaveColors resolve({
    DistortionWavePalette palette = DistortionWavePalette.colorful,
    Color? customColor,
  }) {
    if (customColor != null) {
      final hsl = HSLColor.fromColor(customColor);
      final light = hsl
          .withLightness((hsl.lightness + 0.18).clamp(0.0, 0.92))
          .withSaturation((hsl.saturation + 0.08).clamp(0.0, 1.0))
          .toColor();
      final shift = hsl
          .withHue((hsl.hue + 38) % 360)
          .withLightness((hsl.lightness + 0.06).clamp(0.25, 0.85))
          .toColor();
      return _WaveColors(customColor, shift, light);
    }

    switch (palette) {
      case DistortionWavePalette.green:
        return const _WaveColors(
          Color(0xFF10B981),
          Color(0xFF34D399),
          Color(0xFF67E8F9),
        );
      case DistortionWavePalette.ocean:
        return const _WaveColors(
          Color(0xFF0284C7),
          Color(0xFF38BDF8),
          Color(0xFFA78BFA),
        );
      case DistortionWavePalette.sunset:
        return const _WaveColors(
          Color(0xFFF43F5E),
          Color(0xFFFB923C),
          Color(0xFFFACC15),
        );
      case DistortionWavePalette.mono:
        return const _WaveColors(
          Color(0xFF94A3B8),
          Color(0xFFE2E8F0),
          Color(0xFFFFFFFF),
        );
      case DistortionWavePalette.colorful:
        return const _WaveColors(
          Color(0xFF38BDF8),
          Color(0xFFA855F7),
          Color(0xFFF43F5E),
        );
    }
  }
}

/// Shared lazy loader for the compiled GLSL fragment program.
class _DistortionWaveShaderLoader {
  static ui.FragmentProgram? _program;
  static bool _failed = false;
  static Future<ui.FragmentProgram?>? _loading;

  static Future<ui.FragmentProgram?> load() async {
    if (_program != null) return _program;
    if (_failed) return null;
    if (_loading != null) return _loading;

    _loading = () async {
      try {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/distortion_wave.frag',
        );
        _program = program;
        return program;
      } catch (e) {
        _failed = true;
        if (kDebugMode) {
          debugPrint('[DistortionWave] Shader fallback active: $e');
        }
        return null;
      } finally {
        _loading = null;
      }
    }();
    return _loading;
  }

  static ui.FragmentProgram? get cached => _program;
}

/// Controller for imperatively triggering [DistortionWave].
class DistortionWaveController {
  _DistortionWaveState? _state;

  void _attach(_DistortionWaveState state) => _state = state;
  void _detach(_DistortionWaveState state) {
    if (_state == state) _state = null;
  }

  /// Plays the wave forward (from `child` into `revealedContent`, or across `child`).
  void play({Offset? originNormalized}) {
    _state?._startWave(forward: true, originOverride: originNormalized);
  }

  /// Collapses the wave backward into the source.
  void reverse({Offset? originNormalized}) {
    _state?._startWave(forward: false, originOverride: originNormalized);
  }

  /// Immediately resets to idle state without animation.
  void reset() {
    _state?._reset();
  }
}

/// Flutter equivalent of Libraries.dev `distortion-waves`:
/// opens a refracting colorful wave from the triggering source element and
/// carries one view (`child`) into another (`revealedContent`), bending both
/// captured snapshots via a GLSL fragment shader (with smooth ClipPath fallback).
///
/// Any widget placed in [overlay] stays live and unbent above the wave.
class DistortionWave extends StatefulWidget {
  final bool revealed;
  final Widget child;
  final Widget? revealedContent;
  final Widget? overlay;
  final GlobalKey? sourceKey;
  final Offset? sourceNormalized;
  final DistortionWaveType type;
  final DistortionWavePalette palette;
  final Color? customColor;
  final DistortionWaveStyle waveStyle;
  final double cornerRadius;
  final ValueChanged<bool>? onFinish;
  final DistortionWaveController? controller;
  final bool? reducedMotion;

  const DistortionWave({
    super.key,
    required this.child,
    this.revealed = false,
    this.revealedContent,
    this.overlay,
    this.sourceKey,
    this.sourceNormalized,
    this.type = DistortionWaveType.vertical,
    this.palette = DistortionWavePalette.colorful,
    this.customColor,
    this.waveStyle = const DistortionWaveStyle(),
    this.cornerRadius = 0,
    this.onFinish,
    this.controller,
    this.reducedMotion,
  });

  @override
  State<DistortionWave> createState() => _DistortionWaveState();
}

class _DistortionWaveState extends State<DistortionWave>
    with SingleTickerProviderStateMixin {
  final GlobalKey _rootKey = GlobalKey();
  final GlobalKey _fromKey = GlobalKey();
  final GlobalKey _toKey = GlobalKey();

  late final AnimationController _anim;
  ui.Image? _fromImage;
  ui.Image? _toImage;
  bool _animating = false;
  bool _targetRevealed = false;
  bool _visualRevealed = false;
  Offset _activeOrigin = const Offset(0.5, 0.92);

  @override
  void initState() {
    super.initState();
    _visualRevealed = widget.revealed;
    _targetRevealed = widget.revealed;
    _anim = AnimationController(
      vsync: this,
      duration: widget.waveStyle.duration,
      value: widget.revealed ? 1.0 : 0.0,
    );
    _anim.addListener(() {
      if (mounted && _animating) setState(() {});
    });
    _anim.addStatusListener(_handleStatus);
    widget.controller?._attach(this);
    // Warm up shader in the background (safe no-op if unavailable).
    unawaited(_DistortionWaveShaderLoader.load());
  }

  @override
  void didUpdateWidget(covariant DistortionWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.waveStyle.duration != widget.waveStyle.duration) {
      _anim.duration = widget.waveStyle.duration;
    }
    if (oldWidget.revealed != widget.revealed) {
      _startWave(forward: widget.revealed);
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      final finishedRevealed = widget.revealedContent == null
          ? false
          : (status == AnimationStatus.completed);
      _disposeSnapshots();
      if (mounted) {
        setState(() {
          _animating = false;
          _visualRevealed = finishedRevealed;
        });
      }
      widget.onFinish?.call(_targetRevealed);
    }
  }

  void _disposeSnapshots() {
    _fromImage?.dispose();
    _fromImage = null;
    _toImage?.dispose();
    _toImage = null;
  }

  bool get _shouldReduceMotion {
    if (widget.reducedMotion != null) return widget.reducedMotion!;
    final mq = MediaQuery.maybeOf(context);
    return mq?.disableAnimations ?? false;
  }

  Offset _resolveOrigin(Offset? override) {
    if (override != null) {
      return Offset(override.dx.clamp(0.0, 1.0), override.dy.clamp(0.0, 1.0));
    }
    if (widget.sourceNormalized != null) {
      return Offset(
        widget.sourceNormalized!.dx.clamp(0.0, 1.0),
        widget.sourceNormalized!.dy.clamp(0.0, 1.0),
      );
    }
    final rootCtx = _rootKey.currentContext;
    final srcCtx = widget.sourceKey?.currentContext;
    if (rootCtx != null && srcCtx != null) {
      final rootBox = rootCtx.findRenderObject() as RenderBox?;
      final srcBox = srcCtx.findRenderObject() as RenderBox?;
      if (rootBox != null &&
          srcBox != null &&
          rootBox.hasSize &&
          srcBox.hasSize &&
          rootBox.size.width > 0 &&
          rootBox.size.height > 0) {
        final centerGlobal =
            srcBox.localToGlobal(srcBox.size.center(Offset.zero));
        final local = rootBox.globalToLocal(centerGlobal);
        return Offset(
          (local.dx / rootBox.size.width).clamp(0.0, 1.0),
          (local.dy / rootBox.size.height).clamp(0.0, 1.0),
        );
      }
    }
    switch (widget.type) {
      case DistortionWaveType.vertical:
        return const Offset(0.5, 0.94);
      case DistortionWaveType.horizontal:
        return const Offset(0.06, 0.5);
      case DistortionWaveType.center:
        return const Offset(0.5, 0.5);
    }
  }

  Future<ui.Image?> _captureBoundary(GlobalKey key) async {
    try {
      final ctx = key.currentContext;
      if (ctx == null) return null;
      final ro = ctx.findRenderObject();
      if (ro is! RenderRepaintBoundary || !ro.hasSize) return null;
      if (ro.size.width < 2 || ro.size.height < 2) return null;
      final dpr = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0)
          .clamp(1.0, 2.0);
      return await ro.toImage(pixelRatio: dpr);
    } catch (_) {
      return null;
    }
  }

  Future<void> _startWave({
    required bool forward,
    Offset? originOverride,
  }) async {
    if (!mounted) return;
    _targetRevealed = forward;
    _activeOrigin = _resolveOrigin(originOverride);

    if (_shouldReduceMotion) {
      _disposeSnapshots();
      setState(() {
        _animating = false;
        _visualRevealed = widget.revealedContent == null ? false : forward;
        _anim.value = forward ? 1.0 : 0.0;
      });
      widget.onFinish?.call(forward);
      return;
    }

    // Load shader if available and capture both layers safely.
    await _DistortionWaveShaderLoader.load();
    if (!mounted) return;

    ui.Image? fromImg;
    ui.Image? toImg;
    if (_DistortionWaveShaderLoader.cached != null) {
      fromImg = await _captureBoundary(_fromKey);
      if (widget.revealedContent != null) {
        toImg = await _captureBoundary(_toKey);
      } else {
        toImg = fromImg?.clone();
      }
    }

    if (!mounted) {
      fromImg?.dispose();
      toImg?.dispose();
      return;
    }

    _disposeSnapshots();
    _fromImage = fromImg;
    _toImage = toImg;

    setState(() {
      _animating = true;
    });

    if (forward) {
      if (_anim.value >= 1.0) _anim.value = 0.0;
      unawaited(_anim.forward(from: widget.revealedContent == null ? 0.0 : _anim.value));
    } else {
      if (_anim.value <= 0.0) _anim.value = 1.0;
      unawaited(_anim.reverse(from: _anim.value));
    }
  }

  void _reset() {
    _anim.stop();
    _disposeSnapshots();
    if (mounted) {
      setState(() {
        _animating = false;
        _anim.value = 0.0;
        _visualRevealed = false;
        _targetRevealed = false;
      });
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _anim.removeStatusListener(_handleStatus);
    _anim.dispose();
    _disposeSnapshots();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.cornerRadius);
    final colors = _WaveColors.resolve(
      palette: widget.palette,
      customColor: widget.customColor,
    );
    final hasRevealed = widget.revealedContent != null;
    final showRevealedAtRest = hasRevealed && _visualRevealed && !_animating;

    final shaderProgram = _DistortionWaveShaderLoader.cached;
    final canUseShader =
        _animating && shaderProgram != null && _fromImage != null && _toImage != null;

    Widget content = Stack(
      key: _rootKey,
      fit: StackFit.passthrough,
      children: [
        // Base view (kept painted for snapshot capture while animating)
        RepaintBoundary(
          key: _fromKey,
          child: Opacity(
            opacity: (!showRevealedAtRest && !canUseShader) ? 1.0 : 0.001,
            child: IgnorePointer(
              ignoring: showRevealedAtRest || _animating,
              child: widget.child,
            ),
          ),
        ),
        // Revealed view (stacked on top when provided)
        if (hasRevealed)
          Positioned.fill(
            child: RepaintBoundary(
              key: _toKey,
              child: Opacity(
                opacity: showRevealedAtRest ? 1.0 : 0.001,
                child: IgnorePointer(
                  ignoring: !showRevealedAtRest || _animating,
                  child: widget.revealedContent!,
                ),
              ),
            ),
          ),
        // Active GLSL shader wave OR smooth ClipPath fallback
        if (_animating)
          Positioned.fill(
            child: IgnorePointer(
              child: canUseShader
                  ? CustomPaint(
                      painter: _DistortionWaveShaderPainter(
                        program: shaderProgram,
                        fromImage: _fromImage!,
                        toImage: _toImage!,
                        progress: _anim.value,
                        origin: _activeOrigin,
                        type: widget.type,
                        style: widget.waveStyle,
                        colors: colors,
                      ),
                    )
                  : CustomPaint(
                      painter: _FallbackWaveRimPainter(
                        progress: _anim.value,
                        origin: _activeOrigin,
                        type: widget.type,
                        style: widget.waveStyle,
                        colors: colors,
                      ),
                    ),
            ),
          ),
        // Particle shimmer sparkles riding the wavefront
        if (_animating && widget.waveStyle.particleCount > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _WaveParticlesPainter(
                  progress: _anim.value,
                  origin: _activeOrigin,
                  type: widget.type,
                  count: widget.waveStyle.particleCount,
                  colors: colors,
                ),
              ),
            ),
          ),
        // Live unbent overlay (buttons, spinners, icons)
        if (widget.overlay != null) widget.overlay!,
      ],
    );

    if (widget.cornerRadius > 0) {
      content = ClipRRect(borderRadius: radius, child: content);
    }

    return content;
  }
}

class _DistortionWaveShaderPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final ui.Image fromImage;
  final ui.Image toImage;
  final double progress;
  final Offset origin;
  final DistortionWaveType type;
  final DistortionWaveStyle style;
  final _WaveColors colors;

  const _DistortionWaveShaderPainter({
    required this.program,
    required this.fromImage,
    required this.toImage,
    required this.progress,
    required this.origin,
    required this.type,
    required this.style,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shader = program.fragmentShader();
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, progress.clamp(0.0, 1.0));
    shader.setFloat(3, origin.dx.clamp(0.0, 1.0));
    shader.setFloat(4, origin.dy.clamp(0.0, 1.0));
    shader.setFloat(
      5,
      type == DistortionWaveType.vertical
          ? 0.0
          : (type == DistortionWaveType.horizontal ? 1.0 : 2.0),
    );
    shader.setFloat(6, style.amplitude);
    shader.setFloat(7, style.lensWidth);
    shader.setFloat(8, style.aberration);
    shader.setFloat(9, style.rimWidth);
    shader.setFloat(10, colors.a.red / 255.0);
    shader.setFloat(11, colors.a.green / 255.0);
    shader.setFloat(12, colors.a.blue / 255.0);
    shader.setFloat(13, colors.b.red / 255.0);
    shader.setFloat(14, colors.b.green / 255.0);
    shader.setFloat(15, colors.b.blue / 255.0);
    shader.setFloat(16, colors.c.red / 255.0);
    shader.setFloat(17, colors.c.green / 255.0);
    shader.setFloat(18, colors.c.blue / 255.0);
    shader.setImageSampler(0, fromImage);
    shader.setImageSampler(1, toImage);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _DistortionWaveShaderPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.origin != origin ||
        oldDelegate.fromImage != fromImage ||
        oldDelegate.toImage != toImage;
  }
}

class _FallbackWaveRimPainter extends CustomPainter {
  final double progress;
  final Offset origin;
  final DistortionWaveType type;
  final DistortionWaveStyle style;
  final _WaveColors colors;

  const _FallbackWaveRimPainter({
    required this.progress,
    required this.origin,
    required this.type,
    required this.style,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final energy = math.sin(p * math.pi);
    if (energy <= 0.01) return;

    final shader = LinearGradient(
      colors: [
        colors.a.withOpacity(0.58 * energy),
        colors.b.withOpacity(0.72 * energy),
        colors.c.withOpacity(0.52 * energy),
      ],
    ).createShader(Offset.zero & size);

    final stroke = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = (style.rimWidth * math.min(size.width, size.height) * 2.2)
          .clamp(8.0, 44.0)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

    if (type == DistortionWaveType.center) {
      final center = Offset(origin.dx * size.width, origin.dy * size.height);
      final maxR = math.sqrt(
            math.pow(math.max(center.dx, size.width - center.dx), 2) +
                math.pow(math.max(center.dy, size.height - center.dy), 2),
          ) +
          24;
      canvas.drawCircle(center, maxR * p, stroke);
    } else if (type == DistortionWaveType.horizontal) {
      final x = size.width * p;
      final path = Path()
        ..moveTo(x, -20)
        ..quadraticBezierTo(
          x + 28 * energy,
          origin.dy * size.height,
          x,
          size.height + 20,
        );
      canvas.drawPath(path, stroke);
    } else {
      final y = size.height * (1.0 - p);
      final path = Path()
        ..moveTo(-20, y)
        ..quadraticBezierTo(
          origin.dx * size.width,
          y - 28 * energy,
          size.width + 20,
          y,
        );
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _FallbackWaveRimPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.origin != origin;
  }
}

class _WaveParticlesPainter extends CustomPainter {
  final double progress;
  final Offset origin;
  final DistortionWaveType type;
  final int count;
  final _WaveColors colors;

  const _WaveParticlesPainter({
    required this.progress,
    required this.origin,
    required this.type,
    required this.count,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final energy = math.sin(p * math.pi);
    if (energy <= 0.04) return;

    final palette = [colors.a, colors.b, colors.c];
    for (int i = 0; i < count; i++) {
      final seed = (i + 1) * 1.6180339;
      final frac = (seed * 7.31) % 1.0;
      final jitter = math.sin(p * math.pi * 2.0 + seed * 4.0) * 10.0;
      final radius = (1.8 + (i % 3) * 1.1) * (0.55 + 0.45 * energy);

      Offset pos;
      if (type == DistortionWaveType.center) {
        final center = Offset(origin.dx * size.width, origin.dy * size.height);
        final maxR = math.sqrt(
              math.pow(math.max(center.dx, size.width - center.dx), 2) +
                  math.pow(math.max(center.dy, size.height - center.dy), 2),
            ) +
            16;
        final angle = frac * math.pi * 2.0 + p * 0.4;
        final r = maxR * p + jitter;
        pos = Offset(
          center.dx + math.cos(angle) * r,
          center.dy + math.sin(angle) * r,
        );
      } else if (type == DistortionWaveType.horizontal) {
        pos = Offset(size.width * p + jitter, frac * size.height);
      } else {
        pos = Offset(frac * size.width, size.height * (1.0 - p) + jitter);
      }

      final paint = Paint()
        ..color = palette[i % palette.length].withOpacity(0.75 * energy)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
      canvas.drawCircle(pos, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveParticlesPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.origin != origin;
  }
}

/// Fires a non-blocking, full-screen (or overlay-scoped) DistortionWave ripple
/// from a trigger button/swatch/icon without replacing the page layout.
///
/// Ideal for celebration/confirmation moments: saving a transaction,
/// completing OCR scan, finishing an inbox batch, reaching a savings goal,
/// confirming bill split, etc.
void showDistortionWaveOverlay(
  BuildContext context, {
  DistortionWaveType type = DistortionWaveType.vertical,
  DistortionWavePalette palette = DistortionWavePalette.colorful,
  Color? customColor,
  GlobalKey? sourceKey,
  Offset? sourceNormalized,
  DistortionWaveStyle waveStyle = DistortionWaveStyle.subtle,
}) {
  final mq = MediaQuery.maybeOf(context);
  if (mq?.disableAnimations ?? false) return;

  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  Offset origin = sourceNormalized ??
      (type == DistortionWaveType.vertical
          ? const Offset(0.5, 0.94)
          : (type == DistortionWaveType.horizontal
              ? const Offset(0.06, 0.5)
              : const Offset(0.5, 0.5)));

  if (sourceKey?.currentContext != null) {
    final box = sourceKey!.currentContext!.findRenderObject() as RenderBox?;
    final size = mq?.size ?? Size.zero;
    if (box != null && box.hasSize && size.width > 0 && size.height > 0) {
      final center = box.localToGlobal(box.size.center(Offset.zero));
      origin = Offset(
        (center.dx / size.width).clamp(0.0, 1.0),
        (center.dy / size.height).clamp(0.0, 1.0),
      );
    }
  }

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TransientDistortionWaveOverlay(
      type: type,
      palette: palette,
      customColor: customColor,
      origin: origin,
      style: waveStyle,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _TransientDistortionWaveOverlay extends StatefulWidget {
  final DistortionWaveType type;
  final DistortionWavePalette palette;
  final Color? customColor;
  final Offset origin;
  final DistortionWaveStyle style;
  final VoidCallback onDone;

  const _TransientDistortionWaveOverlay({
    required this.type,
    required this.palette,
    this.customColor,
    required this.origin,
    required this.style,
    required this.onDone,
  });

  @override
  State<_TransientDistortionWaveOverlay> createState() =>
      _TransientDistortionWaveOverlayState();
}

class _TransientDistortionWaveOverlayState
    extends State<_TransientDistortionWaveOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: widget.style.duration)
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onDone();
        }
      });
    unawaited(_anim.forward());
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = _WaveColors.resolve(
      palette: widget.palette,
      customColor: widget.customColor,
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _FallbackWaveRimPainter(
                progress: _anim.value,
                origin: widget.origin,
                type: widget.type,
                style: widget.style,
                colors: colors,
              ),
            ),
            if (widget.style.particleCount > 0)
              CustomPaint(
                painter: _WaveParticlesPainter(
                  progress: _anim.value,
                  origin: widget.origin,
                  type: widget.type,
                  count: widget.style.particleCount,
                  colors: colors,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// PageRoute that reveals the destination page with a DistortionWave rim & clip.
class DistortionWavePageRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;
  final DistortionWaveType type;
  final DistortionWavePalette palette;
  final Color? customColor;
  final Offset origin;

  DistortionWavePageRoute({
    required this.builder,
    this.type = DistortionWaveType.vertical,
    this.palette = DistortionWavePalette.colorful,
    this.customColor,
    this.origin = const Offset(0.5, 0.92),
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 520),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final mq = MediaQuery.maybeOf(context);
            if (mq?.disableAnimations ?? false) {
              return child;
            }
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            final colors = _WaveColors.resolve(
              palette: palette,
              customColor: customColor,
            );

            return AnimatedBuilder(
              animation: curved,
              builder: (context, _) {
                final t = curved.value;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipPath(
                      clipper: _WaveRevealClipper(
                        progress: t,
                        origin: origin,
                        type: type,
                      ),
                      child: child,
                    ),
                    if (t > 0.01 && t < 0.99)
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _FallbackWaveRimPainter(
                            progress: t,
                            origin: origin,
                            type: type,
                            style: DistortionWaveStyle.subtle,
                            colors: colors,
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        );
}

class _WaveRevealClipper extends CustomClipper<Path> {
  final double progress;
  final Offset origin;
  final DistortionWaveType type;

  const _WaveRevealClipper({
    required this.progress,
    required this.origin,
    required this.type,
  });

  @override
  Path getClip(Size size) {
    final p = progress.clamp(0.0, 1.0);
    final path = Path();
    if (p >= 0.999) {
      path.addRect(Offset.zero & size);
      return path;
    }
    if (p <= 0.001) return path;

    final energy = math.sin(p * math.pi);
    if (type == DistortionWaveType.center) {
      final center = Offset(origin.dx * size.width, origin.dy * size.height);
      final maxR = math.sqrt(
            math.pow(math.max(center.dx, size.width - center.dx), 2) +
                math.pow(math.max(center.dy, size.height - center.dy), 2),
          ) +
          24;
      path.addOval(Rect.fromCircle(center: center, radius: maxR * p));
    } else if (type == DistortionWaveType.horizontal) {
      final x = size.width * p;
      path
        ..moveTo(0, 0)
        ..lineTo(x, 0)
        ..quadraticBezierTo(
          x + 28 * energy,
          origin.dy * size.height,
          x,
          size.height,
        )
        ..lineTo(0, size.height)
        ..close();
    } else {
      final y = size.height * (1.0 - p);
      path
        ..moveTo(0, size.height)
        ..lineTo(0, y)
        ..quadraticBezierTo(
          origin.dx * size.width,
          y - 28 * energy,
          size.width,
          y,
        )
        ..lineTo(size.width, size.height)
        ..close();
    }
    return path;
  }

  @override
  bool shouldReclip(covariant _WaveRevealClipper oldClipper) {
    return oldClipper.progress != progress || oldClipper.origin != origin;
  }
}

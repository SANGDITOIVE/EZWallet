import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class _PocketGlassShaderLoader {
  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram?>? _loading;
  static bool _failed = false;

  static Future<ui.FragmentProgram?> load() async {
    if (_program != null) return _program;
    if (_failed) return null;
    if (_loading != null) return _loading;

    _loading = () async {
      try {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/pocket_glass_shader.frag',
        );
        _program = program;
        return program;
      } catch (e) {
        _failed = true;
        if (kDebugMode) {
          debugPrint('[PocketGlassShaderBackground] Shader fallback active: $e');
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

/// Full-bleed WebGL/GLSL-faithful port of `@designali-in`'s `ShaderAnimation`
/// used exclusively for `ProStyle.pocketGlass` during Voice and OCR processing.
///
/// Renders pure black `#000000` with concentric RGB interference rings and no
/// center text. In dark mode, overall brightness is dimmed to `0.68`.
class PocketGlassShaderBackground extends StatefulWidget {
  final bool isDark;
  final double elapsedSeconds;
  final bool reducedMotion;

  const PocketGlassShaderBackground({
    super.key,
    required this.isDark,
    required this.elapsedSeconds,
    this.reducedMotion = false,
  });

  /// Exact brightness multiplier for light vs dark mode.
  static double brightnessFor({required bool isDark}) => isDark ? 0.68 : 1.0;

  @override
  State<PocketGlassShaderBackground> createState() =>
      _PocketGlassShaderBackgroundState();
}

class _PocketGlassShaderBackgroundState
    extends State<PocketGlassShaderBackground> {
  ui.FragmentProgram? _program;

  @override
  void initState() {
    super.initState();
    _program = _PocketGlassShaderLoader.cached;
    if (_program == null) {
      unawaited(_PocketGlassShaderLoader.load().then((p) {
        if (mounted && p != null && _program == null) {
          setState(() => _program = p);
        }
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    final double brightness =
        PocketGlassShaderBackground.brightnessFor(isDark: widget.isDark);
    final double uTime = widget.reducedMotion
        ? 1.0
        : 1.0 + widget.elapsedSeconds * 3.0; // Matches += 0.05 at 60fps

    return ColoredBox(
      color: Colors.black,
      child: SizedBox.expand(
        child: _program != null
            ? CustomPaint(
                painter: _PocketGlassShaderPainter(
                  program: _program!,
                  uTime: uTime,
                  brightness: brightness,
                ),
              )
            : CustomPaint(
                painter: _PocketGlassFallbackPainter(
                  uTime: uTime,
                  brightness: brightness,
                ),
              ),
      ),
    );
  }
}

class _PocketGlassShaderPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final double uTime;
  final double brightness;

  _PocketGlassShaderPainter({
    required this.program,
    required this.uTime,
    required this.brightness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = program.fragmentShader();
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, uTime);
    shader.setFloat(3, brightness);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _PocketGlassShaderPainter oldDelegate) {
    return oldDelegate.uTime != uTime ||
        oldDelegate.brightness != brightness ||
        oldDelegate.program != program;
  }
}

/// Clean Canvas fallback used when `FragmentProgram` cannot load (e.g., tests).
class _PocketGlassFallbackPainter extends CustomPainter {
  final double uTime;
  final double brightness;

  _PocketGlassFallbackPainter({
    required this.uTime,
    required this.brightness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);

    final center = Offset(size.width * 0.5, size.height * 0.5);
    final minDim = math.min(size.width, size.height);
    final t = uTime * 0.05;

    final channels = [
      const Color(0xFFFF0000),
      const Color(0xFF00FF00),
      const Color(0xFF0000FF),
    ];

    for (int j = 0; j < 3; j++) {
      for (int i = 1; i < 5; i++) {
        double phase = (t - 0.01 * j + i * 0.01) % 1.0;
        if (phase < 0) phase += 1.0;
        final radius = phase * minDim * 0.85;
        if (radius <= 0.5) continue;

        final alpha = (0.14 * (i / 4.0) * brightness).clamp(0.0, 1.0);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = channels[j].withOpacity(alpha)
          ..blendMode = BlendMode.plus;
        canvas.drawCircle(center, radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PocketGlassFallbackPainter oldDelegate) {
    return oldDelegate.uTime != uTime || oldDelegate.brightness != brightness;
  }
}

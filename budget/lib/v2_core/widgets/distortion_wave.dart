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

/// Built-in 7-color OKLab palettes matching Libraries.dev `distortion-waves`.
enum DistortionWavePalette {
  colorful,
  green,
  ocean,
  sunset,
  mono,
}

/// Optional host key you can place on a root [RepaintBoundary] around
/// `MaterialApp` so `showDistortionWaveOverlay` always captures the full screen.
class DistortionWaveHost extends StatelessWidget {
  static final GlobalKey rootKey = GlobalKey();
  final Widget child;

  const DistortionWaveHost({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(key: rootKey, child: child);
  }
}

/// Tunable wave physics and shader look parameters matching Libraries.dev.
class DistortionWaveStyle {
  final Duration duration;
  final double anticipation;
  final double travel;
  final double launchGap;
  final double linger;
  final double rimFade;
  final double returnSpeed;
  final double pull;
  final double inhale;
  final double gatherGlow;
  final double gatherDots;
  final double amplitude;
  final double lensWidth;
  final double aberration;
  final double swell;
  final double blur;
  final double blurAhead;
  final double blurBehind;
  final double lead;
  final double tail;
  final double strength;
  final double rimWidth;
  final double rimUnevenness;
  final double rimStrength;
  final double rimSoftness;
  final double cornerRadius;
  final double rimPulse;
  final double hairlineWidth;
  final double hairlineOpacity;
  final double hairlineWhite;
  final double hairlineLinger;
  final double hairlineFade;
  final double orientation;
  final int particleCount;
  final double particleSize;
  final double particleReach;
  final double particleFlight;
  final double particleGap;
  final double particleLife;
  final double particleSpread;

  const DistortionWaveStyle({
    this.duration = const Duration(milliseconds: 2200),
    this.anticipation = 0.5,
    this.travel = 2.28,
    this.launchGap = 0,
    this.linger = -0.35,
    this.rimFade = 3.03,
    this.returnSpeed = 1.45,
    this.pull = 24,
    this.inhale = 56,
    this.gatherGlow = 0.33,
    this.gatherDots = 1,
    this.amplitude = 34,
    this.lensWidth = 150,
    this.aberration = 0.78,
    this.swell = 22,
    this.blur = 18,
    this.blurAhead = 90,
    this.blurBehind = 240,
    this.lead = 130,
    this.tail = 300,
    this.strength = 0.92,
    this.rimWidth = 14,
    this.rimUnevenness = 1,
    this.rimStrength = 0.82,
    this.rimSoftness = 343,
    this.cornerRadius = 48,
    this.rimPulse = 0.6,
    this.hairlineWidth = 1.5,
    this.hairlineOpacity = 0.9,
    this.hairlineWhite = 0.95,
    this.hairlineLinger = 0.47,
    this.hairlineFade = 3,
    this.orientation = 0.5,
    this.particleCount = 64,
    this.particleSize = 1.8,
    this.particleReach = 150,
    this.particleFlight = 30,
    this.particleGap = 24,
    this.particleLife = 2.19,
    this.particleSpread = 1,
  });

  /// Snappier preset with full authentic Libraries.dev lens/blur/OKLab look.
  static const DistortionWaveStyle subtle = DistortionWaveStyle(
    duration: Duration(milliseconds: 1650),
    anticipation: 0.28,
    travel: 1.95,
    rimFade: 2.35,
    hairlineLinger: 0.32,
    hairlineFade: 2.1,
    particleLife: 1.85,
    particleCount: 56,
    strength: 0.84,
    rimStrength: 0.78,
    amplitude: 30,
    aberration: 0.75,
  );

  /// Full dramatic Libraries.dev preset for celebrations, onboarding & themes.
  static const DistortionWaveStyle vibrant = DistortionWaveStyle(
    duration: Duration(milliseconds: 2400),
    anticipation: 0.45,
    travel: 2.28,
    rimFade: 2.9,
    hairlineLinger: 0.47,
    hairlineFade: 2.8,
    particleLife: 2.2,
    particleCount: 72,
    strength: 0.95,
    rimStrength: 0.88,
    amplitude: 36,
    aberration: 0.85,
  );

  /// Center-ring preset matching `Ct("center")` from Libraries.dev.
  static const DistortionWaveStyle centerRing = DistortionWaveStyle(
    duration: Duration(milliseconds: 2200),
    anticipation: 0.25,
    travel: 3.43,
    rimFade: 2.51,
    hairlineLinger: 0.96,
    hairlineFade: 3.0,
    strength: 0.6,
    rimStrength: 0.6,
    aberration: 0.0,
    gatherGlow: 0.0,
    gatherDots: 0.0,
    particleCount: 89,
    particleLife: 3.93,
    particleSpread: 0.64,
    cornerRadius: 48,
    pull: 14.4,
    inhale: 33.6,
    amplitude: 20.4,
    lensWidth: 90,
    swell: 13.2,
    blur: 10.8,
    blurAhead: 54,
    blurBehind: 144,
    lead: 78,
    tail: 180,
    rimSoftness: 205.8,
    particleReach: 90,
    particleFlight: 18,
    particleGap: 11,
  );

  double get totalLogicalTime {
    final a = math.max(travel * 0.6, linger + rimFade);
    final b = math.max(a, linger + hairlineLinger + hairlineFade);
    return anticipation + math.max(b, particleLife);
  }

  DistortionWaveStyle resolveForType(DistortionWaveType type) {
    if (type == DistortionWaveType.center && this == const DistortionWaveStyle()) {
      return centerRing;
    }
    return this;
  }
}

/// 3-float OKLab vector for shader uniforms.
class _OkLab {
  final double l;
  final double a;
  final double b;
  const _OkLab(this.l, this.a, this.b);

  static _OkLab fromRgb(int r, int g, int b) {
    double toLin(int c) {
      final v = c / 255.0;
      return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    final lr = toLin(r);
    final lg = toLin(g);
    final lb = toLin(b);

    final l_ = math.pow(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb, 1 / 3).toDouble();
    final m_ = math.pow(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb, 1 / 3).toDouble();
    final s_ = math.pow(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb, 1 / 3).toDouble();

    return _OkLab(
      0.2104542553 * l_ + 0.793617785 * m_ - 0.0040720468 * s_,
      1.9779984951 * l_ - 2.428592205 * m_ + 0.4505937099 * s_,
      0.0259040371 * l_ + 0.7827717662 * m_ - 0.808675766 * s_,
    );
  }
}

/// Exact 7-stop OKLab palettes from Libraries.dev `distortion-waves`.
class _WavePaletteData {
  final List<_OkLab> colors; // always length 7
  final _OkLab ahead;
  final _OkLab behind;
  final Color fallbackA;
  final Color fallbackB;
  final Color fallbackC;

  const _WavePaletteData({
    required this.colors,
    required this.ahead,
    required this.behind,
    required this.fallbackA,
    required this.fallbackB,
    required this.fallbackC,
  });

  static List<int> _mix(List<int> a, List<int> b, double t) => [
        (a[0] + (b[0] - a[0]) * t).round(),
        (a[1] + (b[1] - a[1]) * t).round(),
        (a[2] + (b[2] - a[2]) * t).round(),
      ];

  static _WavePaletteData resolve({
    DistortionWavePalette palette = DistortionWavePalette.colorful,
    Color? customColor,
  }) {
    if (customColor != null) {
      final s = [customColor.red, customColor.green, customColor.blue];
      final l1 = _mix(s, [255, 255, 255], 0.25);
      final d1 = _mix(s, [0, 0, 0], 0.15);
      final l2 = _mix(s, [255, 255, 255], 0.40);
      final ahead = _mix(s, [255, 255, 255], 0.45);
      final behind = _mix(s, [0, 0, 0], 0.30);
      final raw = [s, l1, s, d1, l2, s, d1];
      return _WavePaletteData(
        colors: raw.map((c) => _OkLab.fromRgb(c[0], c[1], c[2])).toList(),
        ahead: _OkLab.fromRgb(ahead[0], ahead[1], ahead[2]),
        behind: _OkLab.fromRgb(behind[0], behind[1], behind[2]),
        fallbackA: Color.fromARGB(255, s[0], s[1], s[2]),
        fallbackB: Color.fromARGB(255, l1[0], l1[1], l1[2]),
        fallbackC: Color.fromARGB(255, ahead[0], ahead[1], ahead[2]),
      );
    }

    switch (palette) {
      case DistortionWavePalette.green:
        const raw = [
          [53, 186, 0],
          [140, 235, 90],
          [0, 196, 110],
          [190, 250, 130],
          [40, 160, 60],
          [110, 225, 160],
          [90, 210, 40],
        ];
        return _WavePaletteData(
          colors: raw.map((c) => _OkLab.fromRgb(c[0], c[1], c[2])).toList(),
          ahead: _OkLab.fromRgb(196, 255, 120),
          behind: _OkLab.fromRgb(0, 150, 70),
          fallbackA: const Color(0xFF35BA00),
          fallbackB: const Color(0xFF8CEB5A),
          fallbackC: const Color(0xFF00C46E),
        );
      case DistortionWavePalette.ocean:
        const raw = [
          [40, 120, 255],
          [90, 200, 255],
          [20, 80, 200],
          [120, 230, 240],
          [60, 150, 255],
          [150, 180, 255],
          [0, 180, 220],
        ];
        return _WavePaletteData(
          colors: raw.map((c) => _OkLab.fromRgb(c[0], c[1], c[2])).toList(),
          ahead: _OkLab.fromRgb(150, 230, 255),
          behind: _OkLab.fromRgb(30, 70, 220),
          fallbackA: const Color(0xFF2878FF),
          fallbackB: const Color(0xFF5AC8FF),
          fallbackC: const Color(0xFF78E6F0),
        );
      case DistortionWavePalette.sunset:
        const raw = [
          [255, 140, 60],
          [255, 90, 120],
          [255, 200, 80],
          [240, 70, 90],
          [255, 170, 120],
          [220, 90, 200],
          [255, 120, 80],
        ];
        return _WavePaletteData(
          colors: raw.map((c) => _OkLab.fromRgb(c[0], c[1], c[2])).toList(),
          ahead: _OkLab.fromRgb(255, 220, 120),
          behind: _OkLab.fromRgb(200, 60, 160),
          fallbackA: const Color(0xFFFF8C3C),
          fallbackB: const Color(0xFFFF5A78),
          fallbackC: const Color(0xFFFFC850),
        );
      case DistortionWavePalette.mono:
        const raw = [
          [240, 240, 245],
          [200, 205, 215],
          [255, 255, 255],
          [170, 175, 190],
          [225, 228, 235],
          [190, 195, 205],
          [245, 245, 250],
        ];
        return _WavePaletteData(
          colors: raw.map((c) => _OkLab.fromRgb(c[0], c[1], c[2])).toList(),
          ahead: _OkLab.fromRgb(255, 255, 255),
          behind: _OkLab.fromRgb(160, 165, 180),
          fallbackA: const Color(0xFFF0F0F5),
          fallbackB: const Color(0xFFFFFFFF),
          fallbackC: const Color(0xFFC8CDD7),
        );
      case DistortionWavePalette.colorful:
        const raw = [
          [255, 201, 21],
          [126, 196, 255],
          [180, 40, 230],
          [235, 100, 160],
          [255, 176, 122],
          [154, 160, 255],
          [127, 217, 238],
        ];
        return _WavePaletteData(
          colors: raw.map((c) => _OkLab.fromRgb(c[0], c[1], c[2])).toList(),
          ahead: _OkLab.fromRgb(255, 122, 182),
          behind: _OkLab.fromRgb(90, 190, 255),
          fallbackA: const Color(0xFFFFC915),
          fallbackB: const Color(0xFF7EC4FF),
          fallbackC: const Color(0xFFB428E6),
        );
    }
  }
}

/// Exact easing & smoothstep helpers from Libraries.dev.
double _smoothstep(double edge0, double edge1, double x) {
  if (edge1 == edge0) return x >= edge1 ? 1.0 : 0.0;
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

double _cubicBezierEval(double t, double a, double b) {
  final r = 1.0 - t;
  return 3 * r * r * t * a + 3 * r * t * t * b + t * t * t;
}

double _cubicBezier(double x, double x1, double y1, double x2, double y2) {
  if (x <= 0) return 0;
  if (x >= 1) return 1;
  double lo = 0, hi = 1;
  for (int i = 0; i < 20; i++) {
    final mid = (lo + hi) * 0.5;
    if (_cubicBezierEval(mid, x1, x2) < x) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return _cubicBezierEval((lo + hi) * 0.5, y1, y2);
}

double _easeWaveOut(double t) => _cubicBezier(t, 0.22, 1.0, 0.36, 1.0);
double _easeInOut(double t) => _cubicBezier(t, 0.42, 0.0, 0.58, 1.0);

/// Exact per-frame physical state matching Libraries.dev `dt()`.
class _WaveFrame {
  final double ox;
  final double oy;
  final double spine;
  final double radius;
  final double squash;
  final double time;
  final double energy;
  final double swell;
  final double gravity;
  final double glow;
  final double clearRadius;
  final double hairClearRadius;
  final double rim;
  final double tilt;
  final bool ring;
  final bool sideways;
  final double hold;
  final bool launched;
  final bool hasCleared;
  final double sparkle;
  final double flying;
  final double moved;

  const _WaveFrame({
    required this.ox,
    required this.oy,
    required this.spine,
    required this.radius,
    required this.squash,
    required this.time,
    required this.energy,
    required this.swell,
    required this.gravity,
    required this.glow,
    required this.clearRadius,
    required this.hairClearRadius,
    required this.rim,
    required this.tilt,
    required this.ring,
    required this.sideways,
    required this.hold,
    required this.launched,
    required this.hasCleared,
    required this.sparkle,
    required this.flying,
    required this.moved,
  });

  static _WaveFrame compute({
    required double progress,
    required Rect sourceRect,
    required Size area,
    required DistortionWaveType type,
    required DistortionWaveStyle style,
    Offset? pointer,
  }) {
    final total = style.totalLogicalTime;
    final r = progress.clamp(0.0, 1.0) * total;
    final c = r - style.anticipation;
    final u = _smoothstep(0.0, math.max(style.anticipation, 0.001), r);
    final h = (c / math.max(style.travel, 0.01)).clamp(0.0, 1.0);
    final f = _easeWaveOut(h);

    final ring = type == DistortionWaveType.center;
    final sideways = type == DistortionWaveType.horizontal;
    final dSquash = ring ? 1.0 : 1.4;

    final v = sourceRect.center.dx;
    final g = sourceRect.center.dy;
    final aRad = math.min(sourceRect.width, sourceRect.height) * 0.5;
    final bLen = sideways ? sourceRect.height : sourceRect.width;
    final mSpine = ring ? 0.0 : math.max(0.0, bLen * 0.5 - aRad);
    final yAngle = sideways ? math.pi * 0.5 : 0.0;
    final cosY = math.cos(yAngle);
    final sinY = math.sin(yAngle);

    double leanF = 0.0;
    if (!ring && pointer != null) {
      final q = sideways ? pointer.dy - g : pointer.dx - v;
      leanF = (q / math.max(bLen * 0.5, 1.0)).clamp(-1.0, 1.0);
    }

    final k = leanF * bLen * 0.5 * style.orientation;
    final tiltLean = leanF * style.orientation * 0.45;
    final zAngle = yAngle + tiltLean;
    final bigB = _smoothstep(0.0, 0.45, f);
    final cosZ = math.cos(zAngle);
    final sinZ = math.sin(zAngle);

    double maxCorner = 0.0;
    for (int i = 0; i < 4; i++) {
      final qx = ((i & 1) != 0 ? area.width : 0.0) - v - k * cosY;
      final qy = ((i & 2) != 0 ? area.height : 0.0) - g - k * sinY;
      final rx = (cosZ * qx + sinZ * qy) * dSquash;
      final ry = -sinZ * qx + cosZ * qy;
      maxCorner = math.max(maxCorner, math.sqrt(rx * rx + ry * ry));
    }

    final nClear = maxCorner + (style.swell + 60.0) * dSquash;
    final pFade = 1.0 - _smoothstep(0.22, 0.55, h);
    final rStart = aRad + math.max(style.launchGap, 0.0);
    final radius = c < 0
        ? rStart + style.inhale * (1.0 - u)
        : rStart + (nClear + 100.0 - rStart) * f;

    final gatherPeak = math.min(0.5 * math.max(style.gatherGlow, 0.0), 1.0);
    final pRimStart = aRad - style.rimSoftness;
    final dRimEnd = maxCorner + (style.rimSoftness + style.swell) * dSquash;
    final jLean = _smoothstep(0.0, 0.1, f);

    return _WaveFrame(
      ox: v + k * jLean * cosY,
      oy: g + k * jLean * sinY,
      tilt: yAngle + tiltLean * jLean,
      spine: mSpine * (1.0 - bigB),
      radius: radius,
      moved: f,
      squash: 1.0 + (dSquash - 1.0) * _smoothstep(0.0, 0.5, f),
      time: r,
      energy: _smoothstep(0.0, 0.05, h) * pFade,
      swell: style.swell * _smoothstep(0.0, 0.3, f),
      gravity: style.pull * u * (1.0 - _smoothstep(0.0, 0.22, c)),
      glow: c < 0
          ? gatherPeak * u
          : (gatherPeak + (1.0 - gatherPeak) * _smoothstep(0.0, 0.07, h)) * pFade,
      clearRadius: pRimStart +
          (dRimEnd - pRimStart) *
              _easeInOut(((c - style.linger) / math.max(style.rimFade, 0.01)).clamp(0.0, 1.0)),
      hairClearRadius: pRimStart +
          (dRimEnd - pRimStart) *
              _easeInOut(((c - style.linger - style.hairlineLinger) /
                      math.max(style.hairlineFade, 0.01))
                  .clamp(0.0, 1.0)),
      rim: style.rimStrength *
          _smoothstep(0.0, 0.1, h) *
          (1.0 - _smoothstep(0.9, 1.0, r / math.max(total, 0.01))),
      sparkle: _smoothstep(0.0, math.max(style.anticipation, 0.001) * 0.35, r),
      flying: math.max(c, 0.0),
      launched: c > 0,
      hasCleared: radius > nClear,
      ring: ring,
      sideways: sideways,
      hold: ring ? aRad : 0.0,
    );
  }
}

/// Exact particle model from Libraries.dev `Fe()` & `Le()`.
class _WaveParticle {
  final int index;
  final double column;
  final double heading;
  final double pace;
  final double drift;
  final double sway;
  final double swayRate;
  final double twinkleRate;
  final double phase;
  final double life;
  final double size;
  final double brightness;
  final double hop;
  final double hopOffset;

  const _WaveParticle({
    required this.index,
    required this.column,
    required this.heading,
    required this.pace,
    required this.drift,
    required this.sway,
    required this.swayRate,
    required this.twinkleRate,
    required this.phase,
    required this.life,
    required this.size,
    required this.brightness,
    required this.hop,
    required this.hopOffset,
  });

  static List<_WaveParticle> generate(DistortionWaveStyle style) {
    final list = <_WaveParticle>[];
    for (int e = 0; e < style.particleCount; e++) {
      final i = e + 1;
      double n(double a) => (i * a) % 1.0;
      final o = n(0.5497004779);
      list.add(_WaveParticle(
        index: i,
        column: (n(0.7548776662) * 2.0 - 1.0) * 0.92,
        heading: n(0.7548776662) * 2.0 * math.pi,
        pace: 0.35 + 0.72 * math.sqrt(n(0.8191725134)),
        drift: 15.0 + 50.0 * n(0.6710436067),
        sway: 3.0 + 11.0 * n(0.4142135624),
        swayRate: 2.5 + 3.5 * n(0.7320508076),
        twinkleRate: 8.0 + 12.0 * n(0.2360679775),
        phase: n(0.6180339887) * 2.0 * math.pi,
        life: style.particleLife * (0.4 + 0.6 * n(0.6457513111)),
        size: style.particleSize * (0.55 + 0.45 * o * o),
        brightness: 0.3 + 0.7 * n(0.6055512755),
        hop: 0.16 + 0.14 * n(0.1231056256),
        hopOffset: n(0.472135955),
      ));
    }
    return list;
  }
}

double _rtHash(int s, int t, double e) {
  final v = math.sin(s * 12.9898 + t * 78.233 + e * 37.719) * 43758.5453;
  return v - v.floorToDouble();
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

/// Bakes a downsampled Gaussian-blurred copy of [source] once per transition.
Future<ui.Image?> _bakeBlurredImage(ui.Image source, double sigmaPt) async {
  try {
    const scale = 0.38;
    final w = math.max(16, (source.width * scale).round());
    final h = math.max(16, (source.height * scale).round());
    final sigma = (sigmaPt * scale).clamp(2.5, 16.0);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final srcRect = Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble());
    final dstRect = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    canvas.drawImageRect(
      source,
      srcRect,
      dstRect,
      Paint()
        ..filterQuality = FilterQuality.low
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
    );
    final picture = recorder.endRecording();
    final img = await picture.toImage(w, h);
    picture.dispose();
    return img;
  } catch (_) {
    return null;
  }
}

/// Binds all 66 floats + 4 image samplers cleanly onto [shader].
void _bindShaderUniforms({
  required ui.FragmentShader shader,
  required Size size,
  required _WaveFrame frame,
  required DistortionWaveStyle style,
  required _WavePaletteData palette,
  required double cornerRadius,
  required bool sameScreen,
  required bool overlayOnly,
  required ui.Image? fromSharp,
  required ui.Image? fromBlur,
  required ui.Image? toSharp,
  required ui.Image? toBlur,
}) {
  shader.setFloat(0, size.width);
  shader.setFloat(1, size.height);
  shader.setFloat(2, frame.ox);
  shader.setFloat(3, frame.oy);
  shader.setFloat(4, frame.spine);
  shader.setFloat(5, frame.radius);
  shader.setFloat(6, frame.squash);
  shader.setFloat(7, frame.time);
  shader.setFloat(8, frame.energy);
  shader.setFloat(9, frame.swell);
  shader.setFloat(10, frame.gravity);
  shader.setFloat(11, frame.glow);
  shader.setFloat(12, frame.clearRadius);
  shader.setFloat(13, frame.rim);
  shader.setFloat(14, frame.tilt);
  shader.setFloat(15, frame.ring ? 1.0 : 0.0);
  shader.setFloat(16, frame.hold);
  shader.setFloat(17, frame.launched ? 1.0 : 0.0);
  shader.setFloat(18, frame.hairClearRadius);
  shader.setFloat(19, sameScreen ? 1.0 : 0.0);
  shader.setFloat(20, frame.hasCleared ? 1.0 : 0.0);
  shader.setFloat(21, style.amplitude);
  shader.setFloat(22, style.lensWidth);
  shader.setFloat(23, style.aberration);
  shader.setFloat(24, style.blur);
  shader.setFloat(25, style.blurAhead);
  shader.setFloat(26, style.blurBehind);
  shader.setFloat(27, style.lead);
  shader.setFloat(28, style.tail);
  shader.setFloat(29, style.strength);
  shader.setFloat(30, style.rimWidth);
  shader.setFloat(31, style.rimSoftness);
  shader.setFloat(32, cornerRadius > 0 ? cornerRadius : style.cornerRadius);
  shader.setFloat(33, style.rimUnevenness);
  shader.setFloat(34, style.rimPulse);
  shader.setFloat(35, style.hairlineWidth);
  shader.setFloat(36, style.hairlineOpacity);
  shader.setFloat(37, style.hairlineWhite);

  int idx = 38;
  for (int i = 0; i < 7; i++) {
    final c = palette.colors[i];
    shader.setFloat(idx++, c.l);
    shader.setFloat(idx++, c.a);
    shader.setFloat(idx++, c.b);
  }
  shader.setFloat(idx++, palette.ahead.l);
  shader.setFloat(idx++, palette.ahead.a);
  shader.setFloat(idx++, palette.ahead.b);
  shader.setFloat(idx++, palette.behind.l);
  shader.setFloat(idx++, palette.behind.a);
  shader.setFloat(idx++, palette.behind.b);
  shader.setFloat(idx++, overlayOnly ? 1.0 : 0.0);

  if (fromSharp != null) {
    shader.setImageSampler(0, fromSharp);
    shader.setImageSampler(1, fromBlur ?? fromSharp);
    shader.setImageSampler(2, toSharp ?? fromSharp);
    shader.setImageSampler(3, toBlur ?? fromBlur ?? fromSharp);
  }
}

/// Controller for imperatively triggering [DistortionWave].
class DistortionWaveController {
  _DistortionWaveState? _state;

  void _attach(_DistortionWaveState state) => _state = state;
  void _detach(_DistortionWaveState state) {
    if (_state == state) _state = null;
  }

  void play({Offset? originNormalized}) {
    _state?._startWave(forward: true, originOverride: originNormalized);
  }

  void reverse({Offset? originNormalized}) {
    _state?._startWave(forward: false, originOverride: originNormalized);
  }

  void reset() {
    _state?._reset();
  }
}

/// Faithful Flutter port of Libraries.dev `distortion-waves`:
/// opens a liquid lens distortion wave with anticipation inhale, 5-sample
/// spectral chromatic aberration, progressive blur, OKLab iridescent band,
/// uneven continuous-corner rim glow, shimmering hairline, and crisp white dots.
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
  late List<_WaveParticle> _particles;
  ui.Image? _fromImage;
  ui.Image? _fromBlur;
  ui.Image? _toImage;
  ui.Image? _toBlur;
  bool _animating = false;
  bool _targetRevealed = false;
  bool _visualRevealed = false;
  Offset _activeOriginNorm = const Offset(0.5, 0.92);
  Rect? _activeSourceRect;

  DistortionWaveStyle get _effectiveStyle =>
      widget.waveStyle.resolveForType(widget.type);

  @override
  void initState() {
    super.initState();
    _visualRevealed = widget.revealed;
    _targetRevealed = widget.revealed;
    _particles = _WaveParticle.generate(_effectiveStyle);
    _anim = AnimationController(
      vsync: this,
      duration: _effectiveStyle.duration,
      value: widget.revealed ? 1.0 : 0.0,
    );
    _anim.addListener(() {
      if (mounted && _animating) setState(() {});
    });
    _anim.addStatusListener(_handleStatus);
    widget.controller?._attach(this);
    unawaited(_DistortionWaveShaderLoader.load());
  }

  @override
  void didUpdateWidget(covariant DistortionWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.waveStyle != widget.waveStyle ||
        oldWidget.type != widget.type) {
      _anim.duration = _effectiveStyle.duration;
      _particles = _WaveParticle.generate(_effectiveStyle);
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
    _fromBlur?.dispose();
    _fromBlur = null;
    _toImage?.dispose();
    _toImage = null;
    _toBlur?.dispose();
    _toBlur = null;
  }

  bool get _shouldReduceMotion {
    if (widget.reducedMotion != null) return widget.reducedMotion!;
    return MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  }

  Rect _resolveSourceRect(Size rootSize, Offset? overrideNorm) {
    if (overrideNorm == null) {
      final rootCtx = _rootKey.currentContext;
      final srcCtx = widget.sourceKey?.currentContext;
      if (rootCtx != null && srcCtx != null) {
        final rootBox = rootCtx.findRenderObject() as RenderBox?;
        final srcBox = srcCtx.findRenderObject() as RenderBox?;
        if (rootBox != null &&
            srcBox != null &&
            rootBox.hasSize &&
            srcBox.hasSize) {
          final topLeft = rootBox.globalToLocal(srcBox.localToGlobal(Offset.zero));
          return topLeft & srcBox.size;
        }
      }
    }

    final norm = overrideNorm ??
        widget.sourceNormalized ??
        (widget.type == DistortionWaveType.vertical
            ? const Offset(0.5, 0.92)
            : (widget.type == DistortionWaveType.horizontal
                ? const Offset(0.06, 0.5)
                : const Offset(0.5, 0.5)));

    final cx = norm.dx.clamp(0.0, 1.0) * rootSize.width;
    final cy = norm.dy.clamp(0.0, 1.0) * rootSize.height;

    if (widget.type == DistortionWaveType.vertical) {
      final w = (rootSize.width * 0.52).clamp(120.0, 280.0);
      return Rect.fromCenter(center: Offset(cx, cy), width: w, height: 48);
    } else if (widget.type == DistortionWaveType.horizontal) {
      final h = (rootSize.height * 0.36).clamp(100.0, 240.0);
      return Rect.fromCenter(center: Offset(cx, cy), width: 48, height: h);
    }
    return Rect.fromCenter(center: Offset(cx, cy), width: 64, height: 64);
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
    _activeOriginNorm = originOverride ??
        widget.sourceNormalized ??
        (widget.type == DistortionWaveType.vertical
            ? const Offset(0.5, 0.92)
            : (widget.type == DistortionWaveType.horizontal
                ? const Offset(0.06, 0.5)
                : const Offset(0.5, 0.5)));

    final rootBox = _rootKey.currentContext?.findRenderObject() as RenderBox?;
    if (rootBox != null && rootBox.hasSize) {
      _activeSourceRect = _resolveSourceRect(rootBox.size, originOverride);
    }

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

    await _DistortionWaveShaderLoader.load();
    if (!mounted) return;

    ui.Image? fromImg;
    ui.Image? fromBlur;
    ui.Image? toImg;
    ui.Image? toBlur;
    if (_DistortionWaveShaderLoader.cached != null) {
      fromImg = await _captureBoundary(_fromKey);
      if (fromImg != null) {
        fromBlur = await _bakeBlurredImage(fromImg, _effectiveStyle.blur);
      }
      if (widget.revealedContent != null) {
        toImg = await _captureBoundary(_toKey);
        if (toImg != null) {
          toBlur = await _bakeBlurredImage(toImg, _effectiveStyle.blur);
        }
      }
    }

    if (!mounted) {
      fromImg?.dispose();
      fromBlur?.dispose();
      toImg?.dispose();
      toBlur?.dispose();
      return;
    }

    _disposeSnapshots();
    _fromImage = fromImg;
    _fromBlur = fromBlur;
    _toImage = toImg;
    _toBlur = toBlur;

    setState(() => _animating = true);

    if (forward) {
      if (_anim.value >= 1.0) _anim.value = 0.0;
      unawaited(
        _anim.forward(from: widget.revealedContent == null ? 0.0 : _anim.value),
      );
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
    final style = _effectiveStyle;
    final palette = _WavePaletteData.resolve(
      palette: widget.palette,
      customColor: widget.customColor,
    );
    final hasRevealed = widget.revealedContent != null;
    final showRevealedAtRest = hasRevealed && _visualRevealed && !_animating;

    final shaderProgram = _DistortionWaveShaderLoader.cached;
    final canUseShader = _animating &&
        shaderProgram != null &&
        _fromImage != null;

    Widget content = Stack(
      key: _rootKey,
      fit: StackFit.passthrough,
      children: [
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
        if (_animating)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final area = Size(
                    constraints.maxWidth.isFinite ? constraints.maxWidth : 1,
                    constraints.maxHeight.isFinite ? constraints.maxHeight : 1,
                  );
                  final srcRect = _activeSourceRect ??
                      _resolveSourceRect(area, _activeOriginNorm);
                  final frame = _WaveFrame.compute(
                    progress: _anim.value,
                    sourceRect: srcRect,
                    area: area,
                    type: widget.type,
                    style: style,
                  );

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      if (canUseShader)
                        CustomPaint(
                          painter: _DistortionWaveShaderPainter(
                            program: shaderProgram,
                            frame: frame,
                            style: style,
                            palette: palette,
                            cornerRadius: widget.cornerRadius,
                            sameScreen: !hasRevealed || _toImage == null,
                            overlayOnly: false,
                            fromSharp: _fromImage,
                            fromBlur: _fromBlur,
                            toSharp: _toImage,
                            toBlur: _toBlur,
                          ),
                        )
                      else
                        CustomPaint(
                          painter: _FallbackWavePainter(
                            frame: frame,
                            style: style,
                            palette: palette,
                            cornerRadius: widget.cornerRadius,
                          ),
                        ),
                      if (style.particleCount > 0)
                        CustomPaint(
                          painter: _WaveParticlesPainter(
                            frame: frame,
                            sourceRect: srcRect,
                            style: style,
                            particles: _particles,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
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
  final _WaveFrame frame;
  final DistortionWaveStyle style;
  final _WavePaletteData palette;
  final double cornerRadius;
  final bool sameScreen;
  final bool overlayOnly;
  final ui.Image? fromSharp;
  final ui.Image? fromBlur;
  final ui.Image? toSharp;
  final ui.Image? toBlur;

  const _DistortionWaveShaderPainter({
    required this.program,
    required this.frame,
    required this.style,
    required this.palette,
    required this.cornerRadius,
    required this.sameScreen,
    required this.overlayOnly,
    this.fromSharp,
    this.fromBlur,
    this.toSharp,
    this.toBlur,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shader = program.fragmentShader();
    _bindShaderUniforms(
      shader: shader,
      size: size,
      frame: frame,
      style: style,
      palette: palette,
      cornerRadius: cornerRadius,
      sameScreen: sameScreen,
      overlayOnly: overlayOnly,
      fromSharp: fromSharp,
      fromBlur: fromBlur,
      toSharp: toSharp,
      toBlur: toBlur,
    );
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _DistortionWaveShaderPainter oldDelegate) =>
      oldDelegate.frame.time != frame.time ||
      oldDelegate.fromSharp != fromSharp ||
      oldDelegate.toSharp != toSharp;
}

/// Crisp fallback used only when a shader asset cannot be loaded (e.g. unit test VM).
class _FallbackWavePainter extends CustomPainter {
  final _WaveFrame frame;
  final DistortionWaveStyle style;
  final _WavePaletteData palette;
  final double cornerRadius;

  const _FallbackWavePainter({
    required this.frame,
    required this.style,
    required this.palette,
    required this.cornerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final a = (frame.glow * style.strength).clamp(0.0, 1.0);
    if (a <= 0.01 && frame.rim <= 0.01) return;

    if (frame.rim > 0.01) {
      final rrect = RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(cornerRadius > 0 ? cornerRadius : style.cornerRadius),
      );
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = style.rimWidth * 0.9
        ..shader = SweepGradient(
          colors: [
            palette.fallbackA.withOpacity(frame.rim * 0.65),
            palette.fallbackB.withOpacity(frame.rim * 0.72),
            palette.fallbackC.withOpacity(frame.rim * 0.65),
            palette.fallbackA.withOpacity(frame.rim * 0.65),
          ],
        ).createShader(Offset.zero & size)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawRRect(rrect, rimPaint);

      final hairPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = style.hairlineWidth
        ..color = Colors.white.withOpacity((frame.rim * style.hairlineOpacity).clamp(0.0, 1.0));
      canvas.drawRRect(rrect.deflate(0.75), hairPaint);
    }

    if (a > 0.01) {
      final bandPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = style.lead * 0.45
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(0.55 * a),
            palette.fallbackB.withOpacity(0.45 * a),
            palette.fallbackA.withOpacity(0.0),
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(frame.ox, frame.oy),
            radius: math.max(frame.radius, 24),
          ),
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      canvas.drawCircle(Offset(frame.ox, frame.oy), frame.radius, bandPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FallbackWavePainter oldDelegate) =>
      oldDelegate.frame.time != frame.time;
}

/// Exact crisp anti-aliased white dots matching Libraries.dev `Le()` + dot shader.
class _WaveParticlesPainter extends CustomPainter {
  final _WaveFrame frame;
  final Rect sourceRect;
  final DistortionWaveStyle style;
  final List<_WaveParticle> particles;

  const _WaveParticlesPainter({
    required this.frame,
    required this.sourceRect,
    required this.style,
    required this.particles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final spread = style.particleSpread.clamp(0.0, 1.0);
    final rx = sourceRect.center.dx;
    final ry = sourceRect.center.dy;
    final paint = Paint()..isAntiAlias = true;

    for (final s in particles) {
      final twinkle = 0.5 + 0.5 * math.sin(frame.time * s.twinkleRate + s.phase);
      final bright = s.brightness * (0.7 + 0.3 * twinkle);

      double px;
      double py;
      double alpha;

      if (!frame.launched) {
        if (style.gatherDots <= 0) continue;
        final b = frame.time / s.hop + s.hopOffset;
        final m = b.floor();
        final y = b - m;
        final env = _smoothstep(0.0, 0.25, y) * (1.0 - _smoothstep(0.55, 1.0, y));
        final fadeIn = 1.0 - _smoothstep(style.anticipation * 0.75, style.anticipation, frame.time);
        alpha = frame.sparkle * env * fadeIn * bright * style.gatherDots;
        if (alpha <= 0.01) continue;

        if (frame.ring) {
          final ang = _rtHash(s.index, m, 1) * 2.0 * math.pi;
          final j = math.min(sourceRect.width, sourceRect.height) * 0.5 +
              style.particleGap +
              style.particleFlight;
          final q = j +
              math.max(style.particleReach - j, 0.0) * _rtHash(s.index, m, 2) -
              style.particleFlight * y * y;
          px = rx + math.cos(ang) * q;
          py = ry + math.sin(ang) * q;
        } else {
          final halfAlong = (frame.sideways ? sourceRect.height : sourceRect.width) * 0.5;
          final halfAcross = (frame.sideways ? sourceRect.width : sourceRect.height) * 0.5;
          final z = (_rtHash(s.index, m, 1) * 2.0 - 1.0) * (halfAlong + 24.0);
          final gap = style.particleGap + style.particleFlight;
          final reach = gap + math.max(style.particleReach - gap, 0.0) * _rtHash(s.index, m, 2);
          final minR = math.min(sourceRect.width, sourceRect.height) * 0.5;
          final out = halfAcross + reach;
          final clamped = z.clamp(-halfAlong + minR, halfAlong - minR);
          final sx = frame.sideways ? rx + out : rx + z;
          final sy = frame.sideways ? ry + z : ry - out;
          final tx = (frame.sideways ? rx + halfAcross : rx + clamped) - sx;
          final ty = (frame.sideways ? ry + clamped : ry - halfAcross) - sy;
          final dist = math.max(math.sqrt(tx * tx + ty * ty), 1.0);
          final flight = style.particleFlight * y * y;
          px = sx + (tx / dist) * flight;
          py = sy + (ty / dist) * flight;
        }
      } else {
        alpha = (1.0 - _smoothstep(s.life * 0.55, s.life, frame.flying)) * bright;
        if (alpha <= 0.01) continue;
        final sway = s.sway *
            math.sin(s.swayRate * frame.flying + s.phase) *
            math.min(frame.flying / 0.25, 1.0);

        if (frame.ring) {
          final bRad = math.min(sourceRect.width, sourceRect.height) * 0.5;
          final m = bRad + ((frame.radius - bRad) * s.pace + s.drift * frame.flying) * spread;
          final ch = math.cos(s.heading);
          final sh = math.sin(s.heading);
          px = frame.ox + ch * m - sh * sway;
          py = frame.oy + sh * m + ch * sway;
        } else {
          final wRad = math.min(sourceRect.width, sourceRect.height) * 0.5;
          final xScale = 1.0 + 0.22 * frame.moved * s.pace * spread;
          final along = s.column *
                  (frame.sideways ? sourceRect.height : sourceRect.width) *
                  0.5 *
                  xScale +
              sway;
          final across = (wRad + (frame.radius - wRad) * s.pace * spread) *
                  (1.0 - 0.3 * s.column * s.column) +
              s.drift * frame.flying * spread;
          final ct = math.cos(frame.tilt);
          final st = math.sin(frame.tilt);
          px = frame.ox + ct * along + st * across;
          py = frame.oy + st * along - ct * across;
        }
      }

      if (px < -10 || px > size.width + 10 || py < -10 || py > size.height + 10) {
        continue;
      }
      paint.color = Colors.white.withOpacity(alpha.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(px, py), s.size * 0.72, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveParticlesPainter oldDelegate) =>
      oldDelegate.frame.time != frame.time;
}

/// Captures the largest/root ancestor [RenderRepaintBoundary] so
/// [showDistortionWaveOverlay] bends the ACTUAL live screen with the GLSL shader.
Future<ui.Image?> _captureScreenSnapshot(BuildContext context) async {
  try {
    RenderRepaintBoundary? best;
    final hostRo = DistortionWaveHost.rootKey.currentContext?.findRenderObject();
    if (hostRo is RenderRepaintBoundary && hostRo.hasSize) {
      best = hostRo;
    } else {
      context.visitAncestorElements((element) {
        final ro = element.renderObject;
        if (ro is RenderRepaintBoundary && ro.hasSize) {
          if (best == null ||
              (ro.size.width * ro.size.height) >=
                  (best!.size.width * best!.size.height)) {
            best = ro;
          }
        }
        return true;
      });
    }
    if (best == null || best!.size.width < 2 || best!.size.height < 2) {
      return null;
    }
    final dpr = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0)
        .clamp(1.0, 2.0);
    return await best!.toImage(pixelRatio: dpr);
  } catch (_) {
    return null;
  }
}

/// Fires the full authentic Libraries.dev DistortionWave over the screen,
/// capturing the live screen snapshot and bending it with the GLSL shader
/// (liquid swell, 5-sample spectral chromatic aberration, progressive blur,
/// OKLab iridescent band, uneven squircle rim, shimmering hairline, crisp dots).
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

  final screenSize = mq?.size ?? const Size(390, 844);
  Rect sourceRect;
  if (sourceKey?.currentContext != null) {
    final box = sourceKey!.currentContext!.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      final topLeft = box.localToGlobal(Offset.zero);
      sourceRect = topLeft & box.size;
    } else {
      sourceRect = _defaultOverlaySourceRect(screenSize, type, sourceNormalized);
    }
  } else {
    sourceRect = _defaultOverlaySourceRect(screenSize, type, sourceNormalized);
  }

  final style = waveStyle.resolveForType(type);

  // Start capturing screen & loading shader immediately while overlay mounts
  final futureData = _prepareOverlayData(context, style.blur);

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TransientDistortionWaveOverlay(
      type: type,
      palette: palette,
      customColor: customColor,
      sourceRect: sourceRect,
      style: style,
      futureData: futureData,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

Rect _defaultOverlaySourceRect(
  Size screenSize,
  DistortionWaveType type,
  Offset? sourceNormalized,
) {
  final norm = sourceNormalized ??
      (type == DistortionWaveType.vertical
          ? const Offset(0.5, 0.90)
          : (type == DistortionWaveType.horizontal
              ? const Offset(0.08, 0.5)
              : const Offset(0.5, 0.5)));
  final cx = norm.dx.clamp(0.0, 1.0) * screenSize.width;
  final cy = norm.dy.clamp(0.0, 1.0) * screenSize.height;
  if (type == DistortionWaveType.vertical) {
    return Rect.fromCenter(
      center: Offset(cx, cy),
      width: (screenSize.width * 0.56).clamp(140.0, 260.0),
      height: 52,
    );
  } else if (type == DistortionWaveType.horizontal) {
    return Rect.fromCenter(
      center: Offset(cx, cy),
      width: 52,
      height: (screenSize.height * 0.36).clamp(120.0, 260.0),
    );
  }
  return Rect.fromCenter(center: Offset(cx, cy), width: 72, height: 72);
}

class _OverlayCaptureData {
  final ui.FragmentProgram? program;
  final ui.Image? screenSharp;
  final ui.Image? screenBlur;
  const _OverlayCaptureData({this.program, this.screenSharp, this.screenBlur});
}

Future<_OverlayCaptureData> _prepareOverlayData(
  BuildContext context,
  double blurSigma,
) async {
  final program = await _DistortionWaveShaderLoader.load();
  if (program == null) {
    return const _OverlayCaptureData();
  }
  if (!context.mounted) {
    return _OverlayCaptureData(program: program);
  }
  final sharp = await _captureScreenSnapshot(context);
  final blur = sharp != null ? await _bakeBlurredImage(sharp, blurSigma) : null;
  return _OverlayCaptureData(
    program: program,
    screenSharp: sharp,
    screenBlur: blur,
  );
}

class _TransientDistortionWaveOverlay extends StatefulWidget {
  final DistortionWaveType type;
  final DistortionWavePalette palette;
  final Color? customColor;
  final Rect sourceRect;
  final DistortionWaveStyle style;
  final Future<_OverlayCaptureData> futureData;
  final VoidCallback onDone;

  const _TransientDistortionWaveOverlay({
    required this.type,
    required this.palette,
    this.customColor,
    required this.sourceRect,
    required this.style,
    required this.futureData,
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
  late final List<_WaveParticle> _particles;
  ui.FragmentProgram? _program;
  ui.Image? _screenSharp;
  ui.Image? _screenBlur;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _particles = _WaveParticle.generate(widget.style);
    _anim = AnimationController(vsync: this, duration: widget.style.duration)
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onDone();
        }
      });

    widget.futureData.then((data) {
      if (!mounted) {
        data.screenSharp?.dispose();
        data.screenBlur?.dispose();
        return;
      }
      _program = data.program;
      _screenSharp = data.screenSharp;
      _screenBlur = data.screenBlur;
      setState(() => _ready = true);
      unawaited(_anim.forward());
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _screenSharp?.dispose();
    _screenBlur?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Positioned.fill(child: IgnorePointer(child: SizedBox.shrink()));
    }

    final palette = _WavePaletteData.resolve(
      palette: widget.palette,
      customColor: widget.customColor,
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final area = Size(
              constraints.maxWidth.isFinite ? constraints.maxWidth : 1,
              constraints.maxHeight.isFinite ? constraints.maxHeight : 1,
            );
            final frame = _WaveFrame.compute(
              progress: _anim.value,
              sourceRect: widget.sourceRect,
              area: area,
              type: widget.type,
              style: widget.style,
            );
            final hasTex = _program != null && _screenSharp != null;

            return Stack(
              fit: StackFit.expand,
              children: [
                if (hasTex)
                  CustomPaint(
                    painter: _DistortionWaveShaderPainter(
                      program: _program!,
                      frame: frame,
                      style: widget.style,
                      palette: palette,
                      cornerRadius: widget.style.cornerRadius,
                      sameScreen: true,
                      overlayOnly: false,
                      fromSharp: _screenSharp,
                      fromBlur: _screenBlur,
                      toSharp: _screenSharp,
                      toBlur: _screenBlur,
                    ),
                  )
                else
                  CustomPaint(
                    painter: _FallbackWavePainter(
                      frame: frame,
                      style: widget.style,
                      palette: palette,
                      cornerRadius: widget.style.cornerRadius,
                    ),
                  ),
                if (widget.style.particleCount > 0)
                  CustomPaint(
                    painter: _WaveParticlesPainter(
                      frame: frame,
                      sourceRect: widget.sourceRect,
                      style: widget.style,
                      particles: _particles,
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

/// PageRoute that reveals the destination page with the authentic wave rim & clip.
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
          transitionDuration: const Duration(milliseconds: 680),
          reverseTransitionDuration: const Duration(milliseconds: 460),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final mq = MediaQuery.maybeOf(context);
            if (mq?.disableAnimations ?? false) {
              return child;
            }
            final curved = CurvedAnimation(
              parent: animation,
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              reverseCurve: Curves.easeInCubic,
            );
            final paletteData = _WavePaletteData.resolve(
              palette: palette,
              customColor: customColor,
            );
            final style = DistortionWaveStyle.subtle.resolveForType(type);

            return AnimatedBuilder(
              animation: curved,
              builder: (context, _) {
                final t = curved.value;
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(
                      constraints.maxWidth.isFinite ? constraints.maxWidth : 1,
                      constraints.maxHeight.isFinite ? constraints.maxHeight : 1,
                    );
                    final src = _defaultOverlaySourceRect(size, type, origin);
                    final frame = _WaveFrame.compute(
                      progress: t,
                      sourceRect: src,
                      area: size,
                      type: type,
                      style: style,
                    );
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
                              painter: _FallbackWavePainter(
                                frame: frame,
                                style: style,
                                palette: paletteData,
                                cornerRadius: style.cornerRadius,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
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
          x + 34 * energy,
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
          y - 34 * energy,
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

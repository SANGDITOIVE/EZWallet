import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Exact interpolation function ported from `vapour-text-effect.tsx`.
@visibleForTesting
double transformVapourValue(
  double input,
  double inputMin,
  double inputMax,
  double outputMin,
  double outputMax, {
  bool clamp = false,
}) {
  final double progress = (input - inputMin) / (inputMax - inputMin);
  double result = outputMin + progress * (outputMax - outputMin);

  if (clamp) {
    if (outputMax > outputMin) {
      result = result.clamp(outputMin, outputMax);
    } else {
      result = result.clamp(outputMax, outputMin);
    }
  }
  return result;
}

/// Exact spread interpolation table ported from `vapour-text-effect.tsx`.
@visibleForTesting
double calculateVaporizeSpread(double refSize) {
  const List<({double size, double spread})> points = [
    (size: 20.0, spread: 0.2),
    (size: 50.0, spread: 0.5),
    (size: 100.0, spread: 1.5),
  ];

  if (refSize <= points.first.size) return points.first.spread;
  if (refSize >= points.last.size) return points.last.spread;

  int i = 0;
  while (i < points.length - 1 && points[i + 1].size < refSize) {
    i++;
  }

  final p1 = points[i];
  final p2 = points[i + 1];
  return p1.spread +
      (refSize - p1.size) * (p2.spread - p1.spread) / (p2.size - p1.size);
}

/// Flat typed-array particle simulation mirroring `VaporizeTextCycle`'s exact
/// physics (`spread`, `density`, `left-to-right` sweep, damping, random drift,
/// and quick-fade vs persistent particles) with zero per-frame allocations.
@visibleForTesting
class VapourParticleSimulation {
  final int count;
  final Float32List x;
  final Float32List y;
  final Float32List originalX;
  final Float32List originalY;
  final Float32List velocityX;
  final Float32List velocityY;
  final Float32List speed;
  final Float32List opacity;
  final Float32List originalAlpha;
  final Uint8List shouldFadeQuickly;
  final Uint8List r;
  final Uint8List g;
  final Uint8List b;

  final double left;
  final double right;
  final double width;
  final double cellSize;
  final double spread;
  final double density;
  final double vaporizeDurationSeconds;
  final bool leftToRight;

  late final double _transformedDensity;
  late final double _multipliedSpread;
  double progressPercent = 0.0;

  final math.Random _rng;

  VapourParticleSimulation({
    required this.count,
    required this.x,
    required this.y,
    required this.originalX,
    required this.originalY,
    required this.r,
    required this.g,
    required this.b,
    required this.originalAlpha,
    required this.left,
    required this.right,
    required this.cellSize,
    this.spread = 5.0,
    this.density = 5.0,
    this.vaporizeDurationSeconds = 0.85,
    this.leftToRight = true,
    double refSize = 50.0,
    math.Random? random,
  })  : width = math.max(1.0, right - left),
        velocityX = Float32List(count),
        velocityY = Float32List(count),
        speed = Float32List(count),
        opacity = Float32List.fromList(originalAlpha),
        shouldFadeQuickly = Uint8List(count),
        _rng = random ?? math.Random() {
    _transformedDensity =
        transformVapourValue(density, 0.0, 10.0, 0.3, 1.0, clamp: true);
    _multipliedSpread = calculateVaporizeSpread(refSize) * spread;
  }

  /// Advances the wave and every active particle by [deltaTime] seconds.
  /// Returns `true` when all particles have faded out.
  bool step(double deltaTime) {
    final double dt = deltaTime.clamp(0.0, 0.05);
    if (dt <= 0.0) return false;

    progressPercent += dt * 100.0 / math.max(vaporizeDurationSeconds, 0.05);
    final double clampedProgress = progressPercent.clamp(0.0, 100.0);
    final double vaporizeX = leftToRight
        ? left + width * clampedProgress / 100.0
        : right - width * clampedProgress / 100.0;

    const double baseFadeRate = 0.25;
    // Scales fade rate proportionally to original 2.0s reference duration.
    final double durationBasedFadeRate =
        baseFadeRate * (2.0 / math.max(vaporizeDurationSeconds, 0.05));
    final double randomSpread = _multipliedSpread * 3.0;
    final double maxVelocity = _multipliedSpread * 2.0;
    final double dampingDenom = math.max(1.0, 100.0 * _multipliedSpread);

    bool allVaporized = true;

    for (int i = 0; i < count; i++) {
      final double ox = originalX[i];
      final bool triggered = leftToRight ? ox <= vaporizeX : ox >= vaporizeX;

      if (!triggered) {
        allVaporized = false;
        continue;
      }

      if (speed[i] == 0.0) {
        final double angle = _rng.nextDouble() * math.pi * 2.0;
        final double spd = (_rng.nextDouble() + 0.5) * _multipliedSpread;
        speed[i] = spd;
        velocityX[i] = math.cos(angle) * spd;
        velocityY[i] = math.sin(angle) * spd;
        shouldFadeQuickly[i] = _rng.nextDouble() > _transformedDensity ? 1 : 0;
      }

      if (shouldFadeQuickly[i] == 1) {
        final double nextOp = opacity[i] - dt * (2.0 / math.max(vaporizeDurationSeconds, 0.05));
        opacity[i] = nextOp > 0.0 ? nextOp : 0.0;
      } else {
        final double dx = ox - x[i];
        final double dy = originalY[i] - y[i];
        final double dist = math.sqrt(dx * dx + dy * dy);
        final double damping = math.max(0.95, 1.0 - dist / dampingDenom);

        final double spreadX = (_rng.nextDouble() - 0.5) * randomSpread;
        final double spreadY = (_rng.nextDouble() - 0.5) * randomSpread;

        double vx = (velocityX[i] + spreadX + dx * 0.002) * damping;
        double vy = (velocityY[i] + spreadY + dy * 0.002) * damping;

        final double curVel = math.sqrt(vx * vx + vy * vy);
        if (curVel > maxVelocity && curVel > 0.0001) {
          final double scale = maxVelocity / curVel;
          vx *= scale;
          vy *= scale;
        }

        velocityX[i] = vx;
        velocityY[i] = vy;

        x[i] += vx * dt * 20.0;
        y[i] += vy * dt * 10.0;

        final double nextOp = opacity[i] - dt * durationBasedFadeRate;
        opacity[i] = nextOp > 0.0 ? nextOp : 0.0;
      }

      if (opacity[i] > 0.01) {
        allVaporized = false;
      }
    }

    return progressPercent >= 100.0 && allVaporized;
  }

  double get transformedDensity => _transformedDensity;
  double get multipliedSpread => _multipliedSpread;
}

/// Captures the widget rendered inside [boundaryKey] onto a non-blocking
/// full-screen `OverlayEntry` and dissolves it into vapour particles from
/// left to right using `VaporizeTextCycle`'s physics.
///
/// Returns right after mounting the overlay so the caller can immediately close
/// the sheet or delete the row without blocking user interaction.
Future<void> triggerVapourDissolve(
  BuildContext context,
  GlobalKey boundaryKey, {
  Duration duration = const Duration(milliseconds: 850),
  double spread = 5.0,
  double density = 5.0,
  bool leftToRight = true,
}) async {
  ui.Image? snapshot;
  try {
    if (!isProStyleActive()) return;
    if (!context.mounted) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) return;

    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final RenderObject? ro = boundaryKey.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary || !ro.attached) {
      return;
    }

    if (kDebugMode && ro.debugNeedsPaint) {
      try {
        await WidgetsBinding.instance.endOfFrame
            .timeout(const Duration(milliseconds: 80));
      } catch (_) {
        return;
      }
      if (!ro.attached || (kDebugMode && ro.debugNeedsPaint)) {
        return;
      }
    }

    final Size logicalSize = ro.size;
    if (logicalSize.isEmpty ||
        logicalSize.width < 2 ||
        logicalSize.height < 2) {
      return;
    }

    final Offset globalOffset = ro.localToGlobal(Offset.zero);

    snapshot = await ro
        .toImage(pixelRatio: 1.0)
        .timeout(const Duration(milliseconds: 350));
    final ByteData? byteData = await snapshot
        .toByteData(format: ui.ImageByteFormat.rawRgba)
        .timeout(const Duration(milliseconds: 350));
    if (byteData == null) return;

    final VapourParticleSimulation? sim = _buildSimulationFromRgba(
      rgba: byteData.buffer.asUint8List(),
      imgWidth: snapshot.width,
      imgHeight: snapshot.height,
      origin: globalOffset,
      logicalSize: logicalSize,
      spread: spread,
      density: density,
      duration: duration,
      leftToRight: leftToRight,
    );
    if (sim == null || sim.count == 0) return;

    late final OverlayEntry entry;
    bool removed = false;
    void removeEntry() {
      if (removed) return;
      removed = true;
      if (entry.mounted) {
        entry.remove();
      }
    }

    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _VapourDissolveOverlay(
          simulation: sim,
          onDone: removeEntry,
        ),
      ),
    );
    overlay.insert(entry);
  } catch (e) {
    if (kDebugMode) {
      debugPrint('[VapourDissolve] Snapshot skipped: $e');
    }
  } finally {
    snapshot?.dispose();
  }
}

VapourParticleSimulation? _buildSimulationFromRgba({
  required Uint8List rgba,
  required int imgWidth,
  required int imgHeight,
  required Offset origin,
  required Size logicalSize,
  required double spread,
  required double density,
  required Duration duration,
  required bool leftToRight,
}) {
  if (imgWidth <= 0 || imgHeight <= 0) return null;

  const int maxParticles = 6500;
  final int totalPixels = imgWidth * imgHeight;
  int step = math.max(1, math.sqrt(totalPixels / maxParticles).ceil());

  // First pass: count opaque pixels; raise step if still above cap.
  int count = 0;
  while (step <= 32) {
    count = 0;
    for (int py = 0; py < imgHeight; py += step) {
      final int rowBase = py * imgWidth * 4;
      for (int px = 0; px < imgWidth; px += step) {
        if (rgba[rowBase + px * 4 + 3] > 12) {
          count++;
        }
      }
    }
    if (count <= maxParticles) break;
    step++;
  }

  if (count == 0) return null;

  final Float32List xs = Float32List(count);
  final Float32List ys = Float32List(count);
  final Float32List origXs = Float32List(count);
  final Float32List origYs = Float32List(count);
  final Uint8List rs = Uint8List(count);
  final Uint8List gs = Uint8List(count);
  final Uint8List bs = Uint8List(count);
  final Float32List alphas = Float32List(count);

  final double scaleX = logicalSize.width / imgWidth;
  final double scaleY = logicalSize.height / imgHeight;
  final double cellSize = math.max(step * math.max(scaleX, scaleY), 1.4);

  int idx = 0;
  for (int py = 0; py < imgHeight; py += step) {
    final int rowBase = py * imgWidth * 4;
    final double ly = origin.dy + py * scaleY;
    for (int px = 0; px < imgWidth; px += step) {
      final int pIdx = rowBase + px * 4;
      final int a = rgba[pIdx + 3];
      if (a <= 12) continue;
      if (idx >= count) break;

      final double lx = origin.dx + px * scaleX;
      xs[idx] = lx;
      ys[idx] = ly;
      origXs[idx] = lx;
      origYs[idx] = ly;
      rs[idx] = rgba[pIdx];
      gs[idx] = rgba[pIdx + 1];
      bs[idx] = rgba[pIdx + 2];
      alphas[idx] = a / 255.0;
      idx++;
    }
  }

  // Reference size proportional to widget height (clamped for natural feel).
  final double refSize = logicalSize.height.clamp(28.0, 96.0);

  return VapourParticleSimulation(
    count: idx,
    x: xs,
    y: ys,
    originalX: origXs,
    originalY: origYs,
    r: rs,
    g: gs,
    b: bs,
    originalAlpha: alphas,
    left: origin.dx,
    right: origin.dx + logicalSize.width,
    cellSize: cellSize,
    spread: spread,
    density: density,
    vaporizeDurationSeconds: duration.inMilliseconds / 1000.0,
    leftToRight: leftToRight,
    refSize: refSize,
  );
}

class _VapourDissolveOverlay extends StatefulWidget {
  final VapourParticleSimulation simulation;
  final VoidCallback onDone;

  const _VapourDissolveOverlay({
    required this.simulation,
    required this.onDone,
  });

  @override
  State<_VapourDissolveOverlay> createState() => _VapourDissolveOverlayState();
}

class _VapourDissolveOverlayState extends State<_VapourDissolveOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _lastElapsed;
  int _frame = 0;
  Timer? _safetyTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _safetyTimer = Timer(const Duration(milliseconds: 2500), _finish);
  }

  void _onTick(Duration elapsed) {
    if (_finished) return;
    final Duration prev = _lastElapsed ?? elapsed;
    _lastElapsed = elapsed;
    final double dt = (elapsed - prev).inMicroseconds / 1000000.0;
    final bool done = widget.simulation.step(dt == 0.0 ? 1 / 60 : dt);
    _frame++;
    if (done) {
      _finish();
    } else if (mounted) {
      setState(() {});
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _safetyTimer?.cancel();
    _ticker.stop();
    widget.onDone();
  }

  @override
  void dispose() {
    _safetyTimer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _VapourParticlePainter(
          simulation: widget.simulation,
          frame: _frame,
        ),
      ),
    );
  }
}

class _VapourParticlePainter extends CustomPainter {
  final VapourParticleSimulation simulation;
  final int frame;

  _VapourParticlePainter({
    required this.simulation,
    required this.frame,
  });

  final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = simulation.count;
    final Float32List xs = simulation.x;
    final Float32List ys = simulation.y;
    final Float32List ops = simulation.opacity;
    final Uint8List rs = simulation.r;
    final Uint8List gs = simulation.g;
    final Uint8List bs = simulation.b;
    final double cell = simulation.cellSize;

    for (int i = 0; i < n; i++) {
      final double op = ops[i];
      if (op <= 0.01) continue;
      final int alpha = (op * 255.0).round().clamp(0, 255);
      _paint.color = Color.fromARGB(alpha, rs[i], gs[i], bs[i]);
      canvas.drawRect(Rect.fromLTWH(xs[i], ys[i], cell, cell), _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VapourParticlePainter oldDelegate) {
    return oldDelegate.frame != frame;
  }
}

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

/// Registry mapping `transactionPk` to mounted on-screen `GlobalKey`s of
/// `RepaintBoundary` wrappers around each `TransactionEntry`, so deleting from
/// a confirmation popup can vaporize the actual transaction row(s) instead of
/// the popup itself.
class TransactionVapourRegistry {
  TransactionVapourRegistry._();

  static final Map<String, Set<GlobalKey>> _entries = {};

  static void register(String transactionPk, GlobalKey key) {
    if (transactionPk.isEmpty) return;
    _entries.putIfAbsent(transactionPk, () => <GlobalKey>{}).add(key);
  }

  static void unregister(String transactionPk, GlobalKey key) {
    final Set<GlobalKey>? keys = _entries[transactionPk];
    if (keys == null) return;
    keys.remove(key);
    if (keys.isEmpty) {
      _entries.remove(transactionPk);
    }
  }

  static GlobalKey? activeKeyFor(String transactionPk, {Size? screenSize}) {
    final Set<GlobalKey>? keys = _entries[transactionPk];
    if (keys == null || keys.isEmpty) return null;

    final Rect? viewport = screenSize == null
        ? null
        : Rect.fromLTWH(0.0, 0.0, screenSize.width, screenSize.height);

    for (final GlobalKey key in keys) {
      final RenderObject? ro = key.currentContext?.findRenderObject();
      if (ro is! RenderRepaintBoundary || !ro.attached) continue;
      final Size size = ro.size;
      if (size.isEmpty || size.width < 2 || size.height < 2) continue;
      if (viewport != null) {
        final Offset origin = ro.localToGlobal(Offset.zero);
        final Rect rect = origin & size;
        if (!viewport.overlaps(rect)) continue;
      }
      return key;
    }
    return null;
  }

  static List<GlobalKey> activeKeysFor(
    Iterable<String> transactionPks, {
    Size? screenSize,
    int maxCount = 12,
  }) {
    final List<GlobalKey> result = <GlobalKey>[];
    final Set<GlobalKey> seen = <GlobalKey>{};
    for (final String pk in transactionPks) {
      if (result.length >= maxCount) break;
      final GlobalKey? key = activeKeyFor(pk, screenSize: screenSize);
      if (key != null && seen.add(key)) {
        result.add(key);
      }
    }
    return result;
  }
}

/// Triggers Vapour dissolve on up to `12` currently visible `TransactionEntry`
/// rows matching [transactionPks]. Never throws or blocks deletion.
Future<void> triggerVapourDissolveForTransactions(
  BuildContext context,
  Iterable<String> transactionPks, {
  Duration duration = const Duration(milliseconds: 560),
}) async {
  try {
    if (!context.mounted) return;
    final Size? screenSize = MediaQuery.maybeOf(context)?.size;
    final List<GlobalKey> keys = TransactionVapourRegistry.activeKeysFor(
      transactionPks,
      screenSize: screenSize,
    );
    if (keys.isEmpty) return;
    await Future.wait(
      keys.map(
        (GlobalKey k) => triggerVapourDissolve(context, k, duration: duration),
      ),
    );
  } catch (e) {
    if (kDebugMode) {
      debugPrint('[VapourDissolve] Transaction dissolve skipped: $e');
    }
  }
}

const int _kDustSpriteSize = 32;

class _SoftDustSpriteCache {
  _SoftDustSpriteCache._();

  static ui.Image? _cachedDustSprite;
  static Future<ui.Image?>? _inFlight;

  static Future<ui.Image?> _ensureDustSprite() {
    if (_cachedDustSprite != null) {
      return Future<ui.Image?>.value(_cachedDustSprite);
    }
    return _inFlight ??= _generate();
  }

  static Future<ui.Image?> _generate() async {
    try {
      const int size = _kDustSpriteSize;
      const double half = size / 2.0;
      final Uint8List bytes = Uint8List(size * size * 4);

      for (int py = 0; py < size; py++) {
        final double dy = (py + 0.5 - half) / half;
        for (int px = 0; px < size; px++) {
          final double dx = (px + 0.5 - half) / half;
          final double dist = math.sqrt(dx * dx + dy * dy);
          int aByte = 0;
          if (dist < 1.0) {
            final double t = 1.0 - dist;
            final double smooth = t * t * (3.0 - 2.0 * t);
            final double alpha = math.pow(smooth, 1.35).toDouble();
            aByte = (alpha * 255.0).round().clamp(0, 255);
          }
          final int i = (py * size + px) * 4;
          // Premultiplied white RGBA so BlendMode.modulate preserves clean
          // feathered edges without dark halos.
          bytes[i] = aByte;
          bytes[i + 1] = aByte;
          bytes[i + 2] = aByte;
          bytes[i + 3] = aByte;
        }
      }

      final Completer<ui.Image> completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        bytes,
        size,
        size,
        ui.PixelFormat.rgba8888,
        (ui.Image img) {
          if (!completer.isCompleted) completer.complete(img);
        },
      );
      final ui.Image image =
          await completer.future.timeout(const Duration(milliseconds: 150));
      _cachedDustSprite = image;
      return image;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[VapourDissolve] Dust sprite generation skipped: $e');
      }
      _inFlight = null;
      return null;
    }
  }
}

/// Flat typed-array particle simulation producing fine, shrinking airborne dust
/// with smooth sinusoidal curl, directional breeze, gentle upward lift, and
/// feathered circular motes (zero per-frame allocations).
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
  final Float32List radius;
  final Float32List baseRadius;
  final Float32List phase;
  final Float32List driftBias;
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
  double _elapsed = 0.0;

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
    this.vaporizeDurationSeconds = 0.56,
    this.leftToRight = true,
    double refSize = 50.0,
    math.Random? random,
  })  : width = math.max(1.0, right - left),
        velocityX = Float32List(count),
        velocityY = Float32List(count),
        speed = Float32List(count),
        opacity = Float32List.fromList(originalAlpha),
        radius = Float32List(count),
        baseRadius = Float32List(count),
        phase = Float32List(count),
        driftBias = Float32List(count),
        shouldFadeQuickly = Uint8List(count),
        _rng = random ?? math.Random() {
    _transformedDensity =
        transformVapourValue(density, 0.0, 10.0, 0.3, 1.0, clamp: true);
    _multipliedSpread = calculateVaporizeSpread(refSize) * spread;

    final double untouchedRadius = math.max(cellSize * 0.62, 1.35);
    final double cappedBase = math.min(cellSize * 0.44, 2.3);
    for (int i = 0; i < count; i++) {
      radius[i] = untouchedRadius;
      baseRadius[i] =
          (cappedBase * (0.65 + _rng.nextDouble() * 0.55)).clamp(0.75, 2.5);
      phase[i] = _rng.nextDouble() * math.pi * 2.0;
      driftBias[i] = 0.65 + _rng.nextDouble() * 0.80;
    }
  }

  /// Advances the wave and every active particle by [deltaTime] seconds.
  /// Returns `true` when all particles have faded out.
  bool step(double deltaTime) {
    final double dt = deltaTime.clamp(0.0, 0.05);
    if (dt <= 0.0) return false;

    _elapsed += dt;
    final double safeDuration = math.max(vaporizeDurationSeconds, 0.05);
    progressPercent += dt * 100.0 / safeDuration;
    final double clampedProgress = progressPercent.clamp(0.0, 100.0);
    final double dirSign = leftToRight ? 1.0 : -1.0;
    final double vaporizeX = leftToRight
        ? left + width * clampedProgress / 100.0
        : right - width * clampedProgress / 100.0;

    const double baseFadeRate = 0.42;
    // Scales fade rate proportionally to original 2.0s reference duration.
    final double durationBasedFadeRate = baseFadeRate * (2.0 / safeDuration);
    final double quickFadeRate = 2.6 / safeDuration;
    final double maxVelocity = _multipliedSpread * 2.8;
    final double damp = math.pow(0.94, dt * 60.0).toDouble();
    final double curlAmp = _multipliedSpread * 0.55;
    final double breezeAmp = dirSign * _multipliedSpread * 0.42;
    final double liftAmp = -_multipliedSpread * 0.52;
    final double baseTime = _elapsed * 3.8;

    bool allVaporized = true;

    for (int i = 0; i < count; i++) {
      final double ox = originalX[i];
      final bool triggered = leftToRight ? ox <= vaporizeX : ox >= vaporizeX;

      if (!triggered) {
        allVaporized = false;
        continue;
      }

      if (speed[i] == 0.0) {
        // Tiny organic break-up jitter on detachment.
        x[i] += (_rng.nextDouble() - 0.5) * cellSize * 0.65;
        y[i] += (_rng.nextDouble() - 0.5) * cellSize * 0.65;

        final double angle = _rng.nextDouble() * math.pi * 2.0;
        final double bias = driftBias[i];
        final double spd =
            (0.45 + _rng.nextDouble() * 0.75) * _multipliedSpread * bias;
        speed[i] = spd > 0.0001 ? spd : 0.0001;
        velocityX[i] =
            math.cos(angle) * spd * 0.75 + dirSign * _multipliedSpread * 0.45;
        velocityY[i] = math.sin(angle) * spd * 0.65 -
            (0.4 + _rng.nextDouble() * 0.6) * _multipliedSpread * 0.45;
        shouldFadeQuickly[i] = _rng.nextDouble() > _transformedDensity ? 1 : 0;
        radius[i] = baseRadius[i];
      }

      final double bias = driftBias[i];
      final double t = baseTime + phase[i];
      final double curlX = math.sin(t + y[i] * 0.032) * curlAmp;
      final double curlY = math.cos(t * 0.85 + x[i] * 0.028) * curlAmp;
      final double breezeX = breezeAmp * bias;
      final double liftY = liftAmp * bias;

      if (shouldFadeQuickly[i] == 1) {
        final double vx = (velocityX[i] + curlX * 0.6 + breezeX * 0.5) * damp;
        final double vy = (velocityY[i] + curlY * 0.6 + liftY * 0.5) * damp;
        velocityX[i] = vx;
        velocityY[i] = vy;
        x[i] += vx * dt * 16.0;
        y[i] += vy * dt * 12.0;

        final double nextOp = opacity[i] - dt * quickFadeRate;
        opacity[i] = nextOp > 0.0 ? nextOp : 0.0;
      } else {
        double vx = (velocityX[i] + curlX + breezeX) * damp;
        double vy = (velocityY[i] + curlY + liftY) * damp;

        final double curVel = math.sqrt(vx * vx + vy * vy);
        if (curVel > maxVelocity && curVel > 0.0001) {
          final double scale = maxVelocity / curVel;
          vx *= scale;
          vy *= scale;
        }

        velocityX[i] = vx;
        velocityY[i] = vy;

        x[i] += vx * dt * 24.0;
        y[i] += vy * dt * 18.0;

        final double nextOp = opacity[i] - dt * durationBasedFadeRate;
        opacity[i] = nextOp > 0.0 ? nextOp : 0.0;
      }

      final double initA = originalAlpha[i] > 0.01 ? originalAlpha[i] : 0.01;
      final double lifeRatio = (opacity[i] / initA).clamp(0.0, 1.0);
      radius[i] =
          0.35 + (baseRadius[i] - 0.35) * math.pow(lifeRatio, 0.72).toDouble();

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
/// full-screen `OverlayEntry` and dissolves it into fine, shrinking airborne
/// dust particles from left to right.
///
/// Returns right after mounting the overlay so the caller can immediately close
/// the sheet or delete the row without blocking user interaction.
Future<void> triggerVapourDissolve(
  BuildContext context,
  GlobalKey boundaryKey, {
  Duration duration = const Duration(milliseconds: 560),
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

    final Future<ui.Image?> spriteFuture =
        _SoftDustSpriteCache._ensureDustSprite();

    snapshot = await ro
        .toImage(pixelRatio: 1.0)
        .timeout(const Duration(milliseconds: 350));
    final ByteData? byteData = await snapshot
        .toByteData(format: ui.ImageByteFormat.rawRgba)
        .timeout(const Duration(milliseconds: 350));
    if (byteData == null) return;

    final ui.Image? dustSprite = await spriteFuture;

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
          dustSprite: dustSprite,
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

  const int maxParticles = 8500;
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
  final ui.Image? dustSprite;
  final VoidCallback onDone;

  const _VapourDissolveOverlay({
    required this.simulation,
    required this.dustSprite,
    required this.onDone,
  });

  @override
  State<_VapourDissolveOverlay> createState() => _VapourDissolveOverlayState();
}

class _VapourDissolveOverlayState extends State<_VapourDissolveOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final Float32List _rstTransforms;
  late final Float32List _rects;
  late final Int32List _colors;
  Duration? _lastElapsed;
  int _frame = 0;
  Timer? _safetyTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    final int n = widget.simulation.count;
    _rstTransforms = Float32List(n * 4);
    _rects = Float32List(n * 4);
    _colors = Int32List(n);
    const double spriteDim = _kDustSpriteSize * 1.0;
    for (int i = 0; i < n; i++) {
      final int j = i * 4;
      _rects[j] = 0.0;
      _rects[j + 1] = 0.0;
      _rects[j + 2] = spriteDim;
      _rects[j + 3] = spriteDim;
    }

    _ticker = createTicker(_onTick)..start();
    _safetyTimer = Timer(const Duration(milliseconds: 1600), _finish);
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
          dustSprite: widget.dustSprite,
          rstTransforms: _rstTransforms,
          rects: _rects,
          colors: _colors,
          frame: _frame,
        ),
      ),
    );
  }
}

class _VapourParticlePainter extends CustomPainter {
  final VapourParticleSimulation simulation;
  final ui.Image? dustSprite;
  final Float32List rstTransforms;
  final Float32List rects;
  final Int32List colors;
  final int frame;

  _VapourParticlePainter({
    required this.simulation,
    required this.dustSprite,
    required this.rstTransforms,
    required this.rects,
    required this.colors,
    required this.frame,
  });

  final Paint _atlasPaint = Paint()
    ..filterQuality = FilterQuality.low
    ..isAntiAlias = true;
  final Paint _paint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = simulation.count;
    final Float32List xs = simulation.x;
    final Float32List ys = simulation.y;
    final Float32List ops = simulation.opacity;
    final Float32List radii = simulation.radius;
    final Uint8List rs = simulation.r;
    final Uint8List gs = simulation.g;
    final Uint8List bs = simulation.b;

    final ui.Image? sprite = dustSprite;
    if (sprite != null) {
      const double invSpriteSize = 1.0 / _kDustSpriteSize;
      int active = 0;
      for (int i = 0; i < n; i++) {
        final double op = ops[i];
        if (op <= 0.01) continue;
        final double rad = radii[i];
        if (rad <= 0.05) continue;

        final int alpha = (op * 255.0).round().clamp(0, 255);
        final int j = active * 4;
        final double scale = (rad * 2.0) * invSpriteSize;
        rstTransforms[j] = scale;
        rstTransforms[j + 1] = 0.0;
        rstTransforms[j + 2] = xs[i] - rad;
        rstTransforms[j + 3] = ys[i] - rad;
        colors[active] = (alpha << 24) | (rs[i] << 16) | (gs[i] << 8) | bs[i];
        active++;
      }

      if (active > 0) {
        canvas.drawRawAtlas(
          sprite,
          Float32List.sublistView(rstTransforms, 0, active * 4),
          Float32List.sublistView(rects, 0, active * 4),
          Int32List.sublistView(colors, 0, active),
          BlendMode.modulate,
          null,
          _atlasPaint,
        );
      }
      return;
    }

    for (int i = 0; i < n; i++) {
      final double op = ops[i];
      if (op <= 0.01) continue;
      final double rad = radii[i];
      if (rad <= 0.05) continue;
      final int alpha = (op * 255.0).round().clamp(0, 255);
      _paint.color = Color.fromARGB(alpha, rs[i], gs[i], bs[i]);
      canvas.drawCircle(Offset(xs[i], ys[i]), rad, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VapourParticlePainter oldDelegate) {
    return oldDelegate.frame != frame;
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'pocket_glass_shader_background.dart';

/// Visual presets mirroring Libraries.dev `img-fx` `ImageGeneration`.
enum ImageGenerationPreset {
  pixelsOrganic,
  pixelsMechanic,
  sweepGradient,
}

extension ImageGenerationPresetX on ImageGenerationPreset {
  double get shaderIndex {
    switch (this) {
      case ImageGenerationPreset.pixelsOrganic:
        return 0.0;
      case ImageGenerationPreset.pixelsMechanic:
        return 1.0;
      case ImageGenerationPreset.sweepGradient:
        return 2.0;
    }
  }
}

/// Phase lifecycle for the **reversed** EZWallet OCR flow:
/// `photo` (crisp captured photo)
///   -> `generating` (dissolves INTO churning pixel-mosaic shader while AI works)
///   -> `revealing` (mosaic settles & cross-dissolves into recognized transaction UI)
///   -> `done` (final recognized transaction card shown cleanly)
enum ImageGenerationPhase {
  photo,
  generating,
  revealing,
  done,
}

class _ImageGenerationShaderLoader {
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
          'shaders/image_generation.frag',
        );
        _program = program;
        return program;
      } catch (e) {
        _failed = true;
        if (kDebugMode) {
          debugPrint('[ImageGenerationEffect] Shader fallback active: $e');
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

/// Reversed Flutter port of Libraries.dev `img-fx` `ImageGeneration`:
/// starts from the crisp captured photo, dissolves INTO a churning pixel-mosaic
/// shader while AI/OCR analyzes the bill, and then resolves cleanly into
/// [revealedChild] (the recognized transaction summary card).
class ImageGenerationEffect extends StatefulWidget {
  final ImageGenerationPhase phase;
  final ImageGenerationPreset preset;
  final String? imagePath;
  final Uint8List? imageBytes;
  final Widget? revealedChild;
  final double pixelScale;
  final BorderRadius borderRadius;
  final List<Color>? palette;
  final String? statusText;
  final String? subStatusText;
  final VoidCallback? onRevealComplete;
  final bool? reducedMotion;

  const ImageGenerationEffect({
    super.key,
    required this.phase,
    this.preset = ImageGenerationPreset.pixelsOrganic,
    this.imagePath,
    this.imageBytes,
    this.revealedChild,
    this.pixelScale = 18.0,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.palette,
    this.statusText,
    this.subStatusText,
    this.onRevealComplete,
    this.reducedMotion,
  });

  @override
  State<ImageGenerationEffect> createState() => _ImageGenerationEffectState();
}

class _ImageGenerationEffectState extends State<ImageGenerationEffect>
    with TickerProviderStateMixin {
  late final AnimationController _timeController;
  late final AnimationController _dissolveController;
  late final AnimationController _revealController;

  ui.Image? _decodedImage;
  ui.FragmentProgram? _program;
  bool _loadingImage = false;
  bool _didInitPhase = false;
  double _lastTimeValue = 0.0;
  double _monotonicElapsedSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    _timeController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_onTimeTick)..repeat();

    _dissolveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: widget.phase == ImageGenerationPhase.generating ? 1.0 : 0.0,
    );

    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      value: widget.phase == ImageGenerationPhase.done ? 1.0 : 0.0,
    );
    _revealController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onRevealComplete?.call();
      }
    });

    _program = _ImageGenerationShaderLoader.cached;
    unawaited(_ImageGenerationShaderLoader.load().then((p) {
      if (mounted && p != null && _program == null) {
        setState(() => _program = p);
      }
    }));
    unawaited(_loadPhotoImage());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitPhase) {
      _didInitPhase = true;
      _syncPhase(initial: true);
    }
  }

  @override
  void didUpdateWidget(covariant ImageGenerationEffect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.imageBytes != widget.imageBytes) {
      unawaited(_loadPhotoImage());
    }
    if (oldWidget.phase != widget.phase) {
      _syncPhase(initial: false);
    }
  }

  bool get _reduceMotion {
    if (widget.reducedMotion != null) return widget.reducedMotion!;
    return MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  }

  void _syncPhase({required bool initial}) {
    if (_reduceMotion) {
      switch (widget.phase) {
        case ImageGenerationPhase.photo:
          _dissolveController.value = 0.0;
          _revealController.value = 0.0;
          break;
        case ImageGenerationPhase.generating:
          _dissolveController.value = 0.65;
          _revealController.value = 0.0;
          break;
        case ImageGenerationPhase.revealing:
        case ImageGenerationPhase.done:
          _dissolveController.value = 1.0;
          _revealController.value = 1.0;
          if (!initial) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onRevealComplete?.call();
            });
          }
          break;
      }
      return;
    }

    switch (widget.phase) {
      case ImageGenerationPhase.photo:
        _revealController.value = 0.0;
        _dissolveController.value = 0.0;
        break;
      case ImageGenerationPhase.generating:
        _revealController.value = 0.0;
        if (!_timeController.isAnimating) _timeController.repeat();
        _dissolveController.forward(from: initial ? 0.0 : _dissolveController.value);
        break;
      case ImageGenerationPhase.revealing:
        if (_dissolveController.value < 0.7) {
          _dissolveController.value = 1.0;
        }
        _revealController.forward(from: 0.0);
        break;
      case ImageGenerationPhase.done:
        _dissolveController.value = 1.0;
        _revealController.value = 1.0;
        break;
    }
  }

  Future<void> _loadPhotoImage() async {
    if (_loadingImage) return;
    _loadingImage = true;
    try {
      Uint8List? bytes = widget.imageBytes;
      if (bytes == null && !kIsWeb && (widget.imagePath ?? '').isNotEmpty) {
        final file = File(widget.imagePath!);
        if (await file.exists()) {
          bytes = await file.readAsBytes();
        }
      }
      if (bytes == null || bytes.isEmpty) return;

      // Downscale decode to <= 960px wide so shader sampling stays silky smooth.
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 960,
      );
      final frame = await codec.getNextFrame();
      final nextImg = frame.image;
      if (!mounted) {
        nextImg.dispose();
        return;
      }
      setState(() {
        _decodedImage?.dispose();
        _decodedImage = nextImg;
      });
    } catch (_) {
      // Safe no-op; fallback painter renders smoothly without crashing.
    } finally {
      _loadingImage = false;
    }
  }

  void _onTimeTick() {
    final double current = _timeController.value;
    double delta = current - _lastTimeValue;
    if (delta < 0.0) delta += 1.0; // wrapped around repeat boundary
    _lastTimeValue = current;
    _monotonicElapsedSeconds += delta * 12.0;
  }

  @override
  void dispose() {
    _timeController.removeListener(_onTimeTick);
    _timeController.dispose();
    _dissolveController.dispose();
    _revealController.dispose();
    _decodedImage?.dispose();
    super.dispose();
  }

  List<Color> _effectivePalette(BuildContext context) {
    final provided = widget.palette;
    if (provided != null && provided.length >= 3) return provided;
    return const [
      Color(0xFF0EA5E9), // sky-500
      Color(0xFF6366F1), // indigo-500
      Color(0xFF10B981), // emerald-500
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = _effectivePalette(context);
    final bool usePocketGlassShader = isPocketGlassActive();
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool reducedMotion = _reduceMotion;

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _timeController,
          _dissolveController,
          _revealController,
        ]),
        builder: (context, _) {
          final dissolveT = Curves.easeInOutCubic.transform(
            _dissolveController.value,
          );
          final revealT = Curves.easeOutCubic.transform(
            _revealController.value,
          );
          final showMosaic = revealT < 0.999;
          final showOverlayStatus =
              widget.phase == ImageGenerationPhase.generating &&
                  (widget.statusText ?? '').isNotEmpty;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Layer 1: Pocket Glass Shader Animation (no center text) OR
              // default pixel-mosaic shader for other themes.
              if (showMosaic && usePocketGlassShader) ...[
                if (_decodedImage != null && dissolveT < 0.999)
                  Opacity(
                    opacity: ((1.0 - dissolveT) * (1.0 - revealT))
                        .clamp(0.0, 1.0),
                    child: RawImage(
                      image: _decodedImage,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                Opacity(
                  opacity: (_decodedImage != null
                          ? dissolveT * (1.0 - revealT)
                          : (1.0 - revealT))
                      .clamp(0.0, 1.0),
                  child: PocketGlassShaderBackground(
                    isDark: isDark,
                    elapsedSeconds: _monotonicElapsedSeconds,
                    reducedMotion: reducedMotion,
                  ),
                ),
              ] else if (showMosaic)
                Opacity(
                  opacity: (1.0 - revealT).clamp(0.0, 1.0),
                  child: _decodedImage != null && _program != null
                      ? CustomPaint(
                          painter: _ImageGenerationShaderPainter(
                            program: _program!,
                            photo: _decodedImage!,
                            timeSeconds: _timeController.value * 12.0,
                            progress: dissolveT,
                            preset: widget.preset,
                            pixelScale: widget.pixelScale,
                            colorA: colors[0],
                            colorB: colors[1],
                            colorC: colors[2],
                          ),
                        )
                      : CustomPaint(
                          painter: _ImageGenerationFallbackPainter(
                            photo: _decodedImage,
                            timeSeconds: _timeController.value * 12.0,
                            progress: dissolveT,
                            preset: widget.preset,
                            pixelScale: widget.pixelScale,
                            colorA: colors[0],
                            colorB: colors[1],
                            colorC: colors[2],
                          ),
                        ),
                ),

              // Layer 2: Status glass pill hovering above churning mosaic while AI runs.
              if (showOverlayStatus)
                Align(
                  alignment: Alignment.center,
                  child: IgnorePointer(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1120).withOpacity(0.76),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: colors[0].withOpacity(0.45),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors[1].withOpacity(0.28),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    colors[2],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  widget.statusText!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if ((widget.subStatusText ?? '').isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              widget.subStatusText!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.72),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              // Layer 3: Recognized transaction result card emerging cleanly as mosaic ends.
              if (widget.revealedChild != null && revealT > 0.001)
                Opacity(
                  opacity: revealT.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.94 + (0.06 * revealT),
                    child: widget.revealedChild!,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ImageGenerationShaderPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final ui.Image photo;
  final double timeSeconds;
  final double progress;
  final ImageGenerationPreset preset;
  final double pixelScale;
  final Color colorA;
  final Color colorB;
  final Color colorC;

  const _ImageGenerationShaderPainter({
    required this.program,
    required this.photo,
    required this.timeSeconds,
    required this.progress,
    required this.preset,
    required this.pixelScale,
    required this.colorA,
    required this.colorB,
    required this.colorC,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = program.fragmentShader();
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, timeSeconds)
      ..setFloat(3, progress)
      ..setFloat(4, preset.shaderIndex)
      ..setFloat(5, pixelScale)
      ..setFloat(6, colorA.red / 255.0)
      ..setFloat(7, colorA.green / 255.0)
      ..setFloat(8, colorA.blue / 255.0)
      ..setFloat(9, colorB.red / 255.0)
      ..setFloat(10, colorB.green / 255.0)
      ..setFloat(11, colorB.blue / 255.0)
      ..setFloat(12, colorC.red / 255.0)
      ..setFloat(13, colorC.green / 255.0)
      ..setFloat(14, colorC.blue / 255.0)
      ..setImageSampler(0, photo);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _ImageGenerationShaderPainter oldDelegate) =>
      oldDelegate.timeSeconds != timeSeconds ||
      oldDelegate.progress != progress ||
      oldDelegate.preset != preset ||
      oldDelegate.pixelScale != pixelScale ||
      oldDelegate.photo != photo ||
      oldDelegate.colorA != colorA ||
      oldDelegate.colorB != colorB ||
      oldDelegate.colorC != colorC;
}

/// CPU Canvas fallback matching the organic pixel-mosaic generating visual when
/// FragmentProgram shaders are unavailable (e.g. widget tests, software Skia).
class _ImageGenerationFallbackPainter extends CustomPainter {
  final ui.Image? photo;
  final double timeSeconds;
  final double progress;
  final ImageGenerationPreset preset;
  final double pixelScale;
  final Color colorA;
  final Color colorB;
  final Color colorC;

  const _ImageGenerationFallbackPainter({
    required this.photo,
    required this.timeSeconds,
    required this.progress,
    required this.preset,
    required this.pixelScale,
    required this.colorA,
    required this.colorB,
    required this.colorC,
  });

  double _hash(int x, int y) {
    final n = math.sin(x * 127.1 + y * 311.7) * 43758.5453123;
    return n - n.floorToDouble();
  }

  Color _palette(double t) {
    final c = t.clamp(0.0, 1.0);
    if (c < 0.5) {
      return Color.lerp(colorA, colorB, c * 2.0)!;
    }
    return Color.lerp(colorB, colorC, (c - 0.5) * 2.0)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0A0F1E);
    canvas.drawRect(Offset.zero & size, bgPaint);

    if (photo != null) {
      final src = Rect.fromLTWH(
        0,
        0,
        photo!.width.toDouble(),
        photo!.height.toDouble(),
      );
      final dst = _applyCover(src.size, size);
      canvas.drawImageRect(photo!, src, dst, Paint());
    }

    if (progress <= 0.005) return;

    final cell = math.max(pixelScale, 10.0);
    final cols = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    final paint = Paint()..style = PaintingStyle.fill;

    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final seed = _hash(x, y);
        final wave = preset == ImageGenerationPreset.pixelsMechanic
            ? (1.0 - y / math.max(rows, 1)) * 0.55 + seed * 0.45
            : seed * 0.6 +
                0.4 *
                    (0.5 +
                        0.5 *
                            math.sin(
                              x * 0.45 + y * 0.32 + timeSeconds * 1.6,
                            ));
        if (progress * 1.25 < wave) continue;

        final pulse =
            0.5 + 0.5 * math.sin(timeSeconds * 3.5 + seed * 19.0 + x * 0.2);
        final tint = _palette((wave + timeSeconds * 0.12 + seed * 0.3) % 1.0);
        paint.color = tint.withOpacity((0.28 + 0.58 * pulse) * progress);

        final inset = preset == ImageGenerationPreset.sweepGradient ? 0.0 : 1.0;
        canvas.drawRect(
          Rect.fromLTWH(
            x * cell + inset,
            y * cell + inset,
            math.max(1.0, cell - inset * 2),
            math.max(1.0, cell - inset * 2),
          ),
          paint,
        );
      }
    }
  }

  Rect _applyCover(Size src, Size dst) {
    final srcRatio = src.width / math.max(src.height, 1.0);
    final dstRatio = dst.width / math.max(dst.height, 1.0);
    double w, h;
    if (srcRatio > dstRatio) {
      h = dst.height;
      w = h * srcRatio;
    } else {
      w = dst.width;
      h = w / srcRatio;
    }
    return Rect.fromCenter(
      center: Offset(dst.width / 2, dst.height / 2),
      width: w,
      height: h,
    );
  }

  @override
  bool shouldRepaint(covariant _ImageGenerationFallbackPainter oldDelegate) =>
      oldDelegate.timeSeconds != timeSeconds ||
      oldDelegate.progress != progress ||
      oldDelegate.preset != preset ||
      oldDelegate.photo != photo;
}

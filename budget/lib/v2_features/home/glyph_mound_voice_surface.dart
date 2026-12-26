import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

// Character tiers by mound density level, densest last.
const String _kTierFaint = ".,:;~-=+'";
const String _kTierLow = '()/|1?ijltfrxvnuczj';
const String _kTierMid = 'JUYXCLQ0Zmwqpdbkhao';
const String _kTierHigh = '*#%&8\$BMW@';

double _hn(double a, double b, double c) {
  final double s =
      math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453;
  return s - s.floorToDouble();
}

double _clamp01(double v) => v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v);

double _smooth(double v) {
  final double x = _clamp01(v);
  return x * x * (3.0 - 2.0 * x);
}

String _pickChar(double v, math.Random rng) {
  final String tier = v < 0.12
      ? _kTierFaint
      : (v < 0.38 ? _kTierLow : (v < 0.62 ? _kTierMid : _kTierHigh));
  return tier[rng.nextInt(tier.length)];
}

class _Particle {
  final int word;
  final double born;
  final double dur;
  final double x0;
  final double y0;
  final double cx;
  final double cy;
  final double x1;
  final double y1;
  final double size;

  const _Particle({
    required this.word,
    required this.born,
    required this.dur,
    required this.x0,
    required this.y0,
    required this.cx,
    required this.cy,
    required this.x1,
    required this.y1,
    required this.size,
  });
}

class _WordEntry {
  final String text;
  final GlobalKey key;
  final double born;
  bool spawned;

  _WordEntry({
    required this.text,
    required this.key,
    required this.born,
    this.spawned = false,
  });
}

class _GlyphEngine {
  double clock = 0.0;
  double smoothedAmp = 0.0;
  double lastAmbientAt = -1.0;
  double? wordsStartedAt;
  double width = 0.0;
  double height = 0.0;
  double centerFrac = 0.50;
  double textLeftInset = 18.0;
  bool compact = false;
  bool reduced = false;
  final List<_Particle> particles = <_Particle>[];
  List<String> chars = <String>[];
  final math.Random rng = math.Random();
  double env = 0.0;

  double moundCentre(double t, double w, bool still) {
    if (still) return w * centerFrac;
    return w *
        (centerFrac +
            0.035 * math.sin(t * 0.9) +
            0.02 * math.sin(t * 2.3 + 1.0));
  }

  /// Exact sand-pile shape (triangle + Gaussian + wandering secondary & third humps)
  /// scaled dynamically by smoothed real microphone amplitude.
  double shape(double x, double t, double w, bool still) {
    final double c = moundCentre(t, w, still);
    final double safeW = math.max(1.0, w);
    final double dx = (x - c).abs() / (safeW * 0.33);
    final double tri = dx < 1.0 ? math.pow(1.0 - dx, 1.15).toDouble() : 0.0;
    final double gTerm = (x - c) / (safeW * 0.15);
    final double gau = math.exp(-(gTerm * gTerm));
    final double so = still
        ? safeW * 0.08
        : safeW * 0.10 * math.sin(t * 1.3 + 1.0);
    final double sTerm = (x - c - so) / (safeW * 0.06);
    final double sec = 0.3 * math.exp(-(sTerm * sTerm));
    final double so2 = still
        ? -safeW * 0.12
        : -safeW * 0.14 * math.sin(t * 0.7 + 2.0);
    final double tTerm = (x - c - so2) / (safeW * 0.05);
    final double third = still
        ? 0.0
        : 0.22 *
            math.max(0.0, math.sin(t * 1.9)) *
            math.exp(-(tTerm * tTerm));
    final double organic = 0.58 +
        0.18 *
            (0.5 + 0.5 * math.sin(t * 8.3)) *
            (0.5 + 0.5 * math.sin(t * 2.9 + 1.0)) +
        0.06 * math.sin(t * 11.3 + x * 0.035);
    final double ampBoost = 0.55 + 0.85 * smoothedAmp;
    final double loud =
        still ? 0.9 : (organic * ampBoost).clamp(0.32, 1.35);
    return ((0.6 * tri + 0.4 * gau + sec + third) / 1.05) * loud;
  }
}

/// Port of the 21st.dev **Glyph Mound Voice Input** (`variant: "glyph"`)
/// animation adapted for live microphone amplitude, real Silero VAD partial
/// transcripts, reduced motion, and both dark & light EZWallet themes.
class GlyphMoundVoiceSurface extends StatefulWidget {
  final ValueListenable<double> amplitude;
  final ValueListenable<String> partialTranscript;
  final Duration elapsed;
  final String listeningLabel;
  final double textLeftInset;
  final double textRightInset;
  final double timerRightInset;
  final double moundCenterXFraction;
  final bool showTimer;

  const GlyphMoundVoiceSurface({
    super.key,
    required this.amplitude,
    required this.partialTranscript,
    required this.elapsed,
    this.listeningLabel = 'Đang nghe…',
    this.textLeftInset = 18.0,
    this.textRightInset = 82.0,
    this.timerRightInset = 18.0,
    this.moundCenterXFraction = 0.50,
    this.showTimer = true,
  });

  @override
  State<GlyphMoundVoiceSurface> createState() => _GlyphMoundVoiceSurfaceState();
}

class _GlyphMoundVoiceSurfaceState extends State<GlyphMoundVoiceSurface>
    with SingleTickerProviderStateMixin {
  final GlobalKey _surfaceKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  final _GlyphEngine _engine = _GlyphEngine();
  final ValueNotifier<int> _repaintTick = ValueNotifier<int>(0);
  final List<_WordEntry> _words = <_WordEntry>[];
  final Map<int, TextPainter> _glyphCache = <int, TextPainter>{};

  late final Ticker _ticker;
  Duration? _lastTick;
  bool _spawnMeasureScheduled = false;

  static const int _kMaxParticles = 110;
  static const double _kFlightDur = 0.26;
  static const double _kResolveDur = 0.24;
  static const int _kMaxCacheEntries = 512;

  @override
  void initState() {
    super.initState();
    _engine.centerFrac = widget.moundCenterXFraction;
    _engine.textLeftInset = widget.textLeftInset;
    _syncWordsFromTranscript(widget.partialTranscript.value, rebuild: false);
    widget.partialTranscript.addListener(_onTranscriptChanged);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _engine.reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(covariant GlyphMoundVoiceSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _engine.centerFrac = widget.moundCenterXFraction;
    _engine.textLeftInset = widget.textLeftInset;
    if (oldWidget.partialTranscript != widget.partialTranscript) {
      oldWidget.partialTranscript.removeListener(_onTranscriptChanged);
      widget.partialTranscript.addListener(_onTranscriptChanged);
      _syncWordsFromTranscript(widget.partialTranscript.value, rebuild: true);
    }
  }

  @override
  void dispose() {
    widget.partialTranscript.removeListener(_onTranscriptChanged);
    _ticker.dispose();
    _scrollController.dispose();
    _repaintTick.dispose();
    _disposeGlyphCache();
    super.dispose();
  }

  void _disposeGlyphCache() {
    for (final TextPainter tp in _glyphCache.values) {
      tp.dispose();
    }
    _glyphCache.clear();
  }

  void _onTranscriptChanged() {
    if (!mounted) return;
    _syncWordsFromTranscript(widget.partialTranscript.value, rebuild: true);
  }

  void _syncWordsFromTranscript(String raw, {required bool rebuild}) {
    final List<String> tokens = raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((String w) => w.isNotEmpty)
        .toList(growable: false);

    final int oldLen = _words.length;
    int common = 0;
    final int minLen = math.min(oldLen, tokens.length);
    while (common < minLen && _words[common].text == tokens[common]) {
      common++;
    }

    final bool changed = common != oldLen || common != tokens.length;
    if (!changed) return;

    if (common < oldLen) {
      _words.removeRange(common, oldLen);
    }

    int staggerIdx = 0;
    for (int i = common; i < tokens.length; i++) {
      final bool isInPlaceRefinement = i < oldLen;
      if (isInPlaceRefinement) {
        // Refined trailing word from rolling decode updates crisply in-place
        // without re-blurring or firing another particle burst.
        _words.add(
          _WordEntry(
            text: tokens[i],
            key: GlobalKey(),
            born: _engine.clock - _kFlightDur,
            spawned: true,
          ),
        );
      } else {
        final double stagger =
            _engine.reduced ? 0.0 : math.min(0.18, staggerIdx * 0.045);
        _words.add(
          _WordEntry(
            text: tokens[i],
            key: GlobalKey(),
            born: _engine.clock + stagger,
            spawned: _engine.reduced,
          ),
        );
        staggerIdx++;
      }
    }

    if (_words.isNotEmpty && _engine.wordsStartedAt == null) {
      _engine.wordsStartedAt = _engine.clock;
    } else if (_words.isEmpty) {
      _engine.wordsStartedAt = null;
    }

    if (rebuild && mounted) {
      setState(() {});
      _scheduleSpawnMeasure();
      _scrollToBottom();
    } else if (_words.isNotEmpty && !_engine.reduced) {
      _scheduleSpawnMeasure();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final double maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll > 0) {
        if (_engine.reduced) {
          _scrollController.jumpTo(maxScroll);
        } else {
          _scrollController.animateTo(
            maxScroll,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      }
    });
  }

  void _scheduleSpawnMeasure() {
    if (_spawnMeasureScheduled || _engine.reduced) return;
    _spawnMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _spawnMeasureScheduled = false;
      if (!mounted || _engine.reduced) return;
      final RenderObject? cardObj =
          _surfaceKey.currentContext?.findRenderObject();
      if (cardObj is! RenderBox || !cardObj.hasSize) return;

      final double w = cardObj.size.width;
      final double h = cardObj.size.height;
      if (w <= 0 || h <= 0) return;
      final double maxMoundH = (h * 0.46).clamp(18.0, 62.0);
      final double base = h - 5.0;
      final double t = _engine.clock;
      final double env = _engine.env;
      final double c = _engine.moundCentre(t, w, false);

      for (int i = 0; i < _words.length; i++) {
        final _WordEntry entry = _words[i];
        if (entry.spawned) continue;
        final RenderObject? wordObj =
            entry.key.currentContext?.findRenderObject();
        if (wordObj is! RenderBox || !wordObj.hasSize) continue;
        final Offset topLeft =
            wordObj.localToGlobal(Offset.zero, ancestor: cardObj);
        final Size ws = wordObj.size;
        final double tx = topLeft.dx;
        final double ty = topLeft.dy + ws.height / 2.0;

        entry.spawned = true;
        final int avail = _kMaxParticles - _engine.particles.length;
        if (avail <= 0) continue;
        final int n = math.min(
          avail,
          math.min(24, 12 + entry.text.length * 2),
        );
        for (int k = 0; k < n; k++) {
          final double sx =
              c + (_engine.rng.nextDouble() - 0.5) * w * 0.13;
          final double sy =
              base - env * maxMoundH * _engine.shape(sx, t, w, false) + 4.0;
          final double x1 = tx + _engine.rng.nextDouble() * ws.width;
          final double y1 =
              ty + (_engine.rng.nextDouble() - 0.5) * ws.height * 0.7;
          _engine.particles.add(
            _Particle(
              word: i,
              born: entry.born + _engine.rng.nextDouble() * 0.24,
              dur: 0.40 + _engine.rng.nextDouble() * 0.20,
              x0: sx,
              y0: sy,
              cx: (sx + x1) / 2.0 +
                  (_engine.rng.nextDouble() - 0.3) * 46.0,
              cy: math.min(sy, y1) -
                  6.0 -
                  _engine.rng.nextDouble() * 24.0,
              x1: x1,
              y1: y1,
              size: 1.5 + _engine.rng.nextDouble() * 1.1,
            ),
          );
        }
      }
    });
  }

  void _onTick(Duration elapsed) {
    final Duration prev = _lastTick ?? elapsed;
    _lastTick = elapsed;
    final double dt =
        ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);

    _engine.clock += dt;
    final double rawAmp = widget.amplitude.value.clamp(0.0, 1.0);
    _engine.smoothedAmp +=
        (rawAmp - _engine.smoothedAmp) * math.min(1.0, dt * 14.0);
    _engine.env = _engine.reduced
        ? 1.0
        : _smooth((_engine.clock - 0.04) / 0.85);

    // Emit ambient speech spark streaks while speaking loudly before/between
    // Silero VAD partial transcript updates.
    if (!_engine.reduced && _engine.width > 0 && _engine.height > 0) {
      final double interval =
          (0.14 - 0.08 * _engine.smoothedAmp).clamp(0.05, 0.14);
      if (_engine.smoothedAmp > 0.10 &&
          (_engine.clock - _engine.lastAmbientAt) >= interval &&
          _engine.particles.length < 105) {
        _engine.lastAmbientAt = _engine.clock;
        final double w = _engine.width;
        final double h = _engine.height;
        final double maxMoundH = (h * 0.46).clamp(18.0, 62.0);
        final double base = h - 5.0;
        final double t = _engine.clock;
        final double c = _engine.moundCentre(t, w, false);
        final int count = 2 + _engine.rng.nextInt(2);
        final double targetMaxSpan = math.min(w * 0.52, 160.0);
        final double targetBaseY = _engine.compact ? 10.0 : 18.0;
        final double targetSpanY = _engine.compact ? 12.0 : 26.0;

        for (int k = 0; k < count && _engine.particles.length < _kMaxParticles; k++) {
          final double sx =
              c + (_engine.rng.nextDouble() - 0.5) * w * 0.15;
          final double sy = base -
              _engine.env * maxMoundH * _engine.shape(sx, t, w, false) +
              3.0;
          final double x1 =
              _engine.textLeftInset + _engine.rng.nextDouble() * targetMaxSpan;
          final double y1 =
              targetBaseY + _engine.rng.nextDouble() * targetSpanY;
          _engine.particles.add(
            _Particle(
              word: -1,
              born: t + _engine.rng.nextDouble() * 0.06,
              dur: 0.42 + _engine.rng.nextDouble() * 0.22,
              x0: sx,
              y0: sy,
              cx: (sx + x1) / 2.0 +
                  (_engine.rng.nextDouble() - 0.35) * 44.0,
              cy: math.min(sy, y1) -
                  4.0 -
                  _engine.rng.nextDouble() * 20.0,
              x1: x1,
              y1: y1,
              size: 1.4 + _engine.rng.nextDouble() * 0.9,
            ),
          );
        }
      }

      // Prune expired particles.
      final double tNow = _engine.clock;
      _engine.particles.removeWhere((_Particle p) {
        final double age = tNow - p.born;
        return age >= 0.0 && (age / p.dur) > 1.45;
      });
    } else if (_engine.reduced && _engine.particles.isNotEmpty) {
      _engine.particles.clear();
    }

    _repaintTick.value++;
  }

  String _formatTimer(Duration d) {
    final int totalSecs = d.inSeconds.clamp(0, 3599);
    final int mins = totalSecs ~/ 60;
    final int secs = totalSecs % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  TextPainter _getCachedGlyph(
    String ch,
    int alphaBucket,
    bool isDark,
    double fontSize,
  ) {
    final int fsKey = (fontSize * 10).round();
    final int key = (ch.codeUnitAt(0) << 16) |
        ((alphaBucket & 0xF) << 12) |
        ((isDark ? 1 : 0) << 11) |
        (fsKey & 0x7FF);
    final TextPainter? existing = _glyphCache[key];
    if (existing != null) return existing;

    if (_glyphCache.length >= _kMaxCacheEntries) {
      _disposeGlyphCache();
    }

    final double alpha = ((alphaBucket + 1) / 8.0).clamp(0.125, 1.0);
    final Color baseColor = isDark
        ? const Color(0xFFF4F4F4)
        : const Color(0xFF0B0B0B);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          height: 1.0,
          color: baseColor.withOpacity(alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    _glyphCache[key] = tp;
    return tp;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color fg =
        isDark ? const Color(0xFFF4F4F4) : const Color(0xFF0B0B0B);
    final Color muted =
        isDark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final Color textColor = fg.withOpacity(0.92);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compact =
            constraints.hasBoundedHeight && constraints.maxHeight < 80.0;
        _engine.compact = compact;
        final double topInset = compact ? 8.0 : 14.0;
        final double textMaxH = compact
            ? math.max(18.0, constraints.maxHeight - 24.0)
            : (constraints.hasBoundedHeight
                ? (constraints.maxHeight - 56.0).clamp(24.0, 72.0)
                : 72.0);
        final double fontSize = compact ? 12.5 : 14.0;
        final double lineHeight = compact ? 1.25 : 1.38;

        return Stack(
          key: _surfaceKey,
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            // Glyph mound + flying particle streaks + blur glow layer
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _GlyphMoundPainter(
                      engine: _engine,
                      repaint: _repaintTick,
                      isDark: isDark,
                      compact: compact,
                      glyphLookup: _getCachedGlyph,
                    ),
                  ),
                ),
              ),
            ),

            // Top-left live transcript & listening label
            Positioned(
              left: widget.textLeftInset,
              top: topInset,
              right: widget.textRightInset,
              child: AnimatedBuilder(
                animation: _repaintTick,
                builder: (BuildContext context, _) {
                  final double listenOp = _words.isEmpty
                      ? 1.0
                      : (_engine.wordsStartedAt == null
                          ? 0.0
                          : 1.0 -
                              _smooth((_engine.clock -
                                      _engine.wordsStartedAt!) /
                                  0.22));
                  return Stack(
                    children: <Widget>[
                      if (listenOp > 0.01)
                        IgnorePointer(
                          child: Opacity(
                            opacity: listenOp.clamp(0.0, 1.0),
                            child: Text(
                              widget.listeningLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: fontSize,
                                height: lineHeight,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      if (_words.isNotEmpty)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: textMaxH),
                          child: SingleChildScrollView(
                            controller: _scrollController,
                            physics: const NeverScrollableScrollPhysics(),
                            child: Wrap(
                              spacing: 4.0,
                              runSpacing: 1.5,
                              children: <Widget>[
                                for (int i = 0; i < _words.length; i++)
                                  _buildAnimatedWord(
                                    _words[i],
                                    textColor,
                                    fontSize,
                                    lineHeight,
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

            // Top-right monochrome pulsing dot + tabular timer (m:ss)
            if (widget.showTimer)
              Positioned(
                right: widget.timerRightInset,
                top: topInset,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _repaintTick,
                    builder: (BuildContext context, _) {
                      final double pulseAlpha = _engine.reduced
                          ? 1.0
                          : 0.675 +
                              0.325 *
                                  math.sin(_engine.clock *
                                      (2.0 * math.pi / 1.1));
                      return SizedBox(
                        height: fontSize * lineHeight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            Container(
                              width: 5.0,
                              height: 5.0,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: fg.withOpacity(
                                  pulseAlpha.clamp(0.35, 1.0),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5.0),
                            Text(
                              _formatTimer(widget.elapsed),
                              style: TextStyle(
                                color: muted,
                                fontSize: compact ? 10.5 : 11.5,
                                fontWeight: FontWeight.w500,
                                height: 1.0,
                                fontFeatures: const <ui.FontFeature>[
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAnimatedWord(
    _WordEntry entry,
    Color textColor,
    double fontSize,
    double lineHeight,
  ) {
    final bool reduced = _engine.reduced;
    final double land = entry.born + (reduced ? 0.0 : _kFlightDur);
    final double p =
        _clamp01((_engine.clock - land + 0.10) / _kResolveDur);
    final double op =
        reduced ? 1.0 : (p <= 0.0 ? 0.0 : 0.3 + 0.7 * _smooth(p));
    final double blur = reduced ? 0.0 : 6.5 * (1.0 - _smooth(p));

    Widget wordWidget = Text(
      entry.text,
      key: entry.key,
      style: TextStyle(
        color: textColor,
        fontSize: fontSize,
        height: lineHeight,
        fontWeight: FontWeight.w400,
      ),
    );

    if (blur > 0.1) {
      wordWidget = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: wordWidget,
      );
    }

    if (op < 0.999) {
      wordWidget = Opacity(
        opacity: op.clamp(0.0, 1.0),
        child: wordWidget,
      );
    }

    return wordWidget;
  }
}

class _GlyphMoundPainter extends CustomPainter {
  final _GlyphEngine engine;
  final bool isDark;
  final bool compact;
  final TextPainter Function(
    String ch,
    int alphaBucket,
    bool isDark,
    double fontSize,
  ) glyphLookup;

  _GlyphMoundPainter({
    required this.engine,
    required Listenable repaint,
    required this.isDark,
    required this.compact,
    required this.glyphLookup,
  }) : super(repaint: repaint);

  Offset _bezierAt(_Particle p, double u) {
    final double q = u < 0.5
        ? 4.0 * u * u * u
        : 1.0 - math.pow(-2.0 * u + 2.0, 3.0).toDouble() / 2.0;
    final double a = 1.0 - q;
    return Offset(
      a * a * p.x0 + 2.0 * a * q * p.cx + q * q * p.x1,
      a * a * p.y0 + 2.0 * a * q * p.cy + q * q * p.y1,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w <= 4.0 || h <= 4.0) return;

    engine.width = w;
    engine.height = h;

    final bool still = engine.reduced;
    final double t = engine.clock;
    final double env = engine.env;
    final Color baseFg = isDark
        ? const Color(0xFFF4F4F4)
        : const Color(0xFF0B0B0B);

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas rc = Canvas(recorder, Offset.zero & size);

    final double cw = compact ? 4.4 : 5.0;
    final double rh = compact ? 6.4 : 7.6;
    final double glyphFontSize = compact ? 6.6 : 7.8;
    final double maxMoundH = (h * 0.46).clamp(18.0, 62.0);
    final int cols = ((w - 8.0) / cw).floor().clamp(1, 140);
    final double x0 = (w - cols * cw) / 2.0;
    final int rows = (maxMoundH / rh).ceil().clamp(3, 12);
    final double base = h - 5.0;

    if (engine.chars.length != cols * rows) {
      engine.chars = List<String>.filled(cols * rows, '');
    }

    if (env > 0.005) {
      final double c = engine.moundCentre(t, w, still);
      final double flickerFrame = (t * 12.0).floorToDouble();
      final double looseFrame = (t * 9.0).floorToDouble();

      for (int ci = 0; ci < cols; ci++) {
        final double x = x0 + (ci + 0.5) * cw;
        final double hp = env * maxMoundH * engine.shape(x, t, w, still);
        final double floorRatio = (x - c) / (w * 0.33);
        final double floor = env * math.exp(-math.pow(floorRatio, 8.0).toDouble());

        for (int r = 0; r < rows; r++) {
          final double yc = r * rh + rh / 2.0;
          final double d = hp - yc;
          double lv = d > 0.0
              ? _clamp01(d / (30.0 * math.max(0.45, env)) + 0.30)
              : -1.0;
          if (r == 0 && floor > 0.2) {
            lv = math.max(lv, 0.18 + 0.30 * floor);
          }

          double alpha;
          final int idx = ci * rows + r;
          if (lv < 0.0) {
            // Loose floating characters just above the mound crest
            if (d < -14.0 || still || (x - c).abs() > w * 0.34) continue;
            final double seed =
                math.sin(idx * 12.9898 + looseFrame * 78.233) * 43758.5453;
            if ((seed - seed.floorToDouble()) > 0.10 * env) continue;
            lv = 0.05;
            alpha = 0.32 * env;
          } else {
            // 12Hz per-cell flicker so the mound reads as loose shimmering grains
            final double n = still
                ? 0.7
                : _hn(ci.toDouble(), r.toDouble(), flickerFrame);
            if (r > 0 && n < 0.10 * (1.0 - lv)) continue;
            lv = _clamp01(lv * (0.75 + 0.40 * n));
            alpha = (0.22 + 0.78 * lv) * math.min(1.0, env * 3.0);
          }

          if (engine.chars[idx].isEmpty ||
              (!still && engine.rng.nextDouble() < 0.32)) {
            engine.chars[idx] = _pickChar(lv, engine.rng);
          }

          final int bucket = (alpha * 8.0 - 0.5).round().clamp(0, 7);
          final TextPainter tp = glyphLookup(
            engine.chars[idx],
            bucket,
            isDark,
            glyphFontSize,
          );
          tp.paint(
            rc,
            Offset(x - tp.width / 2.0, (base - yc + 2.0) - tp.height / 2.0),
          );
        }
      }
    }

    // Flying particle streaks & lingering speck clouds
    if (!still && engine.particles.isNotEmpty) {
      final Paint fillPaint = Paint()..style = PaintingStyle.fill;
      final Paint streakPaint = Paint()..style = PaintingStyle.stroke;

      for (final _Particle p in engine.particles) {
        final double age = t - p.born;
        if (age < 0.0) continue;
        final double u = age / p.dur;
        if (u > 1.45) continue;

        final double fade =
            u <= 1.0 ? 1.0 : (1.0 - (u - 1.0) / 0.45).clamp(0.0, 1.0);
        final Offset head = _bezierAt(p, u > 1.0 ? 1.0 : u);
        final double jx =
            u > 1.0 ? (engine.rng.nextDouble() - 0.5) * 1.6 : 0.0;
        final double jy =
            u > 1.0 ? (engine.rng.nextDouble() - 0.5) * 1.6 : 0.0;

        if (u > 0.04 && u < 1.0) {
          final Offset tail = _bezierAt(p, math.max(0.0, u - 0.07));
          if ((head - tail).distanceSquared > 0.01) {
            streakPaint
              ..strokeWidth = p.size * 0.7
              ..shader = ui.Gradient.linear(
                tail,
                head,
                <Color>[
                  baseFg.withOpacity(0.0),
                  baseFg.withOpacity(0.40 * fade),
                ],
              );
            rc.drawLine(tail, head, streakPaint);
          }
        }

        fillPaint.color = baseFg.withOpacity(0.95 * fade);
        rc.drawRect(
          Rect.fromCenter(
            center: Offset(head.dx + jx, head.dy + jy),
            width: p.size,
            height: p.size,
          ),
          fillPaint,
        );
      }
    }

    final ui.Picture pic = recorder.endRecording();
    try {
      canvas.drawPicture(pic);
      if (!still) {
        final double glowSigma = isDark ? 2.8 : 2.2;
        final Paint glowPaint = Paint()
          ..color = Colors.white.withOpacity(isDark ? 0.68 : 0.20)
          ..blendMode = isDark ? BlendMode.plus : BlendMode.srcOver
          ..imageFilter =
              ui.ImageFilter.blur(sigmaX: glowSigma, sigmaY: glowSigma);
        canvas.saveLayer(Offset.zero & size, glowPaint);
        canvas.drawPicture(pic);
        canvas.restore();
      }
    } finally {
      pic.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _GlyphMoundPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.compact != compact ||
      oldDelegate.engine != engine;
}

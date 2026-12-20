import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../v2_core/voice/voice_model_manager.dart';
import '../../v2_core/widgets/image_generation_effect.dart';

enum VoiceBlockMode {
  downloading,
  recording,
  processing,
}

/// SwiftMemo-inspired inline voice block that smoothly morphs out of the
/// quick-add cluster during download, live recording, and AI processing.
class VoiceRecordingBlock extends StatefulWidget {
  final VoiceBlockMode mode;
  final VoiceLanguage language;
  final ValueListenable<double> amplitude;
  final ValueListenable<String> partialTranscript;
  final ValueListenable<VoiceDownloadState> downloadState;
  final Duration elapsed;
  final double cancelDragProgress; // 0.0..1.0 when sliding left to cancel
  final bool isCancelArmed;
  final VoidCallback onToggleLanguage;
  final VoidCallback onCancelDownload;
  final String? processingSubtitle;

  const VoiceRecordingBlock({
    super.key,
    required this.mode,
    required this.language,
    required this.amplitude,
    required this.partialTranscript,
    required this.downloadState,
    required this.elapsed,
    required this.cancelDragProgress,
    required this.isCancelArmed,
    required this.onToggleLanguage,
    required this.onCancelDownload,
    this.processingSubtitle,
  });

  static const Color swiftMemoRed = Color(0xFFFF2047);

  @override
  State<VoiceRecordingBlock> createState() => _VoiceRecordingBlockState();
}

class _VoiceRecordingBlockState extends State<VoiceRecordingBlock>
    with TickerProviderStateMixin {
  static const int _barCount = 26;
  final List<double> _bars = List<double>.filled(_barCount, 0.14);

  late final AnimationController _pulseController;
  late final AnimationController _waveTicker;
  int _frameCount = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _waveTicker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )
      ..addListener(_sampleAmplitude)
      ..repeat();
  }

  void _sampleAmplitude() {
    if (widget.mode != VoiceBlockMode.recording) return;
    _frameCount++;
    // Update bar heights smoothly at ~30Hz while CustomPainter renders 60/120fps
    if (_frameCount % 2 != 0) return;

    final rawAmp = widget.amplitude.value.clamp(0.0, 1.0);
    // Subtle idle breathing floor so bars feel alive even before speech starts
    final breathe =
        0.10 + 0.05 * math.sin(_frameCount * 0.14 + _bars.length * 0.3);
    final target = math.max(breathe, rawAmp);

    for (int i = 0; i < _barCount - 1; i++) {
      _bars[i] = _bars[i + 1];
    }
    _bars[_barCount - 1] = target;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveTicker.dispose();
    super.dispose();
  }

  String _formatElapsed(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final centis =
        ((d.inMilliseconds.remainder(1000)) ~/ 10).toString().padLeft(2, '0');
    return '$minutes:$seconds.$centis';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0A0A0A) : const Color(0xFFFFFFFF);
    final fg = isDark ? Colors.white : const Color(0xFF040404);
    final muted = isDark ? const Color(0xFF979797) : const Color(0xFF6B6B6B);
    final borderColor = widget.isCancelArmed
        ? VoiceRecordingBlock.swiftMemoRed.withOpacity(0.85)
        : (isDark
            ? Colors.white.withOpacity(0.16)
            : Colors.black.withOpacity(0.12));

    // Processing state uses ~116px height so ImageGenerationEffect's glass pill never overflows.
    final double targetHeight = widget.mode == VoiceBlockMode.processing
        ? 116.0
        : (widget.mode == VoiceBlockMode.recording ? 88.0 : 80.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      height: targetHeight,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: widget.isCancelArmed ? 1.5 : 1),
        boxShadow: [
          BoxShadow(
            color: widget.isCancelArmed
                ? VoiceRecordingBlock.swiftMemoRed.withOpacity(0.24)
                : Colors.black.withOpacity(isDark ? 0.45 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _buildBody(context, isDark, fg, muted),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    bool isDark,
    Color fg,
    Color muted,
  ) {
    switch (widget.mode) {
      case VoiceBlockMode.downloading:
        return _buildDownloading(context, isDark, fg, muted);
      case VoiceBlockMode.recording:
        return _buildRecording(context, isDark, fg, muted);
      case VoiceBlockMode.processing:
        return _buildProcessing(context);
    }
  }

  Widget _buildDownloading(
    BuildContext context,
    bool isDark,
    Color fg,
    Color muted,
  ) {
    return ValueListenableBuilder<VoiceDownloadState>(
      key: const ValueKey('voice_downloading'),
      valueListenable: widget.downloadState,
      builder: (context, state, _) {
        final pct = (state.progress * 100).clamp(0, 100).round();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      value: state.phase == VoiceDownloadPhase.extracting
                          ? null
                          : (state.progress > 0 ? state.progress : null),
                      color: VoiceRecordingBlock.swiftMemoRed,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      state.statusLabel.isNotEmpty
                          ? state.statusLabel
                          : 'Đang chuẩn bị model giọng nói...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (state.phase == VoiceDownloadPhase.downloading)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        '$pct%',
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: widget.onCancelDownload,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.close_rounded, size: 18, color: muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 5,
                  value: state.phase == VoiceDownloadPhase.extracting
                      ? null
                      : state.progress.clamp(0.0, 1.0),
                  backgroundColor: isDark
                      ? Colors.white.withOpacity(0.12)
                      : Colors.black.withOpacity(0.08),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    VoiceRecordingBlock.swiftMemoRed,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecording(
    BuildContext context,
    bool isDark,
    Color fg,
    Color muted,
  ) {
    final slideShift = -widget.cancelDragProgress * 18.0;

    return Padding(
      key: const ValueKey('voice_recording'),
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top row: pulsing crimson dot + tabular timer + symmetric SwiftMemo waveform + VI/EN pill
          Row(
            children: [
              // Pulsing #FF2047 record dot
              AnimatedBuilder(
                animation: _pulseController,
                builder: (_, __) {
                  final t = _pulseController.value;
                  return SizedBox(
                    width: 20,
                    height: 20,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 12 + t * 8,
                          height: 12 + t * 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: VoiceRecordingBlock.swiftMemoRed
                                .withOpacity(0.32 * (1.0 - t * 0.5)),
                          ),
                        ),
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: VoiceRecordingBlock.swiftMemoRed,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              // Tabular timer (SwiftMemo style 00:01.43)
              Text(
                _formatElapsed(widget.elapsed),
                style: TextStyle(
                  color: widget.isCancelArmed
                      ? VoiceRecordingBlock.swiftMemoRed
                      : fg,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              // Real-time symmetric vertical rounded waveform bars
              Expanded(
                child: SizedBox(
                  height: 30,
                  child: AnimatedBuilder(
                    animation: _waveTicker,
                    builder: (_, __) {
                      return CustomPaint(
                        painter: _SwiftMemoWaveformPainter(
                          bars: _bars,
                          color: widget.isCancelArmed
                              ? VoiceRecordingBlock.swiftMemoRed
                              : fg,
                          mutedColor: isDark
                              ? const Color(0xFF555555)
                              : const Color(0xFFC7C7C7),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // VI / EN quick toggle pill
              GestureDetector(
                onTap: widget.onToggleLanguage,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.12)
                        : Colors.black.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.18)
                          : Colors.black.withOpacity(0.12),
                    ),
                  ),
                  child: Text(
                    widget.language.displayLabel,
                    style: TextStyle(
                      color: fg,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Bottom row: live transcript tail or slide-left-to-cancel hint
          Transform.translate(
            offset: Offset(slideShift, 0),
            child: Row(
              children: [
                Icon(
                  widget.isCancelArmed
                      ? Icons.delete_outline_rounded
                      : Icons.chevron_left_rounded,
                  size: 16,
                  color: widget.isCancelArmed
                      ? VoiceRecordingBlock.swiftMemoRed
                      : muted,
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable: widget.partialTranscript,
                    builder: (_, text, __) {
                      if (widget.isCancelArmed) {
                        return const Text(
                          'Thả tay để hủy ghi âm',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: VoiceRecordingBlock.swiftMemoRed,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }
                      final trimmed = text.trim();
                      if (trimmed.isEmpty) {
                        return Text(
                          'Đang nghe... Vuốt trái để hủy',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        );
                      }
                      return Text(
                        trimmed,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          color: fg.withOpacity(0.88),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessing(BuildContext context) {
    return SizedBox(
      key: const ValueKey('voice_processing'),
      width: double.infinity,
      height: double.infinity,
      child: ImageGenerationEffect(
        phase: ImageGenerationPhase.generating,
        preset: ImageGenerationPreset.pixelsOrganic,
        imagePath: null,
        imageBytes: null,
        borderRadius: BorderRadius.circular(17),
        pixelScale: 14.0,
        statusText: 'Đang phân tích giọng nói...',
        subStatusText: widget.processingSubtitle ?? 'AI đang kiểm tra & điền giao dịch',
      ),
    );
  }
}

/// SwiftMemo-inspired inline waveform strip that replaces ONLY the
/// [Expense | Income | Transfer | Camera] cells while the Mic button stays
/// mounted on the right. No VI/EN pill and no instructional hint text.
class VoiceInlineWaveformStrip extends StatefulWidget {
  final ValueListenable<double> amplitude;
  final ValueListenable<String> partialTranscript;
  final Duration elapsed;

  const VoiceInlineWaveformStrip({
    super.key,
    required this.amplitude,
    required this.partialTranscript,
    required this.elapsed,
  });

  @override
  State<VoiceInlineWaveformStrip> createState() =>
      _VoiceInlineWaveformStripState();
}

class _VoiceInlineWaveformStripState extends State<VoiceInlineWaveformStrip>
    with TickerProviderStateMixin {
  static const int _barCount = 24;
  final List<double> _bars = List<double>.filled(_barCount, 0.14);

  late final AnimationController _pulseController;
  late final AnimationController _waveTicker;
  int _frameCount = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);

    _waveTicker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )
      ..addListener(_sampleAmplitude)
      ..repeat();
  }

  void _sampleAmplitude() {
    _frameCount++;
    if (_frameCount % 2 != 0) return;

    final rawAmp = widget.amplitude.value.clamp(0.0, 1.0);
    final breathe =
        0.10 + 0.06 * math.sin(_frameCount * 0.16 + _bars.length * 0.3);
    final target = math.max(breathe, rawAmp);

    for (int i = 0; i < _barCount - 1; i++) {
      _bars[i] = _bars[i + 1];
    }
    _bars[_barCount - 1] = target;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveTicker.dispose();
    super.dispose();
  }

  String _formatElapsed(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final centis =
        ((d.inMilliseconds.remainder(1000)) ~/ 10).toString().padLeft(2, '0');
    return '$minutes:$seconds.$centis';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : const Color(0xFF040404);
    final mutedColor =
        isDark ? const Color(0xFF555555) : const Color(0xFFC7C7C7);

    return ValueListenableBuilder<String>(
      valueListenable: widget.partialTranscript,
      builder: (_, text, __) {
        final trimmed = text.trim();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, __) {
                      final t = _pulseController.value;
                      return SizedBox(
                        width: 18,
                        height: 18,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 11 + t * 7,
                              height: 11 + t * 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: VoiceRecordingBlock.swiftMemoRed
                                    .withOpacity(0.34 * (1.0 - t * 0.45)),
                              ),
                            ),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: VoiceRecordingBlock.swiftMemoRed,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatElapsed(widget.elapsed),
                    style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 26,
                      child: AnimatedBuilder(
                        animation: _waveTicker,
                        builder: (_, __) {
                          return CustomPaint(
                            painter: _SwiftMemoWaveformPainter(
                              bars: _bars,
                              color: fg,
                              mutedColor: mutedColor,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              if (trimmed.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  trimmed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg.withOpacity(0.84),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SwiftMemoWaveformPainter extends CustomPainter {
  final List<double> bars;
  final Color color;
  final Color mutedColor;

  _SwiftMemoWaveformPainter({
    required this.bars,
    required this.color,
    required this.mutedColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final count = bars.length;
    final centerY = size.height / 2;
    const gap = 2.5;
    final totalGap = gap * (count - 1);
    final barWidth = math.max(2.0, (size.width - totalGap) / count);
    final maxHalfH = (size.height / 2) - 1.5;

    final activePaint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.fill;

    final quietPaint = Paint()
      ..color = mutedColor
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final v = bars[i].clamp(0.08, 1.0);
      final halfH = math.max(2.2, v * maxHalfH);
      final x = i * (barWidth + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x, centerY - halfH, x + barWidth, centerY + halfH),
        Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(rect, v > 0.22 ? activePaint : quietPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SwiftMemoWaveformPainter oldDelegate) => true;
}

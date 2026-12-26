// Path: lib/widgets/adaptive_nav/dock/tablet_voice_controller.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/v2_core/voice/voice_model_manager.dart';
import 'package:budget/v2_core/voice/voice_stt_isolate.dart';
import 'package:budget/v2_features/home/glyph_mound_voice_surface.dart';
import 'package:budget/v2_features/home/quick_add_bar.dart';
import 'package:budget/v2_features/home/voice_recording_block.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:flutter/material.dart';

/// Phases for Tablet's inline Voice bubble session inside `BubbleMenu`.
/// Strictly tablet-only; Phone continues using `_QuickAddBottomOverlay`.
enum TabletVoicePhase { idle, downloading, recording, processing }

/// Owns the inline Voice recording state directly inside Tablet's `BubbleMenu`
/// so the Voice bubble itself transforms into a red square Stop button and the
/// recording waveform pill expands right beside it — never opening Phone's
/// bottom quick-add bar.
class TabletVoiceBubbleController extends ChangeNotifier {
  VoiceSttController get _stt => VoiceSttController.shared;

  TabletVoicePhase _phase = TabletVoicePhase.idle;
  VoiceLanguage _voiceLang = VoiceLanguage.vi;
  bool _isStartingRecording = false;
  bool _isRequestingMicPermission = false;
  bool _pendingStopAfterStart = false;
  bool _cancelledDuringStart = false;
  bool _disposed = false;
  Duration _elapsed = Duration.zero;
  Timer? _elapsedTimer;
  String? _processingSubtitle;

  TabletVoicePhase get phase => _phase;
  bool get isActive => _phase != TabletVoicePhase.idle;
  bool get isRecording => _phase == TabletVoicePhase.recording;
  bool get isDownloading => _phase == TabletVoicePhase.downloading;
  bool get isProcessing => _phase == TabletVoicePhase.processing;
  bool get isBusy => isDownloading || isProcessing;
  VoiceLanguage get voiceLang => _voiceLang;
  String? get processingSubtitle => _processingSubtitle;
  ValueNotifier<Duration> elapsedNotifier = ValueNotifier<Duration>(Duration.zero);

  VoiceSttController get stt => _stt;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsed = Duration.zero;
    elapsedNotifier.value = Duration.zero;
    final DateTime startedAt = DateTime.now();
    _elapsedTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_disposed || _phase != TabletVoicePhase.recording) return;
      _elapsed = DateTime.now().difference(startedAt);
      elapsedNotifier.value = _elapsed;
    });
  }

  void _stopElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  void _postToast({
    required IconData icon,
    required String title,
    String? description,
  }) {
    try {
      openSnackbar(
        SnackbarMessage(
          title: title,
          description: description,
          icon: icon,
          timeout: const Duration(milliseconds: 2800),
        ),
      );
    } catch (_) {
      // Safe no-op in isolated widget tests without global snackbar overlay.
    }
  }

  Future<void> loadDefaultLangAndPrewarm() async {
    final lang = await VoiceModelManager.instance.getDefaultLanguage();
    if (_disposed) return;
    _voiceLang = lang;
    final paths = await VoiceModelManager.instance.resolveModelPaths(lang);
    if (paths != null && !_disposed) {
      unawaited(_stt.prewarm(paths));
    }
  }

  Future<void> startRecording({bool isVi = true}) async {
    if (_phase == TabletVoicePhase.downloading ||
        _phase == TabletVoicePhase.processing ||
        _isRequestingMicPermission) {
      return;
    }
    if (_phase == TabletVoicePhase.recording) return;

    _pendingStopAfterStart = false;
    _cancelledDuringStart = false;

    final paths = await VoiceModelManager.instance.resolveModelPaths(_voiceLang);
    if (_disposed) return;

    if (paths == null) {
      HapticService.instance.play(Haptic.tap);
      _phase = TabletVoicePhase.downloading;
      _safeNotify();
      final downloaded =
          await VoiceModelManager.instance.ensureLanguageReady(_voiceLang);
      if (_disposed) return;
      final st = VoiceModelManager.instance.downloadState.value;
      _phase = TabletVoicePhase.idle;
      _safeNotify();
      if (downloaded != null) {
        unawaited(_stt.prewarm(downloaded));
        _postToast(
          icon: Icons.check_circle_rounded,
          title: isVi
              ? 'Đã tải xong model giọng nói'
              : 'Voice model ready',
          description: _voiceLang.modelTitle,
        );
      } else if (st.phase == VoiceDownloadPhase.error) {
        _postToast(
          icon: Icons.error_outline_rounded,
          title: isVi
              ? 'Không thể tải model giọng nói'
              : 'Could not download voice model',
          description: st.errorMessage ??
              (isVi
                  ? 'Vui lòng kiểm tra kết nối mạng.'
                  : 'Please check your connection.'),
        );
      }
      return;
    }

    final bool alreadyPermitted =
        await _stt.isMicPermissionGrantedWithoutPrompt();
    if (_disposed) return;

    if (!alreadyPermitted) {
      _isRequestingMicPermission = true;
      bool granted = false;
      try {
        granted = await _stt.requestMicPermissionAndWaitForResume();
      } finally {
        _isRequestingMicPermission = false;
      }
      if (_disposed) return;
      // Clear stale hold/cancel flags created before the OS permission dialog took focus.
      _pendingStopAfterStart = false;
      _pendingStopCallbacks = null;
      _cancelledDuringStart = false;
      if (!granted) {
        _postToast(
          icon: Icons.mic_off_rounded,
          title: isVi
              ? 'Cần quyền truy cập Micro'
              : 'Microphone permission required',
          description: isVi
              ? 'Hãy cấp quyền Micro trong cài đặt để ghi âm.'
              : 'Grant microphone permission in Settings to record.',
        );
        return;
      }
      try {
        await _stt.ensureEngineLoaded(paths);
      } catch (e) {
        if (_disposed) return;
        _postToast(
          icon: Icons.error_outline_rounded,
          title: isVi
              ? 'Không thể khởi tạo nhận diện giọng nói'
              : 'Could not initialize speech recognizer',
          description: e.toString(),
        );
        return;
      }
      if (_disposed) return;
    }

    // Immediate 0ms visual + haptic morph right at the Voice bubble position.
    HapticService.instance.play(Haptic.select);
    _phase = TabletVoicePhase.recording;
    _startElapsedTimer();
    _safeNotify();

    _isStartingRecording = true;
    try {
      final started = await _stt.startRecording(
        paths,
        skipPermissionCheck: true,
        freshlyGranted: !alreadyPermitted,
      );
      _isStartingRecording = false;
      if (_disposed || _cancelledDuringStart) {
        _cancelledDuringStart = false;
        _pendingStopAfterStart = false;
        unawaited(_stt.cancelRecording());
        return;
      }
      if (!started) {
        _stopElapsedTimer();
        _pendingStopAfterStart = false;
        _phase = TabletVoicePhase.idle;
        _safeNotify();
        _postToast(
          icon: Icons.mic_off_rounded,
          title: isVi
              ? 'Cần quyền truy cập Micro'
              : 'Microphone permission required',
          description: isVi
              ? 'Hãy cấp quyền Micro trong cài đặt để ghi âm.'
              : 'Grant microphone permission in Settings to record.',
        );
        return;
      }
      if (_pendingStopAfterStart) {
        _pendingStopAfterStart = false;
        final pending = _pendingStopCallbacks;
        _pendingStopCallbacks = null;
        if (pending != null) {
          unawaited(
            stopAndProcess(
              getParentContext: pending.getParentContext,
              dismissMenu: pending.dismissMenu,
              onScanCompleted: pending.onScanCompleted,
              isVi: pending.isVi,
            ),
          );
        }
      }
    } catch (e) {
      _isStartingRecording = false;
      _pendingStopAfterStart = false;
      _pendingStopCallbacks = null;
      _stopElapsedTimer();
      if (_disposed) return;
      _phase = TabletVoicePhase.idle;
      _safeNotify();
      _postToast(
        icon: Icons.error_outline_rounded,
        title: isVi ? 'Không thể mở Micro' : 'Could not open microphone',
        description: e.toString(),
      );
    }
  }

  _PendingStopCallbacks? _pendingStopCallbacks;

  void requestStopAndProcess({
    required BuildContext? Function() getParentContext,
    required VoidCallback dismissMenu,
    VoidCallback? onScanCompleted,
    bool isVi = true,
  }) {
    if (_phase != TabletVoicePhase.recording) return;
    if (_isStartingRecording) {
      _pendingStopAfterStart = true;
      _pendingStopCallbacks = _PendingStopCallbacks(
        getParentContext: getParentContext,
        dismissMenu: dismissMenu,
        onScanCompleted: onScanCompleted,
        isVi: isVi,
      );
      return;
    }
    unawaited(
      stopAndProcess(
        getParentContext: getParentContext,
        dismissMenu: dismissMenu,
        onScanCompleted: onScanCompleted,
        isVi: isVi,
      ),
    );
  }

  Future<void> stopAndProcess({
    required BuildContext? Function() getParentContext,
    required VoidCallback dismissMenu,
    VoidCallback? onScanCompleted,
    bool isVi = true,
  }) async {
    if (_phase != TabletVoicePhase.recording) return;
    _stopElapsedTimer();
    HapticService.instance.play(Haptic.select);
    _phase = TabletVoicePhase.processing;
    _processingSubtitle = isVi
        ? 'Đang chuyển giọng nói thành văn bản...'
        : 'Transcribing speech...';
    _safeNotify();

    final String transcript = (await _stt.stopAndFinalize()).trim();
    if (_disposed) return;

    if (transcript.isEmpty) {
      _phase = TabletVoicePhase.idle;
      _processingSubtitle = null;
      _safeNotify();
      _postToast(
        icon: Icons.mic_none_rounded,
        title: isVi ? 'Không nghe rõ giọng nói' : 'Could not hear clearly',
        description: isVi
            ? 'Vui lòng thử giữ nút và nói rõ số tiền.'
            : 'Please hold and speak the amount clearly.',
      );
      return;
    }

    await processAndRouteVoiceTranscript(
      transcript: transcript,
      getParentContext: getParentContext,
      dismissOverlay: () {
        _phase = TabletVoicePhase.idle;
        _processingSubtitle = null;
        _safeNotify();
        dismissMenu();
      },
      isStillActive: () => !_disposed,
      onStatusUpdate: (String subtitle) {
        if (_disposed) return;
        _processingSubtitle = subtitle;
        _safeNotify();
      },
      onScanCompleted: onScanCompleted,
    );

    if (!_disposed && _phase == TabletVoicePhase.processing) {
      _phase = TabletVoicePhase.idle;
      _processingSubtitle = null;
      _safeNotify();
    }
  }

  void cancelIfActive() {
    if (_phase == TabletVoicePhase.idle) return;
    if (_phase == TabletVoicePhase.processing) {
      return;
    }
    if (_phase == TabletVoicePhase.downloading) {
      VoiceModelManager.instance.cancelDownload();
      _phase = TabletVoicePhase.idle;
      _safeNotify();
      return;
    }
    if (_phase == TabletVoicePhase.recording) {
      _cancelledDuringStart = _isStartingRecording;
      _pendingStopAfterStart = false;
      _pendingStopCallbacks = null;
      _stopElapsedTimer();
      _phase = TabletVoicePhase.idle;
      _safeNotify();
      unawaited(_stt.cancelRecording());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _elapsedTimer?.cancel();
    elapsedNotifier.dispose();
    if (_stt.isRecording) {
      unawaited(_stt.cancelRecording());
    }
    super.dispose();
  }
}

class _PendingStopCallbacks {
  const _PendingStopCallbacks({
    required this.getParentContext,
    required this.dismissMenu,
    required this.onScanCompleted,
    required this.isVi,
  });

  final BuildContext? Function() getParentContext;
  final VoidCallback dismissMenu;
  final VoidCallback? onScanCompleted;
  final bool isVi;
}

/// Compact inline recording/processing pill anchored strictly beside Tablet's
/// Voice bubble (NO `X` close/cancel button — release hold or tap the red
/// square Stop button to confirm, tap outside scrim to cancel).
class TabletInlineVoicePill extends StatelessWidget {
  const TabletInlineVoicePill({
    super.key,
    required this.controller,
    required this.skin,
    required this.maxWidth,
    required this.isVi,
  });

  final TabletVoiceBubbleController controller;
  final DockSkin skin;
  final double maxWidth;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final double targetWidth = math.min(312.0, math.max(120.0, maxWidth));

    if (controller.isRecording) {
      const double targetHeight = 120.0;
      return Container(
        width: targetWidth,
        height: targetHeight,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0B0B0B) : const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.11)
                : Colors.black.withOpacity(0.10),
            width: 1.0,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.50 : 0.14),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
            ...skin.shadow,
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: ValueListenableBuilder<Duration>(
            valueListenable: controller.elapsedNotifier,
            builder: (_, Duration elapsed, __) {
              return GlyphMoundVoiceSurface(
                amplitude: controller.stt.amplitudeNotifier,
                partialTranscript: controller.stt.partialTranscriptNotifier,
                elapsed: elapsed,
                listeningLabel: isVi ? 'Đang nghe…' : 'Listening…',
                textLeftInset: 16.0,
                textRightInset: 64.0,
                timerRightInset: 14.0,
                moundCenterXFraction: 0.50,
              );
            },
          ),
        ),
      );
    }

    final String label = controller.isDownloading
        ? (isVi ? 'Đang tải model giọng nói...' : 'Downloading voice model...')
        : (controller.processingSubtitle ??
            (isVi ? 'Đang xử lý...' : 'Processing...'));

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: targetWidth,
        minHeight: 50.0,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xF212141A) : const Color(0xF8FFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: skin.chipBorder, width: 1.0),
          boxShadow: skin.shadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2.0,
                color: controller.isDownloading
                    ? Theme.of(context).colorScheme.primary
                    : VoiceRecordingBlock.swiftMemoRed,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w600,
                  color: skin.chipFg,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

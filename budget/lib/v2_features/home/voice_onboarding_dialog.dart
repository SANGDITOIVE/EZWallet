import 'dart:async';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';

import '../../v2_core/voice/voice_model_manager.dart';
import '../../v2_core/voice/voice_stt_isolate.dart';

/// Prompts the user on first launch to either pre-download the offline voice
/// model immediately or defer downloading until they first press the mic.
Future<void> showVoiceModelOnboardingDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dlgCtx) => const _VoiceModelOnboardingDialog(),
  );
}

class _VoiceModelOnboardingDialog extends StatefulWidget {
  const _VoiceModelOnboardingDialog();

  @override
  State<_VoiceModelOnboardingDialog> createState() =>
      _VoiceModelOnboardingDialogState();
}

class _VoiceModelOnboardingDialogState
    extends State<_VoiceModelOnboardingDialog> {
  bool _startedDownload = false;
  bool _closed = false;

  Future<void> _downloadNow() async {
    await VoiceModelManager.instance.setPromptedOnboarding(true);
    if (!mounted) return;
    setState(() => _startedDownload = true);
    final paths =
        await VoiceModelManager.instance.ensureLanguageReady(VoiceLanguage.vi);
    if (paths != null) {
      unawaited(VoiceSttController.shared.prewarm(paths));
      if (mounted && !_closed) {
        _closed = true;
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _deferDownload() async {
    await VoiceModelManager.instance.setPromptedOnboarding(true);
    if (mounted && !_closed) {
      _closed = true;
      Navigator.of(context).pop();
    }
  }

  void _cancelDownload() {
    VoiceModelManager.instance.cancelDownload();
    if (mounted && !_closed) {
      _closed = true;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isVi = isVietnameseLocale(context);
    final ProTokens pro = context.pro;
    final ColorScheme cs = Theme.of(context).colorScheme;
    final Color surface = pro.bgElevated2;
    final Color textPrimary = pro.textPrimary;
    final Color muted = pro.textSecondary;

    return Dialog(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: pro.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  const FeatureSceneMedia(
                    scene: OnboardingMediaScene.voice,
                    height: 164,
                    borderRadius: BorderRadius.zero,
                    showBottomScrim: true,
                    scrimOpacity: 0.92,
                    alignment: Alignment(0, -0.15),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 44,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              surface.withOpacity(0.0),
                              surface,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: !_startedDownload
                    ? _buildPreDownload(isVi, pro, textPrimary, muted, cs)
                    : _buildDownloading(isVi, pro, textPrimary, muted, cs),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreDownload(
    bool isVi,
    ProTokens pro,
    Color textPrimary,
    Color muted,
    ColorScheme cs,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isVi
              ? 'Nhập giao dịch bằng giọng nói'
              : 'Log transactions by voice',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Tải sẵn model nhận diện offline để nói nhanh không cần mạng.'
              : 'Download the offline speech model once for instant hands-free logging.',
          style: TextStyle(
            fontSize: 14,
            color: muted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: pro.bgElevated,
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Text(
            isVi
                ? 'Tiếng Việt • Zipformer 30M int8 (Sherpa-ONNX) • ~38 MB'
                : 'Vietnamese • Zipformer 30M int8 (Sherpa-ONNX) • ~38 MB',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: TextButton(
                onPressed: _deferDownload,
                child: Text(
                  isVi ? 'Tải sau khi bấm mic' : 'Download later',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: pro.pillSelectedBg,
                foregroundColor: pro.pillSelectedFg,
                shape: const StadiumBorder(),
              ),
              onPressed: _downloadNow,
              child: Text(isVi ? 'Tải ngay' : 'Download'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDownloading(
    bool isVi,
    ProTokens pro,
    Color textPrimary,
    Color muted,
    ColorScheme cs,
  ) {
    return ValueListenableBuilder<VoiceDownloadState>(
      valueListenable: VoiceModelManager.instance.downloadState,
      builder: (context, st, _) {
        final bool isError = st.phase == VoiceDownloadPhase.error;
        final int pct = (st.progress * 100).clamp(0, 100).round();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isVi ? 'Đang tải model giọng nói' : 'Downloading voice model',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (isError)
              Text(
                st.errorMessage ??
                    (isVi
                        ? 'Không thể tải model. Kiểm tra mạng.'
                        : 'Could not download model. Check your connection.'),
                style: TextStyle(fontSize: 13, color: cs.error),
              )
            else ...[
              Text(
                st.statusLabel.isNotEmpty
                    ? st.statusLabel
                    : (isVi ? 'Đang chuẩn bị...' : 'Preparing...'),
                style: TextStyle(fontSize: 13, color: muted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 5,
                        value: st.phase == VoiceDownloadPhase.extracting
                            ? null
                            : st.progress.clamp(0.0, 1.0),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    st.phase == VoiceDownloadPhase.extracting ? '...' : '$pct%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: isError
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: _deferDownload,
                          child: Text(isVi ? 'Để sau' : 'Later'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: pro.pillSelectedBg,
                            foregroundColor: pro.pillSelectedFg,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _downloadNow,
                          child: Text(isVi ? 'Thử lại' : 'Retry'),
                        ),
                      ],
                    )
                  : TextButton(
                      onPressed: _cancelDownload,
                      child: Text(isVi ? 'Hủy' : 'Cancel'),
                    ),
            ),
          ],
        );
      },
    );
  }
}

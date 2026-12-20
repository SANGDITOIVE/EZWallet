import 'dart:async';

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
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withOpacity(0.65);

    if (!_startedDownload) {
      return AlertDialog(
        title: const Text(
          'Nhập giao dịch bằng giọng nói',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tải sẵn model nhận diện offline để nói nhanh không cần mạng.',
              style: TextStyle(fontSize: 14, color: cs.onSurface),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: cs.surfaceVariant.withOpacity(0.5),
                border: Border.all(
                  color: cs.outlineVariant.withOpacity(0.5),
                ),
              ),
              child: Text(
                'Tiếng Việt • Zipformer 30M int8 (Sherpa-ONNX) • ~38 MB',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _deferDownload,
            child: const Text('Tải sau khi bấm mic'),
          ),
          FilledButton(
            onPressed: _downloadNow,
            child: const Text('Tải ngay'),
          ),
        ],
      );
    }

    return AlertDialog(
      title: const Text(
        'Đang tải model giọng nói',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: ValueListenableBuilder<VoiceDownloadState>(
        valueListenable: VoiceModelManager.instance.downloadState,
        builder: (context, st, _) {
          final isError = st.phase == VoiceDownloadPhase.error;
          final pct = (st.progress * 100).clamp(0, 100).round();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isError)
                Text(
                  st.errorMessage ?? 'Không thể tải model. Kiểm tra mạng.',
                  style: TextStyle(fontSize: 13, color: cs.error),
                )
              else ...[
                Text(
                  st.statusLabel.isNotEmpty
                      ? st.statusLabel
                      : 'Đang chuẩn bị...',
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
                        color: cs.onSurface,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
      actions: [
        ValueListenableBuilder<VoiceDownloadState>(
          valueListenable: VoiceModelManager.instance.downloadState,
          builder: (context, st, _) {
            if (st.phase == VoiceDownloadPhase.error) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: _deferDownload,
                    child: const Text('Để sau'),
                  ),
                  FilledButton(
                    onPressed: _downloadNow,
                    child: const Text('Thử lại'),
                  ),
                ],
              );
            }
            return TextButton(
              onPressed: _cancelDownload,
              child: const Text('Hủy'),
            );
          },
        ),
      ],
    );
  }
}

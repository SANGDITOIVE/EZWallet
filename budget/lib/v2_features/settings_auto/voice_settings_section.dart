import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../struct/databaseGlobal.dart';
import '../../v2_core/network/wifi_only_download_prefs.dart';
import '../../v2_core/voice/voice_model_manager.dart';
import '../../v2_core/voice/voice_stt_isolate.dart';

/// Shared minimal settings panel for offline voice recognition:
/// - Default language (VI / EN)
/// - Pre-download / delete models with exact size & engine source
/// - Offline auto-approve switch
class VoiceSettingsSection extends StatefulWidget {
  const VoiceSettingsSection({super.key});

  @override
  State<VoiceSettingsSection> createState() => _VoiceSettingsSectionState();
}

class _VoiceSettingsSectionState extends State<VoiceSettingsSection> {
  VoiceLanguage _defaultLang = VoiceLanguage.vi;
  bool _autoApprove = false;
  bool _onlineAudioRefine = true;
  bool _wifiOnly = WifiOnlyDownloadPrefs.defaultEnabled;
  final Map<VoiceLanguage, int> _sizes = <VoiceLanguage, int>{};
  final Map<VoiceLanguage, bool> _ready = <VoiceLanguage, bool>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final lang = await VoiceModelManager.instance.getDefaultLanguage();
    final autoApprove =
        await VoiceModelManager.instance.getOfflineAutoApprove();
    final onlineAudioRefine =
        await VoiceModelManager.instance.getOnlineAudioRefine();
    final wifiOnly =
        await WifiOnlyDownloadPrefs.isEnabledAsync(sharedPreferences);
    final viSize =
        await VoiceModelManager.instance.getLanguageSizeBytes(VoiceLanguage.vi);
    final enSize =
        await VoiceModelManager.instance.getLanguageSizeBytes(VoiceLanguage.en);
    final viReady =
        await VoiceModelManager.instance.isLanguageReady(VoiceLanguage.vi);
    final enReady =
        await VoiceModelManager.instance.isLanguageReady(VoiceLanguage.en);
    if (!mounted) return;
    setState(() {
      _defaultLang = lang;
      _autoApprove = autoApprove;
      _onlineAudioRefine = onlineAudioRefine;
      _wifiOnly = wifiOnly;
      _sizes[VoiceLanguage.vi] = viSize;
      _sizes[VoiceLanguage.en] = enSize;
      _ready[VoiceLanguage.vi] = viReady;
      _ready[VoiceLanguage.en] = enReady;
      _loading = false;
    });
  }

  Future<void> _download(VoiceLanguage lang) async {
    final canDownload = await WifiOnlyDownloadPrefs.canDownloadNow(
      prefs: sharedPreferences,
    );
    if (!canDownload) {
      if (!mounted) return;
      final downloadAnyway = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('voice.wifi_required_title'.tr()),
          content: Text(
            'Đang bật "Chỉ tải khi có Wi-Fi". Model ${lang.modelTitle} nặng ~${lang.approxSizeMb + 2} MB.\n\nBạn muốn chờ Wi-Fi hay tải ngay bằng mạng hiện tại?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text('voice.later'.tr()),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: Text('voice.download_now'.tr()),
            ),
          ],
        ),
      );
      if (downloadAnyway != true || !mounted) return;
      final paths = await VoiceModelManager.instance.ensureLanguageReady(
        lang,
        ignoreWifiOnly: true,
      );
      await _refresh();
      if (paths != null && lang == _defaultLang) {
        VoiceSttController.shared.prewarm(paths);
      }
      return;
    }

    final paths = await VoiceModelManager.instance.ensureLanguageReady(lang);
    await _refresh();
    if (paths != null && lang == _defaultLang) {
      VoiceSttController.shared.prewarm(paths);
    }
  }

  Future<void> _delete(VoiceLanguage lang) async {
    final sizeMb =
        ((_sizes[lang] ?? 0) / (1024 * 1024)).toStringAsFixed(1);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text('Xóa model ${lang.modelTitle}?'),
        content: Text(
          'Giải phóng $sizeMb MB. Bạn có thể tải lại bất cứ lúc nào.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('plugins.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text('voice.delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await VoiceSttController.shared.releaseEngine();
    await VoiceModelManager.instance.deleteLanguageModel(lang);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withOpacity(0.62);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Default language row
        Row(
          children: [
            Expanded(
              child: Text(
                'Ngôn ngữ nhận diện',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            SegmentedButton<VoiceLanguage>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment<VoiceLanguage>(
                  value: VoiceLanguage.vi,
                  label: Text('voice.lang_vi'.tr()),
                ),
                const ButtonSegment<VoiceLanguage>(
                  value: VoiceLanguage.en,
                  label: Text('English'),
                ),
              ],
              selected: {_defaultLang},
              onSelectionChanged: (sel) async {
                final next = sel.first;
                setState(() => _defaultLang = next);
                await VoiceModelManager.instance.setDefaultLanguage(next);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: cs.outlineVariant.withOpacity(0.45)),
        const SizedBox(height: 10),
        Text(
          'Model offline',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else
          ValueListenableBuilder<VoiceDownloadState>(
            valueListenable: VoiceModelManager.instance.downloadState,
            builder: (context, dlState, _) {
              return Column(
                children: [
                  for (final lang in VoiceLanguage.values)
                    _ModelRow(
                      language: lang,
                      isReady: _ready[lang] == true,
                      installedBytes: _sizes[lang] ?? 0,
                      downloadState: dlState,
                      onDownload: () => _download(lang),
                      onCancel: VoiceModelManager.instance.cancelDownload,
                      onDelete: () => _delete(lang),
                    ),
                ],
              );
            },
          ),
        const SizedBox(height: 6),
        Divider(height: 1, color: cs.outlineVariant.withOpacity(0.45)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _wifiOnly,
          onChanged: (val) async {
            setState(() => _wifiOnly = val);
            await WifiOnlyDownloadPrefs.setEnabled(val, sharedPreferences);
          },
          title: const Text(
            'Chỉ tải khi có Wi-Fi',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            'Áp dụng cho model giọng nói (~28–38 MB) và gói quy tắc OTA.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _onlineAudioRefine,
          onChanged: (val) async {
            setState(() => _onlineAudioRefine = val);
            await VoiceModelManager.instance.setOnlineAudioRefine(val);
          },
          title: const Text(
            'Tăng cường độ chính xác khi có mạng',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            'Tự động nhờ AI nghe lại để sửa từ khó, tên riêng & số tiền khi có mạng. Mất mạng tự dùng kết quả trên máy.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _autoApprove,
          onChanged: (val) async {
            setState(() => _autoApprove = val);
            await VoiceModelManager.instance.setOfflineAutoApprove(val);
          },
          title: const Text(
            'Tự động duyệt khi có mạng',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            _autoApprove
                ? 'AI tự lưu giao dịch giọng nói khi online.'
                : 'Giữ trong Tab Duyệt để bạn xác nhận.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
      ],
    );
  }
}

class _ModelRow extends StatelessWidget {
  final VoiceLanguage language;
  final bool isReady;
  final int installedBytes;
  final VoiceDownloadState downloadState;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  const _ModelRow({
    required this.language,
    required this.isReady,
    required this.installedBytes,
    required this.downloadState,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withOpacity(0.60);
    final isDownloadingThis =
        downloadState.isBusy && downloadState.language == language;
    final otherBusy =
        downloadState.isBusy && downloadState.language != language;

    // Include shared Silero VAD (~2 MB) in approximate total shown to user.
    final approxTotalMb = language.approxSizeMb + 2;
    final sizeLabel = isReady && installedBytes > 0
        ? '${(installedBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '~$approxTotalMb MB';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: cs.surfaceVariant.withOpacity(0.35),
          border: Border.all(
            color: isReady
                ? cs.primary.withOpacity(0.35)
                : cs.outlineVariant.withOpacity(0.45),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            language.modelTitle,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            sizeLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isReady ? cs.primary : muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        language.engineLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isDownloadingThis)
                  IconButton(
                    tooltip: 'voice.cancel_download'.tr(),
                    visualDensity: VisualDensity.compact,
                    onPressed: onCancel,
                    icon: const Icon(Icons.close_rounded, size: 19),
                  )
                else if (isReady)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 2),
                      IconButton(
                        tooltip: 'voice.delete_model'.tr(),
                        visualDensity: VisualDensity.compact,
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline_rounded, size: 19),
                      ),
                    ],
                  )
                else
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                    onPressed: otherBusy ? null : onDownload,
                    child: Text('voice.predownload'.tr()),
                  ),
              ],
            ),
            if (isDownloadingThis) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: downloadState.phase ==
                                VoiceDownloadPhase.extracting
                            ? null
                            : downloadState.progress.clamp(0.0, 1.0),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    downloadState.phase == VoiceDownloadPhase.extracting
                        ? 'Giải nén...'
                        : '${(downloadState.progress * 100).round()}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ],
            if (downloadState.phase == VoiceDownloadPhase.error &&
                downloadState.language == language)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Lỗi tải: ${downloadState.errorMessage ?? 'Kiểm tra kết nối mạng'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: cs.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

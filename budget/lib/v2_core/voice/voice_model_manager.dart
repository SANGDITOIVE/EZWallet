import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/wifi_only_download_prefs.dart';

enum VoiceLanguage { vi, en }

extension VoiceLanguageX on VoiceLanguage {
  String get code => name;

  String get displayLabel => this == VoiceLanguage.vi ? 'VI' : 'EN';

  String get fullName =>
      this == VoiceLanguage.vi ? 'Tiếng Việt (VI)' : 'English (EN)';

  String get modelTitle =>
      this == VoiceLanguage.vi ? 'Tiếng Việt' : 'English';

  String get engineLabel => this == VoiceLanguage.vi
      ? 'Zipformer 30M int8 • Sherpa-ONNX'
      : 'Moonshine Tiny int8 • Sherpa-ONNX';

  String get archiveFileName => this == VoiceLanguage.vi
      ? 'sherpa-onnx-zipformer-vi-30M-int8-2026-02-09.tar.bz2'
      : 'sherpa-onnx-moonshine-tiny-en-int8.tar.bz2';

  String get folderName => this == VoiceLanguage.vi
      ? 'zipformer-vi-30m-int8'
      : 'moonshine-tiny-en-int8';

  String get downloadUrl =>
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/$archiveFileName';

  int get approxSizeMb => this == VoiceLanguage.vi ? 36 : 26;
}

enum VoiceDownloadPhase {
  idle,
  downloading,
  extracting,
  ready,
  error,
  cancelled,
}

class VoiceDownloadState {
  final VoiceDownloadPhase phase;
  final VoiceLanguage? language;
  final double progress;
  final int downloadedBytes;
  final int totalBytes;
  final String statusLabel;
  final String? errorMessage;

  const VoiceDownloadState({
    this.phase = VoiceDownloadPhase.idle,
    this.language,
    this.progress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.statusLabel = '',
    this.errorMessage,
  });

  bool get isBusy =>
      phase == VoiceDownloadPhase.downloading ||
      phase == VoiceDownloadPhase.extracting;
}

class VoiceModelPaths {
  final VoiceLanguage language;
  final String vadModelPath;
  final String tokensPath;
  // Zipformer transducer files (VI)
  final String? encoderPath;
  final String? decoderPath;
  final String? joinerPath;
  // Moonshine files (EN)
  final String? moonshinePreprocessorPath;
  final String? moonshineEncoderPath;
  final String? moonshineUncachedDecoderPath;
  final String? moonshineCachedDecoderPath;
  final String? moonshineMergedDecoderPath;

  const VoiceModelPaths({
    required this.language,
    required this.vadModelPath,
    required this.tokensPath,
    this.encoderPath,
    this.decoderPath,
    this.joinerPath,
    this.moonshinePreprocessorPath,
    this.moonshineEncoderPath,
    this.moonshineUncachedDecoderPath,
    this.moonshineCachedDecoderPath,
    this.moonshineMergedDecoderPath,
  });
}

class VoiceModelManager {
  VoiceModelManager._();
  static final VoiceModelManager instance = VoiceModelManager._();

  static const String prefDefaultLanguage = 'voice_default_language';
  static const String prefOfflineAutoApprove = 'voice_offline_auto_approve';
  static const String prefOnlineAudioRefine = 'voice_online_audio_refine';
  static const String prefOnboardingPrompted = 'voice_onboarding_prompted';

  static const String _vadFileName = 'silero_vad.onnx';
  static const String _vadUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/silero_vad.onnx';

  final ValueNotifier<VoiceDownloadState> downloadState =
      ValueNotifier<VoiceDownloadState>(const VoiceDownloadState());

  http.Client? _activeClient;
  bool _cancelRequested = false;
  Future<VoiceModelPaths?>? _inFlightDownload;

  Future<VoiceLanguage> getDefaultLanguage([SharedPreferences? prefs]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    final raw = sp.getString(prefDefaultLanguage) ?? 'vi';
    return raw == 'en' ? VoiceLanguage.en : VoiceLanguage.vi;
  }

  Future<void> setDefaultLanguage(
    VoiceLanguage language, [
    SharedPreferences? prefs,
  ]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    await sp.setString(prefDefaultLanguage, language.code);
  }

  Future<bool> getOfflineAutoApprove([SharedPreferences? prefs]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    return sp.getBool(prefOfflineAutoApprove) ?? false;
  }

  Future<void> setOfflineAutoApprove(
    bool value, [
    SharedPreferences? prefs,
  ]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    await sp.setBool(prefOfflineAutoApprove, value);
  }

  Future<bool> getOnlineAudioRefine([SharedPreferences? prefs]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    return sp.getBool(prefOnlineAudioRefine) ?? true;
  }

  Future<void> setOnlineAudioRefine(
    bool value, [
    SharedPreferences? prefs,
  ]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    await sp.setBool(prefOnlineAudioRefine, value);
  }

  Future<bool> hasPromptedOnboarding([SharedPreferences? prefs]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    return sp.getBool(prefOnboardingPrompted) ?? false;
  }

  Future<void> setPromptedOnboarding(
    bool value, [
    SharedPreferences? prefs,
  ]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    await sp.setBool(prefOnboardingPrompted, value);
  }

  Future<Directory> _rootDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'voice_models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> _vadPath() async {
    final root = await _rootDir();
    return p.join(root.path, _vadFileName);
  }

  Future<Directory> _langDir(VoiceLanguage language) async {
    final root = await _rootDir();
    return Directory(p.join(root.path, language.folderName));
  }

  Future<VoiceModelPaths?> resolveModelPaths(VoiceLanguage language) async {
    final vad = await _vadPath();
    if (!await File(vad).exists() || await File(vad).length() < 100 * 1024) {
      return null;
    }

    final dir = await _langDir(language);
    if (!await dir.exists()) return null;

    final files = await dir
        .list(recursive: true, followLinks: false)
        .where((e) => e is File)
        .cast<File>()
        .toList();

    String? findBy(bool Function(String name) test) {
      for (final f in files) {
        final name = p.basename(f.path).toLowerCase();
        if (test(name)) return f.path;
      }
      return null;
    }

    final tokens = findBy((n) => n == 'tokens.txt');
    if (tokens == null) return null;

    if (language == VoiceLanguage.vi) {
      final encoder = findBy(
            (n) => n.contains('encoder') && n.contains('int8') && n.endsWith('.onnx'),
          ) ??
          findBy((n) => n.contains('encoder') && n.endsWith('.onnx'));
      final decoder = findBy(
            (n) => n.contains('decoder') && n.contains('int8') && n.endsWith('.onnx'),
          ) ??
          findBy((n) => n.contains('decoder') && n.endsWith('.onnx'));
      final joiner = findBy(
            (n) => n.contains('joiner') && n.contains('int8') && n.endsWith('.onnx'),
          ) ??
          findBy((n) => n.contains('joiner') && n.endsWith('.onnx'));
      if (encoder == null || decoder == null || joiner == null) return null;

      return VoiceModelPaths(
        language: language,
        vadModelPath: vad,
        tokensPath: tokens,
        encoderPath: encoder,
        decoderPath: decoder,
        joinerPath: joiner,
      );
    } else {
      final pre = findBy((n) => n.contains('preprocess') && n.endsWith('.onnx'));
      final enc = findBy(
            (n) => n.contains('encode') && n.contains('int8') && n.endsWith('.onnx'),
          ) ??
          findBy((n) => n.contains('encode') && n.endsWith('.onnx'));
      final uncached = findBy(
            (n) =>
                n.contains('uncached') &&
                n.contains('int8') &&
                n.endsWith('.onnx'),
          ) ??
          findBy((n) => n.contains('uncached') && n.endsWith('.onnx'));
      final cached = findBy(
            (n) =>
                n.contains('cached') &&
                !n.contains('uncached') &&
                n.contains('int8') &&
                n.endsWith('.onnx'),
          ) ??
          findBy(
            (n) =>
                n.contains('cached') &&
                !n.contains('uncached') &&
                n.endsWith('.onnx'),
          );
      final merged = findBy((n) => n.contains('merged') && n.endsWith('.onnx'));

      if (merged != null && enc != null) {
        return VoiceModelPaths(
          language: language,
          vadModelPath: vad,
          tokensPath: tokens,
          moonshinePreprocessorPath: pre,
          moonshineEncoderPath: enc,
          moonshineMergedDecoderPath: merged,
        );
      }

      if (pre == null || enc == null || uncached == null || cached == null) {
        return null;
      }

      return VoiceModelPaths(
        language: language,
        vadModelPath: vad,
        tokensPath: tokens,
        moonshinePreprocessorPath: pre,
        moonshineEncoderPath: enc,
        moonshineUncachedDecoderPath: uncached,
        moonshineCachedDecoderPath: cached,
      );
    }
  }

  Future<bool> isLanguageReady(VoiceLanguage language) async {
    return (await resolveModelPaths(language)) != null;
  }

  void cancelDownload() {
    _cancelRequested = true;
    try {
      _activeClient?.close();
    } catch (_) {}
    _activeClient = null;
    downloadState.value = const VoiceDownloadState(
      phase: VoiceDownloadPhase.cancelled,
      statusLabel: 'Đã hủy tải model',
    );
  }

  Future<VoiceModelPaths?> ensureLanguageReady(
    VoiceLanguage language, {
    bool ignoreWifiOnly = false,
  }) async {
    final existing = await resolveModelPaths(language);
    if (existing != null) {
      downloadState.value = VoiceDownloadState(
        phase: VoiceDownloadPhase.ready,
        language: language,
        progress: 1.0,
        statusLabel: 'Sẵn sàng',
      );
      return existing;
    }

    if (_inFlightDownload != null) {
      return _inFlightDownload;
    }

    final allowed = await WifiOnlyDownloadPrefs.canDownloadNow(
      ignoreWifiOnly: ignoreWifiOnly,
    );
    if (!allowed) {
      downloadState.value = VoiceDownloadState(
        phase: VoiceDownloadPhase.error,
        language: language,
        statusLabel: 'Cần kết nối Wi-Fi',
        errorMessage: const WifiRequiredException().message,
      );
      return null;
    }

    _cancelRequested = false;
    final future = _downloadAndInstall(language);
    _inFlightDownload = future;
    try {
      return await future;
    } finally {
      _inFlightDownload = null;
    }
  }

  Future<VoiceModelPaths?> _downloadAndInstall(VoiceLanguage language) async {
    final root = await _rootDir();
    final vadTarget = File(p.join(root.path, _vadFileName));
    final client = http.Client();
    _activeClient = client;

    try {
      // 1. Download Silero VAD (~2 MB) if missing
      if (!await vadTarget.exists() || await vadTarget.length() < 100 * 1024) {
        final vadTmp = File('${vadTarget.path}.tmp');
        await _downloadFile(
          client: client,
          url: _vadUrl,
          destination: vadTmp,
          language: language,
          labelPrefix: 'Đang tải bộ lọc giọng nói (VAD)',
          fallbackTotalBytes: 2 * 1024 * 1024,
        );
        if (_cancelRequested) return null;
        if (await vadTarget.exists()) await vadTarget.delete();
        await vadTmp.rename(vadTarget.path);
      }

      // 2. Download language model archive
      final archiveTmp = File(p.join(root.path, '${language.archiveFileName}.tmp'));
      await _downloadFile(
        client: client,
        url: language.downloadUrl,
        destination: archiveTmp,
        language: language,
        labelPrefix: language == VoiceLanguage.vi
            ? 'Đang tải model Tiếng Việt'
            : 'Đang tải model Tiếng Anh',
        fallbackTotalBytes: language.approxSizeMb * 1024 * 1024,
      );
      if (_cancelRequested) {
        if (await archiveTmp.exists()) await archiveTmp.delete();
        return null;
      }

      // 3. Extract .tar.bz2 inside a worker isolate so UI stays at 60/120fps
      downloadState.value = VoiceDownloadState(
        phase: VoiceDownloadPhase.extracting,
        language: language,
        progress: 1.0,
        statusLabel: 'Đang giải nén model...',
      );

      final targetDir = await _langDir(language);
      final extractTmpDir = Directory('${targetDir.path}_extract_tmp');
      if (await extractTmpDir.exists()) {
        await extractTmpDir.delete(recursive: true);
      }
      await extractTmpDir.create(recursive: true);

      final archivePath = archiveTmp.path;
      final outPath = extractTmpDir.path;
      await Isolate.run(() => _extractTarBz2Sync(archivePath, outPath));

      if (await archiveTmp.exists()) {
        await archiveTmp.delete();
      }
      if (_cancelRequested) {
        if (await extractTmpDir.exists()) {
          await extractTmpDir.delete(recursive: true);
        }
        return null;
      }

      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      await extractTmpDir.rename(targetDir.path);

      final resolved = await resolveModelPaths(language);
      if (resolved == null) {
        throw StateError('Giải nén hoàn tất nhưng thiếu file model cần thiết.');
      }

      downloadState.value = VoiceDownloadState(
        phase: VoiceDownloadPhase.ready,
        language: language,
        progress: 1.0,
        statusLabel: 'Sẵn sàng',
      );
      return resolved;
    } catch (e) {
      if (_cancelRequested) {
        downloadState.value = const VoiceDownloadState(
          phase: VoiceDownloadPhase.cancelled,
          statusLabel: 'Đã hủy tải model',
        );
        return null;
      }
      downloadState.value = VoiceDownloadState(
        phase: VoiceDownloadPhase.error,
        language: language,
        statusLabel: 'Không thể tải model giọng nói',
        errorMessage: e.toString(),
      );
      return null;
    } finally {
      try {
        client.close();
      } catch (_) {}
      if (identical(_activeClient, client)) {
        _activeClient = null;
      }
    }
  }

  Future<void> _downloadFile({
    required http.Client client,
    required String url,
    required File destination,
    required VoiceLanguage language,
    required String labelPrefix,
    required int fallbackTotalBytes,
  }) async {
    if (await destination.exists()) {
      await destination.delete();
    }
    final request = http.Request('GET', Uri.parse(url));
    final response = await client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('HTTP ${response.statusCode} khi tải $url');
    }

    final total = (response.contentLength != null && response.contentLength! > 0)
        ? response.contentLength!
        : fallbackTotalBytes;
    int received = 0;
    int lastNotifyMs = 0;

    final sink = destination.openWrite();
    try {
      await for (final chunk in response.stream) {
        if (_cancelRequested) {
          break;
        }
        sink.add(chunk);
        received += chunk.length;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastNotifyMs >= 80 || received >= total) {
          lastNotifyMs = nowMs;
          final pct = (received / total).clamp(0.0, 0.99);
          final recvMb = (received / (1024 * 1024)).toStringAsFixed(1);
          final totalMb = (total / (1024 * 1024)).toStringAsFixed(0);
          downloadState.value = VoiceDownloadState(
            phase: VoiceDownloadPhase.downloading,
            language: language,
            progress: pct,
            downloadedBytes: received,
            totalBytes: total,
            statusLabel: '$labelPrefix ($recvMb / $totalMb MB)',
          );
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (_cancelRequested && await destination.exists()) {
      await destination.delete();
    }
  }

  static void _extractTarBz2Sync(String archivePath, String outputDir) {
    final compressed = File(archivePath).readAsBytesSync();
    final tarBytes = BZip2Decoder().decodeBytes(compressed);
    final archive = TarDecoder().decodeBytes(tarBytes);
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final outFilePath = p.join(outputDir, entry.name);
      final normalizedOut = p.normalize(outFilePath);
      final normalizedRoot = p.normalize(outputDir);
      // Guard against path traversal inside archive entries
      if (!normalizedOut.startsWith(normalizedRoot)) continue;

      final outFile = File(normalizedOut);
      outFile.parent.createSync(recursive: true);
      outFile.writeAsBytesSync(entry.content as List<int>, flush: false);
    }
  }

  Future<int> getLanguageSizeBytes(VoiceLanguage language) async {
    final dir = await _langDir(language);
    if (!await dir.exists()) return 0;
    int total = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (_) {}
      }
    }
    return total;
  }

  Future<void> deleteLanguageModel(VoiceLanguage language) async {
    if (downloadState.value.language == language && downloadState.value.isBusy) {
      cancelDownload();
    }
    final dir = await _langDir(language);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    // Clean up shared Silero VAD if no language models remain
    final other =
        language == VoiceLanguage.vi ? VoiceLanguage.en : VoiceLanguage.vi;
    final otherDir = await _langDir(other);
    if (!await otherDir.exists()) {
      final vad = File(await _vadPath());
      if (await vad.exists()) {
        await vad.delete();
      }
    }
    if (downloadState.value.language == language ||
        !await otherDir.exists()) {
      downloadState.value = const VoiceDownloadState(
        phase: VoiceDownloadPhase.idle,
      );
    }
  }

  Future<int> getTotalCacheSizeBytes() async {
    final root = await _rootDir();
    if (!await root.exists()) return 0;
    int total = 0;
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (_) {}
      }
    }
    return total;
  }

  Future<void> clearAllModels() async {
    cancelDownload();
    final root = await _rootDir();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
    downloadState.value = const VoiceDownloadState(
      phase: VoiceDownloadPhase.idle,
    );
  }
}

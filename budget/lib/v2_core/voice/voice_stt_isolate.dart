import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'voice_model_manager.dart';

/// Commands sent from the UI isolate to the STT worker isolate.
class _WorkerInitCmd {
  final VoiceModelPaths paths;
  final int replyId;
  _WorkerInitCmd(this.paths, this.replyId);
}

class _WorkerAudioCmd {
  final Float32List samples;
  _WorkerAudioCmd(this.samples);
}

class _WorkerFlushCmd {
  final int replyId;
  _WorkerFlushCmd(this.replyId);
}

class _WorkerResetCmd {}

class _WorkerDisposeCmd {
  final int replyId;
  _WorkerDisposeCmd(this.replyId);
}

/// Worker isolate entry point running Silero VAD + a single active OfflineRecognizer.
void _sttWorkerMain(SendPort mainSendPort) {
  final receivePort = ReceivePort();
  mainSendPort.send(receivePort.sendPort);

  sherpa.OfflineRecognizer? recognizer;
  sherpa.VoiceActivityDetector? vad;
  bool bindingsInitialized = false;
  final List<String> segments = <String>[];

  void releaseNative() {
    try {
      recognizer?.free();
    } catch (_) {}
    recognizer = null;
    try {
      vad?.free();
    } catch (_) {}
    vad = null;
    segments.clear();
  }

  void drainVadSegments() {
    final activeVad = vad;
    final activeRec = recognizer;
    if (activeVad == null || activeRec == null) return;

    while (!activeVad.isEmpty()) {
      final seg = activeVad.front();
      activeVad.pop();
      if (seg.samples.isEmpty) continue;

      final stream = activeRec.createStream();
      try {
        stream.acceptWaveform(samples: seg.samples, sampleRate: 16000);
        activeRec.decode(stream);
        final res = activeRec.getResult(stream);
        final text = res.text.trim();
        if (text.isNotEmpty) {
          segments.add(text);
          mainSendPort.send({
            'type': 'partial',
            'text': segments.join(' ').trim(),
          });
        }
      } finally {
        stream.free();
      }
    }
  }

  receivePort.listen((dynamic message) {
    if (message is _WorkerInitCmd) {
      try {
        if (!bindingsInitialized) {
          sherpa.initBindings();
          bindingsInitialized = true;
        }
        // Always release the previous recognizer/VAD before loading a new language
        // so RAM only holds 1 model at a time.
        releaseNative();

        final mp = message.paths;
        final vadConfig = sherpa.VadModelConfig(
          sileroVad: sherpa.SileroVadModelConfig(
            model: mp.vadModelPath,
            threshold: 0.45,
            minSilenceDuration: 0.45,
            minSpeechDuration: 0.18,
            maxSpeechDuration: 15.0,
            windowSize: 512,
          ),
          sampleRate: 16000,
          numThreads: 1,
          provider: 'cpu',
          debug: false,
        );
        vad = sherpa.VoiceActivityDetector(
          config: vadConfig,
          bufferSizeInSeconds: 30.0,
        );

        final sherpa.OfflineModelConfig modelConfig;
        if (mp.language == VoiceLanguage.vi) {
          modelConfig = sherpa.OfflineModelConfig(
            transducer: sherpa.OfflineTransducerModelConfig(
              encoder: mp.encoderPath ?? '',
              decoder: mp.decoderPath ?? '',
              joiner: mp.joinerPath ?? '',
            ),
            tokens: mp.tokensPath,
            numThreads: 4,
            provider: 'cpu',
            debug: false,
          );
        } else {
          modelConfig = sherpa.OfflineModelConfig(
            moonshine: sherpa.OfflineMoonshineModelConfig(
              preprocessor: mp.moonshinePreprocessorPath ?? '',
              encoder: mp.moonshineEncoderPath ?? '',
              uncachedDecoder: mp.moonshineUncachedDecoderPath ?? '',
              cachedDecoder: mp.moonshineCachedDecoderPath ?? '',
              mergedDecoder: mp.moonshineMergedDecoderPath ?? '',
            ),
            tokens: mp.tokensPath,
            numThreads: 4,
            provider: 'cpu',
            debug: false,
          );
        }

        recognizer = sherpa.OfflineRecognizer(
          sherpa.OfflineRecognizerConfig(
            feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
            model: modelConfig,
            decodingMethod: 'greedy_search',
          ),
        );

        mainSendPort.send({
          'type': 'reply',
          'id': message.replyId,
          'ok': true,
        });
      } catch (e) {
        releaseNative();
        mainSendPort.send({
          'type': 'reply',
          'id': message.replyId,
          'ok': false,
          'error': e.toString(),
        });
      }
      return;
    }

    if (message is _WorkerResetCmd) {
      segments.clear();
      try {
        vad?.reset();
      } catch (_) {}
      return;
    }

    if (message is _WorkerAudioCmd) {
      final activeVad = vad;
      if (activeVad == null) return;
      try {
        activeVad.acceptWaveform(message.samples);
        drainVadSegments();
      } catch (_) {}
      return;
    }

    if (message is _WorkerFlushCmd) {
      try {
        vad?.flush();
        drainVadSegments();
        final fullText = segments.join(' ').trim();
        segments.clear();
        vad?.reset();
        mainSendPort.send({
          'type': 'reply',
          'id': message.replyId,
          'ok': true,
          'text': fullText,
        });
      } catch (e) {
        mainSendPort.send({
          'type': 'reply',
          'id': message.replyId,
          'ok': false,
          'error': e.toString(),
        });
      }
      return;
    }

    if (message is _WorkerDisposeCmd) {
      releaseNative();
      mainSendPort.send({
        'type': 'reply',
        'id': message.replyId,
        'ok': true,
      });
      receivePort.close();
      return;
    }
  });
}

/// Manages real-time PCM 16kHz microphone capture + background Isolate STT
/// (Silero VAD + Zipformer VI / Moonshine EN).
class VoiceSttController {
  /// Shared warm controller so the background STT isolate and ONNX model stay
  /// loaded across quick-add opens (zero cold-start lag on mic press).
  static final VoiceSttController shared = VoiceSttController();

  final AudioRecorder _recorder = AudioRecorder();
  Isolate? _isolate;
  SendPort? _workerSendPort;
  ReceivePort? _mainReceivePort;
  StreamSubscription<dynamic>? _workerSub;
  StreamSubscription<Uint8List>? _audioSub;

  int _nextReplyId = 1;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  VoiceLanguage? _loadedLanguage;
  bool _isRecording = false;
  final Uint8List _pcmResidual = Uint8List(1);
  bool _hasResidualByte = false;

  final ValueNotifier<double> amplitudeNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<String> partialTranscriptNotifier =
      ValueNotifier<String>('');

  bool get isRecording => _isRecording;
  VoiceLanguage? get loadedLanguage => _loadedLanguage;

  Future<bool> hasMicPermission() async {
    return _recorder.hasPermission();
  }

  Future<void> ensureEngineLoaded(VoiceModelPaths paths) async {
    if (_workerSendPort != null && _loadedLanguage == paths.language) {
      return;
    }
    await _ensureIsolateSpawned();
    final res = await _sendAndWait(
      (id) => _WorkerInitCmd(paths, id),
      timeout: const Duration(seconds: 25),
    );
    if (res['ok'] != true) {
      throw StateError(
        res['error']?.toString() ?? 'Không thể khởi tạo bộ nhận diện giọng nói',
      );
    }
    _loadedLanguage = paths.language;
  }

  Future<void> prewarm(VoiceModelPaths paths) async {
    try {
      await ensureEngineLoaded(paths);
    } catch (_) {
      // Speculative prewarm — actual recording will retry/surface errors.
    }
  }

  Future<void> _ensureIsolateSpawned() async {
    if (_isolate != null && _workerSendPort != null) return;
    final port = ReceivePort();
    _mainReceivePort = port;
    final readyCompleter = Completer<SendPort>();

    _workerSub = port.listen((dynamic message) {
      if (message is SendPort) {
        if (!readyCompleter.isCompleted) readyCompleter.complete(message);
        return;
      }
      if (message is Map) {
        final type = message['type'];
        if (type == 'partial') {
          partialTranscriptNotifier.value = (message['text'] ?? '').toString();
        } else if (type == 'reply') {
          final id = message['id'] as int?;
          if (id != null) {
            final completer = _pending.remove(id);
            if (completer != null && !completer.isCompleted) {
              completer.complete(Map<String, dynamic>.from(message));
            }
          }
        }
      }
    });

    _isolate = await Isolate.spawn(_sttWorkerMain, port.sendPort);
    _workerSendPort = await readyCompleter.future.timeout(
      const Duration(seconds: 10),
    );
  }

  Future<Map<String, dynamic>> _sendAndWait(
    Object Function(int replyId) buildCmd, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final sp = _workerSendPort;
    if (sp == null) {
      throw StateError('STT isolate chưa sẵn sàng');
    }
    final id = _nextReplyId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    sp.send(buildCmd(id));
    return completer.future.timeout(timeout, onTimeout: () {
      _pending.remove(id);
      throw TimeoutException('STT isolate phản hồi quá lâu');
    });
  }

  Future<bool> startRecording(VoiceModelPaths paths) async {
    if (_isRecording) return true;
    final permitted = await _recorder.hasPermission();
    if (!permitted) return false;

    await ensureEngineLoaded(paths);
    partialTranscriptNotifier.value = '';
    amplitudeNotifier.value = 0.0;
    _hasResidualByte = false;
    _workerSendPort?.send(_WorkerResetCmd());

    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _isRecording = true;

    _audioSub = stream.listen(
      _onPcmChunk,
      onError: (_) {},
      cancelOnError: false,
    );
    return true;
  }

  void _onPcmChunk(Uint8List rawBytes) {
    if (rawBytes.isEmpty) return;

    Uint8List bytes = rawBytes;
    if (_hasResidualByte) {
      final merged = Uint8List(rawBytes.length + 1);
      merged[0] = _pcmResidual[0];
      merged.setRange(1, merged.length, rawBytes);
      bytes = merged;
      _hasResidualByte = false;
    }

    int usableLen = bytes.length;
    if (usableLen.isOdd) {
      _pcmResidual[0] = bytes[usableLen - 1];
      _hasResidualByte = true;
      usableLen -= 1;
    }
    if (usableLen < 2) return;

    final sampleCount = usableLen ~/ 2;
    final byteData = ByteData.sublistView(bytes, 0, usableLen);
    final floats = Float32List(sampleCount);
    double sumSq = 0.0;

    for (int i = 0; i < sampleCount; i++) {
      final s = byteData.getInt16(i * 2, Endian.little) / 32768.0;
      floats[i] = s;
      sumSq += s * s;
    }

    // Smooth RMS energy mapped into [0.0, 1.0] for the 60fps SwiftMemo waveform
    final rms = math.sqrt(sumSq / sampleCount);
    final normalized = ((rms * 6.5).clamp(0.0, 1.0));
    amplitudeNotifier.value =
        amplitudeNotifier.value * 0.35 + normalized * 0.65;

    _workerSendPort?.send(_WorkerAudioCmd(floats));
  }

  Future<String> stopAndFinalize() async {
    _isRecording = false;
    amplitudeNotifier.value = 0.0;
    try {
      await _audioSub?.cancel();
    } catch (_) {}
    _audioSub = null;

    try {
      await _recorder.stop();
    } catch (_) {}

    if (_workerSendPort == null) {
      return partialTranscriptNotifier.value.trim();
    }

    try {
      final res = await _sendAndWait(
        (id) => _WorkerFlushCmd(id),
        timeout: const Duration(seconds: 15),
      );
      if (res['ok'] == true) {
        final text = (res['text'] ?? '').toString().trim();
        partialTranscriptNotifier.value = text;
        return text;
      }
    } catch (_) {}
    return partialTranscriptNotifier.value.trim();
  }

  Future<void> cancelRecording() async {
    _isRecording = false;
    amplitudeNotifier.value = 0.0;
    partialTranscriptNotifier.value = '';
    try {
      await _audioSub?.cancel();
    } catch (_) {}
    _audioSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    _workerSendPort?.send(_WorkerResetCmd());
  }

  /// Releases the background isolate and ONNX recognizer to free RAM while
  /// keeping ValueNotifiers alive so [shared] remains reusable.
  Future<void> releaseEngine() async {
    await cancelRecording();
    try {
      if (_workerSendPort != null) {
        await _sendAndWait(
          (id) => _WorkerDisposeCmd(id),
          timeout: const Duration(seconds: 3),
        );
      }
    } catch (_) {}
    await _workerSub?.cancel();
    _workerSub = null;
    _mainReceivePort?.close();
    _mainReceivePort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _workerSendPort = null;
    _loadedLanguage = null;
    _pending.clear();
  }

  Future<void> dispose() async {
    await releaseEngine();
    try {
      await _recorder.dispose();
    } catch (_) {}
    amplitudeNotifier.dispose();
    partialTranscriptNotifier.dispose();
  }
}

import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'voice_audio_dsp.dart';
import 'voice_cloud_transcriber.dart';
import 'voice_model_manager.dart';

/// Pure helper used to detect silenced Android AudioRecord PCM16 buffers
/// (e.g., when AudioPolicyService zeroes capture right after permission grant).
@visibleForTesting
bool isPcmBufferAllZero(Uint8List bytes) {
  final int usableLen = bytes.length.isOdd ? bytes.length - 1 : bytes.length;
  if (usableLen < 2) return true;
  final ByteData byteData = ByteData.sublistView(bytes, 0, usableLen);
  for (int i = 0; i < usableLen; i += 2) {
    if (byteData.getInt16(i, Endian.little) != 0) {
      return false;
    }
  }
  return true;
}

class _ResumeLifecycleObserver with WidgetsBindingObserver {
  bool leftResumed = false;
  final Completer<void> resumedCompleter = Completer<void>();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      leftResumed = true;
    } else if (state == AppLifecycleState.resumed &&
        leftResumed &&
        !resumedCompleter.isCompleted) {
      resumedCompleter.complete();
    }
  }
}

/// Commands sent from the UI isolate to the STT worker isolate.
class _WorkerInitCmd {
  final VoiceModelPaths paths;
  final int replyId;
  _WorkerInitCmd(this.paths, this.replyId);
}

class _WorkerAudioCmd {
  final Float32List samples;
  final bool isLikelyVoice;
  _WorkerAudioCmd(this.samples, this.isLikelyVoice);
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
  final List<String> committedSegments = <String>[];
  String lastEmittedPartial = '';

  // Pre-roll buffer (~240 ms @ 16 kHz) so the opening consonant is preserved
  // when live speech starts.
  const int maxPreRollSamples = 3840;
  final List<Float32List> preRollChunks = <Float32List>[];
  int preRollSampleCount = 0;

  // Rolling live window (capped at last 10 s @ 16 kHz) for fast <0.5 s updates
  // before Silero VAD closes a segment.
  const int maxLiveSamples = 160000;
  final List<Float32List> liveChunks = <Float32List>[];
  int liveSampleCount = 0;
  int samplesSinceLiveDecode = 0;
  bool speechSeenInLive = false;
  bool liveDecodeScheduled = false;
  final Stopwatch liveDecodeClock = Stopwatch()..start();

  // Full session PCM ring (capped at 30 s @ 16 kHz) for offline fallback
  // normalization and optional online AI audio refinement.
  const int maxSessionSamples = 480000;
  final List<Float32List> sessionChunks = <Float32List>[];
  int sessionSampleCount = 0;
  double sessionMaxAbs = 0.0;

  Float32List mergeChunks(List<Float32List> chunks, int totalSamples) {
    final merged = Float32List(totalSamples);
    int offset = 0;
    for (final chunk in chunks) {
      final int copyLen = math.min(chunk.length, totalSamples - offset);
      if (copyLen <= 0) break;
      merged.setRange(offset, offset + copyLen, chunk);
      offset += copyLen;
    }
    return merged;
  }

  Float32List padSilence(Float32List samples, {int padSamples = 1920}) {
    final padded = Float32List(samples.length + padSamples * 2);
    padded.setRange(padSamples, padSamples + samples.length, samples);
    return padded;
  }

  void trimLiveChunks(int excess) {
    int remaining = excess;
    while (remaining > 0 && liveChunks.isNotEmpty) {
      final first = liveChunks.first;
      if (first.length <= remaining) {
        liveChunks.removeAt(0);
        liveSampleCount -= first.length;
        remaining -= first.length;
      } else {
        liveChunks[0] = Float32List.fromList(first.sublist(remaining));
        liveSampleCount -= remaining;
        remaining = 0;
      }
    }
  }

  void appendPreRoll(Float32List samples) {
    if (samples.isEmpty) return;
    preRollChunks.add(samples);
    preRollSampleCount += samples.length;
    int excess = preRollSampleCount - maxPreRollSamples;
    while (excess > 0 && preRollChunks.isNotEmpty) {
      final first = preRollChunks.first;
      if (first.length <= excess) {
        preRollChunks.removeAt(0);
        preRollSampleCount -= first.length;
        excess -= first.length;
      } else {
        preRollChunks[0] = Float32List.fromList(first.sublist(excess));
        preRollSampleCount -= excess;
        excess = 0;
      }
    }
  }

  void clearLiveState() {
    liveChunks.clear();
    liveSampleCount = 0;
    samplesSinceLiveDecode = 0;
    speechSeenInLive = false;
    preRollChunks.clear();
    preRollSampleCount = 0;
  }

  void clearSessionBuffers() {
    clearLiveState();
    sessionChunks.clear();
    sessionSampleCount = 0;
    sessionMaxAbs = 0.0;
    lastEmittedPartial = '';
  }

  void emitPartial(String combined) {
    final trimmed = combined.trim();
    if (trimmed.isEmpty || trimmed == lastEmittedPartial) return;
    lastEmittedPartial = trimmed;
    mainSendPort.send({
      'type': 'partial',
      'text': trimmed,
    });
  }

  void releaseNative() {
    try {
      recognizer?.free();
    } catch (_) {}
    recognizer = null;
    try {
      vad?.free();
    } catch (_) {}
    vad = null;
    committedSegments.clear();
    clearSessionBuffers();
  }

  String decodeBuffer(Float32List samples, {bool normalize = false}) {
    final activeRec = recognizer;
    if (activeRec == null || samples.length < 1600) return '';
    final Float32List prepared = normalize
        ? VoiceAudioPreprocessor.normalizeAudioForAsr(samples, padSilence: true)
        : padSilence(samples, padSamples: 1920);
    final stream = activeRec.createStream();
    try {
      stream.acceptWaveform(samples: prepared, sampleRate: 16000);
      activeRec.decode(stream);
      return activeRec.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  void drainVadSegments() {
    final activeVad = vad;
    final activeRec = recognizer;
    if (activeVad == null || activeRec == null) return;

    while (!activeVad.isEmpty()) {
      final seg = activeVad.front();
      activeVad.pop();
      if (seg.samples.isEmpty) continue;

      final text = decodeBuffer(seg.samples);
      if (text.isNotEmpty) {
        committedSegments.add(text);
        clearLiveState();
        emitPartial(committedSegments.join(' '));
      } else {
        clearLiveState();
      }
    }
  }

  void runLiveDecodeIfDue() {
    liveDecodeScheduled = false;
    if (!speechSeenInLive || liveSampleCount < 4480 || recognizer == null) {
      return;
    }
    try {
      final mergedLive = mergeChunks(liveChunks, liveSampleCount);
      final liveText = decodeBuffer(mergedLive);
      samplesSinceLiveDecode = 0;
      liveDecodeClock.reset();
      if (liveText.isNotEmpty) {
        final combined = <String>[
          ...committedSegments,
          liveText,
        ].join(' ');
        emitPartial(combined);
      }
    } catch (_) {}
  }

  void scheduleLiveDecode() {
    if (liveDecodeScheduled) return;
    if (!speechSeenInLive ||
        liveSampleCount < 4480 ||
        samplesSinceLiveDecode < 4800 ||
        liveDecodeClock.elapsedMilliseconds < 300) {
      return;
    }
    liveDecodeScheduled = true;
    Future<void>.microtask(runLiveDecodeIfDue);
  }

  sherpa.OfflineRecognizer buildRecognizer(
    sherpa.OfflineModelConfig modelConfig, {
    required String decodingMethod,
    int maxActivePaths = 4,
  }) {
    return sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
        model: modelConfig,
        decodingMethod: decodingMethod,
        maxActivePaths: maxActivePaths,
      ),
    );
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
            threshold: 0.22,
            minSilenceDuration: 0.30,
            minSpeechDuration: 0.10,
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
          try {
            // Do NOT pass hotwordsFile or bpeVocab: the shipped VI archive only
            // includes bpe.model (not bpe.vocab).
            recognizer = buildRecognizer(
              modelConfig,
              decodingMethod: 'modified_beam_search',
              maxActivePaths: 4,
            );
          } catch (_) {
            recognizer = buildRecognizer(
              modelConfig,
              decodingMethod: 'greedy_search',
            );
          }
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
          recognizer = buildRecognizer(
            modelConfig,
            decodingMethod: 'greedy_search',
          );
        }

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
      committedSegments.clear();
      clearSessionBuffers();
      liveDecodeClock.reset();
      try {
        vad?.reset();
      } catch (_) {}
      return;
    }

    if (message is _WorkerAudioCmd) {
      final activeVad = vad;
      if (activeVad == null) return;
      try {
        final samples = message.samples;
        if (sessionSampleCount < maxSessionSamples && samples.isNotEmpty) {
          final remaining = maxSessionSamples - sessionSampleCount;
          final slice = samples.length <= remaining
              ? samples
              : Float32List.fromList(samples.sublist(0, remaining));
          sessionChunks.add(slice);
          sessionSampleCount += slice.length;
          for (int i = 0; i < slice.length; i++) {
            final absVal = slice[i].abs();
            if (absVal > sessionMaxAbs) sessionMaxAbs = absVal;
          }
        }

        activeVad.acceptWaveform(samples);
        final bool vadDetected = activeVad.isDetected();
        drainVadSegments();

        if (vadDetected || message.isLikelyVoice) {
          if (!speechSeenInLive) {
            if (preRollChunks.isNotEmpty) {
              liveChunks.addAll(preRollChunks);
              liveSampleCount += preRollSampleCount;
              preRollChunks.clear();
              preRollSampleCount = 0;
            }
            speechSeenInLive = true;
          }
        }

        if (speechSeenInLive) {
          liveChunks.add(samples);
          liveSampleCount += samples.length;
          if (liveSampleCount > maxLiveSamples) {
            trimLiveChunks(liveSampleCount - maxLiveSamples);
          }
          samplesSinceLiveDecode += samples.length;
          scheduleLiveDecode();
        } else {
          appendPreRoll(samples);
        }
      } catch (_) {}
      return;
    }

    if (message is _WorkerFlushCmd) {
      try {
        vad?.flush();
        drainVadSegments();
        String fullText = committedSegments.join(' ').trim();

        // Recover any trailing quiet speech left uncommitted after VAD flush.
        if (fullText.isNotEmpty && speechSeenInLive && liveSampleCount >= 2400) {
          try {
            final mergedLive = mergeChunks(liveChunks, liveSampleCount);
            final tailText = decodeBuffer(mergedLive, normalize: true);
            if (tailText.isNotEmpty) {
              final normFull = fullText.toLowerCase();
              final normTail = tailText.toLowerCase();
              if (!normFull.endsWith(normTail) && !normFull.contains(normTail)) {
                fullText = '$fullText $tailText'.trim();
              }
            }
          } catch (_) {}
        }

        // Full-session normalized fallback when VAD yielded nothing.
        if (fullText.isEmpty && sessionSampleCount >= 2400 && sessionMaxAbs >= 0.002) {
          try {
            final mergedSession = mergeChunks(sessionChunks, sessionSampleCount);
            fullText = decodeBuffer(mergedSession, normalize: true);
          } catch (_) {}
        }

        TransferableTypedData? audioTransfer;
        if (sessionSampleCount >= 2400 && sessionMaxAbs >= 0.002) {
          final mergedSession = mergeChunks(sessionChunks, sessionSampleCount);
          final normalized = VoiceAudioPreprocessor.normalizeAudioForAsr(
            mergedSession,
            padSilence: false,
          );
          audioTransfer = TransferableTypedData.fromList(<TypedData>[normalized]);
        }

        committedSegments.clear();
        clearSessionBuffers();
        liveDecodeClock.reset();
        vad?.reset();
        mainSendPort.send({
          'type': 'reply',
          'id': message.replyId,
          'ok': true,
          'text': fullText,
          if (audioTransfer != null) 'audio': audioTransfer,
        });
      } catch (e) {
        committedSegments.clear();
        clearSessionBuffers();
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

  static const MethodChannel _nativeQueueChannel =
      MethodChannel('com.sangditoive.ezwallet/v2_native_queue');

  AudioRecorder? _recorder;
  StreamSubscription<RecordState>? _recorderStateSub;
  Object? _lastRecorderError;
  Completer<void>? _firstChunkCompleter;

  Isolate? _isolate;
  SendPort? _workerSendPort;
  ReceivePort? _mainReceivePort;
  StreamSubscription<dynamic>? _workerSub;
  StreamSubscription<Uint8List>? _audioSub;

  Future<void>? _spawnFuture;
  Future<void>? _initFuture;
  VoiceLanguage? _initializingLanguage;

  int _nextReplyId = 1;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  VoiceLanguage? _loadedLanguage;
  bool _isRecording = false;
  final Uint8List _pcmResidual = Uint8List(1);
  bool _hasResidualByte = false;
  final VoiceAudioPreprocessor _preprocessor = VoiceAudioPreprocessor();

  int _sessionToken = 0;
  int _receivedChunks = 0;
  int _receivedSamples = 0;
  int _nonZeroSamples = 0;
  bool _didRestartForSilence = false;
  bool _isBouncingRecorder = false;

  final ValueNotifier<double> amplitudeNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<String> partialTranscriptNotifier =
      ValueNotifier<String>('');

  bool get isRecording => _isRecording;
  VoiceLanguage? get loadedLanguage => _loadedLanguage;

  AudioRecorder _getOrCreateRecorder() {
    final existing = _recorder;
    if (existing != null) return existing;
    final created = AudioRecorder();
    _recorder = created;
    _attachRecorderStateListener(created);
    return created;
  }

  void _attachRecorderStateListener(AudioRecorder recorder) {
    _recorderStateSub?.cancel();
    _recorderStateSub = recorder.onStateChanged().listen(
      (_) {},
      onError: (Object error) {
        _lastRecorderError = error;
        final fc = _firstChunkCompleter;
        if (fc != null && !fc.isCompleted) {
          fc.completeError(error);
        }
      },
    );
  }

  /// Replaces the underlying [AudioRecorder] immediately so a wedged
  /// `record_android` semaphore from an earlier native error can never block
  /// subsequent recording attempts.
  Future<void> _recreateRecorder() async {
    try {
      await _audioSub?.cancel();
    } catch (_) {}
    _audioSub = null;

    try {
      await _recorderStateSub?.cancel();
    } catch (_) {}
    _recorderStateSub = null;

    final AudioRecorder? old = _recorder;
    final AudioRecorder fresh = AudioRecorder();
    _recorder = fresh;
    _lastRecorderError = null;
    _attachRecorderStateListener(fresh);

    if (old != null) {
      unawaited(
        old
            .dispose()
            .timeout(const Duration(seconds: 2))
            .catchError((_) {}),
      );
    }
  }

  Future<bool> hasMicPermission() async {
    return _getOrCreateRecorder().hasPermission();
  }

  /// Checks `RECORD_AUDIO` without launching the Android runtime permission
  /// dialog, so UI callers can avoid morphing into recording before permission
  /// is actually granted.
  Future<bool> isMicPermissionGrantedWithoutPrompt() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final bool? granted = await _nativeQueueChannel
          .invokeMethod<bool>('isMicrophonePermissionGranted');
      return granted == true;
    } catch (_) {
      return false;
    }
  }

  /// Requests microphone permission and, on Android, waits until the Activity
  /// has returned to `resumed` + completed one frame + short settle delay so
  /// Android 11+ AudioPolicyService/AppOps un-silences `AudioRecord`.
  Future<bool> requestMicPermissionAndWaitForResume() async {
    final observer = _ResumeLifecycleObserver();
    final binding = WidgetsBinding.instance;
    binding.addObserver(observer);
    try {
      bool granted = false;
      try {
        granted = await _getOrCreateRecorder()
            .hasPermission()
            .timeout(const Duration(seconds: 60));
      } catch (_) {
        await _recreateRecorder();
        return false;
      }

      if (granted && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        if (binding.lifecycleState != AppLifecycleState.resumed) {
          try {
            await observer.resumedCompleter.future
                .timeout(const Duration(milliseconds: 1200));
          } catch (_) {}
        }
        try {
          await binding.endOfFrame.timeout(const Duration(milliseconds: 300));
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 220));
      }
      return granted;
    } finally {
      binding.removeObserver(observer);
    }
  }

  Future<void> ensureEngineLoaded(VoiceModelPaths paths) async {
    if (_workerSendPort != null && _loadedLanguage == paths.language) {
      return;
    }

    while (_initFuture != null) {
      final inFlight = _initFuture!;
      final inFlightLang = _initializingLanguage;
      if (inFlightLang == paths.language) {
        await inFlight;
        if (_workerSendPort != null && _loadedLanguage == paths.language) {
          return;
        }
        break;
      } else {
        try {
          await inFlight;
        } catch (_) {}
      }
    }

    if (_workerSendPort != null && _loadedLanguage == paths.language) {
      return;
    }

    final completer = Completer<void>();
    _initFuture = completer.future;
    _initializingLanguage = paths.language;
    try {
      await _ensureIsolateSpawned();
      final res = await _sendAndWait(
        (id) => _WorkerInitCmd(paths, id),
        timeout: const Duration(seconds: 25),
      );
      if (res['ok'] != true) {
        throw StateError(
          res['error']?.toString() ??
              'Không thể khởi tạo bộ nhận diện giọng nói',
        );
      }
      _loadedLanguage = paths.language;
      completer.complete();
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      if (identical(_initFuture, completer.future)) {
        _initFuture = null;
        _initializingLanguage = null;
      }
    }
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
    if (_spawnFuture != null) {
      await _spawnFuture;
      return;
    }

    final completer = Completer<void>();
    _spawnFuture = completer.future;
    try {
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
            partialTranscriptNotifier.value =
                (message['text'] ?? '').toString();
          } else if (type == 'reply') {
            final id = message['id'] as int?;
            if (id != null) {
              final pendingCompleter = _pending.remove(id);
              if (pendingCompleter != null && !pendingCompleter.isCompleted) {
                pendingCompleter.complete(Map<String, dynamic>.from(message));
              }
            }
          }
        }
      });

      _isolate = await Isolate.spawn(_sttWorkerMain, port.sendPort);
      _workerSendPort = await readyCompleter.future.timeout(
        const Duration(seconds: 10),
      );
      completer.complete();
    } catch (e, st) {
      await _workerSub?.cancel();
      _workerSub = null;
      _mainReceivePort?.close();
      _mainReceivePort = null;
      _isolate?.kill(priority: Isolate.immediate);
      _isolate = null;
      _workerSendPort = null;
      completer.completeError(e, st);
      rethrow;
    } finally {
      if (identical(_spawnFuture, completer.future)) {
        _spawnFuture = null;
      }
    }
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

  Future<bool> startRecording(
    VoiceModelPaths paths, {
    bool skipPermissionCheck = false,
    bool freshlyGranted = false,
  }) async {
    if (_isRecording) return true;

    bool didFreshGrant = freshlyGranted;
    if (!skipPermissionCheck) {
      final alreadyPermitted = await isMicPermissionGrantedWithoutPrompt();
      if (!alreadyPermitted) {
        final permitted = await requestMicPermissionAndWaitForResume();
        if (!permitted) return false;
        didFreshGrant = true;
      }
    }

    await ensureEngineLoaded(paths);
    partialTranscriptNotifier.value = '';
    amplitudeNotifier.value = 0.0;
    _hasResidualByte = false;
    _preprocessor.reset();
    _receivedChunks = 0;
    _receivedSamples = 0;
    _nonZeroSamples = 0;
    _didRestartForSilence = false;
    _isBouncingRecorder = false;
    _lastRecorderError = null;
    final int mySession = ++_sessionToken;
    _workerSendPort?.send(_WorkerResetCmd());

    await _startPcmStreamWithRetry(
      sessionToken: mySession,
      freshlyGranted: didFreshGrant,
    );
    return true;
  }

  RecordConfig _buildRecordConfig(AndroidAudioSource source) {
    return RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: 16000,
      numChannels: 1,
      androidConfig: AndroidRecordConfig(
        audioSource: source,
        manageBluetooth: false,
      ),
    );
  }

  Future<void> _startPcmStreamWithRetry({
    required int sessionToken,
    required bool freshlyGranted,
  }) async {
    const List<AndroidAudioSource> attempts = <AndroidAudioSource>[
      AndroidAudioSource.voiceRecognition,
      AndroidAudioSource.mic,
    ];
    Object? lastError;

    for (int i = 0; i < attempts.length; i++) {
      if (sessionToken != _sessionToken) return;
      final source = attempts[i];
      if (i > 0) {
        await _recreateRecorder();
        await Future<void>.delayed(
          Duration(milliseconds: freshlyGranted ? 220 : 180),
        );
        if (sessionToken != _sessionToken) return;
      }

      _lastRecorderError = null;
      _receivedChunks = 0;
      _receivedSamples = 0;
      _nonZeroSamples = 0;
      _hasResidualByte = false;
      final firstChunkCompleter = Completer<void>();
      _firstChunkCompleter = firstChunkCompleter;

      try {
        final recorder = _getOrCreateRecorder();
        final stream = await recorder
            .startStream(_buildRecordConfig(source))
            .timeout(const Duration(seconds: 4));

        if (sessionToken != _sessionToken) {
          unawaited(_stopRecorderSafely());
          return;
        }

        _isRecording = true;
        _audioSub = stream.listen(
          (chunk) => _onPcmChunk(chunk, sessionToken),
          onError: (Object err) {
            _lastRecorderError = err;
            if (!firstChunkCompleter.isCompleted) {
              firstChunkCompleter.completeError(err);
            }
          },
          cancelOnError: false,
        );

        await firstChunkCompleter.future.timeout(
          const Duration(milliseconds: 700),
        );
        return;
      } catch (e) {
        lastError = _lastRecorderError ?? e;
        try {
          await _audioSub?.cancel();
        } catch (_) {}
        _audioSub = null;
        if (i == attempts.length - 1) {
          if (sessionToken == _sessionToken) {
            _isRecording = false;
          }
          await _recreateRecorder();
          if (lastError is TimeoutException && _lastRecorderError == null) {
            throw StateError(
              'Micro chưa gửi dữ liệu âm thanh. Vui lòng thử lại.',
            );
          }
          throw StateError(lastError.toString());
        }
      } finally {
        if (identical(_firstChunkCompleter, firstChunkCompleter)) {
          _firstChunkCompleter = null;
        }
      }
    }
  }

  /// Self-heals an Android AudioRecord stream that only emits all-zero samples
  /// (common right after the first runtime RECORD_AUDIO permission grant).
  Future<void> _bounceSilencedRecorder(int sessionToken) async {
    if (_isBouncingRecorder || !_isRecording || sessionToken != _sessionToken) {
      return;
    }
    _isBouncingRecorder = true;
    try {
      await _recreateRecorder();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!_isRecording || sessionToken != _sessionToken) return;

      _hasResidualByte = false;
      _preprocessor.reset();
      _receivedChunks = 0;
      _receivedSamples = 0;
      _nonZeroSamples = 0;
      _workerSendPort?.send(_WorkerResetCmd());

      final stream = await _getOrCreateRecorder()
          .startStream(_buildRecordConfig(AndroidAudioSource.mic))
          .timeout(const Duration(seconds: 4));

      if (!_isRecording || sessionToken != _sessionToken) {
        await _stopRecorderSafely();
        return;
      }

      _audioSub = stream.listen(
        (chunk) => _onPcmChunk(chunk, sessionToken),
        onError: (Object err) {
          _lastRecorderError = err;
        },
        cancelOnError: false,
      );
    } catch (_) {
      // Keep session alive; user can stop and retry cleanly.
    } finally {
      _isBouncingRecorder = false;
    }
  }

  void _onPcmChunk(Uint8List rawBytes, int sessionToken) {
    if (!_isRecording || sessionToken != _sessionToken || rawBytes.isEmpty) {
      return;
    }

    _receivedChunks++;
    final fc = _firstChunkCompleter;
    if (fc != null && !fc.isCompleted) {
      fc.complete();
    }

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
    final rawFloats = Float32List(sampleCount);
    int chunkNonZero = 0;

    for (int i = 0; i < sampleCount; i++) {
      final rawSample = byteData.getInt16(i * 2, Endian.little);
      if (rawSample != 0) chunkNonZero++;
      rawFloats[i] = rawSample / 32768.0;
    }

    _receivedSamples += sampleCount;
    _nonZeroSamples += chunkNonZero;

    if (!_didRestartForSilence &&
        _receivedChunks > 0 &&
        _receivedSamples >= 9600 &&
        _nonZeroSamples == 0) {
      _didRestartForSilence = true;
      unawaited(_bounceSilencedRecorder(sessionToken));
      return;
    }

    final processed = _preprocessor.processChunk(rawFloats);
    amplitudeNotifier.value =
        amplitudeNotifier.value * 0.30 + processed.uiAmplitude * 0.70;

    _workerSendPort?.send(
      _WorkerAudioCmd(processed.samples, processed.isLikelyVoice),
    );
  }

  Future<void> _stopRecorderSafely() async {
    try {
      await _audioSub?.cancel();
    } catch (_) {}
    _audioSub = null;

    bool needsRecreate = _lastRecorderError != null;
    final recorder = _recorder;
    if (recorder != null) {
      try {
        await recorder.stop().timeout(const Duration(milliseconds: 1200));
      } catch (_) {
        needsRecreate = true;
      }
    }
    if (needsRecreate) {
      await _recreateRecorder();
    }
  }

  Future<String> stopAndFinalize({
    bool allowCloudRefine = true,
    List<String> contextHints = const <String>[],
  }) async {
    _sessionToken++;
    _isRecording = false;
    amplitudeNotifier.value = 0.0;
    final fc = _firstChunkCompleter;
    if (fc != null && !fc.isCompleted) {
      fc.completeError(StateError('Recording stopped'));
    }
    _firstChunkCompleter = null;

    await _stopRecorderSafely();

    if (_workerSendPort == null) {
      return partialTranscriptNotifier.value.trim();
    }

    String offlineText = partialTranscriptNotifier.value.trim();
    Float32List? audioSamples;
    try {
      final res = await _sendAndWait(
        (id) => _WorkerFlushCmd(id),
        timeout: const Duration(seconds: 15),
      );
      if (res['ok'] == true) {
        offlineText = (res['text'] ?? '').toString().trim();
        if (offlineText.isNotEmpty) {
          partialTranscriptNotifier.value = offlineText;
        }
        final dynamic transfer = res['audio'];
        if (transfer is TransferableTypedData) {
          audioSamples = transfer.materialize().asFloat32List();
        }
      }
    } catch (_) {}

    if (allowCloudRefine &&
        audioSamples != null &&
        audioSamples.length >= 2400) {
      try {
        final bool refineEnabled =
            await VoiceModelManager.instance.getOnlineAudioRefine();
        if (refineEnabled) {
          final String? refined = await VoiceCloudTranscriber.transcribe(
            pcmSamples: audioSamples,
            language: _loadedLanguage ?? VoiceLanguage.vi,
            contextHints: contextHints,
          );
          if (refined != null && refined.isNotEmpty) {
            partialTranscriptNotifier.value = refined;
            return refined;
          }
        }
      } catch (_) {}
    }

    return offlineText;
  }

  Future<void> cancelRecording() async {
    _sessionToken++;
    _isRecording = false;
    _preprocessor.reset();
    amplitudeNotifier.value = 0.0;
    partialTranscriptNotifier.value = '';
    final fc = _firstChunkCompleter;
    if (fc != null && !fc.isCompleted) {
      fc.completeError(StateError('Recording cancelled'));
    }
    _firstChunkCompleter = null;

    await _stopRecorderSafely();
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
      await _recorderStateSub?.cancel();
    } catch (_) {}
    _recorderStateSub = null;
    try {
      await _recorder?.dispose().timeout(const Duration(seconds: 2));
    } catch (_) {}
    _recorder = null;
    amplitudeNotifier.dispose();
    partialTranscriptNotifier.dispose();
  }
}

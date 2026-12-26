import 'dart:math' as math;
import 'dart:typed_data';

/// Result of preprocessing one PCM chunk for live ASR and UI waveform animation.
class ProcessedAudioChunk {
  final Float32List samples;
  final double uiAmplitude;
  final double rms;
  final bool isLikelyVoice;

  const ProcessedAudioChunk({
    required this.samples,
    required this.uiAmplitude,
    required this.rms,
    required this.isLikelyVoice,
  });
}

/// Pure-Dart real-time audio preprocessor for 16 kHz mono speech capture:
/// 1. 1st-order high-pass filter (~85 Hz @ 16 kHz) to strip DC offset, handling
///    thumps, and AC/wind rumble.
/// 2. Adaptive ambient noise-floor tracker + asymmetric Software AGC (up to
///    +25 dB for quiet/whispered speech in quiet rooms, restrained in noisy rooms).
/// 3. Smooth soft-knee limiter so peaks stay strictly within `[-0.98, 0.98]`
///    without harsh clipping distortion.
class VoiceAudioPreprocessor {
  static const int sampleRate = 16000;
  static const int _frameSize = 320; // 20 ms @ 16 kHz
  static const double _hpAlpha = 0.9677; // ~85 Hz cutoff @ 16 kHz
  static const double _minNoiseFloor = 0.0006;
  static const double _maxNoiseFloor = 0.025;
  static const double _initialNoiseFloor = 0.0035;
  static const double _targetRms = 0.14; // ~ -17 dBFS
  static const double _maxGain = 18.0; // ~ +25 dB
  static const double _idleMaxGain = 2.5;
  static const double _limiterThreshold = 0.72;
  static const double _limiterHeadroom = 0.26; // 0.72 + 0.26 = 0.98

  double _hpPrevX = 0.0;
  double _hpPrevY = 0.0;
  double _noiseFloor = _initialNoiseFloor;
  double _currentGain = 1.0;

  double get noiseFloor => _noiseFloor;
  double get currentGain => _currentGain;

  void reset() {
    _hpPrevX = 0.0;
    _hpPrevY = 0.0;
    _noiseFloor = _initialNoiseFloor;
    _currentGain = 1.0;
  }

  /// Processes one normalized `[-1.0, 1.0]` PCM chunk and returns enhanced
  /// audio samples alongside responsive UI amplitude and speech hint.
  ProcessedAudioChunk processChunk(Float32List input) {
    if (input.isEmpty) {
      return ProcessedAudioChunk(
        samples: Float32List(0),
        uiAmplitude: 0.0,
        rms: 0.0,
        isLikelyVoice: false,
      );
    }

    final Float32List output = Float32List(input.length);
    double totalSumSq = 0.0;
    bool chunkHasVoice = false;

    for (int start = 0; start < input.length; start += _frameSize) {
      final int end = math.min(start + _frameSize, input.length);
      final int count = end - start;

      // 1. High-pass filter frame & measure pre-gain RMS.
      double frameSumSq = 0.0;
      for (int i = start; i < end; i++) {
        final double x = input[i];
        final double y = _hpAlpha * (_hpPrevY + x - _hpPrevX);
        _hpPrevX = x;
        _hpPrevY = y.isFinite ? y : 0.0;
        output[i] = _hpPrevY;
        frameSumSq += _hpPrevY * _hpPrevY;
      }
      final double frameRms = math.sqrt(frameSumSq / count);
      totalSumSq += frameSumSq;

      // 2. Adaptive noise-floor update.
      if (frameRms < _noiseFloor) {
        _noiseFloor = _noiseFloor * 0.90 + frameRms * 0.10;
      } else if (frameRms < _noiseFloor * 2.2) {
        _noiseFloor = _noiseFloor * 0.996 + frameRms * 0.004;
      }
      _noiseFloor = _noiseFloor.clamp(_minNoiseFloor, _maxNoiseFloor);

      // 3. Speech activity margin relative to ambient floor.
      final double voiceThreshold = math.max(0.0014, _noiseFloor * 1.85);
      final bool isVoiceFrame = frameRms > voiceThreshold;
      if (isVoiceFrame) chunkHasVoice = true;

      // 4. Target gain & asymmetric smoothing.
      final double desiredGain;
      final double smoothing;
      if (isVoiceFrame) {
        final double safeRms = math.max(frameRms, 0.0014);
        desiredGain = (_targetRms / safeRms).clamp(1.0, _maxGain);
        smoothing = desiredGain < _currentGain ? 0.38 : 0.24;
      } else {
        desiredGain = math.min(_currentGain, _idleMaxGain);
        smoothing = 0.04;
      }
      _currentGain += (desiredGain - _currentGain) * smoothing;
      if (!_currentGain.isFinite || _currentGain < 1.0) {
        _currentGain = 1.0;
      } else if (_currentGain > _maxGain) {
        _currentGain = _maxGain;
      }

      // 5. Apply smoothed gain + soft-knee limiter per sample.
      final double g = _currentGain;
      for (int i = start; i < end; i++) {
        output[i] = softLimit(output[i] * g);
      }
    }

    final double rms = math.sqrt(totalSumSq / input.length);
    final double uiAmplitude = computeUiAmplitude(rms, _noiseFloor);

    return ProcessedAudioChunk(
      samples: output,
      uiAmplitude: uiAmplitude,
      rms: rms,
      isLikelyVoice: chunkHasVoice,
    );
  }

  /// Responsive log/dB-style amplitude curve above the ambient noise floor so
  /// quiet speech still drives the Glyph Mound cleanly without idling high.
  static double computeUiAmplitude(double rms, double noiseFloor) {
    final double effective = rms - noiseFloor * 0.9;
    if (effective <= 0.0004) return 0.0;
    final double dbAboveFloor =
        20.0 * (math.log(effective / 0.0008) / math.ln10);
    // Map ~0 dB..+36 dB into [0.0, 1.0]
    return (dbAboveFloor / 36.0).clamp(0.0, 1.0);
  }

  /// Smooth soft-knee limiter clamping strictly to `[-0.98, 0.98]`.
  static double softLimit(double v) {
    if (!v.isFinite) return 0.0;
    final double av = v.abs();
    if (av <= _limiterThreshold) return v;
    final double excess = (av - _limiterThreshold) / _limiterHeadroom;
    final double limited =
        _limiterThreshold + _limiterHeadroom * _tanh(excess);
    final double clamped = limited > 0.98 ? 0.98 : limited;
    return v < 0.0 ? -clamped : clamped;
  }

  static double _tanh(double x) {
    if (x > 10.0) return 1.0;
    if (x < -10.0) return -1.0;
    final double e2x = math.exp(2.0 * x);
    return (e2x - 1.0) / (e2x + 1.0);
  }

  /// Offline active-frame RMS normalization for whole utterances before ASR.
  /// Leaves near-zero silence untouched, applies soft-knee limiting, and
  /// optionally pads leading/trailing silence (160 ms @ 16 kHz).
  static Float32List normalizeAudioForAsr(
    Float32List samples, {
    double targetRms = 0.12,
    double maxGain = 16.0,
    bool padSilence = true,
  }) {
    if (samples.isEmpty) {
      return Float32List(0);
    }

    double peak = 0.0;
    for (int i = 0; i < samples.length; i++) {
      final double av = samples[i].abs();
      if (av.isFinite && av > peak) peak = av;
    }

    const int padSamples = 2560; // 160 ms @ 16 kHz
    final int outLen = samples.length + (padSilence ? padSamples * 2 : 0);
    final int offset = padSilence ? padSamples : 0;

    if (peak < 0.0008) {
      return Float32List(outLen);
    }

    // Compute active-frame RMS (top 40% energy 20 ms frames).
    final List<double> frameRmsList = <double>[];
    for (int start = 0; start < samples.length; start += _frameSize) {
      final int end = math.min(start + _frameSize, samples.length);
      final int count = end - start;
      double sumSq = 0.0;
      for (int i = start; i < end; i++) {
        final double s = samples[i];
        if (s.isFinite) sumSq += s * s;
      }
      frameRmsList.add(math.sqrt(sumSq / count));
    }
    frameRmsList.sort();
    final int startIdx = (frameRmsList.length * 0.6).floor().clamp(
          0,
          math.max(0, frameRmsList.length - 1),
        );
    double activeSum = 0.0;
    int activeCount = 0;
    for (int i = startIdx; i < frameRmsList.length; i++) {
      activeSum += frameRmsList[i];
      activeCount++;
    }
    final double activeRms =
        activeCount > 0 ? activeSum / activeCount : peak * 0.5;
    final double gain =
        activeRms > 0.0005 ? (targetRms / activeRms).clamp(1.0, maxGain) : 1.0;

    final Float32List out = Float32List(outLen);
    for (int i = 0; i < samples.length; i++) {
      out[offset + i] = softLimit(samples[i] * gain);
    }
    return out;
  }

  /// Encodes normalized 16 kHz mono float samples into a standard 44-byte
  /// RIFF/WAVE PCM16 buffer. Optionally trims leading/trailing silence while
  /// preserving a 140 ms safety margin on both ends (reduces Whisper silence
  /// hallucinations). Returns an empty [Uint8List] if too short or silent.
  static Uint8List buildWav16kMonoPcm16(
    Float32List samples, {
    bool trimSilence = true,
  }) {
    if (samples.length < 2400) return Uint8List(0);

    int startSample = 0;
    int endSample = samples.length;

    if (trimSilence) {
      final List<double> frameRms = <double>[];
      for (int s = 0; s < samples.length; s += _frameSize) {
        final int e = math.min(s + _frameSize, samples.length);
        double sumSq = 0.0;
        for (int i = s; i < e; i++) {
          final double v = samples[i];
          if (v.isFinite) sumSq += v * v;
        }
        frameRms.add(math.sqrt(sumSq / (e - s)));
      }
      final List<double> sorted = List<double>.from(frameRms)..sort();
      final double maxRms = sorted.isEmpty ? 0.0 : sorted.last;
      if (maxRms < 0.002) return Uint8List(0);

      final double floorEst = sorted[sorted.length ~/ 5];
      if (floorEst <= maxRms * 0.35) {
        final double thresh =
            math.max(0.004, math.max(floorEst * 2.0, maxRms * 0.08));

        int firstActiveFrame = -1;
        int lastActiveFrame = -1;
        for (int f = 0; f < frameRms.length; f++) {
          if (frameRms[f] >= thresh) {
            if (firstActiveFrame == -1) firstActiveFrame = f;
            lastActiveFrame = f;
          }
        }
        if (firstActiveFrame == -1 || lastActiveFrame == -1) {
          return Uint8List(0);
        }
        const int marginSamples = 2240; // 140 ms @ 16 kHz
        startSample =
            math.max(0, firstActiveFrame * _frameSize - marginSamples);
        endSample = math.min(
          samples.length,
          (lastActiveFrame + 1) * _frameSize + marginSamples,
        );
      }
    } else {
      double peak = 0.0;
      for (int i = 0; i < samples.length; i++) {
        final double av = samples[i].abs();
        if (av.isFinite && av > peak) peak = av;
      }
      if (peak < 0.002) return Uint8List(0);
    }

    final int numSamples = endSample - startSample;
    if (numSamples < 2400) return Uint8List(0);

    final int dataBytes = numSamples * 2;
    final Uint8List wav = Uint8List(44 + dataBytes);
    final ByteData header = ByteData.sublistView(wav, 0, 44);

    // RIFF chunk descriptor
    wav[0] = 0x52; // R
    wav[1] = 0x49; // I
    wav[2] = 0x46; // F
    wav[3] = 0x46; // F
    header.setUint32(4, 36 + dataBytes, Endian.little);
    wav[8] = 0x57; // W
    wav[9] = 0x41; // A
    wav[10] = 0x56; // V
    wav[11] = 0x45; // E

    // fmt subchunk
    wav[12] = 0x66; // f
    wav[13] = 0x6D; // m
    wav[14] = 0x74; // t
    wav[15] = 0x20; // space
    header.setUint32(16, 16, Endian.little); // PCM subchunk size
    header.setUint16(20, 1, Endian.little); // AudioFormat = PCM
    header.setUint16(22, 1, Endian.little); // NumChannels = 1
    header.setUint32(24, sampleRate, Endian.little); // SampleRate
    header.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
    header.setUint16(32, 2, Endian.little); // BlockAlign
    header.setUint16(34, 16, Endian.little); // BitsPerSample

    // data subchunk
    wav[36] = 0x64; // d
    wav[37] = 0x61; // a
    wav[38] = 0x74; // t
    wav[39] = 0x61; // a
    header.setUint32(40, dataBytes, Endian.little);

    final ByteData pcm = ByteData.sublistView(wav, 44);
    for (int i = 0; i < numSamples; i++) {
      final double raw = samples[startSample + i];
      final double clamped = raw.isFinite ? raw.clamp(-1.0, 1.0) : 0.0;
      final int s16 = (clamped * 32767.0).round().clamp(-32768, 32767);
      pcm.setInt16(i * 2, s16, Endian.little);
    }

    return wav;
  }
}

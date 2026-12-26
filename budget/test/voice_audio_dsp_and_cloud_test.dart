import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/voice/voice_audio_dsp.dart';
import 'package:budget/v2_core/voice/voice_cloud_transcriber.dart';
import 'package:budget/v2_core/voice/voice_model_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

double _rms(Float32List samples, {int start = 0}) {
  if (samples.length <= start) return 0.0;
  double sumSq = 0.0;
  final int n = samples.length - start;
  for (int i = start; i < samples.length; i++) {
    sumSq += samples[i] * samples[i];
  }
  return math.sqrt(sumSq / n);
}

double _peak(Float32List samples) {
  double p = 0.0;
  for (final s in samples) {
    final av = s.abs();
    if (av > p) p = av;
  }
  return p;
}

Float32List _sineWave({
  required int count,
  required double freqHz,
  required double amplitude,
  double dcOffset = 0.0,
}) {
  final out = Float32List(count);
  for (int i = 0; i < count; i++) {
    out[i] = dcOffset +
        amplitude * math.sin(2.0 * math.pi * freqHz * i / 16000.0);
  }
  return out;
}

void main() {
  group('VoiceAudioPreprocessor DSP', () {
    test('Attenuates DC offset and 30Hz low-frequency hum', () {
      final dsp = VoiceAudioPreprocessor();
      final input = _sineWave(
        count: 6400, // 400 ms
        freqHz: 30.0,
        amplitude: 0.15,
        dcOffset: 0.25,
      );
      final out = dsp.processChunk(input);

      // After filter settles (last 200 ms), DC bias should be removed and 30Hz
      // should be strongly attenuated relative to input amplitude + DC.
      double mean = 0.0;
      const int settleStart = 3200;
      for (int i = settleStart; i < out.samples.length; i++) {
        mean += out.samples[i];
      }
      mean /= (out.samples.length - settleStart);
      expect(mean.abs(), lessThan(0.02));
      expect(_peak(out.samples), lessThanOrEqualTo(0.98));
    });

    test('Boosts quiet/whispered speech cleanly without NaN or clipping', () {
      final dsp = VoiceAudioPreprocessor();
      // Feed quiet ambient silence first so noise floor adapts low.
      dsp.processChunk(_sineWave(count: 3200, freqHz: 400, amplitude: 0.0005));

      // Quiet speech (~ -46 dBFS peak = 0.005)
      final quiet = _sineWave(count: 8000, freqHz: 320, amplitude: 0.005);
      final out = dsp.processChunk(quiet);

      expect(out.isLikelyVoice, isTrue);
      expect(out.uiAmplitude, greaterThan(0.15));
      for (final s in out.samples) {
        expect(s.isFinite, isTrue);
      }
      // Tail half should be boosted near target level while staying bounded.
      final tailRms = _rms(out.samples, start: 4000);
      expect(tailRms, greaterThanOrEqualTo(0.045));
      expect(_peak(out.samples), lessThanOrEqualTo(0.98));
    });

    test('Soft-limits loud speech peaks safely below 0.99', () {
      final dsp = VoiceAudioPreprocessor();
      final loud = _sineWave(count: 6400, freqHz: 350, amplitude: 0.85);
      final out = dsp.processChunk(loud);

      expect(_peak(out.samples), lessThanOrEqualTo(0.99));
      expect(out.isLikelyVoice, isTrue);
      expect(out.uiAmplitude, greaterThan(0.5));
    });

    test('Does not over-amplify steady low ambient noise', () {
      final dsp = VoiceAudioPreprocessor();
      final noise = _sineWave(count: 16000, freqHz: 250, amplitude: 0.0025);
      final out = dsp.processChunk(noise);

      expect(dsp.currentGain, lessThanOrEqualTo(3.0));
      expect(_rms(out.samples, start: 8000), lessThan(0.02));
    });

    test('normalizeAudioForAsr boosts quiet audio and handles silence safely', () {
      final silent = Float32List(4800);
      final normSilent = VoiceAudioPreprocessor.normalizeAudioForAsr(silent);
      expect(normSilent.length, 4800 + 2560 * 2);
      expect(_peak(normSilent), 0.0);

      final quiet = _sineWave(count: 6400, freqHz: 400, amplitude: 0.008);
      final normQuiet = VoiceAudioPreprocessor.normalizeAudioForAsr(quiet);
      expect(normQuiet.length, 6400 + 2560 * 2);
      expect(_rms(normQuiet, start: 2560), greaterThan(0.05));
      expect(_peak(normQuiet), lessThanOrEqualTo(0.98));
    });
  });

  group('buildWav16kMonoPcm16', () {
    test('Writes valid 44-byte RIFF/WAVE header and trims outer silence', () {
      // 0.5s silence + 0.5s speech + 0.5s silence = 24000 samples (1.5s)
      final samples = Float32List(24000);
      for (int i = 8000; i < 16000; i++) {
        samples[i] = 0.25 * math.sin(2.0 * math.pi * 440.0 * i / 16000.0);
      }

      final wav = VoiceAudioPreprocessor.buildWav16kMonoPcm16(samples);
      expect(wav.length, greaterThan(44));
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
      expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');

      final header = ByteData.sublistView(wav, 0, 44);
      expect(header.getUint16(20, Endian.little), 1); // PCM
      expect(header.getUint16(22, Endian.little), 1); // mono
      expect(header.getUint32(24, Endian.little), 16000); // 16 kHz
      expect(header.getUint16(34, Endian.little), 16); // 16-bit

      final dataBytes = header.getUint32(40, Endian.little);
      expect(wav.length, 44 + dataBytes);
      // Should trim outer silence while keeping ~140ms safety margin on both ends
      final trimmedSamples = dataBytes ~/ 2;
      expect(trimmedSamples, greaterThan(8000));
      expect(trimmedSamples, lessThan(24000));
    });

    test('Preserves continuous speech clips without leading/trailing silence', () {
      final continuous = _sineWave(count: 16000, freqHz: 350, amplitude: 0.25);
      final wav = VoiceAudioPreprocessor.buildWav16kMonoPcm16(continuous);
      expect(wav.length, 44 + 16000 * 2);
    });

    test('Returns empty bytes for pure silence or very short clips', () {
      expect(
        VoiceAudioPreprocessor.buildWav16kMonoPcm16(Float32List(16000)),
        isEmpty,
      );
      expect(
        VoiceAudioPreprocessor.buildWav16kMonoPcm16(
          _sineWave(count: 1000, freqHz: 440, amplitude: 0.3),
        ),
        isEmpty,
      );
    });
  });

  group('VoiceCloudTranscriber', () {
    test('sanitizeCloudTranscript rejects hallucinations and prompt echoes', () {
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript(
          'Cảm ơn các bạn đã theo dõi video này!',
        ),
        isNull,
      );
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript('Thanks for watching.'),
        isNull,
      );
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript('Hãy subscribe kênh nhé'),
        isNull,
      );
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript(
          'Giao dịch tài chính tiếng Việt: nghìn, ngàn, triệu',
        ),
        isNull,
      );
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript('[Music]'),
        isNull,
      );
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript('...'),
        isNull,
      );
      expect(
        VoiceCloudTranscriber.sanitizeCloudTranscript('  "Ăn phở bò 55 nghìn"  '),
        'Ăn phở bò 55 nghìn',
      );
    });

    test('Transcribes via Groq whisper-large-v3-turbo mock client', () async {
      Uri? capturedUri;
      String? capturedAuth;
      String? capturedBody;

      final mockClient = MockClient((http.Request req) async {
        capturedUri = req.url;
        capturedAuth = req.headers['authorization'];
        capturedBody = utf8.decode(req.bodyBytes, allowMalformed: true);
        return http.Response(
          jsonEncode(<String, String>{'text': 'Cà phê Highlands 65 nghìn'}),
          200,
          headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
        );
      });

      final audio = _sineWave(count: 16000, freqHz: 350, amplitude: 0.25);
      final text = await VoiceCloudTranscriber.transcribe(
        pcmSamples: audio,
        language: VoiceLanguage.vi,
        slotsOverride: const <AiApiSlot>[
          AiApiSlot(
            id: 'g1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_key_123456',
          ),
        ],
        client: mockClient,
        skipConnectivityCheck: true,
        contextHints: const <String>['Highlands', 'Momo'],
      );

      expect(text, 'Cà phê Highlands 65 nghìn');
      expect(
        capturedUri.toString(),
        'https://api.groq.com/openai/v1/audio/transcriptions',
      );
      expect(capturedAuth, 'Bearer gsk_test_key_123456');
      expect(capturedBody, contains('whisper-large-v3-turbo'));
      expect(capturedBody, contains('Highlands'));
    });

    test('Transcribes via Gemini inline audio mock client', () async {
      Uri? capturedUri;
      Map<String, dynamic>? capturedPayload;

      final mockClient = MockClient((http.Request req) async {
        capturedUri = req.url;
        capturedPayload = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'candidates': <Map<String, dynamic>>[
              <String, dynamic>{
                'content': <String, dynamic>{
                  'parts': <Map<String, dynamic>>[
                    <String, dynamic>{'text': 'Đổ xăng 80 nghìn'},
                  ],
                },
              },
            ],
          }),
          200,
          headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
        );
      });

      final audio = _sineWave(count: 16000, freqHz: 350, amplitude: 0.25);
      final text = await VoiceCloudTranscriber.transcribe(
        pcmSamples: audio,
        language: VoiceLanguage.vi,
        slotsOverride: const <AiApiSlot>[
          AiApiSlot(
            id: 'gem1',
            provider: AiProviderType.gemini,
            apiKey: 'AIza_test_key_123456',
          ),
        ],
        client: mockClient,
        skipConnectivityCheck: true,
      );

      expect(text, 'Đổ xăng 80 nghìn');
      expect(capturedUri.toString(), contains('gemini-2.5-flash-lite:generateContent'));
      expect(capturedPayload, isNotNull);
    });

    test('Returns null gracefully on HTTP error and timeout', () async {
      final errorClient = MockClient((http.Request req) async {
        return http.Response('{"error":"rate_limit"}', 429);
      });

      final audio = _sineWave(count: 16000, freqHz: 350, amplitude: 0.25);
      final errResult = await VoiceCloudTranscriber.transcribe(
        pcmSamples: audio,
        language: VoiceLanguage.vi,
        slotsOverride: const <AiApiSlot>[
          AiApiSlot(
            id: 'g1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_key_123456',
          ),
        ],
        client: errorClient,
        skipConnectivityCheck: true,
      );
      expect(errResult, isNull);

      final slowClient = MockClient((http.Request req) async {
        await Future<void>.delayed(const Duration(milliseconds: 900));
        return http.Response(jsonEncode({'text': 'Too late'}), 200);
      });

      final sw = Stopwatch()..start();
      final timeoutResult = await VoiceCloudTranscriber.transcribe(
        pcmSamples: audio,
        language: VoiceLanguage.vi,
        slotsOverride: const <AiApiSlot>[
          AiApiSlot(
            id: 'g1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_key_123456',
          ),
        ],
        client: slowClient,
        timeout: const Duration(milliseconds: 350),
        skipConnectivityCheck: true,
      );
      sw.stop();
      expect(timeoutResult, isNull);
      expect(sw.elapsedMilliseconds, lessThan(850));
    });
  });
}

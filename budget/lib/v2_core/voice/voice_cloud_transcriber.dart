import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/demoModeManager.dart';
import '../ai/ai_provider_config.dart';
import 'voice_audio_dsp.dart';
import 'voice_model_manager.dart';

/// Fast, optional online audio transcription refinement reusing EZWallet's
/// existing [AiProviderConfig] slots (`Groq` -> `OpenAI` -> `Gemini`).
///
/// Always enforces a strict total deadline ([defaultTimeout] = 2.5s), checks
/// network connectivity first, trims silence before upload, and sanitizes
/// Whisper/LLM hallucinations so offline recognition stays seamlessly reliable.
class VoiceCloudTranscriber {
  const VoiceCloudTranscriber._();

  static const Duration defaultTimeout = Duration(milliseconds: 2500);
  static const int maxWavBytes = 3500000; // 3.5 MB safety cap

  static const List<String> _hallucinationPhrases = <String>[
    'cảm ơn các bạn đã theo dõi',
    'cảm ơn các bạn đã xem',
    'cảm ơn bạn đã xem',
    'hãy subscribe',
    'đăng ký kênh',
    'hẹn gặp lại các bạn',
    'ghiền mì gõ',
    'la la school',
    'thanks for watching',
    'thank you for watching',
    'subtitles by',
    'amara.org',
    'please subscribe',
    'like and subscribe',
  ];

  /// Transcribes [pcmSamples] (16 kHz mono float32) via the fastest configured
  /// audio-capable AI provider. Returns `null` when offline, unconfigured,
  /// in Demo Mode, timed out, or if the output looks like a hallucination.
  static Future<String?> transcribe({
    required Float32List pcmSamples,
    required VoiceLanguage language,
    SharedPreferences? prefs,
    List<AiApiSlot>? slotsOverride,
    List<String> contextHints = const <String>[],
    http.Client? client,
    Duration timeout = defaultTimeout,
    bool skipConnectivityCheck = false,
  }) async {
    if (DemoModeManager.isActive) return null;
    if (pcmSamples.length < 2400) return null;

    if (!skipConnectivityCheck) {
      try {
        final results = await Connectivity().checkConnectivity();
        if (results.isEmpty ||
            results.every((r) => r == ConnectivityResult.none)) {
          return null;
        }
      } catch (_) {
        // Proceed if connectivity plugin is unavailable on this platform.
      }
    }

    final Uint8List wavBytes =
        VoiceAudioPreprocessor.buildWav16kMonoPcm16(pcmSamples);
    if (wavBytes.isEmpty || wavBytes.length > maxWavBytes) {
      return null;
    }

    final SharedPreferences? sp =
        prefs ?? (slotsOverride != null ? null : await _tryGetPrefs());
    final List<AiApiSlot> rawSlots =
        slotsOverride ?? AiProviderConfig.activeSlots(sp);

    final List<AiApiSlot> audioSlots = rawSlots
        .where((s) =>
            s.enabled &&
            s.isConfigured &&
            (s.provider == AiProviderType.groq ||
                s.provider == AiProviderType.openai ||
                s.provider == AiProviderType.gemini))
        .toList();

    if (audioSlots.isEmpty) return null;

    // Prioritize Groq (whisper-large-v3-turbo ~200-450ms), then OpenAI, then Gemini.
    int priorityOf(AiProviderType p) {
      switch (p) {
        case AiProviderType.groq:
          return 0;
        case AiProviderType.openai:
          return 1;
        case AiProviderType.gemini:
          return 2;
        default:
          return 9;
      }
    }

    audioSlots.sort(
      (a, b) => priorityOf(a.provider).compareTo(priorityOf(b.provider)),
    );

    final String prompt = buildPrompt(language, contextHints);
    final Stopwatch deadline = Stopwatch()..start();
    final bool ownsClient = client == null;
    final http.Client activeClient = client ?? http.Client();

    try {
      for (final slot in audioSlots) {
        final Duration remaining = timeout - deadline.elapsed;
        if (remaining.inMilliseconds < 250) {
          break;
        }

        String? raw;
        try {
          switch (slot.provider) {
            case AiProviderType.groq:
              raw = await _transcribeOpenAiStyle(
                httpClient: activeClient,
                uri: _resolveAudioEndpoint(slot),
                apiKey: slot.apiKey.trim(),
                model: 'whisper-large-v3-turbo',
                wavBytes: wavBytes,
                languageCode: language.code,
                prompt: prompt,
                timeout: remaining,
              );
              break;
            case AiProviderType.openai:
              raw = await _transcribeOpenAiStyle(
                httpClient: activeClient,
                uri: _resolveAudioEndpoint(slot),
                apiKey: slot.apiKey.trim(),
                model: 'gpt-4o-mini-transcribe',
                wavBytes: wavBytes,
                languageCode: language.code,
                prompt: prompt,
                timeout: remaining,
              );
              if (raw == null &&
                  (timeout - deadline.elapsed).inMilliseconds >= 350) {
                raw = await _transcribeOpenAiStyle(
                  httpClient: activeClient,
                  uri: _resolveAudioEndpoint(slot),
                  apiKey: slot.apiKey.trim(),
                  model: 'whisper-1',
                  wavBytes: wavBytes,
                  languageCode: language.code,
                  prompt: prompt,
                  timeout: timeout - deadline.elapsed,
                );
              }
              break;
            case AiProviderType.gemini:
              raw = await _transcribeGemini(
                httpClient: activeClient,
                apiKey: slot.apiKey.trim(),
                wavBytes: wavBytes,
                language: language,
                prompt: prompt,
                timeout: remaining,
              );
              break;
            default:
              continue;
          }
        } catch (_) {
          // Swallow network/timeout errors and try next slot or fall back offline.
          continue;
        }

        if (raw == null) continue;
        final String? clean = sanitizeCloudTranscript(raw, prompt: prompt);
        if (clean != null) return clean;
      }
      return null;
    } finally {
      if (ownsClient) {
        activeClient.close();
      }
    }
  }

  static Future<SharedPreferences?> _tryGetPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Uri _resolveAudioEndpoint(AiApiSlot slot) {
    final String customBase = slot.baseUrl.trim();
    final String raw = customBase.isNotEmpty
        ? customBase
        : slot.provider.defaultEndpoint;
    final String cleaned = raw.replaceAll(RegExp(r'/+$'), '');
    if (cleaned.endsWith('/audio/transcriptions')) {
      return Uri.parse(cleaned);
    }
    if (cleaned.endsWith('/chat/completions')) {
      return Uri.parse(
        '${cleaned.substring(0, cleaned.length - '/chat/completions'.length)}/audio/transcriptions',
      );
    }
    if (cleaned.endsWith('/v1')) {
      return Uri.parse('$cleaned/audio/transcriptions');
    }
    return Uri.parse('$cleaned/audio/transcriptions');
  }

  /// Builds a concise domain prompt (<= 220 chars) biasing currency units and
  /// common Vietnamese/English financial vocabulary.
  @visibleForTesting
  static String buildPrompt(
    VoiceLanguage language,
    List<String> contextHints,
  ) {
    final String base = language == VoiceLanguage.vi
        ? 'Giao dịch tài chính tiếng Việt: nghìn, ngàn, triệu, trăm, củ, cành, lít, k, chuyển khoản, tiền mặt, Momo, Vietcombank, Techcombank, BIDV, Shopee, Grab.'
        : 'Personal finance expense entry: dollars, cash, card, transfer, coffee, lunch, grocery, Uber, Grab, Amazon.';

    final List<String> cleanHints = <String>[];
    for (final raw in contextHints) {
      final h = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (h.isEmpty || h.length > 24) continue;
      if (!base.toLowerCase().contains(h.toLowerCase())) {
        cleanHints.add(h);
      }
      if (cleanHints.length >= 6) break;
    }

    final String combined =
        cleanHints.isEmpty ? base : '$base ${cleanHints.join(', ')}.';
    if (combined.length <= 220) return combined;
    return combined.substring(0, 220).trimRight();
  }

  static Future<String?> _transcribeOpenAiStyle({
    required http.Client httpClient,
    required Uri uri,
    required String apiKey,
    required String model,
    required Uint8List wavBytes,
    required String languageCode,
    required String prompt,
    required Duration timeout,
  }) async {
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..fields['model'] = model
      ..fields['language'] = languageCode
      ..fields['temperature'] = '0'
      ..fields['response_format'] = 'json'
      ..fields['prompt'] = prompt
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          wavBytes,
          filename: 'voice.wav',
        ),
      );

    final streamed = await httpClient.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }

    final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map) {
      final text = decoded['text'];
      if (text is String) return text;
    }
    return null;
  }

  static Future<String?> _transcribeGemini({
    required http.Client httpClient,
    required String apiKey,
    required Uint8List wavBytes,
    required VoiceLanguage language,
    required String prompt,
    required Duration timeout,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent',
    );
    final instruction = language == VoiceLanguage.vi
        ? 'Chép lại chính xác nguyên văn tiếng Việt trong đoạn ghi âm này. Chỉ trả về đúng câu nói, không giải thích, không thêm dấu ngoặc kép. Nếu không có tiếng nói rõ ràng, trả về chuỗi rỗng. Gợi ý từ vựng: $prompt'
        : 'Transcribe this audio verbatim in English. Return only the spoken text with no explanation or quotes. If silent or unclear, return empty text. Vocabulary hint: $prompt';

    final body = jsonEncode(<String, dynamic>{
      'contents': <Map<String, dynamic>>[
        <String, dynamic>{
          'parts': <Map<String, dynamic>>[
            <String, dynamic>{'text': instruction},
            <String, dynamic>{
              'inlineData': <String, dynamic>{
                'mimeType': 'audio/wav',
                'data': base64Encode(wavBytes),
              },
            },
          ],
        },
      ],
      'generationConfig': <String, dynamic>{
        'temperature': 0.0,
        'maxOutputTokens': 160,
      },
    });

    final response = await httpClient
        .post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: body,
        )
        .timeout(timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }

    final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map) {
      final candidates = decoded['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        final first = candidates.first;
        if (first is Map && first['content'] is Map) {
          final parts = first['content']['parts'];
          if (parts is List && parts.isNotEmpty) {
            final text = parts.first is Map ? parts.first['text'] : null;
            if (text is String) return text;
          }
        }
      }
    }
    return null;
  }

  /// Cleans cloud ASR output and rejects common Whisper silence hallucinations
  /// or verbatim echoes of the domain prompt.
  @visibleForTesting
  static String? sanitizeCloudTranscript(String raw, {String? prompt}) {
    var text = raw.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    if (text.isEmpty) return null;

    // Strip wrapping quotes occasionally returned by multimodal LLMs.
    if (text.length >= 2 &&
        ((text.startsWith('"') && text.endsWith('"')) ||
            (text.startsWith('“') && text.endsWith('”')))) {
      text = text.substring(1, text.length - 1).trim();
    }
    text = text.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (text.isEmpty) return null;

    final String lower = text.toLowerCase();

    // Reject bracketed non-speech captions like "[Music]" or "(silence)".
    if (RegExp(r'^[\[\(].*[\]\)]$').hasMatch(text)) {
      return null;
    }

    // Reject common silence hallucinations.
    for (final phrase in _hallucinationPhrases) {
      if (lower.contains(phrase)) {
        return null;
      }
    }

    // Reject verbatim prompt echo.
    if (lower.contains('giao dịch tài chính tiếng việt') ||
        lower.contains('personal finance expense entry')) {
      return null;
    }
    if (prompt != null && prompt.trim().isNotEmpty) {
      final normPrompt = prompt.trim().toLowerCase();
      if (lower == normPrompt ||
          (lower.length >= 24 && normPrompt.startsWith(lower))) {
        return null;
      }
    }

    // Reject punctuation-only output.
    if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(text)) {
      return null;
    }

    return text;
  }
}

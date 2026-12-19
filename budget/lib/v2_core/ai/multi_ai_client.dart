import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_provider_config.dart';

class MultiAiJsonResult {
  final Map<String, dynamic> json;
  final AiProviderType provider;
  final String providerLabel;
  final String model;
  final bool usedFallback;

  const MultiAiJsonResult({
    required this.json,
    required this.provider,
    required this.providerLabel,
    required this.model,
    required this.usedFallback,
  });
}

class AiSlotTestResult {
  final bool ok;
  final String message;
  final String? model;

  const AiSlotTestResult({
    required this.ok,
    required this.message,
    this.model,
  });
}

/// Unified multi-provider AI client supporting up to 3 API slots across
/// Groq, Google Gemini, OpenAI, OpenRouter, Anthropic Claude, and Custom
/// OpenAI-compatible endpoints, with automatic failover and JSON extraction.
class MultiAiClient {
  final List<AiApiSlot> slots;
  final http.Client? client;
  final Duration timeout;

  const MultiAiClient({
    required this.slots,
    this.client,
    this.timeout = const Duration(seconds: 20),
  });

  factory MultiAiClient.fromPrefs(
    SharedPreferences? prefs, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 20),
  }) {
    return MultiAiClient(
      slots: AiProviderConfig.activeSlots(prefs),
      client: client,
      timeout: timeout,
    );
  }

  List<AiApiSlot> get _usableSlots =>
      slots.where((s) => s.enabled && s.isConfigured).take(kMaxAiApiSlots).toList();

  bool get isConfigured => _usableSlots.isNotEmpty;

  /// Sends a text-only JSON completion request across enabled slots in order.
  Future<MultiAiJsonResult> postJsonCompletion({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.1,
    int maxTokens = 1600,
  }) async {
    return _executeAcrossSlots(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      imageBytes: null,
      mimeType: null,
      temperature: temperature,
      maxTokens: maxTokens,
    );
  }

  /// Sends a vision + text JSON completion request across enabled slots.
  /// If a slot rejects vision payloads (e.g. model doesn't support images),
  /// falls back to text-only if [userPrompt] still carries OCR text.
  Future<MultiAiJsonResult> postVisionJsonCompletion({
    required String systemPrompt,
    required String userPrompt,
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
    double temperature = 0.1,
    int maxTokens = 1400,
  }) async {
    return _executeAcrossSlots(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      imageBytes: imageBytes,
      mimeType: mimeType,
      temperature: temperature,
      maxTokens: maxTokens,
    );
  }

  /// Verifies a single API slot with a tiny JSON ping request.
  Future<AiSlotTestResult> testSlot(AiApiSlot slot) async {
    if (!slot.isConfigured) {
      return const AiSlotTestResult(
        ok: false,
        message: 'API key hoặc URL chưa hợp lệ.',
      );
    }
    final probe = MultiAiClient(
      slots: [slot.copyWith(enabled: true)],
      client: client,
      timeout: const Duration(seconds: 12),
    );
    try {
      final res = await probe.postJsonCompletion(
        systemPrompt: 'Reply strictly with JSON: {"ok":true}',
        userPrompt: 'ping',
        maxTokens: 64,
      );
      return AiSlotTestResult(
        ok: true,
        model: res.model,
        message: 'Kết nối ${slot.provider.displayName} OK (${res.model})',
      );
    } catch (e) {
      final cleaned =
          AiProviderConfig.redactSecrets(e.toString(), [slot.apiKey]);
      return AiSlotTestResult(ok: false, message: cleaned);
    }
  }

  Future<MultiAiJsonResult> _executeAcrossSlots({
    required String systemPrompt,
    required String userPrompt,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
  }) async {
    final active = _usableSlots;
    if (active.isEmpty) {
      throw StateError('No active AI API slot configured');
    }

    final ownsClient = client == null;
    final activeClient = client ?? http.Client();
    final secretKeys = active.map((e) => e.apiKey).toList();
    Object? lastError;

    try {
      for (var slotIndex = 0; slotIndex < active.length; slotIndex++) {
        final slot = active[slotIndex];
        final models = imageBytes != null ? slot.visionModels : slot.textModels;

        for (final model in models) {
          try {
            final text = await _callSlotModel(
              httpClient: activeClient,
              slot: slot,
              model: model,
              systemPrompt: systemPrompt,
              userPrompt: userPrompt,
              imageBytes: imageBytes,
              mimeType: mimeType,
              temperature: temperature,
              maxTokens: maxTokens,
            );
            final decoded = decodeJsonObject(text);
            return MultiAiJsonResult(
              json: decoded,
              provider: slot.provider,
              providerLabel: slot.effectiveLabel,
              model: model,
              usedFallback: slotIndex > 0,
            );
          } catch (e) {
            lastError = StateError(
              AiProviderConfig.redactSecrets(e.toString(), secretKeys),
            );
          }
        }
      }
      throw lastError ?? StateError('All configured AI API slots failed');
    } finally {
      if (ownsClient) {
        activeClient.close();
      }
    }
  }

  Future<String> _callSlotModel({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
  }) async {
    switch (slot.provider) {
      case AiProviderType.gemini:
        return _callGemini(
          httpClient: httpClient,
          slot: slot,
          model: model,
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: temperature,
          maxTokens: maxTokens,
        );
      case AiProviderType.anthropic:
        return _callAnthropic(
          httpClient: httpClient,
          slot: slot,
          model: model,
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: temperature,
          maxTokens: maxTokens,
        );
      case AiProviderType.groq:
      case AiProviderType.openai:
      case AiProviderType.openrouter:
      case AiProviderType.custom:
        return _callOpenAiCompatible(
          httpClient: httpClient,
          slot: slot,
          model: model,
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: temperature,
          maxTokens: maxTokens,
        );
    }
  }

  Uri _resolveOpenAiEndpoint(AiApiSlot slot) {
    if (slot.provider != AiProviderType.custom) {
      return Uri.parse(slot.provider.defaultEndpoint);
    }
    var raw = slot.baseUrl.trim();
    if (!raw.endsWith('/chat/completions')) {
      raw = raw.replaceAll(RegExp(r'/+$'), '');
      if (raw.endsWith('/v1')) {
        raw = '$raw/chat/completions';
      } else {
        raw = '$raw/v1/chat/completions';
      }
    }
    return Uri.parse(raw);
  }

  Future<String> _callOpenAiCompatible({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
  }) async {
    final uri = _resolveOpenAiEndpoint(slot);
    final dynamic userContent;
    if (imageBytes != null) {
      final b64 = base64Encode(imageBytes);
      final safeMime = mimeType ?? 'image/jpeg';
      userContent = <Map<String, dynamic>>[
        {'type': 'text', 'text': userPrompt},
        {
          'type': 'image_url',
          'image_url': {'url': 'data:$safeMime;base64,$b64'},
        },
      ];
    } else {
      userContent = userPrompt;
    }

    final body = <String, dynamic>{
      'model': model,
      'temperature': temperature,
      'max_tokens': maxTokens,
      'response_format': const {'type': 'json_object'},
      'messages': <Map<String, dynamic>>[
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userContent},
      ],
    };

    final headers = <String, String>{
      'Authorization': 'Bearer ${slot.apiKey.trim()}',
      'Content-Type': 'application/json',
      if (slot.provider == AiProviderType.openrouter)
        'X-Title': 'EZWallet',
    };

    final response = await httpClient
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw StateError(
        '${slot.provider.displayName} HTTP ${response.statusCode}: ${AiProviderConfig.redactSecrets(response.body, [slot.apiKey])}',
      );
    }

    final decoded = _safeDecodeBody(response);
    if (decoded is Map<String, dynamic>) {
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final first = choices.first;
        if (first is Map && first['message'] is Map) {
          final content = first['message']['content'];
          if (content != null) return content.toString();
        }
      }
    }
    throw FormatException(
        'Unexpected ${slot.provider.displayName} response shape');
  }

  Future<String> _callGemini({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
  }) async {
    final uri = Uri.parse(
      '${slot.provider.defaultEndpoint}/$model:generateContent?key=${Uri.encodeQueryComponent(slot.apiKey.trim())}',
    );

    final parts = <Map<String, dynamic>>[
      {'text': userPrompt},
      if (imageBytes != null)
        {
          'inline_data': {
            'mime_type': mimeType ?? 'image/jpeg',
            'data': base64Encode(imageBytes),
          },
        },
    ];

    final body = <String, dynamic>{
      'system_instruction': {
        'parts': [
          {'text': systemPrompt}
        ],
      },
      'contents': [
        {'role': 'user', 'parts': parts},
      ],
      'generationConfig': {
        'temperature': temperature,
        'maxOutputTokens': maxTokens,
        'responseMimeType': 'application/json',
      },
    };

    final response = await httpClient
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw StateError(
        'Gemini HTTP ${response.statusCode}: ${AiProviderConfig.redactSecrets(response.body, [slot.apiKey])}',
      );
    }

    final decoded = _safeDecodeBody(response);
    if (decoded is Map<String, dynamic>) {
      final candidates = decoded['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        final content = candidates.first['content'];
        if (content is Map && content['parts'] is List) {
          final textParts = (content['parts'] as List)
              .whereType<Map>()
              .map((p) => p['text']?.toString() ?? '')
              .where((t) => t.isNotEmpty)
              .join('\n');
          if (textParts.isNotEmpty) return textParts;
        }
      }
    }
    throw const FormatException('Unexpected Gemini response shape');
  }

  Future<String> _callAnthropic({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
  }) async {
    final uri = Uri.parse(slot.provider.defaultEndpoint);

    final userContent = <Map<String, dynamic>>[
      if (imageBytes != null)
        {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': mimeType ?? 'image/jpeg',
            'data': base64Encode(imageBytes),
          },
        },
      {'type': 'text', 'text': userPrompt},
    ];

    final body = <String, dynamic>{
      'model': model,
      'max_tokens': maxTokens,
      'temperature': temperature,
      'system': systemPrompt,
      'messages': [
        {'role': 'user', 'content': userContent},
      ],
    };

    final response = await httpClient
        .post(
          uri,
          headers: <String, String>{
            'x-api-key': slot.apiKey.trim(),
            'anthropic-version': '2023-06-01',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw StateError(
        'Anthropic HTTP ${response.statusCode}: ${AiProviderConfig.redactSecrets(response.body, [slot.apiKey])}',
      );
    }

    final decoded = _safeDecodeBody(response);
    if (decoded is Map<String, dynamic>) {
      final content = decoded['content'];
      if (content is List && content.isNotEmpty) {
        final text = content
            .whereType<Map>()
            .where((b) => b['type'] == 'text')
            .map((b) => b['text']?.toString() ?? '')
            .join('\n')
            .trim();
        if (text.isNotEmpty) return text;
      }
    }
    throw const FormatException('Unexpected Anthropic response shape');
  }

  static dynamic _safeDecodeBody(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return jsonDecode(response.body);
    }
  }

  /// Robustly extracts the first JSON object from model text (handles markdown
  /// code fences and stray leading/trailing prose).
  static Map<String, dynamic> decodeJsonObject(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      final start = cleaned.indexOf('{');
      final end = cleaned.lastIndexOf('}');
      if (start >= 0 && end > start) {
        final slice = cleaned.substring(start, end + 1);
        final decoded = jsonDecode(slice);
        if (decoded is Map<String, dynamic>) return decoded;
      }
      rethrow;
    }
    throw const FormatException('AI JSON root is not an object');
  }
}

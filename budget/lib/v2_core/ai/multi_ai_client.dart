import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/demoModeManager.dart';
import 'ai_provider_config.dart';
import 'ai_quota_service.dart';

/// Clean exception type for AI API errors (avoids `Bad state: Bad state:` prefixes).
class AiProviderException implements Exception {
  final String message;
  final int? statusCode;
  final bool isAuthError;
  final bool isModelUnavailable;
  final bool isBadParameter;

  const AiProviderException(
    this.message, {
    this.statusCode,
    this.isAuthError = false,
    this.isModelUnavailable = false,
    this.isBadParameter = false,
  });

  factory AiProviderException.fromHttp({
    required String providerName,
    required int statusCode,
    required String rawBody,
    required List<String> secretKeys,
  }) {
    final redacted = AiProviderConfig.redactSecrets(rawBody, secretKeys);
    final compact = redacted.replaceAll(RegExp(r'\s+'), ' ').trim();
    final lower = compact.toLowerCase();

    final isAuth = statusCode == 401 || statusCode == 403;
    final isModelMissing = statusCode == 404 ||
        lower.contains('model_not_found') ||
        lower.contains('does not exist') ||
        lower.contains('decommissioned') ||
        lower.contains('deprecated') ||
        lower.contains('not found for api version') ||
        lower.contains('model is not available') ||
        lower.contains('no longer available') ||
        (lower.contains('model') && lower.contains('not supported'));
    final isBadParam = !isModelMissing &&
        statusCode == 400 &&
        (lower.contains('response_format') ||
            lower.contains('json_object') ||
            lower.contains('responsemimetype') ||
            lower.contains('response_mime_type') ||
            lower.contains('temperature') ||
            lower.contains('max_tokens') ||
            lower.contains('max_completion_tokens') ||
            lower.contains('system_instruction') ||
            lower.contains('json'));

    final friendlyDetail = _extractApiErrorMessage(compact);
    return AiProviderException(
      '$providerName HTTP $statusCode: $friendlyDetail',
      statusCode: statusCode,
      isAuthError: isAuth,
      isModelUnavailable: isModelMissing,
      isBadParameter: isBadParam,
    );
  }

  static String _extractApiErrorMessage(String compactBody) {
    try {
      final decoded = jsonDecode(compactBody);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] != null) {
          final msg = err['message'].toString().trim();
          if (msg.isNotEmpty) return msg;
        }
        if (err is String && err.trim().isNotEmpty) {
          return err.trim();
        }
        if (decoded['message'] != null) {
          final msg = decoded['message'].toString().trim();
          if (msg.isNotEmpty) return msg;
        }
      }
    } catch (_) {}
    if (compactBody.length > 260) {
      return '${compactBody.substring(0, 260)}...';
    }
    return compactBody;
  }

  @override
  String toString() => message;
}

/// A single prior conversation turn passed to [MultiAiClient.postChatJsonCompletion].
class AiChatTurn {
  /// `'user'` or `'assistant'`.
  final String role;
  final String content;

  const AiChatTurn({
    required this.role,
    required this.content,
  });
}

class MultiAiJsonResult {
  final Map<String, dynamic> json;
  final AiProviderType provider;
  final String providerLabel;
  final String model;
  final bool usedFallback;
  final bool usedModelAutoDiscovery;
  final int tokensUsed;

  const MultiAiJsonResult({
    required this.json,
    required this.provider,
    required this.providerLabel,
    required this.model,
    required this.usedFallback,
    this.usedModelAutoDiscovery = false,
    this.tokensUsed = 0,
  });
}

class AiSlotTestResult {
  final bool ok;
  final String message;
  final String? model;
  final bool usedAutoFallback;

  const AiSlotTestResult({
    required this.ok,
    required this.message,
    this.model,
    this.usedAutoFallback = false,
  });
}

/// Unified multi-provider AI client supporting up to 3 API slots across
/// Groq, Google Gemini, OpenAI, OpenRouter, Anthropic Claude, and Custom
/// OpenAI-compatible endpoints, with live `/models` auto-discovery,
/// parameter fallback, automatic failover, and JSON extraction.
class MultiAiClient {
  /// Maximum raw image bytes sent to Groq vision endpoints (Groq caps base64 data URLs at ~4 MB).
  static const int _groqMaxRawImageBytes = 2900000;

  /// In-memory cache mapping (provider, baseUrl, key fingerprint, modality) -> last working model.
  static final Map<String, String> _workingModelCache = {};

  /// Clears cached discovered model selections (useful for tests or account switches).
  static void clearModelCache() => _workingModelCache.clear();

  final List<AiApiSlot> slots;
  final http.Client? client;
  final Duration timeout;
  final SharedPreferences? usagePrefs;

  const MultiAiClient({
    required this.slots,
    this.client,
    this.timeout = const Duration(seconds: 20),
    this.usagePrefs,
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
      usagePrefs: prefs,
    );
  }

  List<AiApiSlot> get _usableSlots =>
      slots.where((s) => s.enabled && s.isConfigured).take(kMaxAiApiSlots).toList();

  bool get isConfigured => _usableSlots.isNotEmpty;

  static String _cacheKey(AiApiSlot slot, {required bool isVision}) {
    final k = slot.apiKey.trim();
    final keySig = k.length <= 8
        ? k
        : '${k.substring(0, 4)}:${k.substring(k.length - 4)}';
    return '${slot.provider.id}|${slot.baseUrl.trim()}|$keySig|${isVision ? 'v' : 't'}';
  }

  /// Sends a text-only JSON completion request across enabled slots in order.
  Future<MultiAiJsonResult> postJsonCompletion({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.1,
    int maxTokens = 1600,
  }) async {
    if (DemoModeManager.isActive) {
      throw const AiProviderException(
        'AI API calls are disabled while in Demo Mode.',
      );
    }
    return _executeAcrossSlots(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      history: const [],
      imageBytes: null,
      mimeType: null,
      temperature: temperature,
      maxTokens: maxTokens,
    );
  }

  /// Sends a multi-turn chat JSON completion request across enabled slots in order.
  Future<MultiAiJsonResult> postChatJsonCompletion({
    required String systemPrompt,
    required List<AiChatTurn> history,
    required String userPrompt,
    double temperature = 0.2,
    int maxTokens = 1400,
  }) async {
    if (DemoModeManager.isActive) {
      throw const AiProviderException(
        'AI chat API calls are disabled while in Demo Mode.',
      );
    }
    return _executeAcrossSlots(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      history: history,
      imageBytes: null,
      mimeType: null,
      temperature: temperature,
      maxTokens: maxTokens,
    );
  }

  /// Sends a vision + text JSON completion request across enabled slots.
  Future<MultiAiJsonResult> postVisionJsonCompletion({
    required String systemPrompt,
    required String userPrompt,
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
    double temperature = 0.1,
    int maxTokens = 1400,
  }) async {
    if (DemoModeManager.isActive) {
      throw const AiProviderException(
        'AI vision API calls are disabled while in Demo Mode.',
      );
    }
    return _executeAcrossSlots(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      history: const [],
      imageBytes: imageBytes,
      mimeType: mimeType,
      temperature: temperature,
      maxTokens: maxTokens,
    );
  }

  /// Verifies a single API slot with a lightweight JSON ping request.
  /// Automatically discovers live models if default/pinned models are deprecated.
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
      timeout: const Duration(seconds: 15),
    );
    try {
      final res = await probe.postJsonCompletion(
        systemPrompt: 'Reply strictly with JSON: {"ok":true}',
        userPrompt: 'ping json',
        // Generous budget so reasoning/thinking models (e.g. Gemini 2.5+/3.x) don't truncate before JSON output.
        maxTokens: 512,
      );
      final pinnedModel = slot.model.trim();
      final autoSwitched = res.usedModelAutoDiscovery ||
          (pinnedModel.isNotEmpty && res.model != pinnedModel);
      final msg = autoSwitched
          ? 'Kết nối ${slot.provider.displayName} OK (tự chuyển sang ${res.model})'
          : 'Kết nối ${slot.provider.displayName} OK (${res.model})';
      return AiSlotTestResult(
        ok: true,
        model: res.model,
        usedAutoFallback: autoSwitched,
        message: msg,
      );
    } catch (e) {
      final cleaned =
          AiProviderConfig.redactSecrets(_cleanErrorText(e), [slot.apiKey]);
      return AiSlotTestResult(ok: false, message: cleaned);
    }
  }

  static String _cleanErrorText(Object e) {
    if (e is AiProviderException) return e.message;
    var text = e.toString().trim();
    while (text.startsWith('Bad state: ')) {
      text = text.substring('Bad state: '.length).trim();
    }
    return text;
  }

  Future<MultiAiJsonResult> _executeAcrossSlots({
    required String systemPrompt,
    required String userPrompt,
    required List<AiChatTurn> history,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
  }) async {
    final active = _usableSlots;
    if (active.isEmpty) {
      throw const AiProviderException('No active AI API slot configured');
    }

    final ownsClient = client == null;
    final activeClient = client ?? http.Client();
    final secretKeys = active.map((e) => e.apiKey).toList();
    final isVision = imageBytes != null;
    Object? lastError;

    try {
      for (var slotIndex = 0; slotIndex < active.length; slotIndex++) {
        final slot = active[slotIndex];

        if (isVision &&
            slot.provider == AiProviderType.groq &&
            imageBytes.length > _groqMaxRawImageBytes) {
          lastError = AiProviderException(
            'Groq Vision: ảnh quá lớn (${(imageBytes.length / 1024 / 1024).toStringAsFixed(1)} MB > giới hạn 2.9 MB).',
          );
          continue;
        }

        final key = _cacheKey(slot, isVision: isVision);
        final cachedModel = _workingModelCache[key];
        final baseModels = isVision ? slot.visionModels : slot.textModels;
        final orderedCandidates = <String>[
          if (cachedModel != null && cachedModel.isNotEmpty) cachedModel,
          ...baseModels,
        ];
        final triedModels = <String>{};
        var discoveryAttempted = false;
        var slotAuthFailed = false;

        Future<MultiAiJsonResult?> tryModelList(
          List<String> models, {
          required bool fromDiscovery,
        }) async {
          for (final model in models) {
            if (!triedModels.add(model)) continue;
            try {
              final callRes = await _callSlotModel(
                httpClient: activeClient,
                slot: slot,
                model: model,
                systemPrompt: systemPrompt,
                userPrompt: userPrompt,
                history: history,
                imageBytes: imageBytes,
                mimeType: mimeType,
                temperature: temperature,
                maxTokens: maxTokens,
                secretKeys: secretKeys,
              );
              final decoded = decodeJsonObject(callRes.text);
              _workingModelCache[key] = model;
              return MultiAiJsonResult(
                json: decoded,
                provider: slot.provider,
                providerLabel: slot.effectiveLabel,
                model: model,
                usedFallback: slotIndex > 0,
                usedModelAutoDiscovery: fromDiscovery,
                tokensUsed: callRes.tokensUsed,
              );
            } catch (e) {
              if (e is AiProviderException) {
                lastError = e;
                if (cachedModel == model && e.isModelUnavailable) {
                  _workingModelCache.remove(key);
                }
                if (e.isAuthError) {
                  slotAuthFailed = true;
                  return null;
                }
                // Trigger live `/models` discovery immediately when a model is deprecated/missing
                // rather than wasting calls on more dead hardcoded names.
                if (e.isModelUnavailable && !discoveryAttempted) {
                  discoveryAttempted = true;
                  final discovered = await _discoverLiveModels(
                    httpClient: activeClient,
                    slot: slot,
                    isVision: isVision,
                    secretKeys: secretKeys,
                  );
                  if (discovered.isNotEmpty) {
                    final hit = await tryModelList(
                      discovered,
                      fromDiscovery: true,
                    );
                    if (hit != null) return hit;
                    if (slotAuthFailed) return null;
                  }
                }
              } else {
                lastError = AiProviderException(
                  AiProviderConfig.redactSecrets(_cleanErrorText(e), secretKeys),
                );
              }
            }
          }
          return null;
        }

        final result = await tryModelList(
          orderedCandidates,
          fromDiscovery: false,
        );
        if (result != null) return result;
      }

      throw lastError ??
          const AiProviderException('All configured AI API slots failed');
    } finally {
      if (ownsClient) {
        activeClient.close();
      }
    }
  }

  Future<List<String>> _discoverLiveModels({
    required http.Client httpClient,
    required AiApiSlot slot,
    required bool isVision,
    required List<String> secretKeys,
  }) async {
    try {
      switch (slot.provider) {
        case AiProviderType.gemini:
          return _discoverGeminiModels(httpClient, slot, isVision: isVision);
        case AiProviderType.anthropic:
          return _discoverAnthropicModels(httpClient, slot);
        case AiProviderType.groq:
        case AiProviderType.openai:
        case AiProviderType.openrouter:
        case AiProviderType.custom:
          return _discoverOpenAiCompatibleModels(
            httpClient,
            slot,
            isVision: isVision,
          );
      }
    } catch (_) {
      return const [];
    }
  }

  Uri? _resolveModelsEndpoint(AiApiSlot slot) {
    final chatUri = _resolveOpenAiEndpoint(slot);
    final path = chatUri.path;
    final String modelsPath;
    if (path.endsWith('/chat/completions')) {
      modelsPath =
          '${path.substring(0, path.length - '/chat/completions'.length)}/models';
    } else if (path.endsWith('/v1')) {
      modelsPath = '$path/models';
    } else {
      modelsPath = '${path.replaceAll(RegExp(r'/+$'), '')}/models';
    }
    return chatUri.replace(path: modelsPath, queryParameters: const {});
  }

  Future<List<String>> _discoverOpenAiCompatibleModels(
    http.Client httpClient,
    AiApiSlot slot, {
    required bool isVision,
  }) async {
    final uri = _resolveModelsEndpoint(slot);
    if (uri == null) return const [];
    final response = await httpClient
        .get(
          uri,
          headers: <String, String>{
            'Authorization': 'Bearer ${slot.apiKey.trim()}',
            if (slot.provider == AiProviderType.openrouter)
              'X-Title': 'EZWallet',
          },
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return const [];
    final decoded = _safeDecodeBody(response);
    if (decoded is! Map) return const [];
    final data = decoded['data'];
    if (data is! List) return const [];

    final candidates = <_ScoredModel>[];
    for (final entry in data) {
      if (entry is! Map) continue;
      final id = (entry['id'] ?? '').toString().trim();
      if (id.isEmpty || _isExcludedModelId(id)) continue;

      if (slot.provider == AiProviderType.openrouter && isVision) {
        final arch = entry['architecture'];
        final modality =
            arch is Map ? (arch['modality'] ?? '').toString().toLowerCase() : '';
        if (modality.isNotEmpty && !modality.contains('image')) continue;
      }

      if (isVision &&
          slot.provider != AiProviderType.openrouter &&
          slot.provider != AiProviderType.custom &&
          !_looksVisionCapable(id, slot.provider)) {
        continue;
      }

      candidates.add(
        _ScoredModel(
          id: id,
          score: _scoreModelId(id, slot.provider, isVision: isVision),
        ),
      );
    }

    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.map((e) => e.id).take(6).toList();
  }

  Future<List<String>> _discoverGeminiModels(
    http.Client httpClient,
    AiApiSlot slot, {
    required bool isVision,
  }) async {
    final uri = Uri.parse(slot.provider.defaultEndpoint);
    final response = await httpClient
        .get(
          uri,
          headers: <String, String>{
            'x-goog-api-key': slot.apiKey.trim(),
          },
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return const [];
    final decoded = _safeDecodeBody(response);
    if (decoded is! Map) return const [];
    final models = decoded['models'];
    if (models is! List) return const [];

    final candidates = <_ScoredModel>[];
    for (final entry in models) {
      if (entry is! Map) continue;
      final methods = entry['supportedGenerationMethods'];
      if (methods is List && !methods.contains('generateContent')) continue;
      var id = (entry['name'] ?? '').toString().trim();
      if (id.startsWith('models/')) {
        id = id.substring('models/'.length);
      }
      if (id.isEmpty || _isExcludedModelId(id)) continue;
      final lower = id.toLowerCase();
      if (!lower.contains('gemini') && !lower.contains('gemma')) continue;
      if (lower.contains('thinking-exp') || lower.contains('robotics')) {
        continue;
      }
      candidates.add(
        _ScoredModel(
          id: id,
          score: _scoreModelId(id, AiProviderType.gemini, isVision: isVision),
        ),
      );
    }

    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.map((e) => e.id).take(6).toList();
  }

  Future<List<String>> _discoverAnthropicModels(
    http.Client httpClient,
    AiApiSlot slot,
  ) async {
    final uri = Uri.parse('https://api.anthropic.com/v1/models');
    final response = await httpClient
        .get(
          uri,
          headers: <String, String>{
            'x-api-key': slot.apiKey.trim(),
            'anthropic-version': '2023-06-01',
          },
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return const [];
    final decoded = _safeDecodeBody(response);
    if (decoded is! Map) return const [];
    final data = decoded['data'];
    if (data is! List) return const [];

    final candidates = <_ScoredModel>[];
    for (final entry in data) {
      if (entry is! Map) continue;
      final id = (entry['id'] ?? '').toString().trim();
      if (id.isEmpty || _isExcludedModelId(id)) continue;
      candidates.add(
        _ScoredModel(
          id: id,
          score: _scoreModelId(id, AiProviderType.anthropic, isVision: false),
        ),
      );
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.map((e) => e.id).take(6).toList();
  }

  static bool _isExcludedModelId(String id) {
    final l = id.toLowerCase();
    const blockedFragments = [
      'whisper',
      'tts',
      'orpheus',
      'speech',
      'audio',
      'realtime',
      'transcribe',
      'embed',
      'moderation',
      'guard',
      'safety',
      'safeguard',
      'rerank',
      'imagen',
      'veo',
      'sora',
      'dall-e',
      'image-gen',
      'gpt-image',
      '-image',
      'lyria',
      'music',
      'aqa',
      'bison',
      'gecko',
      'search',
      'codex',
      'computer-use',
      'deep-research',
      'compound-mini',
      'playai',
      'distil-whisper',
      'native-audio',
      'live-',
    ];
    for (final frag in blockedFragments) {
      if (l.contains(frag)) return true;
    }
    return false;
  }

  static bool _looksVisionCapable(String id, AiProviderType provider) {
    final l = id.toLowerCase();
    if (provider == AiProviderType.gemini) return l.contains('gemini');
    if (provider == AiProviderType.anthropic) return l.contains('claude');
    const hints = [
      'vision',
      '-vl',
      'vl-',
      'scout',
      'maverick',
      'qwen3.8',
      'qwen3-vl',
      'qwen2.5-vl',
      'gpt-4o',
      'gpt-4.1',
      'gpt-5',
      'gpt-6',
      'pixtral',
      'llava',
      'gemma-4',
      'gemma-3',
      'gemini',
      'claude',
    ];
    return hints.any(l.contains);
  }

  static int _scoreModelId(
    String id,
    AiProviderType provider, {
    required bool isVision,
  }) {
    final l = id.toLowerCase();
    var score = 0;

    // Prefer fast/efficient/flash/mini tiers suitable for receipt OCR & notification QA.
    if (l.contains('flash-lite')) score += 65;
    if (l.contains('flash')) score += 55;
    if (l.contains('luna')) score += 60;
    if (l.contains('terra')) score += 50;
    if (l.contains('haiku')) score += 55;
    if (l.contains('mini')) score += 40;
    if (l.contains('nano')) score += 38;
    if (l.contains('instant')) score += 35;
    if (l.contains('gpt-oss-120b')) score += 60;
    if (l.contains('gpt-oss-20b')) score += 55;
    if (l.contains('qwen3.8')) score += 58;
    if (l.contains('sonnet')) score += 35;
    if (l.contains(':free')) score += 45;
    if (l == 'openrouter/free') score += 70;
    if (isVision && (l.contains('vision') || l.contains('vl') || l.contains('scout') || l.contains('qwen3.8'))) {
      score += 45;
    }

    // Prefer newer major/minor versions parsed from the model ID.
    final verMatch = RegExp(r'(\d+)(?:\.(\d+))?').firstMatch(l);
    if (verMatch != null) {
      final major = int.tryParse(verMatch.group(1) ?? '') ?? 0;
      final minor = int.tryParse(verMatch.group(2) ?? '') ?? 0;
      if (major <= 10) {
        score += major * 10 + minor;
      }
    }

    // Penalize experimental/deprecated/expensive tiers when stable fast ones exist.
    if (l.contains('preview')) score -= 12;
    if (l.contains('-exp')) score -= 20;
    if (l.contains('001')) score -= 15;
    if (l.contains('opus')) score -= 20;
    if (l.contains('1.5')) score -= 35;
    if (l.contains('2.0')) score -= 25;
    if (l.contains('llama-3.1-8b-instant') || l.contains('llama-3.3-70b-versatile')) {
      score -= 10;
    }
    return score;
  }

  Future<({String text, int tokensUsed})> _callSlotModel({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required List<AiChatTurn> history,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
    required List<String> secretKeys,
  }) async {
    switch (slot.provider) {
      case AiProviderType.gemini:
        return _callGemini(
          httpClient: httpClient,
          slot: slot,
          model: model,
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          history: history,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: temperature,
          maxTokens: maxTokens,
          secretKeys: secretKeys,
        );
      case AiProviderType.anthropic:
        return _callAnthropic(
          httpClient: httpClient,
          slot: slot,
          model: model,
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          history: history,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: temperature,
          maxTokens: maxTokens,
          secretKeys: secretKeys,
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
          history: history,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: temperature,
          maxTokens: maxTokens,
          secretKeys: secretKeys,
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

  Future<({String text, int tokensUsed})> _callOpenAiCompatible({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required List<AiChatTurn> history,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
    required List<String> secretKeys,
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

    final headers = <String, String>{
      'Authorization': 'Bearer ${slot.apiKey.trim()}',
      'Content-Type': 'application/json',
      if (slot.provider == AiProviderType.openrouter) 'X-Title': 'EZWallet',
    };

    Future<http.Response> send({
      required bool includeResponseFormat,
      required bool includeTemperature,
      required bool useMaxCompletionTokens,
    }) {
      final messages = <Map<String, dynamic>>[
        {'role': 'system', 'content': systemPrompt},
        for (final turn in history)
          if (turn.content.trim().isNotEmpty)
            {
              'role': turn.role == 'assistant' ? 'assistant' : 'user',
              'content': turn.content,
            },
        {'role': 'user', 'content': userContent},
      ];
      final body = <String, dynamic>{
        'model': model,
        if (includeTemperature) 'temperature': temperature,
        useMaxCompletionTokens ? 'max_completion_tokens' : 'max_tokens':
            maxTokens,
        if (includeResponseFormat)
          'response_format': const {'type': 'json_object'},
        'messages': messages,
      };
      return httpClient
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
    }

    var response = await send(
      includeResponseFormat: true,
      includeTemperature: true,
      useMaxCompletionTokens: false,
    );

    if (response.statusCode == 400) {
      final firstErr = AiProviderException.fromHttp(
        providerName: slot.provider.displayName,
        statusCode: response.statusCode,
        rawBody: response.body,
        secretKeys: secretKeys,
      );
      if (firstErr.isBadParameter) {
        final lower = firstErr.message.toLowerCase();
        response = await send(
          includeResponseFormat:
              !(lower.contains('response_format') || lower.contains('json')),
          includeTemperature: !lower.contains('temperature'),
          useMaxCompletionTokens: lower.contains('max_completion_tokens'),
        );
      } else {
        throw firstErr;
      }
    }

    if (response.statusCode != 200) {
      throw AiProviderException.fromHttp(
        providerName: slot.provider.displayName,
        statusCode: response.statusCode,
        rawBody: response.body,
        secretKeys: secretKeys,
      );
    }

    final decoded = _safeDecodeBody(response);
    if (decoded is Map<String, dynamic>) {
      final usage = decoded['usage'];
      final totalTokens =
          usage is Map ? ((usage['total_tokens'] as num?)?.toInt() ?? 0) : 0;
      unawaited(
        AiLocalUsageTracker.recordUsage(
          usagePrefs,
          slotId: slot.id,
          tokens: totalTokens,
        ),
      );
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final first = choices.first;
        if (first is Map && first['message'] is Map) {
          final content = first['message']['content'];
          if (content != null && content.toString().trim().isNotEmpty) {
            return (text: content.toString(), tokensUsed: totalTokens);
          }
        }
      }
    }
    throw AiProviderException(
      'Unexpected ${slot.provider.displayName} response shape',
    );
  }

  Future<({String text, int tokensUsed})> _callGemini({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required List<AiChatTurn> history,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
    required List<String> secretKeys,
  }) async {
    final uri = Uri.parse(
      '${slot.provider.defaultEndpoint}/$model:generateContent',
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

    Future<http.Response> send({
      required bool includeResponseMimeType,
      required bool includeSystemInstruction,
      required bool includeTemperature,
    }) {
      final filteredHistory =
          history.where((h) => h.content.trim().isNotEmpty).toList();
      final contents = <Map<String, dynamic>>[];
      for (var i = 0; i < filteredHistory.length; i++) {
        final turn = filteredHistory[i];
        final isFirstAndNoSys = !includeSystemInstruction && i == 0;
        final role = turn.role == 'assistant' ? 'model' : 'user';
        final text = (isFirstAndNoSys && role == 'user')
            ? '$systemPrompt\n\n${turn.content}'
            : turn.content;
        if (isFirstAndNoSys && role != 'user') {
          contents.add({
            'role': 'user',
            'parts': [
              {'text': systemPrompt}
            ],
          });
        }
        contents.add({
          'role': role,
          'parts': [
            {'text': text}
          ],
        });
      }
      final needsSysOnFinal = !includeSystemInstruction && contents.isEmpty;
      contents.add({
        'role': 'user',
        'parts': needsSysOnFinal
            ? [
                {'text': '$systemPrompt\n\n$userPrompt'},
                if (imageBytes != null)
                  {
                    'inline_data': {
                      'mime_type': mimeType ?? 'image/jpeg',
                      'data': base64Encode(imageBytes),
                    },
                  },
              ]
            : parts,
      });

      final body = <String, dynamic>{
        if (includeSystemInstruction)
          'system_instruction': {
            'parts': [
              {'text': systemPrompt}
            ],
          },
        'contents': contents,
        'generationConfig': {
          if (includeTemperature) 'temperature': temperature,
          'maxOutputTokens': maxTokens,
          if (includeResponseMimeType) 'responseMimeType': 'application/json',
        },
      };
      return httpClient
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'x-goog-api-key': slot.apiKey.trim(),
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    }

    var response = await send(
      includeResponseMimeType: true,
      includeSystemInstruction: true,
      includeTemperature: true,
    );

    if (response.statusCode == 400) {
      final firstErr = AiProviderException.fromHttp(
        providerName: 'Gemini',
        statusCode: response.statusCode,
        rawBody: response.body,
        secretKeys: secretKeys,
      );
      if (firstErr.isBadParameter) {
        final lower = firstErr.message.toLowerCase();
        response = await send(
          includeResponseMimeType: !(lower.contains('responsemimetype') ||
              lower.contains('response_mime_type') ||
              lower.contains('json')),
          includeSystemInstruction: !lower.contains('system_instruction'),
          includeTemperature: !lower.contains('temperature'),
        );
      } else {
        throw firstErr;
      }
    }

    if (response.statusCode != 200) {
      throw AiProviderException.fromHttp(
        providerName: 'Gemini',
        statusCode: response.statusCode,
        rawBody: response.body,
        secretKeys: secretKeys,
      );
    }

    final decoded = _safeDecodeBody(response);
    if (decoded is Map<String, dynamic>) {
      final usageMeta = decoded['usageMetadata'];
      final totalTokens = usageMeta is Map
          ? ((usageMeta['totalTokenCount'] as num?)?.toInt() ?? 0)
          : 0;
      unawaited(
        AiLocalUsageTracker.recordUsage(
          usagePrefs,
          slotId: slot.id,
          tokens: totalTokens,
        ),
      );
      final candidates = decoded['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        final first = candidates.first;
        final content = first is Map ? first['content'] : null;
        if (content is Map && content['parts'] is List) {
          final textParts = (content['parts'] as List)
              .whereType<Map>()
              .where((p) => p['thought'] != true)
              .map((p) => p['text']?.toString() ?? '')
              .where((t) => t.trim().isNotEmpty)
              .join('\n');
          if (textParts.isNotEmpty) {
            return (text: textParts, tokensUsed: totalTokens);
          }
        }
        final finishReason = first is Map ? first['finishReason']?.toString() : null;
        if (finishReason != null && finishReason.isNotEmpty) {
          throw AiProviderException(
            'Gemini returned empty content (finishReason: $finishReason)',
          );
        }
      }
      final feedback = decoded['promptFeedback'];
      if (feedback is Map && feedback['blockReason'] != null) {
        throw AiProviderException(
          'Gemini blocked prompt (${feedback['blockReason']})',
        );
      }
    }
    throw const AiProviderException('Unexpected Gemini response shape');
  }

  Future<({String text, int tokensUsed})> _callAnthropic({
    required http.Client httpClient,
    required AiApiSlot slot,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    required List<AiChatTurn> history,
    required Uint8List? imageBytes,
    required String? mimeType,
    required double temperature,
    required int maxTokens,
    required List<String> secretKeys,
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

    // Coalesce consecutive same-role turns so Anthropic strict alternating-role
    // validation always passes.
    final coalescedMessages = <Map<String, dynamic>>[];
    for (final turn in history) {
      if (turn.content.trim().isEmpty) continue;
      final role = turn.role == 'assistant' ? 'assistant' : 'user';
      if (coalescedMessages.isNotEmpty &&
          coalescedMessages.last['role'] == role) {
        final prevList = coalescedMessages.last['content'] as List<Map<String, dynamic>>;
        prevList.add({'type': 'text', 'text': '\n\n${turn.content}'});
      } else {
        coalescedMessages.add({
          'role': role,
          'content': <Map<String, dynamic>>[
            {'type': 'text', 'text': turn.content},
          ],
        });
      }
    }
    // Anthropic requires the first message to have role 'user'.
    while (coalescedMessages.isNotEmpty &&
        coalescedMessages.first['role'] != 'user') {
      coalescedMessages.removeAt(0);
    }
    if (coalescedMessages.isNotEmpty &&
        coalescedMessages.last['role'] == 'user') {
      final prevList =
          coalescedMessages.last['content'] as List<Map<String, dynamic>>;
      prevList.addAll(userContent);
    } else {
      coalescedMessages.add({'role': 'user', 'content': userContent});
    }

    Future<http.Response> send({required bool includeTemperature}) {
      final body = <String, dynamic>{
        'model': model,
        'max_tokens': maxTokens,
        if (includeTemperature) 'temperature': temperature,
        'system': systemPrompt,
        'messages': coalescedMessages,
      };

      return httpClient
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
    }

    var response = await send(includeTemperature: true);
    if (response.statusCode == 400) {
      final firstErr = AiProviderException.fromHttp(
        providerName: 'Anthropic',
        statusCode: response.statusCode,
        rawBody: response.body,
        secretKeys: secretKeys,
      );
      if (firstErr.isBadParameter &&
          firstErr.message.toLowerCase().contains('temperature')) {
        response = await send(includeTemperature: false);
      } else {
        throw firstErr;
      }
    }

    if (response.statusCode != 200) {
      throw AiProviderException.fromHttp(
        providerName: 'Anthropic',
        statusCode: response.statusCode,
        rawBody: response.body,
        secretKeys: secretKeys,
      );
    }

    final decoded = _safeDecodeBody(response);
    if (decoded is Map<String, dynamic>) {
      final usage = decoded['usage'];
      final totalTokens = usage is Map
          ? (((usage['input_tokens'] as num?)?.toInt() ?? 0) +
              ((usage['output_tokens'] as num?)?.toInt() ?? 0))
          : 0;
      unawaited(
        AiLocalUsageTracker.recordUsage(
          usagePrefs,
          slotId: slot.id,
          tokens: totalTokens,
        ),
      );
      final content = decoded['content'];
      if (content is List && content.isNotEmpty) {
        final text = content
            .whereType<Map>()
            .where((b) => b['type'] == 'text')
            .map((b) => b['text']?.toString() ?? '')
            .join('\n')
            .trim();
        if (text.isNotEmpty) {
          return (text: text, tokensUsed: totalTokens);
        }
      }
    }
    throw const AiProviderException('Unexpected Anthropic response shape');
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

class _ScoredModel {
  final String id;
  final int score;

  const _ScoredModel({required this.id, required this.score});
}

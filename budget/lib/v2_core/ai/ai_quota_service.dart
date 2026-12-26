import 'dart:async';
import 'dart:convert';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum AiQuotaStatus {
  ok,
  rateLimited,
  quotaExceeded,
  authError,
  demoMode,
  error,
}

class AiQuotaSnapshot {
  final String slotId;
  final AiProviderType provider;
  final DateTime checkedAt;
  final AiQuotaStatus status;
  final String summaryMessage;
  final String? modelUsed;
  final bool providerSupportsQuotaApi;

  // OpenRouter credits
  final double? creditLimitUsd;
  final double? creditUsedUsd;
  final double? creditRemainingUsd;
  final bool? isFreeTier;

  // Rate-limit headers (Groq / OpenAI / Anthropic / Custom)
  final int? requestsLimit;
  final int? requestsRemaining;
  final String? requestsReset;
  final int? tokensLimit;
  final int? tokensRemaining;
  final String? tokensReset;
  final String? retryAfter;

  // Local EZWallet daily usage
  final int localTodayRequests;
  final int localTodayTokens;

  const AiQuotaSnapshot({
    required this.slotId,
    required this.provider,
    required this.checkedAt,
    required this.status,
    required this.summaryMessage,
    this.modelUsed,
    this.providerSupportsQuotaApi = false,
    this.creditLimitUsd,
    this.creditUsedUsd,
    this.creditRemainingUsd,
    this.isFreeTier,
    this.requestsLimit,
    this.requestsRemaining,
    this.requestsReset,
    this.tokensLimit,
    this.tokensRemaining,
    this.tokensReset,
    this.retryAfter,
    this.localTodayRequests = 0,
    this.localTodayTokens = 0,
  });
}

/// Persists daily local request/token counters per AI slot in SharedPreferences.
class AiLocalUsageTracker {
  const AiLocalUsageTracker._();

  static const String prefKey = 'ezwallet_ai_daily_usage_v1';

  static String _dateKey(DateTime now) {
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static ({int requests, int tokens}) readToday(
    SharedPreferences? prefs,
    String slotId, {
    DateTime? now,
  }) {
    if (prefs == null) return (requests: 0, tokens: 0);
    final raw = prefs.getString(prefKey);
    if (raw == null || raw.trim().isEmpty) return (requests: 0, tokens: 0);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return (requests: 0, tokens: 0);
      if (decoded['date'] != _dateKey(now ?? DateTime.now())) {
        return (requests: 0, tokens: 0);
      }
      final slots = decoded['slots'];
      if (slots is! Map) return (requests: 0, tokens: 0);
      final entry = slots[slotId];
      if (entry is! Map) return (requests: 0, tokens: 0);
      return (
        requests: (entry['requests'] as num?)?.toInt() ?? 0,
        tokens: (entry['tokens'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return (requests: 0, tokens: 0);
    }
  }

  static Future<void> recordUsage(
    SharedPreferences? prefs, {
    required String slotId,
    required int tokens,
    DateTime? now,
  }) async {
    if (prefs == null) return;
    final today = _dateKey(now ?? DateTime.now());
    Map<String, dynamic> slotsMap = {};
    final raw = prefs.getString(prefKey);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['date'] == today && decoded['slots'] is Map) {
          slotsMap = Map<String, dynamic>.from(decoded['slots'] as Map);
        }
      } catch (_) {}
    }

    final existing = slotsMap[slotId] is Map
        ? Map<String, dynamic>.from(slotsMap[slotId] as Map)
        : <String, dynamic>{};
    final prevReq = (existing['requests'] as num?)?.toInt() ?? 0;
    final prevTok = (existing['tokens'] as num?)?.toInt() ?? 0;
    final safeTok = tokens < 0 ? 0 : tokens;
    slotsMap[slotId] = {
      'requests': prevReq + 1,
      'tokens': prevTok + safeTok,
    };

    await prefs.setString(
      prefKey,
      jsonEncode({
        'date': today,
        'slots': slotsMap,
      }),
    );
  }
}

/// Checks provider credits/quota and live rate-limit headers for an [AiApiSlot].
class AiQuotaService {
  final http.Client? client;
  final Duration timeout;
  final DateTime Function() _nowProvider;

  const AiQuotaService({
    this.client,
    this.timeout = const Duration(seconds: 15),
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  Future<AiQuotaSnapshot> checkSlotQuota(
    AiApiSlot slot, {
    SharedPreferences? prefs,
  }) async {
    final now = _nowProvider();
    final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);

    if (DemoModeManager.isActive) {
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.demoMode,
        summaryMessage: 'Kiểm tra hạn mức API tạm tắt trong chế độ Demo.',
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }

    if (!slot.isConfigured) {
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.error,
        summaryMessage: 'API key hoặc URL chưa hợp lệ.',
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      switch (slot.provider) {
        case AiProviderType.openrouter:
          return await _checkOpenRouter(httpClient, slot, prefs, now);
        case AiProviderType.anthropic:
          return await _checkAnthropic(httpClient, slot, prefs, now);
        case AiProviderType.gemini:
          return await _checkGemini(httpClient, slot, prefs, now);
        case AiProviderType.groq:
        case AiProviderType.openai:
        case AiProviderType.custom:
          return await _checkOpenAiCompatible(httpClient, slot, prefs, now);
      }
    } catch (e) {
      final redacted =
          AiProviderConfig.redactSecrets(e.toString(), [slot.apiKey]);
      final updatedLocal =
          AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.error,
        summaryMessage: 'Không kiểm tra được hạn mức: $redacted',
        localTodayRequests: updatedLocal.requests,
        localTodayTokens: updatedLocal.tokens,
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  Future<AiQuotaSnapshot> _checkOpenRouter(
    http.Client httpClient,
    AiApiSlot slot,
    SharedPreferences? prefs,
    DateTime now,
  ) async {
    final uri = Uri.parse('https://openrouter.ai/api/v1/key');
    final resp = await httpClient
        .get(
          uri,
          headers: {
            'Authorization': 'Bearer ${slot.apiKey.trim()}',
            'X-Title': 'EZWallet',
          },
        )
        .timeout(timeout);
    final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
    final bodyStr = _safeBodyText(resp);

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.authError,
        summaryMessage: 'API key OpenRouter không hợp lệ hoặc đã bị thu hồi.',
        providerSupportsQuotaApi: true,
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }
    if (resp.statusCode == 429) {
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.rateLimited,
        summaryMessage: 'OpenRouter đang giới hạn tốc độ (HTTP 429).',
        retryAfter: _header(resp.headers, 'retry-after'),
        providerSupportsQuotaApi: true,
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }
    if (resp.statusCode != 200) {
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.error,
        summaryMessage:
            'OpenRouter HTTP ${resp.statusCode}: ${_extractErrorMsg(bodyStr, slot.apiKey)}',
        providerSupportsQuotaApi: true,
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }

    final decoded = jsonDecode(bodyStr);
    final data = (decoded is Map && decoded['data'] is Map)
        ? Map<String, dynamic>.from(decoded['data'] as Map)
        : <String, dynamic>{};

    final double? limit = _asDouble(data['limit']);
    final double? usage = _asDouble(data['usage']);
    final double? remaining = _asDouble(data['limit_remaining']) ??
        (limit != null && usage != null ? limit - usage : null);
    final bool? isFreeTier = data['is_free_tier'] is bool
        ? data['is_free_tier'] as bool
        : null;

    int? rlRequests;
    String? rlReset;
    if (data['rate_limit'] is Map) {
      final rl = data['rate_limit'] as Map;
      rlRequests = _asInt(rl['requests']);
      final interval = rl['interval']?.toString();
      if (interval != null && interval.isNotEmpty) {
        rlReset = interval;
      }
    }

    final bool exhausted = remaining != null && remaining <= 0;
    final String summary;
    if (exhausted) {
      summary = 'Đã hết hạn mức credit OpenRouter.';
    } else if (remaining != null && limit != null) {
      summary =
          'Còn \$${remaining.toStringAsFixed(4)} / \$${limit.toStringAsFixed(2)}.';
    } else if (isFreeTier == true) {
      summary = 'Tài khoản miễn phí · Đã dùng \$${(usage ?? 0).toStringAsFixed(4)}.';
    } else {
      summary = 'Không giới hạn cứng · Đã dùng \$${(usage ?? 0).toStringAsFixed(4)}.';
    }

    return AiQuotaSnapshot(
      slotId: slot.id,
      provider: slot.provider,
      checkedAt: now,
      status: exhausted ? AiQuotaStatus.quotaExceeded : AiQuotaStatus.ok,
      summaryMessage: summary,
      providerSupportsQuotaApi: true,
      creditLimitUsd: limit,
      creditUsedUsd: usage,
      creditRemainingUsd: remaining,
      isFreeTier: isFreeTier,
      requestsLimit: rlRequests,
      requestsReset: rlReset,
      localTodayRequests: local.requests,
      localTodayTokens: local.tokens,
    );
  }

  Future<AiQuotaSnapshot> _checkOpenAiCompatible(
    http.Client httpClient,
    AiApiSlot slot,
    SharedPreferences? prefs,
    DateTime now,
  ) async {
    final uri = _resolveOpenAiEndpoint(slot);
    final model = slot.textModels.first;
    final headers = <String, String>{
      'Authorization': 'Bearer ${slot.apiKey.trim()}',
      'Content-Type': 'application/json',
    };

    Future<http.Response> sendPing({
      required String targetModel,
      required bool includeResponseFormat,
      required bool useMaxCompletionTokens,
    }) {
      return httpClient
          .post(
            uri,
            headers: headers,
            body: jsonEncode({
              'model': targetModel,
              useMaxCompletionTokens ? 'max_completion_tokens' : 'max_tokens': 16,
              if (includeResponseFormat)
                'response_format': const {'type': 'json_object'},
              'messages': const [
                {'role': 'system', 'content': 'Reply {"ok":true}'},
                {'role': 'user', 'content': 'ping json'},
              ],
            }),
          )
          .timeout(timeout);
    }

    var resp = await sendPing(
      targetModel: model,
      includeResponseFormat: true,
      useMaxCompletionTokens: false,
    );
    var bodyStr = _safeBodyText(resp);
    if (resp.statusCode == 400) {
      final lower = bodyStr.toLowerCase();
      if (lower.contains('response_format') ||
          lower.contains('json') ||
          lower.contains('max_completion_tokens')) {
        resp = await sendPing(
          targetModel: model,
          includeResponseFormat:
              !(lower.contains('response_format') || lower.contains('json')),
          useMaxCompletionTokens: lower.contains('max_completion_tokens'),
        );
        bodyStr = _safeBodyText(resp);
      }
    }

    final reqLimit = _parseHeaderInt(resp.headers, 'x-ratelimit-limit-requests');
    final reqRem = _parseHeaderInt(resp.headers, 'x-ratelimit-remaining-requests');
    final reqReset = _header(resp.headers, 'x-ratelimit-reset-requests');
    final tokLimit = _parseHeaderInt(resp.headers, 'x-ratelimit-limit-tokens');
    final tokRem = _parseHeaderInt(resp.headers, 'x-ratelimit-remaining-tokens');
    final tokReset = _header(resp.headers, 'x-ratelimit-reset-tokens');
    final retryAfter = _header(resp.headers, 'retry-after');
    final supportsHeaders = reqLimit != null || tokLimit != null;

    if (resp.statusCode == 200) {
      final tokens = _extractOpenAiTotalTokens(bodyStr);
      await AiLocalUsageTracker.recordUsage(
        prefs,
        slotId: slot.id,
        tokens: tokens,
        now: now,
      );
      final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.ok,
        modelUsed: model,
        providerSupportsQuotaApi: supportsHeaders,
        summaryMessage: supportsHeaders
            ? 'Kết nối OK · Đã đọc thông số hạn mức từ header.'
            : 'Kết nối OK · Nhà cung cấp không trả header hạn mức còn lại.',
        requestsLimit: reqLimit,
        requestsRemaining: reqRem,
        requestsReset: reqReset,
        tokensLimit: tokLimit,
        tokensRemaining: tokRem,
        tokensReset: tokReset,
        retryAfter: retryAfter,
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }

    final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
    final errMsg = _extractErrorMsg(bodyStr, slot.apiKey);
    final lower = bodyStr.toLowerCase();

    final AiQuotaStatus status;
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      status = AiQuotaStatus.authError;
    } else if (resp.statusCode == 429 &&
        (lower.contains('insufficient_quota') ||
            lower.contains('exceeded your current quota') ||
            lower.contains('billing'))) {
      status = AiQuotaStatus.quotaExceeded;
    } else if (resp.statusCode == 429) {
      status = AiQuotaStatus.rateLimited;
    } else {
      status = AiQuotaStatus.error;
    }

    return AiQuotaSnapshot(
      slotId: slot.id,
      provider: slot.provider,
      checkedAt: now,
      status: status,
      modelUsed: model,
      providerSupportsQuotaApi: supportsHeaders,
      summaryMessage: 'HTTP ${resp.statusCode}: $errMsg',
      requestsLimit: reqLimit,
      requestsRemaining: reqRem,
      requestsReset: reqReset,
      tokensLimit: tokLimit,
      tokensRemaining: tokRem,
      tokensReset: tokReset,
      retryAfter: retryAfter,
      localTodayRequests: local.requests,
      localTodayTokens: local.tokens,
    );
  }

  Future<AiQuotaSnapshot> _checkAnthropic(
    http.Client httpClient,
    AiApiSlot slot,
    SharedPreferences? prefs,
    DateTime now,
  ) async {
    final model = slot.textModels.first;
    final resp = await httpClient
        .post(
          Uri.parse(slot.provider.defaultEndpoint),
          headers: {
            'x-api-key': slot.apiKey.trim(),
            'anthropic-version': '2023-06-01',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': model,
            'max_tokens': 16,
            'messages': const [
              {'role': 'user', 'content': 'ping'},
            ],
          }),
        )
        .timeout(timeout);

    final bodyStr = _safeBodyText(resp);
    final reqLimit =
        _parseHeaderInt(resp.headers, 'anthropic-ratelimit-requests-limit');
    final reqRem =
        _parseHeaderInt(resp.headers, 'anthropic-ratelimit-requests-remaining');
    final reqReset = _header(resp.headers, 'anthropic-ratelimit-requests-reset');
    final tokLimit =
        _parseHeaderInt(resp.headers, 'anthropic-ratelimit-tokens-limit') ??
            _parseHeaderInt(
                resp.headers, 'anthropic-ratelimit-input-tokens-limit');
    final tokRem =
        _parseHeaderInt(resp.headers, 'anthropic-ratelimit-tokens-remaining') ??
            _parseHeaderInt(
                resp.headers, 'anthropic-ratelimit-input-tokens-remaining');
    final tokReset =
        _header(resp.headers, 'anthropic-ratelimit-tokens-reset') ??
            _header(resp.headers, 'anthropic-ratelimit-input-tokens-reset');
    final retryAfter = _header(resp.headers, 'retry-after');
    final supportsHeaders = reqLimit != null || tokLimit != null;

    if (resp.statusCode == 200) {
      final tokens = _extractAnthropicTotalTokens(bodyStr);
      await AiLocalUsageTracker.recordUsage(
        prefs,
        slotId: slot.id,
        tokens: tokens,
        now: now,
      );
      final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.ok,
        modelUsed: model,
        providerSupportsQuotaApi: supportsHeaders,
        summaryMessage: supportsHeaders
            ? 'Kết nối OK · Đã đọc hạn mức Anthropic.'
            : 'Kết nối OK · Không có header hạn mức.',
        requestsLimit: reqLimit,
        requestsRemaining: reqRem,
        requestsReset: reqReset,
        tokensLimit: tokLimit,
        tokensRemaining: tokRem,
        tokensReset: tokReset,
        retryAfter: retryAfter,
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }

    final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
    final lower = bodyStr.toLowerCase();
    final errMsg = _extractErrorMsg(bodyStr, slot.apiKey);

    final AiQuotaStatus status;
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      status = AiQuotaStatus.authError;
    } else if (lower.contains('credit balance is too low') ||
        lower.contains('insufficient_quota')) {
      status = AiQuotaStatus.quotaExceeded;
    } else if (resp.statusCode == 429) {
      status = AiQuotaStatus.rateLimited;
    } else {
      status = AiQuotaStatus.error;
    }

    return AiQuotaSnapshot(
      slotId: slot.id,
      provider: slot.provider,
      checkedAt: now,
      status: status,
      modelUsed: model,
      providerSupportsQuotaApi: supportsHeaders,
      summaryMessage: 'HTTP ${resp.statusCode}: $errMsg',
      requestsLimit: reqLimit,
      requestsRemaining: reqRem,
      requestsReset: reqReset,
      tokensLimit: tokLimit,
      tokensRemaining: tokRem,
      tokensReset: tokReset,
      retryAfter: retryAfter,
      localTodayRequests: local.requests,
      localTodayTokens: local.tokens,
    );
  }

  Future<AiQuotaSnapshot> _checkGemini(
    http.Client httpClient,
    AiApiSlot slot,
    SharedPreferences? prefs,
    DateTime now,
  ) async {
    final model = slot.textModels.first;
    final uri = Uri.parse('${slot.provider.defaultEndpoint}/$model:generateContent');
    final resp = await httpClient
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': slot.apiKey.trim(),
          },
          body: jsonEncode({
            'contents': const [
              {
                'role': 'user',
                'parts': [
                  {'text': 'ping'},
                ],
              },
            ],
            'generationConfig': const {'maxOutputTokens': 64},
          }),
        )
        .timeout(timeout);

    final bodyStr = _safeBodyText(resp);
    if (resp.statusCode == 200) {
      final tokens = _extractGeminiTotalTokens(bodyStr);
      await AiLocalUsageTracker.recordUsage(
        prefs,
        slotId: slot.id,
        tokens: tokens,
        now: now,
      );
      final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
      return AiQuotaSnapshot(
        slotId: slot.id,
        provider: slot.provider,
        checkedAt: now,
        status: AiQuotaStatus.ok,
        modelUsed: model,
        providerSupportsQuotaApi: false,
        summaryMessage:
            'Kết nối OK · Google Gemini không cung cấp API đọc hạn mức còn lại.',
        localTodayRequests: local.requests,
        localTodayTokens: local.tokens,
      );
    }

    final local = AiLocalUsageTracker.readToday(prefs, slot.id, now: now);
    final lower = bodyStr.toLowerCase();
    final errMsg = _extractErrorMsg(bodyStr, slot.apiKey);
    String? retryDelay;
    try {
      final decoded = jsonDecode(bodyStr);
      if (decoded is Map && decoded['error'] is Map) {
        final details = (decoded['error'] as Map)['details'];
        if (details is List) {
          for (final item in details) {
            if (item is Map && item['retryDelay'] != null) {
              retryDelay = item['retryDelay'].toString();
              break;
            }
          }
        }
      }
    } catch (_) {}

    final AiQuotaStatus status;
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      status = AiQuotaStatus.authError;
    } else if (resp.statusCode == 429 || lower.contains('resource_exhausted')) {
      status = lower.contains('quota') && lower.contains('exceeded')
          ? AiQuotaStatus.quotaExceeded
          : AiQuotaStatus.rateLimited;
    } else {
      status = AiQuotaStatus.error;
    }

    return AiQuotaSnapshot(
      slotId: slot.id,
      provider: slot.provider,
      checkedAt: now,
      status: status,
      modelUsed: model,
      providerSupportsQuotaApi: false,
      summaryMessage: 'HTTP ${resp.statusCode}: $errMsg',
      retryAfter: retryDelay ?? _header(resp.headers, 'retry-after'),
      localTodayRequests: local.requests,
      localTodayTokens: local.tokens,
    );
  }

  Uri _resolveOpenAiEndpoint(AiApiSlot slot) {
    if (slot.provider != AiProviderType.custom) {
      return Uri.parse(slot.provider.defaultEndpoint);
    }
    var raw = slot.baseUrl.trim();
    if (!raw.endsWith('/chat/completions')) {
      raw = raw.replaceAll(RegExp(r'/+$'), '');
      raw = raw.endsWith('/v1')
          ? '$raw/chat/completions'
          : '$raw/v1/chat/completions';
    }
    return Uri.parse(raw);
  }

  static String _safeBodyText(http.Response response) {
    try {
      return utf8.decode(response.bodyBytes);
    } catch (_) {
      return response.body;
    }
  }

  static String _extractErrorMsg(String bodyStr, String apiKey) {
    final redacted = AiProviderConfig.redactSecrets(bodyStr, [apiKey]);
    try {
      final decoded = jsonDecode(redacted);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] != null) {
          return err['message'].toString().trim();
        }
        if (err is String && err.trim().isNotEmpty) return err.trim();
        if (decoded['message'] != null) {
          return decoded['message'].toString().trim();
        }
      }
    } catch (_) {}
    final compact = redacted.replaceAll(RegExp(r'\s+'), ' ').trim();
    return compact.length > 200 ? '${compact.substring(0, 200)}...' : compact;
  }

  static String? _header(Map<String, String> headers, String name) {
    final target = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        final val = entry.value.trim();
        return val.isEmpty ? null : val;
      }
    }
    return null;
  }

  static int? _parseHeaderInt(Map<String, String> headers, String name) {
    final raw = _header(headers, name);
    if (raw == null) return null;
    return int.tryParse(raw);
  }

  static double? _asDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  static int? _asInt(Object? raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static int _extractOpenAiTotalTokens(String bodyStr) {
    try {
      final decoded = jsonDecode(bodyStr);
      if (decoded is Map && decoded['usage'] is Map) {
        return _asInt((decoded['usage'] as Map)['total_tokens']) ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  static int _extractAnthropicTotalTokens(String bodyStr) {
    try {
      final decoded = jsonDecode(bodyStr);
      if (decoded is Map && decoded['usage'] is Map) {
        final usage = decoded['usage'] as Map;
        return (_asInt(usage['input_tokens']) ?? 0) +
            (_asInt(usage['output_tokens']) ?? 0);
      }
    } catch (_) {}
    return 0;
  }

  static int _extractGeminiTotalTokens(String bodyStr) {
    try {
      final decoded = jsonDecode(bodyStr);
      if (decoded is Map && decoded['usageMetadata'] is Map) {
        return _asInt((decoded['usageMetadata'] as Map)['totalTokenCount']) ?? 0;
      }
    } catch (_) {}
    return 0;
  }
}

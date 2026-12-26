import 'dart:convert';

import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/ai_quota_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AiLocalUsageTracker increments and rolls over by date', () async {
    final prefs = await SharedPreferences.getInstance();
    final day1 = DateTime(2026, 12, 27, 9, 0);
    final day2 = DateTime(2026, 12, 28, 9, 0);

    await AiLocalUsageTracker.recordUsage(prefs, slotId: 's1', tokens: 120, now: day1);
    await AiLocalUsageTracker.recordUsage(prefs, slotId: 's1', tokens: 80, now: day1);
    final t1 = AiLocalUsageTracker.readToday(prefs, 's1', now: day1);
    expect(t1.requests, 2);
    expect(t1.tokens, 200);

    final t2 = AiLocalUsageTracker.readToday(prefs, 's1', now: day2);
    expect(t2.requests, 0);
    expect(t2.tokens, 0);
  });

  test('OpenRouter quota reads credits via GET /api/v1/key', () async {
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((req) async {
      expect(req.method, 'GET');
      expect(req.url.toString(), 'https://openrouter.ai/api/v1/key');
      return http.Response(
        jsonEncode({
          'data': {
            'limit': 5.0,
            'usage': 1.25,
            'limit_remaining': 3.75,
            'is_free_tier': false,
            'rate_limit': {'requests': 20, 'interval': '10s'},
          },
        }),
        200,
      );
    });

    final snap = await AiQuotaService(client: client).checkSlotQuota(
      const AiApiSlot(
        id: 'or_1',
        provider: AiProviderType.openrouter,
        apiKey: 'sk-or-testkey123456',
      ),
      prefs: prefs,
    );
    expect(snap.status, AiQuotaStatus.ok);
    expect(snap.providerSupportsQuotaApi, isTrue);
    expect(snap.creditLimitUsd, 5.0);
    expect(snap.creditRemainingUsd, 3.75);
    expect(snap.requestsLimit, 20);
  });

  test('Groq parses rate-limit headers and classifies insufficient_quota vs rate limit', () async {
    final prefs = await SharedPreferences.getInstance();
    final okClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': '{"ok":true}'},
            },
          ],
          'usage': {'total_tokens': 42},
        }),
        200,
        headers: {
          'x-ratelimit-limit-requests': '14400',
          'x-ratelimit-remaining-requests': '14390',
          'x-ratelimit-reset-requests': '2m0s',
          'x-ratelimit-limit-tokens': '6000',
          'x-ratelimit-remaining-tokens': '5900',
          'x-ratelimit-reset-tokens': '1s',
        },
      );
    });

    const slot = AiApiSlot(
      id: 'gq_1',
      provider: AiProviderType.groq,
      apiKey: 'gsk_secret_1234567890',
    );
    final okSnap = await AiQuotaService(client: okClient).checkSlotQuota(slot, prefs: prefs);
    expect(okSnap.status, AiQuotaStatus.ok);
    expect(okSnap.providerSupportsQuotaApi, isTrue);
    expect(okSnap.requestsRemaining, 14390);
    expect(okSnap.tokensRemaining, 5900);
    expect(okSnap.localTodayTokens, 42);

    final quotaClient = MockClient((_) async => http.Response(
          jsonEncode({
            'error': {'message': 'insufficient_quota for gsk_secret_1234567890'},
          }),
          429,
        ));
    final qSnap = await AiQuotaService(client: quotaClient).checkSlotQuota(slot, prefs: prefs);
    expect(qSnap.status, AiQuotaStatus.quotaExceeded);
    expect(qSnap.summaryMessage.contains('gsk_secret_1234567890'), isFalse);

    final rlClient = MockClient((_) async => http.Response(
          jsonEncode({'error': {'message': 'Rate limit reached'}}),
          429,
          headers: {'retry-after': '12s'},
        ));
    final rSnap = await AiQuotaService(client: rlClient).checkSlotQuota(slot, prefs: prefs);
    expect(rSnap.status, AiQuotaStatus.rateLimited);
    expect(rSnap.retryAfter, '12s');
  });

  test('Anthropic parses headers and detects low credit balance', () async {
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((_) async => http.Response(
          jsonEncode({
            'error': {'message': 'Your credit balance is too low to access the API'},
          }),
          400,
          headers: {
            'anthropic-ratelimit-requests-limit': '50',
            'anthropic-ratelimit-requests-remaining': '49',
          },
        ));
    final snap = await AiQuotaService(client: client).checkSlotQuota(
      const AiApiSlot(
        id: 'an_1',
        provider: AiProviderType.anthropic,
        apiKey: 'sk-ant-test123456',
      ),
      prefs: prefs,
    );
    expect(snap.status, AiQuotaStatus.quotaExceeded);
    expect(snap.requestsLimit, 50);
  });

  test('Gemini reports providerSupportsQuotaApi=false on 200 and parses retryDelay on 429', () async {
    final prefs = await SharedPreferences.getInstance();
    final okClient = MockClient((_) async => http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'ok'},
                  ],
                },
              },
            ],
            'usageMetadata': {'totalTokenCount': 18},
          }),
          200,
        ));
    const slot = AiApiSlot(
      id: 'gm_1',
      provider: AiProviderType.gemini,
      apiKey: 'AIzaTestKey123456',
    );
    final okSnap = await AiQuotaService(client: okClient).checkSlotQuota(slot, prefs: prefs);
    expect(okSnap.status, AiQuotaStatus.ok);
    expect(okSnap.providerSupportsQuotaApi, isFalse);
    expect(okSnap.localTodayTokens, 18);

    final rlClient = MockClient((_) async => http.Response(
          jsonEncode({
            'error': {
              'status': 'RESOURCE_EXHAUSTED',
              'message': 'Resource exhausted',
              'details': [
                {'retryDelay': '30s'},
              ],
            },
          }),
          429,
        ));
    final rlSnap = await AiQuotaService(client: rlClient).checkSlotQuota(slot, prefs: prefs);
    expect(rlSnap.status, AiQuotaStatus.rateLimited);
    expect(rlSnap.retryAfter, '30s');
  });
}

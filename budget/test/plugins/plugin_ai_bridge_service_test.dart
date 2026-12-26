import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_features/plugins/services/plugin_ai_bridge_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  Future<SharedPreferences> prefsWithKey() async {
    final prefs = await SharedPreferences.getInstance();
    await AiProviderConfig.saveSlots(prefs, const [
      AiApiSlot(
        id: 'slot_1',
        provider: AiProviderType.groq,
        apiKey: 'gsk_super_secret_key_123456',
        label: 'Groq Main',
        enabled: true,
      ),
    ]);
    await AiProviderConfig.setAiEnabled(prefs, true);
    return prefs;
  }

  test('getStatus hides API keys and reflects availability', () async {
    final emptyPrefs = await SharedPreferences.getInstance();
    final offlineBridge = PluginAiBridgeService(prefs: emptyPrefs);
    final offlineStatus = offlineBridge.getStatus();
    expect(offlineStatus['available'], isFalse);
    expect(offlineStatus.containsKey('apiKey'), isFalse);

    final prefs = await prefsWithKey();
    final bridge = PluginAiBridgeService(prefs: prefs);
    final status = bridge.getStatus();
    expect(status['available'], isTrue);
    expect(status['providerLabel'], 'Groq Main');
    expect(status.toString().contains('gsk_super_secret'), isFalse);
  });

  test('enforces consent allowOnce, allowSession, deny, and revokeSessionApproval', () async {
    final prefs = await prefsWithKey();
    int consentCalls = 0;
    var nextDecision = PluginAiConsentDecision.deny;

    final bridge = PluginAiBridgeService(
      prefs: prefs,
      consentRequester: ({required providerLabel, required purpose}) async {
        consentCalls++;
        return nextDecision;
      },
      completionRunner: ({
        required systemPrompt,
        required userPrompt,
        required temperature,
        required maxTokens,
      }) async =>
          const MultiAiJsonResult(
        json: {'tip': 'ok'},
        provider: AiProviderType.groq,
        providerLabel: 'Groq Main',
        model: 'test-model',
        usedFallback: false,
      ),
    );

    await expectLater(
      () => bridge.completeJson(systemPrompt: 'sys', userPrompt: 'hi'),
      throwsA(
        isA<PluginAiBridgeException>()
            .having((e) => e.code, 'code', 'AI_CONSENT_DENIED'),
      ),
    );
    expect(consentCalls, 1);

    nextDecision = PluginAiConsentDecision.allowOnce;
    final res1 = await bridge.completeJson(systemPrompt: 'sys', userPrompt: 'hi');
    expect(res1['json'], {'tip': 'ok'});
    expect(consentCalls, 2);
    expect(bridge.isSessionApproved, isFalse);

    nextDecision = PluginAiConsentDecision.allowSession;
    await bridge.completeJson(systemPrompt: 'sys', userPrompt: 'hi');
    await bridge.completeJson(systemPrompt: 'sys', userPrompt: 'hi2');
    expect(consentCalls, 3);
    expect(bridge.isSessionApproved, isTrue);

    bridge.revokeSessionApproval();
    expect(bridge.isSessionApproved, isFalse);
    nextDecision = PluginAiConsentDecision.deny;
    await expectLater(
      () => bridge.completeJson(systemPrompt: 'sys', userPrompt: 'hi3'),
      throwsA(
        isA<PluginAiBridgeException>()
            .having((e) => e.code, 'code', 'AI_CONSENT_DENIED'),
      ),
    );
  });

  test('enforces prompt size cap, rate limit, and secret redaction', () async {
    final prefs = await prefsWithKey();
    final now = DateTime(2026, 12, 27, 10, 0, 0);
    final bridge = PluginAiBridgeService(
      prefs: prefs,
      nowProvider: () => now,
      consentRequester: ({required providerLabel, required purpose}) async =>
          PluginAiConsentDecision.allowSession,
      completionRunner: ({
        required systemPrompt,
        required userPrompt,
        required temperature,
        required maxTokens,
      }) async =>
          const MultiAiJsonResult(
        json: {'ok': true},
        provider: AiProviderType.groq,
        providerLabel: 'Groq Main',
        model: 'test-model',
        usedFallback: false,
      ),
    );

    await expectLater(
      () => bridge.completeJson(
        systemPrompt: 'a' * (kMaxPluginAiPromptBytes + 1),
        userPrompt: 'hi',
      ),
      throwsA(
        isA<PluginAiBridgeException>()
            .having((e) => e.code, 'code', 'PROMPT_TOO_LARGE'),
      ),
    );

    for (int i = 0; i < kMaxPluginAiRequestsPerMinute; i++) {
      await bridge.completeJson(systemPrompt: 's', userPrompt: 'u$i');
    }
    await expectLater(
      () => bridge.completeJson(systemPrompt: 's', userPrompt: 'overflow'),
      throwsA(
        isA<PluginAiBridgeException>()
            .having((e) => e.code, 'code', 'AI_RATE_LIMITED'),
      ),
    );

    final leakBridge = PluginAiBridgeService(
      prefs: prefs,
      consentRequester: ({required providerLabel, required purpose}) async =>
          PluginAiConsentDecision.allowSession,
      completionRunner: ({
        required systemPrompt,
        required userPrompt,
        required temperature,
        required maxTokens,
      }) async {
        throw Exception('bad key gsk_super_secret_key_123456 leaked');
      },
    );
    await expectLater(
      () => leakBridge.completeJson(systemPrompt: 's', userPrompt: 'u'),
      throwsA(
        isA<PluginAiBridgeException>().having(
          (e) => e.message.contains('gsk_super_secret_key_123456'),
          'containsSecret',
          isFalse,
        ),
      ),
    );
  });
}

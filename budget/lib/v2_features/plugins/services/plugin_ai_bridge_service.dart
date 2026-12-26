import 'dart:convert';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

const int kMaxPluginAiPromptBytes = 12 * 1024; // 12 KB UTF-8
const int kMaxPluginAiRequestsPerMinute = 10;

enum PluginAiConsentDecision { allowSession, allowOnce, deny }

class PluginAiBridgeException implements Exception {
  final String code;
  final String message;

  const PluginAiBridgeException(this.code, this.message);

  @override
  String toString() => 'PluginAiBridgeException($code): $message';
}

typedef PluginAiCompletionRunner = Future<MultiAiJsonResult> Function({
  required String systemPrompt,
  required String userPrompt,
  required double temperature,
  required int maxTokens,
});

typedef PluginAiConsentRequester = Future<PluginAiConsentDecision> Function({
  required String providerLabel,
  required String purpose,
});

/// Host-proxied AI bridge for Phase 2 plugins.
/// Plugins never receive raw API keys, provider endpoints, or secret error text.
class PluginAiBridgeService {
  final SharedPreferences? prefs;
  final PluginAiConsentRequester? consentRequester;
  final PluginAiCompletionRunner? _completionRunner;
  final DateTime Function() _nowProvider;

  bool _sessionApproved = false;
  final List<DateTime> _requestTimestamps = [];

  PluginAiBridgeService({
    required this.prefs,
    this.consentRequester,
    PluginAiCompletionRunner? completionRunner,
    DateTime Function()? nowProvider,
  })  : _completionRunner = completionRunner,
        _nowProvider = nowProvider ?? DateTime.now;

  bool get isSessionApproved => _sessionApproved;

  void revokeSessionApproval() {
    _sessionApproved = false;
  }

  /// Never exposes raw API keys, slot IDs, or endpoints.
  Map<String, dynamic> getStatus() {
    if (DemoModeManager.isActive) {
      return {
        'available': false,
        'providerLabel': null,
        'activeSlotCount': 0,
        'sessionApproved': _sessionApproved,
      };
    }
    final active = AiProviderConfig.activeSlots(prefs);
    return {
      'available': active.isNotEmpty,
      'providerLabel': active.isNotEmpty ? active.first.effectiveLabel : null,
      'activeSlotCount': active.length,
      'sessionApproved': _sessionApproved,
    };
  }

  Future<Map<String, dynamic>> completeJson({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.2,
    int maxTokens = 1000,
    String purpose = '',
  }) async {
    final totalBytes =
        utf8.encode(systemPrompt).length + utf8.encode(userPrompt).length;
    if (totalBytes > kMaxPluginAiPromptBytes) {
      throw PluginAiBridgeException(
        'PROMPT_TOO_LARGE',
        'Nội dung gửi AI ($totalBytes bytes) vượt quá giới hạn 12 KB.',
      );
    }

    if (DemoModeManager.isActive) {
      throw const PluginAiBridgeException(
        'AI_UNAVAILABLE',
        'Trợ lý AI tạm khóa trong chế độ Demo.',
      );
    }

    final active = AiProviderConfig.activeSlots(prefs);
    if (active.isEmpty) {
      throw const PluginAiBridgeException(
        'AI_NOT_CONFIGURED',
        'Chưa cấu hình API key AI trong Cài đặt → Trợ lý AI.',
      );
    }

    final now = _nowProvider();
    final windowStart = now.subtract(const Duration(seconds: 60));
    _requestTimestamps.removeWhere((ts) => !ts.isAfter(windowStart));
    if (_requestTimestamps.length >= kMaxPluginAiRequestsPerMinute) {
      throw const PluginAiBridgeException(
        'AI_RATE_LIMITED',
        'Plugin đã đạt giới hạn $kMaxPluginAiRequestsPerMinute yêu cầu AI mỗi phút.',
      );
    }

    final primaryProviderLabel = active.first.effectiveLabel;
    if (!_sessionApproved) {
      if (consentRequester == null) {
        throw const PluginAiBridgeException(
          'AI_CONSENT_DENIED',
          'Không thể hiển thị hộp thoại xác nhận quyền AI.',
        );
      }
      final decision = await consentRequester!(
        providerLabel: primaryProviderLabel,
        purpose: purpose.trim(),
      );
      if (decision == PluginAiConsentDecision.deny) {
        throw const PluginAiBridgeException(
          'AI_CONSENT_DENIED',
          'Người dùng đã từ chối yêu cầu gọi AI của plugin.',
        );
      }
      if (decision == PluginAiConsentDecision.allowSession) {
        _sessionApproved = true;
      }
    }

    _requestTimestamps.add(now);

    final safeTemp = temperature.clamp(0.0, 1.0).toDouble();
    final safeMaxTokens = maxTokens.clamp(64, 2000);
    final secretKeys = active.map((s) => s.apiKey).toList(growable: false);

    try {
      final MultiAiJsonResult result;
      if (_completionRunner != null) {
        result = await _completionRunner!(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          temperature: safeTemp,
          maxTokens: safeMaxTokens,
        );
      } else {
        result = await MultiAiClient.fromPrefs(prefs).postJsonCompletion(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          temperature: safeTemp,
          maxTokens: safeMaxTokens,
        );
      }
      return {
        'json': result.json,
        'providerLabel': result.providerLabel,
        'model': result.model,
      };
    } catch (e) {
      final redacted = AiProviderConfig.redactSecrets(e.toString(), secretKeys);
      throw PluginAiBridgeException('AI_ERROR', redacted);
    }
  }
}

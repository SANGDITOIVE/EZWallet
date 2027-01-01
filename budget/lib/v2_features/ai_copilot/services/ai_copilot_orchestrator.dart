import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/ai_privacy_redactor.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_purchase_simulator_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class AiNarrativeResponse {
  final String headline;
  final String summary;
  final List<String> bullets;
  final String actionTip;
  final List<AiCitationRef> citations;
  final List<String> suggestedFollowUps;
  final bool usedAi;
  final int tokensUsed;
  final String? fallbackReason;

  const AiNarrativeResponse({
    required this.headline,
    required this.summary,
    this.bullets = const [],
    this.actionTip = '',
    this.citations = const [],
    this.suggestedFollowUps = const [],
    this.usedAi = false,
    this.tokensUsed = 0,
    this.fallbackReason,
  });
}

/// Multi-agent orchestrator enforcing:
/// - 0-token local deterministic facts first
/// - Privacy redaction via [AiPrivacyRedactor] on every outgoing payload
/// - 1-pass structured JSON (~600–1,500 tokens)
/// - Hard limit of 1 extra local tool-call hop (<= 2 LLM calls total) for Q&A
/// - Strict anti-hallucination citation filtering against real `txId`s
/// - Graceful 0-token local fallback when offline, unconfigured, or in Demo Mode
class AiCopilotOrchestrator {
  final FinanceDatabase db;
  final MultiAiClient? aiClientOverride;
  final SharedPreferences? prefs;
  final DateTime Function() _nowProvider;

  const AiCopilotOrchestrator({
    required this.db,
    this.aiClientOverride,
    this.prefs,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  /// Returns a machine-readable reason code when AI is unavailable, or `null`
  /// when at least one active, configured slot is ready.
  static String? diagnoseClientIssue(SharedPreferences? prefs) {
    if (DemoModeManager.isActive) return 'demo_mode';
    if (prefs == null) return 'no_api_key';
    if (!AiProviderConfig.isAiEnabled(prefs)) return 'ai_disabled';
    final allSlots = AiProviderConfig.loadSlots(prefs);
    if (!allSlots.any((s) => s.isConfigured)) return 'no_api_key';
    final active = allSlots.where((s) => s.enabled && s.isConfigured).toList();
    if (active.isEmpty) return 'all_slots_disabled';
    return null;
  }

  /// Maps thrown client/network exceptions to clear fallback reason codes.
  static String classifyException(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException) {
      return 'offline';
    }
    if (error is AiProviderException && error.isAuthError) {
      return 'auth_error';
    }
    final lower = error.toString().toLowerCase();
    if (lower.contains('failed host lookup') ||
        lower.contains('socketexception') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection closed') ||
        lower.contains('connection refused') ||
        lower.contains('timed out')) {
      return 'offline';
    }
    if (lower.contains('http 401') ||
        lower.contains('http 403') ||
        lower.contains('invalid_api_key') ||
        lower.contains('unauthorized')) {
      return 'auth_error';
    }
    return 'api_error';
  }

  /// Detects pure greeting messages so the assistant responds instantly and
  /// naturally without calling an LLM or showing offline warnings.
  static bool isGreetingOnly(String raw) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[!.,?;:~"' "'" r'()\[\]]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return false;
    const greetings = <String>{
      'chào',
      'chao',
      'xin chào',
      'xin chao',
      'chào bạn',
      'chao ban',
      'chào trợ lý',
      'chao tro ly',
      'chào ai',
      'chao ai',
      'chào buổi sáng',
      'chao buoi sang',
      'chào buổi trưa',
      'chao buoi trua',
      'chào buổi chiều',
      'chao buoi chieu',
      'chào buổi tối',
      'chao buoi toi',
      'hello',
      'hi',
      'hey',
      'alo',
      'ê',
      'good morning',
      'good afternoon',
      'good evening',
    };
    return greetings.contains(cleaned);
  }

  static String fallbackHeadlineForReason(String? reason) => switch (reason) {
        'no_api_key' => 'Chưa có khóa AI',
        'ai_disabled' => 'AI đang tắt',
        'all_slots_disabled' => 'Chưa bật khóa AI nào',
        'offline' => 'Không có kết nối mạng',
        'auth_error' => 'Khóa AI không hợp lệ',
        'demo_mode' => 'AI tạm tắt ở chế độ dùng thử',
        _ => 'Chưa kết nối được AI',
      };

  static String fallbackTipForReason(String? reason) => switch (reason) {
        'no_api_key' => 'Thêm khóa AI trong Cài đặt để trò chuyện tự do.',
        'ai_disabled' => 'Bật lại AI trong Cài đặt để tiếp tục.',
        'all_slots_disabled' => 'Bật ít nhất một khóa AI trong Cài đặt.',
        'offline' => 'Kiểm tra mạng rồi bấm thử lại.',
        'auth_error' => 'Kiểm tra hoặc đổi khóa AI trong Cài đặt.',
        'demo_mode' => 'Thoát chế độ dùng thử để dùng AI.',
        _ => 'Thử lại sau hoặc kiểm tra Cài đặt AI.',
      };

  (MultiAiClient?, String?) _resolveClientWithReason() {
    if (DemoModeManager.isActive) return (null, 'demo_mode');
    if (aiClientOverride != null) {
      return aiClientOverride!.isConfigured
          ? (aiClientOverride, null)
          : (null, 'no_api_key');
    }
    final issue = diagnoseClientIssue(prefs);
    if (issue != null) return (null, issue);
    final client = MultiAiClient.fromPrefs(prefs);
    return client.isConfigured ? (client, null) : (null, 'no_api_key');
  }

  bool get _hideNotes => AiCopilotSyncPolicy.hideSensitiveNotes;

  bool _effectiveTokenSaver(AiAgentConfig? agent) =>
      agent?.tokenSaver ?? AiCopilotSyncPolicy.tokenSaverEnabled;

  String _profileContextLine(AiFinancialProfile profile) {
    final parts = <String>[];
    if (profile.monthlyIncomeTarget > 0) {
      parts.add('thu nhập mục tiêu: ${profile.monthlyIncomeTarget.round()}');
    }
    if (profile.savingsRateTargetPct > 0) {
      parts.add('tỷ lệ tiết kiệm mục tiêu: ${profile.savingsRateTargetPct.round()}%');
    }
    if (profile.monthlySpendingCap > 0) {
      parts.add('chi tối đa mỗi tháng: ${profile.monthlySpendingCap.round()}');
    }
    if (profile.personalRules.trim().isNotEmpty) {
      parts.add('quy tắc cá nhân: ${profile.personalRules.trim()}');
    }
    return parts.isEmpty ? 'chưa đặt hồ sơ' : parts.join('; ');
  }

  List<AiCitationRef> _filterCitations(
    Object? rawCitations,
    Set<String> validTxIds,
  ) {
    if (rawCitations is! List || validTxIds.isEmpty) return const [];
    final out = <AiCitationRef>[];
    final seen = <String>{};
    for (final item in rawCitations) {
      String txId = '';
      String label = '';
      String amount = '';
      if (item is Map) {
        txId = (item['txId'] ?? item['id'] ?? '').toString().trim();
        label = (item['label'] ?? '').toString().trim();
        amount = (item['amountFormatted'] ?? item['amount'] ?? '').toString().trim();
      } else if (item is String) {
        txId = item.trim();
      }
      if (txId.isEmpty || !validTxIds.contains(txId) || !seen.add(txId)) {
        continue;
      }
      out.add(
        AiCitationRef(
          txId: txId,
          label: label.isEmpty ? 'GD ${txId.substring(0, txId.length > 6 ? 6 : txId.length)}' : label,
          amountFormatted: amount,
        ),
      );
    }
    return out;
  }

  List<String> _stringList(Object? raw, {int max = 5}) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .take(max)
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // 1-pass structured operations
  // ---------------------------------------------------------------------------

  Future<AiNarrativeResponse> generateDailyBrief({
    required DailyBriefFacts facts,
    required AiFinancialProfile profile,
    AiAgentConfig? agent,
    bool forceLocalOnly = false,
  }) async {
    final localFallback = _localDailyBrief(facts);
    if (forceLocalOnly) return localFallback;
    final (client, reason) = _resolveClientWithReason();
    if (client == null) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: reason,
      );
    }

    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      facts.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final sys =
        '${agent?.instructions ?? "Bạn là cố vấn chi tiêu hằng ngày của EZWallet."}\n'
        'Hồ sơ: ${_profileContextLine(profile)}.\n'
        'QUY TẮC: Chỉ dùng số liệu có trong JSON. Không bịa số hay mã giao dịch. Trả về JSON thuần: '
        '{"headline":"...<=12 từ","summary":"...1-2 câu","bullets":["..."],"actionTip":"...1 câu hành động","citations":[{"txId":"...","label":"..."}]}';

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: sys,
        userPrompt: 'Facts:\n${jsonEncode(payload)}',
        temperature: 0.2,
        maxTokens: tokenSaver ? 550 : 850,
      );
      final j = res.json;
      return AiNarrativeResponse(
        headline: (j['headline'] ?? localFallback.headline).toString().trim(),
        summary: (j['summary'] ?? localFallback.summary).toString().trim(),
        bullets: _stringList(j['bullets'], max: 3),
        actionTip: (j['actionTip'] ?? localFallback.actionTip).toString().trim(),
        citations: _filterCitations(j['citations'], facts.validTxIds),
        usedAi: true,
        tokensUsed: res.tokensUsed,
      );
    } catch (e) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: classifyException(e),
      );
    }
  }

  Future<AiNarrativeResponse> reviewAuditFindings({
    required AuditReport report,
    AiAgentConfig? agent,
  }) async {
    final localFallback = _localAuditSummary(report);
    final (client, reason) = _resolveClientWithReason();
    if (client == null || report.findings.isEmpty) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: report.findings.isEmpty ? null : reason,
      );
    }

    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      report.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    const sys =
        'Bạn là kiểm toán viên tài chính cá nhân EZWallet. Tóm tắt ưu tiên kiểm tra các bất thường đã phát hiện. '
        'Chỉ trích dẫn txId có trong dữ liệu. Trả JSON: '
        '{"headline":"...","summary":"...","bullets":["..."],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}';

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: sys,
        userPrompt: jsonEncode(payload),
        temperature: 0.1,
        maxTokens: tokenSaver ? 800 : 1200,
      );
      final j = res.json;
      return AiNarrativeResponse(
        headline: (j['headline'] ?? localFallback.headline).toString().trim(),
        summary: (j['summary'] ?? localFallback.summary).toString().trim(),
        bullets: _stringList(j['bullets'], max: 5),
        actionTip: (j['actionTip'] ?? localFallback.actionTip).toString().trim(),
        citations: _filterCitations(j['citations'], report.validTxIds),
        usedAi: true,
        tokensUsed: res.tokensUsed,
      );
    } catch (e) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: classifyException(e),
      );
    }
  }

  Future<AiNarrativeResponse> reviewReconciliation({
    required ReconciliationResult result,
    AiAgentConfig? agent,
  }) async {
    final localFallback = _localReconciliationSummary(result);
    final (client, reason) = _resolveClientWithReason();
    if (client == null || result.isBalanced) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: result.isBalanced ? null : reason,
      );
    }

    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      result.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    const sys =
        'Bạn hỗ trợ đối soát số dư ví EZWallet. Giải thích ngắn gọn nguyên nhân có khả năng cao nhất và bước kiểm tra đầu tiên. '
        'Không bịa txId. Trả JSON: {"headline":"...","summary":"...","bullets":["..."],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}';

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: sys,
        userPrompt: jsonEncode(payload),
        temperature: 0.1,
        maxTokens: tokenSaver ? 700 : 1100,
      );
      final j = res.json;
      return AiNarrativeResponse(
        headline: (j['headline'] ?? localFallback.headline).toString().trim(),
        summary: (j['summary'] ?? localFallback.summary).toString().trim(),
        bullets: _stringList(j['bullets'], max: 4),
        actionTip: (j['actionTip'] ?? localFallback.actionTip).toString().trim(),
        citations: _filterCitations(j['citations'], result.validTxIds),
        usedAi: true,
        tokensUsed: res.tokensUsed,
      );
    } catch (e) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: classifyException(e),
      );
    }
  }

  Future<AiNarrativeResponse> generateSelectiveSummary({
    required SelectiveSummaryFacts facts,
    required AiFinancialProfile profile,
    AiAgentConfig? agent,
  }) async {
    final localFallback = _localSelectiveSummary(facts);
    final (client, reason) = _resolveClientWithReason();
    if (client == null) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: reason,
      );
    }

    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      facts.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final sys =
        '${agent?.instructions ?? "Bạn là chuyên gia tối ưu dòng tiền cá nhân."}\n'
        'Hồ sơ: ${_profileContextLine(profile)}.\n'
        'Chỉ dựa trên số liệu JSON. Trả JSON: '
        '{"headline":"...","summary":"...","bullets":["2-4 nhận xét & tối ưu cụ thể"],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}';

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: sys,
        userPrompt: jsonEncode(payload),
        temperature: 0.2,
        maxTokens: tokenSaver ? 900 : 1400,
      );
      final j = res.json;
      return AiNarrativeResponse(
        headline: (j['headline'] ?? localFallback.headline).toString().trim(),
        summary: (j['summary'] ?? localFallback.summary).toString().trim(),
        bullets: _stringList(j['bullets'], max: 5),
        actionTip: (j['actionTip'] ?? localFallback.actionTip).toString().trim(),
        citations: _filterCitations(j['citations'], facts.validTxIds),
        usedAi: true,
        tokensUsed: res.tokensUsed,
      );
    } catch (e) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: classifyException(e),
      );
    }
  }

  Future<AiNarrativeResponse> evaluatePurchase({
    required PurchaseSimulationResult sim,
    required AiFinancialProfile profile,
    AiAgentConfig? agent,
  }) async {
    final localFallback = _localPurchaseVerdict(sim);
    final (client, reason) = _resolveClientWithReason();
    if (client == null) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: reason,
      );
    }

    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      sim.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final sys =
        '${agent?.instructions ?? "Bạn là cố vấn quyết định mua sắm thực tế."}\n'
        'Hồ sơ: ${_profileContextLine(profile)}.\n'
        'Trả JSON: {"headline":"...","summary":"...","bullets":["..."],"actionTip":"..."}';

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: sys,
        userPrompt: jsonEncode(payload),
        temperature: 0.2,
        maxTokens: tokenSaver ? 700 : 1000,
      );
      final j = res.json;
      return AiNarrativeResponse(
        headline: (j['headline'] ?? localFallback.headline).toString().trim(),
        summary: (j['summary'] ?? localFallback.summary).toString().trim(),
        bullets: _stringList(j['bullets'], max: 4),
        actionTip: (j['actionTip'] ?? localFallback.actionTip).toString().trim(),
        usedAi: true,
        tokensUsed: res.tokensUsed,
      );
    } catch (e) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: localFallback.actionTip,
        usedAi: false,
        fallbackReason: classifyException(e),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Free-form Multi-Agent Q&A (universal JSON tool loop, HARD MAX 2 LLM calls)
  // ---------------------------------------------------------------------------

  Future<AiNarrativeResponse> answerQuestion({
    required String question,
    required AllWallets allWallets,
    required AiAgentConfig agent,
    required AiFinancialProfile profile,
    required List<AiChatMessage> history,
    Map<String, dynamic>? settings,
  }) async {
    if (isGreetingOnly(question)) {
      return const AiNarrativeResponse(
        headline: 'Trợ lý',
        summary: 'Chào bạn. Muốn xem chi tiêu hôm nay không?',
        suggestedFollowUps: [
          'Hôm nay còn tiêu được bao nhiêu?',
          'Tháng này tiêu nhiều nhất vào gì?',
          'Còn hóa đơn nào sắp đến hạn?',
        ],
        usedAi: true,
        tokensUsed: 0,
      );
    }

    final currentNow = _nowProvider();
    final baselineBrief = await AiLedgerFactEngine.buildDailyBriefFacts(
      db,
      allWallets,
      profile: profile,
      settings: settings,
      now: currentNow,
    );
    final validTxIds = <String>{...baselineBrief.validTxIds};

    final (client, reason) = _resolveClientWithReason();
    if (client == null) {
      return AiNarrativeResponse(
        headline: fallbackHeadlineForReason(reason),
        summary: _localQaFallback(baselineBrief, question, reason: reason),
        bullets: [
          'Hạn mức an toàn hôm nay: ${_fmt(baselineBrief.safeDailyAllowance)} ${baselineBrief.currencySymbol}',
          'Đã chi tháng này: ${_fmt(baselineBrief.monthSpent)} ${baselineBrief.currencySymbol}',
          if (baselineBrief.hasBudget)
            'Còn lại tháng: ${_fmt(baselineBrief.budgetRemaining)} ${baselineBrief.currencySymbol}',
        ],
        actionTip: fallbackTipForReason(reason),
        usedAi: false,
        fallbackReason: reason,
      );
    }

    final tokenSaver = _effectiveTokenSaver(agent);
    final maxTurns = tokenSaver ? 4 : 8;
    final trimmedHistory = history.length > maxTurns
        ? history.sublist(history.length - maxTurns)
        : history;
    final aiTurns = trimmedHistory
        .map(
          (m) => AiChatTurn(
            role: m.role == 'assistant' ? 'assistant' : 'user',
            content: AiPrivacyRedactor.redactText(
              m.content,
              hideSensitiveNotes: _hideNotes,
            ),
          ),
        )
        .toList(growable: false);

    final allowedMods = agent.allowedModules.toSet();
    final baselineJson = AiPrivacyRedactor.redactPayload(
      baselineBrief.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final coverageRaw = await AiLedgerFactEngine.buildLedgerCoverageContext(
      db,
      allWallets,
      settings: settings,
      now: currentNow,
    );
    final coverageJson = AiPrivacyRedactor.redactPayload(
      coverageRaw,
      hideSensitiveNotes: _hideNotes,
    );

    Map<String, dynamic>? requestedPeriodJson;
    final detectedPeriod =
        AiLedgerFactEngine.extractPeriodFromQuestion(question, currentNow);
    if (detectedPeriod != null) {
      final periodFacts = await AiLedgerFactEngine.buildSelectiveSummaryFacts(
        db,
        allWallets,
        start: detectedPeriod.start,
        end: detectedPeriod.end,
        periodLabel: detectedPeriod.label,
        walletPks: agent.scopedWalletPks,
        categoryPks: agent.scopedCategoryPks,
        settings: settings,
      );
      validTxIds.addAll(periodFacts.validTxIds);
      final redacted = AiPrivacyRedactor.redactPayload(
        periodFacts.toCompactJson(),
        hideSensitiveNotes: _hideNotes,
      );
      if (redacted is Map<String, dynamic>) {
        requestedPeriodJson = redacted;
      } else if (redacted is Map) {
        requestedPeriodJson = Map<String, dynamic>.from(redacted);
      }
    }

    final snapshotPayload = <String, dynamic>{
      if (baselineJson is Map) ...Map<String, dynamic>.from(baselineJson),
      'ledgerCoverage': coverageJson,
      if (requestedPeriodJson != null) 'requestedPeriod': requestedPeriodJson,
    };

    final sysPrompt =
        '${agent.instructions}\n'
        'Giọng điệu: ${agent.tone}. Hồ sơ: ${_profileContextLine(profile)}.\n'
        'Module được phép: ${allowedMods.join(", ")}.\n'
        'Snapshot cơ bản (kèm ledgerCoverage các tháng có dữ liệu và requestedPeriod nếu câu hỏi nêu kỳ cụ thể):\n${jsonEncode(snapshotPayload)}\n'
        'Khi người dùng hỏi về tháng trước / tháng cụ thể hoặc hỏi xem được tháng nào, ưu tiên đọc ledgerCoverage và requestedPeriod trước khi gọi tool.\n'
        'Nếu vẫn cần dữ liệu chi tiết hơn, trả JSON duy nhất {"needTool":{"name":"...","args":{...}}} với schema:\n'
        '- get_period_summary: {"start":"YYYY-MM-DD","end":"YYYY-MM-DD"} hoặc {"month":"YYYY-MM"}\n'
        '- get_category_breakdown: {"start":"YYYY-MM-DD","end":"YYYY-MM-DD","month":"YYYY-MM","isIncome":false}\n'
        '- search_transactions: {"query":"...","start":"YYYY-MM-DD","end":"YYYY-MM-DD","limit":15}\n'
        '- get_available_months: {}\n'
        '- get_budget_status: {}\n'
        '- get_wallet_balances: {}\n'
        '- get_upcoming_bills: {"days":30}\n'
        '- get_goals_and_loans: {}\n'
        '- get_stock_portfolio: {}\n'
        'Nếu đã đủ dữ liệu, trả JSON:\n'
        '{"answer":"...","bullets":["..."],"citations":[{"txId":"...","label":"..."}],"suggestedFollowUps":["..."]}\n'
        'TUYỆT ĐỐI không bịa số tiền hoặc txId. Nếu thiếu dữ liệu hãy nói rõ không đủ dữ liệu.';

    final redactedQ = AiPrivacyRedactor.redactText(
      question,
      hideSensitiveNotes: _hideNotes,
    );

    var totalTokens = 0;
    try {
      // Call #1
      final first = await client.postChatJsonCompletion(
        systemPrompt: sysPrompt,
        history: aiTurns,
        userPrompt: redactedQ,
        temperature: 0.2,
        maxTokens: tokenSaver ? 850 : 1300,
      );
      totalTokens += first.tokensUsed;

      final needToolRaw = first.json['needTool'];
      if (needToolRaw is Map) {
        final toolName = (needToolRaw['name'] ?? '').toString().trim();
        final toolArgs = needToolRaw['args'] is Map
            ? Map<String, dynamic>.from(needToolRaw['args'] as Map)
            : const <String, dynamic>{};

        final toolOut = await AiLedgerFactEngine.executeLocalTool(
          db,
          allWallets,
          toolName: toolName,
          args: toolArgs,
          allowedModules: allowedMods,
          scopedWalletPks: agent.scopedWalletPks,
          scopedCategoryPks: agent.scopedCategoryPks,
          settings: settings,
          now: currentNow,
        );
        validTxIds.addAll(toolOut.validTxIds);
        final redactedToolData = AiPrivacyRedactor.redactPayload(
          toolOut.data,
          hideSensitiveNotes: _hideNotes,
        );

        // Call #2 (FINAL — never triggers a 3rd call)
        final secondSys =
            '${agent.instructions}\n'
            'Đây là lượt trả lời CUỐI CÙNG. Không được gọi thêm tool. '
            'Chỉ dùng dữ liệu đã truy vấn sau đây để trả JSON: '
            '{"answer":"...","bullets":["..."],"citations":[{"txId":"...","label":"..."}],"suggestedFollowUps":["..."]}';
        final second = await client.postChatJsonCompletion(
          systemPrompt: secondSys,
          history: aiTurns,
          userPrompt:
              'Câu hỏi: $redactedQ\nKết quả tool ($toolName):\n${jsonEncode(redactedToolData)}',
          temperature: 0.2,
          maxTokens: tokenSaver ? 900 : 1400,
        );
        totalTokens += second.tokensUsed;

        final j2 = second.json;
        final ans2 = (j2['answer'] ?? j2['summary'] ?? '').toString().trim();
        if (ans2.isEmpty) {
          // Model stubbornly returned needTool again -> synthesize locally safely.
          return AiNarrativeResponse(
            headline: 'Kết quả truy vấn cục bộ ($toolName)',
            summary:
                'Đã truy xuất dữ liệu thực tế cho "$redactedQ". Không đủ câu trả lời AI ở lượt cuối, hiển thị tóm tắt an toàn từ dữ liệu gốc.',
            bullets: _summarizeToolDataBriefly(redactedToolData),
            usedAi: true,
            tokensUsed: totalTokens,
          );
        }
        return AiNarrativeResponse(
          headline: agent.name,
          summary: ans2,
          bullets: _stringList(j2['bullets'], max: 5),
          citations: _filterCitations(j2['citations'], validTxIds),
          suggestedFollowUps: _stringList(j2['suggestedFollowUps'], max: 3),
          usedAi: true,
          tokensUsed: totalTokens,
        );
      }

      // Direct answer on Call #1
      final j1 = first.json;
      final ans1 = (j1['answer'] ?? j1['summary'] ?? '').toString().trim();
      return AiNarrativeResponse(
        headline: agent.name,
        summary: ans1.isEmpty ? _localQaFallback(baselineBrief, question) : ans1,
        bullets: _stringList(j1['bullets'], max: 5),
        citations: _filterCitations(j1['citations'], validTxIds),
        suggestedFollowUps: _stringList(j1['suggestedFollowUps'], max: 3),
        usedAi: true,
        tokensUsed: totalTokens,
      );
    } catch (e) {
      final errReason = classifyException(e);
      return AiNarrativeResponse(
        headline: fallbackHeadlineForReason(errReason),
        summary: _localQaFallback(baselineBrief, question, reason: errReason),
        bullets: [
          'Chi tháng này: ${_fmt(baselineBrief.monthSpent)} ${baselineBrief.currencySymbol}',
          'Chi hôm nay: ${_fmt(baselineBrief.todaySpent)} ${baselineBrief.currencySymbol}',
        ],
        actionTip: fallbackTipForReason(errReason),
        usedAi: false,
        fallbackReason: errReason,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Deterministic 0-token fallbacks
  // ---------------------------------------------------------------------------

  AiNarrativeResponse _localDailyBrief(DailyBriefFacts f) {
    final cur = f.currencySymbol;
    if (!f.hasBudget) {
      return AiNarrativeResponse(
        headline: 'Chưa đặt hạn mức tháng',
        summary:
            'Tháng này bạn đã chi ${_fmt(f.monthSpent)} $cur (hôm nay ${_fmt(f.todaySpent)} $cur).',
        bullets: [
          if (f.upcomingBills7Days.isNotEmpty)
            'Có ${f.upcomingBills7Days.length} hóa đơn sắp đến trong 7 ngày tới.',
        ],
        actionTip:
            'Đặt chi tối đa mỗi tháng để xem mức tiêu hôm nay.',
      );
    }
    final statusMsg = f.statusLevel == 'over'
        ? 'Vượt hạn mức dự kiến'
        : f.statusLevel == 'warn'
            ? 'Cần kiểm soát nhịp chi'
            : 'Nhịp chi tiêu an toàn';
    final leftToday = f.todayRemaining >= 0
        ? 'còn có thể tiêu ${_fmt(f.todayRemaining)} $cur hôm nay'
        : 'đã vượt ${_fmt(f.todayRemaining.abs())} $cur so với mức ngày';
    return AiNarrativeResponse(
      headline: statusMsg,
      summary:
          'Ngân sách ${f.budgetSourceLabel} còn ${_fmt(f.budgetRemaining)} $cur cho ${f.daysLeftInPeriod} ngày tới; bạn $leftToday.',
      bullets: [
        'Mức an toàn/ngày: ${_fmt(f.safeDailyAllowance)} $cur',
        'Đã chi tháng này: ${_fmt(f.monthSpent)} / ${_fmt(f.budgetLimit)} $cur (${f.budgetPercentUsed.toStringAsFixed(0)}%)',
        if (f.upcomingBills7Days.isNotEmpty)
          'Sắp tới 7 ngày: ${f.upcomingBills7Days.length} khoản chờ thanh toán',
      ],
      actionTip: f.statusLevel == 'ok'
          ? 'Tiếp tục giữ nhịp dưới ${_fmt(f.safeDailyAllowance)} $cur/ngày.'
          : 'Ưu tiên chi thiết yếu và hoãn khoản không gấp trong vài ngày tới.',
    );
  }

  AiNarrativeResponse _localAuditSummary(AuditReport r) {
    if (r.findings.isEmpty) {
      return AiNarrativeResponse(
        headline: 'Sổ sách sạch sẽ',
        summary:
            'Đã quét ${r.scannedCount} giao dịch trong ${r.lookbackDays} ngày qua, chưa thấy lỗi nào.',
        actionTip: 'Bạn có thể thử Khớp số dư ví để kiểm tra lại.',
      );
    }
    return AiNarrativeResponse(
      headline: 'Có ${r.findings.length} mục cần xem',
      summary:
          'Đã quét ${r.scannedCount} giao dịch trong ${r.lookbackDays} ngày qua.',
      bullets: r.findings
          .take(4)
          .map((f) => '${f.title}: ${f.reason}')
          .toList(growable: false),
      actionTip: 'Xem trước từng mục rồi xác nhận để sửa an toàn.',
    );
  }

  AiNarrativeResponse _localReconciliationSummary(ReconciliationResult r) {
    if (r.isBalanced) {
      return AiNarrativeResponse(
        headline: 'Ví đã khớp số dư',
        summary: 'Số dư trên sổ và thực tế của "${r.walletName}" khớp hoàn toàn.',
      );
    }
    final sign = r.delta > 0 ? '+' : '-';
    return AiNarrativeResponse(
      headline: 'Lệch $sign${_fmt(r.delta.abs())} trên "${r.walletName}"',
      summary: r.hypotheses.length > 1
          ? 'Tìm thấy ${r.hypotheses.length - 1} giả thuyết khớp giao dịch gần đây.'
          : 'Chưa tìm thấy tổ hợp giao dịch khớp tự động. Bạn có thể tạo bút toán điều chỉnh.',
      bullets: r.hypotheses
          .take(3)
          .map((h) => h.title)
          .toList(growable: false),
      actionTip: 'Kiểm tra giả thuyết có độ tin cậy cao nhất trước khi điều chỉnh.',
    );
  }

  AiNarrativeResponse _localSelectiveSummary(SelectiveSummaryFacts f) {
    final cur = f.currencySymbol;
    final expDelta = f.expenseDeltaPct != null
        ? ' (${f.expenseDeltaPct! >= 0 ? '+' : ''}${f.expenseDeltaPct!.toStringAsFixed(0)}% so kỳ trước)'
        : '';
    return AiNarrativeResponse(
      headline: 'Tóm tắt ${f.periodLabel}',
      summary:
          'Thu ${_fmt(f.income)} $cur · Chi ${_fmt(f.expense)} $cur$expDelta · Chênh lệch ${_fmt(f.netCashflow)} $cur.',
      bullets: [
        'Tỷ lệ tiết kiệm: ${f.savingsRatePct.toStringAsFixed(1)}%',
        'Trung bình chi/ngày: ${_fmt(f.dailyAverageExpense)} $cur',
        if (f.categoryBreakdown.isNotEmpty)
          'Nhóm lớn nhất: ${f.categoryBreakdown.first['name']} (${f.categoryBreakdown.first['pct']}%)',
      ],
      actionTip: 'Rà soát top danh mục chiếm tỷ trọng cao để đặt mục tiêu tối ưu kỳ tới.',
    );
  }

  AiNarrativeResponse _localPurchaseVerdict(PurchaseSimulationResult s) {
    final title = switch (s.verdict) {
      PurchaseVerdict.safe => 'Trong ngưỡng an toàn',
      PurchaseVerdict.caution => 'Cần cân nhắc thêm',
      PurchaseVerdict.risky => 'Rủi ro dòng tiền cao',
    };
    return AiNarrativeResponse(
      headline: title,
      summary:
          'Sau khi trừ hóa đơn 30 ngày và khoản "${s.itemName}", tiền mặt còn lại ước tính ${_fmt(s.cashAfterPurchaseAndBills)}.',
      bullets: s.reasons,
      actionTip: s.verdict == PurchaseVerdict.safe
          ? 'Bạn có thể cân nhắc mua nếu món đồ thực sự cần thiết.'
          : 'Nên trì hoãn, chọn phương án rẻ hơn hoặc tích lũy thêm trước khi mua.',
    );
  }

  String _localQaFallback(DailyBriefFacts f, String q, {String? reason}) {
    final cur = f.currencySymbol;
    final prefix = switch (reason) {
      'no_api_key' => 'Chưa có khóa AI nên chưa thể trả lời tự do.',
      'ai_disabled' => 'AI đang tắt trong cài đặt.',
      'all_slots_disabled' => 'Chưa bật khóa AI nào.',
      'offline' => 'Không có kết nối mạng để hỏi AI.',
      'auth_error' => 'Khóa AI không hợp lệ hoặc đã hết hạn.',
      'demo_mode' => 'Tạm tắt AI khi dùng chế độ dùng thử.',
      _ => 'Hiện chưa kết nối được AI.',
    };
    return '$prefix Số liệu nhanh trên máy: tháng này thu ${_fmt(f.monthIncome)} $cur, chi ${_fmt(f.monthSpent)} $cur, hôm nay chi ${_fmt(f.todaySpent)} $cur.';
  }

  List<String> _summarizeToolDataBriefly(dynamic data) {
    if (data is Map) {
      final out = <String>[];
      data.forEach((k, v) {
        if (out.length >= 4) return;
        if (v is num || v is String || v is bool) {
          out.add('$k: $v');
        }
      });
      return out;
    }
    return const [];
  }

  String _fmt(double v) {
    final rounded = v.abs().round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      if (i > 0 && (rounded.length - i) % 3 == 0) buf.write('.');
      buf.write(rounded[i]);
    }
    return '${v < 0 ? '-' : ''}$buf';
  }
}

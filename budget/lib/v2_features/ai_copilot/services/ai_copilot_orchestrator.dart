import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/ai_privacy_redactor.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_core/voice/voice_text_cleaner.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_purchase_simulator_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_reconciliation_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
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
  final List<AiFixProposal> actions;
  final bool nonOptimizedLanguage;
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
    this.actions = const [],
    this.nonOptimizedLanguage = false,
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
  /// naturally in the greeting's language (VI or EN).
  /// Non-VI/EN greetings return `null` so the LLM responds in the user's language.
  static String? detectGreetingLanguage(String raw) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[!.,?;:~"' "'" r'()\[\]]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    const viGreetings = <String>{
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
      'alo',
      'ê',
    };
    const enGreetings = <String>{
      'hello',
      'hi',
      'hey',
      'good morning',
      'good afternoon',
      'good evening',
    };
    if (viGreetings.contains(cleaned)) return 'vi';
    if (enGreetings.contains(cleaned)) return 'en';
    return null;
  }

  static bool isGreetingOnly(String raw) => detectGreetingLanguage(raw) != null;

  static String fallbackHeadlineForReason(String? reason) {
    final l = AiCopilotL10n.current;
    return switch (reason) {
      'no_api_key' => l.t('Chưa có khóa AI', 'No AI key configured'),
      'ai_disabled' => l.t('AI đang tắt', 'AI is turned off'),
      'all_slots_disabled' => l.t('Chưa bật khóa AI nào', 'No AI key enabled'),
      'offline' => l.t('Không có kết nối mạng', 'No internet connection'),
      'auth_error' => l.t('Khóa AI không hợp lệ', 'Invalid AI key'),
      'demo_mode' =>
        l.t('AI tạm tắt ở chế độ dùng thử', 'AI paused in demo mode'),
      _ => l.t('Chưa kết nối được AI', 'Could not reach AI'),
    };
  }

  static String fallbackTipForReason(String? reason) {
    final l = AiCopilotL10n.current;
    return switch (reason) {
      'no_api_key' => l.t(
          'Thêm khóa AI trong Cài đặt để trò chuyện tự do.',
          'Add an AI key in Settings to chat freely.',
        ),
      'ai_disabled' => l.t(
          'Bật lại AI trong Cài đặt để tiếp tục.',
          'Turn AI back on in Settings to continue.',
        ),
      'all_slots_disabled' => l.t(
          'Bật ít nhất một khóa AI trong Cài đặt.',
          'Enable at least one AI key in Settings.',
        ),
      'offline' => l.t(
          'Kiểm tra mạng rồi bấm thử lại.',
          'Check your connection and retry.',
        ),
      'auth_error' => l.t(
          'Kiểm tra hoặc đổi khóa AI trong Cài đặt.',
          'Check or replace your AI key in Settings.',
        ),
      'demo_mode' => l.t(
          'Thoát chế độ dùng thử để dùng AI.',
          'Exit demo mode to use AI.',
        ),
      _ => l.t(
          'Thử lại sau hoặc kiểm tra Cài đặt AI.',
          'Try again later or check AI Settings.',
        ),
    };
  }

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

  String _profileContextLine(AiFinancialProfile profile, AiCopilotL10n l) {
    final parts = <String>[];
    if (profile.monthlyIncomeTarget > 0) {
      parts.add(
        l.t(
          'thu nhập mục tiêu: ${profile.monthlyIncomeTarget.round()}',
          'target income: ${profile.monthlyIncomeTarget.round()}',
        ),
      );
    }
    if (profile.savingsRateTargetPct > 0) {
      parts.add(
        l.t(
          'tỷ lệ tiết kiệm mục tiêu: ${profile.savingsRateTargetPct.round()}%',
          'target savings rate: ${profile.savingsRateTargetPct.round()}%',
        ),
      );
    }
    if (profile.monthlySpendingCap > 0) {
      parts.add(
        l.t(
          'chi tối đa mỗi tháng: ${profile.monthlySpendingCap.round()}',
          'monthly spending limit: ${profile.monthlySpendingCap.round()}',
        ),
      );
    }
    if (profile.personalRules.trim().isNotEmpty) {
      parts.add(
        l.t(
          'quy tắc cá nhân: ${profile.personalRules.trim()}',
          'personal rules: ${profile.personalRules.trim()}',
        ),
      );
    }
    return parts.isEmpty ? l.t('chưa đặt hồ sơ', 'no profile set') : parts.join('; ');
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
          label: label.isEmpty
              ? '${AiCopilotL10n.current.t('GD', 'Tx')} ${txId.substring(0, txId.length > 6 ? 6 : txId.length)}'
              : label,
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

  List<AiFixProposal> _parseValidatedActions(
    Object? rawActions, {
    required Set<String> validTxIds,
    required Map<String, AuditFinding> findingsById,
    required List<Map<String, dynamic>> duplicateBillGroups,
    List<Map<String, dynamic>> unpaidBills = const [],
  }) {
    if (rawActions is! List) return const [];
    final out = <AiFixProposal>[];
    final dupGroupsByKey = <String, Map<String, dynamic>>{
      for (final g in duplicateBillGroups)
        (g['groupKey'] ?? '').toString(): g,
    };

    for (var i = 0; i < rawActions.length && out.length < 6; i++) {
      final item = rawActions[i];
      if (item is! Map) continue;
      final typeName = (item['type'] ?? item['actionType'] ?? '').toString().trim();
      final args = item['args'] is Map
          ? Map<String, dynamic>.from(item['args'] as Map)
          : <String, dynamic>{};
      final rawTitle = (item['title'] ?? '').toString().trim();
      final rawDesc = (item['description'] ?? '').toString().trim();
      final proposalId = 'chat_act_${i}_$typeName';

      AiFixActionType? actionType;
      for (final candidate in AiFixActionType.values) {
        if (candidate.name == typeName) {
          actionType = candidate;
          break;
        }
      }
      if (actionType == null) continue;

      switch (actionType) {
        case AiFixActionType.dismissAuditFinding:
          final fid = (args['findingId'] ?? args['id'] ?? '').toString().trim();
          final matched = findingsById[fid];
          if (matched == null) continue;
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : matched.title,
              description: rawDesc.isNotEmpty ? rawDesc : matched.reason,
              primaryTxPk: matched.primaryTxPk,
              payload: {
                'findingId': matched.findingId,
                'label': matched.title,
              },
            ),
          );
          break;

        case AiFixActionType.dismissDuplicateBill:
          final rawKey = (args['groupKey'] ?? args['key'] ?? '').toString().trim();
          final rawName = (args['name'] ?? '').toString().trim().toLowerCase();
          Map<String, dynamic>? matched = dupGroupsByKey[rawKey];
          if (matched == null && rawName.isNotEmpty) {
            for (final g in duplicateBillGroups) {
              final gName = (g['name'] ?? '').toString().toLowerCase();
              if (gName.contains(rawName) || rawName.contains(gName)) {
                matched = g;
                break;
              }
            }
          }
          if (matched == null && rawKey.isNotEmpty) {
            final lowerKey = rawKey.toLowerCase();
            for (final g in duplicateBillGroups) {
              final gName = (g['name'] ?? '').toString().toLowerCase();
              if (gName.contains(lowerKey)) {
                matched = g;
                break;
              }
            }
          }
          if (matched == null) continue;
          final gKey = (matched['groupKey'] ?? '').toString();
          final gName = (matched['name'] ?? '').toString();
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : gName,
              description: rawDesc.isNotEmpty ? rawDesc : gName,
              payload: {
                'groupKey': gKey,
                'name': gName,
              },
            ),
          );
          break;

        case AiFixActionType.restoreDismissedIssue:
          final rawKey =
              (args['rawKey'] ?? args['findingId'] ?? args['groupKey'] ?? '')
                  .toString()
                  .trim();
          if (rawKey.isEmpty) continue;
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : rawKey,
              description: rawDesc,
              payload: {
                'kind': (args['kind'] ?? 'audit').toString(),
                'rawKey': rawKey,
                'label': (args['label'] ?? rawTitle).toString(),
              },
            ),
          );
          break;

        case AiFixActionType.skipBill:
        case AiFixActionType.markBillPaid:
          final txId = (args['txId'] ?? args['primaryTxPk'] ?? '').toString().trim();
          if (txId.isNotEmpty && validTxIds.contains(txId)) {
            out.add(
              AiFixProposal(
                proposalId: proposalId,
                actionType: actionType,
                title: rawTitle.isNotEmpty ? rawTitle : typeName,
                description: rawDesc,
                primaryTxPk: txId,
                payload: args,
              ),
            );
            break;
          }
          // Fallback: resolve unpaid/overdue bill(s) by name (e.g. "YouTube").
          final rawName =
              (args['billName'] ?? args['name'] ?? '').toString().trim().toLowerCase();
          if (rawName.isNotEmpty && unpaidBills.isNotEmpty) {
            final matches = unpaidBills.where((b) {
              final bName = (b['name'] ?? '').toString().toLowerCase();
              return bName.contains(rawName) || rawName.contains(bName);
            }).toList();
            for (var m = 0; m < matches.length && out.length < 6; m++) {
              final b = matches[m];
              final mId = (b['txId'] ?? '').toString().trim();
              if (mId.isEmpty || !validTxIds.contains(mId)) continue;
              if (out.any((p) =>
                  p.actionType == actionType && p.primaryTxPk == mId)) {
                continue;
              }
              final bLabel = (b['name'] ?? typeName).toString();
              final bDate = (b['displayDate'] ?? b['date'] ?? '').toString();
              out.add(
                AiFixProposal(
                  proposalId: '${proposalId}_$m',
                  actionType: actionType,
                  title: rawTitle.isNotEmpty && matches.length == 1
                      ? rawTitle
                      : (bDate.isNotEmpty ? '$bLabel · $bDate' : bLabel),
                  description: rawDesc,
                  primaryTxPk: mId,
                  payload: {...args, 'txId': mId, 'name': bLabel},
                ),
              );
            }
          }
          break;

        case AiFixActionType.deleteDuplicate:
        case AiFixActionType.flipSign:
        case AiFixActionType.updateCategory:
        case AiFixActionType.updateTransaction:
          final txId = (args['txId'] ?? args['primaryTxPk'] ?? '').toString().trim();
          if (txId.isEmpty || !validTxIds.contains(txId)) continue;
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : typeName,
              description: rawDesc,
              primaryTxPk: txId,
              targetCategoryPk: args['categoryPk']?.toString(),
              walletPk: args['walletPk']?.toString(),
              payload: args,
            ),
          );
          break;

        case AiFixActionType.linkTransfer:
          final tx1 = (args['txId'] ?? args['primaryTxPk'] ?? '').toString().trim();
          final tx2 = (args['txId2'] ?? args['secondaryTxPk'] ?? '').toString().trim();
          if (tx1.isEmpty || tx2.isEmpty) continue;
          if (!validTxIds.contains(tx1) || !validTxIds.contains(tx2)) continue;
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : typeName,
              description: rawDesc,
              primaryTxPk: tx1,
              secondaryTxPk: tx2,
              payload: args,
            ),
          );
          break;

        case AiFixActionType.createAdjustment:
          final wPk = (args['walletPk'] ?? '').toString().trim();
          final delta = (args['amount'] ?? args['adjustmentAmount'] as num?)?.toDouble();
          if (wPk.isEmpty || delta == null || delta == 0) continue;
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : typeName,
              description: rawDesc,
              walletPk: wPk,
              adjustmentAmount: delta,
              payload: args,
            ),
          );
          break;

        case AiFixActionType.createTransaction:
          final amt = (args['amount'] as num?)?.toDouble() ?? 0;
          if (amt == 0) continue;
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : (args['name'] ?? typeName).toString(),
              description: rawDesc,
              payload: args,
            ),
          );
          break;

        case AiFixActionType.updateSpendingCap:
        case AiFixActionType.createOrUpdateBudget:
        case AiFixActionType.createOrUpdateGoal:
        case AiFixActionType.createOrUpdateAgent:
          out.add(
            AiFixProposal(
              proposalId: proposalId,
              actionType: actionType,
              title: rawTitle.isNotEmpty ? rawTitle : (args['name'] ?? typeName).toString(),
              description: rawDesc,
              payload: args,
            ),
          );
          break;
      }
    }
    return out;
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

    final l = AiCopilotL10n.current;
    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      facts.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final inst = agent != null
        ? l.agentInstructions(agent.agentId, agent.instructions)
        : l.t(
            'Bạn là cố vấn chi tiêu hằng ngày của EZWallet.',
            'You are EZWallet\'s daily spending coach.',
          );
    final sys = l.isVi
        ? '$inst\n'
            'Hồ sơ: ${_profileContextLine(profile, l)}.\n'
            'QUY TẮC: Chỉ dùng số liệu có trong JSON. Không bịa số hay mã giao dịch. Trả về JSON thuần: '
            '{"headline":"...<=12 từ","summary":"...1-2 câu","bullets":["..."],"actionTip":"...1 câu hành động","citations":[{"txId":"...","label":"..."}]}'
        : '$inst\n'
            'Profile: ${_profileContextLine(profile, l)}.\n'
            'RULES: Use only numbers present in the JSON. Never invent amounts or transaction IDs. Return plain JSON in English: '
            '{"headline":"...<=12 words","summary":"...1-2 sentences","bullets":["..."],"actionTip":"...1 action sentence","citations":[{"txId":"...","label":"..."}]}';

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

    final l = AiCopilotL10n.current;
    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      report.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final sys = l.isVi
        ? 'Bạn là kiểm toán viên tài chính cá nhân EZWallet. Tóm tắt ưu tiên kiểm tra các bất thường đã phát hiện. '
            'Chỉ trích dẫn txId có trong dữ liệu. Trả JSON: '
            '{"headline":"...","summary":"...","bullets":["..."],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}'
        : 'You are EZWallet\'s personal finance data reviewer. Prioritize the detected anomalies concisely in English. '
            'Cite only txIds present in the data. Return JSON: '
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

    final l = AiCopilotL10n.current;
    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      result.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final sys = l.isVi
        ? 'Bạn hỗ trợ đối soát số dư ví EZWallet. Giải thích ngắn gọn nguyên nhân có khả năng cao nhất và bước kiểm tra đầu tiên. '
            'Không bịa txId. Trả JSON: {"headline":"...","summary":"...","bullets":["..."],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}'
        : 'You help reconcile EZWallet wallet balances. Briefly explain the most likely cause and the first step to check in English. '
            'Never invent txIds. Return JSON: {"headline":"...","summary":"...","bullets":["..."],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}';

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

    final l = AiCopilotL10n.current;
    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      facts.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final inst = agent != null
        ? l.agentInstructions(agent.agentId, agent.instructions)
        : l.t(
            'Bạn là chuyên gia tối ưu dòng tiền cá nhân.',
            'You are a personal cash flow analyst.',
          );
    final sys = l.isVi
        ? '$inst\n'
            'Hồ sơ: ${_profileContextLine(profile, l)}.\n'
            'Chỉ dựa trên số liệu JSON. Trả JSON: '
            '{"headline":"...","summary":"...","bullets":["2-4 nhận xét & tối ưu cụ thể"],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}'
        : '$inst\n'
            'Profile: ${_profileContextLine(profile, l)}.\n'
            'Rely only on the JSON data. Return JSON in English: '
            '{"headline":"...","summary":"...","bullets":["2-4 specific insights & savings tips"],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}';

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

    final l = AiCopilotL10n.current;
    final tokenSaver = _effectiveTokenSaver(agent);
    final payload = AiPrivacyRedactor.redactPayload(
      sim.toCompactJson(),
      hideSensitiveNotes: _hideNotes,
    );
    final inst = agent != null
        ? l.agentInstructions(agent.agentId, agent.instructions)
        : l.t(
            'Bạn là cố vấn quyết định mua sắm thực tế.',
            'You are a practical purchase advisor.',
          );
    final sys = l.isVi
        ? '$inst\n'
            'Hồ sơ: ${_profileContextLine(profile, l)}.\n'
            'Trả JSON: {"headline":"...","summary":"...","bullets":["..."],"actionTip":"..."}'
        : '$inst\n'
            'Profile: ${_profileContextLine(profile, l)}.\n'
            'Return JSON in English: {"headline":"...","summary":"...","bullets":["..."],"actionTip":"..."}';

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
    final l = AiCopilotL10n.current;
    final greetingLang = detectGreetingLanguage(question);
    if (greetingLang != null) {
      final replyVi = greetingLang == 'vi';
      return AiNarrativeResponse(
        headline: replyVi ? 'Trợ lý' : 'Assistant',
        summary: replyVi
            ? 'Chào bạn. Muốn xem chi tiêu hôm nay không?'
            : 'Hi! Want to check today\'s spending?',
        suggestedFollowUps: replyVi
            ? const [
                'Hôm nay còn tiêu được bao nhiêu?',
                'Tháng này tiêu nhiều nhất vào gì?',
                'Còn hóa đơn nào sắp đến hạn?',
              ]
            : const [
                'How much can I spend today?',
                'Top spending this month?',
                'Any upcoming bills?',
              ],
        usedAi: true,
        tokensUsed: 0,
      );
    }

    final isNonOptLang = AiCopilotL10n.isLikelyNonViEnLanguage(question);
    final currentNow = _nowProvider();
    final baselineBrief = await AiLedgerFactEngine.buildDailyBriefFacts(
      db,
      allWallets,
      profile: profile,
      settings: settings,
      now: currentNow,
    );
    final validTxIds = <String>{...baselineBrief.validTxIds};
    final allowedMods = agent.allowedModules.toSet();
    final activeAuditFindings = <AuditFinding>[];
    if (allowedMods.isEmpty ||
        allowedMods.contains('transactions') ||
        allowedMods.contains('wallets')) {
      try {
        final audit = await AiTransactionAuditorEngine.auditTransactions(
          db,
          allWallets,
          lookbackDays: 30,
          now: currentNow,
          settings: settings,
        );
        activeAuditFindings.addAll(audit.findings);
        validTxIds.addAll(audit.validTxIds);
      } catch (_) {}
    }
    final findingsById = <String, AuditFinding>{
      for (final f in activeAuditFindings) f.findingId: f,
    };
    final dupBillGroups = <Map<String, dynamic>>[
      ...baselineBrief.duplicateBillGroups,
    ];
    final unpaidBills = <Map<String, dynamic>>[
      ...baselineBrief.overdueBills,
      ...baselineBrief.upcomingBills7Days,
    ];

    final (client, reason) = _resolveClientWithReason();
    if (client == null) {
      return AiNarrativeResponse(
        headline: fallbackHeadlineForReason(reason),
        summary: _localQaFallback(baselineBrief, question, reason: reason),
        bullets: [
          '${l.t('Hạn mức an toàn hôm nay', 'Safe daily spend')}: ${_fmt(baselineBrief.safeDailyAllowance)} ${baselineBrief.currencySymbol}',
          '${l.t('Đã chi tháng này', 'Spent this month')}: ${_fmt(baselineBrief.monthSpent)} ${baselineBrief.currencySymbol}',
          if (baselineBrief.hasBudget)
            '${l.t('Còn lại tháng', 'Left this month')}: ${_fmt(baselineBrief.budgetRemaining)} ${baselineBrief.currencySymbol}',
        ],
        actionTip: fallbackTipForReason(reason),
        nonOptimizedLanguage: isNonOptLang,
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

    final auditSummaryJson = AiPrivacyRedactor.redactPayload(
      activeAuditFindings
          .take(10)
          .map((f) => {
                ...f.toCompactJson(),
                if (f.proposal != null)
                  'proposalType': f.proposal!.actionType.name,
              })
          .toList(),
      hideSensitiveNotes: _hideNotes,
    );

    final snapshotPayload = <String, dynamic>{
      if (baselineJson is Map) ...Map<String, dynamic>.from(baselineJson),
      'ledgerCoverage': coverageJson,
      if (requestedPeriodJson != null) 'requestedPeriod': requestedPeriodJson,
      if (activeAuditFindings.isNotEmpty)
        'activeAuditFindings': auditSummaryJson,
    };

    final localizedInstructions =
        l.agentInstructions(agent.agentId, agent.instructions);
    final localizedAgentName = l.agentName(agent.agentId, agent.name);
    final sysPrompt = '$localizedInstructions\n'
        'Tone: ${agent.tone}. Profile: ${_profileContextLine(profile, l)}.\n'
        'Allowed modules: ${allowedMods.join(", ")}.\n'
        'LANGUAGE RULE: ALWAYS reply (answer, bullets, suggestedFollowUps, action titles) in the EXACT same language as the user\'s message, regardless of UI language.\n'
        'Baseline snapshot (includes ledgerCoverage, requestedPeriod, duplicateBillGroups, and activeAuditFindings):\n${jsonEncode(snapshotPayload)}\n'
        'If you need more detail, return only JSON {"needTool":{"name":"...","args":{...}}} with schema:\n'
        '- get_period_summary: {"start":"YYYY-MM-DD","end":"YYYY-MM-DD"} or {"month":"YYYY-MM"}\n'
        '- get_category_breakdown: {"start":"YYYY-MM-DD","end":"YYYY-MM-DD","month":"YYYY-MM","isIncome":false}\n'
        '- search_transactions: {"query":"...","start":"YYYY-MM-DD","end":"YYYY-MM-DD","limit":15}\n'
        '- get_audit_findings: {"lookbackDays":30}\n'
        '- get_subscription_audit: {"lookbackDays":180}\n'
        '- get_cashflow_forecast: {"horizonDays":30}\n'
        '- get_elastic_vault_plan: {"payoutVnd":null}\n'
        '- get_tax_deduction_summary: {"year":2027,"quarter":null}\n'
        '- get_categories: {}\n'
        '- get_budgets: {}\n'
        '- get_available_months: {}\n'
        '- get_budget_status: {}\n'
        '- get_wallet_balances: {}\n'
        '- get_upcoming_bills: {"days":30}\n'
        '- get_goals_and_loans: {}\n'
        '- get_stock_portfolio: {}\n'
        'If you have enough data, return JSON:\n'
        '{"answer":"...","bullets":["..."],"citations":[{"txId":"...","label":"..."}],"suggestedFollowUps":["..."],"actions":[{"type":"...","title":"...","args":{...}}]}\n'
        'Supported "actions" types (include ONLY when the user asks to perform an action):\n'
        '- dismissAuditFinding: {"findingId":"..."}\n'
        '- dismissDuplicateBill: {"groupKey":"...","name":"..."}\n'
        '- deleteDuplicate: {"txId":"..."}\n'
        '- flipSign: {"txId":"..."}\n'
        '- updateCategory: {"txId":"...","categoryPk":"..."}\n'
        '- linkTransfer: {"txId":"...","txId2":"..."}\n'
        '- markBillPaid: {"txId":"...","billName":"..."}\n'
        '- skipBill: {"txId":"...","billName":"..."} (use when user asks to skip, dismiss, ignore, or remove an unpaid/overdue subscription or bill from Today; billName matches all matching unpaid bills if txId omitted)\n'
        '- createAdjustment: {"walletPk":"...","amount":123}\n'
        '- createTransaction: {"name":"...","amount":50000,"income":false,"categoryName":"...","walletName":"...","note":"...","date":"YYYY-MM-DD"}\n'
        '- updateTransaction: {"txId":"...","name":"...","amount":50000,"income":false,"categoryName":"...","walletName":"...","note":"..."}\n'
        '- updateSpendingCap: {"monthlySpendingCap":5000000,"monthlyIncomeTarget":0,"savingsRateTargetPct":20,"personalRules":"..."}\n'
        '- createOrUpdateBudget: {"budgetPk":"","name":"...","amount":3000000,"pinned":true}\n'
        '- createOrUpdateGoal: {"objectivePk":"","name":"...","amount":10000000,"endDate":"YYYY-MM-DD"}\n'
        '- createOrUpdateAgent: {"agentId":"","name":"...","description":"...","instructions":"...","tone":"concise"}\n'
        'CRITICAL RULES: Never invent amounts, txIds, findingIds, or groupKeys. Never claim you dismissed, deleted, created, or modified anything unless you emit the matching object inside "actions".';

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
        maxTokens: tokenSaver ? 900 : 1400,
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
        if (toolName == 'get_audit_findings') {
          final rawGroups = toolOut.data['duplicateBillGroups'];
          if (rawGroups is List) {
            dupBillGroups
              ..clear()
              ..addAll(
                rawGroups
                    .whereType<Map>()
                    .map((m) => Map<String, dynamic>.from(m)),
              );
          }
        }
        final redactedToolData = AiPrivacyRedactor.redactPayload(
          toolOut.data,
          hideSensitiveNotes: _hideNotes,
        );

        // Call #2 (FINAL — never triggers a 3rd call)
        final secondSys = '$localizedInstructions\n'
            'LANGUAGE RULE: ALWAYS reply (answer, bullets, suggestedFollowUps, action titles) in the EXACT same language as the user\'s message, regardless of UI language.\n'
            'This is the FINAL reply. Do not call another tool. Use only the retrieved data below and return JSON:\n'
            '{"answer":"...","bullets":["..."],"citations":[{"txId":"...","label":"..."}],"suggestedFollowUps":["..."],"actions":[{"type":"...","title":"...","args":{...}}]}\n'
            'Never claim you changed data unless you emit the matching item in "actions".';
        final second = await client.postChatJsonCompletion(
          systemPrompt: secondSys,
          history: aiTurns,
          userPrompt:
              'Question: $redactedQ\nTool result ($toolName):\n${jsonEncode(redactedToolData)}',
          temperature: 0.2,
          maxTokens: tokenSaver ? 950 : 1450,
        );
        totalTokens += second.tokensUsed;

        final j2 = second.json;
        final ans2 = (j2['answer'] ?? j2['summary'] ?? '').toString().trim();
        if (ans2.isEmpty) {
          return AiNarrativeResponse(
            headline: l.t(
              'Kết quả truy vấn cục bộ ($toolName)',
              'Local query result ($toolName)',
            ),
            summary: l.t(
              'Đã truy xuất dữ liệu thực tế cho "$redactedQ". Không đủ câu trả lời AI ở lượt cuối, hiển thị tóm tắt an toàn từ dữ liệu gốc.',
              'Retrieved real data for "$redactedQ". Showing a direct summary from your ledger.',
            ),
            bullets: _summarizeToolDataBriefly(redactedToolData),
            nonOptimizedLanguage: isNonOptLang,
            usedAi: true,
            tokensUsed: totalTokens,
          );
        }
        return AiNarrativeResponse(
          headline: localizedAgentName,
          summary: ans2,
          bullets: _stringList(j2['bullets'], max: 5),
          citations: _filterCitations(j2['citations'], validTxIds),
          suggestedFollowUps: _stringList(j2['suggestedFollowUps'], max: 3),
          actions: _parseValidatedActions(
            j2['actions'],
            validTxIds: validTxIds,
            findingsById: findingsById,
            duplicateBillGroups: dupBillGroups,
            unpaidBills: unpaidBills,
          ),
          nonOptimizedLanguage: isNonOptLang,
          usedAi: true,
          tokensUsed: totalTokens,
        );
      }

      // Direct answer on Call #1
      final j1 = first.json;
      final ans1 = (j1['answer'] ?? j1['summary'] ?? '').toString().trim();
      return AiNarrativeResponse(
        headline: localizedAgentName,
        summary: ans1.isEmpty ? _localQaFallback(baselineBrief, question) : ans1,
        bullets: _stringList(j1['bullets'], max: 5),
        citations: _filterCitations(j1['citations'], validTxIds),
        suggestedFollowUps: _stringList(j1['suggestedFollowUps'], max: 3),
        actions: _parseValidatedActions(
          j1['actions'],
          validTxIds: validTxIds,
          findingsById: findingsById,
          duplicateBillGroups: dupBillGroups,
          unpaidBills: unpaidBills,
        ),
        nonOptimizedLanguage: isNonOptLang,
        usedAi: true,
        tokensUsed: totalTokens,
      );
    } catch (e) {
      final errReason = classifyException(e);
      return AiNarrativeResponse(
        headline: fallbackHeadlineForReason(errReason),
        summary: _localQaFallback(baselineBrief, question, reason: errReason),
        bullets: [
          '${l.t('Chi tháng này', 'Spent this month')}: ${_fmt(baselineBrief.monthSpent)} ${baselineBrief.currencySymbol}',
          '${l.t('Chi hôm nay', 'Spent today')}: ${_fmt(baselineBrief.todaySpent)} ${baselineBrief.currencySymbol}',
        ],
        actionTip: fallbackTipForReason(errReason),
        nonOptimizedLanguage: isNonOptLang,
        usedAi: false,
        fallbackReason: errReason,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Low-token Voice Transcript Polish (~3% AI text cleanup)
  // ---------------------------------------------------------------------------

  static const Set<String> _asciiViHints = <String>{
    'toi',
    'ban',
    'minh',
    'khong',
    'chua',
    'bao',
    'nhieu',
    'tien',
    'thang',
    'hom',
    'nay',
    'tuan',
    'nam',
    'chi',
    'tieu',
    'thu',
    'nhap',
    'ngan',
    'sach',
    'hoa',
    'don',
    'xoa',
    'them',
    'sua',
    'duoc',
    'voi',
    'cua',
    'giao',
    'dich',
    'kiem',
    'tra',
    'soat',
    'luong',
  };

  /// Returns `true` only when a cleaned voice transcript looks like it has
  /// STT artifacts, missing Vietnamese diacritics, or repeated stutter fragments.
  static bool needsLightVoicePolish(String cleaned) {
    final trimmed = cleaned.trim();
    if (trimmed.isEmpty) return false;
    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length < 3) return false;

    // 1. Repeated consecutive word stutter (e.g. "tháng tháng này").
    for (var i = 1; i < words.length; i++) {
      final prev = words[i - 1].toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
      final cur = words[i].toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
      if (prev.length >= 2 && prev == cur) return true;
    }

    // 2. Diacritic-less Vietnamese sentence (common on fast/offline STT).
    final hasViDiacritic = RegExp(
      r'[àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ]',
      caseSensitive: false,
    ).hasMatch(trimmed);
    if (!hasViDiacritic) {
      var viHintHits = 0;
      for (final w in words) {
        final norm = w.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
        if (_asciiViHints.contains(norm)) {
          viHintHits++;
          if (viHintHits >= 2) return true;
        }
      }
    }

    // 3. Weird STT spacing or punctuation artifacts.
    if (RegExp(r'\s[,.;:!?]|[,.;:]{2,}|[a-z][A-Z]').hasMatch(trimmed)) {
      return true;
    }
    return false;
  }

  /// Cleans a voice transcript with 0-token [VoiceTextCleaner] first and only
  /// calls a tiny <= 96-token AI polish pass when [needsLightVoicePolish] is true.
  /// Never answers the question; always falls back cleanly to the local text.
  Future<String> polishVoiceTranscript({
    required String rawTranscript,
    String languageCode = 'vi',
  }) async {
    final cleaned = VoiceTextCleaner.clean(rawTranscript);
    if (cleaned.isEmpty) return '';
    if (!needsLightVoicePolish(cleaned)) return cleaned;

    final (client, _) = _resolveClientWithReason();
    if (client == null) return cleaned;

    final langHint = languageCode.toLowerCase().startsWith('en')
        ? 'English'
        : 'Vietnamese';
    final sys =
        'Fix only speech-to-text typos, missing $langHint diacritics, stutter duplicates, '
        'and punctuation. Do NOT answer the text, do NOT change its meaning, and keep it concise. '
        'Return JSON only: {"t":"..."}';
    try {
      final res = await client
          .postJsonCompletion(
            systemPrompt: sys,
            userPrompt: cleaned,
            temperature: 0.0,
            maxTokens: 96,
          )
          .timeout(const Duration(seconds: 3));
      final polished = (res.json['t'] ?? '').toString().trim();
      if (polished.isEmpty || polished.length > cleaned.length * 2 + 24) {
        return cleaned;
      }
      return polished;
    } catch (_) {
      return cleaned;
    }
  }

  // ---------------------------------------------------------------------------
  // App-wide AI scan ("Quét & Tìm các vấn đề")
  // ---------------------------------------------------------------------------

  Future<AiNarrativeResponse> scanAppWideIssues({
    required AllWallets allWallets,
    required AuditReport localReport,
    AiAgentConfig? agent,
    Map<String, dynamic>? settings,
  }) async {
    final l = AiCopilotL10n.current;
    final currentNow = _nowProvider();
    final profile = await AiCopilotStorageRepository(db).getProfile();
    final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
      db,
      allWallets,
      profile: profile,
      settings: settings,
      now: currentNow,
    );
    final validTxIds = <String>{
      ...facts.validTxIds,
      ...localReport.validTxIds,
    };
    final localFallback = _localAppWideScanSummary(facts, localReport);
    final (client, reason) = _resolveClientWithReason();
    if (client == null) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: fallbackTipForReason(reason),
        usedAi: false,
        fallbackReason: reason,
      );
    }

    final lookbackStart =
        currentNow.subtract(Duration(days: localReport.lookbackDays));
    final allTxs = await db.select(db.transactions).get();
    final recentTxs = allTxs
        .where((tx) =>
            !tx.dateCreated.isBefore(lookbackStart) &&
            !tx.dateCreated.isAfter(currentNow))
        .toList()
      ..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
    final walletNames = {for (final w in allWallets.list) w.walletPk: w.name};
    final cats = await db.getAllCategories(includeSubCategories: true);
    final catNames = {for (final c in cats) c.categoryPk: c.name};
    final txSample = recentTxs.take(35).map((tx) {
      validTxIds.add(tx.transactionPk);
      return {
        'txId': tx.transactionPk,
        'name': tx.name,
        'amount': tx.amount,
        'income': tx.income,
        'paid': tx.paid,
        'skipPaid': tx.skipPaid,
        'wallet': walletNames[tx.walletFk] ?? tx.walletFk,
        'category': catNames[tx.categoryFk] ?? tx.categoryFk,
        'date': '${tx.dateCreated.day}/${tx.dateCreated.month}/${tx.dateCreated.year}',
      };
    }).toList();

    final rawSnapshot = <String, dynamic>{
      'brief': facts.toCompactJson(),
      'hasBudget': facts.hasBudget,
      'budgetSource': facts.hasBudget ? facts.budgetSourceLabel : 'none',
      'budgetLimit': facts.budgetLimit,
      'monthlySpendingCap': profile.monthlySpendingCap,
      'localAuditCount': localReport.findings.length,
      'localAuditTop': localReport.findings
          .take(8)
          .map((f) => f.toCompactJson())
          .toList(),
      'walletCount': allWallets.list.length,
      'recentTransactions': txSample,
    };
    final payload = AiPrivacyRedactor.redactPayload(
      rawSnapshot,
      hideSensitiveNotes: _hideNotes,
    );

    final tokenSaver = _effectiveTokenSaver(agent);
    final sys = l.isVi
        ? 'Bạn là trợ lý rà soát tổng thể ứng dụng EZWallet. Hãy quét TOÀN BỘ dữ liệu (hóa đơn quá hạn/sắp tới, đăng ký trùng lặp, nhịp chi tiêu/ngân sách, danh mục chi bất thường, ví, giao dịch gần đây) để tìm ra các vấn đề đáng chú ý ngay cả khi localAuditCount = 0. Chỉ trích dẫn txId có thật. '
            'QUY TẮC NGÂN SÁCH: Nếu hasBudget = true (kể cả khi budgetSource là chi tối đa mỗi tháng / monthlySpendingCap hoặc ngân sách), TUYỆT ĐỐI KHÔNG được nói "chưa thiết lập ngân sách" hay yêu cầu người dùng tạo ngân sách. Chỉ dựa vào budgetLimit, budgetRemaining và status. Trả JSON thuần: '
            '{"headline":"...","summary":"...","bullets":["...tối đa 6 vấn đề cụ thể"],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}'
        : 'You are EZWallet\'s app-wide issue scanner. Inspect ALL provided data (overdue/upcoming bills, duplicate subscriptions, spending pace & budgets, unusual categories, wallets, recent transactions) to surface any issues worth attention even when localAuditCount = 0. Cite only real txIds. '
            'BUDGET RULE: When hasBudget = true (including monthlySpendingCap or any active budget), NEVER say "no budget set" or tell the user to create a budget. Base your analysis on budgetLimit, budgetRemaining, and status. Return plain JSON in English: '
            '{"headline":"...","summary":"...","bullets":["...up to 6 concrete issues"],"actionTip":"...","citations":[{"txId":"...","label":"..."}]}';

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: sys,
        userPrompt: jsonEncode(payload),
        temperature: 0.2,
        maxTokens: tokenSaver ? 850 : 1300,
      );
      final j = res.json;
      return AiNarrativeResponse(
        headline: (j['headline'] ?? localFallback.headline).toString().trim(),
        summary: (j['summary'] ?? localFallback.summary).toString().trim(),
        bullets: _stringList(j['bullets'], max: 6),
        actionTip: (j['actionTip'] ?? localFallback.actionTip).toString().trim(),
        citations: _filterCitations(j['citations'], validTxIds),
        usedAi: true,
        tokensUsed: res.tokensUsed,
      );
    } catch (e) {
      return AiNarrativeResponse(
        headline: localFallback.headline,
        summary: localFallback.summary,
        bullets: localFallback.bullets,
        actionTip: fallbackTipForReason(classifyException(e)),
        usedAi: false,
        fallbackReason: classifyException(e),
      );
    }
  }

  AiNarrativeResponse _localAppWideScanSummary(
    DailyBriefFacts facts,
    AuditReport r,
  ) {
    final l = AiCopilotL10n.current;
    final issues = <String>[];
    if (r.findings.isNotEmpty) {
      issues.add(l.t(
        '${r.findings.length} mục bất thường trong sổ giao dịch.',
        '${r.findings.length} ledger anomalies detected.',
      ));
    }
    if (facts.duplicateBillGroups.isNotEmpty) {
      issues.add(l.t(
        '${facts.duplicateBillGroups.length} nhóm hóa đơn nghi trùng lặp.',
        '${facts.duplicateBillGroups.length} suspected duplicate bill groups.',
      ));
    }
    if (facts.overdueBills.isNotEmpty) {
      issues.add(l.t(
        '${facts.overdueBills.length} hóa đơn quá hạn chưa xử lý.',
        '${facts.overdueBills.length} overdue bills awaiting action.',
      ));
    }
    if (facts.statusLevel == 'over') {
      issues.add(l.t(
        'Nhịp chi tháng này đang vượt hạn mức.',
        'This month\'s spending pace is over your limit.',
      ));
    } else if (facts.statusLevel == 'warn') {
      issues.add(l.t(
        'Chi tiêu tháng này gần chạm ngưỡng hạn mức.',
        'This month\'s spending is approaching your limit.',
      ));
    }
    if (issues.isEmpty) {
      return AiNarrativeResponse(
        headline: l.t('Chưa thấy vấn đề cục bộ', 'No local issues spotted'),
        summary: l.t(
          'Cần kết nối AI để quét sâu toàn bộ dữ liệu ứng dụng.',
          'Connect AI to run a deeper app-wide scan.',
        ),
        actionTip: '',
      );
    }
    return AiNarrativeResponse(
      headline: l.t(
        'Phát hiện ${issues.length} nhóm vấn đề',
        'Found ${issues.length} issue areas',
      ),
      summary: l.t(
        'Tóm tắt nhanh trên máy (cần AI để phân tích sâu hơn).',
        'Quick on-device summary (connect AI for deeper analysis).',
      ),
      bullets: issues,
      actionTip: '',
    );
  }

  // ---------------------------------------------------------------------------
  // Deterministic 0-token fallbacks
  // ---------------------------------------------------------------------------

  AiNarrativeResponse _localDailyBrief(DailyBriefFacts f) {
    final l = AiCopilotL10n.current;
    final cur = f.currencySymbol;
    if (!f.hasBudget) {
      return AiNarrativeResponse(
        headline: l.t('Chưa đặt hạn mức tháng', 'No monthly limit set'),
        summary: l.t(
          'Tháng này bạn đã chi ${_fmt(f.monthSpent)} $cur (hôm nay ${_fmt(f.todaySpent)} $cur).',
          'You have spent ${_fmt(f.monthSpent)} $cur this month (${_fmt(f.todaySpent)} $cur today).',
        ),
        bullets: [
          if (f.upcomingBills7Days.isNotEmpty)
            l.t(
              'Có ${f.upcomingBills7Days.length} hóa đơn sắp đến trong 7 ngày tới.',
              '${f.upcomingBills7Days.length} upcoming bills in the next 7 days.',
            ),
        ],
        actionTip: l.t(
          'Đặt chi tối đa mỗi tháng để xem mức tiêu hôm nay.',
          'Set a monthly limit to see today\'s safe spend.',
        ),
      );
    }
    final statusMsg = f.statusLevel == 'over'
        ? l.t('Vượt hạn mức dự kiến', 'Projected over limit')
        : f.statusLevel == 'warn'
            ? l.t('Cần kiểm soát nhịp chi', 'Watch your spending pace')
            : l.t('Nhịp chi tiêu an toàn', 'Spending pace on track');
    final leftToday = f.todayRemaining >= 0
        ? l.t(
            'còn có thể tiêu ${_fmt(f.todayRemaining)} $cur hôm nay',
            '${_fmt(f.todayRemaining)} $cur left to spend today',
          )
        : l.t(
            'đã vượt ${_fmt(f.todayRemaining.abs())} $cur so với mức ngày',
            '${_fmt(f.todayRemaining.abs())} $cur over today\'s pace',
          );
    return AiNarrativeResponse(
      headline: statusMsg,
      summary: l.t(
        'Ngân sách ${f.budgetSourceLabel} còn ${_fmt(f.budgetRemaining)} $cur cho ${f.daysLeftInPeriod} ngày tới; bạn $leftToday.',
        '${f.budgetSourceLabel} has ${_fmt(f.budgetRemaining)} $cur left for ${f.daysLeftInPeriod} days; $leftToday.',
      ),
      bullets: [
        l.t(
          'Mức an toàn/ngày: ${_fmt(f.safeDailyAllowance)} $cur',
          'Safe daily spend: ${_fmt(f.safeDailyAllowance)} $cur',
        ),
        l.t(
          'Đã chi tháng này: ${_fmt(f.monthSpent)} / ${_fmt(f.budgetLimit)} $cur (${f.budgetPercentUsed.toStringAsFixed(0)}%)',
          'Spent this month: ${_fmt(f.monthSpent)} / ${_fmt(f.budgetLimit)} $cur (${f.budgetPercentUsed.toStringAsFixed(0)}%)',
        ),
        if (f.upcomingBills7Days.isNotEmpty)
          l.t(
            'Sắp tới 7 ngày: ${f.upcomingBills7Days.length} khoản chờ thanh toán',
            'Next 7 days: ${f.upcomingBills7Days.length} unpaid bills',
          ),
      ],
      actionTip: f.statusLevel == 'ok'
          ? l.t(
              'Tiếp tục giữ nhịp dưới ${_fmt(f.safeDailyAllowance)} $cur/ngày.',
              'Keep spending under ${_fmt(f.safeDailyAllowance)} $cur/day.',
            )
          : l.t(
              'Ưu tiên chi thiết yếu và hoãn khoản không gấp trong vài ngày tới.',
              'Focus on essentials and defer non-urgent spending for a few days.',
            ),
    );
  }

  AiNarrativeResponse _localAuditSummary(AuditReport r) {
    final l = AiCopilotL10n.current;
    if (r.findings.isEmpty) {
      return AiNarrativeResponse(
        headline: l.t('Sổ sách sạch sẽ', 'Ledger looks clean'),
        summary: l.t(
          'Đã quét ${r.scannedCount} giao dịch trong ${r.lookbackDays} ngày qua, chưa thấy lỗi nào.',
          'Scanned ${r.scannedCount} transactions over the last ${r.lookbackDays} days with no issues.',
        ),
        actionTip: l.t(
          'Bạn có thể thử Khớp số dư ví để kiểm tra lại.',
          'You can run Check balance to double-check a wallet.',
        ),
      );
    }
    return AiNarrativeResponse(
      headline: l.t(
        'Có ${r.findings.length} mục cần xem',
        '${r.findings.length} items to review',
      ),
      summary: l.t(
        'Đã quét ${r.scannedCount} giao dịch trong ${r.lookbackDays} ngày qua.',
        'Scanned ${r.scannedCount} transactions over the last ${r.lookbackDays} days.',
      ),
      bullets: r.findings
          .take(4)
          .map((f) => '${f.title}: ${f.reason}')
          .toList(growable: false),
      actionTip: l.t(
        'Xem trước từng mục rồi xác nhận để sửa an toàn.',
        'Preview each item and confirm to fix safely.',
      ),
    );
  }

  AiNarrativeResponse _localReconciliationSummary(ReconciliationResult r) {
    final l = AiCopilotL10n.current;
    if (r.isBalanced) {
      return AiNarrativeResponse(
        headline: l.t('Ví đã khớp số dư', 'Wallet balance matches'),
        summary: l.t(
          'Số dư trên sổ và thực tế của "${r.walletName}" khớp hoàn toàn.',
          'Ledger and actual balance for "${r.walletName}" match.',
        ),
      );
    }
    final sign = r.delta > 0 ? '+' : '-';
    return AiNarrativeResponse(
      headline: l.t(
        'Lệch $sign${_fmt(r.delta.abs())} trên "${r.walletName}"',
        'Gap of $sign${_fmt(r.delta.abs())} on "${r.walletName}"',
      ),
      summary: r.hypotheses.length > 1
          ? l.t(
              'Tìm thấy ${r.hypotheses.length - 1} giả thuyết khớp giao dịch gần đây.',
              'Found ${r.hypotheses.length - 1} matching hypotheses from recent transactions.',
            )
          : l.t(
              'Chưa tìm thấy tổ hợp giao dịch khớp tự động. Bạn có thể tạo bút toán điều chỉnh.',
              'No automatic match found. You can create a balance adjustment.',
            ),
      bullets: r.hypotheses
          .take(3)
          .map((h) => h.title)
          .toList(growable: false),
      actionTip: l.t(
        'Kiểm tra giả thuyết có độ tin cậy cao nhất trước khi điều chỉnh.',
        'Check the highest-confidence hypothesis before adjusting.',
      ),
    );
  }

  AiNarrativeResponse _localSelectiveSummary(SelectiveSummaryFacts f) {
    final l = AiCopilotL10n.current;
    final cur = f.currencySymbol;
    final expDelta = f.expenseDeltaPct != null
        ? ' (${f.expenseDeltaPct! >= 0 ? '+' : ''}${f.expenseDeltaPct!.toStringAsFixed(0)}% ${l.t('so kỳ trước', 'vs prior period')})'
        : '';
    return AiNarrativeResponse(
      headline: l.t('Tóm tắt ${f.periodLabel}', 'Summary: ${f.periodLabel}'),
      summary: l.t(
        'Thu ${_fmt(f.income)} $cur · Chi ${_fmt(f.expense)} $cur$expDelta · Chênh lệch ${_fmt(f.netCashflow)} $cur.',
        'Income ${_fmt(f.income)} $cur · Expense ${_fmt(f.expense)} $cur$expDelta · Net ${_fmt(f.netCashflow)} $cur.',
      ),
      bullets: [
        '${l.t('Tỷ lệ tiết kiệm', 'Savings rate')}: ${f.savingsRatePct.toStringAsFixed(1)}%',
        '${l.t('Trung bình chi/ngày', 'Average spend/day')}: ${_fmt(f.dailyAverageExpense)} $cur',
        if (f.categoryBreakdown.isNotEmpty)
          '${l.t('Nhóm lớn nhất', 'Top category')}: ${f.categoryBreakdown.first['name']} (${f.categoryBreakdown.first['pct']}%)',
      ],
      actionTip: l.t(
        'Rà soát top danh mục chiếm tỷ trọng cao để đặt mục tiêu tối ưu kỳ tới.',
        'Review your largest categories to set a tighter goal next period.',
      ),
    );
  }

  AiNarrativeResponse _localPurchaseVerdict(PurchaseSimulationResult s) {
    final l = AiCopilotL10n.current;
    final title = switch (s.verdict) {
      PurchaseVerdict.safe => l.t('Trong ngưỡng an toàn', 'Safe to consider'),
      PurchaseVerdict.caution => l.t('Cần cân nhắc thêm', 'Proceed with caution'),
      PurchaseVerdict.risky => l.t('Rủi ro dòng tiền cao', 'High cash flow risk'),
    };
    return AiNarrativeResponse(
      headline: title,
      summary: l.t(
        'Sau khi trừ hóa đơn 30 ngày và khoản "${s.itemName}", tiền mặt còn lại ước tính ${_fmt(s.cashAfterPurchaseAndBills)}.',
        'After 30-day bills and "${s.itemName}", estimated cash left is ${_fmt(s.cashAfterPurchaseAndBills)}.',
      ),
      bullets: s.reasons,
      actionTip: s.verdict == PurchaseVerdict.safe
          ? l.t(
              'Bạn có thể cân nhắc mua nếu món đồ thực sự cần thiết.',
              'This looks affordable if you really need it.',
            )
          : l.t(
              'Nên trì hoãn, chọn phương án rẻ hơn hoặc tích lũy thêm trước khi mua.',
              'Consider delaying, choosing a cheaper option, or saving up first.',
            ),
    );
  }

  String _localQaFallback(DailyBriefFacts f, String q, {String? reason}) {
    final l = AiCopilotL10n.current;
    final cur = f.currencySymbol;
    final prefix = switch (reason) {
      'no_api_key' => l.t(
          'Chưa có khóa AI nên chưa thể trả lời tự do.',
          'No AI key is set yet for free-form chat.',
        ),
      'ai_disabled' => l.t(
          'AI đang tắt trong cài đặt.',
          'AI is turned off in Settings.',
        ),
      'all_slots_disabled' => l.t(
          'Chưa bật khóa AI nào.',
          'No AI key is enabled.',
        ),
      'offline' => l.t(
          'Không có kết nối mạng để hỏi AI.',
          'You are offline and cannot reach AI right now.',
        ),
      'auth_error' => l.t(
          'Khóa AI không hợp lệ hoặc đã hết hạn.',
          'Your AI key is invalid or expired.',
        ),
      'demo_mode' => l.t(
          'Tạm tắt AI khi dùng chế độ dùng thử.',
          'AI is paused while demo mode is active.',
        ),
      _ => l.t('Hiện chưa kết nối được AI.', 'Cannot reach AI right now.'),
    };
    return l.t(
      '$prefix Số liệu nhanh trên máy: tháng này thu ${_fmt(f.monthIncome)} $cur, chi ${_fmt(f.monthSpent)} $cur, hôm nay chi ${_fmt(f.todaySpent)} $cur.',
      '$prefix On-device snapshot: this month income ${_fmt(f.monthIncome)} $cur, expense ${_fmt(f.monthSpent)} $cur, today ${_fmt(f.todaySpent)} $cur.',
    );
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

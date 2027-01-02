import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:flutter/foundation.dart';

/// 5-state lifecycle mirroring `FinaMapLifecycleState`.
enum AiCopilotLifecycleState {
  notInstalled,
  enabledReady,
  missingFiles,
  disabled,
  invalidOrIncompatible,
}

enum AiExecutionMode {
  ask,
  turbo,
}

enum AiFixActionType {
  deleteDuplicate,
  flipSign,
  updateCategory,
  linkTransfer,
  createAdjustment,
  markBillPaid,
  skipBill,
  dismissAuditFinding,
  dismissDuplicateBill,
  restoreDismissedIssue,
  createTransaction,
  updateTransaction,
  updateSpendingCap,
  createOrUpdateBudget,
  createOrUpdateGoal,
  createOrUpdateAgent,
}

enum AiAuditAnomalyType {
  duplicate,
  unlinkedTransfer,
  wrongSign,
  categoryMismatch,
  amountOutlier,
  abnormalRecurring,
}

enum AiAuditSeverity {
  high,
  medium,
  low,
}

@immutable
class AiFinancialProfile {
  final double monthlyIncomeTarget;
  final double savingsRateTargetPct;
  final double monthlySpendingCap;
  final String personalRules;
  final DateTime updatedAt;

  const AiFinancialProfile({
    this.monthlyIncomeTarget = 0,
    this.savingsRateTargetPct = 20,
    this.monthlySpendingCap = 0,
    this.personalRules = '',
    required this.updatedAt,
  });

  factory AiFinancialProfile.empty() => AiFinancialProfile(
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );

  AiFinancialProfile copyWith({
    double? monthlyIncomeTarget,
    double? savingsRateTargetPct,
    double? monthlySpendingCap,
    String? personalRules,
    DateTime? updatedAt,
  }) {
    return AiFinancialProfile(
      monthlyIncomeTarget: monthlyIncomeTarget ?? this.monthlyIncomeTarget,
      savingsRateTargetPct: savingsRateTargetPct ?? this.savingsRateTargetPct,
      monthlySpendingCap: monthlySpendingCap ?? this.monthlySpendingCap,
      personalRules: personalRules ?? this.personalRules,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'monthlyIncomeTarget': monthlyIncomeTarget,
        'savingsRateTargetPct': savingsRateTargetPct,
        'monthlySpendingCap': monthlySpendingCap,
        'personalRules': personalRules,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory AiFinancialProfile.fromJson(Map<String, dynamic> json) {
    return AiFinancialProfile(
      monthlyIncomeTarget:
          (json['monthlyIncomeTarget'] as num?)?.toDouble() ?? 0,
      savingsRateTargetPct:
          (json['savingsRateTargetPct'] as num?)?.toDouble() ?? 20,
      monthlySpendingCap:
          (json['monthlySpendingCap'] as num?)?.toDouble() ?? 0,
      personalRules: (json['personalRules'] ?? '').toString(),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString())
              ?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

@immutable
class AiAgentConfig {
  final String agentId;
  final String name;
  final String description;
  final String iconKey;
  final String colorHex;
  final String instructions;
  final List<String> allowedModules;
  final List<String> scopedWalletPks;
  final List<String> scopedCategoryPks;

  /// `'concise'`, `'detailed'`, or `'friendly'`.
  final String tone;
  final bool tokenSaver;
  final bool isBuiltIn;
  final bool pinned;
  final DateTime updatedAt;

  const AiAgentConfig({
    required this.agentId,
    required this.name,
    this.description = '',
    this.iconKey = 'sparkles',
    this.colorHex = '#0075DE',
    this.instructions = '',
    this.allowedModules = const ['summary', 'transactions', 'budgets'],
    this.scopedWalletPks = const [],
    this.scopedCategoryPks = const [],
    this.tone = 'concise',
    this.tokenSaver = true,
    this.isBuiltIn = false,
    this.pinned = false,
    required this.updatedAt,
  });

  AiAgentConfig copyWith({
    String? name,
    String? description,
    String? iconKey,
    String? colorHex,
    String? instructions,
    List<String>? allowedModules,
    List<String>? scopedWalletPks,
    List<String>? scopedCategoryPks,
    String? tone,
    bool? tokenSaver,
    bool? isBuiltIn,
    bool? pinned,
    DateTime? updatedAt,
  }) {
    return AiAgentConfig(
      agentId: agentId,
      name: name ?? this.name,
      description: description ?? this.description,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      instructions: instructions ?? this.instructions,
      allowedModules: allowedModules ?? this.allowedModules,
      scopedWalletPks: scopedWalletPks ?? this.scopedWalletPks,
      scopedCategoryPks: scopedCategoryPks ?? this.scopedCategoryPks,
      tone: tone ?? this.tone,
      tokenSaver: tokenSaver ?? this.tokenSaver,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      pinned: pinned ?? this.pinned,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'agentId': agentId,
        'name': name,
        'description': description,
        'iconKey': iconKey,
        'colorHex': colorHex,
        'instructions': instructions,
        'allowedModules': allowedModules,
        'scopedWalletPks': scopedWalletPks,
        'scopedCategoryPks': scopedCategoryPks,
        'tone': tone,
        'tokenSaver': tokenSaver,
        'isBuiltIn': isBuiltIn,
        'pinned': pinned,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory AiAgentConfig.fromJson(Map<String, dynamic> json) {
    List<String> strList(Object? raw) {
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }

    return AiAgentConfig(
      agentId: (json['agentId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      iconKey: (json['iconKey'] ?? 'sparkles').toString(),
      colorHex: (json['colorHex'] ?? '#0075DE').toString(),
      instructions: (json['instructions'] ?? '').toString(),
      allowedModules: strList(json['allowedModules']),
      scopedWalletPks: strList(json['scopedWalletPks']),
      scopedCategoryPks: strList(json['scopedCategoryPks']),
      tone: (json['tone'] ?? 'concise').toString(),
      tokenSaver: json['tokenSaver'] != false,
      isBuiltIn: json['isBuiltIn'] == true,
      pinned: json['pinned'] == true,
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString())
              ?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

@immutable
class AiCitationRef {
  final String txId;
  final String label;
  final String amountFormatted;

  const AiCitationRef({
    required this.txId,
    required this.label,
    this.amountFormatted = '',
  });

  Map<String, dynamic> toJson() => {
        'txId': txId,
        'label': label,
        'amountFormatted': amountFormatted,
      };

  factory AiCitationRef.fromJson(Map<String, dynamic> json) {
    return AiCitationRef(
      txId: (json['txId'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      amountFormatted: (json['amountFormatted'] ?? '').toString(),
    );
  }
}

@immutable
class AiFixProposal {
  final String proposalId;
  final AiFixActionType actionType;
  final String title;
  final String description;
  final String? primaryTxPk;
  final String? secondaryTxPk;
  final String? targetCategoryPk;
  final String? walletPk;
  final double? adjustmentAmount;
  final double confidence;
  final Map<String, dynamic> payload;

  const AiFixProposal({
    required this.proposalId,
    required this.actionType,
    required this.title,
    required this.description,
    this.primaryTxPk,
    this.secondaryTxPk,
    this.targetCategoryPk,
    this.walletPk,
    this.adjustmentAmount,
    this.confidence = 0.85,
    this.payload = const {},
  });

  bool get isLightAction =>
      actionType == AiFixActionType.dismissAuditFinding ||
      actionType == AiFixActionType.dismissDuplicateBill ||
      actionType == AiFixActionType.restoreDismissedIssue;

  Map<String, dynamic> toJson() => {
        'proposalId': proposalId,
        'actionType': actionType.name,
        'title': title,
        'description': description,
        'primaryTxPk': primaryTxPk,
        'secondaryTxPk': secondaryTxPk,
        'targetCategoryPk': targetCategoryPk,
        'walletPk': walletPk,
        'adjustmentAmount': adjustmentAmount,
        'confidence': confidence,
        if (payload.isNotEmpty) 'payload': payload,
      };

  factory AiFixProposal.fromJson(Map<String, dynamic> json) {
    final rawType = (json['actionType'] ?? '').toString();
    final action = AiFixActionType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => AiFixActionType.createAdjustment,
    );
    final rawPayload = json['payload'];
    return AiFixProposal(
      proposalId: (json['proposalId'] ?? '').toString(),
      actionType: action,
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      primaryTxPk: json['primaryTxPk']?.toString(),
      secondaryTxPk: json['secondaryTxPk']?.toString(),
      targetCategoryPk: json['targetCategoryPk']?.toString(),
      walletPk: json['walletPk']?.toString(),
      adjustmentAmount: (json['adjustmentAmount'] as num?)?.toDouble(),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.85,
      payload: rawPayload is Map
          ? Map<String, dynamic>.from(rawPayload)
          : const {},
    );
  }
}

@immutable
class AiChatActionCard {
  final String actionId;
  final AiFixProposal proposal;

  /// `'pending'`, `'executed'`, `'cancelled'`, or `'failed'`.
  final String status;
  final String? resultMessage;
  final String? previewBefore;
  final String? previewAfter;

  const AiChatActionCard({
    required this.actionId,
    required this.proposal,
    this.status = 'pending',
    this.resultMessage,
    this.previewBefore,
    this.previewAfter,
  });

  AiChatActionCard copyWith({
    String? status,
    String? resultMessage,
    String? previewBefore,
    String? previewAfter,
  }) =>
      AiChatActionCard(
        actionId: actionId,
        proposal: proposal,
        status: status ?? this.status,
        resultMessage: resultMessage ?? this.resultMessage,
        previewBefore: previewBefore ?? this.previewBefore,
        previewAfter: previewAfter ?? this.previewAfter,
      );

  Map<String, dynamic> toJson() => {
        'actionId': actionId,
        'proposal': proposal.toJson(),
        'status': status,
        if (resultMessage != null) 'resultMessage': resultMessage,
        if (previewBefore != null) 'previewBefore': previewBefore,
        if (previewAfter != null) 'previewAfter': previewAfter,
      };

  factory AiChatActionCard.fromJson(Map<String, dynamic> json) {
    final rawProposal = json['proposal'];
    final proposalMap = rawProposal is Map
        ? Map<String, dynamic>.from(rawProposal)
        : const <String, dynamic>{};
    return AiChatActionCard(
      actionId: (json['actionId'] ?? '').toString(),
      proposal: AiFixProposal.fromJson(proposalMap),
      status: (json['status'] ?? 'pending').toString(),
      resultMessage: json['resultMessage']?.toString(),
      previewBefore: json['previewBefore']?.toString(),
      previewAfter: json['previewAfter']?.toString(),
    );
  }
}

@immutable
class AiSavedReport {
  final String reportId;
  final String type;
  final String title;
  final String periodLabel;
  final String filterSummary;
  final String headline;
  final String summary;
  final List<String> bullets;
  final String actionTip;
  final Map<String, dynamic> kpiFacts;
  final List<AiCitationRef> citations;
  final bool pinned;
  final bool usedAi;
  final int tokensUsed;
  final DateTime createdAt;

  const AiSavedReport({
    required this.reportId,
    required this.type,
    required this.title,
    this.periodLabel = '',
    this.filterSummary = '',
    required this.headline,
    required this.summary,
    this.bullets = const [],
    this.actionTip = '',
    this.kpiFacts = const {},
    this.citations = const [],
    this.pinned = false,
    this.usedAi = false,
    this.tokensUsed = 0,
    required this.createdAt,
  });

  AiSavedReport copyWith({bool? pinned}) => AiSavedReport(
        reportId: reportId,
        type: type,
        title: title,
        periodLabel: periodLabel,
        filterSummary: filterSummary,
        headline: headline,
        summary: summary,
        bullets: bullets,
        actionTip: actionTip,
        kpiFacts: kpiFacts,
        citations: citations,
        pinned: pinned ?? this.pinned,
        usedAi: usedAi,
        tokensUsed: tokensUsed,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'reportId': reportId,
        'type': type,
        'title': title,
        'periodLabel': periodLabel,
        'filterSummary': filterSummary,
        'headline': headline,
        'summary': summary,
        'bullets': bullets,
        'actionTip': actionTip,
        'kpiFacts': kpiFacts,
        'citations': citations.map((c) => c.toJson()).toList(),
        'pinned': pinned,
        'usedAi': usedAi,
        'tokensUsed': tokensUsed,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory AiSavedReport.fromJson(Map<String, dynamic> json) {
    return AiSavedReport(
      reportId: (json['reportId'] ?? '').toString(),
      type: (json['type'] ?? 'summary').toString(),
      title: (json['title'] ?? '').toString(),
      periodLabel: (json['periodLabel'] ?? '').toString(),
      filterSummary: (json['filterSummary'] ?? '').toString(),
      headline: (json['headline'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      bullets: (json['bullets'] is List)
          ? (json['bullets'] as List).map((e) => e.toString()).toList()
          : const [],
      actionTip: (json['actionTip'] ?? '').toString(),
      kpiFacts: (json['kpiFacts'] is Map)
          ? Map<String, dynamic>.from(json['kpiFacts'] as Map)
          : const {},
      citations: (json['citations'] is List)
          ? (json['citations'] as List)
              .whereType<Map>()
              .map((m) => AiCitationRef.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      pinned: json['pinned'] == true,
      usedAi: json['usedAi'] == true,
      tokensUsed: (json['tokensUsed'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString())
              ?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class AiChatSession {
  final String sessionId;
  final String agentId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AiChatSession({
    required this.sessionId,
    required this.agentId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  AiChatSession copyWith({String? title, DateTime? updatedAt}) => AiChatSession(
        sessionId: sessionId,
        agentId: agentId,
        title: title ?? this.title,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'agentId': agentId,
        'title': title,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory AiChatSession.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return AiChatSession(
      sessionId: (json['sessionId'] ?? '').toString(),
      agentId: (json['agentId'] ?? 'master_copilot').toString(),
      title: (json['title'] ??
              AiCopilotL10n.current.t('Cuộc trò chuyện mới', 'New chat'))
          .toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString())?.toUtc() ??
              now,
      updatedAt:
          DateTime.tryParse((json['updatedAt'] ?? '').toString())?.toUtc() ??
              now,
    );
  }
}

@immutable
class AiChatMessage {
  final String messageId;
  final String sessionId;

  /// `'user'` or `'assistant'`.
  final String role;
  final String content;
  final List<String> bullets;
  final List<AiCitationRef> citations;
  final List<String> suggestedFollowUps;
  final List<AiChatActionCard> actions;
  final bool nonOptimizedLanguage;
  final bool usedAi;
  final int tokensUsed;
  final DateTime createdAt;

  const AiChatMessage({
    required this.messageId,
    required this.sessionId,
    required this.role,
    required this.content,
    this.bullets = const [],
    this.citations = const [],
    this.suggestedFollowUps = const [],
    this.actions = const [],
    this.nonOptimizedLanguage = false,
    this.usedAi = false,
    this.tokensUsed = 0,
    required this.createdAt,
  });

  AiChatMessage copyWith({
    String? content,
    List<String>? bullets,
    List<AiCitationRef>? citations,
    List<String>? suggestedFollowUps,
    List<AiChatActionCard>? actions,
    bool? nonOptimizedLanguage,
    bool? usedAi,
    int? tokensUsed,
  }) =>
      AiChatMessage(
        messageId: messageId,
        sessionId: sessionId,
        role: role,
        content: content ?? this.content,
        bullets: bullets ?? this.bullets,
        citations: citations ?? this.citations,
        suggestedFollowUps: suggestedFollowUps ?? this.suggestedFollowUps,
        actions: actions ?? this.actions,
        nonOptimizedLanguage: nonOptimizedLanguage ?? this.nonOptimizedLanguage,
        usedAi: usedAi ?? this.usedAi,
        tokensUsed: tokensUsed ?? this.tokensUsed,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'messageId': messageId,
        'sessionId': sessionId,
        'role': role,
        'content': content,
        'bullets': bullets,
        'citations': citations.map((c) => c.toJson()).toList(),
        'suggestedFollowUps': suggestedFollowUps,
        if (actions.isNotEmpty)
          'actions': actions.map((a) => a.toJson()).toList(),
        if (nonOptimizedLanguage) 'nonOptimizedLanguage': true,
        'usedAi': usedAi,
        'tokensUsed': tokensUsed,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory AiChatMessage.fromJson(Map<String, dynamic> json) {
    return AiChatMessage(
      messageId: (json['messageId'] ?? '').toString(),
      sessionId: (json['sessionId'] ?? '').toString(),
      role: (json['role'] ?? 'user').toString(),
      content: (json['content'] ?? '').toString(),
      bullets: (json['bullets'] is List)
          ? (json['bullets'] as List).map((e) => e.toString()).toList()
          : const [],
      citations: (json['citations'] is List)
          ? (json['citations'] as List)
              .whereType<Map>()
              .map((m) => AiCitationRef.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      suggestedFollowUps: (json['suggestedFollowUps'] is List)
          ? (json['suggestedFollowUps'] as List)
              .map((e) => e.toString())
              .toList()
          : const [],
      actions: (json['actions'] is List)
          ? (json['actions'] as List)
              .whereType<Map>()
              .map((m) =>
                  AiChatActionCard.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      nonOptimizedLanguage: json['nonOptimizedLanguage'] == true,
      usedAi: json['usedAi'] == true,
      tokensUsed: (json['tokensUsed'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString())
              ?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class DailyBriefScheduleConfig {
  final bool enabled;
  final int morningHour;
  final int morningMinute;
  final int eveningHour;
  final int eveningMinute;
  final bool notificationsEnabled;

  const DailyBriefScheduleConfig({
    this.enabled = true,
    this.morningHour = 7,
    this.morningMinute = 30,
    this.eveningHour = 20,
    this.eveningMinute = 0,
    this.notificationsEnabled = false,
  });

  DailyBriefScheduleConfig copyWith({
    bool? enabled,
    int? morningHour,
    int? morningMinute,
    int? eveningHour,
    int? eveningMinute,
    bool? notificationsEnabled,
  }) =>
      DailyBriefScheduleConfig(
        enabled: enabled ?? this.enabled,
        morningHour: morningHour ?? this.morningHour,
        morningMinute: morningMinute ?? this.morningMinute,
        eveningHour: eveningHour ?? this.eveningHour,
        eveningMinute: eveningMinute ?? this.eveningMinute,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'morningHour': morningHour,
        'morningMinute': morningMinute,
        'eveningHour': eveningHour,
        'eveningMinute': eveningMinute,
        'notificationsEnabled': notificationsEnabled,
      };

  factory DailyBriefScheduleConfig.fromJson(Map<String, dynamic> json) {
    int clampTime(Object? v, int fallback, int max) {
      final n = (v as num?)?.toInt() ?? fallback;
      return n.clamp(0, max);
    }

    return DailyBriefScheduleConfig(
      enabled: json['enabled'] != false,
      morningHour: clampTime(json['morningHour'], 7, 23),
      morningMinute: clampTime(json['morningMinute'], 30, 59),
      eveningHour: clampTime(json['eveningHour'], 20, 23),
      eveningMinute: clampTime(json['eveningMinute'], 0, 59),
      notificationsEnabled: json['notificationsEnabled'] == true,
    );
  }
}

@immutable
class DailyBriefSnapshot {
  final String dateKey; // YYYY-MM-DD
  final String slot; // 'morning' | 'evening' | 'manual'
  final String statusLevel; // 'ok' | 'warn' | 'over' | 'no_budget'
  final bool hasBudget;
  final double budgetLimit;
  final double monthSpent;
  final double budgetRemaining;
  final double safeDailyAllowance;
  final double todaySpent;
  final double todayRemaining;
  final int daysLeftInPeriod;
  final String headline;
  final String advice;
  final bool usedAi;
  final int tokensUsed;
  final DateTime updatedAt;

  const DailyBriefSnapshot({
    required this.dateKey,
    required this.slot,
    required this.statusLevel,
    required this.hasBudget,
    required this.budgetLimit,
    required this.monthSpent,
    required this.budgetRemaining,
    required this.safeDailyAllowance,
    required this.todaySpent,
    required this.todayRemaining,
    required this.daysLeftInPeriod,
    required this.headline,
    required this.advice,
    this.usedAi = false,
    this.tokensUsed = 0,
    required this.updatedAt,
  });

  DailyBriefSnapshot copyWith({
    String? slot,
    String? statusLevel,
    bool? hasBudget,
    double? budgetLimit,
    double? monthSpent,
    double? budgetRemaining,
    double? safeDailyAllowance,
    double? todaySpent,
    double? todayRemaining,
    int? daysLeftInPeriod,
    String? headline,
    String? advice,
    bool? usedAi,
    int? tokensUsed,
    DateTime? updatedAt,
  }) =>
      DailyBriefSnapshot(
        dateKey: dateKey,
        slot: slot ?? this.slot,
        statusLevel: statusLevel ?? this.statusLevel,
        hasBudget: hasBudget ?? this.hasBudget,
        budgetLimit: budgetLimit ?? this.budgetLimit,
        monthSpent: monthSpent ?? this.monthSpent,
        budgetRemaining: budgetRemaining ?? this.budgetRemaining,
        safeDailyAllowance: safeDailyAllowance ?? this.safeDailyAllowance,
        todaySpent: todaySpent ?? this.todaySpent,
        todayRemaining: todayRemaining ?? this.todayRemaining,
        daysLeftInPeriod: daysLeftInPeriod ?? this.daysLeftInPeriod,
        headline: headline ?? this.headline,
        advice: advice ?? this.advice,
        usedAi: usedAi ?? this.usedAi,
        tokensUsed: tokensUsed ?? this.tokensUsed,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'slot': slot,
        'statusLevel': statusLevel,
        'hasBudget': hasBudget,
        'budgetLimit': budgetLimit,
        'monthSpent': monthSpent,
        'budgetRemaining': budgetRemaining,
        'safeDailyAllowance': safeDailyAllowance,
        'todaySpent': todaySpent,
        'todayRemaining': todayRemaining,
        'daysLeftInPeriod': daysLeftInPeriod,
        'headline': headline,
        'advice': advice,
        'usedAi': usedAi,
        'tokensUsed': tokensUsed,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory DailyBriefSnapshot.fromJson(Map<String, dynamic> json) {
    return DailyBriefSnapshot(
      dateKey: (json['dateKey'] ?? '').toString(),
      slot: (json['slot'] ?? 'manual').toString(),
      statusLevel: (json['statusLevel'] ?? 'ok').toString(),
      hasBudget: json['hasBudget'] == true,
      budgetLimit: (json['budgetLimit'] as num?)?.toDouble() ?? 0,
      monthSpent: (json['monthSpent'] as num?)?.toDouble() ?? 0,
      budgetRemaining: (json['budgetRemaining'] as num?)?.toDouble() ?? 0,
      safeDailyAllowance:
          (json['safeDailyAllowance'] as num?)?.toDouble() ?? 0,
      todaySpent: (json['todaySpent'] as num?)?.toDouble() ?? 0,
      todayRemaining: (json['todayRemaining'] as num?)?.toDouble() ?? 0,
      daysLeftInPeriod: (json['daysLeftInPeriod'] as num?)?.toInt() ?? 1,
      headline: (json['headline'] ?? '').toString(),
      advice: (json['advice'] ?? '').toString(),
      usedAi: json['usedAi'] == true,
      tokensUsed: (json['tokensUsed'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString())
              ?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

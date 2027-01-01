import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:uuid/uuid.dart';

/// Per-entity repository for the `ai-copilot` plugin backed by
/// `PluginStorageEntries` and atomic Delta Sync outbox writes.
///
/// Key layout:
/// - `pref:profile` — user financial profile & spending rules
/// - `pref:execution_mode` — synced AI execution mode (`ask` / `turbo`)
/// - `ag:<agentId>` — user override or custom agent configuration
/// - `rp:<reportId>` — saved / pinned summary & optimization reports
/// - `cs:<sessionId>` — chat session metadata
/// - `cm:<sessionId>:<messageId>` — individual chat messages
/// - `di:<kind>:<key>` — persisted dismissed audit findings / duplicate bill groups
class AiCopilotStorageRepository {
  static const Uuid _uuid = Uuid();

  final FinanceDatabase db;

  AiCopilotStorageRepository(this.db);

  static String agentKey(String agentId) => '$kAiCopilotPrefixAgent$agentId';
  static String reportKey(String reportId) =>
      '$kAiCopilotPrefixReport$reportId';
  static String sessionKey(String sessionId) =>
      '$kAiCopilotPrefixSession$sessionId';
  static String messageKey(String sessionId, String messageId) =>
      '$kAiCopilotPrefixMessage$sessionId:$messageId';

  // ---------------------------------------------------------------------------
  // Financial Profile (`pref:profile`)
  // ---------------------------------------------------------------------------

  Future<AiFinancialProfile> getProfile() async {
    final raw = await db.getPluginStorageValue(
      kAiCopilotPluginId,
      kAiCopilotKeyProfile,
    );
    if (raw == null) return AiFinancialProfile.empty();
    final map = _tryDecodeMap(raw);
    if (map == null) return AiFinancialProfile.empty();
    return AiFinancialProfile.fromJson(map);
  }

  Future<AiFinancialProfile> saveProfile(AiFinancialProfile profile) async {
    final updated = profile.copyWith(updatedAt: DateTime.now().toUtc());
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      kAiCopilotKeyProfile,
      jsonEncode(updated.toJson()),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
    return updated;
  }

  // ---------------------------------------------------------------------------
  // AI Execution Mode (`pref:execution_mode`) — synced via Drive / Delta Sync
  // ---------------------------------------------------------------------------

  Future<AiExecutionMode> getExecutionMode() async {
    final raw = await db.getPluginStorageValue(
      kAiCopilotPluginId,
      kAiCopilotKeyExecutionMode,
    );
    if (raw == null) return AiExecutionMode.ask;
    final map = _tryDecodeMap(raw);
    final modeStr = (map?['mode'] ?? '').toString();
    return modeStr == AiExecutionMode.turbo.name
        ? AiExecutionMode.turbo
        : AiExecutionMode.ask;
  }

  Future<AiExecutionMode> setExecutionMode(AiExecutionMode mode) async {
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      kAiCopilotKeyExecutionMode,
      jsonEncode({
        'mode': mode.name,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
    return mode;
  }

  // ---------------------------------------------------------------------------
  // Dismissed Issues (`di:<kind>:<key>`) — synced via Drive / Delta Sync
  // ---------------------------------------------------------------------------

  static String _fnv1aHex(String input) {
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(input)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  static String _dismissKey(String kind, String rawKey) {
    final cleanKind = kind.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final prefix = '$kAiCopilotPrefixDismissed$cleanKind:';
    final sanitized = rawKey
        .trim()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-|:]'), '_');
    final candidate = '$prefix$sanitized';
    if (sanitized.isNotEmpty && candidate.length <= 110) {
      return candidate;
    }
    final hash = _fnv1aHex(rawKey.trim());
    final maxSlug = (110 - prefix.length - 9).clamp(0, 64);
    final slug = sanitized.length > maxSlug
        ? sanitized.substring(0, maxSlug)
        : sanitized;
    return '$prefix${slug.isEmpty ? 'k' : slug}_$hash';
  }

  Future<Set<String>> listDismissedRawKeys(String kind) async {
    final cleanKind = kind.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final rows = await db.listPluginStorageEntriesByPrefix(
      kAiCopilotPluginId,
      '$kAiCopilotPrefixDismissed$cleanKind:',
    );
    final out = <String>{};
    for (final row in rows) {
      final map = _tryDecodeMap(row.valueJson);
      final rawKey = (map?['rawKey'] ?? '').toString().trim();
      if (rawKey.isNotEmpty) {
        out.add(rawKey);
      }
    }
    return out;
  }

  Future<void> dismissIssue({
    required String kind,
    required String rawKey,
    String label = '',
  }) async {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) return;
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      _dismissKey(kind, trimmed),
      jsonEncode({
        'kind': kind.trim().toLowerCase(),
        'rawKey': trimmed,
        if (label.trim().isNotEmpty) 'label': label.trim(),
        'dismissedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
  }

  Future<void> restoreDismissedIssue({
    required String kind,
    required String rawKey,
  }) async {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) return;
    final deleted = await db.removePluginStorageKeyAtomic(
      kAiCopilotPluginId,
      _dismissKey(kind, trimmed),
    );
    if (deleted > 0) {
      AiCopilotRuntime.instance.notifyDataChanged();
    }
  }

  // ---------------------------------------------------------------------------
  // Agents (`ag:<agentId>`) — merges built-in defaults with user overrides
  // ---------------------------------------------------------------------------

  Future<List<AiAgentConfig>> listAgents() async {
    final defaults =
        await AiCopilotRuntime.instance.loadBundledDefaultAgents();
    final merged = <String, AiAgentConfig>{
      for (final a in defaults) a.agentId: a,
    };

    final rows = await db.listPluginStorageEntriesByPrefix(
      kAiCopilotPluginId,
      kAiCopilotPrefixAgent,
    );
    for (final row in rows) {
      final map = _tryDecodeMap(row.valueJson);
      if (map == null) continue;
      final agent = AiAgentConfig.fromJson(map);
      if (agent.agentId.isEmpty) continue;
      merged[agent.agentId] = agent;
    }

    final list = merged.values.toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      if (a.agentId == 'master_copilot') return -1;
      if (b.agentId == 'master_copilot') return 1;
      if (a.isBuiltIn != b.isBuiltIn) return a.isBuiltIn ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  Future<AiAgentConfig?> getAgent(String agentId) async {
    final all = await listAgents();
    for (final a in all) {
      if (a.agentId == agentId) return a;
    }
    return null;
  }

  Future<AiAgentConfig> saveAgent(AiAgentConfig agent) async {
    final id = agent.agentId.trim().isEmpty
        ? 'custom_${_uuid.v4().substring(0, 8)}'
        : agent.agentId.trim();
    final normalized = AiAgentConfig(
      agentId: id,
      name: agent.name.trim(),
      description: agent.description.trim(),
      iconKey: agent.iconKey,
      colorHex: agent.colorHex,
      instructions: agent.instructions.trim(),
      allowedModules: agent.allowedModules.isEmpty
          ? const ['summary', 'transactions']
          : agent.allowedModules,
      scopedWalletPks: agent.scopedWalletPks,
      scopedCategoryPks: agent.scopedCategoryPks,
      tone: agent.tone,
      tokenSaver: agent.tokenSaver,
      isBuiltIn: agent.isBuiltIn,
      pinned: agent.pinned,
      updatedAt: DateTime.now().toUtc(),
    );
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      agentKey(id),
      jsonEncode(normalized.toJson()),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
    return normalized;
  }

  /// Deletes a custom agent (refuses to delete built-in agents; removes any
  /// override key for built-in agents to reset to default if needed).
  Future<bool> deleteCustomAgent(String agentId) async {
    final existing = await getAgent(agentId);
    if (existing == null || existing.isBuiltIn) return false;
    final deleted = await db.removePluginStorageKeyAtomic(
      kAiCopilotPluginId,
      agentKey(agentId),
    );
    if (deleted > 0) {
      AiCopilotRuntime.instance.notifyDataChanged();
    }
    return deleted > 0;
  }

  Future<void> resetBuiltInAgent(String agentId) async {
    await db.removePluginStorageKeyAtomic(
      kAiCopilotPluginId,
      agentKey(agentId),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Saved Reports (`rp:<reportId>`)
  // ---------------------------------------------------------------------------

  Future<List<AiSavedReport>> listReports() async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kAiCopilotPluginId,
      kAiCopilotPrefixReport,
    );
    final out = <AiSavedReport>[];
    for (final row in rows) {
      final map = _tryDecodeMap(row.valueJson);
      if (map == null) continue;
      final report = AiSavedReport.fromJson(map);
      if (report.reportId.isEmpty) continue;
      out.add(report);
    }
    out.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return out;
  }

  Future<AiSavedReport> saveReport(AiSavedReport report) async {
    final id = report.reportId.trim().isEmpty ? _uuid.v4() : report.reportId;
    final normalized = AiSavedReport(
      reportId: id,
      type: report.type,
      title: report.title.trim(),
      periodLabel: report.periodLabel,
      filterSummary: report.filterSummary,
      headline: report.headline,
      summary: report.summary,
      bullets: report.bullets,
      actionTip: report.actionTip,
      kpiFacts: report.kpiFacts,
      citations: report.citations,
      pinned: report.pinned,
      usedAi: report.usedAi,
      tokensUsed: report.tokensUsed,
      createdAt: report.createdAt.toUtc(),
    );
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      reportKey(id),
      jsonEncode(normalized.toJson()),
    );
    await _pruneOldUnpinnedReports();
    AiCopilotRuntime.instance.notifyDataChanged();
    return normalized;
  }

  Future<AiSavedReport?> togglePinReport(String reportId) async {
    final raw = await db.getPluginStorageValue(
      kAiCopilotPluginId,
      reportKey(reportId),
    );
    if (raw == null) return null;
    final map = _tryDecodeMap(raw);
    if (map == null) return null;
    final updated = AiSavedReport.fromJson(map).copyWith(
      pinned: !(map['pinned'] == true),
    );
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      reportKey(reportId),
      jsonEncode(updated.toJson()),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
    return updated;
  }

  Future<void> deleteReport(String reportId) async {
    await db.removePluginStorageKeyAtomic(
      kAiCopilotPluginId,
      reportKey(reportId),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
  }

  Future<void> _pruneOldUnpinnedReports() async {
    final reports = await listReports();
    final unpinned = reports.where((r) => !r.pinned).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (unpinned.length <= kAiCopilotMaxUnpinnedReports) return;
    for (final stale in unpinned.sublist(kAiCopilotMaxUnpinnedReports)) {
      await db.removePluginStorageKeyAtomic(
        kAiCopilotPluginId,
        reportKey(stale.reportId),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Chat Sessions (`cs:<sessionId>`) & Messages (`cm:<sessionId>:<msgId>`)
  // ---------------------------------------------------------------------------

  Future<List<AiChatSession>> listSessions({String? agentId}) async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kAiCopilotPluginId,
      kAiCopilotPrefixSession,
    );
    final out = <AiChatSession>[];
    for (final row in rows) {
      final map = _tryDecodeMap(row.valueJson);
      if (map == null) continue;
      final session = AiChatSession.fromJson(map);
      if (session.sessionId.isEmpty) continue;
      if (agentId != null && agentId.isNotEmpty && session.agentId != agentId) {
        continue;
      }
      out.add(session);
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  Future<AiChatSession> saveSession(AiChatSession session) async {
    final id = session.sessionId.trim().isEmpty
        ? _uuid.v4().substring(0, 12)
        : session.sessionId.trim();
    final normalized = AiChatSession(
      sessionId: id,
      agentId: session.agentId,
      title: session.title.trim().isEmpty
          ? AiCopilotL10n.current.t('Cuộc trò chuyện mới', 'New chat')
          : session.title.trim(),
      createdAt: session.createdAt.toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      sessionKey(id),
      jsonEncode(normalized.toJson()),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
    return normalized;
  }

  Future<void> deleteSession(String sessionId) async {
    final msgRows = await db.listPluginStorageEntriesByPrefix(
      kAiCopilotPluginId,
      '$kAiCopilotPrefixMessage$sessionId:',
    );
    for (final row in msgRows) {
      await db.removePluginStorageKeyAtomic(
        kAiCopilotPluginId,
        row.storageKey,
      );
    }
    await db.removePluginStorageKeyAtomic(
      kAiCopilotPluginId,
      sessionKey(sessionId),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
  }

  Future<List<AiChatMessage>> listMessages(String sessionId) async {
    final rows = await db.listPluginStorageEntriesByPrefix(
      kAiCopilotPluginId,
      '$kAiCopilotPrefixMessage$sessionId:',
    );
    final out = <AiChatMessage>[];
    for (final row in rows) {
      final map = _tryDecodeMap(row.valueJson);
      if (map == null) continue;
      final msg = AiChatMessage.fromJson(map);
      if (msg.messageId.isEmpty) continue;
      out.add(msg);
    }
    out.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return out;
  }

  Future<AiChatMessage> appendMessage(AiChatMessage message) async {
    final msgId = message.messageId.trim().isEmpty
        ? '${message.createdAt.toUtc().millisecondsSinceEpoch}_${_uuid.v4().substring(0, 6)}'
        : message.messageId.trim();
    final normalized = AiChatMessage(
      messageId: msgId,
      sessionId: message.sessionId,
      role: message.role,
      content: message.content,
      bullets: message.bullets,
      citations: message.citations,
      suggestedFollowUps: message.suggestedFollowUps,
      actions: message.actions,
      nonOptimizedLanguage: message.nonOptimizedLanguage,
      usedAi: message.usedAi,
      tokensUsed: message.tokensUsed,
      createdAt: message.createdAt.toUtc(),
    );
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      messageKey(normalized.sessionId, msgId),
      jsonEncode(normalized.toJson()),
    );
    await _pruneSessionMessages(normalized.sessionId);
    AiCopilotRuntime.instance.notifyDataChanged();
    return normalized;
  }

  Future<AiChatMessage> updateMessage(AiChatMessage message) async {
    if (message.messageId.trim().isEmpty || message.sessionId.trim().isEmpty) {
      return appendMessage(message);
    }
    await db.setPluginStorageValueAtomic(
      kAiCopilotPluginId,
      messageKey(message.sessionId, message.messageId),
      jsonEncode(message.toJson()),
    );
    AiCopilotRuntime.instance.notifyDataChanged();
    return message;
  }

  Future<void> _pruneSessionMessages(String sessionId) async {
    final msgs = await listMessages(sessionId);
    if (msgs.length <= kAiCopilotMaxMessagesPerSession) return;
    final removeCount = msgs.length - kAiCopilotMaxMessagesPerSession;
    for (var i = 0; i < removeCount; i++) {
      await db.removePluginStorageKeyAtomic(
        kAiCopilotPluginId,
        messageKey(sessionId, msgs[i].messageId),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Delta Sync Toggle Helper (mirrors FinaMapStorageRepository)
  // ---------------------------------------------------------------------------

  Future<void> disableSyncWithChoice({
    required bool deleteRemoteDeltaSyncData,
    Future<void> Function()? runSyncNow,
  }) async {
    if (deleteRemoteDeltaSyncData) {
      final rows = await db.listPluginStorageEntriesByPrefix(
        kAiCopilotPluginId,
        '',
      );
      await db.transaction(() async {
        for (final row in rows) {
          await db.into(db.syncChangelog).insert(
                V2ChangelogRecorder.buildPluginStorageDeleteCompanion(
                  kAiCopilotPluginId,
                  row.storageKey,
                ),
              );
        }
      });
      if (runSyncNow != null) {
        await runSyncNow();
      }
    }
    await AiCopilotSyncPolicy.setDeltaSyncEnabled(false);
  }

  Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}

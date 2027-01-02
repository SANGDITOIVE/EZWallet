import 'dart:async';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/voice/voice_intent_router.dart';
import 'package:budget/v2_core/voice/voice_model_manager.dart';
import 'package:budget/v2_core/voice/voice_stt_isolate.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_context_export_service.dart';
import 'package:budget/v2_features/cashflow/cashflow_calendar_page.dart';
import 'package:budget/v2_features/cashflow/elastic_vault_engine.dart';
import 'package:budget/v2_features/tax/tax_tag_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_agent_editor_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_audit_view.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_bill_duplicate_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_fix_preview_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_profile_and_schedule_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_selective_summary_view.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/home/glyph_mound_voice_surface.dart';
import 'package:budget/v2_features/home/voice_recording_block.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_page.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:flutter/material.dart';

enum _ChatVoicePhase { idle, downloading, recording, processing }

/// Main 3-tab hub for the official `ai-copilot` ("Trợ lý") plugin:
/// - Tab 0: Hôm nay ("Còn tiêu được hôm nay" hero card + balanced assistant grid + full-width "Tạo trợ lý" bar)
/// - Tab 1: Trò chuyện (single long pill selector, color-synced chat canvas, `+` create, `>` session history)
/// - Tab 2: Dữ liệu (grouped anomaly checks, single filter block & wallet balance reconciliation)
class AiCopilotHubPage extends StatefulWidget {
  final bool showBackButton;
  final int initialTab;
  final String? initialAgentId;
  final String? initialPrompt;
  final bool startInReconciliation;

  const AiCopilotHubPage({
    super.key,
    this.showBackButton = false,
    this.initialTab = 0,
    this.initialAgentId,
    this.initialPrompt,
    this.startInReconciliation = false,
  });

  @override
  State<AiCopilotHubPage> createState() => _AiCopilotHubPageState();
}

class _AiCopilotHubPageState extends State<AiCopilotHubPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ValueNotifier<bool> _auditReconcileTrigger;

  DailyBriefSnapshot? _brief;
  DailyBriefFacts? _briefFacts;
  int _anomalyCount = 0;
  List<AiSavedReport> _reports = const [];
  List<AiAgentConfig> _agents = const [];
  String _activeAgentId = 'master_copilot';
  AiChatSession? _activeSession;
  List<AiChatMessage> _messages = const [];
  final _chatCtrl = TextEditingController();
  final _chatFocusNode = FocusNode();
  bool _sending = false;
  bool _reloading = false;
  bool _refreshingBrief = false;
  bool _sentInitialPrompt = false;
  bool _loaded = false;
  bool _wasTabVisible = false;
  AiExecutionMode _executionMode = AiExecutionMode.ask;
  bool _showModeNote = false;
  Timer? _modeNoteTimer;

  // Inline chat voice state (mirrors Home QuickAddBar voice UX).
  _ChatVoicePhase _voicePhase = _ChatVoicePhase.idle;
  VoiceLanguage _voiceLang = VoiceLanguage.vi;
  bool _voiceLangLoaded = false;
  bool _voiceStarting = false;
  bool _voicePendingStop = false;
  bool _voiceCancelledDuringStart = false;
  bool _voiceHoldActive = false;
  double _voiceDragOffsetX = 0.0;
  Duration _voiceElapsed = Duration.zero;
  Timer? _voiceElapsedTimer;

  final Map<String, GlobalKey> _billDupBannerKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _billRowKeys = <String, GlobalKey>{};
  final Set<String> _dissolvingBillKeys = <String>{};
  final Set<String> _collapsingBillKeys = <String>{};
  final Map<String, Future<void> Function()> _chatActionUndos =
      <String, Future<void> Function()>{};
  ({String message, Future<void> Function() undo})? _lastBillUndo;
  String? _lastFallbackReason;
  String? _lastUserQuestion;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _auditReconcileTrigger = ValueNotifier<bool>(widget.startInReconciliation);
    if (widget.initialAgentId != null && widget.initialAgentId!.isNotEmpty) {
      _activeAgentId = widget.initialAgentId!;
    } else {
      _activeAgentId = AiCopilotSyncPolicy.lastActiveAgentId;
    }
    _brief = DailyBriefService.loadCachedBrief();
    _wasTabVisible = AiCopilotRuntime.instance.isTabVisible;
    AiCopilotRuntime.instance.state.addListener(_onRuntimeChanged);
    AiCopilotRuntime.instance.dataRevision.addListener(_reloadData);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initLoad());
  }

  void _onRuntimeChanged() {
    final visible = AiCopilotRuntime.instance.isTabVisible;
    if (visible && !_wasTabVisible) {
      _wasTabVisible = true;
      _initLoad();
    } else {
      _wasTabVisible = visible;
    }
  }

  @override
  void dispose() {
    _modeNoteTimer?.cancel();
    _voiceElapsedTimer?.cancel();
    if (_voicePhase == _ChatVoicePhase.recording) {
      unawaited(VoiceSttController.shared.cancelRecording());
    }
    AiCopilotRuntime.instance.state.removeListener(_onRuntimeChanged);
    AiCopilotRuntime.instance.dataRevision.removeListener(_reloadData);
    _tabController.dispose();
    _auditReconcileTrigger.dispose();
    _chatCtrl.dispose();
    _chatFocusNode.dispose();
    super.dispose();
  }

  Future<AllWallets> _allWallets() async {
    final ws = await database.getAllWallets();
    return AllWallets(
      list: ws,
      indexedByPk: {for (final w in ws) w.walletPk: w},
    );
  }

  Future<void> _initLoad() async {
    if (!AiCopilotRuntime.instance.isTabVisible) return;
    await _reloadData();
    if (!_sentInitialPrompt &&
        widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      _sentInitialPrompt = true;
      _tabController.animateTo(1);
      _sendChat(widget.initialPrompt!.trim());
    }
  }

  Future<void> _reloadData() async {
    if (!mounted || !AiCopilotRuntime.instance.isTabVisible || _reloading) return;
    _reloading = true;
    try {
      final repo = AiCopilotStorageRepository(database);
      final agents = await repo.listAgents();
      final reports = await repo.listReports();
      final profile = await repo.getProfile();
      final executionMode = await repo.getExecutionMode();
      final aw = await _allWallets();
      final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
        database,
        aw,
        profile: profile,
      );
      final audit = await AiTransactionAuditorEngine.auditTransactions(
        database,
        aw,
        lookbackDays: 30,
      );
      final sessions = await repo.listSessions(agentId: _activeAgentId);
      AiChatSession? session = _activeSession;
      if (session == null || session.agentId != _activeAgentId) {
        session = sessions.isNotEmpty ? sessions.first : null;
      }
      final messages = session != null
          ? await repo.listMessages(session.sessionId)
          : const <AiChatMessage>[];
      final brief = DailyBriefService.loadCachedBrief();

      if (!mounted) return;
      setState(() {
        _agents = agents;
        _reports = reports;
        _executionMode = executionMode;
        _briefFacts = facts;
        _anomalyCount = audit.findings.length;
        _activeSession = session;
        _messages = messages;
        _brief = brief;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    } finally {
      _reloading = false;
    }
  }

  Future<void> _refreshBriefAi() async {
    setState(() => _refreshingBrief = true);
    try {
      final aw = await _allWallets();
      final next = await DailyBriefService.refreshFullBrief(
        database,
        aw,
        slot: DateTime.now().hour < 14 ? 'morning' : 'evening',
        forceAi: true,
      );
      if (mounted && next != null) {
        setState(() => _brief = next);
      }
    } finally {
      if (mounted) setState(() => _refreshingBrief = false);
    }
  }

  Future<void> _selectAgent(String agentId) async {
    await AiCopilotSyncPolicy.setLastActiveAgentId(agentId);
    final repo = AiCopilotStorageRepository(database);
    final sessions = await repo.listSessions(agentId: agentId);
    final session = sessions.isNotEmpty ? sessions.first : null;
    final msgs = session != null
        ? await repo.listMessages(session.sessionId)
        : const <AiChatMessage>[];
    if (!mounted) return;
    setState(() {
      _activeAgentId = agentId;
      _activeSession = session;
      _messages = msgs;
    });
  }

  Future<void> _selectAgentSession(
    String agentId,
    AiChatSession session,
  ) async {
    await AiCopilotSyncPolicy.setLastActiveAgentId(agentId);
    final repo = AiCopilotStorageRepository(database);
    final msgs = await repo.listMessages(session.sessionId);
    if (!mounted) return;
    setState(() {
      _activeAgentId = agentId;
      _activeSession = session;
      _messages = msgs;
    });
  }

  Future<void> _startNewChat({String? agentId}) async {
    final targetId = agentId ?? _activeAgentId;
    await AiCopilotSyncPolicy.setLastActiveAgentId(targetId);
    if (!mounted) return;
    setState(() {
      _activeAgentId = targetId;
      _activeSession = null;
      _messages = const [];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chatFocusNode.requestFocus();
    });
  }

  Future<void> _sendChat([String? overrideText]) async {
    final text = (overrideText ?? _chatCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    if (overrideText == null) _chatCtrl.clear();
    setState(() => _sending = true);

    try {
      final repo = AiCopilotStorageRepository(database);
      final agent = _agents.firstWhere(
        (a) => a.agentId == _activeAgentId,
        orElse: () => AiCopilotRuntime.fallbackDefaultAgents().first,
      );
      final profile = await repo.getProfile();
      var session = _activeSession;
      session ??= await repo.saveSession(
        AiChatSession(
          sessionId: '',
          agentId: agent.agentId,
          title: text.length > 36 ? '${text.substring(0, 36)}...' : text,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        ),
      );

      final userMsg = await repo.appendMessage(
        AiChatMessage(
          messageId: '',
          sessionId: session.sessionId,
          role: 'user',
          content: text,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      final historySnapshot = [..._messages];
      if (mounted) {
        setState(() {
          _activeSession = session;
          _messages = [..._messages, userMsg];
        });
      }

      final aw = await _allWallets();
      final reply = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).answerQuestion(
        question: text,
        allWallets: aw,
        agent: agent,
        profile: profile,
        history: historySnapshot,
      );

      final actionCards = <AiChatActionCard>[];
      final pendingUndos = <String, Future<void> Function()>{};
      var executedAny = false;
      if (reply.actions.isNotEmpty) {
        final executor = AiFixProposalExecutor(database);
        for (var i = 0; i < reply.actions.length; i++) {
          final prop = reply.actions[i];
          final actionId = '${prop.proposalId}_$i';
          final preview = await executor.buildPreview(prop);
          if (prop.isLightAction || _executionMode == AiExecutionMode.turbo) {
            final res = await executor.execute(prop);
            executedAny = executedAny || res.ok;
            if (res.ok && res.undo != null) {
              pendingUndos[actionId] = res.undo!;
            }
            actionCards.add(
              AiChatActionCard(
                actionId: actionId,
                proposal: prop,
                status: res.ok ? 'executed' : 'failed',
                resultMessage: res.message,
                previewBefore: preview.beforeValue,
                previewAfter: preview.afterValue,
              ),
            );
          } else {
            actionCards.add(
              AiChatActionCard(
                actionId: actionId,
                proposal: prop,
                status: 'pending',
                previewBefore: preview.beforeValue,
                previewAfter: preview.afterValue,
              ),
            );
          }
        }
      }

      final assistantMsg = await repo.appendMessage(
        AiChatMessage(
          messageId: '',
          sessionId: session.sessionId,
          role: 'assistant',
          content: reply.summary,
          bullets: reply.bullets,
          citations: reply.citations,
          suggestedFollowUps: reply.suggestedFollowUps,
          actions: actionCards,
          nonOptimizedLanguage: reply.nonOptimizedLanguage,
          usedAi: reply.usedAi,
          tokensUsed: reply.tokensUsed,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      if (pendingUndos.isNotEmpty) {
        pendingUndos.forEach((aid, fn) {
          _chatActionUndos['${assistantMsg.messageId}_$aid'] = fn;
        });
      }
      if (mounted) {
        setState(() {
          _messages = [..._messages, assistantMsg];
          _lastFallbackReason = reply.usedAi ? null : reply.fallbackReason;
          _lastUserQuestion = text;
        });
      }
      if (executedAny) {
        await _reloadData();
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleExecutionMode() async {
    final next = _executionMode == AiExecutionMode.ask
        ? AiExecutionMode.turbo
        : AiExecutionMode.ask;
    _modeNoteTimer?.cancel();
    setState(() {
      _executionMode = next;
      _showModeNote = true;
    });
    _modeNoteTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _showModeNote = false);
    });
    await AiCopilotStorageRepository(database).setExecutionMode(next);
  }

  Future<void> _ensureVoiceLangLoaded() async {
    if (_voiceLangLoaded) return;
    try {
      final lang = await VoiceModelManager.instance.getDefaultLanguage();
      if (mounted) {
        setState(() {
          _voiceLang = lang;
          _voiceLangLoaded = true;
        });
      }
    } catch (_) {
      _voiceLangLoaded = true;
    }
  }

  void _startVoiceElapsedTimer() {
    _voiceElapsedTimer?.cancel();
    _voiceElapsed = Duration.zero;
    final startedAt = DateTime.now();
    _voiceElapsedTimer = Timer.periodic(const Duration(milliseconds: 60), (_) {
      if (!mounted || _voicePhase != _ChatVoicePhase.recording) return;
      setState(() => _voiceElapsed = DateTime.now().difference(startedAt));
    });
  }

  void _stopVoiceElapsedTimer() {
    _voiceElapsedTimer?.cancel();
    _voiceElapsedTimer = null;
  }

  void _showVoiceToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(message),
      ),
    );
  }

  Future<void> _startChatVoiceRecording() async {
    if (_voicePhase == _ChatVoicePhase.downloading ||
        _voicePhase == _ChatVoicePhase.processing ||
        _voicePhase == _ChatVoicePhase.recording ||
        _voiceStarting) {
      return;
    }
    await _ensureVoiceLangLoaded();
    if (!mounted) return;

    final l = AiCopilotL10n.of(context);
    _voicePendingStop = false;
    _voiceCancelledDuringStart = false;
    _voiceDragOffsetX = 0.0;

    final stt = VoiceSttController.shared;
    VoiceModelPaths? paths;
    try {
      paths = await VoiceModelManager.instance.resolveModelPaths(_voiceLang);
    } catch (e) {
      _showVoiceToast(
        l.t('Không thể kiểm tra model giọng nói.', 'Could not check voice model.'),
      );
      return;
    }
    if (!mounted) return;

    if (paths == null) {
      HapticService.instance.play(Haptic.tap);
      setState(() => _voicePhase = _ChatVoicePhase.downloading);
      final downloaded =
          await VoiceModelManager.instance.ensureLanguageReady(_voiceLang);
      if (!mounted) return;
      setState(() => _voicePhase = _ChatVoicePhase.idle);
      if (downloaded != null) {
        unawaited(stt.prewarm(downloaded));
        _showVoiceToast(
          l.t(
            'Đã tải xong model giọng nói. Nhấn lại để ghi âm.',
            'Voice model ready. Tap again to record.',
          ),
        );
      } else if (VoiceModelManager.instance.downloadState.value.phase ==
          VoiceDownloadPhase.error) {
        _showVoiceToast(
          l.t(
            'Không thể tải model giọng nói. Kiểm tra kết nối mạng.',
            'Could not download voice model. Check your connection.',
          ),
        );
      }
      return;
    }

    bool alreadyPermitted = false;
    try {
      alreadyPermitted = await stt.isMicPermissionGrantedWithoutPrompt();
    } catch (_) {}
    if (!mounted) return;

    if (!alreadyPermitted) {
      bool granted = false;
      try {
        granted = await stt.requestMicPermissionAndWaitForResume();
      } catch (_) {}
      if (!mounted) return;
      _voicePendingStop = false;
      _voiceCancelledDuringStart = false;
      if (!granted) {
        _showVoiceToast(
          l.t(
            'Cần cấp quyền Micro trong cài đặt để ghi âm.',
            'Grant microphone permission in Settings to record.',
          ),
        );
        return;
      }
      try {
        await stt.ensureEngineLoaded(paths);
      } catch (e) {
        if (mounted) {
          _showVoiceToast(
            l.t(
              'Không thể khởi tạo nhận diện giọng nói.',
              'Could not initialize speech recognizer.',
            ),
          );
        }
        return;
      }
      if (!mounted) return;
    }

    HapticService.instance.play(Haptic.select);
    setState(() {
      _voicePhase = _ChatVoicePhase.recording;
      _voiceDragOffsetX = 0.0;
    });
    _startVoiceElapsedTimer();

    _voiceStarting = true;
    try {
      final started = await stt.startRecording(
        paths,
        skipPermissionCheck: true,
        freshlyGranted: !alreadyPermitted,
      );
      _voiceStarting = false;
      if (!mounted || _voiceCancelledDuringStart) {
        _voiceCancelledDuringStart = false;
        _voicePendingStop = false;
        unawaited(stt.cancelRecording());
        if (mounted) {
          _stopVoiceElapsedTimer();
          setState(() => _voicePhase = _ChatVoicePhase.idle);
        }
        return;
      }
      if (!started) {
        _stopVoiceElapsedTimer();
        _voicePendingStop = false;
        setState(() => _voicePhase = _ChatVoicePhase.idle);
        _showVoiceToast(
          l.t(
            'Cần cấp quyền Micro để ghi âm.',
            'Microphone permission required to record.',
          ),
        );
        return;
      }
      if (_voicePendingStop) {
        _voicePendingStop = false;
        unawaited(_stopAndInsertChatVoice());
      }
    } catch (_) {
      _voiceStarting = false;
      _voicePendingStop = false;
      _stopVoiceElapsedTimer();
      if (mounted) {
        setState(() => _voicePhase = _ChatVoicePhase.idle);
        _showVoiceToast(
          l.t('Không thể bắt đầu ghi âm.', 'Could not start recording.'),
        );
      }
    }
  }

  Future<void> _cancelChatVoiceRecording() async {
    _stopVoiceElapsedTimer();
    _voiceHoldActive = false;
    _voiceDragOffsetX = 0.0;
    if (_voiceStarting) {
      _voiceCancelledDuringStart = true;
      _voicePendingStop = false;
    }
    if (mounted) {
      setState(() => _voicePhase = _ChatVoicePhase.idle);
    }
    try {
      await VoiceSttController.shared.cancelRecording();
    } catch (_) {}
  }

  Future<void> _stopAndInsertChatVoice() async {
    if (_voicePhase == _ChatVoicePhase.processing) return;
    if (_voiceStarting) {
      _voicePendingStop = true;
      return;
    }
    if (_voicePhase != _ChatVoicePhase.recording) return;

    _stopVoiceElapsedTimer();
    _voiceHoldActive = false;
    _voiceDragOffsetX = 0.0;
    HapticService.instance.play(Haptic.tap);
    setState(() => _voicePhase = _ChatVoicePhase.processing);

    try {
      final rawText = await VoiceSttController.shared.stopAndFinalize(
        allowCloudRefine: false,
      );
      if (!mounted) return;
      final cleaned = rawText.trim();
      if (cleaned.isEmpty) {
        setState(() => _voicePhase = _ChatVoicePhase.idle);
        return;
      }
      // Offline-first 0-token intent router (avoids LLM calls for known commands).
      final localIntent = VoiceIntentRouter.route(cleaned);
      if (localIntent.isSpecialCommand) {
        setState(() => _voicePhase = _ChatVoicePhase.idle);
        await _handleLocalVoiceIntent(localIntent);
        return;
      }
      final polished = await AiCopilotOrchestrator(
        db: database,
        prefs: sharedPreferences,
      ).polishVoiceTranscript(
        rawTranscript: cleaned,
        languageCode: _voiceLang.code,
      );
      if (!mounted) return;
      final finalText = polished.trim().isNotEmpty ? polished.trim() : cleaned;
      final existing = _chatCtrl.text.trimRight();
      final nextText = existing.isEmpty ? finalText : '$existing $finalText';
      _chatCtrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
      );
      setState(() => _voicePhase = _ChatVoicePhase.idle);
      _chatFocusNode.requestFocus();
    } catch (_) {
      if (mounted) {
        setState(() => _voicePhase = _ChatVoicePhase.idle);
      }
    }
  }

  Future<void> _handleLocalVoiceIntent(VoiceIntentResult intent) async {
    if (!mounted) return;
    final l = AiCopilotL10n.of(context);
    switch (intent.kind) {
      case VoiceIntentKind.subscriptionAudit:
        _auditReconcileTrigger.value = false;
        _tabController.animateTo(2);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l.t(
                'Đã mở tab Dữ liệu → Rà soát gói định kỳ.',
                'Opened Data → Subscription Audit.',
              ),
            ),
          ),
        );
        return;
      case VoiceIntentKind.exportAiContext:
        await AiContextExportService.showExportSheet(context, db: database);
        return;
      case VoiceIntentKind.splitBill:
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PluginsHubPage()),
        );
        return;
      case VoiceIntentKind.finamapMutePlace:
      case VoiceIntentKind.finamapUnmutePlace:
        final mute = intent.kind == VoiceIntentKind.finamapMutePlace;
        final target = (intent.targetPlace ?? '').trim().toLowerCase();
        final repo = FinaMapStorageRepository(database);
        final places = await repo.listPlaces();
        final matched = places.where((p) {
          final name = p.name.toLowerCase();
          return target.isNotEmpty && (name.contains(target) || target.contains(name));
        }).toList();
        if (!mounted) return;
        if (matched.isNotEmpty) {
          await repo.savePlace(matched.first.copyWith(nudgeMuted: mute));
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                mute
                    ? l.t(
                        'Đã tắt nhắc chi tiêu tại "${matched.first.name}".',
                        'Muted spending nudges at "${matched.first.name}".',
                      )
                    : l.t(
                        'Đã bật lại nhắc chi tiêu tại "${matched.first.name}".',
                        'Unmuted spending nudges at "${matched.first.name}".',
                      ),
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l.t(
                  'Không tìm thấy địa điểm "$target" trong FinaMap.',
                  'Place "$target" not found in FinaMap.',
                ),
              ),
            ),
          );
        }
        return;
      case VoiceIntentKind.cashFlowForecast:
        HapticService.instance.play(Haptic.select);
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CashFlowCalendarPage()),
        );
        return;
      case VoiceIntentKind.elasticJar:
        HapticService.instance.play(Haptic.select);
        final plan = await ElasticVaultEngine.computePlan(database);
        if (!mounted) return;
        final summary = plan.allocations
            .map((a) => '${a.name}: ${a.percent}%')
            .join(' · ');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l.t('Quỹ Linh Hoạt ($summary)', 'Flexible Vaults ($summary)'),
            ),
          ),
        );
        return;
      case VoiceIntentKind.taxTag:
        HapticService.instance.play(Haptic.select);
        final taxSum = await TaxTagRepository(database).summarizeByPeriod();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l.t(
                'Thẻ thuế năm ${taxSum.year}: ${taxSum.items.length} khoản (${taxSum.grandTotalVnd}đ).',
                'Tax tags ${taxSum.year}: ${taxSum.items.length} item(s) (${taxSum.grandTotalVnd}đ).',
              ),
            ),
          ),
        );
        return;
      default:
        return;
    }
  }

  Future<void> _updateChatActionCard(
    AiChatMessage msg,
    String actionId,
    AiChatActionCard Function(AiChatActionCard) updater,
  ) async {
    final nextActions = msg.actions
        .map((a) => a.actionId == actionId ? updater(a) : a)
        .toList(growable: false);
    final updatedMsg = msg.copyWith(actions: nextActions);
    await AiCopilotStorageRepository(database).updateMessage(updatedMsg);
    if (!mounted) return;
    setState(() {
      _messages = _messages
          .map((m) => m.messageId == msg.messageId ? updatedMsg : m)
          .toList(growable: false);
    });
  }

  Future<void> _confirmChatAction(
    AiChatMessage msg,
    AiChatActionCard card,
  ) async {
    final res = await AiFixProposalExecutor(database).execute(card.proposal);
    if (res.ok && res.undo != null) {
      _chatActionUndos['${msg.messageId}_${card.actionId}'] = res.undo!;
    }
    await _updateChatActionCard(
      msg,
      card.actionId,
      (c) => c.copyWith(
        status: res.ok ? 'executed' : 'failed',
        resultMessage: res.message,
      ),
    );
    if (res.ok) await _reloadData();
  }

  Future<void> _cancelChatAction(
    AiChatMessage msg,
    AiChatActionCard card,
  ) async {
    final l = AiCopilotL10n.of(context);
    await _updateChatActionCard(
      msg,
      card.actionId,
      (c) => c.copyWith(
        status: 'cancelled',
        resultMessage: l.t('Đã hủy', 'Cancelled'),
      ),
    );
  }

  Future<void> _undoChatAction(
    AiChatMessage msg,
    AiChatActionCard card,
  ) async {
    final key = '${msg.messageId}_${card.actionId}';
    final undo = _chatActionUndos.remove(key);
    if (undo == null) return;
    final l = AiCopilotL10n.of(context);
    await undo();
    await _updateChatActionCard(
      msg,
      card.actionId,
      (c) => c.copyWith(
        status: 'cancelled',
        resultMessage: l.t('Đã hoàn tác', 'Undone'),
      ),
    );
    await _reloadData();
  }

  Widget _buildAiIssueAction(String? reason) {
    if (reason == 'offline' && _lastUserQuestion != null) {
      final l = AiCopilotL10n.of(context);
      return OutlinedButton.icon(
        onPressed: _sending ? null : () => _sendChat(_lastUserQuestion),
        icon: const Icon(Icons.refresh_rounded, size: 15),
        label: Text(l.t('Thử lại', 'Retry')),
      );
    }
    if (reason == 'no_api_key' ||
        reason == 'ai_disabled' ||
        reason == 'all_slots_disabled' ||
        reason == 'auth_error') {
      final l = AiCopilotL10n.of(context);
      return OutlinedButton.icon(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AiAssistantHubPage()),
          );
        },
        icon: const Icon(Icons.key_outlined, size: 15),
        label: Text(l.t('Mở Cài đặt AI', 'Open AI Settings')),
      );
    }
    return const SizedBox.shrink();
  }

  Future<void> _openCitationTx(String txId) async {
    try {
      final tx = await database.getTransactionFromPk(txId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AddTransactionPage(
            transaction: tx,
            routesToPopAfterDelete: RoutesToPopAfterDelete.One,
          ),
        ),
      );
    } catch (_) {}
  }

  String _shortSingleSentence(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final dot = trimmed.indexOf('.');
    if (dot > 0 && dot < trimmed.length - 1) {
      return trimmed.substring(0, dot + 1);
    }
    return trimmed;
  }

  void _openAuditTab({required bool reconcileMode}) {
    _auditReconcileTrigger.value = reconcileMode;
    _tabController.animateTo(2);
  }

  Future<void> _openSpendingAnalysis() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AiSpendingAnalysisPage()),
    );
    await _reloadData();
  }

  Future<void> _openProfileSettings() async {
    await AiProfileAndScheduleSheet.show(context);
    await _reloadData();
  }

  Future<void> _createOrEditAssistant({AiAgentConfig? existing}) async {
    final saved = await AiAgentEditorSheet.show(context, existing: existing);
    await _reloadData();
    if (saved != null && existing == null && mounted) {
      await _selectAgent(saved.agentId);
      _tabController.animateTo(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AiCopilotThemeScope(
      child: Builder(
        builder: (context) {
          final p = AiCopilotPalette.of(context);
          final l = AiCopilotL10n.of(context);
          return ValueListenableBuilder<AiCopilotRuntimeState>(
            valueListenable: AiCopilotRuntime.instance.state,
            builder: (context, runtime, _) {
              if (!runtime.isTabVisible) {
                return Scaffold(
                  backgroundColor: p.bg,
                  appBar: AppBar(
                    backgroundColor: p.bg,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    automaticallyImplyLeading: widget.showBackButton,
                    title: Text(
                      l.t('Trợ lý', 'Assistant'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  body: Center(
                    child: AiCopilotEmptyState(
                      assetKey: 'empty_wallet',
                      fallbackIcon: Icons.blur_circular_rounded,
                      message: l.t(
                        'Plugin Trợ lý chưa được bật.',
                        'Assistant plugin is not enabled.',
                      ),
                      buttonLabel: l.t('Mở Kho Plugin', 'Open Plugin Store'),
                      accentColor: p.accent,
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PluginsHubPage(),
                          ),
                        );
                      },
                    ),
                  ),
                );
              }

              return Scaffold(
                backgroundColor: p.bg,
                appBar: AppBar(
                  backgroundColor: p.bg,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  surfaceTintColor: Colors.transparent,
                  automaticallyImplyLeading: widget.showBackButton,
                  title: Text(
                    l.t('Trợ lý', 'Assistant'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: l.t('Hướng dẫn sử dụng', 'Usage guide'),
                      onPressed: () => showPluginUsageGuideSheet(
                        context,
                        pluginId: kAiCopilotPluginId,
                        pluginName: l.t('Trợ lý', 'Assistant'),
                      ),
                      icon: Icon(Icons.menu_book_outlined, color: p.textPrimary),
                    ),
                    IconButton(
                      tooltip: l.t('Cài đặt trợ lý', 'Assistant settings'),
                      onPressed: _openProfileSettings,
                      icon: Icon(Icons.tune_rounded, color: p.textPrimary),
                    ),
                  ],
                  bottom: TabBar(
                    controller: _tabController,
                    labelColor: p.textPrimary,
                    unselectedLabelColor: p.textSecondary,
                    labelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: kAiCopilotFontFamily,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      fontFamily: kAiCopilotFontFamily,
                    ),
                    indicatorColor: p.accent,
                    dividerColor: p.border,
                    tabs: [
                      Tab(text: l.t('Hôm nay', 'Today')),
                      Tab(text: l.t('Trò chuyện', 'Chat')),
                      Tab(text: l.t('Dữ liệu', 'Data')),
                    ],
                  ),
                ),
                body: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildTodayTab(p),
                    _buildChatTab(p),
                    AiAuditView(
                      startInReconciliation: widget.startInReconciliation,
                      reconcileModeNotifier: _auditReconcileTrigger,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _dissolveAndRemoveBillKey(String key) async {
    if (_dissolvingBillKeys.contains(key)) return;
    final boundaryKey = _billDupBannerKeys[key] ?? _billRowKeys[key];
    final skipAnim = MediaQuery.maybeOf(context)?.disableAnimations == true;
    if (boundaryKey != null && mounted && !skipAnim) {
      await triggerVapourDissolve(
        context,
        boundaryKey,
        duration: const Duration(milliseconds: 520),
      );
    }
    if (!mounted) return;
    setState(() => _dissolvingBillKeys.add(key));
    if (!skipAnim) {
      await Future<void>.delayed(const Duration(milliseconds: 420));
      if (!mounted) return;
    }
    setState(() => _collapsingBillKeys.add(key));
    if (!skipAnim) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!mounted) return;
    }
  }

  void _clearBillAnimKey(String key) {
    _dissolvingBillKeys.remove(key);
    _collapsingBillKeys.remove(key);
  }

  Future<void> _dismissDuplicateBillGroup(Map<String, dynamic> group) async {
    final key = (group['groupKey'] ?? '').toString();
    if (key.isEmpty || _dissolvingBillKeys.contains(key)) return;
    final name = (group['name'] ?? '').toString();
    final l = AiCopilotL10n.of(context);
    await _dissolveAndRemoveBillKey(key);
    final repo = AiCopilotStorageRepository(database);
    await repo.dismissIssue(kind: 'bill_dup', rawKey: key, label: name);
    if (!mounted) return;
    _clearBillAnimKey(key);
    final msg = l.t(
      'Đã bỏ qua cảnh báo trùng "$name".',
      'Dismissed duplicate alert "$name".',
    );
    Future<void> undoFn() async {
      await repo.restoreDismissedIssue(kind: 'bill_dup', rawKey: key);
      if (mounted) await _reloadData();
    }

    setState(() => _lastBillUndo = (message: msg, undo: undoFn));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(msg),
        action: SnackBarAction(
          label: l.t('Hoàn tác', 'Undo'),
          onPressed: () async {
            setState(() => _lastBillUndo = null);
            await undoFn();
            await DailyBriefService.invalidateCachedNarrative();
          },
        ),
      ),
    );
    await _reloadData();
  }

  Future<void> _executeBillProposal(
    AiFixProposal proposal, {
    String? dissolveKey,
  }) async {
    final l = AiCopilotL10n.of(context);
    if (dissolveKey != null && dissolveKey.isNotEmpty) {
      await _dissolveAndRemoveBillKey(dissolveKey);
    }
    final res = await AiFixProposalExecutor(database).execute(proposal);
    if (!mounted) return;
    if (dissolveKey != null) _clearBillAnimKey(dissolveKey);
    if (res.ok && res.undo != null) {
      setState(() => _lastBillUndo = (message: res.message, undo: res.undo!));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(res.message),
        action: res.undo != null
            ? SnackBarAction(
                label: l.t('Hoàn tác', 'Undo'),
                onPressed: () async {
                  await res.undo!();
                  await DailyBriefService.invalidateCachedNarrative();
                  if (!mounted) return;
                  setState(() => _lastBillUndo = null);
                  await _reloadData();
                },
              )
            : null,
      ),
    );
    await _reloadData();
  }

  Future<void> _skipSingleBill(Map<String, dynamic> bill) async {
    final txId = (bill['txId'] ?? '').toString();
    if (txId.isEmpty || _dissolvingBillKeys.contains(txId)) return;
    final name = (bill['name'] ?? '').toString();
    await _executeBillProposal(
      AiFixProposal(
        proposalId: 'today_skip_$txId',
        actionType: AiFixActionType.skipBill,
        title: name,
        description: name,
        primaryTxPk: txId,
      ),
      dissolveKey: txId,
    );
  }

  Future<void> _showBillActionSheet(
    Map<String, dynamic> bill, {
    required bool isOverdue,
  }) async {
    final txId = (bill['txId'] ?? '').toString();
    if (txId.isEmpty) return;
    final name = (bill['name'] ?? '').toString();
    final dateText = (bill['displayDate'] ?? bill['date'] ?? '').toString();
    final walletName = (bill['walletName'] ?? '').toString();
    final amount = (bill['amount'] as num?)?.toDouble() ?? 0;

    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => AiCopilotThemeScope(
        child: Builder(
          builder: (ctx) {
            final sp = AiCopilotPalette.of(ctx);
            final sl = AiCopilotL10n.of(ctx);
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isOverdue ? sp.expenseSoft : sp.warningSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isOverdue
                              ? sl.t('Quá hạn', 'Overdue')
                              : sl.t('Sắp tới', 'Upcoming'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isOverdue ? sp.expense : sp.warning,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatAiMoney(amount),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: sp.expense,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: sp.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    walletName.isNotEmpty ? '$dateText · $walletName' : dateText,
                    style: TextStyle(fontSize: 12.5, color: sp.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, thickness: 0.75, color: sp.border),
                  ListTile(
                    key: const Key('bill_action_mark_paid'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.check_circle_outline_rounded, color: sp.income),
                    title: Text(sl.t('Đánh dấu đã trả', 'Mark as paid')),
                    onTap: () => Navigator.of(ctx).pop('paid'),
                  ),
                  ListTile(
                    key: const Key('bill_action_skip'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.event_busy_outlined, color: sp.warning),
                    title: Text(sl.t('Bỏ qua kỳ này', 'Skip this bill')),
                    onTap: () => Navigator.of(ctx).pop('skip'),
                  ),
                  ListTile(
                    key: const Key('bill_action_open'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.open_in_new_rounded, color: sp.textPrimary),
                    title: Text(sl.t('Mở giao dịch', 'Open transaction')),
                    onTap: () => Navigator.of(ctx).pop('open'),
                  ),
                  ListTile(
                    key: const Key('bill_action_delete'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline_rounded, color: sp.expense),
                    title: Text(
                      sl.t('Xóa giao dịch', 'Delete transaction'),
                      style: TextStyle(color: sp.expense),
                    ),
                    onTap: () => Navigator.of(ctx).pop('delete'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (!mounted || action == null) return;

    switch (action) {
      case 'paid':
        await _executeBillProposal(
          AiFixProposal(
            proposalId: 'today_paid_$txId',
            actionType: AiFixActionType.markBillPaid,
            title: name,
            description: name,
            primaryTxPk: txId,
          ),
          dissolveKey: txId,
        );
        break;
      case 'skip':
        await _skipSingleBill(bill);
        break;
      case 'open':
        try {
          final tx = await database.getTransactionFromPk(txId);
          if (!mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AddTransactionPage(
                transaction: tx,
                routesToPopAfterDelete: RoutesToPopAfterDelete.One,
              ),
            ),
          );
          if (mounted) await _reloadData();
        } catch (_) {}
        break;
      case 'delete':
        final prop = AiFixProposal(
          proposalId: 'today_del_$txId',
          actionType: AiFixActionType.deleteDuplicate,
          title: name,
          description: name,
          primaryTxPk: txId,
        );
        final confirmed = await AiFixPreviewSheet.show(
          context,
          db: database,
          proposal: prop,
        );
        if (!confirmed || !mounted) return;
        await _executeBillProposal(prop, dissolveKey: txId);
        break;
    }
  }

  Future<void> _openDuplicateBillGroup(Map<String, dynamic> group) async {
    final result = await AiBillDuplicateSheet.show(
      context,
      db: database,
      group: group,
    );
    if (!mounted || result == null) return;
    if (result.choice == BillDuplicateChoice.keepBoth) {
      await _dismissDuplicateBillGroup(group);
      return;
    }
    final exec = result.executionResult;
    if (exec == null) return;
    if (exec.undo != null) {
      setState(() => _lastBillUndo = (message: exec.message, undo: exec.undo!));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(exec.message),
        action: exec.undo != null
            ? SnackBarAction(
                label: AiCopilotL10n.of(context).t('Hoàn tác', 'Undo'),
                onPressed: () async {
                  await exec.undo!();
                  await DailyBriefService.invalidateCachedNarrative();
                  if (!mounted) return;
                  setState(() => _lastBillUndo = null);
                  await _reloadData();
                },
              )
            : null,
      ),
    );
    await _reloadData();
  }

  Widget _buildBillRow(
    AiCopilotPalette p,
    Map<String, dynamic> bill, {
    required bool isOverdue,
  }) {
    final l = AiCopilotL10n.of(context);
    final txId = (bill['txId'] ?? '').toString();
    final dateText = (bill['displayDate'] ?? bill['date'] ?? '').toString();
    final isDissolving = _dissolvingBillKeys.contains(txId);
    final isCollapsing = _collapsingBillKeys.contains(txId);

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: isCollapsing
          ? const SizedBox.shrink()
          : IgnorePointer(
              ignoring: isDissolving,
              child: Opacity(
                opacity: isDissolving ? 0.0 : 1.0,
                child: RepaintBoundary(
                  key: txId.isNotEmpty
                      ? _billRowKeys.putIfAbsent(txId, GlobalKey.new)
                      : null,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: Key('today_bill_$txId'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () =>
                          _showBillActionSheet(bill, isOverdue: isOverdue),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: p.border, width: 0.75),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${bill['name']} · $dateText',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatAiCompactMoney(
                                (bill['amount'] as num).toDouble(),
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isOverdue ? p.warning : p.expense,
                                fontFeatures: kAiTabularNums,
                              ),
                            ),
                            const SizedBox(width: 2),
                            IconButton(
                              key: Key('today_bill_skip_$txId'),
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.all(4),
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              tooltip: l.t('Bỏ qua kỳ này', 'Skip this bill'),
                              onPressed: () => _skipSingleBill(bill),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildHeroCard(AiCopilotPalette p) {
    final l = AiCopilotL10n.of(context);
    final facts = _briefFacts;
    final brief = _brief;

    if (!_loaded || facts == null) {
      return Container(
        height: 132,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(p.cardRadius),
          border: Border.all(color: p.border, width: 0.75),
        ),
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    if (!facts.hasBudget) {
      return Container(
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(p.cardRadius),
          border: Border.all(color: p.border, width: 0.75),
        ),
        child: AiCopilotEmptyState(
          assetKey: 'empty_wallet',
          fallbackIcon: Icons.account_balance_wallet_outlined,
          message: l.t(
            'Đặt chi tối đa mỗi tháng để xem mức tiêu hôm nay.',
            'Set a monthly limit to see today\'s safe spend.',
          ),
          buttonLabel: l.t('Cài đặt trợ lý', 'Assistant settings'),
          accentColor: p.info,
          onPressed: _openProfileSettings,
        ),
      );
    }

    final pct = facts.budgetPercentUsed.clamp(0.0, 100.0) / 100.0;
    final isOverToday = facts.todayRemaining < 0;
    final statusColor = switch (facts.statusLevel) {
      'over' => p.expense,
      'warn' => p.warning,
      _ => isOverToday ? p.expense : p.income,
    };
    final heroAmount = facts.todayRemaining;
    final shortNote = isOverToday
        ? l.t(
            'Đã vượt mức chi an toàn hôm nay.',
            'Over today\'s safe spending pace.',
          )
        : (_shortSingleSentence(brief?.advice ?? '').isNotEmpty
            ? _shortSingleSentence(brief!.advice)
            : l.t(
                'Mức mỗi ngày: ${formatAiCompactMoney(facts.safeDailyAllowance)}.',
                'Daily allowance: ${formatAiCompactMoney(facts.safeDailyAllowance)}.',
              ));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(p.cardRadius),
        border: Border.all(color: p.border, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.t('Còn tiêu được hôm nay', 'Left to spend today'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
              IconButton(
                tooltip: l.t('Làm mới', 'Refresh'),
                visualDensity: VisualDensity.compact,
                onPressed: _refreshingBrief ? null : _refreshBriefAi,
                icon: _refreshingBrief
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: p.textSecondary,
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: p.textSecondary,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatAiMoney(heroAmount),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: statusColor,
                fontFeatures: kAiTabularNums,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            shortNote,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 5,
              color: statusColor,
              backgroundColor: p.border,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HeroStat(
                  label: l.t('Đã chi hôm nay', 'Spent today'),
                  value: formatAiCompactMoney(facts.todaySpent),
                  color: p.expense,
                  palette: p,
                ),
              ),
              Container(width: 0.75, height: 26, color: p.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _HeroStat(
                    label: l.t('Còn lại tháng', 'Left this month'),
                    value: formatAiCompactMoney(facts.budgetRemaining),
                    color: facts.budgetRemaining < 0 ? p.expense : p.income,
                    palette: p,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<_AssistantCardData> _buildBuiltInCards(AiCopilotPalette p) {
    final l = AiCopilotL10n.of(context);
    return <_AssistantCardData>[
      _AssistantCardData(
        title: l.t('Dữ liệu', 'Data'),
        subtitle: l.t(
          'Tìm trùng lặp hoặc sai thu chi.',
          'Spot duplicates or wrong signs.',
        ),
        assetKey: 'audit',
        fallbackIcon: Icons.search_rounded,
        accentColor: p.assistantAccent(0),
        tintBg: p.assistantTintBg(0),
        tintBorder: p.assistantTintBorder(0),
        badgeText: _anomalyCount > 0 ? '$_anomalyCount' : null,
        badgeColor: p.warning,
        onTap: () => _openAuditTab(reconcileMode: false),
      ),
      _AssistantCardData(
        title: l.t('Khớp số dư', 'Check balance'),
        subtitle: l.t(
          'So sánh sổ với số dư thực tế ví.',
          'Compare ledger with real wallet balance.',
        ),
        assetKey: 'reconcile',
        fallbackIcon: Icons.balance_rounded,
        accentColor: p.assistantAccent(1),
        tintBg: p.assistantTintBg(1),
        tintBorder: p.assistantTintBorder(1),
        onTap: () => _openAuditTab(reconcileMode: true),
      ),
      _AssistantCardData(
        title: l.t('Có nên mua?', 'Should I buy?'),
        subtitle: l.t(
          'Ước tính dòng tiền trước khi chốt mua.',
          'Preview cash flow before buying.',
        ),
        assetKey: 'purchase',
        fallbackIcon: Icons.shopping_bag_outlined,
        accentColor: p.assistantAccent(2),
        tintBg: p.assistantTintBg(2),
        tintBorder: p.assistantTintBorder(2),
        onTap: () => AiPurchaseSimulatorSheet.show(context),
      ),
      _AssistantCardData(
        title: l.t('Phân tích chi tiêu', 'Spending insights'),
        subtitle: l.t(
          'Xem nhóm chi nổi bật và lưu báo cáo.',
          'See top categories and save reports.',
        ),
        assetKey: 'spending',
        fallbackIcon: Icons.pie_chart_outline_rounded,
        accentColor: p.assistantAccent(3),
        tintBg: p.assistantTintBg(3),
        tintBorder: p.assistantTintBorder(3),
        onTap: _openSpendingAnalysis,
      ),
    ];
  }

  List<_AssistantCardData> _buildCustomCards(AiCopilotPalette p) {
    final l = AiCopilotL10n.of(context);
    final cards = <_AssistantCardData>[];
    final customAgents = _agents.where((a) => !a.isBuiltIn).toList();
    for (var i = 0; i < customAgents.length; i++) {
      final a = customAgents[i];
      final colorIdx = 4 + i;
      final customColor = parseAiAgentColor(a.colorHex);
      cards.add(
        _AssistantCardData(
          title: a.name,
          subtitle: a.description.trim().isNotEmpty
              ? a.description.trim()
              : l.t('Trợ lý riêng do bạn tạo.', 'Your custom assistant.'),
          assetKey: 'custom_${a.agentId}',
          fallbackIcon: aiAgentIconData(a.iconKey),
          accentColor: customColor ?? p.assistantAccent(colorIdx),
          tintBg: customColor != null
              ? customColor.withOpacity(p.isDark ? 0.18 : 0.10)
              : p.assistantTintBg(colorIdx),
          tintBorder: customColor != null
              ? customColor.withOpacity(p.isDark ? 0.36 : 0.24)
              : p.assistantTintBorder(colorIdx),
          onTap: () async {
            await _selectAgent(a.agentId);
            if (mounted) _tabController.animateTo(1);
          },
          onEdit: () => _createOrEditAssistant(existing: a),
        ),
      );
    }
    return cards;
  }

  Widget _buildTodayTab(AiCopilotPalette p) {
    final l = AiCopilotL10n.of(context);
    final facts = _briefFacts;
    final visibleDupGroups = facts?.duplicateBillGroups ?? const [];
    final builtInCards = _buildBuiltInCards(p);
    final customCards = _buildCustomCards(p);

    return RefreshIndicator(
      onRefresh: _reloadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _buildHeroCard(p),
          const SizedBox(height: 16),
          Text(
            l.t('Trợ lý của bạn', 'Your assistants'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 10) / 2;
              final tileHeight = tileWidth < 165 ? 168.0 : 156.0;
              return Column(
                children: [
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: builtInCards.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent: tileHeight,
                    ),
                    itemBuilder: (context, idx) =>
                        _AssistantCard(data: builtInCards[idx], palette: p),
                  ),
                  if (customCards.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (var i = 0; i < customCards.length; i += 2) ...[
                      if (i > 0) const SizedBox(height: 10),
                      if (i + 1 < customCards.length)
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: tileHeight,
                                child: _AssistantCard(
                                  data: customCards[i],
                                  palette: p,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: tileHeight,
                                child: _AssistantCard(
                                  data: customCards[i + 1],
                                  palette: p,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        _HorizontalAssistantBar(
                          data: customCards[i],
                          palette: p,
                        ),
                    ],
                  ],
                  const SizedBox(height: 10),
                  _CreateAssistantBar(
                    palette: p,
                    onTap: () => _createOrEditAssistant(),
                  ),
                ],
              );
            },
          ),
          if (_lastBillUndo != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border, width: 0.75),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _lastBillUndo!.message,
                      style: TextStyle(fontSize: 12.5, color: p.textPrimary),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final undo = _lastBillUndo!.undo;
                      setState(() => _lastBillUndo = null);
                      await undo();
                      if (mounted) await _reloadData();
                    },
                    child: Text(l.t('Hoàn tác', 'Undo')),
                  ),
                ],
              ),
            ),
          ],
          if (visibleDupGroups.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final group in visibleDupGroups)
              Builder(
                builder: (context) {
                  final gKey = (group['groupKey'] ?? '').toString();
                  final isDissolving = _dissolvingBillKeys.contains(gKey);
                  final isCollapsing = _collapsingBillKeys.contains(gKey);
                  return AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: isCollapsing
                        ? const SizedBox.shrink()
                        : IgnorePointer(
                            ignoring: isDissolving,
                            child: Opacity(
                              opacity: isDissolving ? 0.0 : 1.0,
                              child: RepaintBoundary(
                                key: _billDupBannerKeys.putIfAbsent(
                                  gKey,
                                  GlobalKey.new,
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    8,
                                    6,
                                    8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.warningSoft,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: p.warning.withOpacity(0.45),
                                      width: 0.75,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        color: p.warning,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          l.t(
                                            'Có ${(group['items'] as List).length} dòng "${group['name']}" trùng lặp.',
                                            'Found ${(group['items'] as List).length} duplicate "${group['name']}" entries.',
                                          ),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            _openDuplicateBillGroup(group),
                                        child: Text(
                                          l.t('Xem & xử lý', 'Review'),
                                        ),
                                      ),
                                      IconButton(
                                        key: Key('bill_dup_dismiss_$gKey'),
                                        visualDensity: VisualDensity.compact,
                                        tooltip: l.t('Bỏ qua', 'Dismiss'),
                                        onPressed: () =>
                                            _dismissDuplicateBillGroup(group),
                                        icon: Icon(
                                          Icons.close_rounded,
                                          size: 17,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                  );
                },
              ),
          ],
          if (facts != null && facts.overdueBills.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              l.t('Hóa đơn quá hạn', 'Overdue bills'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.expense,
              ),
            ),
            const SizedBox(height: 6),
            for (final bill in facts.overdueBills)
              _buildBillRow(p, bill, isOverdue: true),
          ],
          if (facts != null && facts.upcomingBills7Days.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              l.t('Hóa đơn sắp tới', 'Upcoming bills'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            for (final bill in facts.upcomingBills7Days)
              _buildBillRow(p, bill, isOverdue: false),
          ],
          if (_reports.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              l.t('Báo cáo đã lưu', 'Saved reports'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            for (final r in _reports.take(6))
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: p.border, width: 0.75)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            r.summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        await AiCopilotStorageRepository(database)
                            .deleteReport(r.reportId);
                        await _reloadData();
                      },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _displayAgentName(AiAgentConfig a) {
    return AiCopilotL10n.of(context).agentName(a.agentId, a.name);
  }

  Future<void> _showAgentsMenuSheet(AiCopilotPalette p) async {
    final agentsSnapshot = List<AiAgentConfig>.from(
      _agents.isNotEmpty ? _agents : AiCopilotRuntime.fallbackDefaultAgents(),
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return AiCopilotThemeScope(
          child: _AgentsMenuSheetContent(
            agents: agentsSnapshot,
            activeAgentId: _activeAgentId,
            activeSessionId: _activeSession?.sessionId,
            displayNameOf: _displayAgentName,
            onSelectAgent: (agentId) async {
              Navigator.of(ctx).pop();
              await _selectAgent(agentId);
            },
            onCreateAgent: () async {
              Navigator.of(ctx).pop();
              await _createOrEditAssistant();
            },
            onEditAgent: (agent) async {
              Navigator.of(ctx).pop();
              await _createOrEditAssistant(existing: agent);
            },
            onColorChanged: (agent, hex) async {
              final repo = AiCopilotStorageRepository(database);
              final saved = await repo.saveAgent(agent.copyWith(colorHex: hex));
              if (!mounted) return;
              setState(() {
                final idx = _agents.indexWhere((a) => a.agentId == saved.agentId);
                if (idx >= 0) {
                  final next = List<AiAgentConfig>.from(_agents);
                  next[idx] = saved;
                  _agents = next;
                } else {
                  _agents = [..._agents, saved];
                }
              });
            },
            onStartNewChat: (agentId) async {
              Navigator.of(ctx).pop();
              await _startNewChat(agentId: agentId);
            },
            onSelectSession: (agentId, session) async {
              Navigator.of(ctx).pop();
              await _selectAgentSession(agentId, session);
            },
          ),
        );
      },
    );
  }

  Widget _buildChatTab(AiCopilotPalette p) {
    final l = AiCopilotL10n.of(context);
    final agentsToShow = _agents.isNotEmpty
        ? _agents
        : AiCopilotRuntime.fallbackDefaultAgents();
    final activeAgent = agentsToShow.firstWhere(
      (a) => a.agentId == _activeAgentId,
      orElse: () => agentsToShow.first,
    );
    final activeAccent = parseAiAgentColor(activeAgent.colorHex);
    final chatBg = aiAgentChatBgTint(p, activeAgent.colorHex);
    final pillBg = aiAgentPillBgTint(p, activeAgent.colorHex);
    final pillBorder = aiAgentPillBorder(p, activeAgent.colorHex);

    return AnimatedContainer(
      key: const Key('chat_canvas_bg'),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      color: chatBg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      key: const Key('chat_agent_selector_pill'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _showAgentsMenuSheet(p),
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: pillBorder, width: 0.9),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              aiAgentIconData(activeAgent.iconKey),
                              size: 18,
                              color: activeAccent ?? p.textPrimary,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                _displayAgentName(activeAgent),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: p.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    key: const Key('chat_new_session_button'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _startNewChat(),
                    child: Tooltip(
                      message: l.t('Cuộc trò chuyện mới', 'New chat'),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: p.border, width: 0.75),
                        ),
                        child: Icon(
                          Icons.add_comment_outlined,
                          size: 19,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 0.75, color: p.border),
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AiCopilotEmptyState(
                            assetKey: 'empty_wallet',
                            fallbackIcon: Icons.chat_bubble_outline_rounded,
                            message: l.t(
                              'Hỏi nhanh về chi tiêu, ví, ngân sách hoặc mục tiêu.',
                              'Ask about spending, wallets, budgets, or goals.',
                            ),
                            buttonLabel: l.t(
                              'Xem chi tiêu hôm nay',
                              'Check today\'s spending',
                            ),
                            accentColor: activeAccent ?? p.info,
                            padding: 4,
                            onPressed: () => _sendChat(
                              l.t(
                                'Hôm nay còn tiêu được bao nhiêu?',
                                'How much can I still spend today?',
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final q in l.isVi
                                  ? const [
                                      'Chào bạn',
                                      'Tháng này tiêu nhiều nhất gì?',
                                      'Hóa đơn sắp đến hạn?',
                                    ]
                                  : const [
                                      'Hello',
                                      'Top spending this month?',
                                      'Upcoming bills?',
                                    ])
                                AiCopilotPillChip(
                                  label: q,
                                  onTap: () => _sendChat(q),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    itemCount: _messages.length,
                    itemBuilder: (context, idx) {
                      final m = _messages[idx];
                      final isUser = m.role == 'user';
                      final isLatest = idx == _messages.length - 1;
                      final fallbackReason = _lastFallbackReason ??
                          AiCopilotOrchestrator.diagnoseClientIssue(
                            sharedPreferences,
                          );
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: isUser
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: EdgeInsets.only(
                                bottom: (!isUser && m.nonOptimizedLanguage)
                                    ? 2
                                    : 10,
                              ),
                              padding: const EdgeInsets.all(12),
                              constraints: const BoxConstraints(maxWidth: 320),
                              decoration: BoxDecoration(
                                color: isUser ? p.accent : p.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: isUser
                                    ? null
                                    : Border.all(color: p.border, width: 0.75),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.content,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: isUser ? p.accentFg : p.textPrimary,
                                    ),
                                  ),
                                  for (final b in m.bullets)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '• $b',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ),
                                  if (!isUser && m.actions.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    for (final card in m.actions)
                                      _ChatActionCardWidget(
                                        card: card,
                                        palette: p,
                                        hasUndo: _chatActionUndos.containsKey(
                                          '${m.messageId}_${card.actionId}',
                                        ),
                                        onConfirm: () =>
                                            _confirmChatAction(m, card),
                                        onCancel: () =>
                                            _cancelChatAction(m, card),
                                        onUndo: () => _undoChatAction(m, card),
                                      ),
                                  ],
                                  if (m.citations.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: m.citations
                                          .map(
                                            (c) => AiCopilotPillChip(
                                              label: c.label,
                                              onTap: () =>
                                                  _openCitationTx(c.txId),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                  if (!isUser &&
                                      isLatest &&
                                      m.suggestedFollowUps.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: m.suggestedFollowUps
                                          .map(
                                            (q) => AiCopilotPillChip(
                                              label: q,
                                              onTap: () => _sendChat(q),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                  if (!isUser && !m.usedAi) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      AiCopilotOrchestrator
                                          .fallbackHeadlineForReason(
                                        isLatest ? fallbackReason : null,
                                      ),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.warning,
                                      ),
                                    ),
                                    if (isLatest) ...[
                                      const SizedBox(height: 6),
                                      _buildAiIssueAction(fallbackReason),
                                    ],
                                  ],
                                ],
                              ),
                            ),
                            if (!isUser && m.nonOptimizedLanguage)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  top: 1,
                                  bottom: 10,
                                ),
                                child: Text(
                                  l.nonOptimizedLanguageNotice,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: p.textSecondary.withOpacity(0.75),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Transient mode switch note (fades out automatically)
                  IgnorePointer(
                    child: AnimatedSlide(
                      offset: _showModeNote
                          ? Offset.zero
                          : const Offset(0, 0.25),
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: _showModeNote ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: _showModeNote
                            ? Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    key: const Key('chat_mode_fade_note'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _executionMode ==
                                              AiExecutionMode.turbo
                                          ? p.warningSoft
                                          : p.surfaceElevated,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: _executionMode ==
                                                AiExecutionMode.turbo
                                            ? p.warning.withOpacity(0.5)
                                            : p.border,
                                        width: 0.75,
                                      ),
                                    ),
                                    child: Text(
                                      _executionMode == AiExecutionMode.turbo
                                          ? l.t(
                                              'Turbo · Tự thực thi, có Hoàn tác',
                                              'Turbo · Auto-execute with Undo',
                                            )
                                          : l.t(
                                              'Hỏi trước · Xác nhận trước khi sửa',
                                              'Ask first · Confirm before changes',
                                            ),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _executionMode ==
                                                AiExecutionMode.turbo
                                            ? p.warning
                                            : p.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  // Active Voice recording / download / polish block
                  if (_voicePhase != _ChatVoicePhase.idle) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _voicePhase == _ChatVoicePhase.recording
                          ? Container(
                              height: 112,
                              decoration: BoxDecoration(
                                color: p.isDark
                                    ? const Color(0xFF0B0B0B)
                                    : const Color(0xFFFFFFFF),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _voiceDragOffsetX < -64
                                      ? VoiceRecordingBlock.swiftMemoRed
                                          .withOpacity(0.85)
                                      : p.border,
                                  width: _voiceDragOffsetX < -64 ? 1.4 : 0.9,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(19),
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: GlyphMoundVoiceSurface(
                                        amplitude: VoiceSttController
                                            .shared.amplitudeNotifier,
                                        partialTranscript: VoiceSttController
                                            .shared.partialTranscriptNotifier,
                                        elapsed: _voiceElapsed,
                                        listeningLabel: _voiceDragOffsetX < -64
                                            ? l.t(
                                                'Thả tay để hủy',
                                                'Release to cancel',
                                              )
                                            : l.t(
                                                'Đang nghe…',
                                                'Listening…',
                                              ),
                                        textLeftInset: 16,
                                        textRightInset: 68,
                                        timerRightInset: 16,
                                        moundCenterXFraction: 0.45,
                                      ),
                                    ),
                                    Positioned(
                                      left: 10,
                                      bottom: 6,
                                      child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          foregroundColor:
                                              _voiceDragOffsetX < -64
                                                  ? VoiceRecordingBlock
                                                      .swiftMemoRed
                                                  : p.textSecondary,
                                        ),
                                        onPressed: _cancelChatVoiceRecording,
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                        ),
                                        label: Text(
                                          l.t('Hủy', 'Cancel'),
                                          style: const TextStyle(fontSize: 11.5),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : VoiceRecordingBlock(
                              mode: _voicePhase == _ChatVoicePhase.downloading
                                  ? VoiceBlockMode.downloading
                                  : VoiceBlockMode.processing,
                              language: _voiceLang,
                              amplitude: VoiceSttController
                                  .shared.amplitudeNotifier,
                              partialTranscript: VoiceSttController
                                  .shared.partialTranscriptNotifier,
                              downloadState:
                                  VoiceModelManager.instance.downloadState,
                              elapsed: _voiceElapsed,
                              cancelDragProgress: 0.0,
                              isCancelArmed: false,
                              onToggleLanguage: () {},
                              onCancelDownload: () {
                                VoiceModelManager.instance.cancelDownload();
                                if (mounted) {
                                  setState(
                                    () => _voicePhase = _ChatVoicePhase.idle,
                                  );
                                }
                              },
                              processingSubtitle: l.t(
                                'Đang tinh chỉnh câu chữ…',
                                'Polishing transcript…',
                              ),
                            ),
                    ),
                  ],
                  // Order: Blank -> Turbo/Ask circle -> Voice circle -> Send circle
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('chat_input_field'),
                          controller: _chatCtrl,
                          focusNode: _chatFocusNode,
                          minLines: 1,
                          maxLines: 5,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: l.t('Nhập câu hỏi...', 'Ask a question...'),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(color: p.border, width: 0.9),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(color: p.border, width: 0.9),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(color: p.accent, width: 1.1),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 2) Turbo / Ask pure circular icon button (no text label)
                      Tooltip(
                        message: _executionMode == AiExecutionMode.turbo
                            ? 'Turbo'
                            : l.t('Hỏi trước', 'Ask first'),
                        child: Material(
                          color: _executionMode == AiExecutionMode.turbo
                              ? p.warningSoft
                              : p.surfaceElevated,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: _executionMode == AiExecutionMode.turbo
                                  ? p.warning.withOpacity(0.55)
                                  : p.border,
                              width: 0.85,
                            ),
                          ),
                          child: InkWell(
                            key: const Key('chat_execution_mode_toggle'),
                            customBorder: const CircleBorder(),
                            onTap: _toggleExecutionMode,
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                _executionMode == AiExecutionMode.turbo
                                    ? Icons.bolt_rounded
                                    : Icons.shield_outlined,
                                size: 19,
                                color: _executionMode == AiExecutionMode.turbo
                                    ? p.warning
                                    : p.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 3) Voice button (tap-to-toggle OR long-press hold + slide left to cancel)
                      GestureDetector(
                        key: const Key('chat_voice_button'),
                        onTap: () {
                          if (_voicePhase == _ChatVoicePhase.recording) {
                            _stopAndInsertChatVoice();
                          } else if (_voicePhase == _ChatVoicePhase.idle) {
                            _startChatVoiceRecording();
                          }
                        },
                        onLongPressStart: (_) {
                          _voiceHoldActive = true;
                          _voiceDragOffsetX = 0.0;
                          if (_voicePhase == _ChatVoicePhase.idle) {
                            _startChatVoiceRecording();
                          }
                        },
                        onLongPressMoveUpdate: (details) {
                          if (!_voiceHoldActive ||
                              _voicePhase != _ChatVoicePhase.recording) {
                            return;
                          }
                          final next = details.localOffsetFromOrigin.dx;
                          if (next != _voiceDragOffsetX) {
                            setState(() => _voiceDragOffsetX = next);
                          }
                        },
                        onLongPressEnd: (_) {
                          if (!_voiceHoldActive) return;
                          _voiceHoldActive = false;
                          if (_voiceDragOffsetX < -64) {
                            _cancelChatVoiceRecording();
                          } else {
                            _stopAndInsertChatVoice();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _voicePhase == _ChatVoicePhase.recording
                                ? VoiceRecordingBlock.swiftMemoRed
                                : VoiceRecordingBlock.swiftMemoRed.withOpacity(
                                    p.isDark ? 0.22 : 0.12,
                                  ),
                            border: _voicePhase == _ChatVoicePhase.recording
                                ? null
                                : Border.all(
                                    color: VoiceRecordingBlock.swiftMemoRed
                                        .withOpacity(0.42),
                                    width: 0.85,
                                  ),
                          ),
                          child: _voicePhase == _ChatVoicePhase.processing
                              ? const Padding(
                                  padding: EdgeInsets.all(11),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: VoiceRecordingBlock.swiftMemoRed,
                                  ),
                                )
                              : Icon(
                                  _voicePhase == _ChatVoicePhase.recording
                                      ? Icons.stop_rounded
                                      : Icons.mic_rounded,
                                  size: _voicePhase == _ChatVoicePhase.recording
                                      ? 21
                                      : 19,
                                  color:
                                      _voicePhase == _ChatVoicePhase.recording
                                          ? Colors.white
                                          : VoiceRecordingBlock.swiftMemoRed,
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 4) Send button
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: IconButton.filled(
                          key: const Key('chat_send_button'),
                          padding: EdgeInsets.zero,
                          onPressed: _sending ? null : () => _sendChat(),
                          icon: _sending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatActionCardWidget extends StatelessWidget {
  final AiChatActionCard card;
  final AiCopilotPalette palette;
  final bool hasUndo;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback onUndo;

  const _ChatActionCardWidget({
    required this.card,
    required this.palette,
    required this.hasUndo,
    required this.onConfirm,
    required this.onCancel,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final l = AiCopilotL10n.of(context);
    final isPending = card.status == 'pending';
    final isExecuted = card.status == 'executed';
    final borderColor = isPending
        ? palette.warning.withOpacity(0.45)
        : (isExecuted ? palette.income.withOpacity(0.45) : palette.border);

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isExecuted
                    ? Icons.check_circle_outline_rounded
                    : (isPending
                        ? Icons.pending_actions_rounded
                        : Icons.close_rounded),
                size: 15,
                color: isExecuted
                    ? palette.income
                    : (isPending ? palette.warning : palette.textSecondary),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  card.proposal.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (isPending &&
              (card.previewBefore != null || card.previewAfter != null)) ...[
            const SizedBox(height: 5),
            Text(
              '${card.previewBefore ?? ''} → ${card.previewAfter ?? ''}',
              style: TextStyle(
                fontSize: 11.5,
                color: palette.textSecondary,
                fontFeatures: kAiTabularNums,
              ),
            ),
          ],
          if (!isPending && (card.resultMessage ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    card.resultMessage!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                if (isExecuted && hasUndo)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: onUndo,
                    child: Text(l.t('Hoàn tác', 'Undo')),
                  ),
              ],
            ),
          ],
          if (isPending) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onCancel,
                    child: Text(l.t('Hủy', 'Cancel')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onConfirm,
                    child: Text(l.t('Xác nhận', 'Confirm')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final AiCopilotPalette palette;

  const _HeroStat({
    required this.label,
    required this.value,
    required this.color,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: kAiTabularNums,
          ),
        ),
      ],
    );
  }
}

class _AssistantCardData {
  final String title;
  final String subtitle;
  final String assetKey;
  final IconData fallbackIcon;
  final Color accentColor;
  final Color tintBg;
  final Color tintBorder;
  final String? badgeText;
  final Color? badgeColor;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _AssistantCardData({
    required this.title,
    required this.subtitle,
    required this.assetKey,
    required this.fallbackIcon,
    required this.accentColor,
    required this.tintBg,
    required this.tintBorder,
    this.badgeText,
    this.badgeColor,
    required this.onTap,
    this.onEdit,
  });
}

class _AssistantCard extends StatelessWidget {
  final _AssistantCardData data;
  final AiCopilotPalette palette;

  const _AssistantCard({required this.data, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(palette.smallCardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.smallCardRadius),
        onTap: data.onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(palette.smallCardRadius),
            border: Border.all(
              color: data.tintBorder,
              width: 0.75,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AiCopilotIllustration(
                    assetKey: data.assetKey,
                    fallbackIcon: data.fallbackIcon,
                    accentColor: data.accentColor,
                    tileBg: data.tintBg,
                    size: 42,
                  ),
                  const Spacer(),
                  if (data.badgeText != null)
                    Container(
                      constraints: const BoxConstraints(minWidth: 24),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: (data.badgeColor ?? palette.warning)
                            .withOpacity(palette.isDark ? 0.22 : 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        data.badgeText!,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: data.badgeColor ?? palette.warning,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                    )
                  else if (data.onEdit != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: data.onEdit,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                data.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.3,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HorizontalAssistantBar extends StatelessWidget {
  final _AssistantCardData data;
  final AiCopilotPalette palette;

  const _HorizontalAssistantBar({required this.data, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(palette.smallCardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.smallCardRadius),
        onTap: data.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(palette.smallCardRadius),
            border: Border.all(color: data.tintBorder, width: 0.75),
          ),
          child: Row(
            children: [
              AiCopilotIllustration(
                assetKey: data.assetKey,
                fallbackIcon: data.fallbackIcon,
                accentColor: data.accentColor,
                tileBg: data.tintBg,
                size: 38,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (data.onEdit != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: data.onEdit,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: palette.textSecondary,
                  ),
                ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateAssistantBar extends StatelessWidget {
  final AiCopilotPalette palette;
  final VoidCallback onTap;

  const _CreateAssistantBar({required this.palette, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = AiCopilotL10n.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(palette.smallCardRadius),
      child: InkWell(
        key: const Key('today_create_assistant_bar'),
        borderRadius: BorderRadius.circular(palette.smallCardRadius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(palette.smallCardRadius),
            border: Border.all(color: palette.border, width: 0.75),
          ),
          child: Row(
            children: [
              AiCopilotIllustration(
                assetKey: 'create_assistant',
                fallbackIcon: Icons.add_rounded,
                accentColor: palette.textPrimary,
                tileBg: palette.surfaceElevated,
                size: 38,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.t('Tạo trợ lý', 'Create assistant'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.t(
                        'Tạo trợ lý riêng theo nhu cầu.',
                        'Build a custom assistant for your needs.',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.add_rounded,
                size: 22,
                color: palette.textPrimary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgentsMenuSheetContent extends StatefulWidget {
  final List<AiAgentConfig> agents;
  final String activeAgentId;
  final String? activeSessionId;
  final String Function(AiAgentConfig) displayNameOf;
  final Future<void> Function(String agentId) onSelectAgent;
  final Future<void> Function() onCreateAgent;
  final Future<void> Function(AiAgentConfig agent) onEditAgent;
  final Future<void> Function(AiAgentConfig agent, String hex) onColorChanged;
  final Future<void> Function(String agentId) onStartNewChat;
  final Future<void> Function(String agentId, AiChatSession session)
      onSelectSession;

  const _AgentsMenuSheetContent({
    required this.agents,
    required this.activeAgentId,
    required this.activeSessionId,
    required this.displayNameOf,
    required this.onSelectAgent,
    required this.onCreateAgent,
    required this.onEditAgent,
    required this.onColorChanged,
    required this.onStartNewChat,
    required this.onSelectSession,
  });

  @override
  State<_AgentsMenuSheetContent> createState() =>
      _AgentsMenuSheetContentState();
}

class _AgentsMenuSheetContentState extends State<_AgentsMenuSheetContent> {
  late List<AiAgentConfig> _agents;
  String? _colorPickerAgentId;
  AiAgentConfig? _sessionsAgent;
  List<AiChatSession> _sessions = const [];
  bool _loadingSessions = false;

  @override
  void initState() {
    super.initState();
    _agents = List<AiAgentConfig>.from(widget.agents);
  }

  Future<void> _openSessions(AiAgentConfig agent) async {
    setState(() {
      _sessionsAgent = agent;
      _loadingSessions = true;
      _sessions = const [];
    });
    final list = await AiCopilotStorageRepository(database).listSessions(
      agentId: agent.agentId,
    );
    if (!mounted) return;
    setState(() {
      _sessions = list;
      _loadingSessions = false;
    });
  }

  Future<void> _deleteSession(AiChatSession session) async {
    await AiCopilotStorageRepository(database).deleteSession(session.sessionId);
    if (!mounted || _sessionsAgent == null) return;
    final list = await AiCopilotStorageRepository(database).listSessions(
      agentId: _sessionsAgent!.agentId,
    );
    if (!mounted) return;
    setState(() => _sessions = list);
  }

  String _fmtShortDate(DateTime d) {
    final local = d.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = AiCopilotPalette.of(context);
    final l = AiCopilotL10n.of(context);
    final maxH = MediaQuery.sizeOf(context).height * 0.72;

    if (_sessionsAgent != null) {
      final agent = _sessionsAgent!;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _sessionsAgent = null),
                    icon: Icon(Icons.chevron_left_rounded, color: p.textPrimary),
                  ),
                  Expanded(
                    child: Text(
                      widget.displayNameOf(agent),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              InkWell(
                key: const Key('agent_sessions_new_chat'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => widget.onStartNewChat(agent.agentId),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border, width: 0.75),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_comment_outlined,
                        size: 18,
                        color: p.textPrimary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l.t('Cuộc trò chuyện mới', 'New chat'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, thickness: 0.75, color: p.border),
              if (_loadingSessions)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (_sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    l.t('Chưa có lịch sử trò chuyện.', 'No chat history yet.'),
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _sessions.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, thickness: 0.75, color: p.border),
                    itemBuilder: (_, idx) {
                      final s = _sessions[idx];
                      final isActive = s.sessionId == widget.activeSessionId;
                      return InkWell(
                        onTap: () => widget.onSelectSession(agent.agentId, s),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _fmtShortDate(s.updatedAt),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                  fontFeatures: kAiTabularNums,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _deleteSession(s),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 17,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 12, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.t('Trợ lý', 'Assistants'),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('agents_menu_create_button'),
                  tooltip: l.t('Tạo trợ lý', 'Create assistant'),
                  onPressed: widget.onCreateAgent,
                  icon: Icon(Icons.add_rounded, color: p.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Divider(height: 1, thickness: 0.75, color: p.border),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _agents.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, thickness: 0.75, color: p.border),
                itemBuilder: (_, idx) {
                  final a = _agents[idx];
                  final isActive = a.agentId == widget.activeAgentId;
                  final color = parseAiAgentColor(a.colorHex);
                  final showColors = _colorPickerAgentId == a.agentId;

                  return Column(
                    children: [
                      InkWell(
                        onTap: () => widget.onSelectAgent(a.agentId),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: aiAgentPillBgTint(p, a.colorHex),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: aiAgentPillBorder(p, a.colorHex),
                                    width: 0.75,
                                  ),
                                ),
                                child: Icon(
                                  aiAgentIconData(a.iconKey),
                                  size: 17,
                                  color: color ?? p.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        widget.displayNameOf(a),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isActive
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (isActive) ...[
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: color ?? p.accent,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (!a.isBuiltIn)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: l.t('Sửa', 'Edit'),
                                  onPressed: () => widget.onEditAgent(a),
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                    color: p.textSecondary,
                                  ),
                                ),
                              InkWell(
                                key: Key('agent_color_toggle_${a.agentId}'),
                                borderRadius: BorderRadius.circular(999),
                                onTap: () {
                                  setState(() {
                                    _colorPickerAgentId =
                                        showColors ? null : a.agentId;
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: color ?? p.surface,
                                      border: Border.all(
                                        color: showColors
                                            ? p.textPrimary
                                            : p.border,
                                        width: showColors ? 1.8 : 1.1,
                                      ),
                                    ),
                                    child: color == null
                                        ? Icon(
                                            Icons.palette_outlined,
                                            size: 11,
                                            color: p.textSecondary,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 36,
                                height: 36,
                                child: IconButton(
                                  key: Key('agent_history_btn_${a.agentId}'),
                                  padding: EdgeInsets.zero,
                                  onPressed: () => _openSessions(a),
                                  icon: Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (showColors)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(45, 0, 8, 12),
                          child: Row(
                            children: [
                              for (final hex in kAiAgentColorPresets) ...[
                                InkWell(
                                  key: Key(
                                    'agent_color_pick_${a.agentId}_${hex.isEmpty ? 'default' : hex.replaceAll('#', '')}',
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () async {
                                    final updated = a.copyWith(colorHex: hex);
                                    setState(() {
                                      _agents[idx] = updated;
                                      _colorPickerAgentId = null;
                                    });
                                    await widget.onColorChanged(a, hex);
                                  },
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          parseAiAgentColor(hex) ?? p.surface,
                                      border: Border.all(
                                        color: a.colorHex.toUpperCase() ==
                                                hex.toUpperCase()
                                            ? p.textPrimary
                                            : p.border,
                                        width: a.colorHex.toUpperCase() ==
                                                hex.toUpperCase()
                                            ? 2
                                            : 1,
                                      ),
                                    ),
                                    child: hex.isEmpty
                                        ? Icon(
                                            Icons.block_rounded,
                                            size: 12,
                                            color: p.textSecondary,
                                          )
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

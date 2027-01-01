import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/hub_data_and_ai_pages.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_agent_editor_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_audit_view.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_bill_duplicate_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_profile_and_schedule_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_selective_summary_view.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_page.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:flutter/material.dart';

/// Main 3-tab hub for the official `ai-copilot` ("Trợ lý") plugin:
/// - Tab 0: Hôm nay ("Còn tiêu được hôm nay" hero card + 2-column assistant grid)
/// - Tab 1: Trò chuyện (multi-assistant Q&A with clickable `txId` citations)
/// - Tab 2: Soát sổ (grouped anomaly checks & wallet balance reconciliation)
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
  bool _sending = false;
  bool _refreshingBrief = false;
  bool _sentInitialPrompt = false;
  bool _loaded = false;
  bool _wasTabVisible = false;
  final Set<String> _dismissedBillDupKeys = <String>{};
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
    AiCopilotRuntime.instance.state.removeListener(_onRuntimeChanged);
    AiCopilotRuntime.instance.dataRevision.removeListener(_reloadData);
    _tabController.dispose();
    _auditReconcileTrigger.dispose();
    _chatCtrl.dispose();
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
    if (!mounted || !AiCopilotRuntime.instance.isTabVisible) return;
    try {
      final repo = AiCopilotStorageRepository(database);
      final agents = await repo.listAgents();
      final reports = await repo.listReports();
      final profile = await repo.getProfile();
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
        _briefFacts = facts;
        _anomalyCount = audit.findings.length;
        _activeSession = session;
        _messages = messages;
        _brief = brief;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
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

  Future<void> _startNewChat() async {
    setState(() {
      _activeSession = null;
      _messages = const [];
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

      final assistantMsg = await repo.appendMessage(
        AiChatMessage(
          messageId: '',
          sessionId: session.sessionId,
          role: 'assistant',
          content: reply.summary,
          bullets: reply.bullets,
          citations: reply.citations,
          suggestedFollowUps: reply.suggestedFollowUps,
          usedAi: reply.usedAi,
          tokensUsed: reply.tokensUsed,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      if (mounted) {
        setState(() {
          _messages = [..._messages, assistantMsg];
          _lastFallbackReason = reply.usedAi ? null : reply.fallbackReason;
          _lastUserQuestion = text;
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _buildAiIssueAction(String? reason) {
    if (reason == 'offline' && _lastUserQuestion != null) {
      return OutlinedButton.icon(
        onPressed: _sending ? null : () => _sendChat(_lastUserQuestion),
        icon: const Icon(Icons.refresh_rounded, size: 15),
        label: const Text('Thử lại'),
      );
    }
    if (reason == 'no_api_key' ||
        reason == 'ai_disabled' ||
        reason == 'all_slots_disabled' ||
        reason == 'auth_error') {
      return OutlinedButton.icon(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AiAssistantHubPage()),
          );
        },
        icon: const Icon(Icons.key_outlined, size: 15),
        label: const Text('Mở Cài đặt AI'),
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
                      'Trợ lý',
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
                      fallbackIcon: Icons.auto_awesome_outlined,
                      message: 'Plugin Trợ lý chưa được bật.',
                      buttonLabel: 'Mở Kho Plugin',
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
                    'Trợ lý',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Hướng dẫn sử dụng',
                      onPressed: () => showPluginUsageGuideSheet(
                        context,
                        pluginId: kAiCopilotPluginId,
                        pluginName: 'Trợ lý',
                      ),
                      icon: Icon(Icons.menu_book_outlined, color: p.textPrimary),
                    ),
                    IconButton(
                      tooltip: 'Cài đặt trợ lý',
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
                    tabs: const [
                      Tab(text: 'Hôm nay'),
                      Tab(text: 'Trò chuyện'),
                      Tab(text: 'Soát sổ'),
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

  Future<void> _openDuplicateBillGroup(Map<String, dynamic> group) async {
    final result = await AiBillDuplicateSheet.show(
      context,
      db: database,
      group: group,
    );
    if (!mounted || result == null) return;
    if (result.choice == BillDuplicateChoice.keepBoth) {
      final key = (group['groupKey'] ?? '').toString();
      if (key.isNotEmpty) {
        setState(() => _dismissedBillDupKeys.add(key));
      }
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
                label: 'Hoàn tác',
                onPressed: () async {
                  await exec.undo!();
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
    final dateText = (bill['displayDate'] ?? bill['date'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border, width: 0.75)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${bill['name']} · $dateText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: p.textPrimary),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatAiCompactMoney((bill['amount'] as num).toDouble()),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isOverdue ? p.warning : p.expense,
              fontFeatures: kAiTabularNums,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(AiCopilotPalette p) {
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
          message: 'Đặt chi tối đa mỗi tháng để xem mức tiêu hôm nay.',
          buttonLabel: 'Cài đặt trợ lý',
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
        ? 'Đã vượt mức chi an toàn hôm nay.'
        : (_shortSingleSentence(brief?.advice ?? '').isNotEmpty
            ? _shortSingleSentence(brief!.advice)
            : 'Mức mỗi ngày: ${formatAiCompactMoney(facts.safeDailyAllowance)}.');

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
                  'Còn tiêu được hôm nay',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Làm mới',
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
                  label: 'Đã chi hôm nay',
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
                    label: 'Còn lại tháng',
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

  List<_AssistantCardData> _buildAssistantCards(AiCopilotPalette p) {
    final cards = <_AssistantCardData>[
      _AssistantCardData(
        title: 'Soát sổ',
        subtitle: 'Tìm giao dịch trùng hoặc sai thu chi.',
        assetKey: 'audit',
        fallbackIcon: Icons.search_rounded,
        accentColor: p.assistantAccent(0),
        tintBg: p.assistantTintBg(0),
        tintBorder: p.assistantTintBorder(0),
        badgeText: _anomalyCount > 0 ? '$_anomalyCount cần xem' : null,
        badgeColor: p.warning,
        onTap: () => _openAuditTab(reconcileMode: false),
      ),
      _AssistantCardData(
        title: 'Khớp số dư',
        subtitle: 'So sánh sổ với số dư thực tế ví.',
        assetKey: 'reconcile',
        fallbackIcon: Icons.balance_rounded,
        accentColor: p.assistantAccent(1),
        tintBg: p.assistantTintBg(1),
        tintBorder: p.assistantTintBorder(1),
        onTap: () => _openAuditTab(reconcileMode: true),
      ),
      _AssistantCardData(
        title: 'Có nên mua?',
        subtitle: 'Ước tính dòng tiền trước khi chốt mua.',
        assetKey: 'purchase',
        fallbackIcon: Icons.shopping_bag_outlined,
        accentColor: p.assistantAccent(2),
        tintBg: p.assistantTintBg(2),
        tintBorder: p.assistantTintBorder(2),
        onTap: () => AiPurchaseSimulatorSheet.show(context),
      ),
      _AssistantCardData(
        title: 'Phân tích chi tiêu',
        subtitle: 'Xem nhóm chi nổi bật và lưu báo cáo.',
        assetKey: 'spending',
        fallbackIcon: Icons.pie_chart_outline_rounded,
        accentColor: p.assistantAccent(3),
        tintBg: p.assistantTintBg(3),
        tintBorder: p.assistantTintBorder(3),
        onTap: _openSpendingAnalysis,
      ),
    ];

    final customAgents = _agents.where((a) => !a.isBuiltIn).toList();
    for (var i = 0; i < customAgents.length; i++) {
      final a = customAgents[i];
      final colorIdx = 4 + i;
      cards.add(
        _AssistantCardData(
          title: a.name,
          subtitle: a.description.trim().isNotEmpty
              ? a.description.trim()
              : 'Trợ lý riêng do bạn tạo.',
          assetKey: 'custom_${a.agentId}',
          fallbackIcon: aiAgentIconData(a.iconKey),
          accentColor: p.assistantAccent(colorIdx),
          tintBg: p.assistantTintBg(colorIdx),
          tintBorder: p.assistantTintBorder(colorIdx),
          onTap: () async {
            await _selectAgent(a.agentId);
            if (mounted) _tabController.animateTo(1);
          },
          onEdit: () => _createOrEditAssistant(existing: a),
        ),
      );
    }

    cards.add(
      _AssistantCardData(
        title: 'Tạo trợ lý',
        subtitle: 'Tạo trợ lý riêng theo nhu cầu của bạn.',
        assetKey: 'create_assistant',
        fallbackIcon: Icons.add_rounded,
        accentColor: p.textPrimary,
        tintBg: p.surfaceElevated,
        tintBorder: p.border,
        isCreateCard: true,
        onTap: () => _createOrEditAssistant(),
      ),
    );
    return cards;
  }

  Widget _buildTodayTab(AiCopilotPalette p) {
    final facts = _briefFacts;
    final visibleDupGroups = (facts?.duplicateBillGroups ?? const [])
        .where((g) => !_dismissedBillDupKeys.contains((g['groupKey'] ?? '').toString()))
        .toList(growable: false);
    final cards = _buildAssistantCards(p);

    return RefreshIndicator(
      onRefresh: _reloadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _buildHeroCard(p),
          const SizedBox(height: 16),
          Text(
            'Trợ lý của bạn',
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
              final tileHeight = tileWidth < 165 ? 176.0 : 164.0;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: tileHeight,
                ),
                itemBuilder: (context, idx) =>
                    _AssistantCard(data: cards[idx], palette: p),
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
                    child: const Text('Hoàn tác'),
                  ),
                ],
              ),
            ),
          ],
          if (visibleDupGroups.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final group in visibleDupGroups)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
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
                    Icon(Icons.warning_amber_rounded, color: p.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Có ${(group['items'] as List).length} dòng "${group['name']}" nghi trùng.',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openDuplicateBillGroup(group),
                      child: const Text('Xem & xử lý'),
                    ),
                  ],
                ),
              ),
          ],
          if (facts != null && facts.overdueBills.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Hóa đơn quá hạn',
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
              'Hóa đơn sắp tới',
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
              'Báo cáo đã lưu',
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

  String _displayAgentChipLabel(AiAgentConfig a) {
    if (a.agentId == 'master_copilot') return 'Trợ lý chung';
    return a.name;
  }

  Widget _buildChatTab(AiCopilotPalette p) {
    final agentsToShow = _agents.isNotEmpty
        ? _agents
        : AiCopilotRuntime.fallbackDefaultAgents();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Row(
            children: [
              for (final a in agentsToShow) ...[
                AiCopilotPillChip(
                  label: _displayAgentChipLabel(a),
                  icon: aiAgentIconData(a.iconKey),
                  selected: a.agentId == _activeAgentId,
                  onTap: () => _selectAgent(a.agentId),
                ),
                const SizedBox(width: 8),
              ],
              AiCopilotPillChip(
                label: 'Cuộc trò chuyện mới',
                icon: Icons.add_comment_outlined,
                onTap: _startNewChat,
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
                          message:
                              'Hỏi nhanh về chi tiêu, ví, ngân sách hoặc mục tiêu.',
                          buttonLabel: 'Xem chi tiêu hôm nay',
                          accentColor: p.info,
                          padding: 4,
                          onPressed: () =>
                              _sendChat('Hôm nay còn tiêu được bao nhiêu?'),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final q in const [
                              'Chào bạn',
                              'Tháng này tiêu nhiều nhất gì?',
                              'Hóa đơn sắp đến hạn?',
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
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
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
                            if (m.citations.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: m.citations
                                    .map(
                                      (c) => AiCopilotPillChip(
                                        label: c.label,
                                        onTap: () => _openCitationTx(c.txId),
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
                                AiCopilotOrchestrator.fallbackHeadlineForReason(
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
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatCtrl,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendChat(),
                    decoration: const InputDecoration(
                      hintText: 'Nhập câu hỏi...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : () => _sendChat(),
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ),
        ),
      ],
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
  final bool isCreateCard;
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
    this.isCreateCard = false,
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
      color: data.isCreateCard ? palette.surface : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(palette.smallCardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.smallCardRadius),
        onTap: data.onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(palette.smallCardRadius),
            border: Border.all(
              color: data.isCreateCard ? palette.border : data.tintBorder,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (data.badgeColor ?? palette.warning)
                            .withOpacity(palette.isDark ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        data.badgeText!,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: data.badgeColor ?? palette.warning,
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

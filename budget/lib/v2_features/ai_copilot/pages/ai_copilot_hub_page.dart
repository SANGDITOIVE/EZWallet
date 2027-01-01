import 'package:budget/database/tables.dart';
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
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_profile_and_schedule_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_selective_summary_view.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_page.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:flutter/material.dart';

/// Main 4-tab hub for the official `ai-copilot` feature_module plugin:
/// - Tab 0: Tổng quan (Daily Brief, anomaly banner, saved reports)
/// - Tab 1: Hỏi đáp (Multi-agent Q&A with clickable `txId` citations)
/// - Tab 2: Kiểm toán (6-category audit & Wallet balance reconciliation)
/// - Tab 3: Tối ưu (Selective filtered summary & savings optimization)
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    if (widget.initialAgentId != null && widget.initialAgentId!.isNotEmpty) {
      _activeAgentId = widget.initialAgentId!;
    }
    _brief = DailyBriefService.loadCachedBrief();
    AiCopilotRuntime.instance.dataRevision.addListener(_reloadData);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initLoad());
  }

  @override
  void dispose() {
    AiCopilotRuntime.instance.dataRevision.removeListener(_reloadData);
    _tabController.dispose();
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
      });
    } catch (_) {}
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
      final reply = await AiCopilotOrchestrator(db: database).answerQuestion(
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
        setState(() => _messages = [..._messages, assistantMsg]);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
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

  @override
  Widget build(BuildContext context) {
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
              title: const Text('AI Copilot'),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 40,
                      color: p.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Plugin AI Copilot chưa được bật hoặc cài đặt.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: p.textPrimary),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PluginsHubPage(),
                          ),
                        );
                      },
                      child: const Text('Mở Kho Plugin'),
                    ),
                  ],
                ),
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
              'AI Copilot',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Hướng dẫn sử dụng',
                onPressed: () => showPluginUsageGuideSheet(
                  context,
                  pluginId: kAiCopilotPluginId,
                  pluginName: 'AI Copilot — Trợ lý Tài chính',
                ),
                icon: Icon(Icons.menu_book_outlined, color: p.textPrimary),
              ),
              IconButton(
                tooltip: 'Hồ sơ & Lịch trình',
                onPressed: () async {
                  await AiProfileAndScheduleSheet.show(context);
                  await _reloadData();
                },
                icon: Icon(Icons.tune_rounded, color: p.textPrimary),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: p.textPrimary,
              unselectedLabelColor: p.textSecondary,
              indicatorColor: p.accent,
              tabs: const [
                Tab(text: 'Tổng quan'),
                Tab(text: 'Hỏi đáp'),
                Tab(text: 'Kiểm toán'),
                Tab(text: 'Tối ưu'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildOverviewTab(p),
              _buildChatTab(p),
              AiAuditView(
                startInReconciliation: widget.startInReconciliation,
              ),
              const AiSelectiveSummaryView(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOverviewTab(AiCopilotPalette p) {
    final facts = _briefFacts;
    final brief = _brief;
    final pct = (facts?.budgetPercentUsed ?? 0).clamp(0.0, 100.0) / 100.0;
    final statusColor = switch (facts?.statusLevel) {
      'over' => p.expense,
      'warn' => p.warning,
      'ok' => p.income,
      _ => p.textSecondary,
    };

    return RefreshIndicator(
      onRefresh: _reloadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border, width: 0.75),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        brief?.headline.isNotEmpty == true
                            ? brief!.headline
                            : 'Bản tin hôm nay',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _refreshingBrief ? null : _refreshBriefAi,
                      icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                      label: Text(
                        _refreshingBrief ? 'Đang cập nhật' : 'Làm mới AI',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  brief?.advice.isNotEmpty == true
                      ? brief!.advice
                      : (facts?.hasBudget == true
                          ? 'Mức an toàn hôm nay: ${formatAiMoney(facts!.safeDailyAllowance)}'
                          : 'Đặt ngân sách hoặc hạn mức tháng trong Hồ sơ để nhận gợi ý tiêu hằng ngày.'),
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
                if (facts?.hasBudget == true) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Nên tiêu hôm nay: ${formatAiCompactMoney(facts!.safeDailyAllowance)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                      Text(
                        'Còn lại tháng: ${formatAiCompactMoney(facts.budgetRemaining)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: pct,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(999),
                    color: statusColor,
                    backgroundColor: p.border,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_anomalyCount > 0)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _tabController.animateTo(2),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.warning.withOpacity(0.5), width: 0.75),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_user_outlined, color: p.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Phát hiện $_anomalyCount mục bất thường cần kiểm tra (0-token)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: p.textSecondary),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => AiPurchaseSimulatorSheet.show(context),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                  label: const Text('Có nên mua?'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _tabController.animateTo(2),
                  icon: const Icon(Icons.balance_rounded, size: 16),
                  label: const Text('Đối soát ví'),
                ),
              ),
            ],
          ),
          if (facts != null && facts.upcomingBills7Days.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Hóa đơn sắp tới 7 ngày',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            for (final bill in facts.upcomingBills7Days)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: p.border, width: 0.75)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${bill['name']} · ${bill['date']}',
                        style: TextStyle(fontSize: 13, color: p.textPrimary),
                      ),
                    ),
                    Text(
                      formatAiCompactMoney((bill['amount'] as num).toDouble()),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.expense,
                        fontFeatures: kAiTabularNums,
                      ),
                    ),
                  ],
                ),
              ),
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

  Widget _buildChatTab(AiCopilotPalette p) {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              for (final a in _agents) ...[
                ChoiceChip(
                  avatar: Icon(aiAgentIconData(a.iconKey), size: 15),
                  label: Text(a.name),
                  selected: a.agentId == _activeAgentId,
                  onSelected: (_) => _selectAgent(a.agentId),
                ),
                const SizedBox(width: 6),
              ],
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Tạo mới'),
                onPressed: () async {
                  final created = await AiAgentEditorSheet.show(context);
                  if (created != null) {
                    await _reloadData();
                    await _selectAgent(created.agentId);
                  }
                },
              ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Phiên mới'),
                onPressed: _startNewChat,
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 0.75, color: p.border),
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 32,
                          color: p.textSecondary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Hỏi bất cứ điều gì về thu chi, ngân sách, ví, mục tiêu hoặc danh mục cổ phiếu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: p.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final q in const [
                              'Tháng này tôi tiêu nhiều nhất vào gì?',
                              'Hôm nay nên tiêu bao nhiêu?',
                              'Còn hóa đơn nào sắp đến hạn?',
                            ])
                              ActionChip(
                                label: Text(q),
                                onPressed: () => _sendChat(q),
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
                                fontSize: 13,
                                color: isUser ? p.accentFg : p.textPrimary,
                              ),
                            ),
                            for (final b in m.bullets)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '• $b',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                            if (m.citations.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: m.citations
                                    .map(
                                      (c) => ActionChip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(c.label),
                                        onPressed: () => _openCitationTx(c.txId),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            if (!isUser) ...[
                              const SizedBox(height: 6),
                              Text(
                                m.usedAi
                                    ? 'AI · ${m.tokensUsed} token'
                                    : '0-token cục bộ',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: p.textSecondary,
                                  fontFeatures: kAiTabularNums,
                                ),
                              ),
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
                      hintText: 'Nhập câu hỏi tài chính...',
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

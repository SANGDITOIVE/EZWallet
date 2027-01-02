import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_agent_editor_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_bill_duplicate_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_fix_preview_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/home_ai_daily_brief_card.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../plugins/finamap_test_helpers.dart';

Future<FinanceDatabase> _createSeededDb() async {
  final db = FinanceDatabase(NativeDatabase.memory());
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w1'),
          name: 'Tiền mặt',
          colour: const Value('#0075DE'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('food'),
          name: 'Ăn uống',
          colour: const Value('#16A34A'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
        ),
      );
  await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          transactionPk: const Value('tx1'),
          name: 'Lương',
          amount: 10000000,
          note: '',
          categoryFk: 'food',
          walletFk: const Value('w1'),
          dateCreated: Value(DateTime.now()),
          dateTimeModified: const Value(null),
          income: const Value(true),
          paid: const Value(true),
        ),
      );
  return db;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupWindowsSqliteForTests();
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = <String, dynamic>{
      'customCurrencies': <dynamic>[],
      'selectedCurrency': 'vnd',
      'selectedWalletPk': 'w1',
    };
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    AiCopilotRuntime.instance.setTestState(const AiCopilotRuntimeState());
    try {
      await database.close().timeout(const Duration(seconds: 1));
    } catch (_) {}
  });

  Future<void> pumpAsync(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  testWidgets('AiPurchaseSimulatorSheet calculates with "Tính thử" (no jargon)',
      (tester) async {
    database = await _createSeededDb();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AiPurchaseSimulatorSheet())),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Tai nghe');
    await tester.enterText(find.byType(TextField).at(1), '500000');
    expect(find.text('Tính thử'), findsOneWidget);
    expect(find.textContaining('0-token'), findsNothing);
    await tester.tap(find.text('Tính thử'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('An toàn').evaluate().isNotEmpty) break;
    }
    expect(find.text('An toàn'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('HomeAiDailyBriefCard collapses when inactive, shows 3 fixed shortcuts and customizes locally',
      (tester) async {
    database = await _createSeededDb();
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.notInstalled,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HomeAiDailyBriefCard())),
    );
    expect(find.text('Trợ lý'), findsNothing);

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.2.0',
      ),
    );
    await pumpAsync(tester);
    expect(find.text('Trợ lý'), findsOneWidget);
    expect(find.text('Trò chuyện'), findsOneWidget);
    expect(find.text('Dữ liệu'), findsOneWidget);
    expect(find.text('Có nên mua?'), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
    expect(find.textContaining('0-token'), findsNothing);

    // Customize sheet toggles fields locally (no Drive mention)
    await tester.tap(find.byTooltip('Tùy chỉnh thẻ'));
    await pumpAsync(tester);
    expect(find.text('Tùy chỉnh thẻ Trợ lý'), findsOneWidget);
    expect(find.textContaining('Drive'), findsNothing);
    await tester.tap(find.text('Đã chi hôm nay'));
    await pumpAsync(tester);
    await tester.tap(find.text('Áp dụng'));
    await pumpAsync(tester);
    expect(
      AiCopilotSyncPolicy.homeWidgetFields,
      isNot(contains('today_spent')),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  testWidgets('AiCopilotHubPage v1.2: balanced Today grid, numeric badge, single pill + color + history, single Data filter block',
      timeout: const Timeout(Duration(seconds: 30)), (tester) async {
    database = await _createSeededDb();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = AiCopilotStorageRepository(database);
    await repo.saveAgent(
      AiAgentConfig(
        agentId: 'custom_coffee',
        name: 'Soi cà phê',
        description: 'Theo dõi tiền cà phê mỗi tuần.',
        iconKey: 'coffee',
        colorHex: '#0D9488',
        instructions: 'Tập trung vào chi tiêu cà phê.',
        allowedModules: const ['transactions', 'summary'],
        tone: 'concise',
        tokenSaver: true,
        isBuiltIn: false,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    final s = await repo.saveSession(
      AiChatSession(
        sessionId: 'sess_prev_1',
        agentId: 'master_copilot',
        title: 'Hỏi tháng 12/2026',
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    await repo.appendMessage(
      AiChatMessage(
        messageId: 'm_prev_1',
        sessionId: s.sessionId,
        role: 'assistant',
        content: 'Tin nhắn cũ tháng 12.',
        usedAi: true,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('ws_grab'),
            name: 'Grab bike',
            amount: 85000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(DateTime.now()),
            dateTimeModified: const Value(null),
            income: const Value(true),
            paid: const Value(true),
          ),
        );

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(lifecycle: AiCopilotLifecycleState.disabled),
    );
    await tester.pumpWidget(
      const MaterialApp(home: AiCopilotHubPage(showBackButton: false)),
    );
    expect(find.text('Mở Kho Plugin'), findsOneWidget);
    expect(find.text('Trợ lý'), findsOneWidget);

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.2.0',
      ),
    );
    await pumpAsync(tester);

    // 3 tabs: Hôm nay / Trò chuyện / Dữ liệu (no Soát sổ / Tối ưu / Kiểm toán)
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Trò chuyện'), findsOneWidget);
    expect(find.text('Dữ liệu'), findsWidgets);
    expect(find.text('Soát sổ'), findsNothing);
    expect(find.text('Tối ưu'), findsNothing);
    expect(find.text('Kiểm toán'), findsNothing);

    // Badge shows only the number (no "cần xem")
    expect(find.textContaining('cần xem'), findsNothing);
    expect(find.text('1'), findsOneWidget);

    // 2x2 built-in + custom agent + full-width Tạo trợ lý bar
    expect(find.text('Khớp số dư'), findsOneWidget);
    expect(find.text('Có nên mua?'), findsOneWidget);
    expect(find.text('Phân tích chi tiêu'), findsOneWidget);
    expect(find.text('Soi cà phê'), findsOneWidget);
    expect(find.byKey(const Key('today_create_assistant_bar')), findsOneWidget);

    // Tab Trò chuyện: single long pill showing "Chung", new chat button, menu with "+", color dot & ">" history
    await tester.tap(find.text('Trò chuyện'));
    await pumpAsync(tester);
    expect(find.byKey(const Key('chat_agent_selector_pill')), findsOneWidget);
    expect(find.text('Chung'), findsOneWidget);
    expect(find.text('Trợ lý chung'), findsNothing);
    expect(find.text('Tin nhắn cũ tháng 12.'), findsOneWidget);

    // New chat icon clears current messages immediately
    await tester.tap(find.byKey(const Key('chat_new_session_button')));
    await pumpAsync(tester);
    expect(find.text('Tin nhắn cũ tháng 12.'), findsNothing);

    // Capture initial chat canvas color BEFORE picking teal
    final initialBgColor = (tester
            .widget<AnimatedContainer>(find.byKey(const Key('chat_canvas_bg')))
            .decoration as BoxDecoration?)
        ?.color;

    // Open Agents menu -> tap color dot -> pick teal -> verify chat tint & DB persistence
    await tester.tap(find.byKey(const Key('chat_agent_selector_pill')));
    await pumpAsync(tester);
    expect(find.byKey(const Key('agents_menu_create_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('agent_color_toggle_master_copilot')));
    await pumpAsync(tester);
    await tester.tap(find.byKey(const Key('agent_color_pick_master_copilot_0D9488')));
    Color? bgColor;
    for (var attempt = 0; attempt < 5; attempt++) {
      await pumpAsync(tester);
      final chatBgWidget = tester.widget<AnimatedContainer>(
        find.byKey(const Key('chat_canvas_bg')),
      );
      bgColor = (chatBgWidget.decoration as BoxDecoration?)?.color;
      if (bgColor != null && bgColor != initialBgColor) {
        break;
      }
    }
    expect(bgColor, isNotNull);
    expect(bgColor, isNot(equals(initialBgColor)));

    final updatedMaster = await AiCopilotStorageRepository(database)
        .getAgent('master_copilot');
    expect(updatedMaster?.colorHex, '#0D9488');

    // Open session history via ">"
    await tester.tap(find.byKey(const Key('agent_history_btn_master_copilot')));
    await pumpAsync(tester);
    expect(find.byKey(const Key('agent_sessions_new_chat')), findsOneWidget);
    expect(find.text('Hỏi tháng 12/2026'), findsOneWidget);
    await tester.tap(find.text('Hỏi tháng 12/2026'));
    await pumpAsync(tester);
    expect(find.text('Tin nhắn cũ tháng 12.'), findsOneWidget);

    // Open Agents menu -> tap "+" -> create new custom agent
    await tester.tap(find.byKey(const Key('chat_agent_selector_pill')));
    await pumpAsync(tester);
    await tester.tap(find.byKey(const Key('agents_menu_create_button')));
    await pumpAsync(tester);
    expect(find.text('Tạo trợ lý mới'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AiAgentEditorSheet),
        matching: find.byType(TextField),
      ).first,
      'Quản lý sách',
    );
    await tester.ensureVisible(find.text('Lưu trợ lý'));
    await tester.tap(find.text('Lưu trợ lý'));
    await tester.pumpAndSettle();
    await pumpAsync(tester);
    final allAgentsAfter = await AiCopilotStorageRepository(database).listAgents();
    expect(
      allAgentsAfter.map((a) => a.name).toList(),
      contains('Quản lý sách'),
      reason: 'Custom agent must be persisted; sheet still visible: ${find.text('Tạo trợ lý mới').evaluate().isNotEmpty}',
    );
    expect(find.text('Tạo trợ lý mới'), findsNothing);
    expect(find.text('Quản lý sách'), findsOneWidget);
    expect(AiCopilotSyncPolicy.lastActiveAgentId, startsWith('custom_'));

    // Tab Dữ liệu: 1 single filter block opening bottom sheet with days, Trùng lặp, and "Gợi ý rà soát của trợ lý EZ"
    await tester.tap(find.descendant(
      of: find.byType(TabBar),
      matching: find.text('Dữ liệu'),
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      if (find.text('Đổi thành chi').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Khớp số dư'), findsOneWidget);
    expect(find.byKey(const Key('data_single_filter_block')), findsOneWidget);
    expect(find.text('Đổi thành chi'), findsOneWidget);
    expect(find.text('Nghi trùng'), findsNothing);

    await tester.tap(find.byKey(const Key('data_single_filter_block')));
    await tester.pumpAndSettle();
    expect(find.text('30 ngày'), findsOneWidget);
    expect(find.textContaining('Trùng lặp'), findsOneWidget);
    expect(find.text('Gợi ý rà soát của trợ lý EZ'), findsOneWidget);
    expect(find.text('Xem gì trước?'), findsNothing);

    // Dismiss sheet
    await tester.tapAt(const Offset(20, 20));
    await pumpAsync(tester);

    // Usage guide still works
    final guideBtn = find.byTooltip('Hướng dẫn sử dụng');
    expect(guideBtn, findsOneWidget);
    await tester.tap(guideBtn);
    await pumpAsync(tester);
    expect(find.text('Cách sử dụng'), findsOneWidget);
    expect(find.text('Đã hiểu'), findsOneWidget);
    await tester.ensureVisible(find.text('Đã hiểu'));
    await tester.tap(find.text('Đã hiểu'));
    await pumpAsync(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  testWidgets('AiFixPreviewSheet shows Old -> New preview and confirms cleanly',
      (tester) async {
    database = await _createSeededDb();
    const proposal = AiFixProposal(
      proposalId: 'p1',
      actionType: AiFixActionType.flipSign,
      title: 'Đổi thành chi',
      description: '',
      primaryTxPk: 'tx1',
    );
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                result = await AiFixPreviewSheet.show(
                  ctx,
                  db: database,
                  proposal: proposal,
                );
              },
              child: const Text('OpenPreview'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OpenPreview'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Đổi thành chi').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Đổi thành chi'), findsOneWidget);
    expect(find.textContaining('Cũ (Thu'), findsOneWidget);
    expect(find.textContaining('Mới (Chi'), findsOneWidget);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    final execRes = await AiFixProposalExecutor(database).execute(proposal);
    expect(execRes.ok, isTrue);
    final flipped = await database.getTransactionFromPk('tx1');
    expect(flipped.amount, -10000000);
    await execRes.undo!();
    final restored = await database.getTransactionFromPk('tx1');
    expect(restored.amount, 10000000);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await pumpAsync(tester);
  });

  testWidgets('AiBillDuplicateSheet lists both YouTube rows with "Trùng lặp" copy',
      (tester) async {
    database = await _createSeededDb();
    AiBillDuplicateSheetResult? choice;
    final group = <String, dynamic>{
      'groupKey': 'youtube|79000',
      'name': 'YouTube',
      'amount': 79000,
      'items': [
        {
          'txId': 'yt1',
          'name': 'YouTube',
          'walletName': 'Tiền mặt',
          'displayDate': '15/12',
          'amount': 79000,
          'overdue': true,
        },
        {
          'txId': 'yt2',
          'name': 'YouTube',
          'walletName': 'Tiền mặt',
          'displayDate': '18/12',
          'amount': 79000,
          'overdue': false,
        },
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                choice = await AiBillDuplicateSheet.show(
                  ctx,
                  db: database,
                  group: group,
                );
              },
              child: const Text('OpenDup'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OpenDup'));
    await pumpAsync(tester);
    expect(find.textContaining('Trùng lặp hóa đơn'), findsOneWidget);
    expect(find.text('YouTube'), findsNWidgets(2));
    expect(find.textContaining('15/12'), findsOneWidget);
    expect(find.textContaining('18/12'), findsOneWidget);
    expect(find.text('Giữ cả hai'), findsOneWidget);
    await tester.tap(find.text('Giữ cả hai'));
    await pumpAsync(tester);
    expect(choice?.choice, BillDuplicateChoice.keepBoth);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  test('no forbidden jargon or old labels remain in user-facing AI plugin files', () {
    const forbidden = [
      '0-token',
      'Delta Sync',
      'System prompt',
      'tác tử',
      'Nghi trùng',
      'Xem gì trước?',
    ];
    final uiFiles = [
      'lib/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart',
      'lib/v2_features/ai_copilot/widgets/ai_audit_view.dart',
      'lib/v2_features/ai_copilot/widgets/ai_selective_summary_view.dart',
      'lib/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/ai_profile_and_schedule_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/ai_agent_editor_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/ai_bill_duplicate_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/home_ai_daily_brief_card.dart',
      'plugin_samples/ai_copilot/manifest.json',
      'plugin_samples/ai_copilot/default_agents.json',
    ];
    for (final rel in uiFiles) {
      final text = File(rel).readAsStringSync();
      final codeOnly = text
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final word in forbidden) {
        expect(
          codeOnly.contains(word),
          isFalse,
          reason: 'Found forbidden term "$word" in $rel',
        );
      }
    }
  });

  test('all WebP assets (icons, home backgrounds, store art & preview) exist and stay < 60KB', () {
    const assetPaths = [
      'assets/plugins/ai_copilot/audit.webp',
      'assets/plugins/ai_copilot/audit_light.webp',
      'assets/plugins/ai_copilot/reconcile.webp',
      'assets/plugins/ai_copilot/reconcile_light.webp',
      'assets/plugins/ai_copilot/purchase.webp',
      'assets/plugins/ai_copilot/purchase_light.webp',
      'assets/plugins/ai_copilot/spending.webp',
      'assets/plugins/ai_copilot/spending_light.webp',
      'assets/plugins/ai_copilot/create_assistant.webp',
      'assets/plugins/ai_copilot/create_assistant_light.webp',
      'assets/plugins/ai_copilot/empty_wallet.webp',
      'assets/plugins/ai_copilot/empty_wallet_light.webp',
      'assets/plugins/ai_copilot/ledger_clean.webp',
      'assets/plugins/ai_copilot/ledger_clean_light.webp',
      'assets/plugins/ai_copilot/assistant_mark.webp',
      'assets/plugins/ai_copilot/assistant_mark_light.webp',
      'assets/plugins/ai_copilot/home_widget_bg_dark.webp',
      'assets/plugins/ai_copilot/home_widget_bg_light.webp',
      'assets/plugins/art/ai-copilot.webp',
      '../plugins/previews/ai-copilot.webp',
    ];
    for (final p in assetPaths) {
      final f = File(p);
      expect(f.existsSync(), isTrue, reason: 'Missing asset $p');
      final bytes = f.lengthSync();
      expect(bytes, greaterThan(1024), reason: 'Asset $p too small');
      expect(
        bytes,
        lessThan(60 * 1024),
        reason: 'Asset $p exceeds 60KB ($bytes bytes)',
      );
    }
  });

  testWidgets('English locale renders full English UI across Hub & Home card',
      (tester) async {
    appStateSettings['locale'] = 'en';
    addTearDown(() => appStateSettings.remove('locale'));

    database = await _createSeededDb();
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.2.0',
      ),
    );
    final repo = AiCopilotStorageRepository(database);
    for (final a in AiCopilotRuntime.fallbackDefaultAgents()) {
      await repo.saveAgent(a);
    }

    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: HomeAiDailyBriefCard()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Assistant'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Data'), findsOneWidget);
    expect(find.text('Should I buy?'), findsOneWidget);
    expect(find.text('Trợ lý'), findsNothing);
    expect(find.text('Trò chuyện'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(home: AiCopilotHubPage()),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(TabBar), matching: find.text('Today')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(TabBar), matching: find.text('Chat')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(TabBar), matching: find.text('Data')),
      findsOneWidget,
    );
    expect(find.text('Create assistant'), findsOneWidget);
    expect(find.text('Hôm nay'), findsNothing);
    expect(find.text('Tạo trợ lý'), findsNothing);

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Chat')),
    );
    await tester.pumpAndSettle();
    expect(find.text('General'), findsOneWidget);
    expect(find.text('Chung'), findsNothing);

    await tester.tap(find.byKey(const Key('chat_agent_selector_pill')));
    await tester.pumpAndSettle();
    expect(find.text('Assistants'), findsOneWidget);
    expect(find.text('Daily pace'), findsOneWidget);
    expect(find.text('Data & Balance'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Data')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('data_single_filter_block')));
    await tester.pumpAndSettle();
    expect(find.text('Time range'), findsOneWidget);
    expect(find.text('Issue type'), findsOneWidget);
    expect(find.text('EZ Assistant review tips'), findsOneWidget);
    expect(find.text('Khoảng thời gian'), findsNothing);
  });

  test('AiCopilotL10n localizes legacy v1.0.0 built-in names and detects non-VI/EN text',
      () {
    appStateSettings['locale'] = 'en';
    addTearDown(() => appStateSettings.remove('locale'));

    final en = AiCopilotL10n.current;
    expect(en.agentName('master_copilot', 'Trợ lý Tổng EZWallet'), 'General');
    expect(en.agentName('tx_auditor', 'Kiểm toán & Đối soát Sổ'), 'Data & Balance');
    expect(en.agentName('summary_optimizer', 'Tối ưu Thu Chi Tháng/Năm'), 'Spending insights');
    expect(en.agentName('purchase_advisor', 'Cố vấn Quyết định Mua sắm'), 'Should I buy?');
    expect(en.agentName('portfolio_goals_analyst', 'Phân tích Danh mục & Mục tiêu'), 'Portfolio & Goals');
    // Custom agent preserves exact user name in every locale
    expect(en.agentName('custom_123', 'Trợ lý trà sữa'), 'Trợ lý trà sữa');

    appStateSettings['locale'] = 'vi';
    final vi = AiCopilotL10n.current;
    expect(vi.agentName('master_copilot', 'Trợ lý Tổng EZWallet'), 'Chung');
    expect(vi.agentName('custom_123', 'My Coffee Bot'), 'My Coffee Bot');

    // Language detection
    expect(AiCopilotL10n.isLikelyNonViEnLanguage('Tháng này tiêu bao nhiêu?'), isFalse);
    expect(AiCopilotL10n.isLikelyNonViEnLanguage('How much did I spend today?'), isFalse);
    expect(AiCopilotL10n.isLikelyNonViEnLanguage('这个月我花了多少钱？'), isTrue);
    expect(AiCopilotL10n.isLikelyNonViEnLanguage('今月いくら使いましたか？'), isTrue);
    expect(AiCopilotL10n.isLikelyNonViEnLanguage('¿Cuánto gasté este mes?'), isTrue);
    expect(AiCopilotL10n.isLikelyNonViEnLanguage('Bonjour, combien de dépenses?'), isTrue);
  });

  testWidgets('Chat Ask/Turbo toggle persists and Data tab supports inspect + dismiss with Undo',
      timeout: const Timeout(Duration(seconds: 30)), (tester) async {
    appStateSettings['locale'] = 'vi';
    database = await _createSeededDb();
    final now = DateTime.now();
    await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('dup_a'),
            name: 'Highlands',
            amount: -55000,
            note: 'test',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now),
            dateTimeModified: const Value(null),
            income: const Value(false),
            paid: const Value(true),
          ),
        );
    await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('dup_b'),
            name: 'Highlands',
            amount: -55000,
            note: 'test',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now.add(const Duration(minutes: 2))),
            dateTimeModified: const Value(null),
            income: const Value(false),
            paid: const Value(true),
          ),
        );

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.2.0',
      ),
    );
    final repo = AiCopilotStorageRepository(database);
    final session = await repo.saveSession(
      AiChatSession(
        sessionId: 's_lang',
        agentId: 'master_copilot',
        title: 'Test',
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      ),
    );
    await repo.appendMessage(
      AiChatMessage(
        messageId: 'm_zh',
        sessionId: session.sessionId,
        role: 'assistant',
        content: '你好！',
        nonOptimizedLanguage: true,
        usedAi: true,
        createdAt: now.toUtc(),
      ),
    );

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(home: AiCopilotHubPage(initialTab: 1)),
    );
    await pumpAsync(tester);

    // Non-VI/EN footnote appears under nonOptimizedLanguage bubble
    expect(find.textContaining('chưa tối ưu hoàn toàn'), findsOneWidget);

    // Verify Chat input bar order: Blank -> Turbo/Ask circle -> Voice circle -> Send
    final inputDx = tester.getCenter(find.byKey(const Key('chat_input_field'))).dx;
    final modeDx =
        tester.getCenter(find.byKey(const Key('chat_execution_mode_toggle'))).dx;
    final voiceDx = tester.getCenter(find.byKey(const Key('chat_voice_button'))).dx;
    final sendDx = tester.getCenter(find.byKey(const Key('chat_send_button'))).dx;
    expect(inputDx < modeDx, isTrue);
    expect(modeDx < voiceDx, isTrue);
    expect(voiceDx < sendDx, isTrue);

    // Pure circular icon button has no permanent text label; tapping toggles icon + fading note
    expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
    expect(find.text('Hỏi trước'), findsNothing);
    await tester.tap(find.byKey(const Key('chat_execution_mode_toggle')));
    await tester.pump();
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
    expect(find.byKey(const Key('chat_mode_fade_note')), findsOneWidget);
    expect(await repo.getExecutionMode(), AiExecutionMode.turbo);
    // Advance past auto-fade timer so note disappears and no pending timers remain
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat_mode_fade_note')), findsNothing);

    // Switch to Data tab -> verify "Quét & Tìm các vấn đề" button + inspect/dismiss
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Dữ liệu')),
    );
    await pumpAsync(tester);

    expect(find.byKey(const Key('data_scan_find_issues_button')), findsOneWidget);
    expect(find.text('Quét & Tìm các vấn đề'), findsOneWidget);
    expect(find.text('Highlands'), findsOneWidget);
    expect(find.text('2 giao dịch'), findsOneWidget);
    expect(find.text('Xem chi tiết'), findsOneWidget);

    // Tap card opens detail sheet with transaction & ledger buttons
    await tester.tap(find.text('Highlands'));
    await pumpAsync(tester);
    expect(find.text('Mở giao dịch'), findsWidgets);
    expect(find.text('Xem trong sổ'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await pumpAsync(tester);

    // Dismiss via X button -> stays in-place at opacity 0 while dust dissolves,
    // then collapses & persists dismissal with Undo.
    final xFinder = find.byIcon(Icons.close_rounded).first;
    await tester.tap(xFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 460));
    await tester.pump(const Duration(milliseconds: 220));
    await pumpAsync(tester);
    expect(find.text('Highlands'), findsNothing);
    expect(find.text('Hoàn tác'), findsWidgets);
    expect(await repo.listDismissedRawKeys('audit'), isNotEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  testWidgets('Today tab unpaid bills open action sheet and X quick-skip with Undo',
      timeout: const Timeout(Duration(seconds: 30)), (tester) async {
    appStateSettings['locale'] = 'vi';
    database = await _createSeededDb();
    final now = DateTime.now();
    await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('yt_bill_row_1'),
            name: 'YouTube Music',
            amount: -65000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now.add(const Duration(days: 1))),
            dateTimeModified: const Value(null),
            income: const Value(false),
            paid: const Value(false),
          ),
        );

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.2.0',
      ),
    );

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(home: AiCopilotHubPage(initialTab: 0)),
    );
    await pumpAsync(tester);

    final billFinder = find.byKey(const Key('today_bill_yt_bill_row_1'));
    await tester.drag(find.byType(ListView).first, const Offset(0, -450));
    await pumpAsync(tester);
    expect(billFinder, findsOneWidget);

    // Tapping bill opens 4-option action sheet
    await tester.tap(billFinder);
    await pumpAsync(tester);
    expect(find.text('Đánh dấu đã trả'), findsOneWidget);
    expect(find.text('Bỏ qua kỳ này'), findsOneWidget);
    expect(find.text('Mở giao dịch'), findsOneWidget);
    expect(find.text('Xóa giao dịch'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await pumpAsync(tester);

    // X button plays dust-dissolve-then-collapse, skips bill & records Undo
    await tester.tap(find.byKey(const Key('today_bill_skip_yt_bill_row_1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 460));
    await tester.pump(const Duration(milliseconds: 220));
    await pumpAsync(tester);
    expect((await database.getTransactionFromPk('yt_bill_row_1')).skipPaid, isTrue);
    expect(find.text('Hoàn tác'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });
}

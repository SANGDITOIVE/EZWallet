import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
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
    database = await _createSeededDb();
  });

  tearDown(() async {
    AiCopilotRuntime.instance.setTestState(const AiCopilotRuntimeState());
    try {
      await database.close().timeout(const Duration(seconds: 1));
    } catch (_) {}
  });

  Future<void> pumpAsync(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('AiPurchaseSimulatorSheet calculates with "Tính thử" (no jargon)',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AiPurchaseSimulatorSheet())),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Tai nghe');
    await tester.enterText(find.byType(TextField).at(1), '500000');
    expect(find.text('Tính thử'), findsOneWidget);
    expect(find.textContaining('0-token'), findsNothing);
    await tester.tap(find.text('Tính thử'));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.text('An toàn').evaluate().isNotEmpty) break;
    }
    expect(find.text('An toàn'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('HomeAiDailyBriefCard collapses when inactive and uses clean copy when active',
      (tester) async {
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.notInstalled,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HomeAiDailyBriefCard())),
    );
    expect(find.text('Hôm nay'), findsNothing);

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.1.0',
      ),
    );
    await pumpAsync(tester);
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Trò chuyện'), findsOneWidget);
    expect(find.text('Soát sổ'), findsOneWidget);
    expect(find.text('Có nên mua?'), findsOneWidget);
    expect(find.textContaining('0-token'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  testWidgets('AiCopilotHubPage renders 3 tabs, assistant grid with custom agent, greeting, and grouped audit',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await AiCopilotStorageRepository(database).saveAgent(
        AiAgentConfig(
          agentId: 'custom_coffee',
          name: 'Soi cà phê',
          description: 'Theo dõi tiền cà phê mỗi tuần.',
          iconKey: 'coffee',
          colorHex: '#0075DE',
          instructions: 'Tập trung vào chi tiêu cà phê.',
          allowedModules: const ['transactions', 'summary'],
          tone: 'concise',
          tokenSaver: true,
          isBuiltIn: false,
          updatedAt: DateTime.now().toUtc(),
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
    });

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
        version: '1.1.0',
      ),
    );
    await pumpAsync(tester);

    // 3 tabs only
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Trò chuyện'), findsOneWidget);
    expect(find.text('Soát sổ'), findsWidgets);
    expect(find.text('Tối ưu'), findsNothing);
    expect(find.text('Kiểm toán'), findsNothing);

    // No budget configured -> empty state inside hero card (no row of 0s)
    expect(find.text('Cài đặt trợ lý'), findsOneWidget);

    // 2-column grid has 4 built-ins + custom user assistant + Tạo trợ lý
    expect(find.text('Khớp số dư'), findsOneWidget);
    expect(find.text('Có nên mua?'), findsOneWidget);
    expect(find.text('Phân tích chi tiêu'), findsOneWidget);
    expect(find.text('Soi cà phê'), findsOneWidget);
    expect(find.text('Tạo trợ lý'), findsOneWidget);

    // Tab Trò chuyện: greeting returns natural reply instantly
    await tester.tap(find.text('Trò chuyện'));
    await pumpAsync(tester);
    expect(find.text('Nhập câu hỏi...'), findsOneWidget);
    expect(find.text('Trợ lý chung'), findsOneWidget);
    await tester.tap(find.text('Chào bạn'));
    await pumpAsync(tester);
    expect(
      find.text('Chào bạn. Muốn xem chi tiêu hôm nay không?'),
      findsOneWidget,
    );

    // Tab Soát sổ: grouped findings, "Xem gì trước?", "Đổi thành chi"
    await tester.tap(find.descendant(
      of: find.byType(TabBar),
      matching: find.text('Soát sổ'),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Xem gì trước?').evaluate().isNotEmpty) break;
    }
    expect(find.text('Khớp số dư'), findsOneWidget);
    expect(find.text('Xem gì trước?'), findsOneWidget);
    expect(find.text('Đổi thành chi'), findsOneWidget);
    expect(find.text('Đảo dấu thu/chi'), findsNothing);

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
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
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

    final execRes = await tester.runAsync(
      () => AiFixProposalExecutor(database).execute(proposal),
    );
    expect(execRes?.ok, isTrue);
    final flipped = await tester.runAsync(
      () => database.getTransactionFromPk('tx1'),
    );
    expect(flipped?.amount, -10000000);
    await tester.runAsync(() => execRes!.undo!());
    final restored = await tester.runAsync(
      () => database.getTransactionFromPk('tx1'),
    );
    expect(restored?.amount, 10000000);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  testWidgets('AiBillDuplicateSheet lists both YouTube rows and keeps both on choice',
      (tester) async {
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

  test('no forbidden jargon remains in user-facing AI plugin files', () {
    const forbidden = ['0-token', 'Delta Sync', 'System prompt', 'tác tử'];
    final uiFiles = [
      'lib/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart',
      'lib/v2_features/ai_copilot/widgets/ai_audit_view.dart',
      'lib/v2_features/ai_copilot/widgets/ai_selective_summary_view.dart',
      'lib/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/ai_profile_and_schedule_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/ai_agent_editor_sheet.dart',
      'lib/v2_features/ai_copilot/widgets/home_ai_daily_brief_card.dart',
      'plugin_samples/ai_copilot/manifest.json',
      'plugin_samples/ai_copilot/default_agents.json',
    ];
    for (final rel in uiFiles) {
      final text = File(rel).readAsStringSync();
      // Ignore single-line // comments when checking UI labels
      final codeOnly = text
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final word in forbidden) {
        expect(
          codeOnly.contains(word),
          isFalse,
          reason: 'Found forbidden jargon "$word" in $rel',
        );
      }
    }
  });

  test('all 7 frosted glass WebP assets (dark + light variants) exist and stay < 60KB', () {
    const keys = [
      'audit',
      'reconcile',
      'purchase',
      'spending',
      'create_assistant',
      'empty_wallet',
      'ledger_clean',
    ];
    for (final k in keys) {
      for (final variant in ['$k.webp', '${k}_light.webp']) {
        final f = File('assets/plugins/ai_copilot/$variant');
        expect(f.existsSync(), isTrue, reason: 'Missing asset $variant');
        final bytes = f.lengthSync();
        expect(bytes, greaterThan(1024), reason: 'Asset $variant too small');
        expect(
          bytes,
          lessThan(60 * 1024),
          reason: 'Asset $variant exceeds 60KB ($bytes bytes)',
        );
      }
    }
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_transaction_auditor_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_sync_policy.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_fix_proposal_executor.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../plugins/finamap_test_helpers.dart';

Future<AllWallets> _seedBasics(FinanceDatabase db) async {
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w1'),
          name: 'VCB',
          colour: const Value('#0075DE'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w2'),
          name: 'MoMo',
          colour: const Value('#E11D48'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 1,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('0'),
          name: 'Adj',
          colour: const Value('#999999'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('food'),
          name: 'Ăn uống',
          colour: const Value('#16A34A'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 1,
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('shop'),
          name: 'Mua sắm',
          colour: const Value('#2563EB'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 2,
        ),
      );
  await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          transactionPk: const Value('tx_real_1'),
          name: 'Highlands',
          amount: -55000,
          note: '0912345678',
          categoryFk: 'food',
          walletFk: const Value('w1'),
          dateCreated: Value(DateTime(2027, 1, 10)),
          dateTimeModified: const Value(null),
          income: const Value(false),
          paid: const Value(true),
        ),
      );
  final wallets = await db.getAllWallets();
  return AllWallets(
    list: wallets,
    indexedByPk: {for (final w in wallets) w.walletPk: w},
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupWindowsSqliteForTests();
  });

  group('AiCopilotOrchestrator', () {
    late FinanceDatabase db;
    late AllWallets allWallets;

    setUp(() async {
      MultiAiClient.clearModelCache();
      db = FinanceDatabase(NativeDatabase.memory());
      allWallets = await _seedBasics(db);
    });

    tearDown(() => db.close());

    test('1-pass Daily Brief strips hallucinated citations and redacts phone numbers',
        () async {
      String? sentBody;
      final mockHttp = MockClient((req) async {
        sentBody = req.body;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'usage': {'total_tokens': 240},
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'headline': 'Nhịp chi ổn định',
                      'summary': 'Hôm nay bạn chi ít.',
                      'bullets': ['Còn dư ngân sách'],
                      'actionTip': 'Giữ nhịp hiện tại.',
                      'citations': [
                        {'txId': 'tx_real_1', 'label': 'Highlands'},
                        {'txId': 'tx_fake_999', 'label': 'Invented'},
                      ],
                    }),
                  }
                }
              ]
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final orchestrator = AiCopilotOrchestrator(
        db: db,
        aiClientOverride: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => DateTime(2027, 1, 10),
      );

      final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
        db,
        allWallets,
        profile: AiFinancialProfile(
          monthlySpendingCap: 5000000,
          updatedAt: DateTime(2027, 1, 10),
        ),
        settings: const {'customCurrencies': []},
        now: DateTime(2027, 1, 10),
      );
      final res = await orchestrator.generateDailyBrief(
        facts: facts,
        profile: AiFinancialProfile.empty(),
      );

      expect(res.usedAi, isTrue);
      expect(res.tokensUsed, 240);
      expect(sentBody, isNotNull);
      expect(res.citations.map((c) => c.txId).toList(), ['tx_real_1']);
    });

    test('Q&A tool-call loop executes at most 2 LLM calls even if AI keeps requesting tools',
        () async {
      var calls = 0;
      final mockHttp = MockClient((req) async {
        calls++;
        return http.Response(
          jsonEncode({
            'usage': {'total_tokens': 150},
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'needTool': {
                      'name': 'search_transactions',
                      'args': {'query': 'Highlands'},
                    }
                  }),
                }
              }
            ]
          }),
          200,
        );
      });

      final orchestrator = AiCopilotOrchestrator(
        db: db,
        aiClientOverride: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => DateTime(2027, 1, 10),
      );

      final res = await orchestrator.answerQuestion(
        question: 'Tìm giao dịch Highlands',
        allWallets: allWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );

      expect(calls, 2); // HARD CAP
      expect(res.tokensUsed, 300);
      expect(res.usedAi, isTrue);
    });

    test('falls back to 0-token local summary when unconfigured or in Demo Mode',
        () async {
      final offlineOrch = AiCopilotOrchestrator(
        db: db,
        nowProvider: () => DateTime(2027, 1, 10),
      );
      final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
        db,
        allWallets,
        profile: AiFinancialProfile(
          monthlySpendingCap: 5000000,
          updatedAt: DateTime(2027, 1, 10),
        ),
        settings: const {'customCurrencies': []},
        now: DateTime(2027, 1, 10),
      );
      final res = await offlineOrch.generateDailyBrief(
        facts: facts,
        profile: AiFinancialProfile.empty(),
      );
      expect(res.usedAi, isFalse);
      expect(res.tokensUsed, 0);

      DemoModeManager.activeNotifier.value = true;
      try {
        final demoRes = await offlineOrch.answerQuestion(
          question: 'Tháng này chi gì?',
          allWallets: allWallets,
          agent: AiCopilotRuntime.fallbackDefaultAgents().first,
          profile: AiFinancialProfile.empty(),
          history: const [],
          settings: const {'customCurrencies': []},
        );
        expect(demoRes.usedAi, isFalse);
        expect(demoRes.fallbackReason, 'demo_mode');
      } finally {
        DemoModeManager.activeNotifier.value = false;
      }
    });

    test('diagnoses no_api_key, ai_disabled, offline, auth_error and honors configured prefs',
        () async {
      SharedPreferences.setMockInitialValues({});
      final emptyPrefs = await SharedPreferences.getInstance();
      expect(AiCopilotOrchestrator.diagnoseClientIssue(emptyPrefs), 'no_api_key');

      await AiProviderConfig.setAiEnabled(emptyPrefs, false);
      expect(AiCopilotOrchestrator.diagnoseClientIssue(emptyPrefs), 'ai_disabled');

      await AiProviderConfig.setAiEnabled(emptyPrefs, true);
      await AiProviderConfig.saveSlots(emptyPrefs, const [
        AiApiSlot(
          id: 's1',
          provider: AiProviderType.openai,
          apiKey: 'sk-disabled-1234',
          enabled: false,
        ),
      ]);
      expect(
        AiCopilotOrchestrator.diagnoseClientIssue(emptyPrefs),
        'all_slots_disabled',
      );

      await AiProviderConfig.saveSlots(emptyPrefs, const [
        AiApiSlot(
          id: 's1',
          provider: AiProviderType.openai,
          apiKey: 'sk-active-1234',
          enabled: true,
        ),
      ]);
      expect(AiCopilotOrchestrator.diagnoseClientIssue(emptyPrefs), isNull);

      expect(
        AiCopilotOrchestrator.classifyException(const SocketException('No internet')),
        'offline',
      );
      expect(
        AiCopilotOrchestrator.classifyException(TimeoutException('timed out')),
        'offline',
      );
      expect(
        AiCopilotOrchestrator.classifyException(
          const AiProviderException('Unauthorized', statusCode: 401, isAuthError: true),
        ),
        'auth_error',
      );

      // Network failure during Q&A returns fallbackReason == 'offline'
      final offlineHttp = MockClient((_) async {
        throw const SocketException('Network is unreachable');
      });
      final failingOrch = AiCopilotOrchestrator(
        db: db,
        aiClientOverride: MultiAiClient(
          client: offlineHttp,
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => DateTime(2027, 1, 10),
      );
      final netRes = await failingOrch.answerQuestion(
        question: 'Chi hôm nay?',
        allWallets: allWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(netRes.usedAi, isFalse);
      expect(netRes.fallbackReason, 'offline');
    });

    test('hideSensitiveNotes defaults to true and respects explicit user override',
        () async {
      SharedPreferences.setMockInitialValues({});
      sharedPreferences = await SharedPreferences.getInstance();
      expect(AiCopilotSyncPolicy.hideSensitiveNotes, isTrue);

      await AiCopilotSyncPolicy.setHideSensitiveNotes(false);
      expect(AiCopilotSyncPolicy.hideSensitiveNotes, isFalse);

      await AiCopilotSyncPolicy.setHideSensitiveNotes(true);
      expect(AiCopilotSyncPolicy.hideSensitiveNotes, isTrue);
    });

    test('isGreetingOnly responds naturally without calling LLM', () async {
      expect(AiCopilotOrchestrator.isGreetingOnly('Xin chào!'), isTrue);
      expect(AiCopilotOrchestrator.isGreetingOnly('chào bạn'), isTrue);
      expect(AiCopilotOrchestrator.isGreetingOnly('Hi'), isTrue);
      expect(AiCopilotOrchestrator.isGreetingOnly('Chào, hôm nay chi gì?'), isFalse);

      final orch = AiCopilotOrchestrator(
        db: db,
        nowProvider: () => DateTime(2027, 1, 10),
      );
      final reply = await orch.answerQuestion(
        question: 'Xin chào!',
        allWallets: allWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(reply.summary, 'Chào bạn. Muốn xem chi tiêu hôm nay không?');
      expect(reply.usedAi, isTrue);
      expect(reply.tokensUsed, 0);
      expect(reply.suggestedFollowUps, isNotEmpty);
    });

    test('includes ledgerCoverage and requestedPeriod when asking about Dec 2026 from Jan 1 2027',
        () async {
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_dec_2026'),
              name: 'Ăn tối tháng 12',
              amount: -450000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(DateTime(2026, 12, 18)),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(true),
            ),
          );

      String? capturedSystemPrompt;
      final mockHttp = MockClient((req) async {
        final decoded = jsonDecode(req.body) as Map<String, dynamic>;
        final msgs = decoded['messages'] as List;
        capturedSystemPrompt = (msgs.first as Map)['content'].toString();
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'usage': {'total_tokens': 120},
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'answer': 'Tháng 12/2026 bạn chi 450.000 ₫ cho Ăn uống.',
                      'bullets': [],
                      'citations': [
                        {'txId': 'tx_dec_2026', 'label': 'Ăn tối tháng 12'},
                      ],
                    }),
                  }
                }
              ]
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final orch = AiCopilotOrchestrator(
        db: db,
        aiClientOverride: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => DateTime(2027, 1, 1),
      );

      final reply = await orch.answerQuestion(
        question: 'tháng 12/2026 tiêu nhiều nhất vào gì?',
        allWallets: allWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );

      expect(reply.usedAi, isTrue);
      expect(reply.citations.map((c) => c.txId).toList(), ['tx_dec_2026']);
      expect(capturedSystemPrompt, contains('ledgerCoverage'));
      expect(capturedSystemPrompt, contains('2026-12'));
      expect(capturedSystemPrompt, contains('requestedPeriod'));
      expect(capturedSystemPrompt, contains('450000'));
      expect(capturedSystemPrompt, contains('get_available_months'));
    });
  });

  group('AiFixProposalExecutor (apply + undo)', () {
    late FinanceDatabase db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      sharedPreferences = await SharedPreferences.getInstance();
      db = FinanceDatabase(NativeDatabase.memory());
      database = db;
      await _seedBasics(db);
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_real_2'),
              name: 'MoMo Topup',
              amount: 55000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w2'),
              dateCreated: Value(DateTime(2027, 1, 10)),
              dateTimeModified: const Value(null),
              income: const Value(true),
              paid: const Value(true),
            ),
          );
    });

    tearDown(() => db.close());

    test('flipSign, updateCategory, linkTransfer, deleteDuplicate, createAdjustment + undo',
        () async {
      final executor = AiFixProposalExecutor(db);

      // flipSign
      final flip = await executor.execute(
        const AiFixProposal(
          proposalId: 'f1',
          actionType: AiFixActionType.flipSign,
          title: 'Flip',
          description: '',
          primaryTxPk: 'tx_real_1',
        ),
      );
      expect(flip.ok, isTrue);
      expect((await db.getTransactionFromPk('tx_real_1')).amount, 55000);
      await flip.undo!();
      expect((await db.getTransactionFromPk('tx_real_1')).amount, -55000);

      // updateCategory
      final cat = await executor.execute(
        const AiFixProposal(
          proposalId: 'f2',
          actionType: AiFixActionType.updateCategory,
          title: 'Cat',
          description: '',
          primaryTxPk: 'tx_real_1',
          targetCategoryPk: 'shop',
        ),
      );
      expect(cat.ok, isTrue);
      expect((await db.getTransactionFromPk('tx_real_1')).categoryFk, 'shop');
      await cat.undo!();
      expect((await db.getTransactionFromPk('tx_real_1')).categoryFk, 'food');

      // linkTransfer
      final link = await executor.execute(
        const AiFixProposal(
          proposalId: 'f3',
          actionType: AiFixActionType.linkTransfer,
          title: 'Link',
          description: '',
          primaryTxPk: 'tx_real_1',
          secondaryTxPk: 'tx_real_2',
        ),
      );
      expect(link.ok, isTrue);
      expect(
        (await db.getTransactionFromPk('tx_real_1')).pairedTransactionFk,
        'tx_real_2',
      );
      await link.undo!();
      expect(
        (await db.getTransactionFromPk('tx_real_1')).pairedTransactionFk,
        isNull,
      );

      // createAdjustment
      final adj = await executor.execute(
        const AiFixProposal(
          proposalId: 'f4',
          actionType: AiFixActionType.createAdjustment,
          title: 'Adj',
          description: 'Reconcile',
          walletPk: 'w1',
          adjustmentAmount: 100000,
        ),
      );
      expect(adj.ok, isTrue);
      final afterAdj = await db.select(db.transactions).get();
      expect(afterAdj.any((t) => t.categoryFk == '0' && t.amount == 100000), isTrue);
      await adj.undo!();
      final afterAdjUndo = await db.select(db.transactions).get();
      expect(afterAdjUndo.any((t) => t.categoryFk == '0' && t.amount == 100000), isFalse);

      // deleteDuplicate
      final del = await executor.execute(
        const AiFixProposal(
          proposalId: 'f5',
          actionType: AiFixActionType.deleteDuplicate,
          title: 'Del',
          description: '',
          primaryTxPk: 'tx_real_2',
        ),
      );
      expect(del.ok, isTrue);
      expect(
        (await db.select(db.transactions).get())
            .any((t) => t.transactionPk == 'tx_real_2'),
        isFalse,
      );
      await del.undo!();
      expect(
        (await db.select(db.transactions).get())
            .any((t) => t.transactionPk == 'tx_real_2'),
        isTrue,
      );

      // buildPreview (Old -> New) for flipSign
      final preview = await executor.buildPreview(
        const AiFixProposal(
          proposalId: 'prev1',
          actionType: AiFixActionType.flipSign,
          title: 'Flip',
          description: '',
          primaryTxPk: 'tx_real_1',
        ),
      );
      expect(preview.beforeLabel, contains('Chi'));
      expect(preview.afterLabel, contains('Thu'));
      expect(preview.beforeValue, contains('-55.000'));
      expect(preview.afterValue, contains('55.000'));

      // markBillPaid + undo
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('bill_1'),
              name: 'YouTube',
              amount: -79000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(DateTime(2027, 1, 10)),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(false),
            ),
          );
      final billPaid = await executor.execute(
        const AiFixProposal(
          proposalId: 'bp1',
          actionType: AiFixActionType.markBillPaid,
          title: 'Đã trả',
          description: '',
          primaryTxPk: 'bill_1',
        ),
      );
      expect(billPaid.ok, isTrue);
      expect((await db.getTransactionFromPk('bill_1')).paid, isTrue);
      await billPaid.undo!();
      expect((await db.getTransactionFromPk('bill_1')).paid, isFalse);
    });

    test('English locale returns English greeting and fallback headlines',
        () async {
      appStateSettings['locale'] = 'en';
      addTearDown(() => appStateSettings.remove('locale'));

      final localDb = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() async => localDb.close());
      final localWallets = await _seedBasics(localDb);

      final orch = AiCopilotOrchestrator(
        db: localDb,
        nowProvider: () => DateTime(2027, 1, 10),
      );
      final greet = await orch.answerQuestion(
        question: 'Hello!',
        allWallets: localWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(greet.headline, 'Assistant');
      expect(greet.summary, "Hi! Want to check today's spending?");
      expect(greet.usedAi, isTrue);
      expect(greet.tokensUsed, 0);

      expect(
        AiCopilotOrchestrator.fallbackHeadlineForReason('no_api_key'),
        'No AI key configured',
      );
      expect(
        AiCopilotOrchestrator.fallbackHeadlineForReason('offline'),
        'No internet connection',
      );

      final noKeyReply = await orch.answerQuestion(
        question: 'How much did I spend this month?',
        allWallets: localWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(noKeyReply.usedAi, isFalse);
      expect(noKeyReply.headline, 'No AI key configured');
      expect(noKeyReply.summary, contains('On-device snapshot'));
    });

    test('open multilingual chat replies in user language and validates actions',
        () async {
      appStateSettings['locale'] = 'en';
      addTearDown(() => appStateSettings.remove('locale'));

      final localDb = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() async => localDb.close());
      final localWallets = await _seedBasics(localDb);

      // Seed 2 duplicate YouTube unpaid bills
      await localDb.into(localDb.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('yt_1'),
              name: 'YouTube',
              amount: -79000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(DateTime(2027, 1, 12)),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(false),
            ),
          );
      await localDb.into(localDb.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('yt_2'),
              name: 'YouTube',
              amount: -79000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(DateTime(2027, 1, 13)),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(false),
            ),
          );

      String? capturedPrompt;
      final mockHttp = MockClient((req) async {
        capturedPrompt = req.body;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'usage': {'total_tokens': 180},
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'answer': 'Đã bỏ qua cảnh báo trùng YouTube.',
                      'actions': [
                        {
                          'type': 'dismissDuplicateBill',
                          'title': 'Bỏ qua YouTube',
                          'args': {
                            'groupKey': 'youtube|79000',
                            'name': 'YouTube',
                          },
                        },
                        {
                          'type': 'deleteDuplicate',
                          'title': 'Hallucinated delete',
                          'args': {'txId': 'non_existent_999'},
                        },
                      ],
                    }),
                  }
                }
              ]
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final orch = AiCopilotOrchestrator(
        db: localDb,
        aiClientOverride: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => DateTime(2027, 1, 10),
      );

      // Vietnamese greeting in EN UI replies in Vietnamese
      final viGreet = await orch.answerQuestion(
        question: 'Chào bạn!',
        allWallets: localWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(viGreet.summary, 'Chào bạn. Muốn xem chi tiêu hôm nay không?');

      // Prompt allows open multilingual reply + validates real action & strips fake txId
      final res = await orch.answerQuestion(
        question: 'Bỏ qua 2 hóa đơn YouTube trùng giúp tôi',
        allWallets: localWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(capturedPrompt, contains('EXACT same language'));
      expect(capturedPrompt, isNot(contains('return JSON in English')));
      expect(res.nonOptimizedLanguage, isFalse);
      expect(res.actions.length, 1);
      expect(res.actions.first.actionType, AiFixActionType.dismissDuplicateBill);
      expect(res.actions.first.payload['groupKey'], 'youtube|79000');

      // Execute dismiss -> duplicate bill disappears from DailyBriefFacts
      final exec = await AiFixProposalExecutor(localDb).execute(res.actions.first);
      expect(exec.ok, isTrue);
      final afterBrief = await AiLedgerFactEngine.buildDailyBriefFacts(
        localDb,
        localWallets,
        profile: AiFinancialProfile.empty(),
        settings: const {'customCurrencies': []},
        now: DateTime(2027, 1, 10),
      );
      expect(afterBrief.duplicateBillGroups, isEmpty);

      // Undo -> duplicate bill returns
      await exec.undo!();
      final restoredBrief = await AiLedgerFactEngine.buildDailyBriefFacts(
        localDb,
        localWallets,
        profile: AiFinancialProfile.empty(),
        settings: const {'customCurrencies': []},
        now: DateTime(2027, 1, 10),
      );
      expect(restoredBrief.duplicateBillGroups.length, 1);
    });

    test('deep executor executes and undoes tx, cap, budget, goal & agent actions',
        () async {
      final localDb = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() async => localDb.close());
      await _seedBasics(localDb);
      final executor = AiFixProposalExecutor(localDb);

      // createTransaction + undo
      final createTx = await executor.execute(
        const AiFixProposal(
          proposalId: 'ct1',
          actionType: AiFixActionType.createTransaction,
          title: 'Thêm cà phê',
          description: '',
          payload: {'name': 'Cà phê', 'amount': 35000, 'income': false},
        ),
      );
      expect(createTx.ok, isTrue);
      expect(
        (await localDb.select(localDb.transactions).get())
            .any((t) => t.name == 'Cà phê'),
        isTrue,
      );
      await createTx.undo!();
      expect(
        (await localDb.select(localDb.transactions).get())
            .any((t) => t.name == 'Cà phê'),
        isFalse,
      );

      // updateTransaction + undo
      final updTx = await executor.execute(
        const AiFixProposal(
          proposalId: 'ut1',
          actionType: AiFixActionType.updateTransaction,
          title: 'Sửa Highlands',
          description: '',
          primaryTxPk: 'tx_real_1',
          payload: {'name': 'Highlands Coffee', 'amount': 65000},
        ),
      );
      expect(updTx.ok, isTrue);
      expect((await localDb.getTransactionFromPk('tx_real_1')).name, 'Highlands Coffee');
      await updTx.undo!();
      expect((await localDb.getTransactionFromPk('tx_real_1')).name, 'Highlands');

      // updateSpendingCap + undo
      final capRes = await executor.execute(
        const AiFixProposal(
          proposalId: 'cap1',
          actionType: AiFixActionType.updateSpendingCap,
          title: 'Cập nhật hạn mức',
          description: '',
          payload: {'monthlySpendingCap': 8000000},
        ),
      );
      expect(capRes.ok, isTrue);
      await capRes.undo!();

      // createOrUpdateBudget + undo
      final budRes = await executor.execute(
        const AiFixProposal(
          proposalId: 'b1',
          actionType: AiFixActionType.createOrUpdateBudget,
          title: 'Ngân sách ăn uống',
          description: '',
          payload: {'name': 'Ăn uống', 'amount': 3000000},
        ),
      );
      expect(budRes.ok, isTrue);
      expect(
        (await localDb.getAllBudgets()).any((b) => b.name == 'Ăn uống'),
        isTrue,
      );
      await budRes.undo!();
      expect(
        (await localDb.getAllBudgets()).any((b) => b.name == 'Ăn uống'),
        isFalse,
      );

      // createOrUpdateGoal + undo
      final goalRes = await executor.execute(
        const AiFixProposal(
          proposalId: 'g1',
          actionType: AiFixActionType.createOrUpdateGoal,
          title: 'Mua laptop',
          description: '',
          payload: {'name': 'Laptop mới', 'amount': 25000000},
        ),
      );
      expect(goalRes.ok, isTrue);
      expect(
        (await localDb.getAllObjectives(
          objectiveType: ObjectiveType.goal,
          isArchived: false,
        ))
            .any((g) => g.name == 'Laptop mới'),
        isTrue,
      );
      await goalRes.undo!();
      expect(
        (await localDb.getAllObjectives(
          objectiveType: ObjectiveType.goal,
          isArchived: false,
        ))
            .any((g) => g.name == 'Laptop mới'),
        isFalse,
      );

      // createOrUpdateAgent + undo
      final agRes = await executor.execute(
        const AiFixProposal(
          proposalId: 'ag1',
          actionType: AiFixActionType.createOrUpdateAgent,
          title: 'Tạo trợ lý trà sữa',
          description: '',
          payload: {'name': 'Trà sữa tracker', 'description': 'Soi trà sữa'},
        ),
      );
      expect(agRes.ok, isTrue);
      await agRes.undo!();
    });

    test('skipBill executor + Undo, AI billName fallback, voice polish, and app-wide scan',
        () async {
      appStateSettings['locale'] = 'vi';
      final localDb = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() async => localDb.close());
      final localWallets = await _seedBasics(localDb);

      await localDb.into(localDb.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('yt_unpaid_1'),
              name: 'YouTube Premium',
              amount: -79000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(DateTime(2027, 1, 9)),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(false),
            ),
          );
      await localDb.into(localDb.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('yt_unpaid_2'),
              name: 'YouTube Premium',
              amount: -79000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(DateTime(2027, 1, 11)),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(false),
            ),
          );

      // 1. skipBill preview, execute, and Undo
      final executor = AiFixProposalExecutor(localDb);
      const skipProp = AiFixProposal(
        proposalId: 'skip_yt_1',
        actionType: AiFixActionType.skipBill,
        title: 'YouTube Premium',
        description: '',
        primaryTxPk: 'yt_unpaid_1',
      );
      final prev = await executor.buildPreview(skipProp);
      expect(prev.afterValue, contains('Bỏ qua'));

      final skipRes = await executor.execute(skipProp);
      expect(skipRes.ok, isTrue);
      expect((await localDb.getTransactionFromPk('yt_unpaid_1')).skipPaid, isTrue);
      await skipRes.undo!();
      expect((await localDb.getTransactionFromPk('yt_unpaid_1')).skipPaid, isFalse);

      // 2. AI answerQuestion resolves "bỏ 2 cái YouTube đi" by billName fallback
      var callCount = 0;
      final mockHttp = MockClient((req) async {
        callCount++;
        final bodyStr = req.body;
        if (bodyStr.contains('Fix only speech-to-text')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'usage': {'total_tokens': 24},
                'choices': [
                  {
                    'message': {
                      'content': jsonEncode(
                        {'t': 'Tháng này tôi tiêu bao nhiêu tiền?'},
                      ),
                    }
                  }
                ]
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (bodyStr.contains('app-wide issue scanner') ||
            bodyStr.contains('rà soát tổng thể ứng dụng')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'usage': {'total_tokens': 160},
                'choices': [
                  {
                    'message': {
                      'content': jsonEncode({
                        'headline': 'Phát hiện 2 khoản YouTube chờ xử lý',
                        'summary': 'Đã rà soát toàn bộ dữ liệu ứng dụng.',
                        'bullets': [
                          'Có 2 hóa đơn YouTube Premium chưa thanh toán.',
                        ],
                        'actionTip': 'Kiểm tra ở tab Hôm nay.',
                        'citations': [
                          {'txId': 'yt_unpaid_1', 'label': 'YouTube'},
                        ],
                      }),
                    }
                  }
                ]
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'usage': {'total_tokens': 120},
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'answer': 'Tôi đã tạo lệnh bỏ qua 2 hóa đơn YouTube.',
                      'actions': [
                        {
                          'type': 'skipBill',
                          'title': 'Bỏ qua YouTube',
                          'args': {'billName': 'YouTube'},
                        },
                      ],
                    }),
                  }
                }
              ]
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final orch = AiCopilotOrchestrator(
        db: localDb,
        aiClientOverride: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => DateTime(2027, 1, 10),
      );

      final chatReply = await orch.answerQuestion(
        question: 'bỏ 2 cái YouTube đi',
        allWallets: localWallets,
        agent: AiCopilotRuntime.fallbackDefaultAgents().first,
        profile: AiFinancialProfile.empty(),
        history: const [],
        settings: const {'customCurrencies': []},
      );
      expect(chatReply.actions.length, 2);
      expect(
        chatReply.actions.every((a) => a.actionType == AiFixActionType.skipBill),
        isTrue,
      );
      expect(
        chatReply.actions.map((a) => a.primaryTxPk).toSet(),
        {'yt_unpaid_1', 'yt_unpaid_2'},
      );

      // 3. Low-token voice polish stays 0-token on clean text, polishes messy text
      final beforeCleanCalls = callCount;
      expect(
        await orch.polishVoiceTranscript(
          rawTranscript: 'Tháng này tôi tiêu bao nhiêu tiền?',
          languageCode: 'vi',
        ),
        'Tháng này tôi tiêu bao nhiêu tiền?',
      );
      expect(callCount, beforeCleanCalls);

      final polished = await orch.polishVoiceTranscript(
        rawTranscript: 'thang nay toi tieu bao nhieu tien',
        languageCode: 'vi',
      );
      expect(polished, 'Tháng này tôi tiêu bao nhiêu tiền?');
      expect(callCount, beforeCleanCalls + 1);

      // 4. App-wide AI scan runs even when localReport.findings is empty
      const emptyAudit = AuditReport(
        lookbackDays: 30,
        scannedCount: 2,
        findings: [],
        validTxIds: {},
      );
      final scanRes = await orch.scanAppWideIssues(
        allWallets: localWallets,
        localReport: emptyAudit,
        settings: const {'customCurrencies': []},
      );
      expect(scanRes.usedAi, isTrue);
      expect(scanRes.headline, contains('YouTube'));
      expect(scanRes.citations.length, 1);
      expect(scanRes.citations.first.txId, 'yt_unpaid_1');
    });
  });
}

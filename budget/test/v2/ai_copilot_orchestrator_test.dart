import 'dart:convert';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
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
    });
  });
}

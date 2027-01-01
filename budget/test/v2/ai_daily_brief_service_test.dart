import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../plugins/finamap_test_helpers.dart';

Future<AllWallets> _seed(FinanceDatabase db, {required bool pluginActive}) async {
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
  if (pluginActive) {
    await db.into(db.installedPlugins).insert(
          InstalledPluginsCompanion.insert(
            pluginId: kAiCopilotPluginId,
            name: 'AI Copilot',
            activeVersion: '1.0.0',
            enabled: const Value(true),
            activeVerified: const Value(true),
            isOfficialSigned: const Value(true),
            installState: const Value('active'),
            manifestJson: jsonEncode({
              'id': kAiCopilotPluginId,
              'name': 'AI Copilot',
              'version': '1.0.0',
              'kind': 'feature_module',
              'entry': 'module.json',
              'description': '',
              'author': 'EZWallet',
              'permissions': ['storage.own', 'theme.read', 'ai.invoke'],
              'networkDomains': [],
            }),
            packageSha256: 'abc',
            installedAt: Value(DateTime(2027, 1, 1)),
            updatedAt: Value(DateTime(2027, 1, 1)),
          ),
        );
    await AiCopilotStorageRepository(db).saveProfile(
      AiFinancialProfile(
        monthlySpendingCap: 6000000,
        updatedAt: DateTime(2027, 1, 1),
      ),
    );
  }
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

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MultiAiClient.clearModelCache();
  });

  test('returns inactive widget data and skips refresh when plugin is not installed',
      () async {
    final db = FinanceDatabase(NativeDatabase.memory());
    try {
      final prefs = await SharedPreferences.getInstance();
      final aw = await _seed(db, pluginActive: false);
      final w = await DailyBriefService.buildWidgetAiBriefData(
        db,
        aw,
        prefs: prefs,
        now: DateTime(2027, 1, 10),
      );
      expect(w.pluginActive, isFalse);

      final refreshed = await DailyBriefService.refreshNumericOnly(
        db,
        aw,
        prefs: prefs,
        now: DateTime(2027, 1, 10),
        scheduleWidget: false,
      );
      expect(refreshed, isNull);
    } finally {
      await db.close();
    }
  });

  test('dedupes AI call per slot and preserves same-day AI narrative on numeric refresh',
      () async {
    final db = FinanceDatabase(NativeDatabase.memory());
    try {
      final prefs = await SharedPreferences.getInstance();
      final aw = await _seed(db, pluginActive: true);
      final now = DateTime(2027, 1, 11, 8, 0);

      var aiCalls = 0;
      final orch = AiCopilotOrchestrator(
        db: db,
        prefs: prefs,
        aiClientOverride: MultiAiClient(
          client: MockClient((_) async {
            aiCalls++;
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'usage': {'total_tokens': 111},
                  'choices': [
                    {
                      'message': {
                        'content': jsonEncode({
                          'headline': 'Sáng tiết kiệm',
                          'summary': 'Bạn đang tiêu rất gọn.',
                          'bullets': [],
                          'actionTip': 'Giữ mức dưới 280k hôm nay.',
                        }),
                      }
                    }
                  ]
                }),
              ),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
          slots: const [
            AiApiSlot(
              id: 's1',
              provider: AiProviderType.openai,
              apiKey: 'sk-test-123456',
            ),
          ],
        ),
        nowProvider: () => now,
      );

      final first = await DailyBriefService.refreshFullBrief(
        db,
        aw,
        slot: 'morning',
        prefs: prefs,
        orchestratorOverride: orch,
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(first?.usedAi, isTrue);
      expect(first?.headline, 'Sáng tiết kiệm');
      expect(aiCalls, 1);

      // Second call same slot without forceAi must dedupe
      final second = await DailyBriefService.refreshFullBrief(
        db,
        aw,
        slot: 'morning',
        prefs: prefs,
        orchestratorOverride: orch,
        settings: const {'customCurrencies': []},
        now: now,
      );
      expect(second?.headline, 'Sáng tiết kiệm');
      expect(aiCalls, 1);

      // Add a transaction and run 0-token numeric refresh -> keeps AI narrative while updating todaySpent
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_today'),
              name: 'Cà phê',
              amount: -50000,
              note: '',
              categoryFk: 'food',
              walletFk: const Value('w1'),
              dateCreated: Value(now),
              dateTimeModified: const Value(null),
              income: const Value(false),
              paid: const Value(true),
            ),
          );
      final numeric = await DailyBriefService.refreshNumericOnly(
        db,
        aw,
        prefs: prefs,
        settings: const {'customCurrencies': []},
        now: now,
        scheduleWidget: false,
      );
      expect(numeric?.headline, 'Sáng tiết kiệm');
      expect(numeric?.usedAi, isTrue);
      expect(numeric?.todaySpent, 50000);
      expect(aiCalls, 1);
    } finally {
      await db.close();
    }
  });
}

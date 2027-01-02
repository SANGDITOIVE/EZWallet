import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/features/settings/pages/mcp_connect_page.dart';
import 'package:budget/v2_core/voice/voice_intent_router.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:budget/v2_features/cashflow/cashflow_event_repository.dart';
import 'package:budget/v2_features/cashflow/cashflow_forecast_engine.dart';
import 'package:budget/v2_features/cashflow/device_calendar_bridge.dart';
import 'package:budget/v2_features/cashflow/elastic_vault_engine.dart';
import 'package:budget/v2_features/mcp/mcp_settings_repository.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/services/plugin_js_bridge.dart';
import 'package:budget/v2_features/plugins/services/plugin_ledger_read_service.dart';
import 'package:budget/v2_features/tax/tax_tag_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../plugins/finamap_test_helpers.dart';

Future<void> _seedBaseLedger(FinanceDatabase db) async {
  final now = DateTime(2027, 1, 2, 10, 0);
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w1'),
          name: 'Main',
          colour: const Value('#000000'),
          iconName: const Value('wallet'),
          dateCreated: Value(now),
          dateTimeModified: Value(now),
          order: 0,
          currency: const Value('vnd'),
          currencyFormat: const Value(''),
          decimals: const Value(0),
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('c1'),
          name: 'Work',
          colour: const Value('#22C55E'),
          iconName: const Value('work'),
          dateCreated: Value(now),
          dateTimeModified: Value(now),
          order: 0,
          income: const Value(false),
        ),
      );
}

void main() {
  setUpAll(setupWindowsSqliteForTests);

  group('Step 1: PluginJsBridge haptics & calendar intent', () {
    test('ui.haptic works without extra permissions and sanitizes type', () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final calls = <String>[];

      final bridge = PluginJsBridge(
        pluginId: 'demo-plugin',
        version: '1.0.0',
        isOfficialSigned: false,
        permissions: const ['storage.own'],
        db: db,
        themeContextProvider: () => const {},
        onHaptic: calls.add,
      );

      final res1 = jsonDecode(
        await bridge.handleRawMessage(
          jsonEncode({'id': '1', 'method': 'ui.haptic', 'params': {'type': 'success'}}),
        ),
      ) as Map<String, dynamic>;
      expect(res1['ok'], isTrue);
      expect(calls, ['success']);

      final res2 = jsonDecode(
        await bridge.handleRawMessage(
          jsonEncode({'id': '2', 'method': 'ui.haptic', 'params': {'type': 'unknown_kind'}}),
        ),
      ) as Map<String, dynamic>;
      expect(res2['ok'], isTrue);
      expect(calls, ['success', 'tap']);
    });

    test('ui.addCalendarEvent requires official signature', () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      bool opened = false;

      final unsignedBridge = PluginJsBridge(
        pluginId: 'unsigned-plugin',
        version: '1.0.0',
        isOfficialSigned: false,
        permissions: const ['storage.own'],
        db: db,
        themeContextProvider: () => const {},
        onAddCalendarEvent: (_) async {
          opened = true;
          return true;
        },
      );
      final denied = jsonDecode(
        await unsignedBridge.handleRawMessage(
          jsonEncode({'id': '1', 'method': 'ui.addCalendarEvent', 'params': {'title': 'Tax'}}),
        ),
      ) as Map<String, dynamic>;
      expect(denied['ok'], isFalse);
      expect((denied['error'] as Map)['code'], 'PERMISSION_DENIED');
      expect(opened, isFalse);

      final signedBridge = PluginJsBridge(
        pluginId: 'vn-salary-tax-calc',
        version: '1.1.0',
        isOfficialSigned: true,
        permissions: const ['storage.own'],
        db: db,
        themeContextProvider: () => const {},
        onAddCalendarEvent: (_) async {
          opened = true;
          return true;
        },
      );
      final allowed = jsonDecode(
        await signedBridge.handleRawMessage(
          jsonEncode({'id': '2', 'method': 'ui.addCalendarEvent', 'params': {'title': 'Tax Q1'}}),
        ),
      ) as Map<String, dynamic>;
      expect(allowed['ok'], isTrue);
      expect((allowed['result'] as Map)['opened'], isTrue);
      expect(opened, isTrue);
    });
  });

  group('Step 2: McpConfigBuilder & Remote MCP', () {
    test('builds valid JSON config for all 4 supported clients', () {
      for (final target in McpClientTarget.values) {
        final raw = McpConfigBuilder.buildConfigJson(target);
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final servers = decoded['mcpServers'] as Map<String, dynamic>;
        final ez = servers['ezwallet'] as Map<String, dynamic>;
        expect(ez['command'], 'node');
        expect(ez['args'], isA<List>().having((l) => l.isNotEmpty, 'non-empty', isTrue));
      }
    });

    test('normalizes remote MCP URLs, derives endpoints, builds remote JSON', () {
      expect(
        normalizeRemoteMcpUrl('ezwallet-mcp.example.workers.dev'),
        'https://ezwallet-mcp.example.workers.dev/mcp',
      );
      expect(
        normalizeRemoteMcpUrl('https://ezwallet-mcp.example.workers.dev/'),
        'https://ezwallet-mcp.example.workers.dev/mcp',
      );
      expect(
        normalizeRemoteMcpUrl('http://localhost:8787'),
        'http://localhost:8787/mcp',
      );
      expect(normalizeRemoteMcpUrl('ftp://invalid'), '');
      expect(
        deriveHealthUrl('https://ezwallet-mcp.example.workers.dev/mcp'),
        'https://ezwallet-mcp.example.workers.dev/health',
      );
      expect(
        deriveConnectUrl('https://ezwallet-mcp.example.workers.dev/mcp'),
        'https://ezwallet-mcp.example.workers.dev/connect',
      );

      final remoteJson = jsonDecode(
        McpConfigBuilder.buildRemoteConfigJson(kDefaultRemoteMcpUrl),
      ) as Map<String, dynamic>;
      expect(
        ((remoteJson['mcpServers'] as Map)['ezwallet'] as Map)['url'],
        kDefaultRemoteMcpUrl,
      );
    });

    test('McpSettingsRepository persists custom URL and syncs via plugin_storage', () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = McpSettingsRepository(db);

      expect(await repo.getRemoteUrl(), kDefaultRemoteMcpUrl);
      expect(await repo.getCustomRemoteUrl(), isNull);

      final saved = await repo.setCustomRemoteUrl('my-worker.example.workers.dev');
      expect(saved, 'https://my-worker.example.workers.dev/mcp');
      expect(await repo.getRemoteUrl(), 'https://my-worker.example.workers.dev/mcp');

      final ops = await db.select(db.syncChangelog).get();
      final mcpOps = ops
          .where((o) =>
              o.entityType == 'plugin_storage' &&
              o.entityId.contains(kMcpCoreStorageId))
          .toList();
      expect(mcpOps, isNotEmpty);

      final snap = LedgerSnapshot.empty(now: DateTime(2027, 1, 2)).applyOps(
        mcpOps
            .map((o) => DeltaOp(
                  opId: o.opId,
                  deviceId: o.deviceId,
                  entityType: o.entityType,
                  entityId: o.entityId,
                  opType: o.opType,
                  payload: Map<String, dynamic>.from(jsonDecode(o.payloadJson) as Map),
                  hlcTimestamp: o.hlcTimestamp,
                ))
            .toList(),
      );
      final rec = snap.entities.values.first;
      expect(rec.deleted, isFalse);
      expect(rec.data['plugin_id'], kMcpCoreStorageId);
      expect(rec.data['storage_key'], kMcpRemoteUrlKey);
      expect(rec.data['value_json'], 'https://my-worker.example.workers.dev/mcp');

      // Round-trip into a fresh DB
      final db2 = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db2.close);
      final repo2 = McpSettingsRepository(db2);
      await repo2.setCustomRemoteUrl(rec.data['value_json'] as String);
      expect(await repo2.getRemoteUrl(), 'https://my-worker.example.workers.dev/mcp');

      // Reset to default removes custom override
      final resetUrl = await repo.setCustomRemoteUrl('');
      expect(resetUrl, kDefaultRemoteMcpUrl);
      expect(await repo.getCustomRemoteUrl(), isNull);
    });
  });

  group('Step 3: Cash Flow Forecast, ICS round-trip & Drive sync', () {
    test('computes 30/60/90d balance projection and detects deficit', () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedBaseLedger(db);

      final now = DateTime(2027, 1, 2);
      // Opening balance: +10,000,000
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('t_open'),
              name: 'Opening',
              amount: 10000000,
              note: '',
              categoryFk: 'c1',
              dateCreated: Value(now.subtract(const Duration(days: 5))),
              income: const Value(true),
              walletFk: const Value('w1'),
              paid: const Value(true),
              skipPaid: const Value(false),
              createdAnotherFutureTransaction: const Value(false),
            ),
          );
      // Recurring monthly rent: -6,000,000
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('t_rent'),
              name: 'Rent',
              amount: -6000000,
              note: '',
              categoryFk: 'c1',
              dateCreated: Value(now.add(const Duration(days: 5))),
              income: const Value(false),
              walletFk: const Value('w1'),
              paid: const Value(false),
              skipPaid: const Value(false),
              type: const Value(TransactionSpecialType.subscription),
              reoccurrence: const Value(BudgetReoccurence.monthly),
              periodLength: const Value(1),
              createdAnotherFutureTransaction: const Value(false),
            ),
          );
      // Custom big event in 20 days: -7,000,000
      final repo = CashFlowEventRepository(db);
      await repo.saveEvent(
        id: 'trip_1',
        title: 'Tet Trip',
        amountMinor: 7000000,
        isIncome: false,
        date: now.add(const Duration(days: 20)),
      );

      final r30 = await CashFlowForecastEngine.computeForecast(
        db,
        horizonDays: 30,
        now: now,
      );
      expect(r30.startingBalance, 10000000);
      expect(r30.totalOutflow, 13000000);
      expect(r30.endingBalance, -3000000);
      expect(r30.hasDeficit, isTrue);
      expect(r30.firstDeficitDate, now.add(const Duration(days: 20)));

      // Sync changelog emitted for custom event
      final ops = await db.select(db.syncChangelog).get();
      expect(
        ops.any((o) =>
            o.entityType == 'plugin_storage' &&
            o.entityId.contains(kCashFlowCoreStorageId)),
        isTrue,
      );

      // Snapshot round-trip into a fresh DB
      final deltaOps = ops
          .where((o) => o.entityId.contains(kCashFlowCoreStorageId))
          .map((o) => DeltaOp(
                opId: o.opId,
                deviceId: o.deviceId,
                entityType: o.entityType,
                entityId: o.entityId,
                opType: o.opType,
                payload: Map<String, dynamic>.from(jsonDecode(o.payloadJson) as Map),
                hlcTimestamp: o.hlcTimestamp,
              ))
          .toList();
      final snap = LedgerSnapshot.empty(now: now).applyOps(deltaOps);
      final rec = snap.entities.values.first;
      expect(rec.deleted, isFalse);
      expect(rec.data['plugin_id'], kCashFlowCoreStorageId);
      expect(rec.data['storage_key'], 'ev:trip_1');

      final db2 = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db2.close);
      await CashFlowEventRepository(db2).upsertRaw(
        CashFlowCustomEvent.fromJson(
          jsonDecode(rec.data['value_json'] as String) as Map<String, dynamic>,
        ),
      );
      final restored = await CashFlowEventRepository(db2).listEvents();
      expect(restored.length, 1);
      expect(restored.first.title, 'Tet Trip');
      expect(restored.first.amountMinor, 7000000);
    });

    test('ICS build and parse round-trip preserves title, date, description', () {
      final ics = DeviceCalendarBridge.buildIcsContent([
        CashFlowCalendarExportItem(
          uid: 'ev1',
          title: 'Thuế TNCN Q1',
          start: DateTime(2027, 4, 30),
          description: 'Hạn nộp, nhớ kiểm tra; trước 17h',
        ),
      ]);
      expect(ics, contains('BEGIN:VCALENDAR'));
      final parsed = DeviceCalendarBridge.parseIcsEvents(ics);
      expect(parsed.length, 1);
      expect(parsed.first.title, 'Thuế TNCN Q1');
      expect(parsed.first.date, DateTime(2027, 4, 30));
      expect(parsed.first.description, 'Hạn nộp, nhớ kiểm tra; trước 17h');
    });
  });

  group('Step 4: ElasticVaultEngine', () {
    test('shifts percentages across Lean / Baseline / Surplus summing to 100%', () {
      final lean = ElasticVaultEngine.buildPlanFromStats(
        payoutVnd: 12000000,
        avgMonthlyIncome: 20000000,
      );
      expect(lean.regime, IncomeRegime.lean);
      expect(lean.allocations.fold<int>(0, (s, a) => s + a.percent), 100);
      expect(
        lean.allocations.firstWhere((a) => a.key == 'essential').percent,
        greaterThan(55),
      );

      final base = ElasticVaultEngine.buildPlanFromStats(
        payoutVnd: 20000000,
        avgMonthlyIncome: 20000000,
      );
      expect(base.regime, IncomeRegime.baseline);
      expect(base.allocations.fold<int>(0, (s, a) => s + a.percent), 100);

      final surplus = ElasticVaultEngine.buildPlanFromStats(
        payoutVnd: 30000000,
        avgMonthlyIncome: 20000000,
      );
      expect(surplus.regime, IncomeRegime.surplus);
      expect(surplus.allocations.fold<int>(0, (s, a) => s + a.percent), 100);
      expect(
        surplus.allocations.firstWhere((a) => a.key == 'essential').percent,
        lessThan(55),
      );
    });
  });

  group('Step 5: Tax tagging & PluginLedgerReadService', () {
    test('persists tax tags with sync changelog and surfaces them in plugin API', () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedBaseLedger(db);

      final q1Date = DateTime(2027, 2, 10);
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              transactionPk: const Value('tx_tax_1'),
              name: 'Laptop Freelance',
              amount: -20000000,
              note: '',
              categoryFk: 'c1',
              dateCreated: Value(q1Date),
              income: const Value(false),
              walletFk: const Value('w1'),
              paid: const Value(true),
              skipPaid: const Value(false),
              createdAnotherFutureTransaction: const Value(false),
            ),
          );

      final taxRepo = TaxTagRepository(db);
      await taxRepo.setTag('tx_tax_1', TaxTagKind.businessExpense);

      final ops = await db.select(db.syncChangelog).get();
      expect(
        ops.any((o) =>
            o.entityType == 'plugin_storage' &&
            o.entityId.contains(kTaxCoreStorageId)),
        isTrue,
      );

      final readSvc = PluginLedgerReadService(db);
      final qRes = await readSvc.queryTransactions(limit: 10);
      final items = qRes['items'] as List;
      expect(items.first['taxTag'], 'business_expense');

      final sumQ1 = await readSvc.getTaxSummary(year: 2027, quarter: 1);
      expect(sumQ1['totalBusiness'], 20000000);
      expect(sumQ1['count'], 1);

      final sumQ2 = await readSvc.getTaxSummary(year: 2027, quarter: 2);
      expect(sumQ2['count'], 0);
    });
  });

  group('Step 5 & 6: VoiceIntentRouter Phase 2 & PluginCatalogMeta', () {
    test('routes Phase 2 VI/EN voice commands without breaking Phase 1', () {
      expect(
        VoiceIntentRouter.route('xem dòng tiền 60 ngày').kind,
        VoiceIntentKind.cashFlowForecast,
      );
      expect(
        VoiceIntentRouter.route('cash flow forecast 90 days').kind,
        VoiceIntentKind.cashFlowForecast,
      );
      expect(
        VoiceIntentRouter.route('chia thu nhập quỹ linh hoạt').kind,
        VoiceIntentKind.elasticJar,
      );
      expect(
        VoiceIntentRouter.route('split income flexible vault').kind,
        VoiceIntentKind.elasticJar,
      );
      expect(
        VoiceIntentRouter.route('tổng khấu trừ thuế năm nay').kind,
        VoiceIntentKind.taxTag,
      );
      expect(
        VoiceIntentRouter.route('show tax deduction summary').kind,
        VoiceIntentKind.taxTag,
      );
      // Phase 1 regression
      expect(
        VoiceIntentRouter.route('unmute alerts at Phúc Long').kind,
        VoiceIntentKind.finamapUnmutePlace,
      );
      expect(
        VoiceIntentRouter.route('ăn phở 45k sáng nay').kind,
        VoiceIntentKind.transaction,
      );
    });

    test('every visible official plugin has VI/EN guides and preview URL', () {
      const visibleOfficialIds = [
        'ai-copilot',
        'fina-map',
        'split-bill-group',
        'elastic-income-jars',
        'impulse-buy-blocker',
        'vehicle-utility-tracker',
        'compound-fire-planner',
        'loan-installment-lab',
        'vn-salary-tax-calc',
        'financial-health-wrapped',
        'gold-savings-vault',
        'crypto-price-tracker',
        'icon-pack-classic-color',
        'icon-pack-material-symbols',
        'icon-pack-pro-3d',
        'icon-pack-festive-fun',
        'font-pack-dm-sans',
        'font-pack-metropolis',
        'font-pack-roboto-condensed',
        'decor-ginger-cat',
      ];
      for (final id in visibleOfficialIds) {
        final viGuide = PluginCatalogMeta.guideFor(id, pluginName: id, isVi: true);
        final enGuide = PluginCatalogMeta.guideFor(id, pluginName: id, isVi: false);
        expect(viGuide.intro.trim(), isNotEmpty, reason: 'Missing VI guide for $id');
        expect(enGuide.intro.trim(), isNotEmpty, reason: 'Missing EN guide for $id');
        expect(PluginCatalogMeta.previewImageUrlOf(id), isNotNull,
            reason: 'Missing preview URL for $id');
      }
    });
  });
}

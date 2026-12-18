import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_data/sync/drive_sync_gateway.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Phase 7 — Flutter mcp_inbox Consumer, Fault Safety & Catalog Sync', () {
    test(
        'Consumes pending & direct MCP payloads, moves to mcp_processed ONLY after changelog upload, syncs 2 devices without duplicates, and avoids redundant catalog ops',
        () async {
      final dbPhone = FinanceDatabase(NativeDatabase.memory());
      final dbDesktop = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await dbPhone.close();
        await dbDesktop.close();
      });

      final gateway = InMemoryDriveSyncGateway();
      final clockPhone =
          HlcClock(deviceId: 'phone_a', nowMs: () => 1765900000000);
      final clockDesktop =
          HlcClock(deviceId: 'web_b', nowMs: () => 1765900005000);

      // Seed custom wallet, category & budget on Phone
      await dbPhone.into(dbPhone.wallets).insert(
            WalletsCompanion.insert(
              walletPk: const Value('bidv'),
              name: 'BIDV',
              order: 0,
              currency: const Value('vnd'),
              decimals: const Value(0),
            ),
          );
      await dbPhone.into(dbPhone.categories).insert(
            CategoriesCompanion.insert(
              categoryPk: const Value('food'),
              name: 'Ăn uống',
              order: 0,
            ),
          );
      await dbPhone.into(dbPhone.budgets).insert(
            BudgetsCompanion.insert(
              budgetPk: const Value('b_dec'),
              name: 'Ngân sách Tháng 12',
              amount: 2000000.0,
              startDate: DateTime.utc(2026, 12, 1),
              endDate: DateTime.utc(2026, 12, 31),
              periodLength: 31,
              order: 0,
              categoryFks: const Value(['food']),
            ),
          );

      final storePhone =
          DriftLocalDeltaStore(dbPhone, clock: clockPhone, deviceId: 'phone_a');
      final storeDesktop = DriftLocalDeltaStore(
        dbDesktop,
        clock: clockDesktop,
        deviceId: 'web_b',
      );
      final enginePhone = DeltaSyncEngine(
        gateway: gateway,
        localStore: storePhone,
        clock: clockPhone,
      );
      final engineDesktop = DeltaSyncEngine(
        gateway: gateway,
        localStore: storeDesktop,
        clock: clockDesktop,
      );

      // Initial sync publishes catalog ops once; second no-op sync emits 0 duplicate catalog ops
      final initSync = await enginePhone.syncNow();
      expect(initSync.pushedOps, 3); // wallet + category + budget
      final noopSync = await enginePhone.syncNow();
      expect(noopSync.pushedOps, 0);

      // Seed MCP pending payload & test fault injection on changelog upload
      final mcpPendingPayload = jsonEncode({
        'idempotency_key': 'idem_pho_1',
        'entity_id': 'mcp_idem_pho_1',
        'mode': 'pending',
        'merchant_or_title': 'Phở Bò Viên',
        'amount_minor': 65000,
        'direction': 'expense',
        'wallet_id': 'bidv',
        'category_id': 'food',
        'occurred_at': '2026-12-17T08:00:00.000Z',
        'note': 'MCP: Ăn sáng',
      });
      gateway.seedMcpInboxFile('idem_pho_1.json', mcpPendingPayload);

      // Inject immediate upload failure: file must NOT be marked processed!
      gateway.failUploadAfterCount = 0;
      await enginePhone.syncNow();
      expect(gateway.mcpInboxCount, 1);
      expect(gateway.mcpProcessedCount, 0);

      // Recover network & sync again: unpushed DeltaOp uploads cleanly & file moves once (idempotent)
      gateway.failUploadAfterCount = null;
      final recoverSync = await enginePhone.syncNow();
      expect(recoverSync.mcpInboxConsumed, 1);
      expect(gateway.mcpInboxCount, 0);
      expect(gateway.mcpProcessedCount, 1);

      // Seed duplicate retry AND a direct MCP entry
      gateway.seedMcpInboxFile('idem_pho_1_dup.json', mcpPendingPayload);
      gateway.seedMcpInboxFile(
        'idem_coffee_direct.json',
        jsonEncode({
          'idempotency_key': 'idem_coffee_2',
          'entity_id': 'mcp_idem_coffee_2',
          'mode': 'direct',
          'merchant_or_title': 'Cà phê muối',
          'amount_minor': 45000,
          'direction': 'expense',
          'wallet_id': 'bidv',
          'category_id': 'coffee',
          'occurred_at': '2026-12-17T09:00:00.000Z',
        }),
      );

      final syncWithDirect = await enginePhone.syncNow();
      expect(syncWithDirect.mcpInboxConsumed, 2);

      // Verify exactly 1 pending row (Phở Bò Viên) & 1 confirmed tx (Cà phê muối) on Phone
      final phonePending = await dbPhone.select(dbPhone.pendingTransactions).get();
      final phoneTxs = await dbPhone.select(dbPhone.transactions).get();
      expect(phonePending.length, 1);
      expect(phonePending.single.source, 'mcp');
      expect(phoneTxs.length, 1);
      expect(phoneTxs.single.amount, -45000.0);

      // Approve the pending item on Phone via InboxSwipeController and sync to Desktop
      final swipeCtrl = InboxSwipeController(
        db: dbPhone,
        clock: clockPhone,
        deviceId: 'phone_a',
      );
      await swipeCtrl.refresh();
      await swipeCtrl.approveRight(swipeCtrl.state.items.single);
      await enginePhone.syncNow();

      // Sync onto Desktop and check catalog + 2 exact VND transactions converged
      await engineDesktop.syncNow();
      final deskWallets = await dbDesktop.select(dbDesktop.wallets).get();
      final deskBudgets = await dbDesktop.select(dbDesktop.budgets).get();
      final deskTxs = await dbDesktop.select(dbDesktop.transactions).get();

      expect(deskWallets.any((w) => w.name == 'BIDV'), isTrue);
      expect(deskBudgets.any((b) => b.name == 'Ngân sách Tháng 12'), isTrue);
      expect(deskTxs.length, 2);
      final totalMinor = deskTxs.fold<int>(
        0,
        (sum, tx) => sum + tx.amount.abs().round(),
      );
      expect(totalMinor, 110000);
    });
  });
}

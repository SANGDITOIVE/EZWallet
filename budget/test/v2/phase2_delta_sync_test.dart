import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_data/sync/drive_sync_gateway.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Phase 2 — Delta Sync, LWW Conflict Resolution & Compaction', () {
    test('Phone transaction syncs cleanly to Desktop via Drive gateway', () async {
      final gateway = InMemoryDriveSyncGateway();
      final phoneStore = InMemoryLocalDeltaStore();
      final desktopStore = InMemoryLocalDeltaStore();

      final phoneClock = HlcClock(deviceId: 'phone_a', nowMs: () => 1760000001000);
      final desktopClock = HlcClock(deviceId: 'web_b', nowMs: () => 1760000002000);

      final phoneEngine = DeltaSyncEngine(
        gateway: gateway,
        localStore: phoneStore,
        clock: phoneClock,
      );
      final desktopEngine = DeltaSyncEngine(
        gateway: gateway,
        localStore: desktopStore,
        clock: desktopClock,
      );

      await phoneStore.appendLocalOp(
        DeltaOp(
          opId: 'op_phone_1',
          deviceId: 'phone_a',
          entityType: 'transaction',
          entityId: 'tx_100',
          opType: 'upsert',
          payload: {'title': 'Phở bò', 'amount_minor': 65000},
          hlcTimestamp: phoneClock.tick().serialize(),
        ),
      );

      final pushRes = await phoneEngine.syncNow();
      expect(pushRes.pushedOps, 1);

      final pullRes = await desktopEngine.syncNow();
      expect(pullRes.pulledOps, 1);
      final active = pullRes.snapshot.activeByType('transaction');
      expect(active.length, 1);
      expect(active.first.data['amount_minor'], 65000);
    });

    test('Conflict Test: offline edits & shared delete converge 100% identically',
        () async {
      final gateway = InMemoryDriveSyncGateway();
      final storeA = InMemoryLocalDeltaStore();
      final storeB = InMemoryLocalDeltaStore();

      var nowA = 1760000010000;
      var nowB = 1760000010500;
      final clockA = HlcClock(deviceId: 'dev_a', nowMs: () => nowA);
      final clockB = HlcClock(deviceId: 'dev_b', nowMs: () => nowB);

      final engineA =
          DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
      final engineB =
          DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

      // Initial seed tx_shared synced to both
      await storeA.appendLocalOp(
        DeltaOp(
          opId: 'op_seed_1',
          deviceId: 'dev_a',
          entityType: 'transaction',
          entityId: 'tx_shared',
          opType: 'upsert',
          payload: {'title': 'Grab', 'amount_minor': 40000},
          hlcTimestamp: clockA.tick().serialize(),
        ),
      );
      await engineA.syncNow();
      await engineB.syncNow();

      // Both go offline: A edits tx_a and deletes tx_shared; B edits tx_b and deletes tx_shared
      nowA += 5000;
      nowB += 6000;
      await storeA.appendLocalOp(
        DeltaOp(
          opId: 'op_a_edit',
          deviceId: 'dev_a',
          entityType: 'transaction',
          entityId: 'tx_a',
          opType: 'upsert',
          payload: {'title': 'Cơm trưa', 'amount_minor': 50000},
          hlcTimestamp: clockA.tick().serialize(),
        ),
      );
      await storeA.appendLocalOp(
        DeltaOp(
          opId: 'op_a_del',
          deviceId: 'dev_a',
          entityType: 'transaction',
          entityId: 'tx_shared',
          opType: 'delete',
          payload: const {},
          hlcTimestamp: clockA.tick().serialize(),
        ),
      );

      await storeB.appendLocalOp(
        DeltaOp(
          opId: 'op_b_edit',
          deviceId: 'dev_b',
          entityType: 'transaction',
          entityId: 'tx_b',
          opType: 'upsert',
          payload: {'title': 'Xăng xe', 'amount_minor': 100000},
          hlcTimestamp: clockB.tick().serialize(),
        ),
      );
      await storeB.appendLocalOp(
        DeltaOp(
          opId: 'op_b_del',
          deviceId: 'dev_b',
          entityType: 'transaction',
          entityId: 'tx_shared',
          opType: 'delete',
          payload: const {},
          hlcTimestamp: clockB.tick().serialize(),
        ),
      );

      // Reconnect and sync in round-trip
      await engineA.syncNow();
      await engineB.syncNow();
      final finalA = await engineA.syncNow();
      final finalB = await engineB.syncNow();

      final activeA = finalA.snapshot.activeByType('transaction')
        ..sort((x, y) => x.entityId.compareTo(y.entityId));
      final activeB = finalB.snapshot.activeByType('transaction')
        ..sort((x, y) => x.entityId.compareTo(y.entityId));

      expect(activeA.map((e) => e.entityId).toList(), ['tx_a', 'tx_b']);
      expect(activeB.map((e) => e.entityId).toList(), ['tx_a', 'tx_b']);
    });

    test('Interrupted Sync Test: mid-flight failure never corrupts latest_ledger.json',
        () async {
      final gateway = InMemoryDriveSyncGateway();
      final store = InMemoryLocalDeltaStore();
      final clock = HlcClock(deviceId: 'dev_a', nowMs: () => 1760000020000);
      final engine =
          DeltaSyncEngine(gateway: gateway, localStore: store, clock: clock);

      // Write valid baseline snapshot
      final baseline = LedgerSnapshot.empty().applyOps([
        DeltaOp(
          opId: 'op_base',
          deviceId: 'dev_a',
          entityType: 'transaction',
          entityId: 'tx_base',
          opType: 'upsert',
          payload: {'title': 'Baseline', 'amount_minor': 10000},
          hlcTimestamp: clock.tick().serialize(),
        ),
      ]);
      await gateway.writeAtomicSnapshot(baseline);
      final originalSnapshotRaw = gateway.rawLatestSnapshot;

      // Queue 2 new ops and simulate drop after 1st upload
      await store.appendLocalOp(
        DeltaOp(
          opId: 'op_new_1',
          deviceId: 'dev_a',
          entityType: 'transaction',
          entityId: 'tx_1',
          opType: 'upsert',
          payload: {'amount_minor': 20000},
          hlcTimestamp: clock.tick().serialize(),
        ),
      );
      await store.appendLocalOp(
        DeltaOp(
          opId: 'op_new_2',
          deviceId: 'dev_a',
          entityType: 'transaction',
          entityId: 'tx_2',
          opType: 'upsert',
          payload: {'amount_minor': 30000},
          hlcTimestamp: clock.tick().serialize(),
        ),
      );

      gateway.failUploadAfterCount = 1;
      await expectLater(engine.syncNow(), throwsA(isA<SyncNetworkException>()));
      // Snapshot must remain completely intact
      expect(gateway.rawLatestSnapshot, originalSnapshotRaw);

      // Restore connection & simulate drop during atomic snapshot replace
      gateway.failUploadAfterCount = null;
      gateway.failOnAtomicPromote = true;
      for (var i = 0; i < 52; i++) {
        await gateway.uploadChangelogFile(
          'extra_${i.toString().padLeft(2, '0')}.json',
          '{"op_id":"extra_$i","device_id":"d","entity_type":"transaction","entity_id":"e_$i","op_type":"upsert","payload":{"amount_minor":1000},"hlc_timestamp":"${clock.tick().serialize()}"}',
        );
      }
      await expectLater(engine.syncNow(), throwsA(isA<SyncNetworkException>()));
      expect(gateway.rawLatestSnapshot, originalSnapshotRaw);

      // Now allow atomic promote -> completes cleanly
      gateway.failOnAtomicPromote = false;
      final recovered = await engine.syncNow();
      expect(recovered.compacted, isTrue);
      expect(gateway.changelogCount, 0);
      expect(recovered.snapshot.activeByType('transaction').length, greaterThanOrEqualTo(55));
    });

    test('Compaction Test: 55 changelog files compact cleanly into latest_ledger.json',
        () async {
      final gateway = InMemoryDriveSyncGateway();
      final store = InMemoryLocalDeltaStore();
      final clock = HlcClock(deviceId: 'dev_c', nowMs: () => 1760000030000);
      final engine =
          DeltaSyncEngine(gateway: gateway, localStore: store, clock: clock);

      for (var i = 0; i < 55; i++) {
        await store.appendLocalOp(
          DeltaOp(
            opId: 'op_$i',
            deviceId: 'dev_c',
            entityType: 'transaction',
            entityId: 'tx_$i',
            opType: 'upsert',
            payload: {'amount_minor': 10000 + i},
            hlcTimestamp: clock.tick().serialize(),
          ),
        );
      }

      final res = await engine.syncNow();
      expect(res.pushedOps, 55);
      expect(res.compacted, isTrue);
      // 55 ops are batched into fewer Drive files, so removed file count is 1..55.
      expect(res.compactedFilesRemoved, inInclusiveRange(1, 55));
      expect(gateway.changelogCount, 0);

      final persisted = await gateway.readLatestSnapshot();
      expect(persisted, isNotNull);
      expect(persisted!.activeByType('transaction').length, 55);
    });

    test('MCP Inbox files are consumed and moved to mcp_processed on sync',
        () async {
      final gateway = InMemoryDriveSyncGateway();
      gateway.seedMcpInboxFile(
        'mcp_op_1.json',
        '{"merchant_or_title":"Bún chả","amount_minor":50000}',
      );
      final store = InMemoryLocalDeltaStore();
      final engine = DeltaSyncEngine(
        gateway: gateway,
        localStore: store,
        clock: HlcClock(deviceId: 'dev_m'),
      );

      final res = await engine.syncNow();
      expect(res.mcpInboxConsumed, 1);
      expect(gateway.mcpInboxCount, 0);
      expect(gateway.mcpProcessedCount, 1);
      expect(store.consumedMcpPayloads.length, 1);
    });

    test('End-to-End DriftLocalDeltaStore syncs transactions, rules, undo & survives restart across 2 devices',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      final gateway = InMemoryDriveSyncGateway();

      final clockA = HlcClock(deviceId: 'phone_a', nowMs: () => 1760000100000);
      final clockB = HlcClock(deviceId: 'web_b', nowMs: () => 1760000101000);

      final storeA = DriftLocalDeltaStore(dbA);
      final storeB = DriftLocalDeltaStore(dbB);
      final engineA =
          DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
      final engineB =
          DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

      // Seed pending transaction on Device A
      final t0 = DateTime.utc(2026, 12, 17, 14, 0);
      await dbA.into(dbA.pendingTransactions).insert(
            PendingTransactionsCompanion.insert(
              id: 'p_sync_1',
              source: 'notification',
              rawAppPkg: const Value('com.VCB'),
              merchantOrTitle: 'Highlands Coffee',
              amountMinor: 55000,
              direction: 'expense',
              suggestedWalletId: const Value('wallet_vcb'),
              suggestedCategoryId: const Value('coffee'),
              dedupeHash: 'hash_sync_1',
              occurredAt: t0,
              createdAt: t0,
              sanitizedSnippet: 'GD -55,000 VND tai HIGHLANDS',
            ),
          );

      final controllerA = InboxSwipeController(
        db: dbA,
        clock: clockA,
        deviceId: 'phone_a',
      );
      await controllerA.refresh();
      final undo =
          await controllerA.approveRight(controllerA.state.items.first);

      // Sync Device A -> Drive
      final syncA1 = await engineA.syncNow();
      expect(syncA1.pushedOps, greaterThanOrEqualTo(3));

      // Simulate restart on Device A with a fresh DriftLocalDeltaStore instance
      final restartedStoreA = DriftLocalDeltaStore(dbA);
      final restoredSnap = await restartedStoreA.readLocalSnapshot();
      expect(restoredSnap.activeByType('transaction').length, 1);

      // Sync Drive -> Device B
      await engineB.syncNow();
      final txsB = await dbB.select(dbB.transactions).get();
      final rulesB = await dbB.select(dbB.merchantCategoryRules).get();
      expect(txsB.length, 1);
      expect(txsB.single.amount, -55000.0);
      expect(rulesB.single.normalizedMerchant, 'highlands coffee');

      // Undo on Device A, then sync A -> B and verify deletion propagates cleanly
      await controllerA.undoApprove(undo);
      await engineA.syncNow();
      await engineB.syncNow();
      expect(await dbB.select(dbB.transactions).get(), isEmpty);
      expect(await dbB.select(dbB.merchantCategoryRules).get(), isEmpty);

      await dbA.close();
      await dbB.close();
    });

    test(
        'Cashew CRUD (wallet/category/objective/transaction/batch/delete) records sync_changelog using clientID and syncs across devices',
        () async {
      appStateSettings = {'sharedBudgets': false};
      clientID = 'device_client_alpha';
      expect(resolveV2DeviceId(), 'device_client_alpha');

      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      var mutationNotifications = 0;
      V2ChangelogRecorder.onLocalMutation = () => mutationNotifications++;
      final clockA = HlcClock(
        deviceId: resolveV2DeviceId(),
        nowMs: () => 1760000200000,
      );
      V2ChangelogRecorder.attachClock(clockA);

      try {
        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(
          dbB,
          clock: HlcClock(deviceId: 'device_beta', nowMs: () => 1760000201000),
        );
        expect(storeA.deviceId, 'device_client_alpha');

        await dbA.createOrUpdateWallet(
          TransactionWallet(
            walletPk: 'w_vcb',
            name: 'Vietcombank',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            currency: 'vnd',
            decimals: 0,
          ),
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_food',
            name: 'Ăn uống',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateObjective(
          Objective(
            objectivePk: 'obj_laptop',
            type: ObjectiveType.goal,
            name: 'Mua Laptop',
            amount: 25000000,
            order: 0,
            dateCreated: DateTime.utc(2026, 12, 1),
            income: true,
            pinned: true,
            archived: false,
            walletFk: 'w_vcb',
          ),
        );
        await dbA.createOrUpdateTransaction(
          Transaction(
            transactionPk: 'tx_crud_1',
            name: 'Cơm tấm',
            amount: -45000,
            note: 'Trưa',
            categoryFk: 'cat_food',
            walletFk: 'w_vcb',
            dateCreated: DateTime.utc(2026, 12, 18, 12, 0),
            income: false,
            paid: true,
            skipPaid: false,
          ),
          updateSharedEntry: false,
        );
        await dbA.createBatchTransactionsOnly([
          TransactionsCompanion.insert(
            name: 'Cà phê sáng',
            amount: -35000,
            note: 'Batch import',
            categoryFk: 'cat_food',
            walletFk: const Value('w_vcb'),
            dateCreated: Value(DateTime.utc(2026, 12, 18, 8, 0)),
            income: const Value(false),
            paid: const Value(true),
          ),
        ]);

        final unsyncedBefore = await storeA.getUnsyncedOps();
        expect(
          unsyncedBefore.every((op) => op.deviceId == 'device_client_alpha'),
          isTrue,
        );
        expect(
          unsyncedBefore.map((op) => op.entityType).toSet(),
          containsAll(['wallet', 'category', 'objective', 'transaction']),
        );
        expect(mutationNotifications, greaterThanOrEqualTo(5));

        final engineA = DeltaSyncEngine(
          gateway: gateway,
          localStore: storeA,
          clock: clockA,
        );
        final engineB = DeltaSyncEngine(
          gateway: gateway,
          localStore: storeB,
          clock: HlcClock(deviceId: 'device_beta', nowMs: () => 1760000201000),
        );

        await engineA.syncNow();
        await engineB.syncNow();

        final txsB = await dbB.select(dbB.transactions).get();
        final objsB = await dbB.select(dbB.objectives).get();
        expect(txsB.length, 2);
        expect(objsB.length, 1);
        expect(objsB.single.name, 'Mua Laptop');

        // Delete objective + log tombstone propagates deletion to Device B
        await (dbA.delete(dbA.objectives)
              ..where((o) => o.objectivePk.equals('obj_laptop')))
            .go();
        await dbA.createDeleteLog(DeleteLogType.Objective, 'obj_laptop');
        await engineA.syncNow();
        await engineB.syncNow();
        expect(await dbB.select(dbB.objectives).get(), isEmpty);
      } finally {
        V2ChangelogRecorder.onLocalMutation = null;
        await dbA.close();
        await dbB.close();
      }
    });

    test(
        'Subscriptions keep type, recurrence, paid/skipPaid, endDate across self-sync, 2-device sync, and legacy payloads',
        () async {
      appStateSettings = {'sharedBudgets': false};
      clientID = 'device_sub_alpha';
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      final gateway = InMemoryDriveSyncGateway();
      final clockA = HlcClock(deviceId: 'device_sub_alpha', nowMs: () => 1760000300000);
      final clockB = HlcClock(deviceId: 'device_sub_beta', nowMs: () => 1760000301000);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA = DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB = DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        await dbA.createOrUpdateWallet(
          TransactionWallet(
            walletPk: 'w_sub',
            name: 'Ví chính',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            currency: 'vnd',
            decimals: 0,
          ),
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_sub',
            name: 'Đăng ký',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
          ),
          updateSharedEntry: false,
        );

        final dueDate = DateTime.utc(2027, 1, 15, 9, 0);
        final endDate = DateTime.utc(2027, 12, 15, 9, 0);
        await dbA.createOrUpdateTransaction(
          Transaction(
            transactionPk: 'tx_netflix',
            name: 'Netflix Premium',
            amount: -260000,
            note: 'Gói gia đình',
            categoryFk: 'cat_sub',
            walletFk: 'w_sub',
            dateCreated: dueDate,
            originalDateDue: dueDate,
            endDate: endDate,
            periodLength: 1,
            reoccurrence: BudgetReoccurence.monthly,
            upcomingTransactionNotification: true,
            type: TransactionSpecialType.subscription,
            income: false,
            paid: false,
            skipPaid: false,
            createdAnotherFutureTransaction: false,
          ),
          updateSharedEntry: false,
        );

        // Self-sync on Device A MUST NOT wipe type/reoccurrence/endDate/paid
        await engineA.syncNow();
        final subsA = await dbA.getAllSubscriptions().$2;
        expect(subsA.length, 1);
        expect(subsA.single.transactionPk, 'tx_netflix');
        expect(subsA.single.type, TransactionSpecialType.subscription);
        expect(subsA.single.reoccurrence, BudgetReoccurence.monthly);
        expect(subsA.single.periodLength, 1);
        expect(subsA.single.paid, isFalse);
        expect(subsA.single.skipPaid, isFalse);
        expect(subsA.single.createdAnotherFutureTransaction, isFalse);
        expect(subsA.single.endDate?.toUtc(), endDate);
        expect(subsA.single.originalDateDue?.toUtc(), dueDate);
        expect(subsA.single.upcomingTransactionNotification, isTrue);

        // Sync to Device B MUST preserve every subscription field
        await engineB.syncNow();
        final subsB = await dbB.getAllSubscriptions().$2;
        expect(subsB.length, 1);
        expect(subsB.single.name, 'Netflix Premium');
        expect(subsB.single.type, TransactionSpecialType.subscription);
        expect(subsB.single.reoccurrence, BudgetReoccurence.monthly);
        expect(subsB.single.periodLength, 1);
        expect(subsB.single.paid, isFalse);
        expect(subsB.single.skipPaid, isFalse);
        expect(subsB.single.endDate?.toUtc(), endDate);

        // Legacy remote payload omitting subscription keys MUST preserve local subscription fields
        final legacySnap = LedgerSnapshot(
          version: 1,
          compactedAt: DateTime.utc(2026, 12, 20),
          lastHlc: clockB.tick().serialize(),
          entities: {
            'transaction:tx_netflix': SyncEntityRecord(
              entityType: 'transaction',
              entityId: 'tx_netflix',
              hlcTimestamp: clockB.tick().serialize(),
              opId: 'legacy_op_1',
              deleted: false,
              data: {
                'transaction_pk': 'tx_netflix',
                'name': 'Netflix Premium',
                'amount': -260000.0,
                'amount_minor': 260000,
                'direction': 'expense',
                'income': false,
                'note': 'Gói gia đình (legacy sync)',
                'category_fk': 'cat_sub',
                'wallet_fk': 'w_sub',
                'occurred_at': dueDate.toIso8601String(),
                'date_time_modified': DateTime.utc(2026, 12, 20).toIso8601String(),
                'paid': false,
              },
            ),
          },
        );
        await storeA.applyMergedSnapshot(legacySnap);
        final subsAfterLegacy = await dbA.getAllSubscriptions().$2;
        expect(subsAfterLegacy.length, 1);
        expect(subsAfterLegacy.single.type, TransactionSpecialType.subscription);
        expect(subsAfterLegacy.single.reoccurrence, BudgetReoccurence.monthly);
        expect(subsAfterLegacy.single.periodLength, 1);
        expect(subsAfterLegacy.single.endDate?.toUtc(), endDate);
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });
  });
}

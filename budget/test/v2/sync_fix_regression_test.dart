import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/db/drift_delta_store.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_data/sync/drive_sync_gateway.dart';
import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = {
      'sharedBudgets': false,
      'selectedWalletPk': '0',
    };
    clientID = 'device_primary';
  });

  group('Sync Fix Plan Regressions (Phases 1–3)', () {
    test(
        'Phase 1: walletPayload omits home_page_widget_display; new synced wallets default visible and existing local pins are preserved',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      final clockA =
          HlcClock(deviceId: 'device_primary', nowMs: () => 1767000000000);
      final clockB =
          HlcClock(deviceId: 'device_tablet', nowMs: () => 1767000001000);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        // 1. walletPayload must NOT contain UI pin state.
        final sampleWallet = TransactionWallet(
          walletPk: 'w_bidv',
          name: 'BIDV',
          dateCreated: DateTime.utc(2026, 12, 1),
          order: 0,
          currency: 'vnd',
          decimals: 0,
          homePageWidgetDisplay: const [HomePageWidgetDisplay.WalletSwitcher],
        );
        final payload = V2ChangelogRecorder.walletPayload(sampleWallet);
        expect(payload.containsKey('home_page_widget_display'), isFalse);

        // 2. Device A creates a wallet (insert: true) -> should be visible on both A and B.
        await dbA.createOrUpdateWallet(
          TransactionWallet(
            walletPk: 'temp',
            name: 'Entrade X',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 1,
            currency: 'vnd',
            decimals: 0,
          ),
          insert: true,
        );

        final walletsA = await dbA.select(dbA.wallets).get();
        expect(walletsA.length, 1);
        final walletPk = walletsA.first.walletPk;
        expect(
          walletsA.first.homePageWidgetDisplay,
          equals(defaultWalletHomePageWidgetDisplay),
        );

        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        await engineA.syncNow();
        await engineB.syncNow();

        final walletOnB = await (dbB.select(dbB.wallets)
              ..where((w) => w.walletPk.equals(walletPk)))
            .getSingle();
        expect(
          walletOnB.homePageWidgetDisplay,
          equals(defaultWalletHomePageWidgetDisplay),
        );

        // 3. Tablet B customizes local pin state (only WalletList).
        await (dbB.update(dbB.wallets)
              ..where((w) => w.walletPk.equals(walletPk)))
            .write(
          const WalletsCompanion(
            homePageWidgetDisplay: Value([HomePageWidgetDisplay.WalletList]),
          ),
        );

        // 4. An older remote update arrives with home_page_widget_display: null
        //    and a renamed wallet. Device B MUST keep its local pin state!
        final legacyUpdate = LedgerSnapshot.empty().applyOps([
          DeltaOp(
            opId: 'legacy_null_pin',
            deviceId: 'device_primary',
            entityType: 'wallet',
            entityId: walletPk,
            opType: 'upsert',
            payload: {
              'wallet_pk': walletPk,
              'name': 'Entrade X Pro',
              'currency': 'vnd',
              'decimals': 0,
              'home_page_widget_display': null,
            },
            hlcTimestamp: clockA.tick().serialize(),
          ),
        ]);
        await storeB.applyMergedSnapshot(legacyUpdate);

        final updatedOnB = await (dbB.select(dbB.wallets)
              ..where((w) => w.walletPk.equals(walletPk)))
            .getSingle();
        expect(updatedOnB.name, 'Entrade X Pro');
        expect(
          updatedOnB.homePageWidgetDisplay,
          equals(const [HomePageWidgetDisplay.WalletList]),
        );

        // 5. Transaction arriving before wallet record creates visible placeholder wallet.
        final orphanTxSnap = LedgerSnapshot.empty().applyOps([
          DeltaOp(
            opId: 'orphan_tx_1',
            deviceId: 'device_primary',
            entityType: 'transaction',
            entityId: 'tx_orphan',
            opType: 'upsert',
            payload: {
              'transaction_pk': 'tx_orphan',
              'name': 'Cafe',
              'amount': -30000.0,
              'income': false,
              'wallet_fk': 'w_binance_placeholder',
              'category_fk': 'coffee',
              'occurred_at': DateTime.utc(2026, 12, 20).toIso8601String(),
              'paid': true,
            },
            hlcTimestamp: clockA.tick().serialize(),
          ),
        ]);
        await storeB.applyMergedSnapshot(orphanTxSnap);
        final placeholder = await (dbB.select(dbB.wallets)
              ..where((w) => w.walletPk.equals('w_binance_placeholder')))
            .getSingle();
        expect(
          placeholder.homePageWidgetDisplay,
          equals(defaultWalletHomePageWidgetDisplay),
        );
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    test(
        'Phase 2: historical transaction backfill respects delete tombstones and uses batched changelog files',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      final clockA =
          HlcClock(deviceId: 'device_primary', nowMs: () => 1767100000000);
      final clockB =
          HlcClock(deviceId: 'device_tablet', nowMs: () => 1767100001000);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        await dbA.into(dbA.wallets).insert(
              WalletsCompanion.insert(
                walletPk: const Value('0'),
                name: 'BIDV',
                order: 0,
                currency: const Value('vnd'),
                decimals: const Value(0),
                homePageWidgetDisplay: Value(defaultWalletHomePageWidgetDisplay),
              ),
            );
        await dbA.into(dbA.categories).insert(
              CategoriesCompanion.insert(
                categoryPk: const Value('food'),
                name: 'Food',
                order: 0,
              ),
            );

        // Insert 30 legacy transactions directly into SQLite (bypassing changelog)
        // to simulate transactions that existed before Delta Sync was enabled.
        for (var i = 0; i < 30; i++) {
          await dbA.into(dbA.transactions).insert(
                TransactionsCompanion.insert(
                  transactionPk: Value('legacy_tx_$i'),
                  name: 'Old tx $i',
                  amount: -10000.0 * (i + 1),
                  note: '',
                  categoryFk: 'food',
                  walletFk: const Value('0'),
                  dateCreated: Value(DateTime.utc(2025, 1, 1 + (i % 28))),
                  income: const Value(false),
                  paid: const Value(true),
                ),
              );
        }

        // Put a delete tombstone for legacy_tx_5 on Drive BEFORE device A syncs.
        final remoteWithTombstone = LedgerSnapshot.empty().applyOps([
          DeltaOp(
            opId: 'del_legacy_5',
            deviceId: 'device_tablet',
            entityType: 'transaction',
            entityId: 'legacy_tx_5',
            opType: 'delete',
            payload: const {},
            hlcTimestamp: clockB.tick().serialize(),
          ),
        ]);
        await gateway.writeAtomicSnapshot(remoteWithTombstone);

        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        await engineA.syncNow();

        // 30+ ops should have been uploaded in batched file(s), far fewer than 30 files.
        expect(gateway.changelogCount, lessThan(10));

        // Device B pulls everything cleanly.
        await engineB.syncNow();
        final txsOnB = await dbB.select(dbB.transactions).get();
        final idsOnB = txsOnB.map((t) => t.transactionPk).toSet();

        // All 29 live legacy transactions must arrive; tombstoned legacy_tx_5 must NOT resurrect.
        expect(idsOnB.contains('legacy_tx_5'), isFalse);
        expect(idsOnB.length, 29);
        expect(idsOnB.contains('legacy_tx_0'), isTrue);
        expect(idsOnB.contains('legacy_tx_29'), isTrue);

        // Phase 2/3 comparison report checks out accurately.
        final report = await engineB.compareLocalAndRemote();
        expect(report.local.transactions, 29);
        expect(report.remote.transactions, 29);
        expect(report.isLocalBehindRemote, isFalse);
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    test('Phase 3: SyncDeviceRolePrefs defaults to secondary and persists role',
        () async {
      expect(
        SyncDeviceRolePrefs.read(sharedPreferences),
        SyncDeviceRole.secondary,
      );
      await SyncDeviceRolePrefs.write(sharedPreferences, SyncDeviceRole.primary);
      expect(
        SyncDeviceRolePrefs.read(sharedPreferences),
        SyncDeviceRole.primary,
      );
    });
  });
}

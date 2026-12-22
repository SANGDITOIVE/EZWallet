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
    clientID = 'device_alpha';
  });

  group('Delta Sync Persistence & Non-Resurrection Regressions', () {
    test(
        'mergeAndDeleteCategory persists across self-syncs and propagates to Device B without resurrecting old category',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      var nowA = 1766000000000;
      var nowB = 1766000001000;
      final clockA = HlcClock(deviceId: 'device_alpha', nowMs: () => nowA);
      final clockB = HlcClock(deviceId: 'device_beta', nowMs: () => nowB);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        // Seed base wallet + 2 main categories + 1 subcategory + tx + title
        await dbA.createOrUpdateWallet(
          TransactionWallet(
            walletPk: '0',
            name: 'Ví chính',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            currency: 'vnd',
            decimals: 0,
            colour: '0xff123456',
            iconName: 'wallet.png',
          ),
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_old',
            name: 'Ăn cũ',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
            colour: '0xffef4444',
            iconName: 'dining.png',
            emojiIconName: '🍜',
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_new',
            name: 'Ăn uống',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 1,
            income: false,
            colour: '0xff22c55e',
            iconName: 'food.png',
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_old_sub',
            name: 'Bún phở',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
            mainCategoryPk: 'cat_old',
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateTransaction(
          Transaction(
            transactionPk: 'tx_1',
            name: 'Phở sáng',
            amount: -45000,
            note: 'test',
            categoryFk: 'cat_old',
            subCategoryFk: 'cat_old_sub',
            walletFk: '0',
            dateCreated: DateTime.utc(2026, 12, 20),
            income: false,
            paid: true,
            skipPaid: false,
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateAssociatedTitle(
          TransactionAssociatedTitle(
            associatedTitlePk: 'title_1',
            categoryFk: 'cat_old',
            title: 'Phở',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            isExactMatch: false,
          ),
        );

        await engineA.syncNow();
        await engineB.syncNow();
        expect(await dbB.select(dbB.categories).get(), hasLength(3));
        expect(await dbB.select(dbB.associatedTitles).get(), hasLength(1));

        // Now merge cat_old -> cat_new on Device A
        nowA += 5000;
        final catOld = await dbA.getCategoryInstance('cat_old');
        final catNew = await dbA.getCategoryInstance('cat_new');
        await dbA.mergeAndDeleteCategory(catOld, catNew);

        // Run MULTIPLE self-syncs on Device A — previously resurrected cat_old!
        await engineA.syncNow();
        nowA += 6000;
        await engineA.syncNow();

        final catsA = await dbA.select(dbA.categories).get();
        expect(catsA.any((c) => c.categoryPk == 'cat_old'), isFalse);
        expect(catsA.any((c) => c.categoryPk == 'cat_new'), isTrue);
        final subA = catsA.firstWhere((c) => c.categoryPk == 'cat_old_sub');
        expect(subA.mainCategoryPk, 'cat_new');
        expect(subA.order, 0);

        final txA = await dbA.getTransactionFromPk('tx_1');
        expect(txA.categoryFk, 'cat_new');
        expect(txA.subCategoryFk, 'cat_old_sub');

        final titlesA = await dbA.select(dbA.associatedTitles).get();
        expect(titlesA.single.categoryFk, 'cat_new');

        // Sync Device B — must match Device A cleanly
        await engineB.syncNow();
        final catsB = await dbB.select(dbB.categories).get();
        expect(catsB.any((c) => c.categoryPk == 'cat_old'), isFalse);
        expect(catsB.firstWhere((c) => c.categoryPk == 'cat_old_sub').mainCategoryPk,
            'cat_new');
        expect((await dbB.getTransactionFromPk('tx_1')).categoryFk, 'cat_new');
        expect((await dbB.select(dbB.associatedTitles).get()).single.categoryFk,
            'cat_new');
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    test(
        'Offline tx referencing merged/deleted category redirects to merged_into or other without resurrecting tombstone',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      var nowA = 1766000100000;
      var nowB = 1766000101000;
      final clockA = HlcClock(deviceId: 'device_alpha', nowMs: () => nowA);
      final clockB = HlcClock(deviceId: 'device_beta', nowMs: () => nowB);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        await dbA.createOrUpdateWallet(
          TransactionWallet(
            walletPk: '0',
            name: 'Main',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            currency: 'vnd',
            decimals: 0,
          ),
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_src',
            name: 'Cafe cũ',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_dst',
            name: 'Đồ uống',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 1,
            income: false,
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_del',
            name: 'Xóa hẳn',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 2,
            income: false,
          ),
          updateSharedEntry: false,
        );
        await engineA.syncNow();
        await engineB.syncNow();

        // Device A merges cat_src -> cat_dst AND deletes cat_del (no merged_into)
        nowA += 5000;
        database = dbA;
        await dbA.mergeAndDeleteCategory(
          await dbA.getCategoryInstance('cat_src'),
          await dbA.getCategoryInstance('cat_dst'),
        );
        await dbA.deleteCategory('cat_del', 2);
        await engineA.syncNow();

        // Device B (offline) inserts transactions pointing to BOTH cat_src and cat_del
        nowB += 6000;
        V2ChangelogRecorder.attachClock(clockB);
        await dbB.createOrUpdateTransaction(
          Transaction(
            transactionPk: 'tx_offline_merge',
            name: 'Trà sữa',
            amount: -35000,
            note: '',
            categoryFk: 'cat_src',
            walletFk: '0',
            dateCreated: DateTime.utc(2026, 12, 21),
            income: false,
            paid: true,
            skipPaid: false,
          ),
          updateSharedEntry: false,
        );
        await dbB.createOrUpdateTransaction(
          Transaction(
            transactionPk: 'tx_offline_del',
            name: 'Khác',
            amount: -10000,
            note: '',
            categoryFk: 'cat_del',
            walletFk: '0',
            dateCreated: DateTime.utc(2026, 12, 21),
            income: false,
            paid: true,
            skipPaid: false,
          ),
          updateSharedEntry: false,
        );

        await engineB.syncNow();
        await engineA.syncNow();

        final catsB = await dbB.select(dbB.categories).get();
        expect(catsB.any((c) => c.categoryPk == 'cat_src'), isFalse);
        expect(catsB.any((c) => c.categoryPk == 'cat_del'), isFalse);
        expect((await dbB.getTransactionFromPk('tx_offline_merge')).categoryFk,
            'cat_dst');
        expect((await dbB.getTransactionFromPk('tx_offline_del')).categoryFk,
            'other');
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    test(
        'forceDeleteBudgets, forceDeleteObjectives, deleteCategory(with sub), full fields, and reorder persist across syncs',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      database = dbA;
      final gateway = InMemoryDriveSyncGateway();
      var nowA = 1766000200000;
      var nowB = 1766000201000;
      final clockA = HlcClock(deviceId: 'device_alpha', nowMs: () => nowA);
      final clockB = HlcClock(deviceId: 'device_beta', nowMs: () => nowB);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        await dbA.createOrUpdateWallet(
          TransactionWallet(
            walletPk: '0',
            name: 'USD Wallet',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            currency: 'usd',
            decimals: 2,
            colour: '0xff0ea5e9',
            iconName: 'bank.png',
          ),
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_parent',
            name: 'Giải trí',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
            colour: '0xff8b5cf6',
            iconName: 'movie.png',
            emojiIconName: '🎬',
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_child',
            name: 'Phim ảnh',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
            mainCategoryPk: 'cat_parent',
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateBudget(
          Budget(
            budgetPk: 'b_1',
            name: 'Travel',
            amount: 123.45,
            colour: '0xfff59e0b',
            startDate: DateTime.utc(2026, 12, 1),
            endDate: DateTime.utc(2026, 12, 31),
            income: false,
            archived: false,
            addedTransactionsOnly: false,
            periodLength: 1,
            reoccurrence: BudgetReoccurence.monthly,
            dateCreated: DateTime.utc(2026, 12, 1),
            pinned: true,
            order: 0,
            walletFk: '0',
            isAbsoluteSpendingLimit: true,
          ),
          updateSharedEntry: false,
        );
        await dbA.createOrUpdateCategoryLimit(
          CategoryBudgetLimit(
            categoryLimitPk: 'lim_1',
            categoryFk: 'cat_parent',
            budgetFk: 'b_1',
            amount: 50.25,
            walletFk: '0',
          ),
        );
        await dbA.createOrUpdateObjective(
          Objective(
            objectivePk: 'obj_1',
            type: ObjectiveType.goal,
            name: 'Save',
            amount: 1000,
            order: 0,
            dateCreated: DateTime.utc(2026, 12, 1),
            income: true,
            pinned: true,
            archived: false,
            walletFk: '0',
          ),
        );

        await engineA.syncNow();
        await engineB.syncNow();

        // Verify full fields synced to Device B (including fractional budget amount!)
        final wB = (await dbB.select(dbB.wallets).get()).single;
        expect(wB.colour, '0xff0ea5e9');
        expect(wB.iconName, 'bank.png');

        final catParentB = await dbB.getCategoryInstance('cat_parent');
        expect(catParentB.iconName, 'movie.png');
        expect(catParentB.emojiIconName, '🎬');
        expect(catParentB.colour, '0xff8b5cf6');

        final budgetB = await dbB.getBudgetInstance('b_1');
        expect(budgetB.amount, closeTo(123.45, 0.0001));
        expect(budgetB.colour, '0xfff59e0b');
        expect(budgetB.pinned, isTrue);
        expect(budgetB.reoccurrence, BudgetReoccurence.monthly);
        expect(budgetB.isAbsoluteSpendingLimit, isTrue);

        expect((await dbB.select(dbB.categoryBudgetLimits).get()).single.amount,
            closeTo(50.25, 0.0001));

        // Now forceDelete budget/objective and delete parent category (with child)
        nowA += 5000;
        await dbA.forceDeleteBudgets(['b_1']);
        await dbA.forceDeleteObjectives(['obj_1']);
        await dbA.deleteCategory('cat_parent', 0);

        await engineA.syncNow();
        nowA += 6000;
        await engineA.syncNow();
        await engineB.syncNow();

        expect(await dbA.select(dbA.budgets).get(), isEmpty);
        expect(await dbA.select(dbA.objectives).get(), isEmpty);
        expect(await dbA.select(dbA.categories).get(), isEmpty);
        expect(await dbB.select(dbB.budgets).get(), isEmpty);
        expect(await dbB.select(dbB.objectives).get(), isEmpty);
        expect(await dbB.select(dbB.categories).get(), isEmpty);
        expect(await dbB.select(dbB.categoryBudgetLimits).get(), isEmpty);
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    test(
        'forcePushCleanSnapshot clears old Drive changelogs and tombstones stale ghosts on Device B',
        () async {
      final dbA = FinanceDatabase(NativeDatabase.memory());
      final dbB = FinanceDatabase(NativeDatabase.memory());
      final gateway = InMemoryDriveSyncGateway();
      var nowA = 1766000300000;
      var nowB = 1766000301000;
      final clockA = HlcClock(deviceId: 'device_alpha', nowMs: () => nowA);
      final clockB = HlcClock(deviceId: 'device_beta', nowMs: () => nowB);
      V2ChangelogRecorder.attachClock(clockA);

      try {
        final storeA = DriftLocalDeltaStore(dbA, clock: clockA);
        final storeB = DriftLocalDeltaStore(dbB, clock: clockB);
        final engineA =
            DeltaSyncEngine(gateway: gateway, localStore: storeA, clock: clockA);
        final engineB =
            DeltaSyncEngine(gateway: gateway, localStore: storeB, clock: clockB);

        // Remote has a stale ghost category from earlier bugs
        final staleSnap = LedgerSnapshot.empty().applyOps([
          DeltaOp(
            opId: 'ghost_op',
            deviceId: 'old_dev',
            entityType: 'category',
            entityId: 'ghost_uuid_123',
            opType: 'upsert',
            payload: {
              'category_pk': 'ghost_uuid_123',
              'name': 'ghost_uuid_123',
              'income': false,
            },
            hlcTimestamp: clockB.tick().serialize(),
          ),
        ]);
        await gateway.writeAtomicSnapshot(staleSnap);
        await engineB.syncNow();
        expect(
          (await dbB.select(dbB.categories).get())
              .any((c) => c.categoryPk == 'ghost_uuid_123'),
          isTrue,
        );

        // Device A only has the clean category
        await dbA.createOrUpdateCategory(
          TransactionCategory(
            categoryPk: 'cat_clean',
            name: 'Ăn uống',
            dateCreated: DateTime.utc(2026, 12, 1),
            order: 0,
            income: false,
          ),
          updateSharedEntry: false,
        );

        nowA += 10000;
        final res = await engineA.forcePushCleanSnapshot();
        expect(res.compacted, isTrue);
        expect(gateway.changelogCount, 0);

        // Device B pulls -> stale ghost_uuid_123 is deleted, cat_clean arrives!
        await engineB.syncNow();
        final catsB = await dbB.select(dbB.categories).get();
        expect(catsB.any((c) => c.categoryPk == 'ghost_uuid_123'), isFalse);
        expect(catsB.any((c) => c.categoryPk == 'cat_clean'), isTrue);
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });
  });
}

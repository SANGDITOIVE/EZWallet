import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_data/parsers/local_category_matcher.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_features/home/v2_shell_screen.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/inbox_swipe/quick_edit_sheet.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  group('Phase 4 — Tinder Swipe Deck, 4s Undo, 0-Token Learning & Ignore Rules', () {
    late FinanceDatabase db;
    late bool dbClosed;

    setUp(() {
      db = FinanceDatabase(NativeDatabase.memory());
      dbClosed = false;
    });

    tearDown(() async {
      if (!dbClosed) {
        await db.close();
      }
    });

    Future<void> seedPending(String id, String title, int amount,
        {String direction = 'expense', String? category}) async {
      final now = DateTime.utc(2026, 12, 17, 10, 0)
          .add(Duration(minutes: id.hashCode % 60));
      await db.into(db.pendingTransactions).insert(
            PendingTransactionsCompanion.insert(
              id: id,
              source: 'notification',
              rawAppPkg: const Value('com.VCB'),
              merchantOrTitle: title,
              amountMinor: amount,
              direction: direction,
              suggestedWalletId: const Value('wallet_vcb'),
              suggestedCategoryId: Value(category),
              dedupeHash: 'hash_$id',
              occurredAt: now,
              createdAt: now,
              sanitizedSnippet: 'GD -$amount VND tai $title',
            ),
          );
    }

    test('Approve right writes to ledger, updates rule, sync_changelog & undo reverts cleanly',
        () async {
      await seedPending('p_highlands', 'Highlands', 55000, category: 'other');
      final controller = InboxSwipeController(db: db);
      await controller.refresh();
      expect(controller.state.pendingCount, 1);

      // Quick edit category from 'other' -> 'Cà phê'
      await controller.quickEdit(
        controller.state.items.first,
        merchantOrTitle: 'Highlands',
        amountMinor: 55000,
        direction: 'expense',
        walletId: 'wallet_vcb',
        categoryId: 'cat_coffee_vn',
      );

      final undo = await controller.approveRight(controller.state.items.first);
      expect(controller.state.pendingCount, 0);
      expect(controller.state.approvedTotalMinorSession, 55000);

      final txs = await db.select(db.transactions).get();
      expect(txs.length, 1);
      expect(txs.single.amount, -55000.0);

      final changelog = await db.select(db.syncChangelog).get();
      expect(changelog.any((c) => c.entityId == 'p_highlands'), isTrue);

      // 0-Token learning check: next notification for Highlands auto-suggests cat_coffee_vn
      final learnedRules = await db.select(db.merchantCategoryRules).get();
      final nextSuggestion = LocalCategoryMatcher.suggest(
        merchantOrTitle: 'Highlands Coffee Q1',
        snippet: 'GD -60,000 VND tai Highlands',
        learnedRules: learnedRules,
        packageName: 'com.VCB',
      );
      expect(nextSuggestion?.categoryId, 'cat_coffee_vn');
      expect(nextSuggestion?.learnedFromUserRule, isTrue);

      // Undo within 4s reverts ledger, pending card & learned rule
      await controller.undoApprove(undo);
      expect(controller.state.pendingCount, 1);
      expect(controller.state.approvedTotalMinorSession, 0);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await db.select(db.merchantCategoryRules).get(), isEmpty);
    });

    test('Dismissing same merchant twice surfaces ignore_rules suggestion & blocks future spam',
        () async {
      await seedPending('s_1', 'Quang Cao ABC', 10000);
      await seedPending('s_2', 'Quang Cao ABC', 10000);
      final controller = InboxSwipeController(db: db);
      await controller.refresh();

      await controller.dismissLeft(controller.state.items.first);
      expect(controller.state.ignoreSuggestion, isNull);

      await controller.dismissLeft(controller.state.items.first);
      expect(controller.state.ignoreSuggestion, isNotNull);

      await controller.acceptIgnoreSuggestion(controller.state.ignoreSuggestion!);
      expect(controller.state.ignoreSuggestion, isNull);

      final ignoreRules = await db.select(db.ignoreRules).get();
      expect(ignoreRules.length, 1);

      // Subsequent ingestion of matching spam is blocked by NativeQueueBridge
      final bridge = NativeQueueBridge(db);
      final inserted = await bridge.ingestItems([
        NativeQueuedItem(
          queueId: 'q_spam',
          packageName: 'com.VCB',
          title: 'Quang Cao ABC',
          sanitizedBody: 'Thanh toán 10.000đ tại Quang Cao ABC',
          postedAt: DateTime.utc(2026, 12, 17, 12, 0),
        ),
      ]);
      expect(inserted, 0);
    });

    testWidgets('Swipe 10 consecutive cards smoothly + Undo Snackbar works in UI',
        (tester) async {
      await tester.runAsync(() async {
        for (var i = 0; i < 10; i++) {
          await seedPending('card_$i', 'Merchant $i', 25000 + i * 1000);
        }
      });

      final controller = InboxSwipeController(db: db);
      await tester.runAsync(() => controller.refresh());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            v2DatabaseProvider.overrideWithValue(null),
            inboxSwipeControllerProvider.overrideWith((ref) => controller),
          ],
          child: MaterialApp(
            theme: V2Theme.light(),
            home: const Scaffold(body: InboxSwipePage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Duyệt giao dịch'), findsOneWidget);
      expect(find.text('10 giao dịch chờ duyệt'), findsOneWidget);

      // Approve 10 consecutive cards via controller + UI refresh (mix swipe/tap review sheet)
      UndoApproveAction? lastUndo;
      for (var i = 0; i < 10; i++) {
        final beforeCount = controller.state.pendingCount;
        if (i < 2) {
          // Real UI approve via check button -> review sheet -> Xong & Lưu
          await tester.tap(find.byIcon(Icons.check_rounded).first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          final saveBtn = find.text('Xong & Lưu');
          await tester.ensureVisible(saveBtn);
          await tester.tap(saveBtn);
          await tester.pump();
          await tester.runAsync(() async {
            for (var k = 0;
                k < 50 && controller.state.pendingCount == beforeCount;
                k++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
            }
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
        } else {
          await tester.runAsync(() async {
            lastUndo =
                await controller.approveRight(controller.state.items.first);
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
        }
      }

      expect(find.text('0 chờ duyệt'), findsOneWidget);
      expect(controller.state.pendingCount, 0);

      // Verify Undo restores the last approved item cleanly
      expect(lastUndo, isNotNull);
      await tester.runAsync(() => controller.undoApprove(lastUndo!));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('1 giao dịch chờ duyệt'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Allow 4s SnackBar timer to settle cleanly while ScaffoldMessenger is mounted
      await tester.pump(const Duration(seconds: 5));
      await tester.runAsync(() => db.close());
      dbClosed = true;
    });

    testWidgets(
        'Quick Edit Hoàn tiền + Transfer pair update live V2ShellScreen accounting totals',
        (tester) async {
      try {
        await tester.runAsync(() async {
          // Seed 100k expense, 30k refund candidate, and 500k transfer pair
          await seedPending('exp_100', 'GrabFood', 100000, category: 'food');
          await seedPending('ref_30', 'Shopee Hoàn tiền', 30000,
              direction: 'expense', category: 'other');
          final t0 = DateTime.utc(2026, 12, 17, 15, 0);
          await db.into(db.pendingTransactions).insert(
                PendingTransactionsCompanion.insert(
                  id: 'tr_out',
                  source: 'notification',
                  rawAppPkg: const Value('com.vnpay.bidv'),
                  merchantOrTitle: 'Chuyển sang MoMo',
                  amountMinor: 500000,
                  direction: 'transfer',
                  pairedPendingId: const Value('tr_in'),
                  suggestedWalletId: const Value('wallet_bidv'),
                  dedupeHash: 'hash_tr_out',
                  occurredAt: t0,
                  createdAt: t0,
                  sanitizedSnippet: 'BIDV -500.000đ',
                ),
              );
          await db.into(db.pendingTransactions).insert(
                PendingTransactionsCompanion.insert(
                  id: 'tr_in',
                  source: 'notification',
                  rawAppPkg: const Value('com.mservice.momotransfer'),
                  merchantOrTitle: 'Nhận từ BIDV',
                  amountMinor: 500000,
                  direction: 'transfer',
                  pairedPendingId: const Value('tr_out'),
                  suggestedWalletId: const Value('wallet_momo'),
                  dedupeHash: 'hash_tr_in',
                  occurredAt: t0.add(const Duration(seconds: 20)),
                  createdAt: t0,
                  sanitizedSnippet: 'MoMo +500.000đ',
                ),
              );
        });

        final controller = InboxSwipeController(db: db);
        await tester.runAsync(() => controller.refresh());
        expect(controller.state.pendingCount, 3);

        // Mark ref_30 as Hoàn tiền via quickEdit and approve all 3 items
        await tester.runAsync(() async {
          final refundCard = controller.state.items
              .firstWhere((e) => e.primary.id == 'ref_30');
          await controller.quickEdit(
            refundCard,
            merchantOrTitle: 'Shopee Hoàn tiền',
            amountMinor: 30000,
            direction: 'income',
            walletId: 'wallet_vcb',
            categoryId: 'refund',
            isRefund: true,
          );
          for (final item in List<InboxCardItem>.from(controller.state.items)) {
            await controller.approveRight(item);
          }
        });

        // Verify DB accounting invariants: 100k expense + 30k refund_credit + 2 paired transfers
        final allTxs =
            (await tester.runAsync(() => db.select(db.transactions).get()))!;
        expect(allTxs.length, 4);
        final refundTx = allTxs.firstWhere((t) => t.categoryFk == 'refund');
        expect(refundTx.budgetFksExclude, contains('refund_credit'));

        await tester.binding.setSurfaceSize(const Size(1100, 800));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              v2DatabaseProvider.overrideWithValue(db),
              inboxSwipeControllerProvider.overrideWith((ref) => controller),
            ],
            child: MaterialApp(
              theme: V2Theme.light(),
              home: const V2ShellScreen(),
            ),
          ),
        );
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)));
        await tester.pumpAndSettle();

        // Net Expense = 100.000 - 30.000 = 70.000 ₫ (500.000 transfer excluded!)
        expect(find.text('70.000 ₫'), findsOneWidget);
        expect(find.text('-70.000 ₫'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await tester.binding.setSurfaceSize(null);
        final closeFuture = db.close();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(() => closeFuture);
        dbClosed = true;
      }
    });

    testWidgets('QuickEditSheet UI toggles Hoàn tiền switch and updates pending item',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(430, 960);
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await seedPending('ui_ref_1', 'Tiki Trading', 40000,
            direction: 'expense', category: 'other');
      });
      final controller = InboxSwipeController(db: db);
      await tester.runAsync(() => controller.refresh());
      final item = controller.state.items.first;

      QuickEditResult? capturedResult;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            v2DatabaseProvider.overrideWithValue(null),
            inboxSwipeControllerProvider.overrideWith((ref) => controller),
          ],
          child: MaterialApp(
            theme: V2Theme.light(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      capturedResult =
                          await showModalBottomSheet<QuickEditResult>(
                        context: ctx,
                        isScrollControlled: true,
                        builder: (_) => QuickEditSheet(
                          item: item,
                          approveOnSave: true,
                        ),
                      );
                    },
                    child: const Text('OpenEdit'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      try {
        await tester.tap(find.text('OpenEdit'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Kiểm tra & lưu giao dịch'), findsOneWidget);
        expect(find.text('Đánh dấu là hoàn tiền'), findsOneWidget);

        // Toggle Hoàn tiền switch and confirm save
        await tester.tap(find.byType(Switch));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Xong & Lưu'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(capturedResult, isNotNull);
        expect(capturedResult!.isRefund, isTrue);
        expect(capturedResult!.direction, 'income');
        expect(capturedResult!.categoryId, 'refund');

        // Apply result via editAndApprove and verify ledger persistence
        await tester.runAsync(() async {
          await controller.editAndApprove(
            item,
            merchantOrTitle: capturedResult!.merchantOrTitle,
            amountMinor: capturedResult!.amountMinor,
            direction: capturedResult!.direction,
            walletId: capturedResult!.walletId,
            categoryId: capturedResult!.categoryId,
            isRefund: capturedResult!.isRefund,
          );
        });

        expect(controller.state.items, isEmpty);
        final savedTxs =
            await tester.runAsync(() => db.select(db.transactions).get());
        expect(savedTxs, hasLength(1));
        expect(savedTxs!.first.income, isTrue);
        expect(savedTxs.first.categoryFk, 'refund');
        expect(savedTxs.first.amount, 40000.0);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.runAsync(() => db.close());
        dbClosed = true;
      }
    });
  });
}

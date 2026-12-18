import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_features/charts/charts_dashboard_page.dart';
import 'package:budget/v2_features/charts/charts_providers.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:budget/v2_features/home/v2_shell_screen.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/inbox_swipe/tinder_card_swiper.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_localization_helper.dart';

Future<void> _loadRealFonts() async {
  final interLoader = FontLoader('Inter');
  final regularBytes = await File('assets/fonts/Inter-Regular.ttf').readAsBytes();
  final boldBytes = await File('assets/fonts/Inter-Bold.ttf').readAsBytes();
  interLoader.addFont(Future.value(ByteData.view(regularBytes.buffer)));
  interLoader.addFont(Future.value(ByteData.view(boldBytes.buffer)));
  await interLoader.load();

  final materialCandidates = [
    r'D:\SDK\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
    r'D:\SDK\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  ];
  for (final candidate in materialCandidates) {
    final file = File(candidate);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      final iconLoader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await iconLoader.load();
      break;
    }
  }
}

Future<FinanceDatabase> _seedRichDemoDb() async {
  final db = FinanceDatabase(NativeDatabase.memory());

  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('0'),
          name: 'Ví chính VNĐ',
          order: 0,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('bidv'),
          name: 'BIDV',
          order: 1,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('momo'),
          name: 'MoMo',
          order: 2,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );

  final cats = [
    ('food', 'Ăn uống', false, 0),
    ('coffee', 'Cà phê', false, 1),
    ('groceries', 'Siêu thị', false, 2),
    ('transport', 'Di chuyển', false, 3),
    ('bills', 'Hóa đơn', false, 4),
    ('salary', 'Lương', true, 5),
    ('refund', 'Hoàn tiền', true, 6),
    ('other', 'Khác', false, 7),
  ];
  for (final c in cats) {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: Value(c.$1),
            name: c.$2,
            income: Value(c.$3),
            order: c.$4,
          ),
        );
  }

  // 6 months (Jul - Dec 2026) historical transactions + Dec 2026 detailed activity
  final historical = [
    ('h_7_inc', 'Lương tháng 7', 18000000.0, true, 'salary', 'bidv', DateTime(2026, 7, 5, 9, 0)),
    ('h_7_exp', 'Chi tiêu tháng 7', -9500000.0, false, 'food', 'bidv', DateTime(2026, 7, 15, 12, 0)),
    ('h_8_inc', 'Lương tháng 8', 18500000.0, true, 'salary', 'bidv', DateTime(2026, 8, 5, 9, 0)),
    ('h_8_exp', 'Chi tiêu tháng 8', -10200000.0, false, 'groceries', 'bidv', DateTime(2026, 8, 18, 18, 0)),
    ('h_9_inc', 'Lương tháng 9', 18000000.0, true, 'salary', 'bidv', DateTime(2026, 9, 5, 9, 0)),
    ('h_9_exp', 'Chi tiêu tháng 9', -8900000.0, false, 'food', 'bidv', DateTime(2026, 9, 20, 12, 0)),
    ('h_10_inc', 'Lương tháng 10', 19000000.0, true, 'salary', 'bidv', DateTime(2026, 10, 5, 9, 0)),
    ('h_10_exp', 'Chi tiêu tháng 10', -11400000.0, false, 'bills', 'bidv', DateTime(2026, 10, 22, 10, 0)),
    ('h_11_inc', 'Lương tháng 11', 19500000.0, true, 'salary', 'bidv', DateTime(2026, 11, 5, 9, 0)),
    ('h_11_food', 'Ăn uống tháng 11', -3200000.0, false, 'food', 'bidv', DateTime(2026, 11, 14, 19, 0)),
    ('h_11_coffee', 'Cà phê tháng 11', -620000.0, false, 'coffee', 'momo', DateTime(2026, 11, 21, 9, 30)),
    ('d_inc', 'Lương tháng 12', 20000000.0, true, 'salary', 'bidv', DateTime(2026, 12, 5, 9, 0)),
    ('d_food1', 'Cơm tấm Sà Bì Chưởng', -145000.0, false, 'food', 'bidv', DateTime(2026, 12, 6, 12, 15)),
    ('d_food2', 'Phở Thìn Bờ Hồ', -95000.0, false, 'food', 'momo', DateTime(2026, 12, 10, 8, 30)),
    ('d_food3', 'Lẩu Phan', -680000.0, false, 'food', 'bidv', DateTime(2026, 12, 15, 19, 45)),
    ('d_coffee1', 'Highlands Coffee', -65000.0, false, 'coffee', 'momo', DateTime(2026, 12, 8, 9, 10)),
    ('d_coffee2', 'Phúc Long Tea', -115000.0, false, 'coffee', 'momo', DateTime(2026, 12, 14, 15, 20)),
    ('d_mart', 'WinMart Phú Nhuận', -420000.0, false, 'groceries', 'bidv', DateTime(2026, 12, 12, 17, 40)),
    ('d_grab', 'GrabCar Sân bay', -210000.0, false, 'transport', 'momo', DateTime(2026, 12, 13, 14, 10)),
    ('d_evn', 'Tiền điện EVN HCMC', -890000.0, false, 'bills', 'bidv', DateTime(2026, 12, 16, 10, 0)),
  ];

  for (final t in historical) {
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: Value(t.$1),
            name: t.$2,
            amount: t.$3,
            note: '',
            categoryFk: t.$5,
            walletFk: Value(t.$6),
            dateCreated: Value(t.$7),
            income: Value(t.$4),
            paid: const Value(true),
          ),
        );
  }

  // Paired internal transfer (500,000đ BIDV -> MoMo)
  await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          transactionPk: const Value('tr_out_1'),
          name: 'Nạp ví MoMo',
          amount: -500000.0,
          note: 'Chuyển khoản nội bộ',
          categoryFk: 'other',
          walletFk: const Value('bidv'),
          dateCreated: Value(DateTime(2026, 12, 7, 10, 0)),
          income: const Value(false),
          paid: const Value(true),
          budgetFksExclude: const Value(['transfer_excluded']),
        ),
      );
  await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          transactionPk: const Value('tr_in_1'),
          pairedTransactionFk: const Value('tr_out_1'),
          name: 'Nạp ví MoMo',
          amount: 500000.0,
          note: 'Chuyển khoản nội bộ',
          categoryFk: 'other',
          walletFk: const Value('momo'),
          dateCreated: Value(DateTime(2026, 12, 7, 10, 0)),
          income: const Value(true),
          paid: const Value(true),
          budgetFksExclude: const Value(['transfer_excluded']),
        ),
      );

  // Refund credit (45,000đ on food)
  await db.into(db.transactions).insert(
        TransactionsCompanion.insert(
          transactionPk: const Value('ref_food_1'),
          name: 'Hoàn tiền ShopeeFood',
          amount: 45000.0,
          note: '[Hoàn tiền] Hủy món thiếu',
          categoryFk: 'food',
          walletFk: const Value('momo'),
          dateCreated: Value(DateTime(2026, 12, 16, 13, 0)),
          income: const Value(true),
          paid: const Value(true),
          budgetFksExclude: const Value(['refund_credit']),
        ),
      );

  // 2 active December budgets
  await db.into(db.budgets).insert(
        BudgetsCompanion.insert(
          budgetPk: const Value('bud_food'),
          name: 'Ngân sách Ăn uống',
          amount: 2500000.0,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 31),
          periodLength: 31,
          order: 0,
          categoryFks: const Value(['food']),
        ),
      );
  await db.into(db.budgets).insert(
        BudgetsCompanion.insert(
          budgetPk: const Value('bud_all'),
          name: 'Tổng hạn mức Tháng 12',
          amount: 4500000.0,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 31),
          periodLength: 31,
          order: 1,
        ),
      );

  // Pending inbox cards: paired transfer, OCR receipt, MCP entry, Highlands Bank alert
  await db.into(db.pendingTransactions).insert(
        PendingTransactionsCompanion.insert(
          id: 'p_tr_out',
          source: 'notification',
          rawAppPkg: const Value('com.vnpay.bidv'),
          merchantOrTitle: 'Chuyển tiền BIDV ↔ MoMo',
          amountMinor: 500000,
          direction: 'transfer',
          pairedPendingId: const Value('p_tr_in'),
          suggestedWalletId: const Value('bidv'),
          suggestedCategoryId: const Value('other'),
          dedupeHash: 'demo_tr_out',
          occurredAt: DateTime(2026, 12, 17, 11, 45, 30),
          createdAt: DateTime(2026, 12, 17, 11, 45, 30),
          sanitizedSnippet: 'BIDV -500.000 VNĐ ↔ MoMo +500.000 đ (lệch 30s)',
        ),
      );
  await db.into(db.pendingTransactions).insert(
        PendingTransactionsCompanion.insert(
          id: 'p_tr_in',
          source: 'notification',
          rawAppPkg: const Value('com.mservice.momotransfer'),
          merchantOrTitle: 'Nhận tiền từ BIDV',
          amountMinor: 500000,
          direction: 'transfer',
          pairedPendingId: const Value('p_tr_out'),
          suggestedWalletId: const Value('momo'),
          suggestedCategoryId: const Value('other'),
          dedupeHash: 'demo_tr_in',
          occurredAt: DateTime(2026, 12, 17, 11, 45),
          createdAt: DateTime(2026, 12, 17, 11, 45),
          sanitizedSnippet: 'MoMo +500.000 đ từ TK BIDV ****1234',
        ),
      );
  await db.into(db.pendingTransactions).insert(
        PendingTransactionsCompanion.insert(
          id: 'p_ocr',
          source: 'ocr',
          merchantOrTitle: 'WINMART+ PHÚ NHUẬN',
          amountMinor: 169000,
          direction: 'expense',
          suggestedWalletId: const Value('0'),
          suggestedCategoryId: const Value('groceries'),
          dedupeHash: 'demo_ocr',
          occurredAt: DateTime(2026, 12, 17, 10, 30),
          createdAt: DateTime(2026, 12, 17, 10, 30),
          sanitizedSnippet: 'WINMART+ | OCR: TỔNG CỘNG 169.000đ',
        ),
      );
  await db.into(db.pendingTransactions).insert(
        PendingTransactionsCompanion.insert(
          id: 'p_mcp',
          source: 'mcp',
          merchantOrTitle: 'Phở Bò Viên',
          amountMinor: 65000,
          direction: 'expense',
          suggestedWalletId: const Value('momo'),
          suggestedCategoryId: const Value('food'),
          dedupeHash: 'demo_mcp',
          occurredAt: DateTime(2026, 12, 17, 8, 15),
          createdAt: DateTime(2026, 12, 17, 8, 15),
          sanitizedSnippet: 'MCP: Ghi nhanh bữa sáng',
        ),
      );
  await db.into(db.pendingTransactions).insert(
        PendingTransactionsCompanion.insert(
          id: 'p_hl',
          source: 'notification',
          rawAppPkg: const Value('com.VCB'),
          merchantOrTitle: 'Highlands Coffee',
          amountMinor: 55000,
          direction: 'expense',
          suggestedWalletId: const Value('bidv'),
          suggestedCategoryId: const Value('coffee'),
          dedupeHash: 'demo_hl',
          occurredAt: DateTime(2026, 12, 17, 7, 50),
          createdAt: DateTime(2026, 12, 17, 7, 50),
          sanitizedSnippet: 'VCB -55,000 VND tai HIGHLANDS COFFEE',
        ),
      );

  return db;
}

Future<void> _safeCloseDb(WidgetTester tester, FinanceDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
  final closeFuture = db.close();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(() => closeFuture);
}

void main() {
  final anchor = DateTime(2026, 12, 17, 12, 0);
  const outPrefix = '../../../docs/qa_screenshots/v1';

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await loadViTranslationsForTest();
    await _loadRealFonts();
  });

  Widget wrapScope({
    required FinanceDatabase db,
    required Widget child,
    ThemeMode themeMode = ThemeMode.light,
    int initialTab = 0,
  }) {
    return ProviderScope(
      overrides: [
        v2DatabaseProvider.overrideWithValue(db),
        v2ThemeModeProvider.overrideWith((ref) => themeMode),
        v2SelectedTabProvider.overrideWith((ref) => initialTab),
        v2ChartsFilterProvider.overrideWith(
          (ref) => ChartsFilterState(anchorDate: anchor),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: themeMode == ThemeMode.dark ? V2Theme.amoledDark() : V2Theme.light(),
        home: child,
      ),
    );
  }

  testWidgets('01_home_light & 02_home_dark & 10_tablet_landscape & 11_desktop_window',
      (tester) async {
    final db = await _seedRichDemoDb();
    final inboxCtrl = InboxSwipeController(db: db);
    await inboxCtrl.refresh();
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget wrapShell(ThemeMode mode) => ProviderScope(
          overrides: [
            v2DatabaseProvider.overrideWithValue(db),
            inboxSwipeControllerProvider.overrideWith((ref) => inboxCtrl),
            v2ChartsFilterProvider.overrideWith(
              (ref) => ChartsFilterState(anchorDate: anchor),
            ),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: V2Theme.light(),
            darkTheme: V2Theme.amoledDark(),
            themeMode: mode,
            home: const V2ShellScreen(),
          ),
        );

    // 01 Home Light (Phone 390x844)
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(wrapShell(ThemeMode.light));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/01_home_light.png'),
    );

    // 02 Home AMOLED Dark (Phone 390x844)
    await tester.pumpWidget(wrapShell(ThemeMode.dark));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/02_home_dark.png'),
    );

    // 10 Tablet Landscape Master-Detail (960x640)
    tester.view.physicalSize = const Size(960, 640);
    await tester.pumpWidget(wrapShell(ThemeMode.light));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/10_tablet_landscape.png'),
    );

    // 11 Desktop Window (NavigationRail + Dashboard + Chart + Inbox, 1440x900)
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(wrapShell(ThemeMode.light));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/11_desktop_window.png'),
    );

    await _safeCloseDb(tester, db);
  });

  testWidgets('03_tinder_swipe_idle & 04_tinder_swipe_drag & 05_quick_edit_sheet',
      (tester) async {
    final db = await _seedRichDemoDb();
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    // 03 Idle Tinder Stack showing Transfer Pair badge
    final inboxCtrl = InboxSwipeController(db: db);
    await inboxCtrl.refresh();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          v2DatabaseProvider.overrideWithValue(db),
          inboxSwipeControllerProvider.overrideWith((ref) => inboxCtrl),
          v2ChartsFilterProvider.overrideWith(
            (ref) => ChartsFilterState(anchorDate: anchor),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: V2Theme.light(),
          darkTheme: V2Theme.amoledDark(),
          themeMode: ThemeMode.light,
          home: const Scaffold(body: SafeArea(child: InboxSwipePage())),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/03_tinder_swipe_idle.png'),
    );

    // 04 Active Drag Right (+115px) showing tilt & approval indicator
    final deckFinder = find.byType(TinderCardSwiper);
    // Start slightly above center so pointer is on card body rather than action buttons
    final cardTopHalf = tester.getCenter(deckFinder).translate(0, -60);
    final gesture = await tester.startGesture(cardTopHalf);
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(96, -12));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/04_tinder_swipe_drag.png'),
    );
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // 05 QuickEditSheet opened on the current pending card
    if (find.text('Kiểm tra & lưu giao dịch').evaluate().isEmpty) {
      await tester.tapAt(cardTopHalf);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/05_quick_edit_sheet.png'),
    );

    await _safeCloseDb(tester, db);
  });

  testWidgets('07_charts_overview & 08_charts_drilldown', (tester) async {
    final db = await _seedRichDemoDb();
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 07 Charts Overview (full vertical showcase of all 5 charts + filters + wallet strip)
    tester.view.physicalSize = const Size(430, 2320);
    await tester.pumpWidget(
      wrapScope(db: db, child: const Scaffold(body: SafeArea(child: ChartsDashboardPage()))),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/07_charts_overview.png'),
    );

    // 08 Charts Drill-down Sheet
    tester.view.physicalSize = const Size(412, 892);
    await tester.pumpWidget(
      wrapScope(db: db, child: const Scaffold(body: SafeArea(child: ChartsDashboardPage()))),
    );
    await tester.pumpAndSettle();
    final sliceFinder = find.byKey(const ValueKey('donut_slice_food'));
    await tester.ensureVisible(sliceFinder);
    await tester.tap(sliceFinder);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$outPrefix/08_charts_drilldown.png'),
    );

    await _safeCloseDb(tester, db);
  });
}

import 'dart:convert';
import 'dart:math';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';

/// Backward-compatible wrapper that exits isolated Demo Mode cleanly.
Future<void> deletePreviewData({bool resetOnboard = false}) async {
  await DemoModeManager.exitDemoMode(startUsingApp: false);
}

/// Backward-compatible wrapper that enters isolated Demo Mode.
Future<void> generatePreviewData({int returnStep = 0}) async {
  await DemoModeManager.enterDemoMode(returnStep: returnStep);
}

/// Deterministic, realistic Vietnamese / VND (`₫`) dataset seeded exclusively
/// into the isolated `demo_db.sqlite` database.
///
/// Design invariants:
/// - ZERO legacy Cashew English/USD/EUR/BTC data.
/// - ZERO real bank names/logos, ZERO real stock tickers, ZERO real PII.
/// - All dates are computed relative to `now` across ~2 months.
/// - Budget math is guaranteed sane (`spent <= budget`, so `remaining >= 0`
///   and `remaining <= budget`).
Future<void> seedVietnameseDemoDatabase(
  FinanceDatabase db, {
  DateTime? referenceNow,
}) async {
  final now = referenceNow ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 12, 0);

  DateTime daysAgo(int d, {int hour = 12, int minute = 0}) =>
      DateTime(today.year, today.month, today.day, hour, minute)
          .subtract(Duration(days: d));

  // ---------------------------------------------------------------------------
  // 1. Wallets (Cash, generic Bank, Securities — all VND, decimals = 0)
  // ---------------------------------------------------------------------------
  const cashWalletPk = 'demo-wallet-cash';
  const bankWalletPk = 'demo-wallet-bank';
  const stockWalletPk = 'demo-wallet-stocks';

  final wallets = <WalletsCompanion>[
    WalletsCompanion.insert(
      walletPk: const Value(cashWalletPk),
      name: 'Tiền mặt',
      colour: const Value('ff2bd67b'),
      iconName: const Value('mi:account_balance_wallet'),
      order: 0,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
    ),
    WalletsCompanion.insert(
      walletPk: const Value(bankWalletPk),
      name: 'Ngân hàng (Mẫu)',
      colour: const Value('ff38bdf8'),
      iconName: const Value('mi:account_balance'),
      order: 1,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
    ),
    WalletsCompanion.insert(
      walletPk: const Value(stockWalletPk),
      name: 'Chứng khoán (Mẫu)',
      colour: const Value('ffc4acff'),
      iconName: const Value('mi:show_chart'),
      order: 2,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
    ),
  ];
  await db.batch((b) => b.insertAllOnConflictUpdate(db.wallets, wallets));

  // Mark securities wallet metadata (no real broker brand).
  await db.into(db.walletStockConfigs).insertOnConflictUpdate(
        WalletStockConfigsCompanion.insert(
          walletPk: stockWalletPk,
          accountType: const Value('securities'),
          brokerBrandId: const Value(null),
          buyFeeRatePct: const Value(0.15),
          sellFeeRatePct: const Value(0.15),
          sellTaxRatePct: const Value(0.10),
          dividendTaxRatePct: const Value(5.0),
          excludeTradesFromSpending: const Value(true),
          countDividendAsIncome: const Value(true),
          updatedAt: now.toUtc(),
        ),
      );

  // ---------------------------------------------------------------------------
  // 2. Categories (Vietnamese, cohesive Pro palette)
  // ---------------------------------------------------------------------------
  const catBalanceAdjust = '0';
  const catDining = 'demo-cat-dining';
  const catGroceries = 'demo-cat-groceries';
  const catShopping = 'demo-cat-shopping';
  const catTransit = 'demo-cat-transit';
  const catBills = 'demo-cat-bills';
  const catEntertainment = 'demo-cat-entertainment';
  const catHealth = 'demo-cat-health';
  const catEducation = 'demo-cat-education';
  const catHousing = 'demo-cat-housing';
  const catSalary = 'demo-cat-salary';
  const catBonus = 'demo-cat-bonus';
  const catDividend = 'demo-cat-dividend';

  final categories = <CategoriesCompanion>[
    CategoriesCompanion.insert(
      categoryPk: const Value(catBalanceAdjust),
      name: 'Điều chỉnh số dư',
      colour: const Value('ff64748b'),
      iconName: const Value('mi:tune'),
      order: 99,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catDining),
      name: 'Ăn uống',
      colour: const Value('fff59e0b'),
      iconName: const Value('mi:restaurant'),
      order: 0,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catGroceries),
      name: 'Đi chợ & Siêu thị',
      colour: const Value('ff2bd67b'),
      iconName: const Value('mi:local_grocery_store'),
      order: 1,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catShopping),
      name: 'Mua sắm',
      colour: const Value('ffff7a90'),
      iconName: const Value('mi:shopping_bag'),
      order: 2,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catTransit),
      name: 'Di chuyển',
      colour: const Value('ff38bdf8'),
      iconName: const Value('mi:directions_car'),
      order: 3,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catBills),
      name: 'Hóa đơn & Tiện ích',
      colour: const Value('ffc4acff'),
      iconName: const Value('mi:receipt_long'),
      order: 4,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catEntertainment),
      name: 'Giải trí',
      colour: const Value('ffe392c2'),
      iconName: const Value('mi:movie'),
      order: 5,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catHealth),
      name: 'Sức khỏe',
      colour: const Value('ff10b981'),
      iconName: const Value('mi:medical_services'),
      order: 6,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catEducation),
      name: 'Học tập',
      colour: const Value('ff8fcbf0'),
      iconName: const Value('mi:school'),
      order: 7,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catHousing),
      name: 'Nhà cửa',
      colour: const Value('fff6b48f'),
      iconName: const Value('mi:home'),
      order: 8,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catSalary),
      name: 'Lương',
      colour: const Value('ff2bd67b'),
      iconName: const Value('mi:payments'),
      order: 9,
      income: const Value(true),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catBonus),
      name: 'Thưởng & Phụ cấp',
      colour: const Value('ffc3ff26'),
      iconName: const Value('mi:card_giftcard'),
      order: 10,
      income: const Value(true),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catDividend),
      name: 'Cổ tức & Đầu tư',
      colour: const Value('ffa995f2'),
      iconName: const Value('mi:trending_up'),
      order: 11,
      income: const Value(true),
    ),
  ];
  await db.batch((b) => b.insertAllOnConflictUpdate(db.categories, categories));

  // ---------------------------------------------------------------------------
  // 3. Savings Goals (Objectives)
  // ---------------------------------------------------------------------------
  const goalEmergencyPk = 'demo-goal-emergency';
  const goalTravelPk = 'demo-goal-travel';

  await db.batch((b) => b.insertAllOnConflictUpdate(db.objectives, [
        ObjectivesCompanion.insert(
          objectivePk: const Value(goalEmergencyPk),
          type: const Value(ObjectiveType.goal),
          name: 'Quỹ dự phòng',
          amount: 50000000,
          order: 0,
          colour: const Value('ff2bd67b'),
          iconName: const Value('mi:shield'),
          income: const Value(true),
          pinned: const Value(true),
          walletFk: const Value(bankWalletPk),
          endDate: Value(today.add(const Duration(days: 150))),
          dateCreated: Value(daysAgo(60)),
        ),
        ObjectivesCompanion.insert(
          objectivePk: const Value(goalTravelPk),
          type: const Value(ObjectiveType.goal),
          name: 'Du lịch cuối năm',
          amount: 18000000,
          order: 1,
          colour: const Value('ffc4acff'),
          iconName: const Value('mi:flight_takeoff'),
          income: const Value(true),
          pinned: const Value(true),
          walletFk: const Value(bankWalletPk),
          endDate: Value(today.add(const Duration(days: 90))),
          dateCreated: Value(daysAgo(55)),
        ),
      ]));

  // ---------------------------------------------------------------------------
  // 4. Transactions (~60 items across ~2 months, relative dates, mixed sources)
  // ---------------------------------------------------------------------------
  int txIdx = 0;
  TransactionsCompanion makeTx({
    required String name,
    required double amount, // negative = expense, positive = income
    required bool income,
    required String categoryFk,
    required String walletFk,
    required int daysBefore,
    int hour = 12,
    int minute = 0,
    String note = '',
    MethodAdded? methodAdded,
    TransactionSpecialType? type,
    int? periodLength,
    BudgetReoccurence? reoccurrence,
    String? objectiveFk,
  }) {
    txIdx++;
    final d = daysAgo(daysBefore, hour: hour, minute: minute);
    return TransactionsCompanion.insert(
      transactionPk: Value('demo-tx-${txIdx.toString().padLeft(3, '0')}'),
      name: name,
      amount: amount,
      note: note,
      categoryFk: categoryFk,
      walletFk: Value(walletFk),
      dateCreated: Value(d),
      dateTimeModified: Value(d),
      originalDateDue: Value(d),
      income: Value(income),
      paid: const Value(true),
      methodAdded: Value(methodAdded),
      type: Value(type),
      periodLength: Value(periodLength),
      reoccurrence: Value(reoccurrence),
      objectiveFk: Value(objectiveFk),
    );
  }

  final txs = <TransactionsCompanion>[
    // Opening capital & cash balances
    makeTx(
      name: 'Số dư tiền mặt ban đầu',
      amount: 3500000,
      income: true,
      categoryFk: catSalary,
      walletFk: cashWalletPk,
      daysBefore: 60,
      hour: 8,
      methodAdded: MethodAdded.preview,
    ),
    makeTx(
      name: 'Nạp vốn tài khoản chứng khoán',
      amount: 85000000,
      income: true,
      categoryFk: catDividend,
      walletFk: stockWalletPk,
      daysBefore: 58,
      hour: 9,
      note: 'Số dư mẫu dùng để minh họa biểu đồ danh mục.',
      methodAdded: MethodAdded.preview,
    ),

    // Month -2 Income
    makeTx(
      name: 'Lương tháng trước',
      amount: 24500000,
      income: true,
      categoryFk: catSalary,
      walletFk: bankWalletPk,
      daysBefore: 55,
      hour: 9,
      minute: 15,
      note: 'Tự động ghi nhận từ biến động số dư mẫu',
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: 'Thưởng dự án hoàn thành',
      amount: 3500000,
      income: true,
      categoryFk: catBonus,
      walletFk: bankWalletPk,
      daysBefore: 44,
      hour: 16,
      methodAdded: MethodAdded.notification,
    ),

    // Month -2 Recurring & Housing
    makeTx(
      name: 'Tiền thuê căn hộ',
      amount: -6500000,
      income: false,
      categoryFk: catHousing,
      walletFk: bankWalletPk,
      daysBefore: 54,
      hour: 10,
      type: TransactionSpecialType.subscription,
      periodLength: 1,
      reoccurrence: BudgetReoccurence.monthly,
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: 'Internet cáp quang',
      amount: -245000,
      income: false,
      categoryFk: catBills,
      walletFk: bankWalletPk,
      daysBefore: 51,
      hour: 14,
      type: TransactionSpecialType.subscription,
      periodLength: 1,
      reoccurrence: BudgetReoccurence.monthly,
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: 'Gói lưu trữ đám mây',
      amount: -59000,
      income: false,
      categoryFk: catBills,
      walletFk: bankWalletPk,
      daysBefore: 48,
      hour: 11,
      type: TransactionSpecialType.subscription,
      periodLength: 1,
      reoccurrence: BudgetReoccurence.monthly,
      methodAdded: MethodAdded.preview,
    ),
    makeTx(
      name: 'Thẻ tập thể dục tháng',
      amount: -450000,
      income: false,
      categoryFk: catHealth,
      walletFk: bankWalletPk,
      daysBefore: 46,
      hour: 17,
      type: TransactionSpecialType.subscription,
      periodLength: 1,
      reoccurrence: BudgetReoccurence.monthly,
      methodAdded: MethodAdded.preview,
    ),
    makeTx(
      name: 'Gói nghe nhạc trực tuyến',
      amount: -65000,
      income: false,
      categoryFk: catEntertainment,
      walletFk: bankWalletPk,
      daysBefore: 42,
      hour: 19,
      type: TransactionSpecialType.subscription,
      periodLength: 1,
      reoccurrence: BudgetReoccurence.monthly,
      methodAdded: MethodAdded.preview,
    ),

    // Month -2 Everyday Expenses
    makeTx(name: 'Cà phê sáng', amount: -45000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 57, hour: 8, minute: 20, methodAdded: MethodAdded.voice, note: 'Nhập nhanh bằng giọng nói'),
    makeTx(name: 'Siêu thị tuần 1', amount: -620000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 56, hour: 18, methodAdded: MethodAdded.receipt, note: 'Quét từ hóa đơn mua hàng'),
    makeTx(name: 'Cơm trưa văn phòng', amount: -55000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 55, hour: 12, minute: 15, methodAdded: MethodAdded.voice),
    makeTx(name: 'Đổ xăng xe máy', amount: -90000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 53, hour: 7, minute: 45, methodAdded: MethodAdded.voice),
    makeTx(name: 'Hóa đơn điện sinh hoạt', amount: -780000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 52, hour: 9, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Bún bò buổi sáng', amount: -50000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 50, hour: 8, methodAdded: MethodAdded.preview),
    makeTx(name: 'Mua áo sơ mi', amount: -480000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 49, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Xe công nghệ đi họp', amount: -78000, income: false, categoryFk: catTransit, walletFk: bankWalletPk, daysBefore: 47, hour: 14, methodAdded: MethodAdded.notification),
    makeTx(name: 'Siêu thị tuần 2', amount: -540000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 45, hour: 18, minute: 30, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Khóa học ngoại ngữ online', amount: -950000, income: false, categoryFk: catEducation, walletFk: bankWalletPk, daysBefore: 43, hour: 21, methodAdded: MethodAdded.notification),
    makeTx(name: 'Vé xem phim cuối tuần', amount: -220000, income: false, categoryFk: catEntertainment, walletFk: bankWalletPk, daysBefore: 41, hour: 19, minute: 40, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Ăn tối cùng gia đình', amount: -680000, income: false, categoryFk: catDining, walletFk: bankWalletPk, daysBefore: 40, hour: 19, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Mua thuốc cảm cúm', amount: -135000, income: false, categoryFk: catHealth, walletFk: cashWalletPk, daysBefore: 39, hour: 16, methodAdded: MethodAdded.voice),
    makeTx(name: 'Trà sữa chiều', amount: -58000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 38, hour: 15, methodAdded: MethodAdded.voice),
    makeTx(name: 'Nước sinh hoạt', amount: -145000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 37, hour: 10, methodAdded: MethodAdded.notification),
    makeTx(name: 'Siêu thị tuần 3', amount: -590000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 36, hour: 17, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Đổ xăng cuối tháng', amount: -85000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 35, hour: 8, methodAdded: MethodAdded.voice),
    makeTx(name: 'Cà phê làm việc', amount: -65000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 34, hour: 10, methodAdded: MethodAdded.preview),
    makeTx(name: 'Mua sách kỹ năng', amount: -210000, income: false, categoryFk: catEducation, walletFk: bankWalletPk, daysBefore: 33, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Gửi tiết kiệm dự phòng (tháng trước)', amount: 15000000, income: true, categoryFk: catSalary, walletFk: bankWalletPk, daysBefore: 32, hour: 10, objectiveFk: goalEmergencyPk, methodAdded: MethodAdded.preview),
    makeTx(name: 'Tích lũy du lịch (tháng trước)', amount: 4000000, income: true, categoryFk: catBonus, walletFk: bankWalletPk, daysBefore: 31, hour: 11, objectiveFk: goalTravelPk, methodAdded: MethodAdded.preview),
    makeTx(name: 'Phở sáng cuối tuần', amount: -60000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 30, hour: 8, methodAdded: MethodAdded.voice),

    // Current Month Income
    makeTx(
      name: 'Lương tháng này',
      amount: 25500000,
      income: true,
      categoryFk: catSalary,
      walletFk: bankWalletPk,
      daysBefore: 25,
      hour: 9,
      minute: 10,
      note: 'Nhận lương định kỳ (dữ liệu mẫu)',
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: 'Thu nhập thiết kế tự do',
      amount: 4800000,
      income: true,
      categoryFk: catBonus,
      walletFk: bankWalletPk,
      daysBefore: 16,
      hour: 15,
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: 'Cổ tức tiền mặt mã QNT (Mẫu)',
      amount: 760000,
      income: true,
      categoryFk: catDividend,
      walletFk: stockWalletPk,
      daysBefore: 11,
      hour: 10,
      note: 'Cổ phiếu hư cấu chỉ dùng minh họa',
      methodAdded: MethodAdded.preview,
    ),

    // Current Month Savings Goals contributions (totaling reasonable % progress)
    makeTx(
      name: 'Tích lũy quỹ dự phòng',
      amount: 15000000,
      income: true,
      categoryFk: catSalary,
      walletFk: bankWalletPk,
      daysBefore: 22,
      hour: 11,
      objectiveFk: goalEmergencyPk,
      methodAdded: MethodAdded.preview,
    ),
    makeTx(
      name: 'Tích lũy du lịch cuối năm',
      amount: 4100000,
      income: true,
      categoryFk: catBonus,
      walletFk: bankWalletPk,
      daysBefore: 14,
      hour: 13,
      objectiveFk: goalTravelPk,
      methodAdded: MethodAdded.preview,
    ),

    // Current Month Expenses (kept realistic & under monthly budget)
    makeTx(name: 'Tiền thuê căn hộ', amount: -6500000, income: false, categoryFk: catHousing, walletFk: bankWalletPk, daysBefore: 24, hour: 10, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.notification),
    makeTx(name: 'Internet cáp quang', amount: -245000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 21, hour: 14, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.notification),
    makeTx(name: 'Siêu thị đầu tháng', amount: -710000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 20, hour: 18, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Đổ xăng xe máy', amount: -95000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 19, hour: 8, methodAdded: MethodAdded.voice),
    makeTx(name: 'Bánh mì & cà phê', amount: -48000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 18, hour: 7, minute: 50, methodAdded: MethodAdded.voice),
    makeTx(name: 'Hóa đơn điện', amount: -820000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 17, hour: 10, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Cơm tấm trưa', amount: -55000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 15, hour: 12, methodAdded: MethodAdded.voice),
    makeTx(name: 'Mua giày chạy bộ', amount: -1150000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 13, hour: 19, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Gói lưu trữ đám mây', amount: -59000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 12, hour: 11, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.preview),
    makeTx(name: 'Đi taxi sân bay mẫu', amount: -185000, income: false, categoryFk: catTransit, walletFk: bankWalletPk, daysBefore: 11, hour: 17, methodAdded: MethodAdded.notification),
    makeTx(name: 'Siêu thị cuối tuần', amount: -580000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 10, hour: 18, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Thẻ tập thể dục tháng', amount: -450000, income: false, categoryFk: catHealth, walletFk: bankWalletPk, daysBefore: 9, hour: 17, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.preview),
    makeTx(name: 'Bún chả trưa', amount: -60000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 8, hour: 12, minute: 30, methodAdded: MethodAdded.voice),
    makeTx(name: 'Khám răng định kỳ', amount: -380000, income: false, categoryFk: catHealth, walletFk: bankWalletPk, daysBefore: 7, hour: 16, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Gói nghe nhạc trực tuyến', amount: -65000, income: false, categoryFk: catEntertainment, walletFk: bankWalletPk, daysBefore: 6, hour: 19, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.preview),
    makeTx(name: 'Ăn lẩu nhóm bạn', amount: -520000, income: false, categoryFk: catDining, walletFk: bankWalletPk, daysBefore: 5, hour: 19, minute: 45, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Xe công nghệ trời mưa', amount: -68000, income: false, categoryFk: catTransit, walletFk: bankWalletPk, daysBefore: 4, hour: 18, methodAdded: MethodAdded.notification),
    makeTx(name: 'Mua đồ gia dụng nhỏ', amount: -320000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 3, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Cà phê chiều làm việc', amount: -55000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 2, hour: 14, minute: 20, methodAdded: MethodAdded.voice),
    makeTx(name: 'Mua trái cây tươi', amount: -165000, income: false, categoryFk: catGroceries, walletFk: cashWalletPk, daysBefore: 2, hour: 17, methodAdded: MethodAdded.voice),
    makeTx(name: 'Đổ xăng tuần này', amount: -90000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 1, hour: 8, minute: 15, methodAdded: MethodAdded.voice),
    makeTx(name: 'Cơm văn phòng hôm nay', amount: -52000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 0, hour: 12, minute: 10, methodAdded: MethodAdded.voice),
    makeTx(name: 'Trà đào giải khát', amount: -39000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 0, hour: 15, minute: 0, methodAdded: MethodAdded.notification),
    makeTx(name: 'Rạp phim cuối tuần', amount: -190000, income: false, categoryFk: catEntertainment, walletFk: bankWalletPk, daysBefore: 1, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Mua tai nghe phổ thông', amount: -420000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 4, hour: 13, methodAdded: MethodAdded.receipt),
    makeTx(name: 'Hóa đơn nước', amount: -155000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 6, hour: 9, methodAdded: MethodAdded.notification),
    makeTx(name: 'Khóa đọc sách điện tử', amount: -199000, income: false, categoryFk: catEducation, walletFk: bankWalletPk, daysBefore: 8, hour: 21, methodAdded: MethodAdded.notification),
  ];

  await db.batch((b) => b.insertAllOnConflictUpdate(db.transactions, txs));

  // ---------------------------------------------------------------------------
  // 5. Realistic Budgets (remaining <= budget guaranteed!)
  // ---------------------------------------------------------------------------
  final monthStart = DateTime(today.year, today.month, 1);
  final monthEnd = DateTime(today.year, today.month + 1, 0, 23, 59, 59);
  await db.batch((b) => b.insertAllOnConflictUpdate(db.budgets, [
        BudgetsCompanion.insert(
          budgetPk: const Value('demo-budget-monthly'),
          name: 'Chi tiêu tháng này',
          amount: 20000000,
          colour: const Value('ffc3ff26'),
          startDate: monthStart,
          endDate: monthEnd,
          periodLength: 1,
          reoccurrence: const Value(BudgetReoccurence.monthly),
          pinned: const Value(true),
          order: 0,
          walletFk: const Value('0'),
          walletFks: const Value([cashWalletPk, bankWalletPk]),
          dateCreated: Value(daysAgo(60)),
        ),
        BudgetsCompanion.insert(
          budgetPk: const Value('demo-budget-dining'),
          name: 'Ăn uống & Cà phê',
          amount: 3500000,
          colour: const Value('fff59e0b'),
          startDate: monthStart,
          endDate: monthEnd,
          periodLength: 1,
          reoccurrence: const Value(BudgetReoccurence.monthly),
          categoryFks: const Value([catDining]),
          pinned: const Value(true),
          order: 1,
          walletFk: const Value('0'),
          dateCreated: Value(daysAgo(60)),
        ),
        BudgetsCompanion.insert(
          budgetPk: const Value('demo-budget-transit'),
          name: 'Di chuyển',
          amount: 1500000,
          colour: const Value('ff38bdf8'),
          startDate: monthStart,
          endDate: monthEnd,
          periodLength: 1,
          reoccurrence: const Value(BudgetReoccurence.monthly),
          categoryFks: const Value([catTransit]),
          pinned: const Value(false),
          order: 2,
          walletFk: const Value('0'),
          dateCreated: Value(daysAgo(60)),
        ),
      ]));

  // ---------------------------------------------------------------------------
  // 6. Securities Portfolio (FICTIONAL tickers only — offline cached charts!)
  // ---------------------------------------------------------------------------
  final stockDefs = <({
    String symbol,
    String name,
    String shortName,
    String board,
    double buyPrice,
    double currentPrice,
    double refPrice,
    int qty,
    int buyDaysAgo,
  })>[
    (
      symbol: 'QNT',
      name: 'Công ty Mẫu Quantum (Hư cấu)',
      shortName: 'Quantum Mẫu',
      board: 'HSX',
      buyPrice: 42000,
      currentPrice: 46800,
      refPrice: 45900,
      qty: 400,
      buyDaysAgo: 50,
    ),
    (
      symbol: 'LMA',
      name: 'Tập đoàn Mẫu Lumina (Hư cấu)',
      shortName: 'Lumina Mẫu',
      board: 'HSX',
      buyPrice: 28500,
      currentPrice: 30200,
      refPrice: 30500,
      qty: 500,
      buyDaysAgo: 45,
    ),
    (
      symbol: 'VTR',
      name: 'Công nghệ Mẫu Vectora (Hư cấu)',
      shortName: 'Vectora Mẫu',
      board: 'HNX',
      buyPrice: 19800,
      currentPrice: 21100,
      refPrice: 20700,
      qty: 600,
      buyDaysAgo: 35,
    ),
    (
      symbol: 'SGL',
      name: 'Năng lượng Mẫu Solgrid (Hư cấu)',
      shortName: 'Solgrid Mẫu',
      board: 'HSX',
      buyPrice: 15200,
      currentPrice: 14900,
      refPrice: 15000,
      qty: 700,
      buyDaysAgo: 20,
    ),
  ];

  final rng = Random(20261225);
  final symbolRows = <StockSymbolsCacheCompanion>[];
  final quoteRows = <StockQuotesCacheCompanion>[];
  final tradeRows = <StockTradesCompanion>[];
  final ohlcvRows = <StockOhlcvCacheCompanion>[];

  for (final s in stockDefs) {
    symbolRows.add(
      StockSymbolsCacheCompanion.insert(
        symbol: s.symbol,
        organName: s.name,
        organShortName: Value(s.shortName),
        board: s.board,
        stockType: 'STOCK',
        updatedAt: now.toUtc(),
      ),
    );
    final diff = s.currentPrice - s.refPrice;
    final pct = s.refPrice > 0 ? (diff / s.refPrice) * 100 : 0.0;
    quoteRows.add(
      StockQuotesCacheCompanion.insert(
        symbol: s.symbol,
        isIndex: const Value(false),
        price: s.currentPrice,
        refPrice: Value(s.refPrice),
        ceilingPrice: Value((s.refPrice * 1.07).roundToDouble()),
        floorPrice: Value((s.refPrice * 0.93).roundToDouble()),
        openPrice: Value(s.refPrice),
        highPrice: Value(max(s.currentPrice, s.refPrice) + 400),
        lowPrice: Value(min(s.currentPrice, s.refPrice) - 350),
        change: Value(diff),
        changePct: Value(pct),
        volume: Value(180000 + rng.nextInt(450000)),
        source: 'demo_seed',
        marketTime: Value(now.toUtc()),
        fetchedAt: now.toUtc(),
      ),
    );

    final gross = (s.qty * s.buyPrice).round();
    final fee = (gross * 0.0015).round();
    final execAt = daysAgo(s.buyDaysAgo, hour: 10, minute: 15);
    tradeRows.add(
      StockTradesCompanion.insert(
        id: 'demo-trade-buy-${s.symbol.toLowerCase()}',
        walletFk: stockWalletPk,
        symbol: s.symbol,
        side: 'buy',
        quantity: Value(s.qty),
        priceVnd: Value(s.buyPrice.round()),
        grossAmountVnd: Value(gross),
        feeVnd: Value(fee),
        taxVnd: const Value(0),
        syncCash: const Value(true),
        executedAt: execAt,
        settleAt: Value(execAt.add(const Duration(days: 2))),
        note: const Value('Lệnh mua mẫu (mã cổ phiếu hư cấu)'),
        createdAt: execAt,
        updatedAt: execAt,
      ),
    );

    // 30 daily OHLCV candles for crisp offline chart rendering
    final candles = <Map<String, dynamic>>[];
    double cursor = s.buyPrice * 0.98;
    for (int i = 29; i >= 0; i--) {
      final d = daysAgo(i, hour: 15);
      final targetRatio = (29 - i) / 29.0;
      final drift =
          (s.currentPrice - cursor) * 0.16 + (rng.nextDouble() - 0.45) * 650;
      final open = cursor;
      final close = i == 0
          ? s.currentPrice
          : max(10000.0, cursor + drift + targetRatio * 80);
      final high = max(open, close) + 200 + rng.nextInt(400);
      final low = min(open, close) - 200 - rng.nextInt(350);
      candles.add({
        't': d.millisecondsSinceEpoch ~/ 1000,
        'o': open.roundToDouble(),
        'h': high.roundToDouble(),
        'l': low.roundToDouble(),
        'c': close.roundToDouble(),
        'v': 120000 + rng.nextInt(300000),
      });
      cursor = close;
    }
    ohlcvRows.add(
      StockOhlcvCacheCompanion.insert(
        cacheKey: '${s.symbol}|1D',
        symbol: s.symbol,
        resolution: '1D',
        candlesJson: jsonEncode(candles),
        source: 'demo_seed',
        fetchedAt: now.toUtc(),
      ),
    );
  }

  // Cash dividend sample on fictional ticker QNT
  final divDate = daysAgo(11, hour: 10);
  tradeRows.add(
    StockTradesCompanion.insert(
      id: 'demo-trade-div-qnt',
      walletFk: stockWalletPk,
      symbol: 'QNT',
      side: 'cash_dividend',
      quantity: const Value(400),
      priceVnd: const Value(2000),
      grossAmountVnd: const Value(800000),
      feeVnd: const Value(0),
      taxVnd: const Value(40000),
      syncCash: const Value(true),
      executedAt: divDate,
      note: const Value('Cổ tức tiền mặt mẫu (QNT hư cấu)'),
      createdAt: divDate,
      updatedAt: divDate,
    ),
  );

  // Market index mock (clearly labeled demo seed)
  quoteRows.add(
    StockQuotesCacheCompanion.insert(
      symbol: 'VNINDEX',
      isIndex: const Value(true),
      price: 1285.4,
      refPrice: const Value(1278.9),
      change: const Value(6.5),
      changePct: const Value(0.51),
      volume: const Value(580000000),
      source: 'demo_seed',
      marketTime: Value(now.toUtc()),
      fetchedAt: now.toUtc(),
    ),
  );

  await db.batch((b) {
    b.insertAllOnConflictUpdate(db.stockSymbolsCache, symbolRows);
    b.insertAllOnConflictUpdate(db.stockQuotesCache, quoteRows);
    b.insertAllOnConflictUpdate(db.stockTrades, tradeRows);
    b.insertAllOnConflictUpdate(db.stockOhlcvCache, ohlcvRows);
  });

  // 30-day portfolio snapshot curve for smooth net worth charting
  final snapshots = <PortfolioDailySnapshotsCompanion>[];
  for (int i = 29; i >= 0; i--) {
    final d = daysAgo(i);
    final dateIso =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final progress = (29 - i) / 29.0;
    final marketVal = (54500000 + progress * 2410000 + sin(i * 0.6) * 420000)
        .round();
    snapshots.add(
      PortfolioDailySnapshotsCompanion.insert(
        snapshotKey: '$stockWalletPk|$dateIso',
        walletPk: stockWalletPk,
        dateIso: dateIso,
        cashVnd: 28000000,
        stockMarketValueVnd: marketVal,
        costBasisVnd: 54500000,
        marginDebtVnd: 0,
        updatedAt: d.toUtc(),
      ),
    );
  }
  await db.batch(
      (b) => b.insertAllOnConflictUpdate(db.portfolioDailySnapshots, snapshots));

  // ---------------------------------------------------------------------------
  // 7. Pending Transactions (Inbox Swipe demo items)
  // ---------------------------------------------------------------------------
  await db.batch((b) => b.insertAllOnConflictUpdate(db.pendingTransactions, [
        PendingTransactionsCompanion.insert(
          id: 'demo-pending-1',
          source: 'notification',
          rawAppPkg: const Value('demo.bank.sample'),
          merchantOrTitle: 'Cà phê Rang Xay',
          amountMinor: 55000,
          direction: 'expense',
          suggestedWalletId: const Value(bankWalletPk),
          suggestedCategoryId: const Value(catDining),
          confidence: const Value(0.94),
          dedupeHash: 'demo-hash-1',
          status: const Value('pending'),
          occurredAt: daysAgo(0, hour: 9, minute: 35),
          createdAt: daysAgo(0, hour: 9, minute: 35),
          sanitizedSnippet: 'GD -55.000đ tại Cà phê Rang Xay (Thông báo mẫu)',
        ),
        PendingTransactionsCompanion.insert(
          id: 'demo-pending-2',
          source: 'ocr',
          merchantOrTitle: 'Siêu thị Tiện Lợi',
          amountMinor: 315000,
          direction: 'expense',
          suggestedWalletId: const Value(bankWalletPk),
          suggestedCategoryId: const Value(catGroceries),
          confidence: const Value(0.91),
          dedupeHash: 'demo-hash-2',
          status: const Value('pending'),
          occurredAt: daysAgo(0, hour: 11, minute: 10),
          createdAt: daysAgo(0, hour: 11, minute: 10),
          sanitizedSnippet: 'Hóa đơn quét OCR mẫu • Tổng thanh toán 315.000đ',
        ),
        PendingTransactionsCompanion.insert(
          id: 'demo-pending-3',
          source: 'notification',
          rawAppPkg: const Value('demo.bank.sample'),
          merchantOrTitle: 'Hoàn tiền mua sắm',
          amountMinor: 120000,
          direction: 'income',
          suggestedWalletId: const Value(bankWalletPk),
          suggestedCategoryId: const Value(catBonus),
          confidence: const Value(0.89),
          dedupeHash: 'demo-hash-3',
          status: const Value('pending'),
          occurredAt: daysAgo(1, hour: 16, minute: 45),
          createdAt: daysAgo(1, hour: 16, minute: 45),
          sanitizedSnippet: 'GD +120.000đ Hoàn tiền khuyến mãi (Thông báo mẫu)',
        ),
      ]));

  // ---------------------------------------------------------------------------
  // 8. Sample Offline Plugin (matches `plugin_samples/offline_sandbox_demo`)
  // ---------------------------------------------------------------------------
  const pluginManifest = {
    'id': 'offline-sandbox-demo',
    'name': 'Sổ tay Offline (Plugin Mẫu)',
    'version': '1.0.0',
    'description':
        'Ghi chú & danh sách việc cần làm cá nhân chạy hoàn toàn offline trong vùng cô lập riêng, không đọc sổ tài chính.',
    'entry': 'index.html',
    'permissions': ['storage.own', 'theme.read'],
    'networkDomains': <String>[],
    'author': 'EZWallet',
  };
  await db.into(db.installedPlugins).insertOnConflictUpdate(
        InstalledPluginsCompanion.insert(
          pluginId: 'offline-sandbox-demo',
          name: 'Sổ tay Offline (Plugin Mẫu)',
          activeVersion: '1.0.0',
          installState: const Value('active'),
          activeVerified: const Value(true),
          enabled: const Value(true),
          manifestJson: jsonEncode(pluginManifest),
          packageSha256: 'demo-offline-sandbox-sha256',
          installedAt: Value(daysAgo(10)),
          updatedAt: Value(daysAgo(10)),
        ),
      );
  final sampleNote = jsonEncode({
    'items': [
      {'text': 'Kiểm tra ngân sách cuối tuần', 'done': true},
      {'text': 'Soát lại danh mục cổ phiếu mẫu QNT/LMA', 'done': false},
    ]
  });
  await db.into(db.pluginStorageEntries).insertOnConflictUpdate(
        PluginStorageEntriesCompanion.insert(
          pluginId: 'offline-sandbox-demo',
          storageKey: 'notes',
          valueJson: sampleNote,
          byteSize: utf8.encode(sampleNote).length,
          updatedAt: Value(daysAgo(2)),
        ),
      );
}

/// Pinned high-contrast top banner shown whenever isolated Demo Mode is active.
/// Styled for Pro themes (Web3/OKX & Pocket Glass) and wraps cleanly to 2 rows
/// on narrow phones.
class PreviewDemoWarning extends StatelessWidget {
  const PreviewDemoWarning({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DemoModeManager.activeNotifier,
      builder: (context, active, _) {
        if (!active && !DemoModeManager.isActive) {
          return const SizedBox.shrink();
        }
        final pro = context.pro;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bgColor = pro.isPocket
            ? (isDark ? const Color(0xFF282036) : const Color(0xFF1A1622))
            : const Color(0xFF141A08);
        final borderColor = pro.isPocket
            ? const Color(0xFFC4ACFF).withOpacity(0.55)
            : const Color(0xFFC3FF26).withOpacity(0.65);
        final badgeAccent =
            pro.isPocket ? const Color(0xFFC4ACFF) : const Color(0xFFC3FF26);

        return Material(
          color: bgColor,
          elevation: 6,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: borderColor, width: 1.2),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: badgeAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Flexible(
                          child: Text(
                            'Đang xem chế độ demo',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.45),
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                          ),
                          onPressed: () async {
                            await DemoModeManager.exitDemoMode(
                              startUsingApp: false,
                            );
                          },
                          child: const Text(
                            'Thoát demo',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: badgeAccent,
                            foregroundColor: const Color(0xFF0A0B0D),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                          ),
                          onPressed: () async {
                            await DemoModeManager.exitDemoMode(
                              startUsingApp: true,
                            );
                          },
                          child: const Text(
                            'Bắt đầu sử dụng',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Entry button shown for ALL locales on Onboarding (old `en`-only guard removed).
class PreviewDemoButton extends StatelessWidget {
  const PreviewDemoButton({
    required this.nextNavigation,
    this.returnStep = 0,
    this.label = 'Xem thử bản Demo',
    super.key,
  });

  final Function nextNavigation;
  final int returnStep;
  final String label;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: pro.textPrimary,
        side: BorderSide(color: pro.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      onPressed: () {
        openPopup(
          context,
          title: 'Xem thử chế độ Demo',
          description:
              'Mở không gian dữ liệu mẫu tiếng Việt (VND ₫) hoàn toàn tách biệt với dữ liệu thật. Đồng bộ Drive, thông báo thật và gọi AI sẽ tạm khóa trong Demo.',
          onCancel: () {
            popRoute(context);
          },
          onCancelLabel: 'Hủy',
          onSubmit: () {
            popRoute(context);
            nextNavigation(generatePreview: true, returnStep: returnStep);
          },
          onSubmitLabel: 'Mở Demo',
        );
      },
      icon: Icon(
        Icons.explore_outlined,
        size: 18,
        color: pro.brandLimeText,
      ),
      label: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Guards features disabled during isolated Demo Mode (Drive sync, backups,
/// restore, export, real notification listener, etc.).
Future<bool> checkLockedFeatureIfInDemoMode(BuildContext? context) async {
  if (!DemoModeManager.isActive) return true;
  if (context == null) return false;
  await openPopup(
    context,
    icon: Icons.shield_outlined,
    title: 'Đang tạm khóa trong chế độ Demo',
    description:
        'Tính năng đồng bộ Drive, sao lưu/xuất dữ liệu và API thật được tắt để bảo vệ dữ liệu của bạn. Thoát Demo để sử dụng đầy đủ.',
    onCancel: () {
      popRoute(context);
    },
    onCancelLabel: 'Tiếp tục xem Demo',
    onSubmit: () {
      popAllRoutes(context);
      DemoModeManager.exitDemoMode(startUsingApp: false);
    },
    onSubmitLabel: 'Thoát demo',
  );
  return false;
}

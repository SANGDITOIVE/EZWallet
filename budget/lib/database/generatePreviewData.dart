import 'dart:convert';
import 'dart:math';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/demo_feature_tour.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/main.dart';
import 'package:budget/widgets/navigationFramework.dart';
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
  bool isVietnamese = true,
}) async {
  final vi = isVietnamese;
  String l(String viText, String enText) => vi ? viText : enText;
  final now = referenceNow ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 12, 0);

  DateTime daysAgo(int d, {int hour = 12, int minute = 0}) =>
      DateTime(today.year, today.month, today.day, hour, minute)
          .subtract(Duration(days: d));

  // ---------------------------------------------------------------------------
  // 1. Wallets (Cash, generic Bank, Savings, Securities — all VND, decimals = 0)
  // ---------------------------------------------------------------------------
  const cashWalletPk = 'demo-wallet-cash';
  const bankWalletPk = 'demo-wallet-bank';
  const savingsWalletPk = 'demo-wallet-savings';
  const stockWalletPk = 'demo-wallet-stocks';

  final demoDisplays = Value<List<HomePageWidgetDisplay>>([
    HomePageWidgetDisplay.WalletSwitcher,
    HomePageWidgetDisplay.WalletList,
    HomePageWidgetDisplay.NetWorth,
  ]);

  final wallets = <WalletsCompanion>[
    WalletsCompanion.insert(
      walletPk: const Value(cashWalletPk),
      name: l('Tiền mặt', 'Cash'),
      colour: const Value('ff2bd67b'),
      iconName: const Value('mi:account_balance_wallet'),
      order: 0,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
      homePageWidgetDisplay: demoDisplays,
    ),
    WalletsCompanion.insert(
      walletPk: const Value(bankWalletPk),
      name: l('Tài khoản ngân hàng', 'Bank account'),
      colour: const Value('ff38bdf8'),
      iconName: const Value('mi:account_balance'),
      order: 1,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
      homePageWidgetDisplay: demoDisplays,
    ),
    WalletsCompanion.insert(
      walletPk: const Value(savingsWalletPk),
      name: l('Quỹ tiết kiệm', 'Savings fund'),
      colour: const Value('fff59e0b'),
      iconName: const Value('mi:savings'),
      order: 2,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
      homePageWidgetDisplay: demoDisplays,
    ),
    WalletsCompanion.insert(
      walletPk: const Value(stockWalletPk),
      name: l('Ví chứng khoán', 'Stock wallet'),
      colour: const Value('ffc4acff'),
      iconName: const Value('mi:show_chart'),
      order: 3,
      currency: const Value('vnd'),
      decimals: const Value(0),
      dateCreated: Value(daysAgo(75)),
      homePageWidgetDisplay: demoDisplays,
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
      name: l('Điều chỉnh số dư', 'Balance adjustment'),
      colour: const Value('ff64748b'),
      iconName: const Value('mi:tune'),
      order: 99,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catDining),
      name: l('Ăn uống', 'Dining'),
      colour: const Value('fff59e0b'),
      iconName: const Value('mi:restaurant'),
      order: 0,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catGroceries),
      name: l('Đi chợ & Siêu thị', 'Groceries'),
      colour: const Value('ff2bd67b'),
      iconName: const Value('mi:local_grocery_store'),
      order: 1,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catShopping),
      name: l('Mua sắm', 'Shopping'),
      colour: const Value('ffff7a90'),
      iconName: const Value('mi:shopping_bag'),
      order: 2,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catTransit),
      name: l('Di chuyển', 'Transport'),
      colour: const Value('ff38bdf8'),
      iconName: const Value('mi:directions_car'),
      order: 3,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catBills),
      name: l('Hóa đơn & Tiện ích', 'Bills & utilities'),
      colour: const Value('ffc4acff'),
      iconName: const Value('mi:receipt_long'),
      order: 4,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catEntertainment),
      name: l('Giải trí', 'Entertainment'),
      colour: const Value('ffe392c2'),
      iconName: const Value('mi:movie'),
      order: 5,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catHealth),
      name: l('Sức khỏe', 'Health'),
      colour: const Value('ff10b981'),
      iconName: const Value('mi:medical_services'),
      order: 6,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catEducation),
      name: l('Học tập', 'Education'),
      colour: const Value('ff8fcbf0'),
      iconName: const Value('mi:school'),
      order: 7,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catHousing),
      name: l('Nhà cửa', 'Housing'),
      colour: const Value('fff6b48f'),
      iconName: const Value('mi:home'),
      order: 8,
      income: const Value(false),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catSalary),
      name: l('Lương', 'Salary'),
      colour: const Value('ff2bd67b'),
      iconName: const Value('mi:payments'),
      order: 9,
      income: const Value(true),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catBonus),
      name: l('Thưởng & Phụ cấp', 'Bonus'),
      colour: const Value('ffc3ff26'),
      iconName: const Value('mi:card_giftcard'),
      order: 10,
      income: const Value(true),
    ),
    CategoriesCompanion.insert(
      categoryPk: const Value(catDividend),
      name: l('Cổ tức & Đầu tư', 'Dividends'),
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
          name: l('Quỹ dự phòng', 'Emergency fund'),
          amount: 50000000,
          order: 0,
          colour: const Value('ff2bd67b'),
          iconName: const Value('mi:shield'),
          income: const Value(true),
          pinned: const Value(true),
          walletFk: const Value(savingsWalletPk),
          endDate: Value(today.add(const Duration(days: 150))),
          dateCreated: Value(daysAgo(60)),
        ),
        ObjectivesCompanion.insert(
          objectivePk: const Value(goalTravelPk),
          type: const Value(ObjectiveType.goal),
          name: l('Du lịch cuối năm', 'Year-end trip'),
          amount: 18000000,
          order: 1,
          colour: const Value('ffc4acff'),
          iconName: const Value('mi:flight_takeoff'),
          income: const Value(true),
          pinned: const Value(true),
          walletFk: const Value(savingsWalletPk),
          endDate: Value(today.add(const Duration(days: 90))),
          dateCreated: Value(daysAgo(55)),
        ),
      ]));

  // ---------------------------------------------------------------------------
  // 4. Transactions (69 items across ~2 months, relative dates, mixed sources)
  // ---------------------------------------------------------------------------
  const budgetMonthlyPk = 'demo-budget-monthly';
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
    String? transactionPkOverride,
    String? pairedTransactionFk,
    List<String>? budgetFksExclude,
  }) {
    txIdx++;
    final d = daysAgo(daysBefore, hour: hour, minute: minute);
    return TransactionsCompanion.insert(
      transactionPk: Value(
        transactionPkOverride ?? 'demo-tx-${txIdx.toString().padLeft(3, '0')}',
      ),
      pairedTransactionFk: Value(pairedTransactionFk),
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
      budgetFksExclude: Value(budgetFksExclude),
    );
  }

  /// Creates a paired inter-wallet transfer ordered so the incoming leg is
  /// inserted BEFORE the outgoing leg (satisfies SQLite FK on
  /// `pairedTransactionFk`). Both legs are excluded from income/expense totals
  /// and budgets via `categoryFk: '0'` and `budgetFksExclude`.
  final transferIncoming = <TransactionsCompanion>[];
  final transferOutgoing = <TransactionsCompanion>[];
  int transferPairIdx = 0;
  void addTransferPair({
    required String fromWalletPk,
    required String toWalletPk,
    required double amount,
    required String label,
    required String note,
    required int daysBefore,
    int hour = 10,
    int minute = 0,
    String? objectiveFk,
  }) {
    transferPairIdx++;
    final idBase = 'demo-tx-trf-${transferPairIdx.toString().padLeft(2, '0')}';
    final inPk = '$idBase-in';
    final outPk = '$idBase-out';
    const excludedTags = ['transfer_excluded', budgetMonthlyPk];

    transferIncoming.add(
      makeTx(
        transactionPkOverride: inPk,
        name: label,
        amount: amount.abs(),
        income: true,
        categoryFk: catBalanceAdjust,
        walletFk: toWalletPk,
        daysBefore: daysBefore,
        hour: hour,
        minute: minute + 1,
        note: note,
        objectiveFk: objectiveFk,
        budgetFksExclude: excludedTags,
        methodAdded: MethodAdded.preview,
      ),
    );
    transferOutgoing.add(
      makeTx(
        transactionPkOverride: outPk,
        pairedTransactionFk: inPk,
        name: label,
        amount: -amount.abs(),
        income: false,
        categoryFk: catBalanceAdjust,
        walletFk: fromWalletPk,
        daysBefore: daysBefore,
        hour: hour,
        minute: minute,
        note: note,
        budgetFksExclude: excludedTags,
        methodAdded: MethodAdded.preview,
      ),
    );
  }

  addTransferPair(
    fromWalletPk: bankWalletPk,
    toWalletPk: savingsWalletPk,
    amount: 10000000,
    label: l('Chuyển sang quỹ tiết kiệm', 'Transfer to savings fund'),
    note: l(
      'Tài khoản ngân hàng → Quỹ tiết kiệm',
      'Bank account → Savings fund',
    ),
    daysBefore: 38,
    hour: 10,
    objectiveFk: goalTravelPk,
  );
  addTransferPair(
    fromWalletPk: bankWalletPk,
    toWalletPk: stockWalletPk,
    amount: 6000000,
    label: l('Chuyển vốn sang ví chứng khoán', 'Transfer to stock wallet'),
    note: l(
      'Tài khoản ngân hàng → Ví chứng khoán',
      'Bank account → Stock wallet',
    ),
    daysBefore: 27,
    hour: 9,
  );
  addTransferPair(
    fromWalletPk: bankWalletPk,
    toWalletPk: savingsWalletPk,
    amount: 8000000,
    label: l('Tích lũy quỹ dự phòng', 'Emergency fund transfer'),
    note: l(
      'Tài khoản ngân hàng → Quỹ tiết kiệm',
      'Bank account → Savings fund',
    ),
    daysBefore: 14,
    hour: 11,
    objectiveFk: goalEmergencyPk,
  );
  addTransferPair(
    fromWalletPk: bankWalletPk,
    toWalletPk: cashWalletPk,
    amount: 1500000,
    label: l('Rút tiền mặt chi tiêu', 'Cash withdrawal transfer'),
    note: l(
      'Tài khoản ngân hàng → Tiền mặt',
      'Bank account → Cash',
    ),
    daysBefore: 5,
    hour: 16,
  );

  final txs = <TransactionsCompanion>[
    // Opening balances (realistic & distinct across all 4 wallets)
    makeTx(
      name: l('Số dư tiền mặt ban đầu', 'Opening cash balance'),
      amount: 3500000,
      income: true,
      categoryFk: catSalary,
      walletFk: cashWalletPk,
      daysBefore: 60,
      hour: 8,
      methodAdded: MethodAdded.preview,
    ),
    makeTx(
      name: l('Số dư quỹ tiết kiệm ban đầu', 'Opening savings balance'),
      amount: 28000000,
      income: true,
      categoryFk: catSalary,
      walletFk: savingsWalletPk,
      daysBefore: 59,
      hour: 8,
      objectiveFk: goalEmergencyPk,
      methodAdded: MethodAdded.preview,
    ),
    makeTx(
      name: l('Tiền mặt tài khoản chứng khoán', 'Stock account cash balance'),
      amount: 22000000,
      income: true,
      categoryFk: catDividend,
      walletFk: stockWalletPk,
      daysBefore: 58,
      hour: 9,
      note: '',
      methodAdded: MethodAdded.preview,
    ),

    // Month -2 Income
    makeTx(
      name: l('Lương tháng trước', 'Last month salary'),
      amount: 24500000,
      income: true,
      categoryFk: catSalary,
      walletFk: bankWalletPk,
      daysBefore: 55,
      hour: 9,
      minute: 15,
      note: l('Ghi từ thông báo chuyển khoản', 'Logged from bank alert'),
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: l('Thưởng dự án hoàn thành', 'Project bonus'),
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
      name: l('Tiền thuê căn hộ', 'Apartment rent'),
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
      name: l('Internet cáp quang', 'Home internet'),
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
      name: l('Gói lưu trữ đám mây', 'Cloud storage plan'),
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
      name: l('Thẻ tập thể dục tháng', 'Gym membership'),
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
      name: l('Gói nghe nhạc trực tuyến', 'Music streaming'),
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
    makeTx(name: l('Cà phê sáng', 'Morning coffee'), amount: -45000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 57, hour: 8, minute: 20, methodAdded: MethodAdded.voice, note: l('Nhập bằng giọng nói', 'Logged by voice')),
    makeTx(name: l('Siêu thị tuần 1', 'Week 1 groceries'), amount: -620000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 56, hour: 18, methodAdded: MethodAdded.receipt, note: l('Quét từ hóa đơn', 'Scanned from receipt')),
    makeTx(name: l('Cơm trưa văn phòng', 'Office lunch'), amount: -55000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 55, hour: 12, minute: 15, methodAdded: MethodAdded.voice),
    makeTx(name: l('Đổ xăng xe máy', 'Motorbike fuel'), amount: -90000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 53, hour: 7, minute: 45, methodAdded: MethodAdded.voice),
    makeTx(name: l('Hóa đơn điện sinh hoạt', 'Electricity bill'), amount: -780000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 52, hour: 9, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Bún bò buổi sáng', 'Beef noodle soup'), amount: -50000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 50, hour: 8, methodAdded: MethodAdded.preview),
    makeTx(name: l('Mua áo sơ mi', 'Dress shirt'), amount: -480000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 49, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Xe công nghệ đi họp', 'Ride to meeting'), amount: -78000, income: false, categoryFk: catTransit, walletFk: bankWalletPk, daysBefore: 47, hour: 14, methodAdded: MethodAdded.notification),
    makeTx(name: l('Siêu thị tuần 2', 'Week 2 groceries'), amount: -540000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 45, hour: 18, minute: 30, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Khóa học ngoại ngữ online', 'Online language course'), amount: -950000, income: false, categoryFk: catEducation, walletFk: bankWalletPk, daysBefore: 43, hour: 21, methodAdded: MethodAdded.notification),
    makeTx(name: l('Vé xem phim cuối tuần', 'Weekend movie tickets'), amount: -220000, income: false, categoryFk: catEntertainment, walletFk: bankWalletPk, daysBefore: 41, hour: 19, minute: 40, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Ăn tối cùng gia đình', 'Family dinner'), amount: -680000, income: false, categoryFk: catDining, walletFk: bankWalletPk, daysBefore: 40, hour: 19, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Mua thuốc cảm cúm', 'Pharmacy'), amount: -135000, income: false, categoryFk: catHealth, walletFk: cashWalletPk, daysBefore: 39, hour: 16, methodAdded: MethodAdded.voice),
    makeTx(name: l('Trà sữa chiều', 'Afternoon milk tea'), amount: -58000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 38, hour: 15, methodAdded: MethodAdded.voice),
    makeTx(name: l('Nước sinh hoạt', 'Water bill'), amount: -145000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 37, hour: 10, methodAdded: MethodAdded.notification),
    makeTx(name: l('Siêu thị tuần 3', 'Week 3 groceries'), amount: -590000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 36, hour: 17, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Đổ xăng cuối tháng', 'End-of-month fuel'), amount: -85000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 35, hour: 8, methodAdded: MethodAdded.voice),
    makeTx(name: l('Cà phê làm việc', 'Work coffee'), amount: -65000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 34, hour: 10, methodAdded: MethodAdded.preview),
    makeTx(name: l('Mua sách kỹ năng', 'Skill book'), amount: -210000, income: false, categoryFk: catEducation, walletFk: bankWalletPk, daysBefore: 33, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Lãi tiết kiệm hàng tháng', 'Monthly savings interest'), amount: 210000, income: true, categoryFk: catDividend, walletFk: savingsWalletPk, daysBefore: 20, hour: 9, methodAdded: MethodAdded.notification),
    makeTx(name: l('Phở sáng cuối tuần', 'Weekend pho'), amount: -60000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 30, hour: 8, methodAdded: MethodAdded.voice),

    // Current Month Income
    makeTx(
      name: l('Lương tháng này', 'Monthly salary'),
      amount: 25500000,
      income: true,
      categoryFk: catSalary,
      walletFk: bankWalletPk,
      daysBefore: 25,
      hour: 9,
      minute: 10,
      note: '',
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: l('Thu nhập thiết kế tự do', 'Freelance design'),
      amount: 4800000,
      income: true,
      categoryFk: catBonus,
      walletFk: bankWalletPk,
      daysBefore: 16,
      hour: 15,
      methodAdded: MethodAdded.notification,
    ),
    makeTx(
      name: l('Cổ tức tiền mặt QNT', 'QNT cash dividend'),
      amount: 760000,
      income: true,
      categoryFk: catDividend,
      walletFk: stockWalletPk,
      daysBefore: 11,
      hour: 10,
      note: '',
      methodAdded: MethodAdded.preview,
    ),

    // Current Month Expenses (kept realistic & under monthly budget)
    makeTx(name: l('Tiền thuê căn hộ', 'Apartment rent'), amount: -6500000, income: false, categoryFk: catHousing, walletFk: bankWalletPk, daysBefore: 24, hour: 10, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.notification),
    makeTx(name: l('Internet cáp quang', 'Home internet'), amount: -245000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 21, hour: 14, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.notification),
    makeTx(name: l('Siêu thị đầu tháng', 'Early-month groceries'), amount: -710000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 20, hour: 18, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Đổ xăng xe máy', 'Motorbike fuel'), amount: -95000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 19, hour: 8, methodAdded: MethodAdded.voice),
    makeTx(name: l('Bánh mì & cà phê', 'Banh mi & coffee'), amount: -48000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 18, hour: 7, minute: 50, methodAdded: MethodAdded.voice),
    makeTx(name: l('Hóa đơn điện', 'Electricity bill'), amount: -820000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 17, hour: 10, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Cơm tấm trưa', 'Broken rice lunch'), amount: -55000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 15, hour: 12, methodAdded: MethodAdded.voice),
    makeTx(name: l('Mua giày chạy bộ', 'Running shoes'), amount: -1150000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 13, hour: 19, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Gói lưu trữ đám mây', 'Cloud storage plan'), amount: -59000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 12, hour: 11, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.preview),
    makeTx(name: l('Taxi sân bay', 'Airport taxi'), amount: -185000, income: false, categoryFk: catTransit, walletFk: bankWalletPk, daysBefore: 11, hour: 17, methodAdded: MethodAdded.notification),
    makeTx(name: l('Siêu thị cuối tuần', 'Weekend groceries'), amount: -580000, income: false, categoryFk: catGroceries, walletFk: bankWalletPk, daysBefore: 10, hour: 18, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Thẻ tập thể dục tháng', 'Gym membership'), amount: -450000, income: false, categoryFk: catHealth, walletFk: bankWalletPk, daysBefore: 9, hour: 17, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.preview),
    makeTx(name: l('Bún chả trưa', 'Grilled pork noodles'), amount: -60000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 8, hour: 12, minute: 30, methodAdded: MethodAdded.voice),
    makeTx(name: l('Khám răng định kỳ', 'Dental checkup'), amount: -380000, income: false, categoryFk: catHealth, walletFk: bankWalletPk, daysBefore: 7, hour: 16, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Gói nghe nhạc trực tuyến', 'Music streaming'), amount: -65000, income: false, categoryFk: catEntertainment, walletFk: bankWalletPk, daysBefore: 6, hour: 19, type: TransactionSpecialType.subscription, periodLength: 1, reoccurrence: BudgetReoccurence.monthly, methodAdded: MethodAdded.preview),
    makeTx(name: l('Ăn lẩu nhóm bạn', 'Hotpot with friends'), amount: -520000, income: false, categoryFk: catDining, walletFk: bankWalletPk, daysBefore: 5, hour: 19, minute: 45, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Xe công nghệ trời mưa', 'Rainy day ride'), amount: -68000, income: false, categoryFk: catTransit, walletFk: bankWalletPk, daysBefore: 4, hour: 18, methodAdded: MethodAdded.notification),
    makeTx(name: l('Mua đồ gia dụng nhỏ', 'Home essentials'), amount: -320000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 3, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Cà phê chiều làm việc', 'Afternoon coffee'), amount: -55000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 2, hour: 14, minute: 20, methodAdded: MethodAdded.voice),
    makeTx(name: l('Mua trái cây tươi', 'Fresh fruit'), amount: -165000, income: false, categoryFk: catGroceries, walletFk: cashWalletPk, daysBefore: 2, hour: 17, methodAdded: MethodAdded.voice),
    makeTx(name: l('Đổ xăng tuần này', 'Weekly fuel'), amount: -90000, income: false, categoryFk: catTransit, walletFk: cashWalletPk, daysBefore: 1, hour: 8, minute: 15, methodAdded: MethodAdded.voice),
    makeTx(name: l('Cơm văn phòng hôm nay', 'Lunch today'), amount: -52000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 0, hour: 12, minute: 10, methodAdded: MethodAdded.voice),
    makeTx(name: l('Trà đào giải khát', 'Peach iced tea'), amount: -39000, income: false, categoryFk: catDining, walletFk: cashWalletPk, daysBefore: 0, hour: 15, minute: 0, methodAdded: MethodAdded.notification),
    makeTx(name: l('Rạp phim cuối tuần', 'Cinema night'), amount: -190000, income: false, categoryFk: catEntertainment, walletFk: bankWalletPk, daysBefore: 1, hour: 20, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Mua tai nghe phổ thông', 'Everyday earbuds'), amount: -420000, income: false, categoryFk: catShopping, walletFk: bankWalletPk, daysBefore: 4, hour: 13, methodAdded: MethodAdded.receipt),
    makeTx(name: l('Hóa đơn nước', 'Water bill'), amount: -155000, income: false, categoryFk: catBills, walletFk: bankWalletPk, daysBefore: 6, hour: 9, methodAdded: MethodAdded.notification),
    makeTx(name: l('Khóa đọc sách điện tử', 'E-book subscription'), amount: -199000, income: false, categoryFk: catEducation, walletFk: bankWalletPk, daysBefore: 8, hour: 21, methodAdded: MethodAdded.notification),
  ];

  // Insert regular transactions, then incoming transfer legs, then outgoing
  // legs referencing incoming `transactionPk` so SQLite FK checks always pass.
  await db.batch((b) => b.insertAllOnConflictUpdate(db.transactions, txs));
  await db.batch(
    (b) => b.insertAllOnConflictUpdate(db.transactions, transferIncoming),
  );
  await db.batch(
    (b) => b.insertAllOnConflictUpdate(db.transactions, transferOutgoing),
  );

  // ---------------------------------------------------------------------------
  // 5. Realistic Budgets (remaining <= budget guaranteed!)
  // ---------------------------------------------------------------------------
  final monthStart = DateTime(today.year, today.month, 1);
  final monthEnd = DateTime(today.year, today.month + 1, 0, 23, 59, 59);
  await db.batch((b) => b.insertAllOnConflictUpdate(db.budgets, [
        BudgetsCompanion.insert(
          budgetPk: const Value(budgetMonthlyPk),
          name: l('Chi tiêu tháng này', 'Monthly spending'),
          amount: 20000000,
          colour: const Value('ffc3ff26'),
          startDate: monthStart,
          endDate: monthEnd,
          periodLength: 1,
          reoccurrence: const Value(BudgetReoccurence.monthly),
          categoryFksExclude: const Value([catBalanceAdjust]),
          pinned: const Value(true),
          order: 0,
          walletFk: const Value('0'),
          walletFks: const Value([cashWalletPk, bankWalletPk]),
          dateCreated: Value(daysAgo(60)),
        ),
        BudgetsCompanion.insert(
          budgetPk: const Value('demo-budget-dining'),
          name: l('Ăn uống & Cà phê', 'Dining & coffee'),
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
          name: l('Di chuyển', 'Transport'),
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
      name: 'Quantum Systems',
      shortName: 'Quantum',
      board: 'HSX',
      buyPrice: 42000,
      currentPrice: 46800,
      refPrice: 45900,
      qty: 400,
      buyDaysAgo: 50,
    ),
    (
      symbol: 'LMA',
      name: 'Lumina Group',
      shortName: 'Lumina',
      board: 'HSX',
      buyPrice: 28500,
      currentPrice: 30200,
      refPrice: 30500,
      qty: 500,
      buyDaysAgo: 45,
    ),
    (
      symbol: 'VTR',
      name: 'Vectora Tech',
      shortName: 'Vectora',
      board: 'HNX',
      buyPrice: 19800,
      currentPrice: 21100,
      refPrice: 20700,
      qty: 600,
      buyDaysAgo: 35,
    ),
    (
      symbol: 'SGL',
      name: 'Solgrid Energy',
      shortName: 'Solgrid',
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
        note: Value(l('Lệnh mua', 'Buy order')),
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
      note: Value(l('Cổ tức tiền mặt QNT', 'QNT cash dividend')),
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
    final marketVal = i == 0
        ? 56910000
        : (54500000 + progress * 2410000 + sin(i * 0.6) * 420000).round();
    snapshots.add(
      PortfolioDailySnapshotsCompanion.insert(
        snapshotKey: '$stockWalletPk|$dateIso',
        walletPk: stockWalletPk,
        dateIso: dateIso,
        cashVnd: 28760000,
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
          rawAppPkg: const Value(''),
          merchantOrTitle: l('Cà phê Rang Xay', 'Roasted Coffee Shop'),
          amountMinor: 55000,
          direction: 'expense',
          suggestedWalletId: const Value(bankWalletPk),
          suggestedCategoryId: const Value(catDining),
          confidence: const Value(0.94),
          dedupeHash: 'demo-hash-1',
          status: const Value('pending'),
          occurredAt: daysAgo(0, hour: 9, minute: 35),
          createdAt: daysAgo(0, hour: 9, minute: 35),
          sanitizedSnippet: l(
            'Chi 55.000đ tại Cà phê Rang Xay',
            'Spent 55,000đ at Roasted Coffee Shop',
          ),
        ),
        PendingTransactionsCompanion.insert(
          id: 'demo-pending-2',
          source: 'ocr',
          merchantOrTitle: l('Siêu thị Tiện Lợi', 'Corner Supermarket'),
          amountMinor: 315000,
          direction: 'expense',
          suggestedWalletId: const Value(bankWalletPk),
          suggestedCategoryId: const Value(catGroceries),
          confidence: const Value(0.91),
          dedupeHash: 'demo-hash-2',
          status: const Value('pending'),
          occurredAt: daysAgo(0, hour: 11, minute: 10),
          createdAt: daysAgo(0, hour: 11, minute: 10),
          sanitizedSnippet: l(
            'Hóa đơn quét được 315.000đ',
            'Scanned receipt total 315,000đ',
          ),
        ),
        PendingTransactionsCompanion.insert(
          id: 'demo-pending-3',
          source: 'notification',
          rawAppPkg: const Value(''),
          merchantOrTitle: l('Hoàn tiền mua sắm', 'Shopping cashback'),
          amountMinor: 120000,
          direction: 'income',
          suggestedWalletId: const Value(bankWalletPk),
          suggestedCategoryId: const Value(catBonus),
          confidence: const Value(0.89),
          dedupeHash: 'demo-hash-3',
          status: const Value('pending'),
          occurredAt: daysAgo(1, hour: 16, minute: 45),
          createdAt: daysAgo(1, hour: 16, minute: 45),
          sanitizedSnippet: l(
            'Nhận 120.000đ hoàn tiền khuyến mãi',
            'Received 120,000đ cashback',
          ),
        ),
      ]));

  // ---------------------------------------------------------------------------
  // 8. Sample Offline Plugin (matches `plugin_samples/offline_sandbox_demo`)
  // ---------------------------------------------------------------------------
  final pluginName = l('Sổ tay cá nhân', 'Personal Notebook');
  final pluginDesc = l(
    'Ghi chú và danh sách việc cần làm chạy hoàn toàn trên máy, không đọc sổ tài chính.',
    'Notes and to-do lists stored locally on your device without reading your ledger.',
  );
  final pluginManifest = {
    'id': 'offline-sandbox-demo',
    'name': pluginName,
    'version': '1.0.0',
    'description': pluginDesc,
    'entry': 'index.html',
    'permissions': ['storage.own', 'theme.read'],
    'networkDomains': <String>[],
    'author': 'EZWallet',
  };
  await db.into(db.installedPlugins).insertOnConflictUpdate(
        InstalledPluginsCompanion.insert(
          pluginId: 'offline-sandbox-demo',
          name: pluginName,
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
      {'text': l('Kiểm tra ngân sách cuối tuần', 'Check weekend budget'), 'done': true},
      {'text': l('Soát lại danh mục cổ phiếu QNT/LMA', 'Review QNT/LMA holdings'), 'done': false},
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

/// Seeds or updates the single sample bank-transfer pending alert used by
/// Demo Mode Tour T2 (`demo.notif.sample_sender` / `demo.notif.sample_body`).
Future<void> ensureDemoTourPendingAlert(
  FinanceDatabase db, {
  required bool isVietnamese,
}) async {
  final now = DateTime.now();
  await db.into(db.pendingTransactions).insertOnConflictUpdate(
        PendingTransactionsCompanion.insert(
          id: 'demo-pending-tour-coffee',
          source: 'notification',
          rawAppPkg: const Value(''),
          merchantOrTitle: isVietnamese ? 'Cà phê sáng' : 'Morning coffee',
          amountMinor: 85000,
          direction: 'expense',
          suggestedWalletId: const Value('demo-wallet-bank'),
          suggestedCategoryId: const Value('demo-cat-dining'),
          confidence: const Value(0.96),
          dedupeHash: 'demo-tour-hash-coffee',
          status: const Value('pending'),
          occurredAt: now,
          createdAt: now,
          sanitizedSnippet: isVietnamese
              ? 'Biến động -85.000₫ thanh toán cà phê sáng.'
              : 'Balance -85,000 VND for morning coffee.',
        ),
      );
}

/// Opens the 6-feature interactive demo checklist sheet styled exclusively
/// with active Pro theme tokens (`Web3` / `Pocket Glass`, Light / Dark).
Future<void> showDemoFeatureListSheet(BuildContext context) async {
  final isVi = isVietnameseLocale(context);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final sheetPro = sheetContext.pro;
      return Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: sheetPro.bgElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: sheetPro.borderSubtle),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sheetPro.borderStrong,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isVi ? 'Thử 6 tính năng' : 'Try 6 features',
                    style: TextStyle(
                      color: sheetPro.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isVi
                        ? 'Chọn một mục để tự bấm thử ngay.'
                        : 'Pick one to try with real taps.',
                    style: TextStyle(
                      color: sheetPro.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: SingleChildScrollView(
                      child: ValueListenableBuilder<Set<DemoFeatureTour>>(
                        valueListenable: DemoModeManager.completedToursNotifier,
                        builder: (context, completed, _) {
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0;
                                  i < DemoFeatureTour.values.length;
                                  i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 0.75,
                                    thickness: 0.75,
                                    color: sheetPro.borderSubtle,
                                  ),
                                _DemoFeatureRow(
                                  tour: DemoFeatureTour.values[i],
                                  isVi: isVi,
                                  completed: completed
                                      .contains(DemoFeatureTour.values[i]),
                                  pro: sheetPro,
                                  onTap: () {
                                    final tour = DemoFeatureTour.values[i];
                                    Navigator.of(sheetContext).pop();
                                    final nav = navigatorKey.currentState;
                                    if (nav != null && nav.canPop()) {
                                      nav.popUntil((route) => route.isFirst);
                                    }
                                    pageNavigationFrameworkKey.currentState
                                        ?.changePage(0);
                                    DemoModeManager.startFeatureTour(tour);
                                  },
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    height: 0.75,
                    thickness: 0.75,
                    color: sheetPro.borderSubtle,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: sheetPro.textPrimary,
                          side: BorderSide(color: sheetPro.borderStrong),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          Navigator.of(sheetContext).pop();
                          await DemoModeManager.exitDemoMode(
                            startUsingApp: false,
                          );
                        },
                        child: Text(
                          isVi ? 'Quay lại giới thiệu' : 'Back to intro',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: sheetPro.pillSelectedBg,
                          foregroundColor: sheetPro.pillSelectedFg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          Navigator.of(sheetContext).pop();
                          await DemoModeManager.exitDemoMode(
                            startUsingApp: true,
                          );
                        },
                        child: Text(
                          isVi ? 'Bắt đầu dùng thật' : 'Start for real',
                          style: const TextStyle(
                            fontSize: 13.5,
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

class _DemoFeatureRow extends StatelessWidget {
  const _DemoFeatureRow({
    required this.tour,
    required this.isVi,
    required this.completed,
    required this.pro,
    required this.onTap,
  });

  final DemoFeatureTour tour;
  final bool isVi;
  final bool completed;
  final ProTokens pro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            children: [
              Icon(
                completed
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: completed ? pro.income : pro.textTertiary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tour.title(isVi),
                  style: TextStyle(
                    color: pro.textPrimary,
                    fontSize: 14.5,
                    fontWeight: completed ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: pro.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pinned top banner shown whenever isolated Demo Mode is active.
/// Styled with active Pro theme tokens (`Web3` & `Pocket Glass`, Light & Dark)
/// and wraps cleanly on narrow phones and tablets.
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
        final isVi = isVietnameseLocale(context);
        final statusDotColor = pro.isPocket ? pro.accent : pro.brandLime;

        return Material(
          color: pro.bgElevated,
          elevation: 2,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: pro.borderStrong, width: 1.0),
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
                            color: statusDotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isVi ? 'Đang xem chế độ demo' : 'Viewing demo mode',
                            style: TextStyle(
                              color: pro.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: pro.textPrimary,
                            side: BorderSide(color: pro.borderStrong),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                          ),
                          onPressed: () => showDemoFeatureListSheet(context),
                          child: Text(
                            isVi ? 'Thử tính năng' : 'Try features',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: pro.textSecondary,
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
                          child: Text(
                            isVi ? 'Thoát demo' : 'Exit demo',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: pro.pillSelectedBg,
                            foregroundColor: pro.pillSelectedFg,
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
                          child: Text(
                            isVi ? 'Bắt đầu dùng thật' : 'Start for real',
                            style: const TextStyle(
                              fontSize: 12,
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

/// Entry button shown for ALL locales on Onboarding (no compass icon).
class PreviewDemoButton extends StatelessWidget {
  const PreviewDemoButton({
    required this.nextNavigation,
    this.returnStep = 0,
    this.label,
    this.asTextLink = false,
    super.key,
  });

  final Function nextNavigation;
  final int returnStep;
  final String? label;
  final bool asTextLink;

  void _openConfirm(BuildContext context, bool isVi) {
    openPopup(
      context,
      title: isVi ? 'Xem thử chế độ demo' : 'Try demo mode',
      description: isVi
          ? 'Mở dữ liệu mẫu (VND ₫) tách biệt hoàn toàn với dữ liệu thật. Đồng bộ Drive, thông báo thật và gọi AI sẽ tạm khóa trong demo.'
          : 'Open sample data (VND ₫) completely isolated from your real data. Drive sync, live notifications, and AI calls are paused in demo mode.',
      onCancel: () {
        popRoute(context);
      },
      onCancelLabel: isVi ? 'Hủy' : 'Cancel',
      onSubmit: () {
        popRoute(context);
        nextNavigation(generatePreview: true, returnStep: returnStep);
      },
      onSubmitLabel: isVi ? 'Mở demo' : 'Open demo',
    );
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final isVi = isVietnameseLocale(context);
    final effectiveLabel =
        label ?? (isVi ? 'Xem thử demo' : 'Try the demo');
    if (asTextLink) {
      final Color linkColor = pro.isDark ? pro.brandLimeText : pro.textPrimary;
      return TextButton(
        style: TextButton.styleFrom(
          foregroundColor: linkColor,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        onPressed: () => _openConfirm(context, isVi),
        child: Text(
          effectiveLabel,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: linkColor,
          ),
        ),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: pro.textPrimary,
        side: BorderSide(color: pro.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
      onPressed: () => _openConfirm(context, isVi),
      child: Text(
        effectiveLabel,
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
  final isVi = isVietnameseLocale(context);
  await openPopup(
    context,
    icon: Icons.shield_outlined,
    title: isVi
        ? 'Đang tạm khóa trong chế độ demo'
        : 'Paused in demo mode',
    description: isVi
        ? 'Đồng bộ Drive, sao lưu/xuất dữ liệu và API thật được tắt để bảo vệ dữ liệu của bạn. Thoát demo để sử dụng đầy đủ.'
        : 'Drive sync, backup/export, and live API calls are paused to protect your data. Exit demo to use everything.',
    onCancel: () {
      popRoute(context);
    },
    onCancelLabel: isVi ? 'Tiếp tục xem demo' : 'Stay in demo',
    onSubmit: () {
      popAllRoutes(context);
      DemoModeManager.exitDemoMode(startUsingApp: false);
    },
    onSubmitLabel: isVi ? 'Thoát demo' : 'Exit demo',
  );
  return false;
}

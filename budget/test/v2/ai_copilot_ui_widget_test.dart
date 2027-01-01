import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_purchase_simulator_sheet.dart';
import 'package:budget/v2_features/ai_copilot/widgets/home_ai_daily_brief_card.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../plugins/finamap_test_helpers.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupWindowsSqliteForTests();
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = <String, dynamic>{
      'customCurrencies': <dynamic>[],
      'selectedCurrency': 'vnd',
      'selectedWalletPk': 'w1',
    };
    database = FinanceDatabase(NativeDatabase.memory());
    await database.into(database.wallets).insert(
          WalletsCompanion.insert(
            walletPk: const Value('w1'),
            name: 'Tiền mặt',
            colour: const Value('#0075DE'),
            dateCreated: Value(DateTime(2026, 1, 1)),
            dateTimeModified: const Value(null),
            order: 0,
            currency: const Value('vnd'),
            decimals: const Value(0),
          ),
        );
    await database.into(database.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: const Value('food'),
            name: 'Ăn uống',
            colour: const Value('#16A34A'),
            dateCreated: Value(DateTime(2026, 1, 1)),
            dateTimeModified: const Value(null),
            order: 0,
          ),
        );
    await database.into(database.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('tx1'),
            name: 'Lương',
            amount: 10000000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(DateTime.now()),
            dateTimeModified: const Value(null),
            income: const Value(true),
            paid: const Value(true),
          ),
        );
  });

  tearDownAll(() async {
    AiCopilotRuntime.instance.setTestState(const AiCopilotRuntimeState());
    try {
      await database.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
  });

  tearDown(() {
    AiCopilotRuntime.instance.setTestState(const AiCopilotRuntimeState());
  });

  Future<void> pumpAsync(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('AiPurchaseSimulatorSheet calculates lump-sum & installment',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AiPurchaseSimulatorSheet())),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Tai nghe');
    await tester.enterText(find.byType(TextField).at(1), '500000');
    await tester.tap(find.text('Tính thử 0-token'));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      if (find.text('An toàn').evaluate().isNotEmpty) break;
    }
    expect(find.text('An toàn'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('HomeAiDailyBriefCard collapses when inactive and renders KPIs when active',
      (tester) async {
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.notInstalled,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HomeAiDailyBriefCard())),
    );
    expect(find.text('Bản tin hôm nay'), findsNothing);

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.0.0',
      ),
    );
    await pumpAsync(tester);
    expect(find.text('Bản tin hôm nay'), findsOneWidget);
    expect(find.text('Nên tiêu hôm nay'), findsOneWidget);
    expect(find.text('Đã chi hôm nay'), findsOneWidget);
    expect(find.text('Còn lại tháng'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });

  testWidgets('AiCopilotHubPage shows Plugin Store prompt when inactive and 4 tabs when active',
      (tester) async {
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(lifecycle: AiCopilotLifecycleState.disabled),
    );
    await tester.pumpWidget(
      const MaterialApp(home: AiCopilotHubPage(showBackButton: false)),
    );
    expect(find.text('Mở Kho Plugin'), findsOneWidget);

    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.0.0',
      ),
    );
    await pumpAsync(tester);
    expect(find.text('Tổng quan'), findsOneWidget);
    expect(find.text('Hỏi đáp'), findsOneWidget);
    expect(find.text('Kiểm toán'), findsOneWidget);
    expect(find.text('Tối ưu'), findsOneWidget);

    await tester.tap(find.text('Hỏi đáp'));
    await pumpAsync(tester);
    expect(find.text('Nhập câu hỏi tài chính...'), findsOneWidget);

    await tester.tap(find.text('Kiểm toán'));
    await pumpAsync(tester);
    expect(find.text('Kiểm tra 6 nhóm'), findsOneWidget);
    expect(find.text('Đối soát số dư'), findsOneWidget);

    await tester.tap(find.text('Tối ưu'));
    await pumpAsync(tester);
    expect(find.text('Tháng này'), findsOneWidget);

    final guideBtn = find.byTooltip('Hướng dẫn sử dụng');
    expect(guideBtn, findsOneWidget);
    await tester.tap(guideBtn);
    await pumpAsync(tester);
    expect(find.text('Cách sử dụng'), findsOneWidget);
    expect(find.text('Đã hiểu'), findsOneWidget);
    await tester.ensureVisible(find.text('Đã hiểu'));
    await tester.tap(find.text('Đã hiểu'));
    await pumpAsync(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpAsync(tester);
  });
}

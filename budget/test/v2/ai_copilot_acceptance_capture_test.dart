import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../plugins/finamap_test_helpers.dart';

ThemeData _themeFrom(ProTokens tokens) {
  final isDark = tokens.isDark;
  return ThemeData(
    useMaterial3: true,
    brightness: tokens.brightness,
    scaffoldBackgroundColor: tokens.bgBase,
    fontFamily: 'Inter',
    colorScheme: ColorScheme(
      brightness: tokens.brightness,
      primary: tokens.accent,
      onPrimary: tokens.textOnAccent,
      secondary: tokens.warning,
      onSecondary: isDark ? Colors.black : Colors.white,
      error: tokens.expense,
      onError: Colors.white,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      background: tokens.bgBase,
      onBackground: tokens.textPrimary,
      tertiary: tokens.income,
      onTertiary: isDark ? Colors.black : Colors.white,
    ),
    extensions: [tokens],
  );
}

Future<void> _loadRealFonts() async {
  final inter = FontLoader('Inter')
    ..addFont(
      File('assets/fonts/Inter-Regular.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    )
    ..addFont(
      File('assets/fonts/Inter-Bold.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  await inter.load();
}

Future<FinanceDatabase> _seedDb({required bool withData}) async {
  final db = FinanceDatabase(NativeDatabase.memory());
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w1'),
          name: 'Vietcombank',
          colour: const Value('#0075DE'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
          currency: const Value('vnd'),
          decimals: const Value(0),
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('food'),
          name: 'Ăn uống',
          colour: const Value('#16A34A'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 0,
        ),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(
          categoryPk: const Value('sal'),
          name: 'Lương',
          colour: const Value('#16A34A'),
          dateCreated: Value(DateTime(2026, 1, 1)),
          dateTimeModified: const Value(null),
          order: 1,
          income: const Value(true),
        ),
      );
  if (withData) {
    final now = DateTime.now();
    await AiCopilotStorageRepository(db).saveProfile(
      AiFinancialProfile(
        monthlySpendingCap: 6000000,
        monthlyIncomeTarget: 20000000,
        savingsRateTargetPct: 30,
        updatedAt: now.toUtc(),
      ),
    );
    await AiCopilotStorageRepository(db).saveAgent(
      AiAgentConfig(
        agentId: 'custom_coffee',
        name: 'Soi cà phê',
        description: 'Theo dõi tiền cà phê mỗi tuần.',
        iconKey: 'coffee',
        colorHex: '#0075DE',
        instructions: 'Tập trung vào chi tiêu cà phê.',
        allowedModules: const ['transactions', 'summary'],
        tone: 'concise',
        tokenSaver: true,
        isBuiltIn: false,
        updatedAt: now.toUtc(),
      ),
    );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('sal1'),
            name: 'Lương tháng',
            amount: 20000000,
            note: '',
            categoryFk: 'sal',
            walletFk: const Value('w1'),
            dateCreated: Value(DateTime(now.year, now.month, 1)),
            dateTimeModified: const Value(null),
            income: const Value(true),
            paid: const Value(true),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('exp1'),
            name: 'Ăn trưa',
            amount: -120000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now),
            dateTimeModified: const Value(null),
            income: const Value(false),
            paid: const Value(true),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('ws_grab'),
            name: 'Grab bike',
            amount: 85000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now),
            dateTimeModified: const Value(null),
            income: const Value(true),
            paid: const Value(true),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('yt_old'),
            name: 'YouTube Premium',
            amount: -79000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now.subtract(const Duration(days: 2))),
            dateTimeModified: const Value(null),
            income: const Value(false),
            paid: const Value(false),
            type: const Value(TransactionSpecialType.subscription),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: const Value('yt_next'),
            name: 'YouTube Premium',
            amount: -79000,
            note: '',
            categoryFk: 'food',
            walletFk: const Value('w1'),
            dateCreated: Value(now.add(const Duration(days: 2))),
            dateTimeModified: const Value(null),
            income: const Value(false),
            paid: const Value(false),
            type: const Value(TransactionSpecialType.subscription),
          ),
        );
  }
  return db;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String fileName,
) async {
  final outDir = Platform.environment['AI_COPILOT_CAPTURE_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    await File('${dir.path}/$fileName').writeAsBytes(data!.buffer.asUint8List());
  });
}

Future<void> _waitForText(WidgetTester tester, String text) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 80));
    if (find.text(text).evaluate().isNotEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _pumpSettleAsync(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupWindowsSqliteForTests();
    await _loadRealFonts();
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = <String, dynamic>{
      'customCurrencies': <dynamic>[],
      'selectedCurrency': 'vnd',
      'selectedWalletPk': 'w1',
    };
  });

  tearDown(() async {
    AiCopilotRuntime.instance.setTestState(const AiCopilotRuntimeState());
    try {
      await database.close().timeout(const Duration(seconds: 1));
    } catch (_) {}
  });

  Future<void> renderShot(
    WidgetTester tester, {
    required ProTokens tokens,
    required bool withData,
    required int initialTab,
    required String fileName,
    Future<void> Function()? beforeCapture,
  }) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    database = await _seedDb(withData: withData);
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.1.0',
      ),
    );
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _themeFrom(tokens),
          home: AiCopilotHubPage(initialTab: initialTab),
        ),
      ),
    );
    await _pumpSettleAsync(tester);
    if (initialTab == 0 && withData) {
      await _waitForText(tester, 'Còn tiêu được hôm nay');
    } else if (initialTab == 0 && !withData) {
      await _waitForText(tester, 'Cài đặt trợ lý');
    } else if (initialTab == 2 && withData) {
      await _waitForText(tester, 'Xem gì trước?');
    } else if (initialTab == 2 && !withData) {
      await _waitForText(tester, 'Khớp số dư ví');
    }
    if (beforeCapture != null) {
      await beforeCapture();
    }
    await _capture(tester, key, fileName);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpSettleAsync(tester);
  }

  testWidgets('01_today_okx_dark_data', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxDark,
        withData: true,
        initialTab: 0,
        fileName: '01_today_okx_dark_data.png',
      ));

  testWidgets('02_today_okx_light_data', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxLight,
        withData: true,
        initialTab: 0,
        fileName: '02_today_okx_light_data.png',
      ));

  testWidgets('03_today_pocket_light_data', (tester) => renderShot(
        tester,
        tokens: ProTokens.pocketLight,
        withData: true,
        initialTab: 0,
        fileName: '03_today_pocket_light_data.png',
      ));

  testWidgets('04_chat_greeting_okx_dark', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxDark,
        withData: true,
        initialTab: 1,
        fileName: '04_chat_greeting_okx_dark.png',
        beforeCapture: () async {
          await _waitForText(tester, 'Chào bạn');
          await tester.tap(find.text('Chào bạn'));
          await _waitForText(tester, 'Chào bạn. Muốn xem chi tiêu hôm nay không?');
        },
      ));

  testWidgets('05_audit_okx_dark_data', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxDark,
        withData: true,
        initialTab: 2,
        fileName: '05_audit_okx_dark_data.png',
      ));

  testWidgets('06_audit_okx_light_data', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxLight,
        withData: true,
        initialTab: 2,
        fileName: '06_audit_okx_light_data.png',
      ));

  testWidgets('07_today_empty_okx_light', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxLight,
        withData: false,
        initialTab: 0,
        fileName: '07_today_empty_okx_light.png',
      ));

  testWidgets('08_audit_empty_okx_dark', (tester) => renderShot(
        tester,
        tokens: ProTokens.okxDark,
        withData: false,
        initialTab: 2,
        fileName: '08_audit_empty_okx_dark.png',
      ));

  testWidgets('09_chat_empty_pocket_light', (tester) => renderShot(
        tester,
        tokens: ProTokens.pocketLight,
        withData: false,
        initialTab: 1,
        fileName: '09_chat_empty_pocket_light.png',
      ));

  testWidgets('E2E Undo UI flow on Soát sổ: preview -> confirm -> verify -> undo -> restored',
      (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    database = await _seedDb(withData: true);
    AiCopilotRuntime.instance.setTestState(
      const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.enabledReady,
        version: '1.1.0',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: _themeFrom(ProTokens.okxDark),
        home: const AiCopilotHubPage(initialTab: 2),
      ),
    );
    await _waitForText(tester, 'Đổi thành chi');

    final fixBtn = find.widgetWithText(OutlinedButton, 'Đổi thành chi');
    await tester.ensureVisible(fixBtn);
    await tester.tap(fixBtn);
    await _waitForText(tester, 'Xác nhận');
    expect(find.textContaining('Cũ (Thu'), findsOneWidget);
    expect(find.textContaining('Mới (Chi'), findsOneWidget);

    await tester.tap(find.text('Xác nhận'));
    await _waitForText(tester, 'Hoàn tác');

    final afterFlip = await tester.runAsync(
      () => database.getTransactionFromPk('ws_grab'),
    );
    expect(afterFlip?.amount, -85000);

    // Tap persistent Undo banner button (not only SnackBar)
    final undoBtns = find.widgetWithText(TextButton, 'Hoàn tác');
    expect(undoBtns, findsWidgets);
    await tester.tap(undoBtns.first);
    await _pumpSettleAsync(tester);

    final afterUndo = await tester.runAsync(
      () => database.getTransactionFromPk('ws_grab'),
    );
    expect(afterUndo?.amount, 85000);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 9));
    await _pumpSettleAsync(tester);
    await tester.pump(const Duration(milliseconds: 50));
  });
}

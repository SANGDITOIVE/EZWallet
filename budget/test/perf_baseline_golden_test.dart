import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/homePage/homePage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:budget/v2_core/widgets/app_background.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_features/charts/charts_providers.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

import 'v2/test_localization_helper.dart';

class _ViFileAssetLoader extends AssetLoader {
  const _ViFileAssetLoader(this.translations);
  final Map<String, dynamic> translations;

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async =>
      translations;
}

Future<void> _loadRealFonts() async {
  final interLoader = FontLoader('Inter');
  final regular = await File('assets/fonts/Inter-Regular.ttf').readAsBytes();
  final bold = await File('assets/fonts/Inter-Bold.ttf').readAsBytes();
  interLoader.addFont(Future.value(ByteData.view(regular.buffer)));
  interLoader.addFont(Future.value(ByteData.view(bold.buffer)));
  await interLoader.load();

  final materialCandidates = [
    r'D:\SDK\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
    r'D:\SDK\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  ];
  for (final p in materialCandidates) {
    final f = File(p);
    if (f.existsSync()) {
      final bytes = await f.readAsBytes();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
      break;
    }
  }
}

Future<FinanceDatabase> _seedDeterministicGoldenDb() async {
  final db = FinanceDatabase(NativeDatabase.memory());

  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('0'),
          name: 'Ví tiền mặt',
          colour: const Value('0xFF22C55E'),
          order: 0,
          currency: const Value('vnd'),
          decimals: const Value(0),
          dateCreated: Value(DateTime(2025, 1, 1)),
        ),
      );
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w_bidv'),
          name: 'BIDV Chính',
          colour: const Value('0xFF2563EB'),
          order: 1,
          currency: const Value('vnd'),
          decimals: const Value(0),
          dateCreated: Value(DateTime(2025, 1, 1)),
        ),
      );
  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('w_momo'),
          name: 'MoMo',
          colour: const Value('0xFFDB2777'),
          order: 2,
          currency: const Value('vnd'),
          decimals: const Value(0),
          dateCreated: Value(DateTime(2025, 1, 1)),
        ),
      );

  final cats = [
    ('cat_food', 'Ăn uống', '0xFFEF4444', false, 0),
    ('cat_coffee', 'Cà phê & Trà', '0xFFF97316', false, 1),
    ('cat_groceries', 'Siêu thị', '0xFF10B981', false, 2),
    ('cat_transport', 'Di chuyển', '0xFF3B82F6', false, 3),
    ('cat_bills', 'Hóa đơn', '0xFF8B5CF6', false, 4),
    ('cat_salary', 'Lương', '0xFF16A34A', true, 5),
  ];
  for (final c in cats) {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: Value(c.$1),
            name: c.$2,
            colour: Value(c.$3),
            income: Value(c.$4),
            order: c.$5,
            dateCreated: Value(DateTime(2025, 1, 1)),
          ),
        );
  }

  await db.into(db.budgets).insert(
        BudgetsCompanion.insert(
          budgetPk: const Value('b_total'),
          name: 'Ngân sách tháng',
          amount: 15000000.0,
          colour: const Value('0xFF2563EB'),
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 31),
          periodLength: 1,
          reoccurrence: const Value(BudgetReoccurence.monthly),
          pinned: const Value(true),
          order: 0,
          walletFk: const Value('0'),
        ),
      );

  await db.into(db.objectives).insert(
        ObjectivesCompanion.insert(
          objectivePk: const Value('obj_loan_1'),
          type: const Value(ObjectiveType.loan),
          name: 'Cho Minh vay mua xe',
          amount: 15000000.0,
          income: const Value(true),
          colour: const Value('0xFF10B981'),
          order: 0,
          pinned: const Value(true),
          walletFk: const Value('w_bidv'),
          dateCreated: Value(DateTime(2026, 10, 1)),
        ),
      );
  await db.into(db.objectives).insert(
        ObjectivesCompanion.insert(
          objectivePk: const Value('obj_loan_2'),
          type: const Value(ObjectiveType.loan),
          name: 'Vay anh Hùng sửa nhà',
          amount: 25000000.0,
          income: const Value(false),
          colour: const Value('0xFFEF4444'),
          order: 1,
          pinned: const Value(true),
          walletFk: const Value('w_bidv'),
          dateCreated: Value(DateTime(2026, 11, 1)),
        ),
      );

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 12, 0);
  final yesterday = today.subtract(const Duration(days: 1));
  final twoDaysAgo = today.subtract(const Duration(days: 2));

  final txs = [
    ('tx_1', 'Lương tháng 12', 20000000.0, true, 'cat_salary', 'w_bidv', twoDaysAgo, null, null),
    ('tx_2', 'Cơm tấm Sà Bì Chưởng', -145000.0, false, 'cat_food', 'w_momo', today, null, null),
    ('tx_3', 'Highlands Coffee', -65000.0, false, 'cat_coffee', '0', today, null, null),
    ('tx_4', 'WinMart Phú Nhuận', -420000.0, false, 'cat_groceries', 'w_bidv', yesterday, null, null),
    ('tx_5', 'GrabCar Sân bay', -210000.0, false, 'cat_transport', 'w_momo', yesterday, null, null),
    ('tx_6', 'Tiền điện EVN', -890000.0, false, 'cat_bills', 'w_bidv', twoDaysAgo, null, null),
    ('tx_7', 'Cho Minh vay đợt 1', -5000000.0, false, 'cat_food', 'w_bidv', yesterday, TransactionSpecialType.credit, 'obj_loan_1'),
    ('tx_8', 'Vay anh Hùng đợt 1', 10000000.0, true, 'cat_salary', 'w_bidv', twoDaysAgo, TransactionSpecialType.debt, 'obj_loan_2'),
  ];

  for (final t in txs) {
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            transactionPk: Value(t.$1),
            name: t.$2,
            amount: t.$3,
            note: '',
            categoryFk: t.$5,
            walletFk: Value(t.$6),
            dateCreated: Value(t.$7),
            dateTimeModified: Value(t.$7),
            income: Value(t.$4),
            paid: const Value(true),
            type: Value(t.$8),
            objectiveLoanFk: Value(t.$9),
          ),
        );
  }
  return db;
}

class _ThemeVariant {
  final String key;
  final String backgroundKey;
  final String themeMode; // 'light' or 'dark'
  const _ThemeVariant(this.key, this.backgroundKey, this.themeMode);
}

const _themeVariants = <_ThemeVariant>[
  _ThemeVariant('solid_light', 'none', 'light'),
  _ThemeVariant('solid_dark', 'none', 'dark'),
  _ThemeVariant('aurora', 'aurora', 'dark'),
  _ThemeVariant('lightRays', 'lightRays', 'light'),
  _ThemeVariant('grainGradient', 'grainGradient', 'light'),
  _ThemeVariant('ditherGradient', 'ditherGradient', 'light'),
  _ThemeVariant('leafShade', 'leafShade', 'light'),
];

late Map<String, dynamic> _viTranslationsMap;

void main() {
  setUpAll(() async {
    if (Platform.isWindows) {
      final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
      if (winSqlite.existsSync()) {
        open.overrideFor(
          OperatingSystem.windows,
          () => DynamicLibrary.open(winSqlite.path),
        );
      }
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    await EasyLocalization.ensureInitialized();
    _viTranslationsMap = jsonDecode(
      await File('assets/translations/generated/vi.json').readAsString(),
    ) as Map<String, dynamic>;
    currenciesJSON = {
      'vnd': {
        'CountryName': 'Vietnam',
        'CurrencyName': 'Vietnamese Dong',
        'Symbol': '₫',
      },
    };
    await loadViTranslationsForTest();
    await _loadRealFonts();
  });

  setUp(() async {
    appStateSettings = await getDefaultPreferences();
    appStateSettings['appAnimations'] = AppAnimations.disabled.index;
    appStateSettings['batterySaver'] = false;
    appStateSettings['materialYou'] = false;
    appStateSettings['username'] = 'Perf User';
    appStateSettings['enableGreetingMessage'] = false;
    appStateSettings['hasOnboarded'] = true;
    appStateSettings['font'] = 'Inter';
    appStateSettings['showTransactionsMonthlySpendingSummary'] = true;
  });

  final screens = <(String, Widget Function())>[
    ('01_home', () => const HomePage()),
    ('02_transactions', () => const TransactionsListPage()),
    ('03_loans', () => const CreditDebtTransactions(isCredit: null)),
    ('04_more', () => const MoreActionsPage()),
  ];

  for (final variant in _themeVariants) {
    for (final s in screens) {
      testWidgets('Golden baseline: ${variant.key} / ${s.$1}', (tester) async {
        final testDb = await tester.runAsync(_seedDeterministicGoldenDb);
        database = testDb!;
        addTearDown(() async {
          await tester.runAsync(() async {
            await testDb
                .close()
                .timeout(const Duration(seconds: 2), onTimeout: () {});
          });
        });

        appStateSettings[AppBackgroundThemes.settingKey] =
            variant.backgroundKey;
        appStateSettings['theme'] = variant.themeMode;

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(412, 915);
        addTearDown(tester.view.reset);

        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              v2DatabaseProvider.overrideWithValue(testDb),
              v2ChartsFilterProvider.overrideWith(
                (ref) => ChartsFilterState(anchorDate: DateTime(2026, 12, 24)),
              ),
            ],
            child: WatchSelectedWalletPk(
              child: WatchAllWallets(
                child: EasyLocalization(
                  supportedLocales: const [Locale('vi'), Locale('en')],
                  path: 'assets/translations/generated',
                  assetLoader: _ViFileAssetLoader(_viTranslationsMap),
                  fallbackLocale: const Locale('vi'),
                  startLocale: const Locale('vi'),
                  child: Builder(
                    builder: (context) => MaterialApp(
                      debugShowCheckedModeBanner: false,
                      localizationsDelegates: context.localizationDelegates,
                      supportedLocales: context.supportedLocales,
                      locale: context.locale,
                      theme: getLightTheme(),
                      darkTheme: getDarkTheme(),
                      themeMode: getEffectiveThemeMode(),
                      home: MediaQuery(
                        data: const MediaQueryData(
                          size: Size(412, 915),
                          padding: EdgeInsets.only(top: 44, bottom: 24),
                        ),
                        child: TickerMode(
                          enabled: false,
                          child: RepaintBoundary(
                            key: boundaryKey,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                const Positioned.fill(child: AppBackground()),
                                s.$2(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(seconds: 2));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await expectLater(
          find.byKey(boundaryKey),
          matchesGoldenFile(
            'goldens/perf_baseline/${variant.key}_${s.$1}.png',
          ),
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}

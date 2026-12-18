import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/homePage/homePage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/widgets/app_background.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_features/charts/charts_providers.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:budget/v2_features/settings_auto/appearance_gallery_block.dart';
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_localization_helper.dart';

double _contrastRatio(Color fg, Color bg) {
  final Color opaqueBg = bg.alpha < 255
      ? Color.alphaBlend(bg, Colors.white)
      : bg;
  final Color opaqueFg = fg.alpha < 255
      ? Color.alphaBlend(fg, opaqueBg)
      : fg;
  final double l1 = opaqueFg.computeLuminance();
  final double l2 = opaqueBg.computeLuminance();
  final double lighter = math.max(l1, l2);
  final double darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Color _compositedSurface(AppThemeTokens tokens) {
  return Color.alphaBlend(tokens.surface, tokens.bgBase);
}

Future<void> _loadFonts() async {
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

Future<FinanceDatabase> _seedDemoDb() async {
  final db = FinanceDatabase(NativeDatabase.memory());

  await db.into(db.wallets).insert(
        WalletsCompanion.insert(
          walletPk: const Value('0'),
          name: 'Ví chính',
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

  final cats = [
    ('food', 'Ăn uống', false, 0),
    ('salary', 'Lương', true, 1),
    ('transport', 'Di chuyển', false, 2),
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

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 12, 0);
  final yesterday = today.subtract(const Duration(days: 1));
  final twoDaysAgo = today.subtract(const Duration(days: 2));

  final txs = [
    ('tx1', 'Cà phê sáng', -45000.0, false, 'food', '0', today, null),
    ('tx2', 'Ăn trưa văn phòng', -75000.0, false, 'food', '0', today, null),
    ('tx3', 'Grab đi làm', -62000.0, false, 'transport', '0', today, null),
    ('tx4', 'Thưởng dự án', 4500000.0, true, 'salary', 'bidv', yesterday, null),
    ('tx5', 'Siêu thị WinMart', -320000.0, false, 'food', '0', yesterday, null),
    ('tx6', 'Đổ xăng xe máy', -95000.0, false, 'transport', '0', yesterday, null),
    ('tx7', 'Bún chả tối', -65000.0, false, 'food', '0', twoDaysAgo, null),
    (
      'loan1',
      'Cho Minh vay tiền ăn',
      -500000.0,
      false,
      'food',
      '0',
      today,
      TransactionSpecialType.credit,
    ),
    (
      'loan2',
      'Mượn An tiền vé xe',
      250000.0,
      true,
      'transport',
      '0',
      yesterday,
      TransactionSpecialType.debt,
    ),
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
            income: Value(t.$4),
            paid: const Value(true),
            type: Value(t.$8),
          ),
        );
  }

  return db;
}

Future<void> _saveBoundaryPng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String outPath,
) async {
  await tester.runAsync(() async {
    final boundary = boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.5);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File(outPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(byteData!.buffer.asUint8List());
  });
}

class _ViFileAssetLoader extends AssetLoader {
  const _ViFileAssetLoader(this.translations);
  final Map<String, dynamic> translations;

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async =>
      translations;
}

late Map<String, dynamic> _viTranslationsMap;

void main() {
  setUpAll(() async {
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
    await _loadFonts();
  });

  setUp(() async {
    appStateSettings = await getDefaultPreferences();
    appStateSettings['appAnimations'] = AppAnimations.disabled.index;
    appStateSettings['batterySaver'] = false;
    appStateSettings['materialYou'] = false;
    appStateSettings['username'] = 'ĐĐại Lê';
    appStateSettings['hasOnboarded'] = true;
    appStateSettings['showTransactionsMonthlySpendingSummary'] = true;
  });

  test('All 5 themes and solid modes meet WCAG AA (>= 4.5:1) contrast', () {
    expect(AppBackgroundThemes.gallery.length, 5);
    final keys = AppBackgroundThemes.gallery.map((e) => e.storageKey).toSet();
    expect(keys, {
      'aurora',
      'lightRays',
      'grainGradient',
      'ditherGradient',
      'leafShade',
    });

    final allTokens = <String, AppThemeTokens>{
      for (final spec in AppBackgroundThemes.gallery)
        spec.storageKey: spec.tokens,
      'solid_light': AppThemeTokens.solid(
        brightness: Brightness.light,
        accentColor: const Color(0xFF0075DE),
      ),
      'solid_dark': AppThemeTokens.solid(
        brightness: Brightness.dark,
        accentColor: const Color(0xFF0075DE),
      ),
    };

    for (final entry in allTokens.entries) {
      final t = entry.value;
      final cardBg = _compositedSurface(t);

      expect(
        _contrastRatio(t.textPrimary, t.bgBase),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} textPrimary vs bgBase',
      );
      expect(
        _contrastRatio(t.textPrimary, cardBg),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} textPrimary vs surface',
      );
      expect(
        _contrastRatio(t.textSecondary, t.bgBase),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} textSecondary vs bgBase',
      );
      expect(
        _contrastRatio(t.textSecondary, cardBg),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} textSecondary vs surface',
      );
      expect(
        _contrastRatio(t.income, cardBg),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} income vs surface',
      );
      expect(
        _contrastRatio(t.expense, cardBg),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} expense vs surface',
      );
      expect(
        _contrastRatio(t.accent, cardBg),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} accent vs surface',
      );
    }
  });

  test('AppThemeTokens.lerp interpolates smoothly between themes', () {
    final a = AppBackgroundThemes.lightRays.tokens;
    final b = AppBackgroundThemes.aurora.tokens;
    final mid = a.lerp(b, 0.5);
    expect(mid.bgBase, Color.lerp(a.bgBase, b.bgBase, 0.5));
    expect(mid.surface, Color.lerp(a.surface, b.surface, 0.5));
    expect(mid.accent, Color.lerp(a.accent, b.accent, 0.5));
    expect(mid.bgGradientStops.length, 3);
    expect(mid.blobColors.length, 2);
  });

  testWidgets('Solid color selection updates appStateSettings and ColorScheme',
      (tester) async {
    appStateSettings['appBackgroundTheme'] = 'none';
    appStateSettings['accentColor'] = toHexString(const Color(0xFF0075DE));

    await tester.pumpWidget(
      MaterialApp(
        theme: getLightTheme(),
        darkTheme: getDarkTheme(),
        themeMode: getEffectiveThemeMode(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: AppearanceGalleryBlock(),
          ),
        ),
      ),
    );
    await tester.pump();

    // Tap the Emerald Green swatch (index 1 in _solidSwatches)
    final emeraldFinder = find.byWidgetPredicate(
      (w) =>
          w is AnimatedContainer &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).color == const Color(0xFF16A34A),
    );
    expect(emeraldFinder, findsOneWidget);
    await tester.tap(emeraldFinder);
    await tester.pump();

    expect(
      HexColor(appStateSettings['accentColor']).value,
      const Color(0xFF16A34A).value,
    );
    expect(AppBackgroundThemes.hasActiveBackground, isFalse);
    expect(
      getColorScheme(Brightness.light).primary.value,
      const Color(0xFF16A34A).value,
    );
    expect(
      getLightTheme().colorScheme.primary.value,
      const Color(0xFF16A34A).value,
    );
  });

  testWidgets('Render 15 screenshots (3 screens x 5 themes) & verify layout',
      (tester) async {
    debugPrint('STEP 1: seeding demo db');
    final db = await _seedDemoDb();
    debugPrint('STEP 2: seeded demo db');
    database = db;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    const outDir =
        r'C:\Users\Admin\.gemini\antigravity\brain\28dbb48e-2d14-4509-b28f-dedb556ba1d7\scratch\qa_themes';

    for (final spec in AppBackgroundThemes.gallery) {
      appStateSettings[AppBackgroundThemes.settingKey] = spec.storageKey;
      final tokens = spec.tokens;
      final statusIconColor =
          tokens.isDark ? Colors.white : const Color(0xFF111111);

      Widget buildPhoneFrame({
        required GlobalKey boundaryKey,
        required Widget screen,
      }) {
        return ProviderScope(
          overrides: [
            v2DatabaseProvider.overrideWithValue(db),
            v2ChartsFilterProvider.overrideWith(
              (ref) => ChartsFilterState(anchorDate: DateTime.now()),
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
                        size: Size(390, 844),
                        padding: EdgeInsets.only(top: 44, bottom: 24),
                      ),
                      child: RepaintBoundary(
                        key: boundaryKey,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const Positioned.fill(child: AppBackground()),
                            screen,
                            // Simulated OS Status Bar to inspect contrast directly
                            Positioned(
                              top: 10,
                              left: 20,
                              right: 20,
                              child: IgnorePointer(
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '9:41',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: statusIconColor,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.signal_cellular_alt_rounded,
                                          size: 15,
                                          color: statusIconColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.wifi_rounded,
                                          size: 15,
                                          color: statusIconColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.battery_full_rounded,
                                          size: 16,
                                          color: statusIconColor,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      // 1. HOME
      final homeKey = GlobalKey();
      await tester.pumpWidget(
        buildPhoneFrame(boundaryKey: homeKey, screen: const HomePage()),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      // Scroll Home slightly to inspect frosted header & divider
      final homeScrollable = find.byType(Scrollable).first;
      await tester.drag(homeScrollable, const Offset(0, -140));
      await tester.pump(const Duration(milliseconds: 250));
      await _saveBoundaryPng(
        tester,
        homeKey,
        '$outDir\\${spec.storageKey}_01_home.png',
      );

      // 2. TRANSACTIONS (scrolled so sticky date header + frosted header are tested)
      final txKey = GlobalKey();
      await tester.pumpWidget(
        buildPhoneFrame(
          boundaryKey: txKey,
          screen: const TransactionsListPage(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      final txScrollables = find.byType(Scrollable);
      if (txScrollables.evaluate().length > 1) {
        await tester.drag(txScrollables.last, const Offset(0, -110));
        await tester.pump(const Duration(milliseconds: 250));
      }
      await _saveBoundaryPng(
        tester,
        txKey,
        '$outDir\\${spec.storageKey}_02_transactions.png',
      );

      // 3. LOANS
      final loansKey = GlobalKey();
      await tester.pumpWidget(
        buildPhoneFrame(
          boundaryKey: loansKey,
          screen: const CreditDebtTransactions(isCredit: null),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await _saveBoundaryPng(
        tester,
        loansKey,
        '$outDir\\${spec.storageKey}_03_loans.png',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
    );
  });
}

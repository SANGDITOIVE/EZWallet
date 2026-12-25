import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/legalDocsPage.dart';
import 'package:budget/pages/onBoardingPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/network/wifi_only_download_prefs.dart';
import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_data/parsers/rules_ota_updater.dart';
import 'package:budget/v2_data/parsers/structural_fingerprint.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

FinanceDatabase _inMemoryDb() => FinanceDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    if (Platform.isWindows) {
      final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
      if (winSqlite.existsSync()) {
        open.overrideFor(
          OperatingSystem.windows,
          () => DynamicLibrary.open(winSqlite.path),
        );
      }
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    appStateSettings = {
      'hasOnboarded': false,
      'previewDemo': false,
      'selectedWalletPk': '0',
    };
    DemoModeManager.activeNotifier.value = false;
    DemoModeManager.pendingOnboardingStepNotifier.value = null;
    DemoModeManager.onDatabaseSwapped = null;
    WifiOnlyDownloadPrefs.isOnWifiOverride = null;
  });

  tearDown(() async {
    DemoModeManager.constructDbOverride = null;
    DemoModeManager.deleteDbOverride = null;
    WifiOnlyDownloadPrefs.isOnWifiOverride = null;
  });

  group('Vietnamese VND Demo Seed Data', () {
    test('seeds clean Vietnamese VND data with zero legacy Cashew artifacts',
        () async {
      final db = _inMemoryDb();
      addTearDown(db.close);

      final refNow = DateTime(2026, 12, 25, 14, 0);
      await seedVietnameseDemoDatabase(db, referenceNow: refNow);

      final wallets = await db.select(db.wallets).get();
      expect(wallets.length, 3);
      for (final w in wallets) {
        expect(w.currency, 'vnd');
        expect(w.decimals, 0);
        // No legacy Cashew wallet names
        expect(w.name.toLowerCase(), isNot(contains('euro')));
        expect(w.name.toLowerCase(), isNot(contains('bitcoin')));
        expect(w.name.toLowerCase(), isNot(equals('bank')));
      }

      // Fictional stock tickers only + offline quotes/candles
      final stockConfigs = await db.select(db.walletStockConfigs).get();
      expect(stockConfigs.length, 1);
      final symbols = await db.select(db.stockSymbolsCache).get();
      expect(symbols.map((s) => s.symbol).toSet(), {'QNT', 'LMA', 'VTR', 'SGL'});
      final candles = await db.select(db.stockOhlcvCache).get();
      expect(candles.length, 4);

      // 40-80 transactions across ~2 months with voice/notification/receipt sources
      final txs = await db.select(db.transactions).get();
      expect(txs.length, inInclusiveRange(40, 80));
      final methods = txs.map((t) => t.methodAdded).toSet();
      expect(methods, contains(MethodAdded.voice));
      expect(methods, contains(MethodAdded.notification));
      expect(methods, contains(MethodAdded.receipt));
      expect(txs.any((t) => t.income), isTrue);
      expect(txs.any((t) => !t.income), isTrue);
      expect(
        txs.any((t) => t.type == TransactionSpecialType.subscription),
        isTrue,
      );

      // All dates relative to refNow (within ~70 days, no ancient hardcoded years)
      for (final t in txs) {
        final diffDays = refNow.difference(t.dateCreated).inDays;
        expect(diffDays, inInclusiveRange(-1, 70));
      }

      // Budgets sanity check: remaining >= 0 and remaining <= budget amount
      final budgets = await db.select(db.budgets).get();
      expect(budgets.length, greaterThanOrEqualTo(2));
      for (final b in budgets) {
        final spent = txs
            .where((t) =>
                !t.income &&
                !t.dateCreated.isBefore(b.startDate) &&
                !t.dateCreated.isAfter(b.endDate) &&
                (b.categoryFks == null ||
                    b.categoryFks!.contains(t.categoryFk)) &&
                (b.walletFks == null || b.walletFks!.contains(t.walletFk)))
            .fold<double>(0, (acc, t) => acc + t.amount.abs());
        final remaining = b.amount - spent;
        expect(remaining, greaterThanOrEqualTo(0),
            reason: 'Budget "${b.name}" overspent: spent=$spent > ${b.amount}');
        expect(remaining, lessThanOrEqualTo(b.amount));
      }

      // Pending inbox items + offline sandbox plugin seeded
      final pending = await db.select(db.pendingTransactions).get();
      expect(pending.length, greaterThanOrEqualTo(2));
      final plugins = await db.select(db.installedPlugins).get();
      expect(plugins.any((p) => p.pluginId == 'offline-sandbox-demo'), isTrue);
    });
  });

  group('DemoModeManager isolation & recovery', () {
    test('enter/exit demo keeps real DB empty and returns to expected steps',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('ezwallet_demo_test_');
      addTearDown(() async {
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      });

      final deletedDbs = <String>[];
      FinanceDatabase openTmpDb(String name) => FinanceDatabase(
            NativeDatabase(File('${tmpDir.path}/$name.sqlite')),
          );

      database = openTmpDb(DemoModeManager.realDbName);
      // Confirm real DB starts empty
      expect(await database.select(database.transactions).get(), isEmpty);

      DemoModeManager.constructDbOverride = (name) async => openTmpDb(name);
      DemoModeManager.deleteDbOverride = (name) async {
        deletedDbs.add(name);
        final f = File('${tmpDir.path}/$name.sqlite');
        if (await f.exists()) await f.delete();
      };

      // Enter from Step 1 (index 1)
      await DemoModeManager.enterDemoMode(
        returnStep: 1,
        prefs: sharedPreferences,
      );
      expect(DemoModeManager.isActive, isTrue);
      expect(sharedPreferences.getBool(DemoModeManager.demoModeActiveKey), isTrue);
      expect((await database.select(database.transactions).get()).length,
          greaterThanOrEqualTo(40));

      // Real DB file remains completely untouched / empty
      final checkReal = openTmpDb(DemoModeManager.realDbName);
      expect(await checkReal.select(checkReal.transactions).get(), isEmpty);
      await checkReal.close();

      // Exit via "Thoát demo" -> returns to Step 1
      final backStep = await DemoModeManager.exitDemoMode(
        startUsingApp: false,
        prefs: sharedPreferences,
      );
      expect(backStep, 1);
      expect(DemoModeManager.isActive, isFalse);
      expect(deletedDbs, contains(DemoModeManager.demoDbName));
      expect(await database.select(database.transactions).get(), isEmpty);
      await database.close();

      // Re-enter and exit via "Bắt đầu sử dụng" without policy accepted -> Step 3 (index 2)
      database = openTmpDb(DemoModeManager.realDbName);
      await DemoModeManager.enterDemoMode(
        returnStep: 0,
        prefs: sharedPreferences,
      );
      final jumpWithoutPolicy = await DemoModeManager.exitDemoMode(
        startUsingApp: true,
        prefs: sharedPreferences,
      );
      expect(jumpWithoutPolicy, 2);
      await database.close();

      // With policy accepted -> Step 4 (index 3: Create wallet)
      database = openTmpDb(DemoModeManager.realDbName);
      await PolicyConsentPrefs.recordAcceptance(sharedPreferences);
      await DemoModeManager.enterDemoMode(
        returnStep: 0,
        prefs: sharedPreferences,
      );
      final jumpWithPolicy = await DemoModeManager.exitDemoMode(
        startUsingApp: true,
        prefs: sharedPreferences,
      );
      expect(jumpWithPolicy, 3);
      await database.close();
    });

    test('cold-start recovery wipes leftover demo DB if killed mid-demo',
        () async {
      final deleted = <String>[];
      DemoModeManager.deleteDbOverride = (name) async => deleted.add(name);
      await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, true);
      await sharedPreferences.setInt(DemoModeManager.demoReturnStepKey, 1);

      final recovered =
          await DemoModeManager.recoverIfKilledDuringDemo(sharedPreferences);
      expect(recovered, isTrue);
      expect(deleted, contains(DemoModeManager.demoDbName));
      expect(DemoModeManager.isActive, isFalse);
      expect(
        DemoModeManager.consumePendingOnboardingStep(sharedPreferences),
        1,
      );
    });
  });

  group('Consent defaults & Wi-Fi download gate', () {
    test('policy consent records version and ISO-8601 timestamp', () async {
      expect(
        PolicyConsentPrefs.hasAcceptedCurrentPolicy(sharedPreferences),
        isFalse,
      );
      await PolicyConsentPrefs.recordAcceptance(sharedPreferences);
      expect(
        PolicyConsentPrefs.hasAcceptedCurrentPolicy(sharedPreferences),
        isTrue,
      );
      expect(
        PolicyConsentPrefs.getAcceptedVersion(sharedPreferences),
        PolicyConsentPrefs.currentPolicyVersion,
      );
      expect(
        DateTime.tryParse(
          PolicyConsentPrefs.getAcceptedAt(sharedPreferences) ?? '',
        ),
        isNotNull,
      );
    });

    test('anonymous signals default ON and stop immediately when disabled or in demo',
        () async {
      expect(AutoRuleConsentPrefs.isEnabled(sharedPreferences), isTrue);

      final payload = StructuralSignalPayload(
        schemaVersion: 1,
        appBuild: 2482,
        packageName: 'com.sample.bank',
        direction: 'expense',
        abstractTemplate: 'GD -<AMT>',
        patternHash: 'abc123',
        ephemeralBucket: '2026-12-25',
      );

      // Blocked when switched off
      await AutoRuleConsentPrefs.setEnabled(sharedPreferences, false);
      expect(AutoRuleConsentPrefs.isEnabled(sharedPreferences), isFalse);
      final sentWhenOff = await SignalUploader.sendIfEligible(
        prefs: sharedPreferences,
        payload: payload,
        endpointUrlOverride: 'https://example.invalid/signals',
      );
      expect(sentWhenOff, isFalse);

      // Blocked in Demo Mode even if enabled
      await AutoRuleConsentPrefs.setEnabled(sharedPreferences, true);
      DemoModeManager.activeNotifier.value = true;
      final sentInDemo = await SignalUploader.sendIfEligible(
        prefs: sharedPreferences,
        payload: payload,
        endpointUrlOverride: 'https://example.invalid/signals',
      );
      expect(sentInDemo, isFalse);
    });

    test('Wi-Fi-only preference defaults ON and blocks non-Wi-Fi downloads',
        () async {
      expect(WifiOnlyDownloadPrefs.isEnabled(sharedPreferences), isTrue);

      WifiOnlyDownloadPrefs.isOnWifiOverride = () async => false;
      expect(
        await WifiOnlyDownloadPrefs.canDownloadNow(prefs: sharedPreferences),
        isFalse,
      );

      WifiOnlyDownloadPrefs.isOnWifiOverride = () async => true;
      expect(
        await WifiOnlyDownloadPrefs.canDownloadNow(prefs: sharedPreferences),
        isTrue,
      );

      await WifiOnlyDownloadPrefs.setEnabled(false, sharedPreferences);
      WifiOnlyDownloadPrefs.isOnWifiOverride = () async => false;
      expect(
        await WifiOnlyDownloadPrefs.canDownloadNow(prefs: sharedPreferences),
        isTrue,
      );
    });
  });

  group('Legal docs & Demo banner across Pro themes and viewports', () {
    testWidgets('LegalDocPage shows verbatim publisher info in VI and EN',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: const [ProTokens.dark]),
          home: const LegalDocPage(
            initialType: LegalDocType.privacyPolicy,
            forceVietnamese: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('SANGDITOIVE'), findsWidgets);
      expect(
        find.textContaining(
          "GINGER's Lab (thương hiệu của người phát hành SANGDITOIVE)",
        ),
        findsWidgets,
      );
      expect(find.textContaining('lequangdai.spc@gmail.com'), findsWidgets);
      expect(find.textContaining('Vietnam - 84+ 865366368'), findsWidgets);
      expect(find.textContaining('BẬT SẴN'), findsWidgets);

      // Toggle to English and scroll to section 2
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.textContaining('ENABLED BY DEFAULT'), findsWidgets);
    });

    for (final entry in <String, ProTokens>{
      'okxDark': ProTokens.okxDark,
      'okxLight': ProTokens.okxLight,
      'pocketDark': ProTokens.pocketDark,
      'pocketLight': ProTokens.pocketLight,
    }.entries) {
      for (final size in const [Size(360, 800), Size(1024, 768)]) {
        testWidgets(
            'PreviewDemoWarning renders cleanly in ${entry.key} @ ${size.width.toInt()}x${size.height.toInt()}',
            (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          DemoModeManager.activeNotifier.value = true;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                brightness: entry.value.brightness,
                useMaterial3: true,
              ).copyWith(extensions: [entry.value]),
              home: const Scaffold(
                body: Column(
                  children: [
                    PreviewDemoWarning(),
                    Expanded(child: SizedBox()),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Đang xem chế độ demo'), findsOneWidget);
          expect(find.text('Thoát demo'), findsOneWidget);
          expect(find.text('Bắt đầu sử dụng'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('v3 Step 1 (Hạng mục 0 + Hạng mục 1)', () {
    test('demo wallets include NetWorth/Switcher/List display flags and zero (Mẫu) leaks in VI/EN',
        () async {
      for (final isVi in [true, false]) {
        final db = _inMemoryDb();
        addTearDown(db.close);
        await seedVietnameseDemoDatabase(
          db,
          referenceNow: DateTime(2026, 12, 25, 14, 0),
          isVietnamese: isVi,
        );

        final wallets = await db.select(db.wallets).get();
        for (final w in wallets) {
          expect(
            w.homePageWidgetDisplay,
            containsAll([
              HomePageWidgetDisplay.WalletSwitcher,
              HomePageWidgetDisplay.WalletList,
              HomePageWidgetDisplay.NetWorth,
            ]),
          );
          expect(w.name.toLowerCase(), isNot(contains('mẫu')));
          expect(w.name.toLowerCase(), isNot(contains('demo-')));
        }

        final txs = await db.select(db.transactions).get();
        for (final t in txs) {
          expect(t.name.toLowerCase(), isNot(contains('(mẫu)')));
          expect(t.name.toLowerCase(), isNot(contains('hư cấu')));
          expect(t.note.toLowerCase(), isNot(contains('(mẫu)')));
          expect(t.note.toLowerCase(), isNot(contains('hư cấu')));
        }

        final pending = await db.select(db.pendingTransactions).get();
        for (final p in pending) {
          expect(p.rawAppPkg ?? '', isNot(contains('demo.bank')));
          expect(p.sanitizedSnippet.toLowerCase(), isNot(contains('mẫu')));
        }

        final symbols = await db.select(db.stockSymbolsCache).get();
        for (final s in symbols) {
          expect(s.organName.toLowerCase(), isNot(contains('mẫu')));
          expect(s.organName.toLowerCase(), isNot(contains('hư cấu')));
        }

        final plugins = await db.select(db.installedPlugins).get();
        for (final p in plugins) {
          expect(p.name.toLowerCase(), isNot(contains('mẫu')));
        }
      }
    });

    test('watchTotalWithCountOfWallet emits 0 immediately when wallet list is empty',
        () async {
      final db = _inMemoryDb();
      addTearDown(db.close);

      final result = await db
          .watchTotalWithCountOfWallet(
            allWallets: AllWallets(list: [], indexedByPk: {}),
          )
          .first
          .timeout(const Duration(seconds: 2));
      expect(result?.total, 0);
      expect(result?.count, 0);
    });

    test('DemoModeManager saves and restores selectedWalletPk cleanly', () async {
      final tempDir = await Directory.systemTemp.createTemp('ezwallet_selpk_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      Future<FinanceDatabase> openFileDb(String name) async =>
          FinanceDatabase(NativeDatabase(File('${tempDir.path}/$name.sqlite')));
      Future<void> delFileDb(String name) async {
        for (final suffix in ['', '-wal', '-shm']) {
          final f = File('${tempDir.path}/$name.sqlite$suffix');
          if (f.existsSync()) await f.delete();
        }
      }

      DemoModeManager.constructDbOverride = openFileDb;
      DemoModeManager.deleteDbOverride = delFileDb;
      appStateSettings['selectedWalletPk'] = 'real-wallet-42';
      database = await openFileDb('db');

      await DemoModeManager.enterDemoMode(
        returnStep: 0,
        isVietnamese: true,
        prefs: sharedPreferences,
      );
      expect(appStateSettings['selectedWalletPk'], 'demo-wallet-cash');

      await DemoModeManager.exitDemoMode(
        startUsingApp: false,
        prefs: sharedPreferences,
      );
      expect(appStateSettings['selectedWalletPk'], 'real-wallet-42');
      await database.close();
    });

    testWidgets('LegalDocPage displays DRAFT and Vietnamese precedence notice in EN',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: const [ProTokens.dark]),
          home: const LegalDocPage(
            initialType: LegalDocType.termsOfUse,
            forceVietnamese: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('DRAFT'), findsWidgets);
      expect(
        find.textContaining('Vietnamese version prevails'),
        findsWidgets,
      );
      expect(
        find.textContaining('Trường hợp có khác biệt, bản tiếng Việt được ưu tiên'),
        findsWidgets,
      );
    });

    testWidgets('PreviewDemoButton has no compass icon', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: const [ProTokens.okxDark]),
          home: Scaffold(
            body: PreviewDemoButton(
              nextNavigation: ({bool generatePreview = false, int? returnStep}) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.explore_outlined), findsNothing);
      expect(find.byIcon(Icons.explore_rounded), findsNothing);
      expect(find.byIcon(Icons.explore), findsNothing);
    });

    testWidgets(
        'OnBoardingPage Step 0 shows VN/UK flag picker (>=48dp) and removes legacy step clutter',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: const [ProTokens.okxDark]),
          home: const OnBoardingPage(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final vnBtn = find.bySemanticsLabel('Tiếng Việt');
      final enBtn = find.bySemanticsLabel('English');
      expect(vnBtn, findsOneWidget);
      expect(enBtn, findsOneWidget);
      expect(tester.getSize(vnBtn).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(vnBtn).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(enBtn).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(enBtn).height, greaterThanOrEqualTo(48));

      // No numeric step counter or legacy Google/Skip labels
      expect(find.text('1/6'), findsNothing);
      expect(find.text('Skip to consent'), findsNothing);
      expect(find.text('Next highlight'), findsNothing);
      expect(find.text('Sign in with Google'), findsNothing);
      expect(find.text('Đăng nhập Google & Sao lưu'), findsNothing);
      expect(find.byIcon(Icons.explore_outlined), findsNothing);
    });
  });
}

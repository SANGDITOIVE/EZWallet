import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/demo_feature_tour.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart' show popRoute;
import 'package:budget/main.dart' show resolveSafeTimezoneLocation;
import 'package:budget/widgets/openPopup.dart'
    show openLoadingPopup, openPopup;
import 'package:budget/widgets/watchAllWallets.dart'
    show WatchSelectedWalletPk, selectedWalletPkController;
import 'package:budget/pages/homePage/homePageNetWorth.dart';
import 'package:budget/pages/homePage/homePageWalletSwitcher.dart';
import 'package:budget/pages/legalDocsPage.dart';
import 'package:budget/pages/onBoardingPage.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/network/wifi_only_download_prefs.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_data/parsers/rules_ota_updater.dart';
import 'package:budget/v2_data/parsers/structural_fingerprint.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart'
    show driveSyncGatewayProvider;
import 'package:budget/v2_data/sync/drive_sync_gateway.dart'
    show InMemoryDriveSyncGateway;
import 'package:budget/v2_features/charts/pie_chart_3d.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart'
    show ChangeNotifierProvider, MultiProvider, Provider;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tz;

FinanceDatabase _inMemoryDb() => FinanceDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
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
    hasOnboardedNotifier.value = false;
    DemoModeManager.activeNotifier.value = false;
    DemoModeManager.pendingOnboardingStepNotifier.value = null;
    DemoModeManager.pendingOnboardingFeatureIndexNotifier.value = null;
    DemoModeManager.activeTourNotifier.value = null;
    DemoModeManager.completedToursNotifier.value = <DemoFeatureTour>{};
    DemoModeManager.onDatabaseSwapped = null;
    WifiOnlyDownloadPrefs.isOnWifiOverride = null;
  });

  tearDown(() async {
    DemoModeManager.constructDbOverride = null;
    DemoModeManager.deleteDbOverride = null;
    WifiOnlyDownloadPrefs.isOnWifiOverride = null;
  });

  group('Vietnamese VND Demo Seed Data', () {
    test('seeds clean 4-wallet Vietnamese VND data with transfers and zero legacy Cashew artifacts',
        () async {
      for (final isVi in [true, false]) {
        final db = _inMemoryDb();
        addTearDown(db.close);

        final refNow = DateTime(2026, 12, 25, 14, 0);
        await seedVietnameseDemoDatabase(
          db,
          referenceNow: refNow,
          isVietnamese: isVi,
        );

        final wallets = await db.select(db.wallets).get();
        expect(wallets.length, 4);
        final expectedNames = isVi
            ? {'Tiền mặt', 'Tài khoản ngân hàng', 'Quỹ tiết kiệm', 'Ví chứng khoán'}
            : {'Cash', 'Bank account', 'Savings fund', 'Stock wallet'};
        expect(wallets.map((w) => w.name).toSet(), expectedNames);
        for (final w in wallets) {
          expect(w.currency, 'vnd');
          expect(w.decimals, 0);
          expect(w.name.toLowerCase(), isNot(contains('euro')));
          expect(w.name.toLowerCase(), isNot(contains('bitcoin')));
          expect(w.name.toLowerCase(), isNot(equals('bank')));
          expect(
            w.homePageWidgetDisplay,
            containsAll([
              HomePageWidgetDisplay.WalletSwitcher,
              HomePageWidgetDisplay.WalletList,
              HomePageWidgetDisplay.NetWorth,
            ]),
          );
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

        // Paired inter-wallet transfers (>= 3 valid pairs, excluded from budgets)
        final txByPk = {for (final t in txs) t.transactionPk: t};
        final outgoingTransfers =
            txs.where((t) => t.pairedTransactionFk != null).toList();
        expect(outgoingTransfers.length, greaterThanOrEqualTo(3));
        for (final outTx in outgoingTransfers) {
          final inTx = txByPk[outTx.pairedTransactionFk];
          expect(inTx, isNotNull);
          expect(inTx!.walletFk, isNot(equals(outTx.walletFk)));
          expect(inTx.amount, closeTo(outTx.amount.abs(), 0.01));
          expect(outTx.budgetFksExclude ?? const <String>[],
              contains('transfer_excluded'));
          expect(inTx.budgetFksExclude ?? const <String>[],
              contains('transfer_excluded'));
        }

        // Each wallet has a distinct, strictly positive effective balance
        final walletBalances = <String, double>{};
        for (final w in wallets) {
          walletBalances[w.walletPk] = txs
              .where((t) => t.walletFk == w.walletPk && t.paid)
              .fold<double>(0, (acc, t) => acc + t.amount);
        }
        final quotes = await db.select(db.stockQuotesCache).get();
        final quoteBySymbol = {for (final q in quotes) q.symbol: q.price};
        final trades = await db.select(db.stockTrades).get();
        final stockMarketValue = trades
            .where((t) => t.side == 'buy')
            .fold<double>(0, (acc, t) => acc + t.quantity * (quoteBySymbol[t.symbol] ?? 0));
        walletBalances['demo-wallet-stocks'] =
            (walletBalances['demo-wallet-stocks'] ?? 0) + stockMarketValue;

        for (final entry in walletBalances.entries) {
          expect(entry.value, greaterThan(0),
              reason: 'Wallet ${entry.key} balance must be > 0');
        }
        expect(walletBalances.values.toSet().length, 4,
            reason: 'All 4 wallets should have distinct balances');

        // Stock snapshot cashVnd & final market value match live seeded values
        final snapshots = await db.select(db.portfolioDailySnapshots).get();
        final latestSnapshot = (snapshots..sort((a, b) => a.dateIso.compareTo(b.dateIso))).last;
        expect(latestSnapshot.cashVnd, closeTo(28760000, 1));
        expect(latestSnapshot.stockMarketValueVnd, closeTo(stockMarketValue, 1));

        // All dates relative to refNow (within ~70 days, no ancient hardcoded years)
        for (final t in txs) {
          final diffDays = refNow.difference(t.dateCreated).inDays;
          expect(diffDays, inInclusiveRange(-1, 70));
        }

        // Budgets sanity check (excluding transfers / category '0'): 0 <= remaining <= budget
        final budgets = await db.select(db.budgets).get();
        expect(budgets.length, greaterThanOrEqualTo(2));
        for (final b in budgets) {
          final spent = txs
              .where((t) =>
                  !t.income &&
                  t.categoryFk != '0' &&
                  t.pairedTransactionFk == null &&
                  !(t.budgetFksExclude?.contains('transfer_excluded') ?? false) &&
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
      }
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

      // Enter from Feature slide 4 (index 4: Stocks)
      await DemoModeManager.enterDemoMode(
        returnStep: 1,
        returnFeatureIndex: 4,
        initialTour: DemoFeatureTour.stocks,
        prefs: sharedPreferences,
      );
      expect(DemoModeManager.isActive, isTrue);
      expect(DemoModeManager.activeTourNotifier.value, DemoFeatureTour.stocks);
      expect(sharedPreferences.getBool(DemoModeManager.demoModeActiveKey), isTrue);
      expect((await database.select(database.transactions).get()).length,
          greaterThanOrEqualTo(40));

      DemoModeManager.markTourCompleted(DemoFeatureTour.stocks);
      expect(DemoModeManager.completedToursNotifier.value,
          contains(DemoFeatureTour.stocks));

      // Real DB file remains completely untouched / empty
      final checkReal = openTmpDb(DemoModeManager.realDbName);
      expect(await checkReal.select(checkReal.transactions).get(), isEmpty);
      await checkReal.close();

      // Exit via "Thoát demo" -> returns to Step 1, exact feature slide 4
      final backStep = await DemoModeManager.exitDemoMode(
        startUsingApp: false,
        prefs: sharedPreferences,
      );
      expect(backStep, 1);
      expect(
        DemoModeManager.consumePendingOnboardingFeatureIndex(sharedPreferences),
        4,
      );
      expect(DemoModeManager.activeTourNotifier.value, isNull);
      expect(DemoModeManager.completedToursNotifier.value, isEmpty);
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

      // With policy accepted -> Step 5 (index 4: Create wallet)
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
      expect(jumpWithPolicy, 4);
      await database.close();
    });

    test('cold-start recovery wipes leftover demo DB if killed mid-demo',
        () async {
      final deleted = <String>[];
      DemoModeManager.deleteDbOverride = (name) async => deleted.add(name);
      await sharedPreferences.setBool(DemoModeManager.demoModeActiveKey, true);
      await sharedPreferences.setInt(DemoModeManager.demoReturnStepKey, 1);
      await sharedPreferences.setInt(
          DemoModeManager.demoReturnFeatureIndexKey, 3);
      DemoModeManager.activeTourNotifier.value = DemoFeatureTour.multiWallet;
      DemoModeManager.markTourCompleted(DemoFeatureTour.voice);

      final recovered =
          await DemoModeManager.recoverIfKilledDuringDemo(sharedPreferences);
      expect(recovered, isTrue);
      expect(deleted, contains(DemoModeManager.demoDbName));
      expect(DemoModeManager.isActive, isFalse);
      expect(DemoModeManager.activeTourNotifier.value, isNull);
      expect(DemoModeManager.completedToursNotifier.value, isEmpty);
      expect(
        DemoModeManager.consumePendingOnboardingStep(sharedPreferences),
        1,
      );
      expect(
        DemoModeManager.consumePendingOnboardingFeatureIndex(sharedPreferences),
        3,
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
    testWidgets('LegalDocPage shows verbatim publisher info, TOC, hides phone & tech jargon, and hides draft when disabled',
        (tester) async {
      addTearDown(() => LegalDocPage.showDraftOverride = null);
      LegalDocPage.showDraftOverride = false;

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
      expect(find.textContaining('865366368'), findsNothing);
      expect(find.textContaining('Khu vực:'), findsWidgets);
      expect(find.textContaining('Hà Nội, Việt Nam'), findsWidgets);
      expect(find.text('Mục lục'), findsOneWidget);
      expect(find.textContaining('BẢN NHÁP'), findsNothing);
      expect(find.textContaining('BẬT SẴN'), findsWidgets);
      expect(find.textContaining('Gửi thống kê ẩn danh'), findsWidgets);
      expect(find.textContaining('Tự động ghi nhận & Thông báo'), findsWidgets);

      for (final jargon in [
        'schemaVersion',
        'appBuild',
        'packageName',
        'patternHash',
        'ephemeralBucket',
        'Cloudflare Worker',
        'abstractTemplate',
      ]) {
        expect(find.textContaining(jargon), findsNothing,
            reason: 'Technical identifier "$jargon" leaked in LegalDocPage VI');
      }

      // Toggle to English and scroll to section 2
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('Contents'), findsOneWidget);
      expect(find.textContaining('DRAFT'), findsNothing);
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.textContaining('ENABLED BY DEFAULT'), findsWidgets);
      expect(find.textContaining('Share anonymous stats'), findsWidgets);
      expect(find.textContaining('Auto-capture & Alerts'), findsWidgets);
      expect(find.textContaining('865366368'), findsNothing);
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
          expect(find.text('Thử tính năng'), findsOneWidget);
          expect(find.text('Thoát demo'), findsOneWidget);
          expect(find.text('Bắt đầu dùng thật'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets(
        'PreviewDemoWarning opens 6-feature checklist sheet with completion checkmarks',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      DemoModeManager.activeNotifier.value = true;
      DemoModeManager.markTourCompleted(DemoFeatureTour.voice);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: Brightness.dark,
            useMaterial3: true,
          ).copyWith(extensions: const [ProTokens.okxDark]),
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

      await tester.tap(find.text('Thử tính năng'));
      await tester.pumpAndSettle();

      expect(find.text('Thử 6 tính năng'), findsOneWidget);
      for (final tour in DemoFeatureTour.values) {
        expect(find.text(tour.title(true)), findsOneWidget);
      }
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.text('Quay lại giới thiệu'), findsOneWidget);
      expect(find.text('Bắt đầu dùng thật'), findsNWidgets(2));

      await tester.tap(find.text(DemoFeatureTour.stocks.title(true)));
      await tester.pumpAndSettle();
      expect(DemoModeManager.activeTourNotifier.value, DemoFeatureTour.stocks);
      expect(find.text('Thử 6 tính năng'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'HomePageNetWorth renders 4 positive pie slices on first entry to demo',
        (tester) async {
      final db = _inMemoryDb();
      addTearDown(() async {
        await tester.runAsync(() async {
          await db
              .close()
              .timeout(const Duration(seconds: 2), onTimeout: () {});
        });
      });
      await tester.runAsync(() async {
        await seedVietnameseDemoDatabase(
          db,
          referenceNow: DateTime(2026, 12, 25, 14, 0),
          isVietnamese: true,
        );
      });
      database = db;
      appStateSettings = await getDefaultPreferences();
      appStateSettings['hasOnboarded'] = false;
      appStateSettings['previewDemo'] = true;
      appStateSettings['selectedWalletPk'] = 'demo-wallet-cash';
      appStateSettings['netWorthAllWallets'] = true;
      appStateSettings['batterySaver'] = false;
      appStateSettings['disableShadows'] = false;
      appStateSettings['locale'] = 'vi';
      final wallets = (await tester.runAsync(() => db.select(db.wallets).get()))!;
      final allWallets = AllWallets(
        list: wallets,
        indexedByPk: {for (final w in wallets) w.walletPk: w},
      );

      for (final tokens in [ProTokens.okxDark, ProTokens.pocketLight]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey<String>(tokens.style.name + tokens.brightness.name),
            overrides: [
              v2DatabaseProvider.overrideWithValue(db),
              driveSyncGatewayProvider.overrideWithValue(
                InMemoryDriveSyncGateway(),
              ),
            ],
            child: MultiProvider(
              providers: [
                Provider<AllWallets>.value(value: allWallets),
                ChangeNotifierProvider<SelectedWalletPk>.value(
                  value: SelectedWalletPk(selectedWalletPk: 'demo-wallet-cash'),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData(
                  brightness: tokens.brightness,
                  useMaterial3: true,
                ).copyWith(extensions: [tokens]),
                home: const Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HomePageWalletSwitcher(),
                        HomePageNetWorth(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 250));

        expect(
          tester.takeException(),
          isNull,
          reason:
              'HomePageNetWorth threw in ${tokens.style.name}/${tokens.brightness.name}',
        );
        for (final wName in [
          'Tiền mặt',
          'Tài khoản ngân hàng',
          'Quỹ tiết kiệm',
          'Ví chứng khoán',
        ]) {
          expect(
            find.text(wName),
            findsWidgets,
            reason:
                'Wallet "$wName" missing from switcher/chart in ${tokens.style.name}/${tokens.brightness.name}',
          );
        }
        final pieFinder = find.byType(Interactive3DPieChart);
        expect(pieFinder, findsOneWidget);
        final pie = tester.widget<Interactive3DPieChart>(pieFinder);
        expect(
          pie.slices.length,
          4,
          reason: 'Expected 4 wallet slices on first render',
        );
        for (final slice in pie.slices) {
          expect(
            slice.value,
            greaterThan(0),
            reason: 'Slice ${slice.label} should be positive',
          );
        }
      }

      // Tear down widget tree; `addTearDown` closes Drift with timeout outside FakeAsync.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
    });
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

    testWidgets('LegalDocPage displays DRAFT (in debug) and Vietnamese precedence notice in EN',
        (tester) async {
      addTearDown(() => LegalDocPage.showDraftOverride = null);
      LegalDocPage.showDraftOverride = true;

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

    test('OnboardingVideoPool honors maxLiveControllers and motion-disabled state',
        () {
      final pool = OnboardingVideoPool(maxLiveControllers: 2, enableVideo: true);
      addTearDown(pool.dispose);
      expect(pool.shouldPlayVideo, isTrue);

      // Before an asset fails/is missing, poster-only fallback must be false so
      // frame 0 stays locked 1:1 with the incoming video.
      expect(
        pool.isPosterOnlyFallback('assets/onboarding/media/v0_welcome_dark.mp4'),
        isFalse,
      );

      // activateDuringSwipe must never throw or evict controllers mid-swipe.
      pool.activateDuringSwipe('assets/onboarding/media/v1_voice_dark.mp4');
      expect(pool.liveControllerCount, 0);

      pool.setMotionDisabled(true);
      expect(pool.shouldPlayVideo, isFalse);
      expect(pool.liveControllerCount, 0);

      pool.setMotionDisabled(false);
      expect(pool.shouldPlayVideo, isTrue);

      pool.setLifecyclePaused(true);
      expect(pool.shouldPlayVideo, isFalse);

      pool.setLifecyclePaused(false);
      expect(pool.shouldPlayVideo, isTrue);
    });

    testWidgets(
        'OnBoardingPage v3 full-bleed renders cleanly across Pro styles, phone/tablet, and reduce-motion/battery-saver',
        (tester) async {
      final configs = <(String, ProTokens, Size, bool, bool)>[
        ('okxDark-phone', ProTokens.okxDark, const Size(360, 800), false, false),
        ('okxDark-tablet', ProTokens.okxDark, const Size(1024, 768), false, false),
        ('pocketLight-phone', ProTokens.pocketLight, const Size(360, 800), false, false),
        ('pocketLight-tablet', ProTokens.pocketLight, const Size(1024, 768), false, false),
        ('pocketDark-reduceMotion', ProTokens.pocketDark, const Size(412, 915), true, false),
        ('okxLight-powerSave', ProTokens.okxLight, const Size(412, 915), false, true),
      ];

      addTearDown(() => PowerSaveModeDetector.overrideValue = null);

      for (final (label, tokens, size, reduceMotion, powerSave) in configs) {
        PowerSaveModeDetector.overrideValue = powerSave;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: tokens.brightness,
              useMaterial3: true,
            ).copyWith(extensions: [tokens]),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                disableAnimations: reduceMotion,
                platformBrightness: tokens.brightness,
              ),
              child: OnBoardingPage(
                key: ValueKey<String>(label),
                enableVideo: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull, reason: 'Failed on $label');
        expect(find.textContaining('EZWallet Pro • Local-first'), findsNothing,
            reason: 'Legacy tag chip leaked on $label');
        expect(find.bySemanticsLabel('Tiếng Việt'), findsOneWidget,
            reason: 'Missing VN flag on $label');
        expect(find.bySemanticsLabel('English'), findsOneWidget,
            reason: 'Missing UK flag on $label');

        // Advance to Feature Slide 0 (V1 Voice): flags must disappear.
        final startBtn = find.byType(FilledButton).first;
        await tester.tap(startBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(tester.takeException(), isNull,
            reason: 'Slide V1 failed on $label');
        expect(find.bySemanticsLabel('Tiếng Việt'), findsNothing,
            reason: 'VN flag should only appear on Welcome ($label)');
        expect(find.bySemanticsLabel('English'), findsNothing,
            reason: 'UK flag should only appear on Welcome ($label)');
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    test('all 16 onboarding MP4 videos and 16 WebP posters are bundled within 25 MiB budget',
        () async {
      const stems = <String>[
        'v0_welcome_dark',
        'v0_welcome_light',
        'v1_voice_dark',
        'v1_voice_light',
        'v2_notif_dark',
        'v2_notif_light',
        'v3_receipt_dark',
        'v3_receipt_light',
        'v4_wallet_dark',
        'v4_wallet_light',
        'v5_stock_dark',
        'v5_stock_light',
        'v6_plugin_dark',
        'v6_plugin_light',
        'v7_header_dark',
        'v7_header_light',
      ];

      expect(OnboardingMediaScene.formHeader.darkAssetStem, 'v7_header_dark');
      expect(OnboardingMediaScene.formHeader.lightAssetStem, 'v7_header_light');
      expect(
        OnboardingMediaScene.formHeader.fallbackPosterAssetPath(isLight: false),
        'assets/onboarding/media/v0_welcome_dark_poster.webp',
      );
      expect(
        OnboardingMediaScene.formHeader.fallbackPosterAssetPath(isLight: true),
        'assets/onboarding/media/v0_welcome_light_poster.webp',
      );

      int totalBytes = 0;
      for (final stem in stems) {
        final posterPath = 'assets/onboarding/media/${stem}_poster.webp';
        final videoPath = 'assets/onboarding/media/$stem.mp4';

        final posterData = await rootBundle.load(posterPath);
        expect(
          posterData.lengthInBytes,
          greaterThan(1024),
          reason: 'Poster asset missing or unexpectedly small: $posterPath',
        );

        final videoData = await rootBundle.load(videoPath);
        expect(
          videoData.lengthInBytes,
          greaterThan(10000),
          reason: 'Video asset missing or unexpectedly small: $videoPath',
        );
        expect(
          videoData.lengthInBytes,
          lessThanOrEqualTo(3 * 1024 * 1024),
          reason: 'Video asset exceeds 3 MiB budget: $videoPath',
        );

        totalBytes += posterData.lengthInBytes + videoData.lengthInBytes;
      }

      expect(
        totalBytes,
        lessThanOrEqualTo(25 * 1024 * 1024),
        reason: 'Total onboarding media exceeds 25 MiB budget: $totalBytes B',
      );
    });

    testWidgets(
        'OnBoardingPage uses Split-View on landscape tablets and full-bleed on portrait tablets',
        (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Landscape tablets: Welcome + Feature slide + Form steps 2..5
      for (final (label, tokens, size) in <(String, ProTokens, Size)>[
        ('okxDark-1024x768', ProTokens.okxDark, const Size(1024, 768)),
        ('pocketLight-1280x800', ProTokens.pocketLight, const Size(1280, 800)),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: tokens.brightness,
              useMaterial3: true,
            ).copyWith(extensions: [tokens]),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                platformBrightness: tokens.brightness,
              ),
              child: OnBoardingPage(
                key: ValueKey<String>('tablet-story-$label'),
                enableVideo: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Welcome failed on $label');
        expect(
          find.byKey(const Key('onboarding_tablet_split_story')),
          findsOneWidget,
          reason: 'Expected Split-View story on $label',
        );

        // Advance to Feature slide 0 (V1)
        await tester.tap(find.byType(FilledButton).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: 'Slide V1 failed on $label');
        expect(
          find.byKey(const Key('onboarding_tablet_split_story')),
          findsOneWidget,
        );

        for (final step in [2, 3, 4, 5]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                brightness: tokens.brightness,
                useMaterial3: true,
              ).copyWith(extensions: [tokens]),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  platformBrightness: tokens.brightness,
                ),
                child: OnBoardingPage(
                  key: ValueKey<String>('tablet-form-$label-$step'),
                  initialStep: step,
                  enableVideo: false,
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Form step $step failed on $label',
          );
          expect(
            find.byKey(const Key('onboarding_tablet_split_form')),
            findsOneWidget,
            reason: 'Expected Split-View form step $step on $label',
          );
        }
      }

      // Portrait tablet: full-bleed story & single-column form (no Split-View)
      for (final (label, tokens) in <(String, ProTokens)>[
        ('okxDark-portrait-800x1280', ProTokens.okxDark),
        ('pocketLight-portrait-800x1280', ProTokens.pocketLight),
      ]) {
        const size = Size(800, 1280);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: tokens.brightness,
              useMaterial3: true,
            ).copyWith(extensions: [tokens]),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                platformBrightness: tokens.brightness,
              ),
              child: OnBoardingPage(
                key: ValueKey<String>('portrait-story-$label'),
                enableVideo: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Failed on $label');
        expect(
          find.byKey(const Key('onboarding_tablet_split_story')),
          findsNothing,
        );

        await tester.tap(find.byType(FilledButton).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: 'V1 failed on $label');

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: tokens.brightness,
              useMaterial3: true,
            ).copyWith(extensions: [tokens]),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                platformBrightness: tokens.brightness,
              ),
              child: OnBoardingPage(
                key: ValueKey<String>('portrait-form-$label'),
                initialStep: 2,
                enableVideo: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Form failed on $label');
        expect(
          find.byKey(const Key('onboarding_tablet_split_form')),
          findsNothing,
        );
      }
    });

    test('resolveSafeTimezoneLocation never throws on legacy/invalid tablet timezones',
        () {
      tz.initializeTimeZones();
      for (final raw in <String?>[
        'Asia/Ho_Chi_Minh',
        'Asia/Saigon',
        'GMT+07:00',
        'Invalid/Zone',
        '',
        null,
      ]) {
        final loc = resolveSafeTimezoneLocation(raw);
        expect(loc.name, isNotEmpty, reason: 'Failed for raw tz=$raw');
      }
    });

    test('AndroidPermissionStatuses detects OEM autostart brands accurately', () {
      expect(
        const AndroidPermissionStatuses(manufacturer: 'Xiaomi').hasOemAutoStart,
        isTrue,
      );
      expect(
        const AndroidPermissionStatuses(manufacturer: 'samsung').hasOemAutoStart,
        isTrue,
      );
      expect(
        const AndroidPermissionStatuses(manufacturer: 'Google').hasOemAutoStart,
        isFalse,
      );
      expect(
        const AndroidPermissionStatuses().hasOemAutoStart,
        isFalse,
      );
    });

    testWidgets(
        'OnBoardingPage follows device brightness (dark->Web3 Dark, light->Pocket Light)',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(412, 915),
              platformBrightness: Brightness.dark,
            ),
            child: OnBoardingPage(
              key: ValueKey<String>('device-dark'),
              enableVideo: false,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final darkCtx = tester.element(find.byType(OnBoardingPageBody));
      expect(darkCtx.pro.style, ProStyle.okx);
      expect(darkCtx.pro.brightness, Brightness.dark);

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(412, 915),
              platformBrightness: Brightness.light,
            ),
            child: OnBoardingPage(
              key: ValueKey<String>('device-light'),
              enableVideo: false,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final lightCtx = tester.element(find.byType(OnBoardingPageBody));
      expect(lightCtx.pro.style, ProStyle.pocketGlass);
      expect(lightCtx.pro.brightness, Brightness.light);
    });

    testWidgets('OnBoardingPage v4 copy, check icon, footer notes, and step order work cleanly',
        (tester) async {
      final prevDb = _inMemoryDb();
      database = prevDb;
      addTearDown(() async {
        await tester.runAsync(() async {
          await prevDb
              .close()
              .timeout(const Duration(seconds: 2), onTimeout: () {});
        });
      });
      await tester.runAsync(() async {
        await initializeDefaultDatabase();
      });
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(412, 915),
              platformBrightness: Brightness.light,
            ),
            child: OnBoardingPage(
              enableVideo: false,
              showPhoneSetupOverride: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Welcome v4 copy
      expect(find.text('Tiền bạc, gọn một chỗ.'), findsOneWidget);
      expect(find.text('Ghi nhanh, quản lý dễ dàng'), findsOneWidget);
      expect(find.text('Trải nghiệm'), findsOneWidget);

      // Slide 0: Voice
      await tester.tap(find.text('Bắt đầu'));
      await tester.pumpAndSettle();
      expect(find.text('Giữ và nói để nhập liệu'), findsOneWidget);
      expect(find.text('Ăn phở Thìn hết 65 nghìn tiền mặt'), findsOneWidget);
      expect(find.text('Cần tải gói dữ liệu (~28–38 MB)'), findsOneWidget);

      // Slide 1: Notifications (inline check icon, no Android note)
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ngân hàng báo. Đã ghi nhận'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.text('Chỉ trên Android.'), findsNothing);

      // Slide 2: Receipt -> Slide 3: Wallets -> Slide 4: Stocks -> Slide 5: Plugins
      for (int i = 0; i < 4; i++) {
        await tester.tap(find.text('Tiếp tục'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Tiện lợi - Cá nhân hóa'), findsOneWidget);
      expect(find.text('Chỉ trên Android.'), findsNothing);

      // Step 2: Policy
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Dữ liệu của bạn'), findsOneWidget);
      expect(
        find.text('Có thể tùy chỉnh lại bất cứ khi nào trong Cài đặt'),
        findsOneWidget,
      );

      // Step 3: Permissions & Why
      await tester.tap(find.text('Đồng ý và tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Quyền và lý do'), findsOneWidget);
      expect(find.text('Ứng dụng chỉ hỏi khi bạn cần dùng.'), findsOneWidget);

      // Step 4: Create First Wallet (with Skip)
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Tạo ví đầu tiên'), findsOneWidget);
      expect(find.text('Bỏ qua'), findsOneWidget);

      // Skip wallet -> Step 5: Phone Setup (Android)
      await tester.ensureVisible(find.text('Bỏ qua'));
      await tester.tap(find.text('Bỏ qua'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('Thiết lập điện thoại'), findsOneWidget);
      expect(find.text('Cho phép thông báo'), findsOneWidget);
      expect(find.text('Quyền đọc thông báo'), findsOneWidget);
      expect(find.text('Không giới hạn tiết kiệm pin'), findsOneWidget);

      // Non-blocking continue -> Step 6: Done
      await tester.ensureVisible(find.text('Tiếp tục'));
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Hoàn tất'), findsOneWidget);
      expect(find.text('Thống kê ẩn danh'), findsOneWidget);
      expect(find.text('Quyền thông báo, giọng nói, khóa AI'), findsOneWidget);

      // Non-Android skips Phone Setup step directly from Wallet -> Done
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(412, 915),
              platformBrightness: Brightness.dark,
            ),
            child: OnBoardingPage(
              key: ValueKey<String>('no-phone-setup'),
              initialStep: 4,
              enableVideo: false,
              showPhoneSetupOverride: false,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Tạo ví đầu tiên'), findsOneWidget);
      await tester.ensureVisible(find.text('Bỏ qua'));
      await tester.tap(find.text('Bỏ qua'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('Hoàn tất'), findsOneWidget);
      expect(find.text('Thiết lập điện thoại'), findsNothing);
    });

    testWidgets(
      'tablet popRoute dismisses root-navigator openPopup & openLoadingPopup without popping nested page',
      (tester) async {
        appStateSettings['materialYou'] = false;
        appStateSettings['outlinedIcons'] = false;
        appStateSettings['reduceMotion'] = true;

        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late BuildContext nestedContext;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const <ThemeExtension<dynamic>>[ProTokens.okxDark],
            ),
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (ctx) {
                  nestedContext = ctx;
                  return const Scaffold(
                    body: Center(child: Text('NESTED_ONBOARDING_ALIVE')),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('NESTED_ONBOARDING_ALIVE'), findsOneWidget);

        // 1. Open confirmation popup on tablet (pushes onto root navigator)
        openPopup(
          nestedContext,
          title: 'Try demo mode',
          onCancelLabel: 'Cancel',
          onCancel: () => popRoute(nestedContext),
          onSubmitLabel: 'Open demo',
          onSubmit: () => popRoute(nestedContext),
        );
        await tester.pumpAndSettle();
        expect(find.text('Try demo mode'), findsOneWidget);

        // Tap Open demo -> must dismiss root dialog and keep nested page alive
        await tester.tap(find.text('Open demo'));
        await tester.pumpAndSettle();
        expect(find.text('Try demo mode'), findsNothing);
        expect(find.text('NESTED_ONBOARDING_ALIVE'), findsOneWidget);

        // 2. Open loading popup on tablet (pushes onto root navigator)
        openLoadingPopup(nestedContext);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // popRoute(nestedContext) must dismiss the loading popup cleanly
        popRoute(nestedContext);
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('NESTED_ONBOARDING_ALIVE'), findsOneWidget);
      },
    );

    testWidgets(
      'WatchSelectedWalletPk remounts cleanly on DB swap and hasOnboardedNotifier updates reactively',
      (tester) async {
        // Mount twice with different keys to simulate ProviderScope DB-epoch rebuild
        for (int epoch = 0; epoch < 3; epoch++) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<int>(epoch),
              home: const WatchSelectedWalletPk(
                child: Scaffold(body: Text('WALLET_STREAM_OK')),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('WALLET_STREAM_OK'), findsOneWidget);
        }
        expect(selectedWalletPkController.stream.isBroadcast, isTrue);

        // hasOnboardedNotifier must flip synchronously when updateSettings runs
        expect(hasOnboardedNotifier.value, isFalse);
        await updateSettings(
          'hasOnboarded',
          true,
          updateGlobalState: false,
        );
        expect(hasOnboardedNotifier.value, isTrue);
      },
    );
  });
}

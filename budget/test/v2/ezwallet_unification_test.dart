import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/premiumPage.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_features/charts/charts_dashboard_page.dart';
import 'package:budget/v2_features/charts/charts_providers.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/settings_auto/android_permissions_page.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull, Column;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
    appStateSettings = {
      'iOSEmulate': false,
      'outlinedIcons': false,
      'increaseTextContrast': false,
      'materialYou': false,
      'accentSystemColor': false,
      'batterySaver': false,
      'font': 'Inter',
      'purchaseID': null,
    };
  });

  group('EZwallet Unification — Branding, Pro Unlock, Permissions & Responsive',
      () {
    test('App name is EZwallet and navBarIconsData exposes unified 5-tab keys',
        () {
      expect(globalAppName, 'EZwallet');
      final icons = getNavBarIconsData();
      expect(icons.containsKey('home'), isTrue);
      expect(icons.containsKey('transactions'), isTrue);
      expect(icons.containsKey('inboxReview'), isFalse);
      expect(icons['loans']?.navigationIndexedStackIndex, 17);
      expect(icons['allSpending']?.navigationIndexedStackIndex, 7);
      expect(icons['analytics']?.navigationIndexedStackIndex, 19);
      expect(icons['more']?.labelShort, 'more-short');
    });

    testWidgets(
        'Pro features unlocked: hidePremiumPopup true, PremiumBanner empty, LockedFeature & FadeOutAndLockFeature unlocked',
        (tester) async {
      expect(hidePremiumPopup(), isTrue);
      expect(premiumPopupEnabled, isFalse);

      var actionCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light().copyWith(
            extensions: [
              getAppColors(
                brightness: Brightness.light,
                themeData: ThemeData.light(),
                accentColor: Colors.blue,
              ),
            ],
          ),
          home: Scaffold(
            body: Column(
              children: [
                const PremiumBanner(),
                LockedFeature(
                  showLock: true,
                  actionAfter: () => actionCalled = true,
                  child: const Text('Custom Color Picker'),
                ),
                const FadeOutAndLockFeature(
                  child: Text('Full Spending History Graph'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byIcon(Icons.lock_outlined), findsNothing);
      expect(find.text('Full Spending History Graph'), findsOneWidget);
      await tester.tap(find.byType(LockedFeature));
      await tester.pump();
      expect(actionCalled, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'V2ThemeContext adapts to Cashew AppColors when V2Colors extension is absent',
        (tester) async {
      late V2Colors resolved;
      const customSeed = Color(0xFF006D5B);
      final baseTheme = ThemeData.light(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: customSeed),
      );
      final appColors = getAppColors(
        brightness: Brightness.light,
        themeData: baseTheme,
        accentColor: customSeed,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: baseTheme.copyWith(extensions: [appColors]),
          home: Builder(
            builder: (context) {
              resolved = context.v2Colors;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved.accent, baseTheme.colorScheme.primary);
      expect(resolved.income, appColors.colors['incomeAmount']);
      expect(resolved.expense, appColors.colors['expenseAmount']);
    });

    testWidgets(
        'AndroidPermissionsAndSyncPage displays granted badges immediately and has zero overflow at 320x700 and 360x780',
        (tester) async {
      const channel = MethodChannel('com.sangditoive.ezwallet/v2_native_queue');
      var grantAll = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getAndroidPermissionStatuses') {
          return <String, dynamic>{
            'notificationListenerEnabled': grantAll,
            'ignoringBatteryOptimizations': grantAll,
            'postNotificationsEnabled': grantAll,
            'androidSdkInt': 34,
          };
        }
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      for (final size in const [Size(320, 700), Size(360, 780)]) {
        grantAll = size.width == 320;
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(size),
            child: MaterialApp(
              theme: V2Theme.light(),
              home: const Scaffold(
                body: AndroidPermissionsAndSyncPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        if (grantAll) {
          expect(find.text('Đã cấp quyền'), findsOneWidget);
          expect(find.text('Không giới hạn'), findsOneWidget);
          expect(
            find.text('Tự động ghi nhận giao dịch đã sẵn sàng'),
            findsOneWidget,
          );
        } else {
          expect(find.text('Chưa cấp quyền'), findsOneWidget);
          expect(find.text('Đang bị tối ưu'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'ChartsDashboardPage renders symmetrically with zero overflow at 320x700 and 360x780',
        (tester) async {
      final anchor = DateTime(2026, 12, 17, 12, 0);
      final raw = RawChartsBundle(
        wallets: const [
          WalletSummaryView(
            walletId: 'vcb',
            name: 'Vietcombank Tài khoản Thanh toán Chính',
            balanceMinor: 125500000,
          ),
          WalletSummaryView(
            walletId: 'momo',
            name: 'Ví điện tử MoMo Cá nhân',
            balanceMinor: 8450000,
          ),
        ],
        categoryNames: const {
          'salary': 'Lương thưởng cuối năm',
          'food': 'Ăn uống nhà hàng & tiếp khách',
          'coffee': 'Cà phê & Đồ uống',
        },
        entries: [
          LedgerEntryView(
            id: 'tx_inc',
            title: 'Lương tháng 12 + Thưởng dự án',
            amountMinor: 125500000,
            isIncome: true,
            isTransfer: false,
            isRefund: false,
            walletId: 'vcb',
            walletName: 'Vietcombank Tài khoản Thanh toán Chính',
            categoryId: 'salary',
            categoryName: 'Lương thưởng cuối năm',
            occurredAt: DateTime(2026, 12, 5, 9, 0),
          ),
          LedgerEntryView(
            id: 'tx_exp',
            title: 'Tiệc tất niên công ty & gia đình',
            amountMinor: 14850000,
            isIncome: false,
            isTransfer: false,
            isRefund: false,
            walletId: 'vcb',
            walletName: 'Vietcombank Tài khoản Thanh toán Chính',
            categoryId: 'food',
            categoryName: 'Ăn uống nhà hàng & tiếp khách',
            occurredAt: DateTime(2026, 12, 10, 19, 30),
          ),
        ],
        budgets: [
          BudgetConfigView(
            budgetId: 'b_food',
            name: 'Ngân sách Ăn uống & Tiếp khách Tháng 12',
            limitMinor: 20000000,
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31, 23, 59, 59),
            categoryFks: const ['food', 'coffee'],
          ),
        ],
      );

      for (final size in const [Size(320, 700), Size(360, 780)]) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              v2ChartsRawStreamProvider.overrideWith((ref) => Stream.value(raw)),
              v2ChartsFilterProvider.overrideWith(
                (ref) => ChartsFilterState(anchorDate: anchor),
              ),
            ],
            child: MaterialApp(
              theme: V2Theme.light(),
              home: const Scaffold(
                body: ChartsDashboardPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Thu nhập'), findsOneWidget);
        expect(find.text('Chi tiêu ròng'), findsOneWidget);
        expect(find.text('Hoàn tiền đã trừ'), findsOneWidget);
        expect(find.text('Tiết kiệm ròng'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'InboxSwipePage Tinder deck & Compact list render with zero overflow at 320x700 and 360x780',
        (tester) async {
      final db = FinanceDatabase(NativeDatabase.memory());
      await db.into(db.pendingTransactions).insert(
            PendingTransactionsCompanion.insert(
              id: 'p_long_1',
              source: 'notification',
              merchantOrTitle:
                  'HIGHLANDS COFFEE & TEA FLAGSHIP THẢO ĐIỀN QUẬN 2',
              amountMinor: 125500000,
              direction: 'expense',
              suggestedWalletId: const Value('Vietcombank Tài khoản Chính'),
              suggestedCategoryId: const Value('coffee'),
              dedupeHash: 'hash_long_1',
              occurredAt: DateTime(2026, 12, 17, 10, 30),
              createdAt: DateTime(2026, 12, 17, 10, 30),
              sanitizedSnippet:
                  'GD -125,500,000 VND tai HIGHLANDS COFFEE THAO DIEN',
            ),
          );

      for (final size in const [Size(320, 700), Size(360, 780)]) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [v2DatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: V2Theme.light(),
              home: Scaffold(
                body: const InboxSwipePage(
                  embeddedInCashew: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Danh sách'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      final closeFuture = db.close();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => closeFuture);
    });
  });
}

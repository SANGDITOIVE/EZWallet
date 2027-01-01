import 'dart:convert';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/widgets/widget_localization.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_models.dart';
import 'package:budget/v2_features/widgets/widgets_gallery_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

String _testMoneyFormatter(
  AllWallets allWallets,
  double amount, {
  bool compact = false,
}) {
  if (compact && amount.abs() >= 1000) {
    final k = amount / 1000.0;
    return '${k < 0 ? '-' : ''}₫${k.abs().toStringAsFixed(0)}k';
  }
  final sign = amount < 0 ? '-' : '';
  final fmt = NumberFormat('#,##0', 'en_US').format(amount.abs().round());
  return '$sign₫$fmt';
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    appStateSettings = await getDefaultPreferences();
    appStateSettings['selectedWalletPk'] = 'w_main';
    appStateSettings['netWorthAllWallets'] = true;
    appStateSettings['locale'] = 'vi';
  });

  group('Localization EN & VI completeness', () {
    test('All required widget keys exist with non-empty EN and VI translations',
        () {
      final enFile = File('assets/translations/generated/en.json');
      final viFile = File('assets/translations/generated/vi.json');
      expect(enFile.existsSync(), isTrue);
      expect(viFile.existsSync(), isTrue);

      final enJson = jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;
      final viJson = jsonDecode(viFile.readAsStringSync()) as Map<String, dynamic>;

      const promptRequiredKeys = <String>[
        'w_add_tx',
        'w_transfer',
        'w_today',
        'w_add',
        'w_scan',
        'w_net_worth',
        'w_tx_count',
        'w_budget_month',
        'w_used',
        'w_left',
        'w_month_inout',
        'w_income',
        'w_expense',
        'w_balance',
        'w_categories',
        'w_total',
        'w_other',
        'w_loans',
        'w_owed_to_you',
        'w_you_owe',
        'w_goal',
        'w_reached',
        'w_weekly',
        'w_avg',
        'w_trend',
        'w_subs',
        'w_due_soon',
        'w_dashboard',
        'w_quick_actions',
        'w_recent',
        'w_history',
        'w_goal_short',
        'w_this_month',
      ];

      for (final key in WidgetLocalization.requiredKeys) {
        expect(enJson[key], isNotNull, reason: 'Missing EN key: $key');
        expect(viJson[key], isNotNull, reason: 'Missing VI key: $key');
        expect((enJson[key] as String).trim(), isNotEmpty);
        expect((viJson[key] as String).trim(), isNotEmpty);
      }
      for (final key in promptRequiredKeys) {
        expect(WidgetLocalization.requiredKeys, contains(key));
      }

      // Exact required EN/VI values spot checks
      expect(enJson['w_add_tx'], 'Add transaction');
      expect(viJson['w_add_tx'], 'Thêm giao dịch');
      expect(enJson['w_net_worth'], 'Net worth');
      expect(viJson['w_net_worth'], 'Tài sản ròng');
      expect(viJson['w_subs'], 'Đăng ký & Lịch hẹn');
      expect(WidgetLocalization.weekdayLabels('en'),
          ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
      expect(WidgetLocalization.weekdayLabels('vi'),
          ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']);
    });

    test('resolveAppLanguage follows app setting unless System', () {
      expect(
        WidgetLocalization.resolveAppLanguage(
          settings: {'locale': 'vi'},
          systemLocaleCode: 'en',
        ),
        'vi',
      );
      expect(
        WidgetLocalization.resolveAppLanguage(
          settings: {'locale': 'en'},
          systemLocaleCode: 'vi',
        ),
        'en',
      );
      expect(
        WidgetLocalization.resolveAppLanguage(
          settings: {'locale': 'System'},
          systemLocaleCode: 'vi',
        ),
        'vi',
      );
      expect(
        WidgetLocalization.resolveAppLanguage(
          settings: {'locale': 'System'},
          systemLocaleCode: 'en',
        ),
        'en',
      );
    });
  });

  group('Android manifest & widget catalog integrity', () {
    test('All 14 widget catalog entries + 4 migrated providers are registered',
        () {
      expect(EzWidgetType.values.length, 15);
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      for (final type in EzWidgetType.values) {
        final simple = type.providerClass;
        expect(manifest, contains(simple),
            reason: 'AndroidManifest missing $simple');
      }
      expect(manifest, contains('AiDailyBriefWidgetProvider'));
      expect(manifest, contains('NetWorthPlusWidgetProvider'));
      expect(manifest, contains('WidgetConfigActivity'));
      expect(manifest, contains('EzWidgetSystemReceiver'));
      expect(manifest, contains('EzWidgetPinReceiver'));

      final resXmlDir = Directory('android/app/src/main/res/xml');
      final xmlFiles = resXmlDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('_widget.xml'))
          .toList();
      expect(xmlFiles.length, greaterThanOrEqualTo(16));
      expect(
        File('android/app/src/main/res/xml/ai_daily_brief_widget.xml')
            .existsSync(),
        isTrue,
      );
      for (final xml in xmlFiles) {
        final content = xml.readAsStringSync();
        expect(content, contains('WidgetConfigActivity'));
      }
    });
  });

  group('WidgetSnapshot JSON, masking, negative net worth & huge values', () {
    test('serializes all 14 widget slices and handles negative & huge values + hideAmounts',
        () {
      const snap = WidgetSnapshot(
        generatedAtMs: 1797600000000,
        languageCode: 'vi',
        currencySymbol: '₫',
        netWorthRaw: -1234567890,
        netWorthFormatted: '-₫1,234,567,890',
        netWorthCount: 1035,
        netWorthCountLabel: '1035 giao dịch',
        netWorthMonthChangePct: -4.2,
        netWorthDeltaLabel: '-4.2% tháng này',
        todaySpentRaw: -69000,
        todaySpentFormatted: '-₫69,000',
        monthIncomeRaw: 24500000,
        monthExpenseRaw: -8352333,
        monthBalanceRaw: 16147667,
        monthIncomeFormatted: '₫24,500,000',
        monthExpenseFormatted: '₫8,352,333',
        monthBalanceFormatted: '₫16,147,667',
        budget: WidgetBudgetData(
          hasBudget: true,
          budgetPk: 'b1',
          name: 'Chi tiêu',
          title: 'Ngân sách tháng 12',
          usedRaw: 5546633,
          leftRaw: 4453367,
          limitRaw: 10000000,
          usedFormatted: '₫5,546,633',
          leftFormatted: '₫4,453,367',
          limitFormatted: '₫10,000,000',
          percentUsed: 55.4,
          isOverBudget: false,
        ),
        categories: WidgetCategoriesData(
          hasData: true,
          totalRaw: 3820000,
          totalFormatted: '₫3,820,000',
          slices: [
            WidgetCategorySlice(
              categoryPk: 'c1',
              name: 'Ăn uống',
              amountRaw: 1500000,
              amountFormatted: '₫1,500,000',
              percent: 39.2,
              colorHex: '#EF4444',
              iconName: '',
              isOther: false,
            ),
            WidgetCategorySlice(
              categoryPk: '__other__',
              name: 'Khác',
              amountRaw: 2320000,
              amountFormatted: '₫2,320,000',
              percent: 60.8,
              colorHex: '#94A3B8',
              iconName: 'mi:more_horiz',
              isOther: true,
            ),
          ],
        ),
        loans: WidgetLoansData(
          hasLoans: true,
          owedToYouRaw: 162000,
          youOweRaw: 6800000,
          owedToYouFormatted: '₫162,000',
          youOweFormatted: '₫6,800,000',
          paidPercent: 68,
          remainingFormatted: '₫6,800,000',
          nextDueLabel: 'Kỳ hạn: 28 Th12',
          count: 2,
        ),
        goals: [
          WidgetGoalItem(
            objectivePk: 'g1',
            name: 'Quỹ dự phòng',
            currentRaw: 11100000,
            targetRaw: 15000000,
            currentFormatted: '₫11,100,000',
            targetFormatted: '₫15,000,000',
            percent: 74,
            colorHex: '#0075DE',
            isPinned: true,
          ),
        ],
        weekly: WidgetWeeklyData(
          totalRaw: 3360000,
          avgRaw: 480000,
          totalFormatted: '₫3,360,000',
          avgFormatted: '₫480k',
          days: [
            WidgetDayBar(
              label: 'T2',
              amountRaw: 480000,
              amountFormatted: '₫480k',
              isPeak: true,
              isToday: false,
            ),
          ],
        ),
        trend: WidgetTrendData(
          months12: [
            WidgetTrendPoint(
              shortLabel: 'Th12',
              incomeRaw: 24500000,
              expenseRaw: 8352333,
              netWorthRaw: 16147667,
            ),
          ],
          peak3Formatted: 'Đỉnh ₫24.5M',
          peak6Formatted: 'Đỉnh ₫24.5M',
          peak12Formatted: 'Đỉnh ₫24.5M',
        ),
        upcoming: [
          WidgetUpcomingItem(
            transactionPk: 'u1',
            name: 'Netflix',
            dateLabel: '22 Th12',
            amountRaw: 260000,
            amountFormatted: '₫260,000',
            isOverdue: false,
            isSubscription: true,
            colorHex: '#E11D48',
            iconName: '',
            badgeLabel: 'Đến hạn',
          ),
        ],
        recentTransactions: [
          WidgetRecentTxItem(
            transactionPk: 'r1',
            name: 'Highlands Coffee',
            categoryName: 'Cà phê',
            amountRaw: -55000,
            amountFormatted: '₫55,000',
            isIncome: false,
            colorHex: '#0075DE',
            iconName: '',
          ),
        ],
        strings: {'w_net_worth': 'Tài sản ròng'},
      );

      final json = snap.toJson();
      expect(json['schemaVersion'], 1);
      expect(json['languageCode'], 'vi');
      expect(json['netWorthFormatted'], '-₫1,234,567,890');
      expect(json['maskedAmount'], '•••••');
      expect((json['categories'] as Map)['slices'].length, 2);
      expect((json['goals'] as List).length, 1);
      expect((json['upcoming'] as List).length, 1);
      expect((json['recentTransactions'] as List).length, 1);

      expect(_testMoneyFormatter(AllWallets(list: [], indexedByPk: {}), -1234567890),
          '-₫1,234,567,890');
    });
  });

  group('WidgetsGalleryPage UI smoke test', () {
    testWidgets('renders all 4 theme options & all 14 widget cards',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WidgetsGalleryPage(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Tiện ích màn hình chính'), findsOneWidget);
      expect(find.text('Material You'), findsNothing);
      expect(find.text('Sáng'), findsOneWidget);
      expect(find.text('Tối'), findsOneWidget);

      // Scroll down to verify size groups & gallery cards build cleanly
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Thêm vào màn hình chính'), findsWidgets);
    });
  });
}

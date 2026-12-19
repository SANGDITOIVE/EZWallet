import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/charts/budget_bullet_card.dart';
import 'package:budget/v2_features/charts/cashflow_chart_card.dart';
import 'package:budget/v2_features/charts/category_donut_card.dart';
import 'package:budget/v2_features/charts/net_worth_trend_card.dart';
import 'package:budget/v2_features/charts/pie_chart_3d.dart';
import 'package:budget/v2_features/charts/spending_heatmap_card.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapPro({
  required Brightness brightness,
  required Widget child,
}) {
  final ThemeData theme =
      brightness == Brightness.dark ? getDarkTheme() : getLightTheme();
  return EasyLocalization(
    supportedLocales: const [Locale('en')],
    path: 'assets/translations/generated',
    fallbackLocale: const Locale('en'),
    saveLocale: false,
    useOnlyLangCode: true,
    child: Builder(builder: (locCtx) {
      return ProExperienceScope(
        motion: const MotionSettings(enabled: false),
        haptics: HapticService(settings: const HapticSettings(enabled: false)),
        child: MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
          locale: locCtx.locale,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );
    }),
  );
}

void main() {
  late Map<String, dynamic> backup;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await initializeDateFormatting('en');
  });

  setUp(() {
    backup = Map<String, dynamic>.from(appStateSettings);
    appStateSettings['appStyle'] = 'pro';
    appStateSettings['appBackgroundTheme'] = 'none';
    appStateSettings['batterySaver'] = false;
    appStateSettings['disableShadows'] = false;
    appStateSettings['materialYou'] = false;
    appStateSettings['font'] = 'Inter';
  });

  tearDown(() {
    appStateSettings
      ..clear()
      ..addAll(backup);
  });

  group('Phase 7: Pro Charts & RepaintBoundary', () {
    testWidgets('Interactive3DPieChart wraps CustomPaint in RepaintBoundary in Pro Dark & Light',
        (tester) async {
      final slices = [
        const Pie3DSlice(id: '1', label: 'Cash', value: 600, color: Colors.green),
        const Pie3DSlice(id: '2', label: 'Bank', value: 400, color: Colors.blue),
      ];
      for (final b in [Brightness.dark, Brightness.light]) {
        await tester.pumpWidget(_wrapPro(
          brightness: b,
          child: SizedBox(
            width: 180,
            height: 150,
            child: Interactive3DPieChart(slices: slices, selectedIndex: 0),
          ),
        ));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(Interactive3DPieChart),
            matching: find.byType(RepaintBoundary),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('NetWorthTrendCard renders LineChart inside RepaintBoundary',
        (tester) async {
      final points = [
        NetWorthPoint(date: DateTime(2026, 12, 1), label: '01/12', balanceMinor: 1000000),
        NetWorthPoint(date: DateTime(2026, 12, 2), label: '02/12', balanceMinor: 1500000),
      ];
      await tester.pumpWidget(_wrapPro(
        brightness: Brightness.dark,
        child: NetWorthTrendCard(points: points),
      ));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(NetWorthTrendCard),
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );
    });

    testWidgets('CashflowChartCard, SpendingHeatmapCard, CategoryDonutCard, BudgetBulletCard render cleanly in Pro',
        (tester) async {
      final now = DateTime.now();
      await tester.pumpWidget(_wrapPro(
        brightness: Brightness.light,
        child: Column(
          children: [
            CashflowChartCard(
              buckets: [
                CashflowBucket(
                  label: 'T12',
                  start: DateTime(2026, 12, 1),
                  end: DateTime(2026, 12, 31),
                  incomeMinor: 5000000,
                  netExpenseMinor: 2500000,
                  refundMinor: 0,
                  netSavingsMinor: 2500000,
                ),
              ],
            ),
            SpendingHeatmapCard(
              days: [
                HeatmapDayCell(
                  date: now,
                  netExpenseMinor: 300000,
                  count: 2,
                  intensityLevel: 4,
                  transactions: const [],
                ),
              ],
            ),
            CategoryDonutCard(
              slices: [
                CategorySliceView(
                  categoryId: 'food',
                  categoryName: 'Food',
                  netExpenseMinor: 500000,
                  previousPeriodMinor: 476000,
                  sharePct: 100,
                  changePct: 5,
                  transactions: const [],
                ),
              ],
            ),
            BudgetBulletCard(
              budgets: [
                BudgetBulletView(
                  budgetId: 'b1',
                  name: 'Living',
                  limitMinor: 1000000,
                  spentMinor: 850000,
                  remainingMinor: 150000,
                  progressRatio: 0.85,
                  expectedPaceRatio: 0.65,
                  elapsedDays: 20,
                  totalDays: 30,
                  remainingDays: 10,
                  burnRatePerDayMinor: 42500,
                  safeDailyAllowanceMinor: 15000,
                  transactions: const [],
                ),
              ],
            ),
          ],
        ),
      ));
      await tester.pump();
      expect(find.byType(CashflowChartCard), findsOneWidget);
      expect(find.byType(SpendingHeatmapCard), findsOneWidget);
      expect(find.byType(CategoryDonutCard), findsOneWidget);
      expect(find.byType(BudgetBulletCard), findsOneWidget);
    });
  });

  group('Phase 8: Palette & Extension invariants', () {
    test('ProTokens categoryPalette provides 10 synchronized colors in both modes', () {
      expect(ProTokens.dark.categoryPalette.length, 10);
      expect(ProTokens.light.categoryPalette.length, 10);
      expect(ProTokens.dark.categoryColor(-1), isA<Color>());
      expect(ProTokens.light.categoryColor(99), isA<Color>());
    });
  });
}

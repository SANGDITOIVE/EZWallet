import 'dart:async';
import 'dart:io';

import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/home_widget_title_icon.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_features/charts/budget_bullet_card.dart';
import 'package:budget/v2_features/charts/cashflow_chart_card.dart';
import 'package:budget/v2_features/charts/category_donut_card.dart';
import 'package:budget/v2_features/charts/net_worth_trend_card.dart';
import 'package:budget/v2_features/charts/spending_heatmap_card.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/pieChart.dart';
import 'package:budget/widgets/transactionsAmountBox.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _wrapPro(Widget child, {Brightness brightness = Brightness.dark}) {
  final tokens = ProTokens.resolve(ProStyle.okx, brightness);
  final v2Colors =
      brightness == Brightness.dark ? V2Colors.amoledDark : V2Colors.light;
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      extensions: <ThemeExtension<dynamic>>[tokens, v2Colors],
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

Widget _wrapClassic(Widget child, {Brightness brightness = Brightness.light}) {
  final v2Colors =
      brightness == Brightness.dark ? V2Colors.amoledDark : V2Colors.light;
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      extensions: <ThemeExtension<dynamic>>[v2Colors],
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    appStateSettings['disableShadows'] = true;
    appStateSettings['font'] = 'Inter';
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
  });

  tearDown(() {
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
  });

  group('HomeWidgetTitleIcon', () {
    testWidgets('renders EzLucide rounded badge in both Pro and Classic themes',
        (tester) async {
      await tester.pumpWidget(_wrapPro(
        const HomeWidgetTitleIcon(
          icon: EzLucide.barChart3,
          boxSize: 32,
          iconSize: 17,
        ),
      ));
      expect(find.byIcon(EzLucide.barChart3), findsOneWidget);
      expect(find.byType(Image), findsNothing);

      await tester.pumpWidget(_wrapClassic(
        const HomeWidgetTitleIcon(
          icon: EzLucide.wallet,
          boxSize: 24,
          iconSize: 13,
        ),
      ));
      expect(find.byIcon(EzLucide.wallet), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('swaps to 3D Image.file live when Pro 3D pack is enabled',
        (tester) async {
      final bentoFile =
          File('plugin_samples/icon_pack_pro_3d/icons/bento_cashflow_dark.webp');
      expect(bentoFile.existsSync(), isTrue);

      await tester.pumpWidget(_wrapPro(
        const HomeWidgetTitleIcon(
          icon: EzLucide.arrowLeftRight,
          pro3dAsset: 'bento_cashflow_dark.webp',
          boxSize: 30,
          iconSize: 16,
        ),
      ));
      expect(find.byIcon(EzLucide.arrowLeftRight), findsOneWidget);
      expect(find.byType(Image), findsNothing);

      AssetPackRuntime.activeDecorations.value = {
        kPluginIdPro3d: ActiveDecorationPackState(
          pluginId: kPluginIdPro3d,
          name: 'Bộ Icon 3D Pro',
          version: '1.0.0',
          role: AssetPackRole.pro3d,
          versionDirPath: bentoFile.parent.path,
          imagePaths: {'bento_cashflow_dark.webp': bentoFile.path},
        ),
      };
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('All 5 Analytics Home cards show default EzLucide title icons', () {
    testWidgets('renders default icons when Pro 3D is inactive',
        (tester) async {
      await tester.pumpWidget(_wrapPro(
        const Column(
          children: [
            CashflowChartCard(buckets: []),
            SizedBox(height: 12),
            CategoryDonutCard(slices: []),
            SizedBox(height: 12),
            BudgetBulletCard(budgets: []),
            SizedBox(height: 12),
            SpendingHeatmapCard(days: []),
            SizedBox(height: 12),
            NetWorthTrendCard(points: []),
          ],
        ),
      ));

      expect(find.byIcon(EzLucide.arrowLeftRight), findsOneWidget);
      expect(find.byIcon(EzLucide.pieChart), findsOneWidget);
      expect(find.byIcon(EzLucide.target), findsOneWidget);
      expect(find.byIcon(EzLucide.calendarDays), findsOneWidget);
      expect(find.byIcon(EzLucide.trendingUp), findsOneWidget);
      expect(find.byType(HomeWidgetTitleIcon), findsNWidgets(5));
    });
  });

  group('TransactionsAmountBox with titleIcon', () {
    testWidgets('renders HomeWidgetTitleIcon and label cleanly', (tester) async {
      final controller = StreamController<TotalWithCount?>.broadcast();
      addTearDown(controller.close);
      final wallets = AllWallets(
        list: <TransactionWallet>[],
        indexedByPk: <String, TransactionWallet>{},
      );

      await tester.pumpWidget(
        Provider<AllWallets>.value(
          value: wallets,
          child: _wrapPro(
            SizedBox(
              width: 170,
              child: TransactionsAmountBox(
                label: 'Chi tiêu',
                titleIcon: EzLucide.trendingDown,
                textColor: Colors.red,
                totalWithCountStream: controller.stream,
              ),
            ),
          ),
        ),
      );
      controller.add(TotalWithCount(total: -150000, count: 3));
      await tester.pump(const Duration(milliseconds: 20));

      expect(find.byType(HomeWidgetTitleIcon), findsOneWidget);
      expect(find.byIcon(EzLucide.trendingDown), findsOneWidget);
      expect(find.text('Chi tiêu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('PieChartDisplay single-timer label reveal', () {
    testWidgets('reveals all labels in one tick after 450ms and disposes cleanly',
        (tester) async {
      final key = GlobalKey<PieChartDisplayState>();
      final items = List.generate(
        15,
        (i) => CategoryWithTotal(
          category: TransactionCategory(
            categoryPk: 'c$i',
            name: 'Cat $i',
            colour: '#22C55E',
            iconName: 'mi:restaurant',
            dateCreated: DateTime(2026, 1, 1),
            order: i,
            income: false,
          ),
          total: 100.0 + i,
          transactionCount: 1,
        ),
      );

      await tester.pumpWidget(_wrapPro(
        SizedBox(
          width: 240,
          height: 240,
          child: PieChartDisplay(
            key: key,
            data: items,
            totalSpent: 1605,
            setSelectedCategory: (_, __) {},
          ),
        ),
      ));

      expect(key.currentState!.showLabels, 0);
      await tester.pump(const Duration(milliseconds: 500));
      expect(key.currentState!.showLabels, greaterThanOrEqualTo(items.length));

      // Dispose cleanly before PinWheelReveal/PieChart animations complete.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  });
}

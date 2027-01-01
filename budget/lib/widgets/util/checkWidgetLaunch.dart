import 'dart:async';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart' show pageNavigationFrameworkKey;
import 'package:budget/pages/budgetsListPage.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/home/quick_add_bar.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_page.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';
import 'package:budget/pages/addWalletPage.dart';
import "package:budget/struct/throttler.dart";

class AndroidOnly extends StatelessWidget {
  const AndroidOnly({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid)
      return SizedBox.shrink();
    return child;
  }
}

class CheckWidgetLaunch extends StatefulWidget {
  const CheckWidgetLaunch({super.key});

  @override
  State<CheckWidgetLaunch> createState() => _CheckWidgetLaunchState();
}

Throttler widgetActionThrottler =
    Throttler(duration: Duration(milliseconds: 350));

class _CheckWidgetLaunchState extends State<CheckWidgetLaunch> {
  @override
  void initState() {
    super.initState();
    HomeWidget.setAppGroupId('WIDGET_GROUP_ID');
    Future.delayed(Duration(milliseconds: 50), () {
      _checkForWidgetLaunch();
    });
    HomeWidget.widgetClicked.listen(_launchedFromWidget);
  }

  void _checkForWidgetLaunch() {
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_launchedFromWidget);
  }

  // For some reason, older Android versions open an entirely new app instance... weird!
  // has this been fixed with: android:launchMode="singleInstance" ?
  void _launchedFromWidget(Uri? uri) async {
    // Only perform one widget action per launch/continue of the app
    if (!widgetActionThrottler.canProceed()) return;

    String widgetPayload = (uri ?? "").toString();
    final Uri? parsedUri = uri;
    final String routeHost =
        (parsedUri?.host.isNotEmpty == true ? parsedUri!.host : widgetPayload)
            .toLowerCase();

    if (widgetPayload == "addTransactionWidget" || routeHost == "addtransaction") {
      Future.delayed(Duration(milliseconds: 60), () {
        if (mounted) {
          showQuickAddFromBottomBar(context);
        }
      });
    } else if (widgetPayload == "transferTransactionWidget" ||
        routeHost == "transfer") {
      if (Provider.of<AllWallets>(context, listen: false)
              .indexedByPk[appStateSettings["selectedWalletPk"]] ==
          null) popAllRoutes(context);

      openBottomSheet(
        context,
        fullSnap: true,
        TransferBalancePopup(
          allowEditWallet: true,
          wallet: Provider.of<AllWallets>(context, listen: false)
              .indexedByPk[appStateSettings["selectedWalletPk"]],
          showAllEditDetails: true,
        ),
      );
    } else if (widgetPayload == "scanReceiptWidget" || routeHost == "scanreceipt") {
      Future.delayed(Duration(milliseconds: 80), () {
        if (mounted) {
          triggerReceiptScanFromWidget(context);
        }
      });
    } else if (widgetPayload == "netWorthLaunchWidget" ||
        routeHost == "allspending" ||
        routeHost == "categories") {
      pushRoute(
        context,
        WalletDetailsPage(
          wallet: null,
        ),
      );
    } else if (routeHost == "home") {
      popAllRoutes(context);
      pageNavigationFrameworkKey.currentState?.changePage(0);
    } else if (routeHost == "transactions" || routeHost == "history") {
      popAllRoutes(context);
      pageNavigationFrameworkKey.currentState?.changePage(1);
    } else if (routeHost == "budgets") {
      pushRoute(context, BudgetsListPage(enableBackButton: true));
    } else if (routeHost == "loans") {
      pushRoute(context, CreditDebtTransactions(isCredit: null));
    } else if (routeHost == "goals") {
      pushRoute(context, ObjectivesListPage(backButton: true));
    } else if (routeHost == "subscriptions") {
      pushRoute(context, SubscriptionsPage());
    } else if (routeHost == "scheduled") {
      pushRoute(
        context,
        UpcomingOverdueTransactions(overdueTransactions: null),
      );
    } else if (routeHost == "ai-brief") {
      if (AiCopilotRuntime.instance.isTabVisible) {
        pushRoute(context, const AiCopilotHubPage(showBackButton: true));
      } else {
        pushRoute(context, const PluginsHubPage());
      }
    } else if (routeHost == "plugins") {
      pushRoute(context, const PluginsHubPage());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.shrink();
  }
}

class RenderHomePageWidgets extends StatefulWidget {
  const RenderHomePageWidgets({super.key});

  @override
  State<RenderHomePageWidgets> createState() => RenderHomePageWidgetsState();
}

Future updateWidgetColorsAndText(BuildContext context) async {
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return;
  await Future.delayed(Duration(milliseconds: 250), () async {
    await WidgetSyncCoordinator.refreshAndBroadcast();
  });
}

class RenderHomePageWidgetsState extends State<RenderHomePageWidgets> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () async {
      updateWidgetColorsAndText(context);
    });
  }

  void refreshState() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TransactionWallet>>(
      stream: database.getAllPinnedWallets(HomePageWidgetDisplay.NetWorth).$1,
      builder: (context, snapshot) {
        List<String>? walletPks =
            (snapshot.data ?? []).map((item) => item.walletPk).toList();
        if (walletPks.length <= 0 ||
            appStateSettings["netWorthAllWallets"] == true) walletPks = null;
        return Container(
          child: StreamBuilder<TotalWithCount?>(
            stream: database.watchTotalWithCountOfWallet(
              isIncome: null,
              allWallets: Provider.of<AllWallets>(context),
              followCustomPeriodCycle: true,
              cycleSettingsExtension: "NetWorth",
              searchFilters: SearchFilters(walletPks: walletPks ?? []),
            ),
            builder: (context, snapshot) {
              Future.delayed(Duration.zero, () async {
                WidgetSyncCoordinator.scheduleRefresh();
              });

              return const SizedBox.shrink();
            },
          ),
        );
      },
    );
  }
}

import 'package:budget/colors.dart';
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/homePage/homePageHeatmap.dart';
import 'package:budget/pages/homePage/homePageLineGraph.dart';
import 'package:budget/pages/homePage/homePageNetWorth.dart';
import 'package:budget/pages/homePage/homePageObjectives.dart';
import 'package:budget/pages/homePage/homePagePieChart.dart';
import 'package:budget/pages/homePage/homePageWalletList.dart';
import 'package:budget/pages/homePage/homePageWalletSwitcher.dart';
import 'package:budget/pages/homePage/homeTransactions.dart';
import 'package:budget/pages/homePage/homePageUsername.dart';
import 'package:budget/pages/homePage/homePageBudgets.dart';
import 'package:budget/pages/homePage/homePageUpcomingTransactions.dart';
import 'package:budget/pages/homePage/homePageAllSpendingSummary.dart';
import 'package:budget/v2_features/ai_copilot/widgets/home_ai_daily_brief_card.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/homePage/homePageCreditDebts.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/ratingPopup.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/util/keepAliveClientMixin.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/swipeToSelectTransactions.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_avoidance.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:budget/widgets/scrollbarWrap.dart';
import 'package:budget/widgets/slidingSelectorIncomeExpense.dart';
import 'package:budget/widgets/linearGradientFadedEdges.dart';
import 'package:budget/widgets/pullDownToRefreshSync.dart';
import 'package:budget/widgets/util/rightSideClipper.dart';
import 'package:flutter/services.dart';
import 'package:budget/widgets/util/checkWidgetLaunch.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/widgets/app_frosted_header.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/v2_features/charts/charts_dashboard_page.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/review_popup.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_stage_overlay.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/stocks/widgets/home_market_index_card.dart';
import 'package:budget/v2_features/stocks/widgets/home_stock_portfolio_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/pro_tokens.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    Key? key,
  }) : super(key: key);

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with TickerProviderStateMixin {
  void refreshState() {
    setState(() {});
  }

  void scrollToTop({int duration = 1200}) {
    // if (_scrollController.offset <= 0) {
    //   pushRoute(context, EditHomePage());
    // } else {

    // }
    _scrollController.animateTo(0,
        duration: Duration(
            milliseconds:
                (getPlatform() == PlatformOS.isIOS ? duration * 0.2 : duration)
                    .round()),
        curve: getPlatform() == PlatformOS.isIOS
            ? Curves.easeInOut
            : Curves.elasticOut);
  }

  bool showElevation = false;
  final ValueNotifier<bool> _isScrolledNotifier = ValueNotifier<bool>(false);
  late ScrollController _scrollController;
  late AnimationController _animationControllerHeader;
  late AnimationController _animationControllerHeader2;
  int selectedSlidingSelector = 1;

  void initState() {
    super.initState();
    _animationControllerHeader = AnimationController(vsync: this, value: 1);
    _animationControllerHeader2 = AnimationController(vsync: this, value: 1);

    _scrollController = ScrollController();
    _scrollController.addListener(_scrollListener);
  }

  _scrollListener() {
    final bool scrolled =
        _scrollController.hasClients && _scrollController.offset > 4.0;
    if (scrolled != _isScrolledNotifier.value) {
      _isScrolledNotifier.value = scrolled;
    }
    double percent = _scrollController.offset / (200);
    if (percent <= 1) {
      double offset = _scrollController.offset;
      if (percent >= 1) offset = 0;
      _animationControllerHeader.value = 1 - offset / (200);
      _animationControllerHeader2.value = 1 - offset * 2 / (200);
    }
  }

  @override
  void dispose() {
    _isScrolledNotifier.dispose();
    _animationControllerHeader.dispose();
    _animationControllerHeader2.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool areAllDisabledAfterTransactionsList(
      Map<String, Widget?> homePageSections) {
    int countAfter = -1;
    for (String sectionKey in appStateSettings["homePageOrder"]) {
      if (sectionKey == "transactionsList" &&
          homePageSections[sectionKey] != null) {
        countAfter = 0;
      } else if (countAfter == 0 && homePageSections[sectionKey] != null) {
        countAfter++;
      }
    }
    return countAfter == 0;
  }

  @override
  Widget build(BuildContext context) {
    context.locale.toString();
    bool showUsername = appStateSettings["username"] != "";
    bool showGreeting = appStateSettings["enableGreetingMessage"] == true;
    Widget slidingSelector = GestureDetector(
      onLongPress: () async {
        HapticService.instance.play(Haptic.press);
        await openBottomSheet(
          context,
          TransactionsListHomePageBottomSheetSettings(),
        );
        homePageStateKey.currentState?.refreshState();
      },
      child: SlidingSelectorIncomeExpense(
          options: appStateSettings[
                      "homePageTransactionsListIncomeAndExpenseOnly"] ==
                  true
              ? null
              : ["all", "outgoing", "incoming"],
          useHorizontalPaddingConstrained: false,
          onSelected: (index) {
            setState(() {
              selectedSlidingSelector = index;
            });
          }),
    );
    Widget? homePageTransactionsList =
        isHomeScreenSectionEnabled(context, "showTransactionsList") == true
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  slidingSelector,
                  SizedBox(height: 8),
                  DemoTourTarget(
                    id: DemoTourTargetIds.homeTransactionsTop,
                    borderRadius: 16,
                    child: HomeTransactions(
                        selectedSlidingSelector: selectedSlidingSelector),
                  ),
                  SizedBox(height: 7),
                  Center(
                    child: ViewAllTransactionsButton(),
                  ),
                  if (enableDoubleColumn(context)) SizedBox(height: 35),
                ],
              )
            : null;
    if (homePageTransactionsList != null)
      homePageTransactionsList = enableDoubleColumn(context)
          ? KeepAliveClientMixin(
              child: homePageTransactionsList,
            )
          : KeepAliveClientMixin(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 15),
                child: homePageTransactionsList,
              ),
            );

    Map<String, Widget?> homePageSections = {
      "wallets": isHomeScreenSectionEnabled(context, "showWalletSwitcher")
          ? HomePageWalletSwitcher()
          : null,
      "aiDailyBrief": isHomeScreenSectionEnabled(context, "showAiDailyBrief")
          ? const HomeAiDailyBriefCard()
          : null,
      "walletsList": isHomeScreenSectionEnabled(context, "showWalletList")
          ? HomePageWalletList()
          : null,
      "budgets": isHomeScreenSectionEnabled(context, "showPinnedBudgets")
          ? HomePageBudgets()
          : null,
      "overdueUpcoming":
          isHomeScreenSectionEnabled(context, "showOverdueUpcoming")
              ? HomePageUpcomingTransactions()
              : null,
      "allSpendingSummary":
          isHomeScreenSectionEnabled(context, "showAllSpendingSummary")
              ? HomePageAllSpendingSummary()
              : null,
      "netWorth": isHomeScreenSectionEnabled(context, "showNetWorth")
          ? HomePageNetWorth()
          : null,
      "marketIndex": isHomeScreenSectionEnabled(context, "showMarketIndex")
          ? const HomeMarketIndexCard()
          : null,
      "stockPortfolio": isHomeScreenSectionEnabled(context, "showStockPortfolio")
          ? const HomeStockPortfolioCard()
          : null,
      "objectives": isHomeScreenSectionEnabled(context, "showObjectives")
          ? HomePageObjectives(objectiveType: ObjectiveType.goal)
          : null,
      "creditDebts": isHomeScreenSectionEnabled(context, "showCreditDebt")
          ? HomePageCreditDebts()
          : null,
      "objectiveLoans":
          isHomeScreenSectionEnabled(context, "showObjectiveLoans")
              ? HomePageObjectives(objectiveType: ObjectiveType.loan)
              : null,
      "spendingGraph": isHomeScreenSectionEnabled(context, "showSpendingGraph")
          ? HomePageLineGraph(selectedSlidingSelector: selectedSlidingSelector)
          : null,
      "pieChart":
          context.maybePro == null && isHomeScreenSectionEnabled(context, "showPieChart")
              ? HomePagePieChart()
              : null,
      "heatMap": isHomeScreenSectionEnabled(context, "showHeatMap")
          ? HomePageHeatMap()
          : null,
      "transactionsList": homePageTransactionsList ?? SizedBox.shrink(),
    };
    bool showWelcomeBanner =
        isHomeScreenSectionEnabled(context, "showUsernameWelcomeBanner");
    bool useSmallBanner = showWelcomeBanner == false;

    List<String> homePageSectionsFullScreenCenter = [];
    List<String> homePageSectionsFullScreenLeft = [];
    List<String> homePageSectionsFullScreenRight = [];

    String section = "";

    for (String item
        in appStateSettings[getHomePageOrderSettingsKey(context)]) {
      if (item == "ORDER:LEFT") {
        section = item;
      } else if (item == "ORDER:RIGHT") {
        section = item;
      } else if (section == "ORDER:LEFT") {
        homePageSectionsFullScreenLeft.add(item);
      } else if (section == "ORDER:RIGHT") {
        homePageSectionsFullScreenRight.add(item);
      } else {
        homePageSectionsFullScreenCenter.add(item);
      }
    }

    final tokens = context.appTokens;
    final double safeTop = MediaQuery.paddingOf(context).top;
    final double headerBarHeight = useSmallBanner ? 58.0 : 50.0;
    final double totalHeaderHeight = safeTop + headerBarHeight;

    return SwipeToSelectTransactions(
      listID: "0",
      child: PullDownToRefreshSync(
        scrollController: _scrollController,
        child: Stack(
          children: [
            AndroidOnly(child: CheckWidgetLaunch()),
            AndroidOnly(child: RenderHomePageWidgets()),
            Scaffold(
              backgroundColor: Colors.transparent,
              resizeToAvoidBottomInset: false,
              body: Stack(
                children: [
                  if (context.maybePro != null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ProAmbientHeaderBackdrop(
                        height: 210,
                        artworkOpacity:
                            context.maybePro!.isDark ? 0.28 : 0.22,
                        artwork: ProAssets.image(
                          ProAssets.of(context).headerDiscs,
                          fit: BoxFit.cover,
                          alignment: Alignment.topRight,
                          cacheWidth: 720,
                        ),
                      ),
                    ),
                  ScrollbarWrap(
                    scrollController: _scrollController,
                    child: ListView(
                      controller: _scrollController,
                      padding: EdgeInsets.only(top: totalHeaderHeight),
                      children: [
                        showWelcomeBanner
                            ? Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                      minHeight: getExpandedHeaderHeight(
                                              context, null,
                                              isHomePageSpace: true) /
                                          1.34),
                                  child: Container(
                                    alignment: AlignmentDirectional.bottomStart,
                                    padding: EdgeInsetsDirectional.only(
                                        start: 9,
                                        bottom:
                                            enableDoubleColumn(context) ? 10 : 17,
                                        end: 9),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: ValueListenableBuilder<
                                              Map<String,
                                                  ActiveDecorationPackState>>(
                                            valueListenable: AssetPackRuntime
                                                .activeDecorations,
                                            builder: (context, _, __) {
                                              final bool gingerActive =
                                                  AssetPackRuntime
                                                      .isGingerCatActive;
                                              final Widget usernameWidget =
                                                  HomePageUsername(
                                                animationControllerHeader:
                                                    _animationControllerHeader,
                                                animationControllerHeader2:
                                                    _animationControllerHeader2,
                                                showUsername: showUsername,
                                                showGreeting: showGreeting,
                                                enterNameBottomSheet:
                                                    enterNameBottomSheet,
                                                username: appStateSettings[
                                                        "username"] ??
                                                    "",
                                                hideGreetingLinesForStage:
                                                    gingerActive,
                                              );
                                              if (!gingerActive) {
                                                return usernameWidget;
                                              }
                                              return GingerCatStageOverlay(
                                                animationControllerHeader:
                                                    _animationControllerHeader,
                                                animationControllerHeader2:
                                                    _animationControllerHeader2,
                                                scrollController:
                                                    _scrollController,
                                                showUsername: showUsername,
                                                showGreeting: showGreeting,
                                                username: appStateSettings[
                                                        "username"] ??
                                                    "",
                                                child: usernameWidget,
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox(height: 8),
                    // Not full screen
                    if (enableDoubleColumn(context) != true) ...[
                      const HomePagePendingBanner(),
                      KeepAliveClientMixin(child: HomePageRatingBox()),
                      for (int i = 0;
                          i < (appStateSettings["homePageOrder"] as List).length;
                          i++)
                        Builder(builder: (context) {
                          final String sectionKey =
                              appStateSettings["homePageOrder"][i];
                          final Widget sectionWidget =
                              homePageSections[sectionKey] ??
                                  const SizedBox.shrink();
                          if (context.maybePro == null) return sectionWidget;
                          return StaggeredEntrance(
                            index: i,
                            onceKey: 'home_section_$sectionKey',
                            child: sectionWidget,
                          );
                        }),
                    ],
                    // Full screen top section
                    if (enableDoubleColumn(context) == true) ...[
                      const HomePagePendingBanner(),
                      for (String sectionKey
                          in appStateSettings["homePageOrderFullScreen"])
                        if (homePageSectionsFullScreenCenter
                            .contains(sectionKey))
                          homePageSections[sectionKey] ?? SizedBox.shrink()
                    ],
                    // Full screen bottom split section
                    if (enableDoubleColumn(context) == true)
                      LayoutBuilder(builder: (context, constraints) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Column(
                                children: [
                                  for (String sectionKey in appStateSettings[
                                      "homePageOrderFullScreen"])
                                    if (homePageSectionsFullScreenLeft
                                        .contains(sectionKey))
                                      LinearGradientFadedEdges(
                                        enableStart: false,
                                        enableBottom: false,
                                        enableTop: false,
                                        child: ClipRRect(
                                          clipper: RightSideClipper(),
                                          child: homePageSections[sectionKey] ??
                                              SizedBox.shrink(),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                            Flexible(
                              child: Column(
                                children: [
                                  for (String sectionKey in appStateSettings[
                                      "homePageOrderFullScreen"])
                                    if (homePageSectionsFullScreenRight
                                        .contains(sectionKey))
                                      LinearGradientFadedEdges(
                                        enableEnd: false,
                                        enableBottom: false,
                                        enableTop: false,
                                        child: ClipRRect(
                                          clipper: RightSideClipper(),
                                          child: homePageSections[sectionKey] ??
                                              SizedBox.shrink(),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }),
                    // Merged Analytics / Charts Dashboard in Home
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        NotionMetrics.screenPadding,
                        4,
                        NotionMetrics.screenPadding,
                        NotionMetrics.cardGap,
                      ),
                      child: ChartsDashboardPage(
                        showHeaderTitle: true,
                        embeddedInCashew: true,
                      ),
                    ),
                    SizedBox(
                      height: enableDoubleColumn(context) == true ? 40 : 115,
                    ),
                  ],
                ),
              ),
                  // Pinned Frosted Header inside SafeArea
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _isScrolledNotifier,
                      builder: (context, isScrolled, _) {
                        return AppFrostedHeaderSurface(
                          isScrolled: isScrolled,
                          child: SafeArea(
                            bottom: false,
                            child: SizedBox(
                              height: headerBarHeight,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (useSmallBanner)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: HomePageWelcomeBannerSmall(
                                          showUsername: showUsername,
                                          showGreeting: showGreeting,
                                          username:
                                              appStateSettings["username"] ??
                                                  "",
                                        ),
                                      ),
                                    )
                                  else
                                    Expanded(
                                      child: AnimatedOpacity(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        opacity: isScrolled ? 1.0 : 0.0,
                                        child: Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                  start: 18),
                                          child: TextFont(
                                            text: !showUsername
                                                ? "home".tr()
                                                : (appStateSettings[
                                                            "username"] ??
                                                        "")
                                                    .toString(),
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            textColor: tokens.textPrimary,
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                    ),
                                  DockAvoidanceTarget(
                                    avoidanceId: 'home_top_right_actions',
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const TopRightReviewSquareButton(),
                                        Tooltip(
                                          message: "edit-home".tr(),
                                          child: IconButton(
                                            padding:
                                                const EdgeInsetsDirectional.all(
                                                    15),
                                            onPressed: () {
                                              pushRoute(
                                                  context, EditHomePage());
                                            },
                                            icon: Icon(
                                              Icons.more_vert_rounded,
                                              color: tokens.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            SelectedTransactionsAppBar(
              pageID: "0",
            ),
          ],
        ),
      ),
    );
  }
}

class HomePageRatingBox extends StatefulWidget {
  const HomePageRatingBox({super.key});

  @override
  State<HomePageRatingBox> createState() => _HomePageRatingBoxState();
}

class _HomePageRatingBoxState extends State<HomePageRatingBox> {
  bool hidden = true;

  @override
  void initState() {
    if ((appStateSettings["numLogins"] + 1) % 13 == 0 &&
        appStateSettings["dismissedStoreRating"] != true &&
        appStateSettings["openedStoreRating"] != true) {
      setState(() {
        hidden = false;
      });
    }
    super.initState();
  }

  hide() {
    setState(() {
      hidden = true;
    });
    updateSettings("dismissedStoreRating", true, updateGlobalState: true);
  }

  open() {
    setState(() {
      hidden = true;
    });
    updateSettings("openedStoreRating", true, updateGlobalState: true);
    inAppReview.openStoreListing(
      appStoreId: "6463662930",
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return SizedBox.shrink();
    return AnimatedSizeSwitcher(
      child: hidden
          ? Container(
              key: ValueKey(1),
            )
          : Padding(
              key: ValueKey(2),
              padding: const EdgeInsetsDirectional.only(bottom: 13),
              child: Container(
                padding: EdgeInsetsDirectional.only(
                    start: 15, end: 15, bottom: 18, top: 18),
                margin: EdgeInsetsDirectional.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  borderRadius:
                      BorderRadiusDirectional.all(Radius.circular(15)),
                  color: ProTokens.of(context).surface,
                  boxShadow: boxShadowCheck(boxShadowGeneral(context)),
                ),
                child: Column(
                  children: [
                    TextFont(
                      text: "enjoying-ezwallet-question".tr(),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                    ),
                    SizedBox(height: 7),
                    Padding(
                      padding:
                          const EdgeInsetsDirectional.symmetric(horizontal: 10),
                      child: TextFont(
                        text: "consider-rating".tr(),
                        fontSize: 16,
                        textAlign: TextAlign.center,
                        maxLines: 5,
                      ),
                    ),
                    SizedBox(height: 10),
                    ScalingStars(
                      selectedStars: 5,
                      onTap: (i) {
                        if (i >= 4) {
                          open();
                        } else {
                          shareFeedback(
                            "from-homepage-stars",
                            "rating",
                            selectedStars: i,
                          );
                          hide();
                        }
                      },
                      size: 50,
                      color: ProTokens.of(context).warning,
                      loop: true,
                      loopDelay: Duration(milliseconds: 1900),
                    ),
                    SizedBox(height: 15),
                    Row(
                      children: [
                        Expanded(
                          child: Opacity(
                            opacity: 0.7,
                            child: Button(
                              label: "no-thanks".tr(),
                              onTap: () {
                                hide();
                              },
                              expandedLayout: true,
                              color: Theme.of(context).colorScheme.tertiary,
                              textColor:
                                  Theme.of(context).colorScheme.onTertiary,
                            ),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Button(
                            label: "rate".tr(),
                            onTap: () {
                              open();
                            },
                            expandedLayout: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class HomePagePendingBanner extends ConsumerWidget {
  const HomePagePendingBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount = ref.watch(
      inboxSwipeControllerProvider.select((s) => s.pendingCount),
    );
    if (pendingCount <= 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(13, 0, 13, 13),
      child: DemoTourTarget(
        id: DemoTourTargetIds.pendingBanner,
        borderRadius: 15,
        child: LiquidGlassSurface(
          borderRadius: 15,
          material: LiquidGlassMaterial.tinted,
          tintColor: Theme.of(context).colorScheme.primary,
          blurSigma: 3.2,
          child: Tappable(
            borderRadius: 15,
            color: Colors.transparent,
            type: MaterialType.transparency,
            onTap: () => showPendingReviewPopup(context, showRemindLater: true),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.fact_check_rounded,
                      size: 22,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFont(
                      text: "hc.pending-transactions-review".tr(
                        namedArgs: {"count": pendingCount.toString()},
                      ),
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

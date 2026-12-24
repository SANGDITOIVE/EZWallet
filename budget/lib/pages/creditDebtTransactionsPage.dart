import 'dart:async';
import 'package:budget/colors.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/listItem.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/util/sliverPinnedOverlapInjector.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:implicitly_animated_reorderable_list/implicitly_animated_reorderable_list.dart';
import 'package:implicitly_animated_reorderable_list/transitions.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:sliver_tools/sliver_tools.dart';

class CreditDebtTransactions extends StatefulWidget {
  const CreditDebtTransactions({required this.isCredit, super.key});
  final bool? isCredit;

  @override
  State<CreditDebtTransactions> createState() => CreditDebtTransactionsState();
}

class CreditDebtTransactionsState extends State<CreditDebtTransactions>
    with SingleTickerProviderStateMixin {
  String pageId = "CreditDebt";
  late ScrollController _scrollController = ScrollController();
  late TabController _tabController = TabController(
    length: 2,
    vsync: this,
    initialIndex: appStateSettings["loansLastPage"] == 1 ? 1 : 0,
  );

  late bool? isCredit = widget.isCredit;
  String? searchValue;
  bool isSearchOpen = false;
  FocusNode _searchFocusNode = FocusNode();
  TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  int? numberLongTerm;
  GlobalKey<PageFrameworkState> pageState = GlobalKey();

  // Cached streams to avoid re-subscribing SQLite queries on every build()
  late final Stream<List<Objective?>> _activeLoanObjectivesStream =
      database.watchAllObjectives(
    objectiveType: ObjectiveType.loan,
    hideArchived: true,
    showDifferenceLoans: null,
  );
  late final Stream<List<Objective?>> _anyLoanObjectivesStream =
      database.watchAllObjectives(
    objectiveType: ObjectiveType.loan,
    hideArchived: false,
    showDifferenceLoans: null,
    limit: 1,
  );

  AllWallets? _cachedSummaryWallets;
  int? _cachedSummaryTab;
  String? _cachedSummarySearch;
  Stream<TotalWithCount?>? _lentStream;
  Stream<TotalWithCount?>? _lentOffsetStream;
  Stream<TotalWithCount?>? _borrowedStream;
  Stream<TotalWithCount?>? _borrowedOffsetStream;

  bool? _cachedListIsCredit;
  String? _cachedListSearch;
  bool _hasCachedListStream = false;
  Stream<List<TransactionWithCategory>>? _oneTimeLoanStream;

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  void initState() {
    _tabController.addListener(onTabController);
    super.initState();
  }

  void onTabController() {
    if (_tabController.indexIsChanging) return;
    updateSettings(
      "loansLastPage",
      _tabController.index == 1 ? 1 : 0,
      updateGlobalState: false,
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _tabController.removeListener(onTabController);
    _tabController.dispose();
    _scrollController.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _ensureSummaryStreams(
    AllWallets allWallets,
    int activeTab,
    String? effectiveSearch,
  ) {
    if (_lentStream != null &&
        identical(_cachedSummaryWallets, allWallets) &&
        _cachedSummaryTab == activeTab &&
        _cachedSummarySearch == effectiveSearch) {
      return;
    }
    _cachedSummaryWallets = allWallets;
    _cachedSummaryTab = activeTab;
    _cachedSummarySearch = effectiveSearch;
    _lentStream = database.watchTotalWithCountOfCreditDebt(
      allWallets: allWallets,
      isCredit: true,
      searchString: effectiveSearch,
      selectedTab: activeTab,
    );
    _lentOffsetStream = database.watchTotalWithCountOfCreditDebtLongTermLoansOffset(
      allWallets: allWallets,
      isCredit: true,
      searchString: effectiveSearch,
      selectedTab: activeTab,
    );
    _borrowedStream = database.watchTotalWithCountOfCreditDebt(
      allWallets: allWallets,
      isCredit: false,
      searchString: effectiveSearch,
      selectedTab: activeTab,
    );
    _borrowedOffsetStream =
        database.watchTotalWithCountOfCreditDebtLongTermLoansOffset(
      allWallets: allWallets,
      isCredit: false,
      searchString: effectiveSearch,
      selectedTab: activeTab,
    );
  }

  Stream<List<TransactionWithCategory>> _getOneTimeLoanStream() {
    if (!_hasCachedListStream ||
        _cachedListIsCredit != isCredit ||
        _cachedListSearch != searchValue) {
      _hasCachedListStream = true;
      _cachedListIsCredit = isCredit;
      _cachedListSearch = searchValue;
      _oneTimeLoanStream = database.watchAllCreditDebtTransactionsWithCategory(
        isCredit,
        searchValue,
      );
    }
    return _oneTimeLoanStream!;
  }

  void _toggleSearch() {
    setState(() {
      if (isSearchOpen) {
        isSearchOpen = false;
        searchValue = null;
        _searchController.clear();
        _searchFocusNode.unfocus();
      } else {
        isSearchOpen = true;
      }
    });
    if (isSearchOpen) {
      Future.delayed(Duration(milliseconds: 120), () {
        if (mounted) _searchFocusNode.requestFocus();
      });
    }
  }

  Widget _buildUnifiedSummaryCard(BuildContext context) {
    final AllWallets allWallets = Provider.of<AllWallets>(context);
    final int activeTab = _tabController.index;
    final String? effectiveSearch =
        (searchValue == null || searchValue!.trim().isEmpty)
            ? null
            : searchValue;
    _ensureSummaryStreams(allWallets, activeTab, effectiveSearch);

    return StreamBuilder<TotalWithCount?>(
      stream: _lentStream,
      builder: (context, lentSnap) {
        return StreamBuilder<TotalWithCount?>(
          stream: _lentOffsetStream,
          builder: (context, lentOffsetSnap) {
            return StreamBuilder<TotalWithCount?>(
              stream: _borrowedStream,
              builder: (context, borrowedSnap) {
                return StreamBuilder<TotalWithCount?>(
                  stream: _borrowedOffsetStream,
                  builder: (context, borrowedOffsetSnap) {
                    // For credit/lent: raw DB total is negative when owed to you
                    final double lentRaw = -((lentSnap.data?.total ?? 0) +
                        (lentOffsetSnap.data?.total ?? 0));
                    // For debt/borrowed: raw DB total is positive when you owe
                    final double borrowedRaw =
                        (borrowedSnap.data?.total ?? 0) +
                            (borrowedOffsetSnap.data?.total ?? 0);

                    final double lentDisplay = lentRaw > 0 ? lentRaw : 0;
                    final double borrowedDisplay =
                        borrowedRaw > 0 ? borrowedRaw : 0;
                    final double netBalance = lentRaw - borrowedRaw;
                    final int totalCount = (lentSnap.data?.count ?? 0) +
                        (borrowedSnap.data?.count ?? 0);

                    final tokens = context.appTokens;
                    final Color greenColor = tokens.income;
                    final Color redColor = tokens.expense;
                    final Color cardColor = tokens.surface;

                    final bool isNetPositive = netBalance > 0.0001;
                    final bool isNetNegative = netBalance < -0.0001;
                    final Color netColor = isNetPositive
                        ? greenColor
                        : isNetNegative
                            ? redColor
                            : tokens.textSecondary;
                    final String netLabel = isNetPositive
                        ? "loans.net-owed-to-you".tr()
                        : isNetNegative
                            ? "loans.net-you-owe".tr()
                            : "loans.balanced".tr();

                    return Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: tokens.cardBorder,
                          width: 1,
                        ),
                        boxShadow: tokens.cardShadow,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Tappable(
                                  color: isCredit == true
                                      ? greenColor.withOpacity(0.1)
                                      : Colors.transparent,
                                  customBorderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(20),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      isCredit =
                                          isCredit == true ? null : true;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional
                                        .fromSTEB(16, 15, 12, 15),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 22,
                                              height: 22,
                                              decoration: BoxDecoration(
                                                color: greenColor
                                                    .withOpacity(0.16),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.arrow_upward_rounded,
                                                size: 13,
                                                color: greenColor,
                                              ),
                                            ),
                                            SizedBox(width: 7),
                                            Flexible(
                                              child: TextFont(
                                                text: "loans.you-lent".tr(),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                textColor: getColor(
                                                        context, "black")
                                                    .withOpacity(0.68),
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 8),
                                        SizedBox(
                                          width: double.infinity,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            child: TextFont(
                                              text: convertToMoney(
                                                allWallets,
                                                lentDisplay,
                                              ),
                                              fontSize: 19,
                                              fontWeight: FontWeight.bold,
                                              textColor: lentDisplay > 0
                                                  ? greenColor
                                                  : getColor(context, "black")
                                                      .withOpacity(0.55),
                                              maxLines: 1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 48,
                                color: getColor(context, "black")
                                    .withOpacity(0.08),
                              ),
                              Expanded(
                                child: Tappable(
                                  color: isCredit == false
                                      ? redColor.withOpacity(0.1)
                                      : Colors.transparent,
                                  customBorderRadius: BorderRadius.only(
                                    topRight: Radius.circular(20),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      isCredit =
                                          isCredit == false ? null : false;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional
                                        .fromSTEB(14, 15, 16, 15),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 22,
                                              height: 22,
                                              decoration: BoxDecoration(
                                                color: redColor
                                                    .withOpacity(0.16),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.arrow_downward_rounded,
                                                size: 13,
                                                color: redColor,
                                              ),
                                            ),
                                            SizedBox(width: 7),
                                            Flexible(
                                              child: TextFont(
                                                text: "loans.you-owe".tr(),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                textColor: getColor(
                                                        context, "black")
                                                    .withOpacity(0.68),
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 8),
                                        SizedBox(
                                          width: double.infinity,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            child: TextFont(
                                              text: convertToMoney(
                                                allWallets,
                                                borrowedDisplay,
                                              ),
                                              fontSize: 19,
                                              fontWeight: FontWeight.bold,
                                              textColor: borrowedDisplay > 0
                                                  ? redColor
                                                  : getColor(context, "black")
                                                      .withOpacity(0.55),
                                              maxLines: 1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: getColor(context, "black").withOpacity(0.07),
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextFont(
                                        text: netLabel + ": ",
                                        fontSize: 12.5,
                                        textColor: getColor(context, "black")
                                            .withOpacity(0.6),
                                        maxLines: 1,
                                      ),
                                      Flexible(
                                        child: TextFont(
                                          text: (isNetPositive
                                                  ? "+"
                                                  : isNetNegative
                                                      ? "-"
                                                      : "") +
                                              convertToMoney(
                                                allWallets,
                                                netBalance.abs(),
                                              ),
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                          textColor: netColor,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: 8),
                                Container(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: getColor(context, "black")
                                        .withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: TextFont(
                                    text: totalCount.toString() +
                                        " " +
                                        (totalCount == 1
                                            ? "transaction".tr().toLowerCase()
                                            : "transactions"
                                                .tr()
                                                .toLowerCase()),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    textColor: getColor(context, "black")
                                        .withOpacity(0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildModeSwitcher(BuildContext context) {
    final tokens = context.appTokens;
    final ProTokens? pro = context.maybePro;
    final Color surfaceColor = tokens.surface;
    final Color activeBg = pro != null
        ? (pro.isDark ? pro.brandLime : pro.accent)
        : tokens.accent;
    final Color activeFg = activeBg.computeLuminance() > 0.5
        ? const Color(0xFF0A0B0D)
        : Colors.white;
    final Color inactiveFg = tokens.textSecondary;

    Widget buildTab({
      required int index,
      required String label,
      required IconData icon,
    }) {
      final bool selected = _tabController.index == index;
      return Expanded(
        child: Tappable(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: 12,
          onTap: () {
            if (_tabController.index != index) {
              _tabController.animateTo(index);
            }
          },
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: 10,
              horizontal: 8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: selected ? activeFg : inactiveFg,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: TextFont(
                    text: label,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                    textColor: selected ? activeFg : inactiveFg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsetsDirectional.all(4),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: tokens.cardBorder,
          width: 1,
        ),
        boxShadow: tokens.cardShadow,
      ),
      child: Row(
        children: [
          buildTab(
            index: 0,
            label: "loans.one-time".tr(),
            icon: appStateSettings["outlinedIcons"]
                ? Icons.event_available_outlined
                : Icons.event_available_rounded,
          ),
          SizedBox(width: 4),
          buildTab(
            index: 1,
            label: "loans.long-term".tr(),
            icon: appStateSettings["outlinedIcons"]
                ? Icons.av_timer_outlined
                : Icons.av_timer_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildDirectionFilterChips(BuildContext context) {
    final tokens = context.appTokens;
    final Color primaryColor = tokens.accent;
    final Color greenColor = tokens.income;
    final Color redColor = tokens.expense;

    Widget buildChip({
      required String label,
      required bool selected,
      required Color accent,
      required VoidCallback onTap,
      IconData? icon,
    }) {
      return Tappable(
        borderRadius: 999,
        color: selected
            ? accent.withOpacity(0.16)
            : tokens.surface,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 13,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? accent.withOpacity(0.55)
                  : tokens.cardBorder,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? accent : tokens.textSecondary,
                ),
                SizedBox(width: 5),
              ],
              TextFont(
                text: label,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                textColor: selected ? accent : tokens.textPrimary,
                maxLines: 1,
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          buildChip(
            label: "loans.all".tr(),
            selected: isCredit == null,
            accent: primaryColor,
            onTap: () => setState(() => isCredit = null),
          ),
          SizedBox(width: 8),
          buildChip(
            label: "loans.lent".tr(),
            selected: isCredit == true,
            accent: greenColor,
            icon: Icons.arrow_upward_rounded,
            onTap: () => setState(() => isCredit = true),
          ),
          SizedBox(width: 8),
          buildChip(
            label: "loans.borrowed".tr(),
            selected: isCredit == false,
            accent: redColor,
            icon: Icons.arrow_downward_rounded,
            onTap: () => setState(() => isCredit = false),
          ),
        ],
      ),
    );
  }

  List<Widget> oneTimeLoanList(bool hasSomeLongTermLoans) {
    return [
      StreamBuilder<List<TransactionWithCategory>>(
        stream: _getOneTimeLoanStream(),
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            if (snapshot.data!.length <= 0) {
              return SliverToBoxAdapter(
                child: Padding(
                  padding:
                      const EdgeInsetsDirectional.fromSTEB(24, 28, 24, 110),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .secondaryContainer
                              .withOpacity(0.55),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.receipt_long_rounded,
                          size: 30,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      SizedBox(height: 14),
                      TextFont(
                        text: "loans.empty-one-time-title".tr(),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 6),
                      TextFont(
                        text: "loans.empty-one-time-subtitle".tr(),
                        fontSize: 13.5,
                        textColor: getColor(context, "black").withOpacity(0.6),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                      ),
                      if (hasSomeLongTermLoans) ...[
                        SizedBox(height: 18),
                        OutlinedButton.icon(
                          onPressed: () {
                            _tabController.animateTo(1);
                          },
                          icon: Icon(
                            appStateSettings["outlinedIcons"]
                                ? Icons.av_timer_outlined
                                : Icons.av_timer_rounded,
                            size: 18,
                          ),
                          label: TextFont(
                            text: "loans.view-long-term".tr(),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            textColor: Theme.of(context).colorScheme.primary,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                                horizontal: 18, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            side: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.45),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }

            return SliverImplicitlyAnimatedList<TransactionWithCategory>(
              spawnIsolate: false,
              items: snapshot.data!,
              areItemsTheSame: (a, b) =>
                  a.transaction.transactionPk == b.transaction.transactionPk,
              insertDuration: Duration(milliseconds: 500),
              removeDuration: Duration(milliseconds: 500),
              updateDuration: Duration(milliseconds: 500),
              itemBuilder: (BuildContext context, Animation<double> animation,
                  TransactionWithCategory item, int index) {
                return SizeFadeTransition(
                  sizeFraction: 0.7,
                  key: ValueKey(item.transaction.transactionPk),
                  curve: Curves.easeInOut,
                  animation: animation,
                  child: TransactionEntry(
                    openPage: AddTransactionPage(
                      transaction: item.transaction,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                    ),
                    transaction: item.transaction,
                    category: item.category,
                    subCategory: item.subCategory,
                    listID: "CreditDebt",
                    key: ValueKey(item.transaction.transactionPk),
                    transactionAfter:
                        nullIfIndexOutOfRange(snapshot.data!, index + 1)
                            ?.transaction,
                    transactionBefore:
                        nullIfIndexOutOfRange(snapshot.data!, index - 1)
                            ?.transaction,
                  ),
                );
              },
            );
          } else {
            return SliverToBoxAdapter();
          }
        },
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: 110),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final double hPad = getHorizontalPaddingConstrained(
          context,
          enabled: enableDoubleColumn(context) == false,
        ) +
        14;

    List<Widget> buildHeaderControls({required bool showModeSwitcher}) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(hPad, 4, hPad, 12),
            child: _buildUnifiedSummaryCard(context),
          ),
        ),
        if (showModeSwitcher)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(hPad, 0, hPad, 10),
              child: _buildModeSwitcher(context),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(hPad, 0, hPad, 8),
            child: _buildDirectionFilterChips(context),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: hPad),
            child: AnimatedExpanded(
              expand: isSearchOpen,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: 2, bottom: 10),
                child: TextInput(
                  controller: _searchController,
                  padding: EdgeInsetsDirectional.zero,
                  labelText: "loans.search-placeholder".tr(),
                  icon: appStateSettings["outlinedIcons"]
                      ? Icons.search_outlined
                      : Icons.search_rounded,
                  focusNode: _searchFocusNode,
                  onSubmitted: (value) {
                    _searchDebounce?.cancel();
                    setState(() {
                      searchValue = value.trim().isEmpty ? null : value.trim();
                    });
                  },
                  onChanged: (value) {
                    _searchDebounce?.cancel();
                    _searchDebounce =
                        Timer(const Duration(milliseconds: 200), () {
                      if (!mounted) return;
                      final String? next =
                          value.trim().isEmpty ? null : value.trim();
                      if (next != searchValue) {
                        setState(() {
                          searchValue = next;
                        });
                      }
                    });
                  },
                  autoFocus: false,
                ),
              ),
            ),
          ),
        ),
      ];
    }

    return WillPopScope(
      onWillPop: () async {
        if ((globalSelectedID.value[pageId] ?? []).length > 0) {
          globalSelectedID.value[pageId] = [];
          globalSelectedID.notifyListeners();
          return false;
        } else if (isSearchOpen) {
          _toggleSearch();
          return false;
        } else {
          return true;
        }
      },
      child: StreamBuilder<List<Objective?>>(
        stream: _activeLoanObjectivesStream,
        builder: (context, allLoanObjectivesSnapshot) {
          final bool hasActiveLongTermLoans =
              (allLoanObjectivesSnapshot.data?.length ?? 0) > 0;
          return PageFramework(
            key: pageState,
            scrollController: _scrollController,
            resizeToAvoidBottomInset: true,
            actions: [
              IconButton(
                padding: const EdgeInsetsDirectional.all(12),
                tooltip: "loans.search-placeholder".tr(),
                onPressed: _toggleSearch,
                icon: Icon(
                  isSearchOpen
                      ? Icons.close_rounded
                      : (appStateSettings["outlinedIcons"]
                          ? Icons.search_outlined
                          : Icons.search_rounded),
                  color: context.appTokens.textPrimary,
                ),
              ),
              StreamBuilder<List<Objective?>>(
                stream: _anyLoanObjectivesStream,
                builder: (context, anyLoanSnap) {
                  if ((anyLoanSnap.data?.length ?? 0) <= 0) {
                    return SizedBox.shrink();
                  }
                  return IconButton(
                    padding: const EdgeInsetsDirectional.all(12),
                    tooltip: "loans.manage-loans".tr(),
                    onPressed: () {
                      pushRoute(
                        context,
                        EditObjectivesPage(
                          objectiveType: ObjectiveType.loan,
                        ),
                      );
                    },
                    icon: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.edit_outlined
                          : Icons.edit_rounded,
                      color: context.appTokens.textPrimary,
                    ),
                  );
                },
              ),
            ],
            floatingActionButton: (!getIsFullScreen(context) &&
                    !Navigator.of(context).canPop())
                ? null
                : AnimateFABDelayed(
                    fab: AddFAB(
                      tooltip: "loans.add-loan-title".tr(),
                      onTap: () {
                        openBottomSheet(
                          context,
                          AddLoanPopup(
                            selectedTransactionType:
                                isCredit == true || isCredit == null
                                    ? TransactionSpecialType.credit
                                    : TransactionSpecialType.debt,
                          ),
                        );
                      },
                    ),
                  ),
            listID: pageId,
            title: "loans.title".tr(),
            dragDownToDismiss: true,
            bodyBuilder: (scrollController, scrollPhysics, sliverAppBar) {
              if (allLoanObjectivesSnapshot.hasData == false) {
                return SizedBox.shrink();
              }
              if (hasActiveLongTermLoans && numberLongTerm == 0) {
                _tabController.index = 1;
              }
              numberLongTerm = allLoanObjectivesSnapshot.data?.length ?? 0;

              return NestedScrollView(
                controller: _scrollController,
                headerSliverBuilder:
                    (BuildContext contextHeader, bool innerBoxIsScrolled) {
                  return <Widget>[
                    SliverOverlapAbsorber(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          contextHeader),
                      sliver: MultiSliver(
                        children: [
                          sliverAppBar,
                          ...buildHeaderControls(showModeSwitcher: true),
                        ],
                      ),
                    ),
                  ];
                },
                body: Builder(
                  builder: (contextPageView) {
                    return TabBarView(
                      controller: _tabController,
                      children: [
                        CustomScrollView(
                          slivers: [
                            SliverPinnedOverlapInjector(
                              handle: NestedScrollView
                                  .sliverOverlapAbsorberHandleFor(
                                contextPageView,
                              ),
                            ),
                            ...oneTimeLoanList(hasActiveLongTermLoans),
                          ],
                        ),
                        CustomScrollView(
                          slivers: [
                            SliverPinnedOverlapInjector(
                              handle: NestedScrollView
                                  .sliverOverlapAbsorberHandleFor(
                                contextPageView,
                              ),
                            ),
                            ObjectiveListDifferenceLoan(
                              searchFor: searchValue,
                            ),
                            ObjectiveList(
                              showExamplesIfEmpty: false,
                              objectiveType: ObjectiveType.loan,
                              showAddButton: false,
                              searchFor: searchValue,
                              isIncome: isCredit,
                              showSwitchToOneTime: true,
                              onSwitchToOneTime: () {
                                _tabController.animateTo(0);
                              },
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              );
            },
            selectedTransactionsAppBar: SelectedTransactionsAppBar(
              pageID: pageId,
              enableSettleAllButton: true,
            ),
          );
        },
      ),
    );
  }
}

class AddLoanPopup extends StatelessWidget {
  const AddLoanPopup({required this.selectedTransactionType, super.key});
  final TransactionSpecialType selectedTransactionType;

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: "loans.add-loan-title".tr(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  alignStart: true,
                  alignBeside: true,
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 18),
                  text: "long-term-loan".tr(),
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.av_timer_outlined
                      : Icons.av_timer_rounded,
                  onTap: () {
                    popRoute(context);
                    pushRoute(
                      context,
                      AddObjectivePage(
                        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                        objectiveType: ObjectiveType.loan,
                        selectedIncome: selectedTransactionType ==
                            TransactionSpecialType.credit,
                      ),
                    );
                  },
                  afterWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListItem(
                        "loans.long-term-desc".tr(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  alignStart: true,
                  alignBeside: true,
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 18),
                  text: "one-time-loan".tr(),
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.event_available_outlined
                      : Icons.event_available_rounded,
                  onTap: () {
                    popRoute(context);
                    pushRoute(
                      context,
                      AddTransactionPage(
                        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                        selectedType: selectedTransactionType,
                      ),
                    );
                  },
                  afterWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListItem(
                        "loans.one-time-desc".tr(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

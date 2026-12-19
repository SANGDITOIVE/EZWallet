import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedCircularProgress.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/extraInfoBoxes.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectCategoryImage.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:drift/drift.dart' show Value;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:confetti/confetti.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';

class ObjectivePage extends StatelessWidget {
  const ObjectivePage({
    super.key,
    required this.objectivePk,
  });
  final String objectivePk;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Objective>(
        stream: database.getObjective(objectivePk),
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            Color? accentColor = HexColor(snapshot.data?.colour);
            return CustomColorTheme(
              accentColor: snapshot.data?.colour == null ? null : accentColor,
              child: _ObjectivePageContent(
                objective: snapshot.data!,
              ),
            );
          }
          return SizedBox.shrink();
        });
  }
}

class _ObjectivePageContent extends StatefulWidget {
  const _ObjectivePageContent({
    Key? key,
    required this.objective,
  }) : super(key: key);

  final Objective objective;

  @override
  State<_ObjectivePageContent> createState() => _ObjectivePageContentState();
}

class _ObjectivePageContentState extends State<_ObjectivePageContent> {
  final ConfettiController confettiController = ConfettiController();
  bool hasPlayedConfetti = false;

  bool showTotalSpent = appStateSettings["showTotalSpentForObjective"];

  _swapTotalSpentDisplay() {
    setState(() {
      showTotalSpent = !showTotalSpent;
    });
    updateSettings(
      "showTotalSpentForObjective",
      showTotalSpent,
      updateGlobalState: true,
    );
  }

  @override
  void initState() {
    confettiController.addListener(confettiListener);
    super.initState();
  }

  @override
  void dispose() {
    confettiController.dispose();
    super.dispose();
  }

  confettiListener() {
    if (mounted &&
        confettiController.state == ConfettiControllerState.playing) {
      Future.delayed(Duration(milliseconds: 2000), () {
        if (mounted) confettiController.stop();
      });
    }
  }

  openSelectIconPopup() {
    openBottomSheet(
      context,
      PopupFramework(
        title: "select-icon".tr(),
        child: SelectCategoryImage(
          setSelectedImage: (String? selection) async {
            String? selectedIcon =
                (selection ?? "").replaceFirst("assets/categories/", "");
            Objective newObjective = widget.objective.copyWith(
              iconName: Value(selectedIcon),
              emojiIconName: Value(null),
            );
            await database.createOrUpdateObjective(
              newObjective,
            );
          },
          setSelectedEmoji: (String? selection) async {
            Objective newObjective = widget.objective.copyWith(
              iconName: Value(null),
              emojiIconName: Value(selection),
            );
            await database.createOrUpdateObjective(
              newObjective,
            );
            print(newObjective);
          },
          selectedImage: widget.objective.iconName,
          setSelectedTitle: (String? titleRecommendation) {},
        ),
      ),
      showScrollbar: true,
    );
  }

  Widget _buildLoanDetailsHeader(
    BuildContext context, {
    required double objectiveAmount,
    required double totalAmount,
    required double percentageTowardsGoal,
  }) {
    final bool isLent = widget.objective.income;
    final bool isDiffLoan = getIsDifferenceOnlyLoan(widget.objective);
    final AllWallets allWallets = Provider.of<AllWallets>(context);
    final Color greenColor = getColor(context, "incomeAmount");
    final Color redColor = getColor(context, "expenseAmount");
    final Color semanticAccent = isLent ? greenColor : redColor;
    final Color progressColor = widget.objective.colour != null &&
            widget.objective.colour!.isNotEmpty
        ? HexColor(widget.objective.colour, defaultColor: semanticAccent)
        : semanticAccent;
    final Color cardColor = getColor(context, "lightDarkAccentHeavyLight");

    final double remainingAmount = (objectiveAmount - totalAmount) < 0
        ? 0
        : (objectiveAmount - totalAmount);
    final bool isSettled = isDiffLoan
        ? percentageTowardsGoal == 1
        : (objectiveAmount > 0 && remainingAmount <= 0.0001);
    final double clampedProgress =
        percentageTowardsGoal.isNaN || percentageTowardsGoal.isInfinite
            ? 0.0
            : percentageTowardsGoal.clamp(0.0, 1.0);
    final bool isOverdue = !isDiffLoan &&
        !isSettled &&
        widget.objective.endDate != null &&
        widget.objective.endDate!.difference(DateTime.now().justDay()).inDays <
            0;

    final double diffBalance =
        getDifferenceOfLoan(widget.objective, totalAmount, objectiveAmount);
    final Color diffColor = isSettled
        ? getColor(context, "black")
        : diffBalance < 0
            ? greenColor
            : redColor;
    final String primaryAmountStr = isDiffLoan
        ? convertToMoney(allWallets, diffBalance.abs())
        : convertToMoney(
            allWallets,
            isSettled ? objectiveAmount : remainingAmount,
          );
    final String primaryLabelStr = isDiffLoan
        ? (isSettled
            ? "loans.settled".tr()
            : diffBalance > 0
                ? "loans.to-pay".tr()
                : "loans.to-collect".tr())
        : (isSettled ? "loans.settled".tr() : "loans.remaining".tr());

    final double hPad = getHorizontalPaddingConstrained(context) + 14;

    String dateLine = getWordedDateShortMore(
      widget.objective.dateCreated,
      includeYear: widget.objective.dateCreated.year != DateTime.now().year,
    );
    if (widget.objective.endDate != null) {
      dateLine += " · " +
          (isOverdue ? "loans.overdue".tr() : "loans.due-date".tr()) +
          ": " +
          getWordedDateShort(
            widget.objective.endDate!,
            includeYear: widget.objective.endDate!.year != DateTime.now().year,
          );
    }

    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(hPad, 16, hPad, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsetsDirectional.all(18),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: getColor(context, "black").withOpacity(0.07),
                width: 1,
              ),
              boxShadow: boxShadowCheck(boxShadowGeneral(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Avatar + Name/Dates + Direction Badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    LoanAvatar(
                      name: widget.objective.name,
                      isLent: isLent,
                      emojiIconName: widget.objective.emojiIconName,
                      colour: widget.objective.colour,
                      isDifferenceLoan: isDiffLoan,
                      size: 50,
                      onTap: openSelectIconPopup,
                      onLongPress: openSelectIconPopup,
                    ),
                    SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFont(
                            text: widget.objective.name,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 3),
                          TextFont(
                            text: dateLine,
                            fontSize: 12.5,
                            fontWeight:
                                isOverdue ? FontWeight.w600 : FontWeight.normal,
                            textColor: isOverdue
                                ? redColor
                                : getColor(context, "black").withOpacity(0.58),
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                    if (!isDiffLoan) ...[
                      SizedBox(width: 8),
                      LoanDirectionBadge(isLent: isLent),
                    ],
                  ],
                ),
                SizedBox(height: 18),
                // Main Remaining / Balance Display
                Tappable(
                  borderRadius: 12,
                  color: Colors.transparent,
                  onLongPress: () {
                    copyToClipboard(primaryAmountStr);
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFont(
                          text: primaryLabelStr,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          textColor: isSettled
                              ? greenColor
                              : getColor(context, "black").withOpacity(0.58),
                        ),
                        SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: TextFont(
                                text: primaryAmountStr,
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                textColor: isDiffLoan
                                    ? diffColor
                                    : (isSettled ? greenColor : semanticAccent),
                                maxLines: 1,
                                autoSizeText: true,
                                minFontSize: 20,
                              ),
                            ),
                            if (!isDiffLoan)
                              Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: progressColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: TextFont(
                                  text: convertToPercent(
                                    clampedProgress * 100,
                                    finalNumber: clampedProgress * 100,
                                    useLessThanZero: true,
                                  ),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  textColor: progressColor,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (!isDiffLoan) ...[
                  SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: clampedProgress,
                      minHeight: 8,
                      backgroundColor:
                          getColor(context, "black").withOpacity(0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                    ),
                  ),
                  SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: getColor(context, "black").withOpacity(0.04),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextFont(
                                  text: isLent
                                      ? "loans.collected".tr()
                                      : "loans.repaid".tr(),
                                  fontSize: 12,
                                  textColor: getColor(context, "black")
                                      .withOpacity(0.55),
                                ),
                                SizedBox(height: 3),
                                TextFont(
                                  text: convertToMoney(allWallets, totalAmount),
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          VerticalDivider(
                            width: 18,
                            thickness: 1,
                            color: getColor(context, "black").withOpacity(0.08),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextFont(
                                  text: "loans.total-principal".tr(),
                                  fontSize: 12,
                                  textColor: getColor(context, "black")
                                      .withOpacity(0.55),
                                ),
                                SizedBox(height: 3),
                                TextFont(
                                  text: convertToMoney(
                                      allWallets, objectiveAmount),
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (!isDiffLoan && widget.objective.endDate != null) ...[
                  SizedBox(height: 10),
                  TextFont(
                    text: getObjectiveStatus(
                      context,
                      widget.objective,
                      totalAmount,
                      percentageTowardsGoal,
                      objectiveAmount,
                      addSpendingSavingIndication: true,
                    ),
                    fontSize: 12.5,
                    textColor: isOverdue
                        ? redColor
                        : getColor(context, "black").withOpacity(0.6),
                    maxLines: 2,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 12),
          // Primary CTA: Record payment + Secondary CTA: Add more principal
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Tappable(
                  borderRadius: 15,
                  color: Theme.of(context).colorScheme.primary,
                  onTap: () {
                    pushRoute(
                      context,
                      AddTransactionPage(
                        selectedObjective: widget.objective,
                        routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                        selectedIncome: widget.objective.income,
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.payments_rounded,
                          size: 19,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: TextFont(
                            text: "loans.record-payment".tr(),
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            textColor: Theme.of(context).colorScheme.onPrimary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: Tappable(
                  borderRadius: 15,
                  color: cardColor,
                  onTap: () {
                    pushRoute(
                      context,
                      AddTransactionPage(
                        selectedObjective: widget.objective,
                        routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                        selectedIncome: !widget.objective.income,
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: getColor(context, "black").withOpacity(0.12),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: semanticAccent,
                        ),
                        SizedBox(width: 4),
                        Flexible(
                          child: TextFont(
                            text: isLent
                                ? "loans.add-more-lent".tr()
                                : "loans.add-more-borrowed".tr(),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            textColor: getColor(context, "black"),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 18),
          // Payment history header with count
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextFont(
                text: "loans.payment-history".tr(),
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              StreamBuilder<int?>(
                stream: database
                    .getTotalCountOfTransactionsInObjective(
                        widget.objective.objectivePk)
                    .$1,
                builder: (context, snapshot) {
                  final int count = snapshot.data ?? 0;
                  return Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: getColor(context, "black").withOpacity(0.06),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: TextFont(
                      text: count.toString() +
                          " " +
                          (count == 1
                              ? "transaction".tr().toLowerCase()
                              : "transactions".tr().toLowerCase()),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      textColor: getColor(context, "black").withOpacity(0.65),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget numberTransactionsWidget = StreamBuilder<int?>(
      stream: database
          .getTotalCountOfTransactionsInObjective(widget.objective.objectivePk)
          .$1,
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          return TextFont(
            textAlign: TextAlign.center,
            text: snapshot.data.toString() +
                " " +
                (snapshot.data == 1
                    ? "transaction".tr().toLowerCase()
                    : "transactions".tr().toLowerCase()),
            fontSize: 16,
            maxLines: 3,
          );
        } else {
          return TextFont(
            textAlign: TextAlign.center,
            text: "/ transactions",
            fontSize: 16,
            maxLines: 3,
          );
        }
      },
    );
    Color? pageBackgroundColor =
        Theme.of(context).brightness == Brightness.dark &&
                appStateSettings["forceFullDarkBackground"]
            ? Colors.black
            : appStateSettings["materialYou"]
                ? dynamicPastel(context, Theme.of(context).colorScheme.primary,
                    amount: 0.92)
                : null;
    String pageId = widget.objective.objectivePk;
    return WillPopScope(
      onWillPop: () async {
        if ((globalSelectedID.value[pageId] ?? []).length > 0) {
          globalSelectedID.value[pageId] = [];
          globalSelectedID.notifyListeners();
          return false;
        } else {
          return true;
        }
      },
      child: Stack(
        children: [
          PageFramework(
            belowAppBarPaddingWhenCenteredTitleSmall: 0,
            subtitleAlignment: AlignmentDirectional.bottomStart,
            listID: pageId,
            floatingActionButton: AnimateFABDelayed(
              fab: AddFAB(
                tooltip: widget.objective.type == ObjectiveType.loan
                    ? "loans.record-payment".tr()
                    : "add-transaction".tr(),
                openPage: AddTransactionPage(
                  selectedObjective: widget.objective,
                  routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  selectedIncome: widget.objective.income,
                ),
              ),
            ),
            expandedHeight: 56,
            actions: [
              CustomPopupMenuButton(
                showButtons: enableDoubleColumn(context),
                keepOutFirst: true,
                forceKeepOutFirst: true,
                items: [
                  DropdownItemMenu(
                    id: "edit-goals",
                    label: widget.objective.type == ObjectiveType.loan
                        ? "loans.edit-loan-title".tr()
                        : "edit-goal".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.edit_outlined
                        : Icons.edit_rounded,
                    action: () {
                      pushRoute(
                        context,
                        AddObjectivePage(
                          objective: widget.objective,
                          routesToPopAfterDelete: RoutesToPopAfterDelete.All,
                        ),
                      );
                    },
                  ),
                  // Only show for loan goal
                  // if (widget.objective.type == ObjectiveType.loan &&
                  //     getIsDifferenceOnlyLoan(widget.objective) == false)
                  //   DropdownItemMenu(
                  //     id: "delete-goal",
                  //     label: widget.objective.type == ObjectiveType.loan
                  //         ? "delete-loan".tr()
                  //         : "delete-goal".tr(),
                  //     icon: appStateSettings["outlinedIcons"]
                  //         ? Icons.delete_outlined
                  //         : Icons.delete_rounded,
                  //     action: () {
                  //       deleteObjectivePopup(
                  //         context,
                  //         objective: widget.objective,
                  //         routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  //       );
                  //     },
                  //   ),
                ],
              ),
            ],
            title: widget.objective.name,
            capitalizeTitle: false,
            appBarBackgroundColor:
                Theme.of(context).colorScheme.secondaryContainer,
            appBarBackgroundColorStart:
                Theme.of(context).colorScheme.secondaryContainer,
            textColor: getColor(context, "black"),
            dragDownToDismiss: true,
            slivers: [
              SliverToBoxAdapter(
                child: WatchTotalAndAmountOfObjective(
                  objective: widget.objective,
                  builder: (double objectiveAmount, double totalAmount,
                      double percentageTowardsGoal) {
                    if (percentageTowardsGoal >= 1 &&
                        hasPlayedConfetti == false) {
                      confettiController.play();
                      hasPlayedConfetti = true;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        showDistortionWaveOverlay(
                          context,
                          type: DistortionWaveType.center,
                          palette: DistortionWavePalette.green,
                          waveStyle: DistortionWaveStyle.vibrant,
                        );
                      });
                    }
                    if (widget.objective.type == ObjectiveType.loan) {
                      return _buildLoanDetailsHeader(
                        context,
                        objectiveAmount: objectiveAmount,
                        totalAmount: totalAmount,
                        percentageTowardsGoal: percentageTowardsGoal,
                      );
                    }
                    // Only play the confetti once, so leave this out
                    // else {
                    //   hasPlayedConfetti = false;
                    // }
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                              top: 40, bottom: 5),
                          child: Stack(
                            alignment: AlignmentDirectional.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Container(
                                      constraints:
                                          BoxConstraints(maxWidth: 250),
                                      child: AspectRatio(
                                        aspectRatio: 1,
                                        child: AnimatedCircularProgress(
                                          percent: clampDouble(
                                              percentageTowardsGoal, 0, 1),
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .secondaryContainer,
                                          foregroundColor: dynamicPastel(
                                            context,
                                            Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            amountLight: 0.4,
                                            amountDark: 0.2,
                                          ),
                                          strokeWidth: 5,
                                          valueStrokeWidth: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                children: [
                                  CategoryIcon(
                                    categoryPk: "-1",
                                    category: TransactionCategory(
                                      categoryPk: "-1",
                                      name: "",
                                      dateCreated: DateTime.now(),
                                      dateTimeModified: null,
                                      order: 0,
                                      income: false,
                                      iconName: widget.objective.iconName,
                                      colour: widget.objective.colour,
                                      emojiIconName:
                                          widget.objective.emojiIconName,
                                    ),
                                    size: 40,
                                    sizePadding: 30,
                                    borderRadius: 100,
                                    canEditByLongPress: false,
                                    margin: EdgeInsetsDirectional.zero,
                                    onLongPress: () {
                                      openSelectIconPopup();
                                    },
                                    onTap: () {
                                      openSelectIconPopup();
                                    },
                                  ),
                                  SizedBox(height: 10),
                                  getIsDifferenceOnlyLoan(widget.objective)
                                      ? SizedBox.shrink()
                                      : CountNumber(
                                          count: percentageTowardsGoal * 100,
                                          duration:
                                              Duration(milliseconds: 1000),
                                          initialCount: (0),
                                          textBuilder: (value) {
                                            return TextFont(
                                              text: convertToPercent(
                                                value,
                                                finalNumber:
                                                    percentageTowardsGoal * 100,
                                                useLessThanZero: true,
                                              ),
                                              fontSize: 28,
                                              fontWeight: FontWeight.bold,
                                            );
                                          },
                                        ),
                                  Builder(builder: (context) {
                                    String amountSpentLabel =
                                        getObjectiveAmountSpentLabel(
                                      objective: widget.objective,
                                      context: context,
                                      showTotalSpent: showTotalSpent,
                                      objectiveAmount: objectiveAmount,
                                      totalAmount: totalAmount,
                                    );
                                    return AnimatedSizeSwitcher(
                                      child: IntrinsicWidth(
                                        key: ValueKey(showTotalSpent),
                                        child: Tappable(
                                          borderRadius: 15,
                                          onLongPress: () {
                                            copyToClipboard(amountSpentLabel);
                                          },
                                          onTap: () {
                                            if (getIsDifferenceOnlyLoan(
                                                    widget.objective) ==
                                                false) {
                                              _swapTotalSpentDisplay();
                                            }
                                          },
                                          color: Colors.transparent,
                                          child: Padding(
                                            padding:
                                                const EdgeInsetsDirectional.all(
                                                    8.0),
                                            child: getIsDifferenceOnlyLoan(
                                                    widget.objective)
                                                ? TextFont(
                                                    text: amountSpentLabel,
                                                    fontSize: 28,
                                                    fontWeight: FontWeight.bold,
                                                    textColor:
                                                        percentageTowardsGoal ==
                                                                1
                                                            ? getColor(context,
                                                                "black")
                                                            : getDifferenceOfLoan(
                                                                      widget
                                                                          .objective,
                                                                      totalAmount,
                                                                      objectiveAmount,
                                                                    ) <
                                                                    0
                                                                ? getColor(
                                                                    context,
                                                                    "unPaidUpcoming",
                                                                  )
                                                                : getColor(
                                                                    context,
                                                                    "unPaidOverdue",
                                                                  ),
                                                  )
                                                : Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.end,
                                                    children: [
                                                      TextFont(
                                                        text: amountSpentLabel,
                                                        fontSize: 18,
                                                        textColor: totalAmount >=
                                                                objectiveAmount
                                                            ? getColor(context,
                                                                "incomeAmount")
                                                            : getColor(context,
                                                                "black"),
                                                      ),
                                                      Padding(
                                                        padding:
                                                            const EdgeInsetsDirectional
                                                                .only(
                                                                bottom: 1),
                                                        child: TextFont(
                                                          text:
                                                              objectiveRemainingAmountText(
                                                            objectiveAmount:
                                                                objectiveAmount,
                                                            totalAmount:
                                                                totalAmount,
                                                            context: context,
                                                          ),
                                                          fontSize: 13,
                                                          textColor: getColor(
                                                                  context,
                                                                  "black")
                                                              .withOpacity(0.4),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  if (widget.objective.type ==
                                      ObjectiveType.loan)
                                    TextFont(
                                      text: getIsDifferenceOnlyLoan(
                                              widget.objective)
                                          ? percentageTowardsGoal == 1
                                              ? "all-settled".tr()
                                              : (getDifferenceOfLoan(
                                                          widget.objective,
                                                          totalAmount,
                                                          objectiveAmount) >
                                                      0)
                                                  ? "to-pay".tr()
                                                  : "to-collect".tr()
                                          : ((showTotalSpent ||
                                                  totalAmount >=
                                                      objectiveAmount)
                                              ? (widget.objective.income
                                                  ? "collected".tr()
                                                  : "paid".tr())
                                              : (widget.objective.income
                                                  ? "to-collect".tr()
                                                  : "to-pay".tr())),
                                      fontSize: 18,
                                      textColor: getColor(context, "black"),
                                    ),
                                  if (getIsDifferenceOnlyLoan(widget.objective))
                                    numberTransactionsWidget,
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (getIsDifferenceOnlyLoan(widget.objective) == false)
                          Padding(
                            padding: EdgeInsetsDirectional.symmetric(
                                horizontal:
                                    getHorizontalPaddingConstrained(context)),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                  top: 20.0, start: 20, end: 20),
                              child: Column(
                                children: [
                                  TextFont(
                                    text: getWordedDateShortMore(
                                          widget.objective.dateCreated,
                                          includeYear: widget
                                                  .objective.dateCreated.year !=
                                              DateTime.now().year,
                                        ) +
                                        (widget.objective.endDate != null
                                            ? " – " +
                                                getWordedDateShortMore(
                                                  widget.objective.endDate!,
                                                  includeYear: widget.objective
                                                          .endDate!.year !=
                                                      DateTime.now().year,
                                                )
                                            : ""),
                                    maxLines: 3,
                                    textAlign: TextAlign.center,
                                    fontSize: 21,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  if (widget.objective.endDate != null)
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                          top: 12),
                                      child: TextFont(
                                        text: getObjectiveStatus(
                                          context,
                                          widget.objective,
                                          totalAmount,
                                          percentageTowardsGoal,
                                          objectiveAmount,
                                          addSpendingSavingIndication: true,
                                        ),
                                        maxLines: 3,
                                        textAlign: TextAlign.center,
                                        fontSize: 16,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              if (widget.objective.type != ObjectiveType.loan &&
                  getIsDifferenceOnlyLoan(widget.objective) == true)
                SliverToBoxAdapter(child: SizedBox(height: 20)),
              if (widget.objective.type != ObjectiveType.loan &&
                  getIsDifferenceOnlyLoan(widget.objective) == false)
                SliverPadding(
                  padding: EdgeInsetsDirectional.only(
                    top: 5,
                    start: 20,
                    end: 20,
                    bottom: 30,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: numberTransactionsWidget,
                  ),
                ),
              TransactionEntries(
                null,
                null,
                initialLoadLimit: 25,
                listID: pageId,
                dateDividerColor: pageBackgroundColor,
                transactionBackgroundColor: pageBackgroundColor,
                categoryTintColor: Theme.of(context).colorScheme.primary,
                searchFilters: widget.objective.type == ObjectiveType.loan
                    ? SearchFilters().copyWith(
                        objectiveLoanPks: [widget.objective.objectivePk])
                    : SearchFilters()
                        .copyWith(objectivePks: [widget.objective.objectivePk]),
                allowOpenIntoObjectiveLoanPage: false,
                showObjectivePercentage: false,
                noResultsMessage: widget.objective.type == ObjectiveType.loan
                    ? "loans.no-payments-yet".tr()
                    : "no-transactions-found".tr(),
                showNoResults: widget.objective.type == ObjectiveType.loan,
                noResultsExtraWidget:
                    widget.objective.type == ObjectiveType.goal
                        ? ExtraInfoButton(
                            onTap: () {
                              startCreatingInstallment(
                                  context: context,
                                  initialObjective: widget.objective);
                            },
                            icon: appStateSettings["outlinedIcons"]
                                ? Icons.punch_clock_outlined
                                : Icons.punch_clock_rounded,
                            text: "setup-installment-payments".tr(),
                            color: dynamicPastel(
                              context,
                              Theme.of(context).colorScheme.secondaryContainer,
                              amountLight:
                                  appStateSettings["materialYou"] ? 0.25 : 0.4,
                              amountDark:
                                  appStateSettings["materialYou"] ? 0.4 : 0.55,
                            ),
                            buttonIconColor: dynamicPastel(
                                context,
                                HexColor(widget.objective.colour,
                                    defaultColor:
                                        Theme.of(context).colorScheme.primary),
                                amount: 0.5),
                            buttonIconColorIcon: dynamicPastel(
                                context,
                                HexColor(widget.objective.colour,
                                    defaultColor:
                                        Theme.of(context).colorScheme.primary),
                                amount: 0.7,
                                inverse: true),
                          )
                        : null,
                renderType: appStateSettings["appAnimations"] !=
                        AppAnimations.all.index
                    ? TransactionEntriesRenderType.sliversNotSticky
                    : TransactionEntriesRenderType.implicitlyAnimatedSlivers,
              ),
              // Wipe all remaining pixels off - sometimes graphics artifacts are left behind
              SliverToBoxAdapter(
                child: Container(height: 1, color: pageBackgroundColor),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: widget.objective.type == ObjectiveType.loan ? 110 : 45,
                ),
              )
            ],
            selectedTransactionsAppBar: SelectedTransactionsAppBar(
              pageID: pageId,
            ),
          ),
          IgnorePointer(
            child: Align(
              alignment: AlignmentDirectional.topCenter,
              child: ConfettiWidget(
                shouldLoop: true,
                confettiController: confettiController,
                gravity: 0.2,
                blastDirectionality: BlastDirectionality.explosive,
                maximumSize: Size(15, 15),
                minimumSize: Size(10, 10),
                numberOfParticles: 15,
                canvas: Size.infinite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String objectiveRemainingAmountText({
  required double objectiveAmount,
  required double totalAmount,
  required BuildContext context,
}) {
  String result = '';

  if (appStateSettings["showTotalSpentForObjective"] == false) {
    if (totalAmount > objectiveAmount) {
      result = " " + "over".tr() + " ";
    } else {
      result = " " + "remaining".tr() + " / ";
    }
  } else {
    result = " / ";
  }

  result += convertToMoney(Provider.of<AllWallets>(context), objectiveAmount);

  return result;
}

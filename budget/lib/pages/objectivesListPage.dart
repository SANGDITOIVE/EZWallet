import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/objectivePage.dart';
import 'package:budget/v2_features/ai_copilot/pages/ai_copilot_hub_page.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/randomConstants.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/budgetContainer.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/editRowEntry.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart'
    hide SliverReorderableList, ReorderableDelayedDragStartListener;
import 'package:provider/provider.dart';
import 'addButton.dart';

// Helper to compute 1-2 crisp initials for a loan counterparty/name
String getLoanInitials(String name) {
  String trimmed = name.trim();
  if (trimmed.isEmpty) return "";
  List<String> parts = trimmed
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return "";
  if (parts.length == 1) {
    List<int> runes = parts[0].runes.toList();
    if (runes.length >= 2) {
      return (String.fromCharCode(runes[0]) + String.fromCharCode(runes[1]))
          .toUpperCase();
    }
    return String.fromCharCode(runes[0]).toUpperCase();
  }
  return (String.fromCharCode(parts.first.runes.first) +
          String.fromCharCode(parts.last.runes.first))
      .toUpperCase();
}

Color getLoanAccentColor(
  BuildContext context, {
  required bool isLent,
  String? colour,
  bool isDifferenceLoan = false,
}) {
  if (colour != null && colour.isNotEmpty) {
    return HexColor(
      colour,
      defaultColor: Theme.of(context).colorScheme.primary,
    );
  }
  if (isDifferenceLoan) {
    return Theme.of(context).colorScheme.primary;
  }
  return isLent
      ? ProTokens.of(context).income
      : ProTokens.of(context).expense;
}

class LoanAvatar extends StatelessWidget {
  const LoanAvatar({
    required this.name,
    required this.isLent,
    this.emojiIconName,
    this.colour,
    this.isDifferenceLoan = false,
    this.size = 44,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final String name;
  final bool isLent;
  final String? emojiIconName;
  final String? colour;
  final bool isDifferenceLoan;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final Color accent = getLoanAccentColor(
      context,
      isLent: isLent,
      colour: colour,
      isDifferenceLoan: isDifferenceLoan,
    );
    final String? emoji =
        (emojiIconName != null && emojiIconName!.trim().isNotEmpty)
            ? emojiIconName!.trim()
            : null;
    final String initials = getLoanInitials(name);

    Widget content;
    if (emoji != null) {
      content = TextFont(
        text: emoji,
        fontSize: size * 0.46,
        textAlign: TextAlign.center,
      );
    } else if (initials.isNotEmpty) {
      content = TextFont(
        text: initials,
        fontSize: size * 0.36,
        fontWeight: FontWeight.bold,
        textColor: accent,
        textAlign: TextAlign.center,
        maxLines: 1,
      );
    } else {
      content = Icon(
        isDifferenceLoan
            ? Icons.handshake_rounded
            : isLent
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
        size: size * 0.48,
        color: accent,
      );
    }

    Widget circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withOpacity(0.15),
        shape: BoxShape.circle,
        border: Border.all(
          color: accent.withOpacity(0.3),
          width: 1.2,
        ),
      ),
      alignment: AlignmentDirectional.center,
      child: content,
    );

    if (onTap != null || onLongPress != null) {
      return Tappable(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: size,
        color: Colors.transparent,
        child: circle,
      );
    }
    return circle;
  }
}

class LoanDirectionBadge extends StatelessWidget {
  const LoanDirectionBadge({
    required this.isLent,
    this.compact = false,
    super.key,
  });

  final bool isLent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Color accent = isLent
        ? ProTokens.of(context).income
        : ProTokens.of(context).expense;
    return Container(
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accent.withOpacity(0.28),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLent
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: compact ? 12 : 14,
            color: accent,
          ),
          SizedBox(width: 4),
          TextFont(
            text: isLent ? "loans.lent".tr() : "loans.borrowed".tr(),
            fontSize: compact ? 11.5 : 12.5,
            fontWeight: FontWeight.w700,
            textColor: accent,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}

// This defines what a difference only loan can be
bool getIsDifferenceOnlyLoan(Objective objective) {
  return objective.amount == -1 &&
      objective.type == ObjectiveType.loan &&
      appStateSettings["longTermLoansDifferenceFeature"] == true;
}

// negative to collect / you are owed
// positive to pay back / you owe
double getDifferenceOfLoan(
    Objective objective, double totalAmount, double objectiveAmount) {
  return objective.income
      ? totalAmount - objectiveAmount
      : objectiveAmount - totalAmount;
}

class ObjectivesListPage extends StatefulWidget {
  const ObjectivesListPage({required this.backButton, Key? key})
      : super(key: key);
  final bool backButton;

  @override
  State<ObjectivesListPage> createState() => ObjectivesListPageState();
}

class ObjectivesListPageState extends State<ObjectivesListPage> {
  GlobalKey<PageFrameworkState> pageState = GlobalKey();

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      key: pageState,
      dragDownToDismiss: true,
      title: "goals".tr(),
      backButton: widget.backButton,
      horizontalPaddingConstrained: enableDoubleColumn(context) == false,
      actions: [
        ValueListenableBuilder<AiCopilotRuntimeState>(
          valueListenable: AiCopilotRuntime.instance.state,
          builder: (context, copilot, _) {
            if (!copilot.isTabVisible) return const SizedBox.shrink();
            return IconButton(
              padding: const EdgeInsetsDirectional.all(15),
              tooltip: 'Đánh giá mục tiêu AI',
              onPressed: () {
                pushRoute(
                  context,
                  const AiCopilotHubPage(
                    showBackButton: true,
                    initialTab: 1,
                    initialAgentId: 'portfolio_goals_analyst',
                    initialPrompt: 'Đánh giá tiến độ các mục tiêu tiết kiệm hiện tại',
                  ),
                );
              },
              icon: Icon(
                Icons.auto_awesome_outlined,
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            );
          },
        ),
        IconButton(
          padding: EdgeInsetsDirectional.all(15),
          tooltip: "edit-goals".tr(),
          onPressed: () {
            pushRoute(
              context,
              EditObjectivesPage(objectiveType: ObjectiveType.goal),
            );
          },
          icon: Icon(
            Icons.edit_rounded,
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
        ),
        if (getIsFullScreen(context))
          IconButton(
            padding: EdgeInsetsDirectional.all(15),
            tooltip: "add-goal".tr(),
            onPressed: () {
              pushRoute(
                context,
                AddObjectivePage(
                    routesToPopAfterDelete: RoutesToPopAfterDelete.None),
              );
            },
            icon: Icon(
              Icons.add_rounded,
              color: Theme.of(context).colorScheme.onSecondaryContainer,
            ),
          ),
      ],
      slivers: [
        ObjectiveList(
            showExamplesIfEmpty: true, objectiveType: ObjectiveType.goal),
        SliverToBoxAdapter(
          child: SizedBox(height: 50),
        ),
      ],
    );
  }
}

class ObjectiveList extends StatelessWidget {
  const ObjectiveList({
    required this.showExamplesIfEmpty,
    required this.objectiveType,
    this.showAddButton = true,
    this.searchFor,
    this.isIncome,
    this.onSwitchToOneTime,
    this.showSwitchToOneTime = false,
    super.key,
  });
  final bool showExamplesIfEmpty;
  final ObjectiveType objectiveType;
  final bool showAddButton;
  final String? searchFor;
  final bool? isIncome;
  final VoidCallback? onSwitchToOneTime;
  final bool showSwitchToOneTime;
  @override
  Widget build(BuildContext context) {
    final bool isLoanMode = objectiveType == ObjectiveType.loan;
    final bool effectiveShowAddButton = isLoanMode ? false : showAddButton;
    return StreamBuilder<List<Objective>>(
      stream: database.watchAllObjectives(
        objectiveType: objectiveType,
        searchFor: searchFor,
        isIncome: isIncome,
        hideArchived: true,
        showDifferenceLoans: false,
      ),
      builder: (context, snapshot) {
        bool showDemoObjectives = false;
        // Need to use spread operator or else demo objectives glitches in and out when first loaded
        List<Objective> objectivesList = [...(snapshot.data ?? [])];
        if (isLoanMode && snapshot.hasData && objectivesList.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 28, 24, 110),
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
                      Icons.handshake_rounded,
                      size: 30,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  SizedBox(height: 14),
                  TextFont(
                    text: "loans.empty-long-term-title".tr(),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 6),
                  TextFont(
                    text: "loans.empty-long-term-subtitle".tr(),
                    fontSize: 13.5,
                    textColor: ProTokens.of(context).textPrimary.withOpacity(0.6),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                  ),
                  if (showSwitchToOneTime && onSwitchToOneTime != null) ...[
                    SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: onSwitchToOneTime,
                      icon: Icon(Icons.event_available_rounded, size: 18),
                      label: TextFont(
                        text: "loans.view-one-time".tr(),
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
        if (showExamplesIfEmpty &&
            (snapshot.hasData == false ||
                (objectivesList.length <= 0 && snapshot.hasData))) {
          showDemoObjectives = true;
          objectivesList.add(
            Objective(
                objectivePk: "-3",
                name: "example-goals-1".tr(),
                amount: 1500,
                order: 0,
                dateCreated: DateTime.now().subtract(Duration(days: 40)),
                income: false,
                pinned: false,
                iconName: "coconut-tree.png",
                colour: toHexString(Colors.greenAccent),
                walletFk: "0",
                archived: false,
                type: ObjectiveType.goal),
          );
          objectivesList.add(
            Objective(
                objectivePk: "-2",
                name: "example-goals-2".tr(),
                amount: 2000,
                order: 0,
                dateCreated: DateTime.now().subtract(Duration(days: 10)),
                income: false,
                pinned: false,
                iconName: "car(1).png",
                colour: toHexString(Colors.orangeAccent),
                walletFk: "0",
                archived: false,
                type: ObjectiveType.goal),
          );
        }
        Widget addButton = effectiveShowAddButton == false
            ? SizedBox.shrink()
            : Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            top: getPlatform() == PlatformOS.isIOS ? 10 : 0,
                            bottom: 20,
                          ),
                          child: Padding(
                            padding: EdgeInsetsDirectional.symmetric(
                              horizontal:
                                  getPlatform() == PlatformOS.isIOS ? 13 : 0,
                            ),
                            child: AddButton(
                              onTap: () {},
                              openPage: AddObjectivePage(
                                routesToPopAfterDelete:
                                    RoutesToPopAfterDelete.PreventDelete,
                                objectiveType: objectiveType,
                                selectedIncome: isIncome,
                              ),
                              height: 150,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (showDemoObjectives)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 8.0),
                      child: TextFont(
                        text: "example-goals".tr(),
                        textColor: ProTokens.of(context).textPrimary.withOpacity(0.25),
                        fontSize: 16,
                        textAlign: TextAlign.center,
                      ),
                    )
                ],
              );
        final int itemCount =
            isLoanMode ? objectivesList.length : (objectivesList.length + 1);
        return SliverPadding(
          padding: EdgeInsetsDirectional.only(
            top: isLoanMode ? 4 : (getPlatform() == PlatformOS.isIOS ? 3 : 7),
            bottom: isLoanMode ? 104 : (getPlatform() == PlatformOS.isIOS ? 3 : 7),
            start: isLoanMode ? 14 : (getPlatform() == PlatformOS.isIOS ? 0 : 13),
            end: isLoanMode ? 14 : (getPlatform() == PlatformOS.isIOS ? 0 : 13),
          ),
          sliver: enableDoubleColumn(context)
              ? SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 500.0,
                    mainAxisExtent: isLoanMode ? 174 : 160,
                    mainAxisSpacing:
                        isLoanMode ? 12.0 : (getPlatform() == PlatformOS.isIOS ? 0 : 15.0),
                    crossAxisSpacing:
                        isLoanMode ? 12.0 : (getPlatform() == PlatformOS.isIOS ? 0 : 15.0),
                    childAspectRatio: 5,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      if (!isLoanMode &&
                          ((showDemoObjectives && index == 0) ||
                              (showDemoObjectives == false &&
                                  index == objectivesList.length))) {
                        return effectiveShowAddButton == false
                            ? SizedBox.shrink()
                            : AddButton(
                                onTap: () {},
                                openPage: AddObjectivePage(
                                  routesToPopAfterDelete:
                                      RoutesToPopAfterDelete.PreventDelete,
                                  objectiveType: objectiveType,
                                  selectedIncome: isIncome,
                                ),
                              );
                      } else {
                        Objective objective = objectivesList[
                            index - (showDemoObjectives ? 1 : 0)];
                        return ObjectiveContainer(
                          index: index,
                          objective: objective,
                          demoObjective: showDemoObjectives,
                          isGridView: true,
                          forcedTotalAmount: showDemoObjectives
                              ? (objective.income
                                      ? randomInt[index].toDouble() * -1
                                      : randomInt[index].toDouble()) *
                                  15
                              : null,
                          forcedNumberTransactions:
                              showDemoObjectives ? randomInt[index] : null,
                        );
                      }
                    },
                    childCount: itemCount,
                  ),
                )
              : SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      if (!isLoanMode &&
                          ((showDemoObjectives && index == 0) ||
                              (showDemoObjectives == false &&
                                  index == objectivesList.length))) {
                        return addButton;
                      } else {
                        Objective objective = objectivesList[
                            index - (showDemoObjectives ? 1 : 0)];
                        return Padding(
                          padding: EdgeInsetsDirectional.only(
                            bottom: isLoanMode
                                ? 12.0
                                : (getPlatform() == PlatformOS.isIOS
                                    ? 0
                                    : 16.0),
                          ),
                          child: ObjectiveContainer(
                            index: index,
                            objective: objective,
                            demoObjective: showDemoObjectives,
                            forcedTotalAmount: showDemoObjectives
                                ? (objective.income
                                        ? randomInt[index].toDouble() * -1
                                        : randomInt[index].toDouble()) *
                                    15
                                : null,
                            forcedNumberTransactions:
                                showDemoObjectives ? randomInt[index] : null,
                          ),
                        );
                      }
                    },
                    childCount: itemCount,
                  ),
                ),
        );
      },
    );
  }
}

class ObjectiveListDifferenceLoan extends StatelessWidget {
  const ObjectiveListDifferenceLoan({
    this.searchFor,
    super.key,
  });
  final String? searchFor;
  @override
  Widget build(BuildContext context) {
    if (appStateSettings["longTermLoansDifferenceFeature"] == false)
      return SliverToBoxAdapter(
        child: SizedBox.shrink(),
      );
    return StreamBuilder<List<Objective>>(
      stream: database.watchAllObjectives(
        objectiveType: ObjectiveType.loan,
        searchFor: searchFor,
        isIncome: null,
        hideArchived: true,
        showDifferenceLoans: true,
      ),
      builder: (context, snapshot) {
        List<Objective> objectivesList = snapshot.data ?? [];
        if (objectivesList.length <= 0)
          return SliverToBoxAdapter(
            child: SizedBox.shrink(),
          );
        return SliverPadding(
          padding: EdgeInsetsDirectional.symmetric(
            vertical: getPlatform() == PlatformOS.isIOS ? 3 : 7,
            horizontal: getPlatform() == PlatformOS.isIOS ? 0 : 13,
          ),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) {
                Objective objective = objectivesList[index];
                return Padding(
                  padding: EdgeInsetsDirectional.only(
                    bottom: getPlatform() == PlatformOS.isIOS
                        ? 0
                        : index == objectivesList.length - 1
                            ? 0
                            : 10,
                  ),
                  child: ObjectiveContainerDifferenceLoan(
                    index: index,
                    objective: objective,
                  ),
                );
              },
              childCount: objectivesList.length,
            ),
          ),
        );
      },
    );
  }
}

class ObjectiveContainer extends StatelessWidget {
  const ObjectiveContainer({
    required this.objective,
    required this.index,
    this.forcedTotalAmount,
    this.forcedNumberTransactions,
    this.forceAndroidBubbleDesign = false, //forced on the homepage
    this.demoObjective = false,
    this.isGridView,
    super.key,
  });
  final Objective objective;
  final int index;
  final double? forcedTotalAmount;
  final int? forcedNumberTransactions;
  final bool forceAndroidBubbleDesign;
  final bool demoObjective;
  final bool? isGridView;

  Widget _buildLoanCard(BuildContext context) {
    final bool isLent = objective.income;
    final Color semanticAccent = isLent
        ? ProTokens.of(context).income
        : ProTokens.of(context).expense;
    final Color progressColor = objective.colour != null &&
            objective.colour!.isNotEmpty
        ? HexColor(objective.colour, defaultColor: semanticAccent)
        : semanticAccent;
    final Color cardColor = ProTokens.of(context).surface;

    return WatchTotalAndAmountOfObjective(
      objective: objective,
      builder: (objectiveAmount, totalAmount, percentageTowardsGoal) {
        final double remainingAmount =
            (objectiveAmount - totalAmount) < 0 ? 0 : (objectiveAmount - totalAmount);
        final bool isSettled = objectiveAmount > 0 && remainingAmount <= 0.0001;
        final double clampedProgress =
            percentageTowardsGoal.isNaN || percentageTowardsGoal.isInfinite
                ? 0.0
                : percentageTowardsGoal.clamp(0.0, 1.0);
        final bool isOverdue = objective.endDate != null &&
            !isSettled &&
            objective.endDate!
                    .difference(DateTime.now().justDay())
                    .inDays <
                0;
        final AllWallets allWallets = Provider.of<AllWallets>(context);

        String subtitleDate;
        if (objective.endDate != null) {
          subtitleDate = (isOverdue
                  ? "loans.overdue".tr()
                  : "loans.due-date".tr()) +
              ": " +
              getWordedDateShort(
                objective.endDate!,
                includeYear: objective.endDate!.year != DateTime.now().year,
              );
        } else {
          subtitleDate = getWordedDateShortMore(
            objective.dateCreated,
            includeYear: objective.dateCreated.year != DateTime.now().year,
          );
        }

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ProTokens.of(context).textPrimary.withOpacity(0.07),
              width: 1,
            ),
            boxShadow: boxShadowCheck(boxShadowGeneral(context)),
          ),
          child: OpenContainerNavigation(
            openPage: ObjectivePage(objectivePk: objective.objectivePk),
            borderRadius: 18,
            closedColor: cardColor,
            button: (openContainer()) {
              return Tappable(
                borderRadius: 18,
                color: cardColor,
                onTap: () {
                  openContainer();
                },
                onLongPress: () {
                  pushRoute(
                    context,
                    AddObjectivePage(
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                      objective: objective,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 15, 16, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header: Avatar + Name/Date + Direction badge
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          LoanAvatar(
                            name: objective.name,
                            isLent: isLent,
                            emojiIconName: objective.emojiIconName,
                            colour: objective.colour,
                            size: 44,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextFont(
                                  text: objective.name,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(height: 2),
                                TextFont(
                                  text: subtitleDate,
                                  fontSize: 12.5,
                                  fontWeight: isOverdue
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                  textColor: isOverdue
                                      ? ProTokens.of(context).expense
                                      : ProTokens.of(context).textPrimary
                                          .withOpacity(0.55),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 8),
                          LoanDirectionBadge(isLent: isLent, compact: true),
                        ],
                      ),
                      SizedBox(height: 14),
                      // Main figure: Remaining + percentage badge
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextFont(
                                  text: isSettled
                                      ? "loans.settled".tr()
                                      : "loans.remaining".tr(),
                                  fontSize: 12,
                                  textColor: isSettled
                                      ? ProTokens.of(context).income
                                      : ProTokens.of(context).textPrimary
                                          .withOpacity(0.55),
                                  fontWeight: FontWeight.w600,
                                ),
                                SizedBox(height: 2),
                                TextFont(
                                  text: convertToMoney(
                                    allWallets,
                                    isSettled ? objectiveAmount : remainingAmount,
                                  ),
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  textColor: isSettled
                                      ? ProTokens.of(context).income
                                      : semanticAccent,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: progressColor.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: TextFont(
                              text: convertToPercent(
                                clampedProgress * 100,
                                finalNumber: clampedProgress * 100,
                                useLessThanZero: true,
                              ),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              textColor: progressColor,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      // Slim rounded progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: clampedProgress,
                          minHeight: 6,
                          backgroundColor:
                              ProTokens.of(context).textPrimary.withOpacity(0.08),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(progressColor),
                        ),
                      ),
                      SizedBox(height: 8),
                      // Secondary progress line: Repaid / Collected vs Total
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: TextFont(
                              text: (isLent
                                      ? "loans.collected".tr()
                                      : "loans.repaid".tr()) +
                                  " " +
                                  convertToMoney(allWallets, totalAmount),
                              fontSize: 12.5,
                              textColor:
                                  ProTokens.of(context).textPrimary.withOpacity(0.65),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 8),
                          TextFont(
                            text: "/ " +
                                convertToMoney(allWallets, objectiveAmount),
                            fontSize: 12.5,
                            textColor:
                                ProTokens.of(context).textPrimary.withOpacity(0.45),
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (objective.type == ObjectiveType.loan && demoObjective == false) {
      return _buildLoanCard(context);
    }
    double borderRadius =
        getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
            ? 0
            : 20;
    Color containerColor =
        getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
            ? Theme.of(context).colorScheme.background
            : ProTokens.of(context).surface;
    EdgeInsetsDirectional containerPadding = EdgeInsetsDirectional.only(
      start:
          getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
              ? 23
              : 30,
      end:
          getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
              ? 23
              : 20,
    );
    Widget child = WatchTotalAndAmountOfObjective(
      objective: objective,
      builder: (objectiveAmount, totalAmount, percentageTowardsGoal) {
        if (forcedTotalAmount != null) {
          totalAmount = forcedTotalAmount ?? totalAmount;
          percentageTowardsGoal = (forcedTotalAmount ?? 0) / objectiveAmount;
        }

        return Container(
          decoration: BoxDecoration(
            boxShadow: getPlatform() == PlatformOS.isIOS &&
                    forceAndroidBubbleDesign == false
                ? []
                : boxShadowCheck(boxShadowGeneral(context)),
          ),
          child: OpenContainerNavigation(
            openPage: ObjectivePage(objectivePk: objective.objectivePk),
            borderRadius: borderRadius,
            closedColor: containerColor,
            button: (openContainer()) {
              return Tappable(
                onLongPress: () {
                  pushRoute(
                    context,
                    AddObjectivePage(
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                      objective: objective,
                    ),
                  );
                },
                color: containerColor,
                onTap: () {
                  openContainer();
                },
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: 18,
                    bottom: 23,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: containerPadding,
                        child: Column(children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextFont(
                                      text: objective.name,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Padding(
                                            padding: const EdgeInsetsDirectional
                                                .only(end: 3),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .only(bottom: 3),
                                              child:
                                                  Builder(builder: (context) {
                                                String content =
                                                    getWordedDateShortMore(
                                                  objective.dateCreated,
                                                  includeYear: objective
                                                          .dateCreated.year !=
                                                      DateTime.now().year,
                                                );
                                                if (objective.endDate != null) {
                                                  content = getObjectiveStatus(
                                                    context,
                                                    objective,
                                                    totalAmount,
                                                    percentageTowardsGoal,
                                                    objectiveAmount,
                                                  );
                                                }
                                                return TextFont(
                                                  text: content,
                                                  fontSize: 15,
                                                  textColor:
                                                      ProTokens.of(context).textPrimary
                                                          .withOpacity(0.65),
                                                  maxLines: 1,
                                                );
                                              }),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: 5),
                              CategoryIcon(
                                categoryPk: "-1",
                                category: TransactionCategory(
                                  categoryPk: "-1",
                                  name: "",
                                  dateCreated: DateTime.now(),
                                  dateTimeModified: null,
                                  order: 0,
                                  income: false,
                                  iconName: objective.iconName,
                                  colour: objective.colour,
                                  emojiIconName: objective.emojiIconName,
                                ),
                                size: 30,
                                sizePadding: 20,
                                borderRadius: 100,
                                canEditByLongPress: false,
                                margin: EdgeInsetsDirectional.zero,
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Flexible(
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    if (constraints.maxWidth <= 73) {
                                      return SizedBox.shrink();
                                    }
                                    return StreamBuilder<int?>(
                                      stream: database
                                          .getTotalCountOfTransactionsInObjective(
                                              objective.objectivePk)
                                          .$1,
                                      builder: (context, snapshot) {
                                        int numberTransactions =
                                            forcedNumberTransactions ??
                                                snapshot.data ??
                                                0;
                                        return Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                  bottom: 2),
                                          child: TextFont(
                                            textAlign: TextAlign.start,
                                            text: (objective.type ==
                                                    ObjectiveType.loan
                                                ? (objective.income
                                                    ? "lent".tr()
                                                    : "borrowed".tr())
                                                : (numberTransactions
                                                        .toString() +
                                                    " " +
                                                    (numberTransactions == 1
                                                        ? "transaction"
                                                            .tr()
                                                            .toLowerCase()
                                                        : "transactions"
                                                            .tr()
                                                            .toLowerCase()))),
                                            fontSize: 15,
                                            textColor:
                                                ProTokens.of(context).textPrimary
                                                    .withOpacity(0.65),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                              Builder(builder: (context) {
                                String amountSpentLabel =
                                    getObjectiveAmountSpentLabel(
                                  context: context,
                                  showTotalSpent: appStateSettings[
                                      "showTotalSpentForObjective"],
                                  objectiveAmount: objectiveAmount,
                                  totalAmount: totalAmount,
                                  objective: objective,
                                );
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    TextFont(
                                      fontWeight: FontWeight.bold,
                                      text: amountSpentLabel,
                                      fontSize: 24,
                                      textColor: objective.type ==
                                              ObjectiveType.loan
                                          ? totalAmount >= objectiveAmount
                                              ? ProTokens.of(context).textPrimary
                                              : objective.income
                                                  ? ProTokens.of(context).info
                                                  : ProTokens.of(context).expense
                                          : totalAmount >= objectiveAmount
                                              ? ProTokens.of(context).income
                                              : ProTokens.of(context).textPrimary,
                                    ),
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                          bottom: 2),
                                      child: TextFont(
                                        text: objectiveRemainingAmountText(
                                          objectiveAmount: objectiveAmount,
                                          totalAmount: totalAmount,
                                          context: context,
                                        ),
                                        fontSize: 15,
                                        textColor: ProTokens.of(context).textPrimary
                                            .withOpacity(0.3),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            ],
                          ),
                          SizedBox(height: 8),
                        ]),
                      ),
                      Padding(
                        padding: objective.endDate == null
                            ? containerPadding
                            : const EdgeInsetsDirectional.symmetric(
                                horizontal: 15),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (objective.endDate != null)
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(end: 7),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: getWordedDateShort(
                                    objective.dateCreated,
                                    includeYear: objective.dateCreated.year !=
                                        DateTime.now().year,
                                  ),
                                  fontSize: 12,
                                  textColor: ProTokens.of(context).textPrimary
                                      .withOpacity(0.3),
                                ),
                              ),
                            Expanded(
                              child: BudgetProgress(
                                color: HexColor(
                                  objective.colour,
                                  defaultColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                                ghostPercent: 0,
                                percent: percentageTowardsGoal * 100,
                                todayPercent: -1,
                                showToday: false,
                                yourPercent: 0,
                                padding: EdgeInsetsDirectional.zero,
                                enableShake: false,
                                backgroundColor: (getPlatform() ==
                                                PlatformOS.isIOS &&
                                            forceAndroidBubbleDesign ==
                                                false) ||
                                        appStateSettings["materialYou"] == false
                                    ? null
                                    : Theme.of(context)
                                        .colorScheme
                                        .secondaryContainer,
                              ),
                            ),
                            if (objective.endDate != null)
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(start: 7),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: getWordedDateShort(
                                    objective.endDate!,
                                    includeYear: objective.endDate?.year !=
                                        DateTime.now().year,
                                  ),
                                  fontSize: 12,
                                  textColor: ProTokens.of(context).textPrimary
                                      .withOpacity(0.3),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    if (demoObjective) {
      return IgnorePointer(
        child: Opacity(
          opacity: 0.25,
          child: ClipRRect(
            borderRadius: BorderRadiusDirectional.circular(borderRadius),
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.grey,
                BlendMode.saturation,
              ),
              child: child,
            ),
          ),
        ),
      );
    } else {
      return AddTopAndBottomBorderIfIOS(
        enabled: getPlatform() == PlatformOS.isIOS,
        child: child,
      );
    }
  }
}

class ObjectiveContainerDifferenceLoan extends StatelessWidget {
  const ObjectiveContainerDifferenceLoan({
    required this.objective,
    required this.index,
    this.forceAndroidBubbleDesign = false, //forced on the homepage
    this.rowEntry = false,
    super.key,
  });
  final Objective objective;
  final int index;
  final bool forceAndroidBubbleDesign;
  final bool rowEntry;

  @override
  Widget build(BuildContext context) {
    double borderRadius = rowEntry ||
            (getPlatform() == PlatformOS.isIOS &&
                forceAndroidBubbleDesign == false)
        ? 0
        : 20;
    Color containerColor =
        getPlatform() == PlatformOS.isIOS && forceAndroidBubbleDesign == false
            ? Theme.of(context).colorScheme.background
            : ProTokens.of(context).surface;
    Widget child = WatchTotalAndAmountOfObjective(
      objective: objective,
      builder: (objectiveAmount, totalAmount, percentageTowardsGoal) {
        String amountSpentLabel = getObjectiveAmountSpentLabel(
          objective: objective,
          context: context,
          showTotalSpent: appStateSettings["showTotalSpentForObjective"],
          objectiveAmount: objectiveAmount,
          totalAmount: totalAmount,
        );
        return Container(
          decoration: BoxDecoration(
            boxShadow: rowEntry ||
                    (getPlatform() == PlatformOS.isIOS &&
                        forceAndroidBubbleDesign == false)
                ? []
                : boxShadowCheck(boxShadowGeneral(context)),
          ),
          child: OpenContainerNavigation(
            openPage: ObjectivePage(objectivePk: objective.objectivePk),
            borderRadius: borderRadius,
            closedColor: containerColor,
            button: (openContainer()) {
              return Tappable(
                onLongPress: () {
                  pushRoute(
                    context,
                    AddObjectivePage(
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                      objective: objective,
                    ),
                  );
                },
                color: containerColor,
                onTap: () {
                  openContainer();
                },
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: rowEntry ? 7 : 10,
                    bottom: rowEntry ? 7 : 10,
                    start: 15,
                    end: 20,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          children: [
                            LoanAvatar(
                              name: objective.name,
                              isLent: objective.income,
                              emojiIconName: objective.emojiIconName,
                              colour: objective.colour,
                              isDifferenceLoan: true,
                              size: 44,
                            ),
                            SizedBox(width: 12),
                            Flexible(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFont(
                                    text: objective.name,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  SizedBox(height: 1),
                                  StreamBuilder<int?>(
                                    stream: database
                                        .getTotalCountOfTransactionsInObjective(
                                            objective.objectivePk)
                                        .$1,
                                    builder: (context, snapshot) {
                                      int numberTransactions =
                                          snapshot.data ?? 0;
                                      return TextFont(
                                        textAlign: TextAlign.start,
                                        text: numberTransactions.toString() +
                                            " " +
                                            (numberTransactions == 1
                                                ? "transaction"
                                                    .tr()
                                                    .toLowerCase()
                                                : "transactions"
                                                    .tr()
                                                    .toLowerCase()),
                                        fontSize: 14,
                                        textColor: ProTokens.of(context).textPrimary
                                            .withOpacity(0.65),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          TextFont(
                            fontWeight: FontWeight.bold,
                            text: amountSpentLabel,
                            fontSize: 20,
                            textColor: percentageTowardsGoal == 1
                                ? ProTokens.of(context).textPrimary
                                : getDifferenceOfLoan(
                                          objective,
                                          totalAmount,
                                          objectiveAmount,
                                        ) <
                                        0
                                    ? ProTokens.of(context).income
                                    : ProTokens.of(context).expense,
                          ),
                          SizedBox(height: 1),
                          Padding(
                            padding:
                                const EdgeInsetsDirectional.only(bottom: 2),
                            child: TextFont(
                              textAlign: TextAlign.end,
                              text: percentageTowardsGoal == 1
                                  ? "loans.settled".tr()
                                  : (getDifferenceOfLoan(objective, totalAmount,
                                                  objectiveAmount) >
                                              0
                                          ? "loans.to-pay".tr()
                                          : "loans.to-collect".tr()),
                              fontSize: 13,
                              textColor:
                                  ProTokens.of(context).textPrimary.withOpacity(0.65),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    return child;
  }
}

String getObjectiveStatus(BuildContext context, Objective objective,
    double totalAmount, double percentageTowardsGoal, double objectiveAmount,
    {bool addSpendingSavingIndication = false}) {
  String content;
  if (objective.endDate == null) return "";
  int remainingDays =
      objective.endDate!.difference(DateTime.now().justDay()).inDays + 1;
  double amount = ((totalAmount - objectiveAmount) / remainingDays) * -1;
  if (percentageTowardsGoal >= 1) {
    content = objective.type == ObjectiveType.loan
        ? "loan-accomplished".tr()
        : "goal-reached".tr();
  } else if (remainingDays <= 0) {
    content = objective.type == ObjectiveType.loan
        ? "loan-overdue".tr()
        : "goal-overdue".tr();
  } else {
    content = (addSpendingSavingIndication
            ? (objective.income
                ? (objective.type == ObjectiveType.loan
                        ? "collect".tr()
                        : "save".tr()) +
                    " "
                : (objective.type == ObjectiveType.loan
                        ? "pay".tr()
                        : "spend".tr()) +
                    " ")
            : "") +
        convertToMoney(Provider.of<AllWallets>(context), amount.abs()) +
        "/" +
        "day".tr() +
        " " +
        "for".tr() +
        " " +
        remainingDays.toString() +
        " " +
        (remainingDays == 1 ? "day".tr() : "days".tr());
  }
  return content;
}

String getObjectiveAmountSpentLabel({
  required BuildContext context,
  required Objective objective,
  required bool showTotalSpent,
  required double objectiveAmount,
  required double totalAmount,
}) {
  double amountSpent =
      showTotalSpent ? totalAmount : (objectiveAmount - totalAmount);
  if (getIsDifferenceOnlyLoan(objective)) {
    amountSpent =
        getDifferenceOfLoan(objective, totalAmount, objectiveAmount).abs();
  } else if (showTotalSpent == false && totalAmount > objectiveAmount) {
    amountSpent = amountSpent.abs();
  }
  String amountSpentLabel = convertToMoney(
    Provider.of<AllWallets>(context),
    amountSpent,
  );
  return amountSpentLabel;
}

class WatchTotalAndAmountOfObjective extends StatelessWidget {
  const WatchTotalAndAmountOfObjective(
      {required this.objective, required this.builder, super.key});
  final Objective objective;
  final Widget Function(double objectiveAmount, double totalAmount,
      double percentageTowardsGoal) builder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<double?>(
      stream: database.watchTotalTowardsObjective(
          Provider.of<AllWallets>(context), objective),
      builder: (context, snapshot) {
        if (objective.type == ObjectiveType.loan) {
          return StreamBuilder<double?>(
            stream: database.watchTotalAmountObjectiveLoan(
                Provider.of<AllWallets>(context, listen: true), objective),
            builder: (context, snapshotAmount) {
              double objectiveAmount = (snapshotAmount.data ?? 0);
              if (getIsDifferenceOnlyLoan(objective) == false) {
                double objectiveAmountConverted = objective.amount *
                    amountRatioToPrimaryCurrency(
                      Provider.of<AllWallets>(context),
                      Provider.of<AllWallets>(context)
                          .indexedByPk[objective.walletFk]
                          ?.currency,
                    );
                objectiveAmount = objectiveAmount +
                    (objectiveAmountConverted * (objective.income ? -1 : 1));
              }
              double totalAmount =
                  ((snapshot.data ?? 0) - (snapshotAmount.data ?? 0)) * -1;
              double percentageTowardsGoal =
                  objectiveAmount == 0 ? 0 : totalAmount / objectiveAmount;
              percentageTowardsGoal = absoluteZero(percentageTowardsGoal);
              if (getIsDifferenceOnlyLoan(objective)) {
                int numberDecimals = Provider.of<AllWallets>(context)
                        .indexedByPk[appStateSettings["selectedWalletPk"]]
                        ?.decimals ??
                    2;
                if ((double.tryParse(getDifferenceOfLoan(
                                objective, totalAmount, objectiveAmount)
                            .abs()
                            .toStringAsFixed(numberDecimals)) ==
                        0) &&
                    snapshot.hasData &&
                    snapshotAmount.hasData)
                  percentageTowardsGoal = 1;
                else
                  percentageTowardsGoal = 0;
              }
              return builder(
                  objectiveAmount * (objective.income ? -1 : 1),
                  totalAmount * (objective.income ? -1 : 1),
                  percentageTowardsGoal);
            },
          );
        } else {
          double objectiveAmount = objectiveAmountToPrimaryCurrency(
              Provider.of<AllWallets>(context, listen: true), objective);
          double totalAmount = snapshot.data ?? 0;
          if (objective.income == false) totalAmount = totalAmount * -1;
          double percentageTowardsGoal =
              objectiveAmount == 0 ? 0 : totalAmount / objectiveAmount;
          percentageTowardsGoal = absoluteZero(percentageTowardsGoal);
          return builder(objectiveAmount, totalAmount, percentageTowardsGoal);
        }
      },
    );
  }
}

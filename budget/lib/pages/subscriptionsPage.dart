import 'package:budget/colors.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/features/subscriptions/string_cut/subscription_string_screen.dart';
import 'package:budget/features/subscriptions/string_cut/subscription_vm.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:drift/drift.dart' show Value;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({Key? key}) : super(key: key);

  @override
  State<SubscriptionsPage> createState() => SubscriptionsPageState();
}

enum SelectedSubscriptionsType {
  monthly,
  yearly,
  total,
}

class SubscriptionsPageState extends State<SubscriptionsPage> {
  SelectedSubscriptionsType selectedType = SelectedSubscriptionsType
      .values[appStateSettings["selectedSubscriptionType"]];
  GlobalKey<PageFrameworkState> pageState = GlobalKey();
  bool _forceListView = false;
  bool _demoStringCutMode = false;
  final Map<String, ({bool skipPaid, DateTime? endDate})> _undoSnapshots = {};

  void scrollToTop() {
    pageState.currentState?.scrollToTop();
  }

  SubscriptionCycle _mapCycle(BudgetReoccurence? r) {
    switch (r) {
      case BudgetReoccurence.daily:
        return SubscriptionCycle.daily;
      case BudgetReoccurence.weekly:
        return SubscriptionCycle.weekly;
      case BudgetReoccurence.yearly:
        return SubscriptionCycle.yearly;
      case BudgetReoccurence.monthly:
      case BudgetReoccurence.custom:
      case null:
        return SubscriptionCycle.monthly;
    }
  }

  SubscriptionVM _toVm(Transaction tx) {
    return SubscriptionVM(
      id: tx.transactionPk,
      name: tx.name.trim().isEmpty ? "subscriptions".tr() : tx.name.trim(),
      price: tx.amount.abs(),
      cycle: _mapCycle(tx.reoccurrence),
      periodLength: (tx.periodLength ?? 1) <= 0 ? 1 : tx.periodLength!,
      nextRenewal: tx.dateCreated,
      payload: tx,
    );
  }

  Future<void> _confirmCancelTransactions(
    List<SubscriptionVM> items,
    CancelTiming timing,
  ) async {
    for (final SubscriptionVM vm in items) {
      final Object? raw = vm.payload;
      if (raw is! Transaction) continue;
      _undoSnapshots[raw.transactionPk] = (
        skipPaid: raw.skipPaid,
        endDate: raw.endDate,
      );
      final Transaction updated = timing == CancelTiming.today
          ? raw.copyWith(
              skipPaid: true,
              endDate: Value(DateTime.now()),
              dateTimeModified: Value(DateTime.now()),
            )
          : raw.copyWith(
              endDate: Value(raw.dateCreated),
              dateTimeModified: Value(DateTime.now()),
            );
      await database.createOrUpdateTransaction(updated, updateSharedEntry: false);
    }
  }

  Future<void> _undoCancelTransactions(
    List<SubscriptionVM> items,
    CancelTiming timing,
  ) async {
    for (final SubscriptionVM vm in items) {
      final Object? raw = vm.payload;
      if (raw is! Transaction) continue;
      final snap = _undoSnapshots.remove(raw.transactionPk);
      if (snap == null) continue;
      final Transaction restored = raw.copyWith(
        skipPaid: snap.skipPaid,
        endDate: Value(snap.endDate),
        dateTimeModified: Value(DateTime.now()),
      );
      await database.createOrUpdateTransaction(restored, updateSharedEntry: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String pageId = "Subscriptions";
    final bool isVi = context.locale.languageCode == 'vi';
    final bool showStringCut =
        isSubscriptionsStringCutEnabled() && !_forceListView;

    if (showStringCut) {
      final allWalletsIndexed = Provider.of<AllWallets>(context);
      final TransactionWallet? primaryWallet =
          allWalletsIndexed.indexedByPk[appStateSettings["selectedWalletPk"]] ??
              (allWalletsIndexed.list.isNotEmpty
                  ? allWalletsIndexed.list.first
                  : null);
      String formatMoney(double amount) => convertToMoney(
            allWalletsIndexed,
            amount,
            currencyKey: primaryWallet?.currency,
          );

      if (_demoStringCutMode) {
        return Scaffold(
          backgroundColor: context.pro.bgBase,
          body: SubscriptionStringScreen(
            items: SubscriptionVM.sampleData(),
            formatMoney: formatMoney,
            isVi: isVi,
            accountName: isVi ? 'Dữ liệu thử nghiệm' : 'Demo preview',
            accountBalanceText: formatMoney(12500000),
            onSwitchToListView: () => setState(() {
              _demoStringCutMode = false;
              _forceListView = true;
            }),
            onConfirmCancel: (_, __) async {},
            onUndoCancel: (_, __) async {},
          ),
        );
      }

      return Scaffold(
        backgroundColor: context.pro.bgBase,
        body: StreamBuilder<List<Transaction>>(
          stream: database.getAllSubscriptions().$1,
          builder: (context, snapshot) {
            final List<Transaction> rawSubs = snapshot.data ?? const [];
            final List<Transaction> activeSubs = rawSubs
                .where((tx) =>
                    tx.endDate == null || tx.endDate!.isAfter(tx.dateCreated))
                .toList(growable: false);
            final List<SubscriptionVM> vms =
                activeSubs.map(_toVm).toList(growable: false);

            return SubscriptionStringScreen(
              items: vms,
              formatMoney: formatMoney,
              isVi: isVi,
              accountName: primaryWallet?.name,
              onSwitchToListView: () => setState(() => _forceListView = true),
              onAddSubscription: () {
                pushRoute(
                  context,
                  AddTransactionPage(
                    selectedType: TransactionSpecialType.subscription,
                    routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                  ),
                );
              },
              onViewDetails: (SubscriptionVM vm) {
                if (vm.payload is Transaction) {
                  pushRoute(
                    context,
                    AddTransactionPage(
                      transaction: vm.payload as Transaction,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                    ),
                  );
                }
              },
              onConfirmCancel: _confirmCancelTransactions,
              onUndoCancel: _undoCancelTransactions,
            );
          },
        ),
      );
    }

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
      child: PageFramework(
        key: pageState,
        listID: pageId,
        floatingActionButton:
            (!getIsFullScreen(context) && !Navigator.of(context).canPop())
                ? null
                : AnimateFABDelayed(
                    fab: AddFAB(
                      tooltip: "add-subscription".tr(),
                      openPage: AddTransactionPage(
                        selectedType: TransactionSpecialType.subscription,
                        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                      ),
                    ),
                  ),
        dragDownToDismiss: true,
        title: "subscriptions".tr(),
        actions: [
          if (isProStyleActive())
            IconButton(
              tooltip: isVi ? 'Chế độ thẻ treo' : 'String-cut view',
              icon: const Icon(Icons.content_cut_rounded),
              onPressed: () {
                setState(() {
                  _forceListView = false;
                  _demoStringCutMode = false;
                });
              },
            ),
          CustomPopupMenuButton(
            showButtons: enableDoubleColumn(context),
            keepOutFirst: true,
            items: [
              DropdownItemMenu(
                id: "settings",
                label: "settings".tr(),
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.more_vert_outlined
                    : Icons.more_vert_rounded,
                action: () {
                  openBottomSheet(
                    context,
                    PopupFramework(
                      hasPadding: false,
                      child: SubscriptionSettings(),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
        slivers: [
          SliverToBoxAdapter(
            child: TotalUpcomingHeaderPeriodSwitcher(
              transactionListStream: database.getAllSubscriptions().$1,
              selectedType: selectedType,
              setSelectedType: (chosenType) {
                setState(() {
                  selectedType = chosenType;
                });
              },
              selectedSubtitleTranslation: (selectedType) {
                return selectedType == SelectedSubscriptionsType.yearly
                    ? "yearly-subscriptions".tr()
                    : selectedType == SelectedSubscriptionsType.monthly
                        ? "monthly-subscriptions".tr()
                        : "total-subscriptions".tr();
              },
            ),
          ),
          StreamBuilder<List<Transaction>>(
            stream: database.getAllSubscriptions().$1,
            builder: (context, snapshot) {
              if (snapshot.hasData) {
                if (snapshot.data!.length <= 0) {
                  return SliverToBoxAdapter(
                      child: NoResults(
                          padding: const EdgeInsetsDirectional.only(
                            top: 15,
                            end: 30,
                            start: 30,
                          ),
                          message: "no-subscription-transactions".tr()));
                }
                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      Transaction transaction = snapshot.data![index];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HorizontalBreak(
                              padding: EdgeInsetsDirectional.only(
                                  top: 4, bottom: 6)),
                          TransactionEntry(
                            aboveWidget: UpcomingTransactionDateHeader(
                              selectedType: selectedType,
                              transaction: transaction,
                            ),
                            openPage: AddTransactionPage(
                              transaction: transaction,
                              routesToPopAfterDelete:
                                  RoutesToPopAfterDelete.One,
                            ),
                            transaction: transaction,
                            listID: pageId,
                          ),
                          if (index == (snapshot.data?.length ?? 0) - 1)
                            HorizontalBreak(
                                padding: EdgeInsetsDirectional.only(
                                    top: 4, bottom: 6)),
                        ],
                      );
                    },
                    childCount: snapshot.data?.length,
                  ),
                );
              } else {
                return SliverToBoxAdapter();
              }
            },
          ),
          SliverToBoxAdapter(child: SizedBox(height: 55)),
        ],
        selectedTransactionsAppBar: SelectedTransactionsAppBar(
          pageID: pageId,
        ),
      ),
    );
  }
}

class UpcomingTransactionDateHeader extends StatelessWidget {
  const UpcomingTransactionDateHeader({
    Key? key,
    required this.transaction,
    required this.selectedType,
    this.useHorizontalPaddingConstrained = true,
  }) : super(key: key);

  final Transaction transaction;
  final SelectedSubscriptionsType? selectedType;
  final bool useHorizontalPaddingConstrained;

  @override
  Widget build(BuildContext context) {
    int daysDifference =
        DateTime.now().justDay().difference(transaction.dateCreated).inDays;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 3, end: 5),
            child: Row(
              children: [
                TextFont(
                  text: getWordedDateShortMore(
                    transaction.dateCreated,
                  ),
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
                daysDifference != 0
                    ? Flexible(
                        child: TextFont(
                          fontSize: 17,
                          textColor: daysDifference > 0
                              ? getColor(context, "unPaidOverdue")
                              : getColor(context, "textLight"),
                          text: " • " +
                              daysDifference.abs().toString() +
                              " " +
                              (daysDifference.abs() == 1
                                  ? "day".tr()
                                  : "days".tr()) +
                              (daysDifference > 0
                                  ? " " + "overdue".tr().toLowerCase()
                                  : ""),
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : SizedBox(),
              ],
            ),
          ),
        ),
        transaction.type == TransactionSpecialType.repetitive ||
                transaction.type == TransactionSpecialType.subscription
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.loop_outlined
                            : Icons.loop_rounded,
                        color: dynamicPastel(
                            context, Theme.of(context).colorScheme.primary,
                            amount: 0.4),
                        size: 14,
                      ),
                      SizedBox(width: 3),
                      TextFont(
                        text: transaction.periodLength.toString() +
                            " " +
                            (transaction.periodLength == 1
                                ? nameRecurrence[transaction.reoccurrence]
                                    .toString()
                                    .toLowerCase()
                                    .tr()
                                    .toLowerCase()
                                : namesRecurrence[transaction.reoccurrence]
                                    .toString()
                                    .toLowerCase()
                                    .tr()
                                    .toLowerCase()),
                        fontSize: 14,
                        textColor: dynamicPastel(
                            context, Theme.of(context).colorScheme.primary,
                            amount: 0.4),
                      ),
                    ],
                  ),
                  if (selectedType != null)
                    AnimatedSizeSwitcher(
                      child: selectedType == SelectedSubscriptionsType.total
                          ? Container(
                              key: ValueKey(selectedType.toString()),
                            )
                          : TextFont(
                              key: ValueKey(selectedType.toString()),
                              text: convertToMoney(
                                    Provider.of<AllWallets>(context),
                                    getTotalSubscriptions(
                                        Provider.of<AllWallets>(context),
                                        selectedType ??
                                            SelectedSubscriptionsType.monthly,
                                        [transaction]),
                                  ) +
                                  " / " +
                                  (selectedType ==
                                              SelectedSubscriptionsType.monthly
                                          ? "month".tr()
                                          : selectedType ==
                                                  SelectedSubscriptionsType
                                                      .yearly
                                              ? "year".tr()
                                              : "")
                                      .toLowerCase(),
                              fontSize: 14,
                              textColor: dynamicPastel(context,
                                  Theme.of(context).colorScheme.primary,
                                  amount: 0.4),
                            ),
                    ),
                ],
              )
            : SizedBox(),
      ],
    );
  }
}

class SubscriptionSettings extends StatelessWidget {
  const SubscriptionSettings({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AutoPaySubscriptionsSetting(),
        AutoPaySettingDescription(),
      ],
    );
  }
}

class AutoPaySubscriptionsSetting extends StatelessWidget {
  const AutoPaySubscriptionsSetting({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerSwitch(
      title: "pay-subscriptions".tr(),
      description: "pay-subscriptions-description".tr(),
      onSwitched: (value) async {
        // Need to change setting first, otherwise the function would not run!
        await updateSettings("automaticallyPaySubscriptions", value,
            updateGlobalState: false);
        await markSubscriptionsAsPaid(context);
        await setUpcomingNotifications(context);
      },
      initialValue: appStateSettings["automaticallyPaySubscriptions"],
      icon: getTransactionTypeIcon(TransactionSpecialType.subscription),
    );
  }
}

class TotalUpcomingHeaderPeriodSwitcher extends StatelessWidget {
  const TotalUpcomingHeaderPeriodSwitcher({
    required this.selectedType,
    required this.setSelectedType,
    required this.transactionListStream,
    required this.selectedSubtitleTranslation,
    super.key,
  });
  final SelectedSubscriptionsType selectedType;
  final Function(SelectedSubscriptionsType) setSelectedType;
  final Stream<List<Transaction>>? transactionListStream;
  final String Function(SelectedSubscriptionsType) selectedSubtitleTranslation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
          top: 30, start: 20, end: 20, bottom: 35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          StreamBuilder<List<Transaction>>(
            stream: transactionListStream,
            builder: (context, snapshot) {
              double total = getTotalSubscriptions(
                  Provider.of<AllWallets>(context),
                  selectedType,
                  snapshot.data);
              return AmountWithColorAndArrow(
                showIncomeArrow: true,
                totalSpent: total,
                fontSize: 30,
                iconSize: 30,
                iconWidth: 20,
                textColor: getColor(context, "black"),
              );
            },
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(top: 5),
            child: AnimatedSizeSwitcher(
              clipBehavior: Clip.none,
              child: TextFont(
                key: ValueKey(selectedType.toString()),
                text: selectedSubtitleTranslation(selectedType),
                fontSize: 16,
                maxLines: 2,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 18.0),
            child: Builder(builder: (context) {
              final ProTokens? pro = context.maybePro;
              Color? tabBg(bool isSelected) {
                if (pro != null) {
                  return isSelected
                      ? pro.accent
                      : (pro.isDark ? pro.surfaceHigh : pro.bgElevated);
                }
                return !isSelected
                    ? dynamicPastel(
                        context,
                        Theme.of(context).colorScheme.secondaryContainer,
                        amount: appStateSettings["materialYou"] ? 0.2 : 0.7,
                      )
                    : null;
              }

              Color tabFg(bool isSelected) {
                if (pro != null) {
                  return isSelected ? pro.textOnAccent : pro.textSecondary;
                }
                return !isSelected
                    ? getColor(context, "black").withOpacity(0.5)
                    : getColor(context, "black");
              }

              Widget buildTab({
                required SelectedSubscriptionsType type,
                required String label,
              }) {
                final bool isSelected = selectedType == type;
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Button(
                    key: ValueKey('${type.name}_$isSelected'),
                    color: tabBg(isSelected),
                    textColor: tabFg(isSelected),
                    label: label,
                    onTap: () {
                      setSelectedType(type);
                      updateSettings(
                        "selectedSubscriptionType",
                        type.index,
                        pagesNeedingRefresh: [],
                        updateGlobalState: false,
                      );
                    },
                    fontSize: 12,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                  ),
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  buildTab(
                    type: SelectedSubscriptionsType.monthly,
                    label: "monthly".tr(),
                  ),
                  const SizedBox(width: 7),
                  buildTab(
                    type: SelectedSubscriptionsType.yearly,
                    label: "yearly".tr(),
                  ),
                  const SizedBox(width: 7),
                  buildTab(
                    type: SelectedSubscriptionsType.total,
                    label: "total".tr(),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

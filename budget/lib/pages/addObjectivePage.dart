import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/premiumPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/slide_to_confirm.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/extraInfoBoxes.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/iconButtonScaled.dart';
import 'package:budget/widgets/incomeExpenseTabSelector.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/selectCategory.dart';
import 'package:budget/widgets/selectCategoryImage.dart';
import 'package:budget/widgets/selectColor.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/listItem.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/selectDateRange.dart';
import 'package:budget/widgets/tappableTextEntry.dart';

class AddObjectivePage extends StatefulWidget {
  AddObjectivePage({
    Key? key,
    this.objective,
    required this.routesToPopAfterDelete,
    this.objectiveType = ObjectiveType.goal,
    this.selectedIncome,
    this.initialTitle,
    this.initialAmount,
    this.initialNote,
  }) : super(key: key);

  //When a wallet is passed in, we are editing that wallet
  final Objective? objective;
  final RoutesToPopAfterDelete routesToPopAfterDelete;
  final ObjectiveType objectiveType;
  final bool? selectedIncome;
  final String? initialTitle;
  final double? initialAmount;
  final String? initialNote;

  @override
  _AddObjectivePageState createState() => _AddObjectivePageState();
}

class _AddObjectivePageState extends State<AddObjectivePage>
    with SingleTickerProviderStateMixin {
  bool? canAddObjective;

  String? selectedTitle;
  late Color? selectedColor = widget.objective?.colour == null
      ? null
      : HexColor(widget.objective?.colour);
  late String? selectedImage = widget.objective == null
      ? (widget.objectiveType == ObjectiveType.loan ? null : "mi:savings")
      : null;
  String? selectedEmoji;
  double selectedAmount = 0;
  DateTime selectedStartDate = DateTime.now();
  DateTime? selectedEndDate = null;
  late bool selectedIncome = widget.selectedIncome ?? true;
  bool selectedPin = true;
  String selectedWalletPk = appStateSettings["selectedWalletPk"];
  bool isDifferenceOnlyLoan = false;

  // Loan-specific optional fields for the initial transaction
  String selectedInitialNote = "";
  TransactionCategory? selectedInitialCategory;
  TransactionCategory? selectedInitialSubCategory;
  bool showLoanOffsetEditor = false;

  FocusNode _titleFocusNode = FocusNode();
  late TabController _incomeTabController =
      TabController(length: 2, vsync: this);

  late ObjectiveType objectiveType =
      widget.objective?.type ?? widget.objectiveType;

  setSelectedWalletPk(String walletPkPassed) {
    setState(() {
      selectedWalletPk = walletPkPassed;
    });
    determineBottomButton();
  }

  void setSelectedTitle(String title) {
    setState(() {
      selectedTitle = title;
    });
    determineBottomButton();
    return;
  }

  void setSelectedImage(String? image) {
    setState(() {
      selectedImage = (image ?? "").replaceFirst("assets/categories/", "");
      selectedEmoji = null;
    });
    determineBottomButton();
    return;
  }

  void setSelectedEmoji(String? emoji) {
    setState(() {
      selectedEmoji = emoji;
      selectedImage = null;
    });
    determineBottomButton();
    return;
  }

  void setSelectedColor(Color? color) {
    setState(() {
      selectedColor = color;
    });
    determineBottomButton();
    return;
  }

  void setSelectedAmount(double amount) {
    setState(() {
      selectedAmount = amount;
    });
    determineBottomButton();
    return;
  }

  void setSelectedIncome(bool income) {
    setState(() {
      selectedIncome = income;
      if (isDifferenceOnlyLoan) {
        selectedAmount = 0;
      }
      isDifferenceOnlyLoan = false;
    });
    determineBottomButton();
    return;
  }

  Future<void> selectAmount(BuildContext context,
      {bool allowZero = false}) async {
    openBottomSheet(
      context,
      fullSnap: true,
      PopupFramework(
        title: "enter-amount".tr(),
        underTitleSpace: false,
        hasPadding: false,
        child: SelectAmount(
          allowZero: allowZero,
          hideWalletPickerIfOneCurrency: true,
          onlyShowCurrencyIcon: true,
          amountPassed: selectedAmount.toString(),
          setSelectedAmount: (amount, calculation) {
            setSelectedAmount(amount.abs());
            setState(() {
              selectedAmount = amount.abs();
            });
            determineBottomButton();
          },
          next: () async {
            popRoute(context);
          },
          nextLabel: "set-amount".tr(),
          enableWalletPicker: true,
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
          setSelectedWalletPk: (walletPk) {
            setState(() {
              selectedWalletPk = walletPk;
            });
          },
          walletPkForCurrency: selectedWalletPk,
          selectedWalletPk: selectedWalletPk,
        ),
      ),
    );
  }

  Future<void> selectStartDate(BuildContext context) async {
    final DateTime? picked =
        await showCustomDatePicker(context, selectedStartDate);
    setSelectedStartDate(picked);
  }

  Future<void> selectEndDate(BuildContext context) async {
    final DateTime? picked =
        await showCustomDatePicker(context, selectedEndDate ?? DateTime.now());
    if (picked != null) setSelectedEndDate(picked);
  }

  setSelectedStartDate(DateTime? date) {
    if (date != null && date != selectedStartDate) {
      setState(() {
        selectedStartDate = date;
      });
    }
    determineBottomButton();
  }

  setSelectedEndDate(DateTime? date) {
    if (date != selectedEndDate) {
      setState(() {
        selectedEndDate = date;
      });
    }
    determineBottomButton();
  }

  Future addObjective() async {
    MainAndSubcategory? mainAndSubcategory;
    if (widget.objective == null &&
        objectiveType == ObjectiveType.loan &&
        isDifferenceOnlyLoan == false) {
      if (selectedInitialCategory != null) {
        mainAndSubcategory = MainAndSubcategory(
          main: selectedInitialCategory,
          sub: selectedInitialSubCategory,
        );
      } else {
        mainAndSubcategory = await selectCategorySequence(
          context,
          selectedCategory: null,
          setSelectedCategory: (_) {},
          selectedSubCategory: null,
          setSelectedSubCategory: (_) {},
          selectedIncomeInitial: null,
          subtitle: "select-first-transaction-category".tr(),
        );
        if (mainAndSubcategory.main == null) {
          return;
        }
      }
    }

    print("Added objective");
    int rowId = await database.createOrUpdateObjective(
        insert: widget.objective == null, await createObjective());

    // Create the initial transaction if it is a loan
    if (widget.objective == null &&
        objectiveType == ObjectiveType.loan &&
        isDifferenceOnlyLoan == false) {
      final Objective objectiveJustAdded =
          await database.getObjectiveFromRowId(rowId);
      if (mainAndSubcategory?.main != null) {
        await database.createOrUpdateTransaction(
          insert: true,
          Transaction(
            transactionPk: "-1",
            name: "initial-record".tr(),
            note: selectedInitialNote.trim(),
            amount: selectedAmount.abs() * (!selectedIncome ? 1 : -1),
            categoryFk: mainAndSubcategory!.main!.categoryPk,
            subCategoryFk: mainAndSubcategory.sub?.categoryPk,
            walletFk: selectedWalletPk,
            dateCreated: selectedStartDate,
            income: !selectedIncome,
            paid: true,
            skipPaid: false,
            type: null,
            objectiveLoanFk: objectiveJustAdded.objectivePk,
          ),
        );
      }
    }
    savingHapticFeedback();
    popRoute(context);
  }

  Future<Objective> createObjective() async {
    int numberOfObjectives = (await database.getTotalCountOfObjectives(
            objectiveType: objectiveType))[0] ??
        0;
    if (selectedEndDate != null &&
        selectedStartDate.isAfter(selectedEndDate!)) {
      selectedEndDate = null;
    }
    return Objective(
      objectivePk:
          widget.objective != null ? widget.objective!.objectivePk : "-1",
      name: selectedTitle ?? "",
      colour: toHexString(selectedColor),
      dateCreated: selectedStartDate,
      endDate: selectedEndDate,
      dateTimeModified: null,
      order: widget.objective != null
          ? widget.objective!.order
          : numberOfObjectives,
      emojiIconName: selectedEmoji,
      iconName: selectedImage,
      amount: isDifferenceOnlyLoan == true &&
              appStateSettings["longTermLoansDifferenceFeature"] == true
          // This defines what a difference only loan can be
          ? -1
          // Set to zero if adding a new long term loan, otherwise keep its amount because of the total offset
          : objectiveType == ObjectiveType.loan && widget.objective == null
              ? 0
              : selectedAmount,
      income: selectedIncome,
      pinned: selectedPin,
      walletFk: selectedWalletPk,
      archived: widget.objective?.archived ?? false,
      type: objectiveType,
    );
  }

  Objective? objectiveInitial;

  void showDiscardChangesPopupIfNotEditing() async {
    Objective objectiveCreated = await createObjective();
    objectiveCreated =
        objectiveCreated.copyWith(dateCreated: objectiveInitial?.dateCreated);
    if (objectiveCreated != objectiveInitial && widget.objective == null) {
      discardChangesPopup(context, forceShow: true);
    } else {
      popRoute(context);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.objective != null) {
      //We are editing an objective
      //Fill in the information from the passed in objective
      //Outside of future.delayed because of textinput when in web mode initial value
      selectedTitle = widget.objective!.name;

      selectedColor = widget.objective!.colour == null
          ? null
          : HexColor(widget.objective!.colour);
      selectedImage = widget.objective!.iconName;
      selectedEmoji = widget.objective!.emojiIconName;
      selectedStartDate = widget.objective!.dateCreated;
      selectedEndDate = widget.objective!.endDate;
      selectedAmount = widget.objective!.amount;
      selectedPin = widget.objective!.pinned;
      selectedWalletPk = widget.objective!.walletFk;
      isDifferenceOnlyLoan = getIsDifferenceOnlyLoan(widget.objective!);

      selectedIncome = widget.objective!.income;
      if (widget.objective?.income == false) {
        _incomeTabController.animateTo(1);
      } else {
        _incomeTabController.animateTo(0);
      }
    } else {
      if ((widget.initialTitle ?? '').trim().isNotEmpty) {
        selectedTitle = widget.initialTitle!.trim();
      }
      if ((widget.initialAmount ?? 0) > 0) {
        selectedAmount = widget.initialAmount!.abs();
      }
      if ((widget.initialNote ?? '').trim().isNotEmpty) {
        selectedInitialNote = widget.initialNote!.trim();
      }
      if (widget.selectedIncome == false) {
        _incomeTabController.animateTo(1);
      } else if (widget.selectedIncome == true) {
        _incomeTabController.animateTo(0);
      }
      if ((selectedTitle ?? '').trim().isNotEmpty &&
          (selectedAmount > 0 || isDifferenceOnlyLoan)) {
        canAddObjective = true;
      }
      Future.delayed(Duration.zero, () async {
        if (widget.objective == null) {
          bool result = await premiumPopupObjectives(context,
              objectiveType: objectiveType);
          if (result == true && objectiveType != ObjectiveType.loan) {
            openBottomSheet(
              context,
              fullSnap: false,
              SelectObjectiveTypePopup(
                setObjectiveIncome: setSelectedIncome,
              ),
            );
          }
        }
      });
    }
    if (widget.objective == null) {
      Future.delayed(Duration.zero, () async {
        objectiveInitial = await createObjective();
      });
    }
  }

  @override
  void dispose() {
    _titleFocusNode.dispose();
    _incomeTabController.dispose();
    super.dispose();
  }

  determineBottomButton() {
    if (selectedTitle != null && selectedTitle!.trim().isNotEmpty) {
      if (canAddObjective != true)
        this.setState(() {
          canAddObjective = true;
        });
    } else {
      if (canAddObjective != false)
        this.setState(() {
          canAddObjective = false;
        });
    }
  }

  Widget _buildLoanFormCard(BuildContext context, {required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: getColor(context, "lightDarkAccentHeavyLight"),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: getColor(context, "black").withOpacity(0.07),
          width: 1,
        ),
      ),
      child: child,
    );
  }

  Widget _buildLoanDetailRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
    bool isPlaceholder = false,
    Widget? trailing,
  }) {
    return Tappable(
      color: Colors.transparent,
      borderRadius: 14,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .secondaryContainer
                    .withOpacity(0.55),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFont(
                    text: label,
                    fontSize: 12,
                    textColor: getColor(context, "black").withOpacity(0.55),
                    maxLines: 1,
                  ),
                  SizedBox(height: 2),
                  TextFont(
                    text: value,
                    fontSize: 15,
                    fontWeight:
                        isPlaceholder ? FontWeight.normal : FontWeight.w600,
                    textColor: isPlaceholder
                        ? getColor(context, "black").withOpacity(0.4)
                        : getColor(context, "black"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailing != null)
              trailing
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: getColor(context, "black").withOpacity(0.35),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildLoanFormSlivers(BuildContext context) {
    final AllWallets allWallets = Provider.of<AllWallets>(context);
    final TransactionWallet? currentWallet =
        allWallets.indexedByPk[selectedWalletPk];
    final Color greenColor = getColor(context, "incomeAmount");
    final Color redColor = getColor(context, "expenseAmount");
    final Color activeDirectionColor = selectedIncome ? greenColor : redColor;
    final String? currencyKey = currentWallet?.currency;
    final String formattedAmount = convertToMoney(
      allWallets,
      selectedAmount,
      currencyKey: currencyKey,
    );

    Widget buildDirectionOption({
      required bool isLentOption,
      required String label,
      required IconData icon,
      required Color accent,
    }) {
      final bool isSelected =
          !isDifferenceOnlyLoan && selectedIncome == isLentOption;
      return Expanded(
        child: Tappable(
          borderRadius: 13,
          color: isSelected ? accent.withOpacity(0.16) : Colors.transparent,
          onTap: () {
            setSelectedIncome(isLentOption);
          },
          child: Container(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: 12,
              horizontal: 10,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: isSelected
                    ? accent.withOpacity(0.6)
                    : Colors.transparent,
                width: 1.4,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? accent
                      : getColor(context, "black").withOpacity(0.55),
                ),
                SizedBox(width: 6),
                Flexible(
                  child: TextFont(
                    text: label,
                    fontSize: 15,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    textColor: isSelected
                        ? accent
                        : getColor(context, "black").withOpacity(0.65),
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

    return [
      // 1. Direction Segmented Control Card
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 12),
          child: _buildLoanFormCard(
            context,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsetsDirectional.all(4),
                    decoration: BoxDecoration(
                      color: getColor(context, "black").withOpacity(0.05),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        buildDirectionOption(
                          isLentOption: true,
                          label: "loans.lent".tr(),
                          icon: Icons.arrow_upward_rounded,
                          accent: greenColor,
                        ),
                        SizedBox(width: 6),
                        buildDirectionOption(
                          isLentOption: false,
                          label: "loans.borrowed".tr(),
                          icon: Icons.arrow_downward_rounded,
                          accent: redColor,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: isDifferenceOnlyLoan
                            ? Theme.of(context).colorScheme.primary
                            : activeDirectionColor,
                      ),
                      SizedBox(width: 7),
                      Expanded(
                        child: TextFont(
                          text: isDifferenceOnlyLoan
                              ? "loans.difference-mode-hint".tr()
                              : selectedIncome
                                  ? "loans.direction-lent-hint".tr()
                                  : "loans.direction-borrowed-hint".tr(),
                          fontSize: 12.5,
                          textColor:
                              getColor(context, "black").withOpacity(0.65),
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),

      // 2. Amount Card (new loan) OR Principal Edit Card (existing loan)
      if (!isDifferenceOnlyLoan)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
            child: widget.objective == null
                ? Container(
                    decoration: BoxDecoration(
                      color: activeDirectionColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: activeDirectionColor.withOpacity(0.28),
                        width: 1.2,
                      ),
                    ),
                    child: Tappable(
                      color: Colors.transparent,
                      borderRadius: 18,
                      onTap: () {
                        selectAmount(context);
                      },
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 18,
                          vertical: 18,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextFont(
                                  text: "loans.amount-label".tr(),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  textColor: activeDirectionColor,
                                ),
                                Container(
                                  padding: const EdgeInsetsDirectional
                                      .symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color:
                                        activeDirectionColor.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: TextFont(
                                    text: (currencyKey ?? "").toUpperCase(),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    textColor: activeDirectionColor,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            TextFont(
                              text: selectedAmount == 0
                                  ? "loans.tap-to-enter-amount".tr()
                                  : formattedAmount,
                              fontSize: selectedAmount == 0 ? 22 : 34,
                              fontWeight: FontWeight.bold,
                              textColor: selectedAmount == 0
                                  ? getColor(context, "black").withOpacity(0.35)
                                  : activeDirectionColor,
                              maxLines: 1,
                              autoSizeText: true,
                              minFontSize: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : _buildLoanFormCard(
                    context,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFont(
                                  text: "loans.current-principal-edit-hint".tr(),
                                  fontSize: 13,
                                  textColor: getColor(context, "black")
                                      .withOpacity(0.68),
                                  maxLines: 3,
                                ),
                              ),
                              SizedBox(width: 10),
                              Tappable(
                                borderRadius: 12,
                                color: activeDirectionColor.withOpacity(0.15),
                                onTap: () {
                                  pushRoute(
                                    context,
                                    AddTransactionPage(
                                      routesToPopAfterDelete:
                                          RoutesToPopAfterDelete.None,
                                      selectedObjective: widget.objective,
                                      selectedIncome: !selectedIncome,
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: TextFont(
                                    text: selectedIncome
                                        ? "loans.add-more-lent".tr()
                                        : "loans.add-more-borrowed".tr(),
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    textColor: activeDirectionColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 10),
                          Divider(
                            height: 1,
                            color: getColor(context, "black").withOpacity(0.07),
                          ),
                          SizedBox(height: 6),
                          Tappable(
                            color: Colors.transparent,
                            borderRadius: 10,
                            onTap: () {
                              setState(() {
                                showLoanOffsetEditor = !showLoanOffsetEditor;
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                vertical: 8,
                                horizontal: 4,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  TextFont(
                                    text: "loans.total-offset-section".tr(),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    textColor: getColor(context, "black")
                                        .withOpacity(0.75),
                                  ),
                                  Icon(
                                    showLoanOffsetEditor
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 20,
                                    color: getColor(context, "black")
                                        .withOpacity(0.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          AnimatedExpanded(
                            expand: showLoanOffsetEditor,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(top: 6),
                              child: Column(
                                children: [
                                  TappableTextEntry(
                                    title: formattedAmount,
                                    placeholder: convertToMoney(
                                      allWallets,
                                      0,
                                      currencyKey: currencyKey,
                                    ),
                                    showPlaceHolderWhenTextEquals:
                                        convertToMoney(
                                      allWallets,
                                      0,
                                      currencyKey: currencyKey,
                                    ),
                                    onTap: () {
                                      selectAmount(context, allowZero: true);
                                    },
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    internalPadding:
                                        EdgeInsetsDirectional.symmetric(
                                            vertical: 2, horizontal: 4),
                                    padding: EdgeInsetsDirectional.symmetric(
                                        vertical: 8, horizontal: 5),
                                  ),
                                  StreamBuilder<Objective>(
                                    stream: database.getObjective(
                                        widget.objective?.objectivePk ?? "0"),
                                    builder: (context, snapshot) {
                                      if (snapshot.data == null)
                                        return SizedBox.shrink();
                                      Objective objective =
                                          snapshot.data!.copyWith(
                                        income: selectedIncome,
                                        amount: 0,
                                        walletFk: selectedWalletPk,
                                      );
                                      return WatchTotalAndAmountOfObjective(
                                        objective: objective,
                                        builder: (double objectiveAmount,
                                            double totalAmount,
                                            double percentageTowardsGoal) {
                                          double selectedAmountConverted =
                                              selectedAmount *
                                                  amountRatioToPrimaryCurrency(
                                                    allWallets,
                                                    allWallets
                                                        .indexedByPk[
                                                            objective.walletFk]
                                                        ?.currency,
                                                  );
                                          return TextFont(
                                            text: (selectedIncome
                                                    ? "loans.lent".tr()
                                                    : "loans.borrowed".tr()) +
                                                ": " +
                                                convertToMoney(
                                                  allWallets,
                                                  selectedAmountConverted,
                                                ) +
                                                " + " +
                                                convertToMoney(
                                                  allWallets,
                                                  objectiveAmount,
                                                ) +
                                                " = " +
                                                convertToMoney(
                                                  allWallets,
                                                  objectiveAmount +
                                                      selectedAmountConverted,
                                                ),
                                            fontSize: 13,
                                            textAlign: TextAlign.center,
                                            textColor:
                                                getColor(context, "black")
                                                    .withOpacity(0.55),
                                            maxLines: 3,
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),

      // 3. Person / Loan Name Card
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
          child: _buildLoanFormCard(
            context,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFont(
                    text: "loans.person-or-name".tr(),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    textColor: getColor(context, "black").withOpacity(0.6),
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      LoanAvatar(
                        name: selectedTitle ?? "",
                        isLent: selectedIncome,
                        emojiIconName: selectedEmoji,
                        colour: toHexString(selectedColor),
                        isDifferenceLoan: isDifferenceOnlyLoan,
                        size: 42,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: TextInput(
                          autoFocus: kIsWeb && getIsFullScreen(context),
                          focusNode: _titleFocusNode,
                          labelText: "loans.person-placeholder".tr(),
                          bubbly: true,
                          onChanged: (text) {
                            setSelectedTitle(text);
                          },
                          padding: EdgeInsetsDirectional.zero,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          initialValue: selectedTitle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),

      // 4. Dates & Details Card
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
          child: _buildLoanFormCard(
            context,
            child: Column(
              children: [
                if (!isDifferenceOnlyLoan) ...[
                  _buildLoanDetailRow(
                    context: context,
                    icon: Icons.calendar_today_rounded,
                    label: "loans.start-date".tr(),
                    value: getWordedDateShortMore(
                      selectedStartDate,
                      includeYear: true,
                    ),
                    onTap: () => selectStartDate(context),
                  ),
                  Divider(
                    height: 1,
                    indent: 60,
                    color: getColor(context, "black").withOpacity(0.07),
                  ),
                  _buildLoanDetailRow(
                    context: context,
                    icon: Icons.event_rounded,
                    label: "loans.due-date-optional".tr(),
                    value: selectedEndDate != null
                        ? getWordedDateShortMore(
                            selectedEndDate!,
                            includeYear: true,
                          )
                        : "loans.no-due-date".tr(),
                    isPlaceholder: selectedEndDate == null,
                    onTap: () => selectEndDate(context),
                    trailing: selectedEndDate != null
                        ? IconButton(
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints(),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 19,
                              color:
                                  getColor(context, "black").withOpacity(0.5),
                            ),
                            onPressed: () {
                              setSelectedEndDate(null);
                            },
                          )
                        : null,
                  ),
                  Divider(
                    height: 1,
                    indent: 60,
                    color: getColor(context, "black").withOpacity(0.07),
                  ),
                ],
                _buildLoanDetailRow(
                  context: context,
                  icon: Icons.account_balance_wallet_rounded,
                  label: "loans.account-wallet".tr(),
                  value: currentWallet != null
                      ? "${currentWallet.name} (${(currentWallet.currency ?? "").toUpperCase()})"
                      : selectedWalletPk,
                  onTap: () async {
                    final TransactionWallet? picked = await selectWalletPopup(
                      context,
                      selectedWallet: currentWallet,
                      allowEditWallet: false,
                    );
                    if (picked != null) {
                      setSelectedWalletPk(picked.walletPk);
                    }
                  },
                ),
                if (widget.objective == null && !isDifferenceOnlyLoan) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    color: getColor(context, "black").withOpacity(0.07),
                  ),
                  _buildLoanDetailRow(
                    context: context,
                    icon: Icons.category_rounded,
                    label: "loans.category-optional".tr(),
                    value: selectedInitialCategory != null
                        ? selectedInitialCategory!.name +
                            (selectedInitialSubCategory != null
                                ? " · ${selectedInitialSubCategory!.name}"
                                : "")
                        : "loans.category-choose-on-save".tr(),
                    isPlaceholder: selectedInitialCategory == null,
                    onTap: () async {
                      final MainAndSubcategory picked =
                          await selectCategorySequence(
                        context,
                        selectedCategory: selectedInitialCategory,
                        setSelectedCategory: (_) {},
                        selectedSubCategory: selectedInitialSubCategory,
                        setSelectedSubCategory: (_) {},
                        selectedIncomeInitial: null,
                        subtitle: "select-first-transaction-category".tr(),
                      );
                      if (picked.main != null) {
                        setState(() {
                          selectedInitialCategory = picked.main;
                          selectedInitialSubCategory = picked.sub;
                        });
                      }
                    },
                  ),
                  Divider(
                    height: 1,
                    indent: 60,
                    color: getColor(context, "black").withOpacity(0.07),
                  ),
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFont(
                          text: "loans.note-optional".tr(),
                          fontSize: 12,
                          textColor:
                              getColor(context, "black").withOpacity(0.55),
                        ),
                        SizedBox(height: 6),
                        TextInput(
                          labelText: "loans.note-placeholder".tr(),
                          bubbly: true,
                          padding: EdgeInsetsDirectional.zero,
                          minLines: 1,
                          maxLines: 3,
                          fontSize: 14.5,
                          initialValue: selectedInitialNote,
                          onChanged: (text) {
                            selectedInitialNote = text;
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                if (appStateSettings["longTermLoansDifferenceFeature"] ==
                    true) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    color: getColor(context, "black").withOpacity(0.07),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .secondaryContainer
                                .withOpacity(0.55),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFont(
                                text: "loans.difference-mode".tr(),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              TextFont(
                                text: "loans.difference-mode-hint".tr(),
                                fontSize: 11.5,
                                textColor: getColor(context, "black")
                                    .withOpacity(0.55),
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: isDifferenceOnlyLoan,
                          onChanged: (val) {
                            setState(() {
                              if (isDifferenceOnlyLoan) {
                                selectedAmount = 0;
                              }
                              isDifferenceOnlyLoan = val;
                            });
                            determineBottomButton();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),

      // 5. Compact Appearance (Color & Icon) Card
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
          child: _buildLoanFormCard(
            context,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextFont(
                        text: "loans.appearance-optional".tr(),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        textColor: getColor(context, "black").withOpacity(0.6),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selectedEmoji != null &&
                              selectedEmoji!.isNotEmpty)
                            Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(end: 6),
                              child: Tappable(
                                borderRadius: 999,
                                color: getColor(context, "black")
                                    .withOpacity(0.06),
                                onTap: () {
                                  setState(() {
                                    selectedEmoji = null;
                                    selectedImage = null;
                                  });
                                  determineBottomButton();
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: getColor(context, "black")
                                        .withOpacity(0.65),
                                  ),
                                ),
                              ),
                            ),
                          Tappable(
                            borderRadius: 999,
                            color: Theme.of(context)
                                .colorScheme
                                .secondaryContainer
                                .withOpacity(0.6),
                            onTap: () {
                              openBottomSheet(
                                context,
                                PopupFramework(
                                  title: "select-icon".tr(),
                                  child: SelectCategoryImage(
                                    setSelectedImage: setSelectedImage,
                                    setSelectedEmoji: setSelectedEmoji,
                                    selectedImage: selectedImage,
                                    setSelectedTitle:
                                        (String? titleRecommendation) {},
                                  ),
                                ),
                                showScrollbar: true,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.emoji_emotions_outlined,
                                    size: 15,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSecondaryContainer,
                                  ),
                                  SizedBox(width: 5),
                                  TextFont(
                                    text: "loans.change-icon".tr(),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    textColor: Theme.of(context)
                                        .colorScheme
                                        .onSecondaryContainer,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Container(
                    height: 54,
                    child: SelectColor(
                      horizontalList: true,
                      selectedColor: selectedColor,
                      setSelectedColor: setSelectedColor,
                      previewBuilder: (color) => LoanAvatar(
                        name: selectedTitle ?? "",
                        isLent: selectedIncome,
                        emojiIconName: selectedEmoji,
                        colour: toHexString(color),
                        isDifferenceLoan: isDifferenceOnlyLoan,
                        size: 38,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),

      // Generous bottom clearance above sticky SaveBottomButton
      SliverToBoxAdapter(child: SizedBox(height: 110)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (widget.objective != null) {
          discardChangesPopup(
            context,
            previousObject: widget.objective,
            currentObject: await createObjective(),
          );
        } else {
          showDiscardChangesPopupIfNotEditing();
        }
        return false;
      },
      child: PageFramework(
        horizontalPaddingConstrained: true,
        resizeToAvoidBottomInset: true,
        dragDownToDismiss: true,
        title: objectiveType == ObjectiveType.goal
            ? (widget.objective == null ? "add-goal".tr() : "edit-goal".tr())
            : objectiveType == ObjectiveType.loan
                ? (widget.objective == null
                    ? "loans.add-loan-title".tr()
                    : "loans.edit-loan-title".tr())
                : "",
        onBackButton: () async {
          if (widget.objective != null) {
            discardChangesPopup(
              context,
              previousObject: widget.objective,
              currentObject: await createObjective(),
            );
          } else {
            showDiscardChangesPopupIfNotEditing();
          }
        },
        onDragDownToDismiss: () async {
          if (widget.objective != null) {
            discardChangesPopup(
              context,
              previousObject: widget.objective,
              currentObject: await createObjective(),
            );
          } else {
            showDiscardChangesPopupIfNotEditing();
          }
        },
        actions: [
          CustomPopupMenuButton(
            showButtons:
                widget.objective == null || enableDoubleColumn(context),
            keepOutFirst: true,
            items: [
              if (widget.objective != null &&
                  widget.routesToPopAfterDelete !=
                      RoutesToPopAfterDelete.PreventDelete)
                DropdownItemMenu(
                  id: "delete-goal",
                  label: widget.objective?.type == ObjectiveType.loan
                      ? "delete-loan".tr()
                      : "delete-goal".tr(),
                  icon: appStateSettings["outlinedIcons"]
                      ? Icons.delete_outlined
                      : Icons.delete_rounded,
                  action: () {
                    deleteObjectivePopup(
                      context,
                      objective: widget.objective!,
                      routesToPopAfterDelete: widget.routesToPopAfterDelete,
                    );
                  },
                ),
            ],
          ),
        ],
        staticOverlay: Align(
          alignment: AlignmentDirectional.bottomCenter,
          child: (selectedTitle ?? "").trim().isEmpty
              ? SaveBottomButton(
                  label: "set-name".tr(),
                  onTap: () async {
                    FocusScope.of(context).unfocus();
                    Future.delayed(Duration(milliseconds: 100), () {
                      _titleFocusNode.requestFocus();
                    });
                  },
                  disabled: false,
                )
              : selectedAmount == 0 &&
                      widget.objective == null &&
                      isDifferenceOnlyLoan == false
                  ? SaveBottomButton(
                      label: "set-amount".tr(),
                      onTap: () async {
                        selectAmount(context);
                      },
                      disabled: false,
                    )
                  : objectiveType == ObjectiveType.loan
                      ? Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Theme.of(context)
                                    .colorScheme
                                    .background
                                    .withOpacity(0.0),
                                Theme.of(context)
                                    .colorScheme
                                    .background
                                    .withOpacity(0.92),
                                Theme.of(context).colorScheme.background,
                              ],
                            ),
                          ),
                          padding: EdgeInsetsDirectional.fromSTEB(
                            16,
                            12,
                            16,
                            MediaQuery.paddingOf(context).bottom + 12,
                          ),
                          child: Align(
                            alignment: MediaQuery.sizeOf(context).width >= 600
                                ? (DockSettings.fromSettings(appStateSettings)
                                            .side ==
                                        DockSide.left
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight)
                                : Alignment.center,
                            heightFactor: 1.0,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Row(
                                children: [
                                  Material(
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFF4F4F5),
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () => Navigator.of(context).pop(),
                                      child: SizedBox(
                                        width: 60,
                                        height: 60,
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 24,
                                          color: Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? const Color(0xFFF4F4F5)
                                              : const Color(0xFF18181B),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: SlideToConfirm(
                                      height: 60,
                                      label: widget.objective == null
                                          ? "loans.save-loan".tr()
                                          : "save-changes".tr(),
                                      confirmingLabel: "saving".tr(),
                                      doneLabel: "saved".tr(),
                                      disabled: !(canAddObjective ?? false),
                                      resetAfter: null,
                                      onConfirm: () async {
                                        await addObjective();
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : SaveBottomButton(
                          label: widget.objective == null
                              ? "add-goal".tr()
                              : "save-changes".tr(),
                          onTap: () async {
                            await addObjective();
                          },
                          disabled: !(canAddObjective ?? false),
                        ),
        ),
        slivers: objectiveType == ObjectiveType.loan
            ? _buildLoanFormSlivers(context)
            : [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 13),
              // Flip the order if ObjectiveType.loan
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedOpacity(
                      duration: Duration(milliseconds: 500),
                      opacity: isDifferenceOnlyLoan ? 0.5 : 1,
                      child: IncomeExpenseTabSelector(
                        hasBorderRadius: true,
                        onTabChanged: (isIncome) {
                          if (objectiveType == ObjectiveType.loan) {
                            setSelectedIncome(!isIncome);
                          } else {
                            setSelectedIncome(isIncome);
                          }
                        },
                        initialTabIsIncome: objectiveType == ObjectiveType.loan
                            ? !selectedIncome
                            : selectedIncome,
                        syncWithInitial: true,
                        expenseLabel: objectiveType == ObjectiveType.goal
                            ? "expense-goal".tr()
                            : objectiveType == ObjectiveType.loan
                                ? "lent".tr()
                                : "",
                        incomeLabel: objectiveType == ObjectiveType.goal
                            ? "savings-goal".tr()
                            : objectiveType == ObjectiveType.loan
                                ? "borrowed".tr()
                                : "",
                        showIcons: objectiveType != ObjectiveType.loan,
                        expenseCustomIcon: objectiveType == ObjectiveType.goal
                            ? null
                            : Icon(
                                getTransactionTypeIcon(
                                    TransactionSpecialType.credit),
                              ),
                        incomeCustomIcon: objectiveType == ObjectiveType.goal
                            ? null
                            : Icon(
                                getTransactionTypeIcon(
                                    TransactionSpecialType.debt),
                              ),
                      ),
                    ),
                  ),
                  if (appStateSettings["longTermLoansDifferenceFeature"] ==
                          true &&
                      (widget.objectiveType == ObjectiveType.loan ||
                          widget.objective?.type == ObjectiveType.loan))
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 7),
                      child: ButtonIcon(
                        onTap: () {
                          setState(() {
                            if (isDifferenceOnlyLoan) {
                              selectedAmount = 0;
                            }
                            isDifferenceOnlyLoan = !isDifferenceOnlyLoan;
                          });
                          determineBottomButton();
                        },
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.hourglass_empty_outlined
                            : Icons.hourglass_empty_rounded,
                        color: isDifferenceOnlyLoan == false
                            ? null
                            : Theme.of(context).colorScheme.tertiaryContainer,
                        iconColor: isDifferenceOnlyLoan == false
                            ? null
                            : Theme.of(context).colorScheme.onTertiaryContainer,
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Row(
              mainAxisSize: MainAxisSize.max,
              children: [
                Tappable(
                  onTap: () {
                    openBottomSheet(
                      context,
                      PopupFramework(
                        title: "select-icon".tr(),
                        child: SelectCategoryImage(
                          setSelectedImage: setSelectedImage,
                          setSelectedEmoji: setSelectedEmoji,
                          selectedImage: selectedImage,
                          setSelectedTitle: (String? titleRecommendation) {},
                        ),
                      ),
                      showScrollbar: true,
                    );
                  },
                  color: Colors.transparent,
                  child: IconPreview(
                    selectedImage: selectedImage,
                    selectedEmoji: selectedEmoji,
                    selectedColor: selectedColor,
                  ),
                ),
                Expanded(
                  child: IntrinsicWidth(
                    child: Padding(
                      padding:
                          const EdgeInsetsDirectional.only(end: 20, bottom: 40),
                      child: TextInput(
                        autoFocus: kIsWeb && getIsFullScreen(context),
                        focusNode: _titleFocusNode,
                        labelText: "name-placeholder".tr(),
                        bubbly: false,
                        onChanged: (text) {
                          setSelectedTitle(text);
                        },
                        padding: EdgeInsetsDirectional.zero,
                        fontSize: getIsFullScreen(context) ? 34 : 27,
                        fontWeight: FontWeight.bold,
                        topContentPadding: 40,
                        initialValue: selectedTitle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              height: 65,
              child: SelectColor(
                horizontalList: true,
                selectedColor: selectedColor,
                setSelectedColor: setSelectedColor,
                previewBuilder: (color) => IconPreview(
                  selectedImage: selectedImage,
                  selectedEmoji: selectedEmoji,
                  selectedColor: color,
                  switcherDuration: Duration.zero,
                  smallPreview: true,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 25,
            ),
          ),
          if (widget.objective != null || isDifferenceOnlyLoan == false)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
                child: OutlinedContainer(
                  child: Padding(
                    padding:
                        const EdgeInsetsDirectional.symmetric(vertical: 8.0),
                    child: Column(
                      children: [
                        widget.objective != null &&
                                objectiveType == ObjectiveType.loan
                            ? TipBox(
                                borderRadius: 0,
                                onTap: () {
                                  pushRoute(
                                    context,
                                    AddTransactionPage(
                                      routesToPopAfterDelete:
                                          RoutesToPopAfterDelete.None,
                                      selectedObjective: widget.objective,
                                      selectedIncome: !selectedIncome,
                                    ),
                                  );
                                },
                                text: selectedIncome
                                    ? "change-loan-amount-tip-lent".tr()
                                    : "change-loan-amount-tip-borrowed".tr(),
                                settingsString: null,
                              )
                            : isDifferenceOnlyLoan
                                ? SizedBox.shrink()
                                : Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment: WrapCrossAlignment.end,
                                    children: [
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                                bottom: 14),
                                        child: AnimatedSizeSwitcher(
                                          child: TextFont(
                                            key: ValueKey(
                                                selectedIncome.toString()),
                                            text: objectiveType ==
                                                    ObjectiveType.loan
                                                ? selectedIncome
                                                    ? "lent".tr()
                                                    : "borrowed".tr()
                                                : "goal".tr() + " ",
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      TappableTextEntry(
                                        title: convertToMoney(
                                          Provider.of<AllWallets>(context),
                                          selectedAmount,
                                          currencyKey: Provider.of<AllWallets>(
                                                  context,
                                                  listen: true)
                                              .indexedByPk[selectedWalletPk]
                                              ?.currency,
                                        ),
                                        placeholder: convertToMoney(
                                          Provider.of<AllWallets>(context),
                                          0,
                                          currencyKey: Provider.of<AllWallets>(
                                                  context,
                                                  listen: true)
                                              .indexedByPk[selectedWalletPk]
                                              ?.currency,
                                        ),
                                        showPlaceHolderWhenTextEquals:
                                            convertToMoney(
                                          Provider.of<AllWallets>(context),
                                          0,
                                          currencyKey: Provider.of<AllWallets>(
                                                  context,
                                                  listen: true)
                                              .indexedByPk[selectedWalletPk]
                                              ?.currency,
                                        ),
                                        onTap: () {
                                          selectAmount(context);
                                        },
                                        fontSize: 32,
                                        fontWeight: FontWeight.bold,
                                        internalPadding:
                                            EdgeInsetsDirectional.symmetric(
                                                vertical: 2, horizontal: 4),
                                        padding:
                                            EdgeInsetsDirectional.symmetric(
                                                vertical: 10, horizontal: 5),
                                      ),
                                    ],
                                  ),
                        if (isDifferenceOnlyLoan != true)
                          HorizontalBreakAbove(
                            child: Center(
                              child: SelectDateRange(
                                padding: EdgeInsetsDirectional.only(bottom: 8),
                                initialStartDate: selectedStartDate,
                                initialEndDate: selectedEndDate,
                                onSelectedStartDate: setSelectedStartDate,
                                onSelectedEndDate: setSelectedEndDate,
                              ),
                            ),
                          ),
                        if (widget.objective != null &&
                            objectiveType == ObjectiveType.loan &&
                            isDifferenceOnlyLoan == false)
                          HorizontalBreakAbove(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.all(5.0),
                              child: Column(
                                children: [
                                  HeaderWithIconAndInfo(
                                    padding:
                                        const EdgeInsetsDirectional.symmetric(
                                            horizontal: 20 - 5.0),
                                    iconData: appStateSettings["outlinedIcons"]
                                        ? Icons.exposure_outlined
                                        : Icons.exposure_rounded,
                                    iconScale: 1,
                                    text: "total-offset".tr(),
                                    infoButton: IconButtonScaled(
                                      iconData:
                                          appStateSettings["outlinedIcons"]
                                              ? Icons.info_outlined
                                              : Icons.info_outline_rounded,
                                      iconSize: 16,
                                      scale: 1.6,
                                      onTap: () {
                                        openPopup(
                                          context,
                                          title: "total-offset".tr(),
                                          description:
                                              "total-offset-description".tr(),
                                          icon:
                                              appStateSettings["outlinedIcons"]
                                                  ? Icons.exposure_outlined
                                                  : Icons.exposure_rounded,
                                          onSubmit: () {
                                            popRoute(context);
                                          },
                                          onSubmitLabel: "ok".tr(),
                                        );
                                      },
                                    ),
                                  ),
                                  TappableTextEntry(
                                    title: convertToMoney(
                                      Provider.of<AllWallets>(context),
                                      selectedAmount,
                                      currencyKey: Provider.of<AllWallets>(
                                              context,
                                              listen: true)
                                          .indexedByPk[selectedWalletPk]
                                          ?.currency,
                                    ),
                                    placeholder: convertToMoney(
                                      Provider.of<AllWallets>(context),
                                      0,
                                      currencyKey: Provider.of<AllWallets>(
                                              context,
                                              listen: true)
                                          .indexedByPk[selectedWalletPk]
                                          ?.currency,
                                    ),
                                    showPlaceHolderWhenTextEquals:
                                        convertToMoney(
                                      Provider.of<AllWallets>(context),
                                      0,
                                      currencyKey: Provider.of<AllWallets>(
                                              context,
                                              listen: true)
                                          .indexedByPk[selectedWalletPk]
                                          ?.currency,
                                    ),
                                    onTap: () {
                                      selectAmount(context, allowZero: true);
                                    },
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                    internalPadding:
                                        EdgeInsetsDirectional.symmetric(
                                            vertical: 2, horizontal: 4),
                                    padding: EdgeInsetsDirectional.symmetric(
                                        vertical: 10, horizontal: 5),
                                  ),
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                        start: 8, end: 8, bottom: 8, top: 2),
                                    child: StreamBuilder<Objective>(
                                      stream: database.getObjective(
                                          widget.objective?.objectivePk ?? "0"),
                                      builder: (context, snapshot) {
                                        if (snapshot.data == null)
                                          return SizedBox.shrink();
                                        Objective objective =
                                            snapshot.data!.copyWith(
                                          income: selectedIncome,
                                          amount: 0,
                                          walletFk: selectedWalletPk,
                                        );
                                        return WatchTotalAndAmountOfObjective(
                                          objective: objective,
                                          builder: (double objectiveAmount,
                                              double totalAmount,
                                              double percentageTowardsGoal) {
                                            double selectedAmountConverted =
                                                selectedAmount *
                                                    amountRatioToPrimaryCurrency(
                                                      Provider.of<AllWallets>(
                                                          context),
                                                      Provider.of<AllWallets>(
                                                              context)
                                                          .indexedByPk[objective
                                                              .walletFk]
                                                          ?.currency,
                                                    );
                                            return TextFont(
                                              text: (selectedIncome
                                                      ? "lent".tr()
                                                      : "borrowed".tr()) +
                                                  " " +
                                                  "total".tr() +
                                                  ": " +
                                                  convertToMoney(
                                                    Provider.of<AllWallets>(
                                                        context),
                                                    selectedAmountConverted,
                                                  ) +
                                                  " + " +
                                                  convertToMoney(
                                                    Provider.of<AllWallets>(
                                                        context),
                                                    objectiveAmount,
                                                  ) +
                                                  " = " +
                                                  convertToMoney(
                                                    Provider.of<AllWallets>(
                                                        context),
                                                    objectiveAmount +
                                                        selectedAmountConverted,
                                                  ),
                                              fontSize: 14.5,
                                              textAlign: TextAlign.center,
                                              textColor: getColor(
                                                  context, "textLight"),
                                              maxLines: 4,
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          SliverToBoxAdapter(child: SizedBox(height: 65)),
          // SliverToBoxAdapter(
          //   child: KeyboardHeightAreaAnimated(),
          // ),
        ],
      ),
    );
  }
}

class SelectObjectiveTypePopup extends StatelessWidget {
  const SelectObjectiveTypePopup({required this.setObjectiveIncome, super.key});
  final Function(bool isIncome) setObjectiveIncome;

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: "select-goal-type".tr(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  alignStart: true,
                  alignBeside: true,
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 20),
                  text: "savings-goal".tr(),
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.savings_outlined
                      : Icons.savings_rounded,
                  onTap: () {
                    setObjectiveIncome(true);
                    popRoute(context);
                  },
                  afterWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListItem(
                        "savings-goal-description-1".tr(),
                      ),
                      ListItem(
                        "savings-goal-description-2".tr(),
                      ),
                      Opacity(
                        opacity: 0.34,
                        child: ListItem(
                          "savings-goal-description-3".tr(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  alignStart: true,
                  alignBeside: true,
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 20),
                  text: "expense-goal".tr(),
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.request_quote_outlined
                      : Icons.request_quote_rounded,
                  onTap: () async {
                    setObjectiveIncome(false);
                    popRoute(context);
                  },
                  afterWidget: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListItem(
                        "expense-goal-description-1".tr(),
                      ),
                      ListItem(
                        "expense-goal-description-2".tr(),
                      ),
                      Opacity(
                        opacity: 0.34,
                        child: ListItem("expense-goal-description-3".tr()),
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

Future<bool> startCreatingInstallment(
    {required BuildContext context, Objective? initialObjective}) async {
  dynamic objective = initialObjective ??
      await selectObjectivePopup(context,
          canSelectNoGoal: false, includeAmount: true, showAddButton: true);
  if (objective is Objective) {
    dynamic result = await openBottomSheet(
      context,
      fullSnap: true,
      InstallmentObjectivePopup(objective: objective),
    );
    if (result == true) return true;
  }
  return false;
}

class InstallmentObjectivePopup extends StatefulWidget {
  const InstallmentObjectivePopup({required this.objective, super.key});
  final Objective objective;

  @override
  State<InstallmentObjectivePopup> createState() =>
      _InstallmentObjectivePopupState();
}

class _InstallmentObjectivePopupState extends State<InstallmentObjectivePopup> {
  bool isNegative = false;
  TimeOfDay? selectedTime = null;
  DateTime? selectedDateTime = null;
  String selectedTitle = "";
  String selectedWalletPk = appStateSettings["selectedWalletPk"];
  TransactionCategory? selectedCategory;
  TransactionCategory? selectedSubCategory;

  int selectedPeriodLength = 1;
  String selectedRecurrence = "Monthly";
  String selectedRecurrenceDisplay = "month";
  BudgetReoccurence selectedRecurrenceEnum = BudgetReoccurence.monthly;

  int? numberOfInstallmentPayments = null;
  double? amountPerInstallmentPayment = null;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () async {
      selectedCategory = (await database.getAllCategories()).firstOrNull;
      setState(() {});
    });
  }

  Future<void> selectAmountPerInstallment(BuildContext context) async {
    openBottomSheet(
      context,
      PopupFramework(
        title: "enter-payment-amount".tr(),
        hasPadding: false,
        underTitleSpace: false,
        child: SelectAmount(
          enableWalletPicker: true,
          hideWalletPickerIfOneCurrency: true,
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
          onlyShowCurrencyIcon: true,
          amountPassed: (amountPerInstallmentPayment ?? 0).toString(),
          setSelectedAmount: (amount, _) {
            setState(() {
              numberOfInstallmentPayments = null;
              amountPerInstallmentPayment = amount == 0 ? null : amount;
            });
          },
          selectedWalletPk: selectedWalletPk,
          setSelectedWalletPk: (walletPk) {
            setState(() {
              selectedWalletPk = walletPk;
            });
          },
          next: () {
            popRoute(context);
          },
          nextLabel: "set-amount".tr(),
        ),
      ),
    );
  }

  Future<void> selectInstallmentLength(BuildContext context) async {
    openBottomSheet(
      context,
      PopupFramework(
        title: "enter-payment-period".tr(),
        child: SelectAmountValue(
          enableDecimal: false,
          amountPassed: (numberOfInstallmentPayments ?? 0).toString(),
          setSelectedAmount: (amount, _) {
            setState(() {
              amountPerInstallmentPayment = null;
              selectedWalletPk = appStateSettings["selectedWalletPk"];
              numberOfInstallmentPayments =
                  amount.toInt() == 0 ? null : amount.toInt();
            });
          },
          next: () async {
            popRoute(context);
          },
          nextLabel: "set-amount".tr(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget editTransferDetails = Column(
      children: [
        TextInput(
          icon: appStateSettings["outlinedIcons"]
              ? Icons.title_outlined
              : Icons.title_rounded,
          autoFocus: false,
          onChanged: (text) async {
            selectedTitle = text;
          },
          initialValue: selectedTitle,
          labelText: "title-placeholder".tr(),
          padding: EdgeInsetsDirectional.only(bottom: 13),
        ),
        DateButton(
          internalPadding: EdgeInsetsDirectional.only(end: 5),
          initialSelectedDate: selectedDateTime ?? DateTime.now(),
          initialSelectedTime: TimeOfDay(
              hour: selectedDateTime?.hour ?? TimeOfDay.now().hour,
              minute: selectedDateTime?.minute ?? TimeOfDay.now().minute),
          setSelectedDate: (date) {
            selectedDateTime = date;
          },
          setSelectedTime: (time) {
            selectedDateTime = (selectedDateTime ?? DateTime.now())
                .copyWith(hour: time.hour, minute: time.minute);
          },
        ),
      ],
    );

    return PopupFramework(
      title: "installment".tr(),
      subtitle: widget.objective.name +
          " (" +
          convertToMoney(
              Provider.of<AllWallets>(context),
              objectiveAmountToPrimaryCurrency(
                      Provider.of<AllWallets>(context), widget.objective) *
                  ((widget.objective.income) ? 1 : -1)) +
          ")",
      underTitleSpace: false,
      hasPadding: false,
      child: Column(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                child: Builder(
                  builder: (context) {
                    List<double> results = getInstallmentPaymentCalculations(
                      allWallets: Provider.of<AllWallets>(context),
                      objective: widget.objective,
                      numberOfInstallmentPayments: numberOfInstallmentPayments,
                      amountPerInstallmentPayment: amountPerInstallmentPayment,
                      amountPerInstallmentPaymentWalletPk: selectedWalletPk,
                    );
                    double numberOfInstallmentPaymentsDisplay = results[0];
                    double amountPerInstallmentPaymentDisplay = results[1];

                    String displayNumberOfInstallmentPaymentsDisplay =
                        numberOfInstallmentPaymentsDisplay == double.infinity
                            ? "0"
                            : removeTrailingZeroes(
                                numberOfInstallmentPaymentsDisplay
                                    .toStringAsFixed(3));
                    String displayAmountPerInstallmentPaymentDisplay =
                        convertToMoney(
                      Provider.of<AllWallets>(context),
                      amountPerInstallmentPaymentDisplay == double.infinity
                          ? 0
                          : amountPerInstallmentPaymentDisplay,
                      currencyKey: Provider.of<AllWallets>(context)
                          .indexedByPk[selectedWalletPk]
                          ?.currency,
                    );
                    return Column(
                      children: [
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TappableTextEntry(
                              title: displayNumberOfInstallmentPaymentsDisplay,
                              placeholder: numberOfInstallmentPayments == null
                                  ? displayNumberOfInstallmentPaymentsDisplay
                                  : "",
                              showPlaceHolderWhenTextEquals:
                                  numberOfInstallmentPayments == null
                                      ? displayNumberOfInstallmentPaymentsDisplay
                                      : "",
                              onTap: () {
                                selectInstallmentLength(context);
                              },
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              internalPadding: EdgeInsetsDirectional.symmetric(
                                  vertical: 4, horizontal: 4),
                              padding: EdgeInsetsDirectional.symmetric(
                                  vertical: 0, horizontal: 3),
                            ),
                            Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 3),
                              child: TextFont(
                                text: numberOfInstallmentPayments == 1
                                    ? "payment-of".tr()
                                    : "payments-of".tr(),
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TappableTextEntry(
                              title: displayAmountPerInstallmentPaymentDisplay,
                              placeholder: amountPerInstallmentPayment == null
                                  ? displayAmountPerInstallmentPaymentDisplay
                                  : "",
                              showPlaceHolderWhenTextEquals:
                                  amountPerInstallmentPayment == null
                                      ? displayAmountPerInstallmentPaymentDisplay
                                      : "",
                              onTap: () {
                                selectAmountPerInstallment(context);
                              },
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              internalPadding: EdgeInsetsDirectional.symmetric(
                                  vertical: 4, horizontal: 4),
                              padding: EdgeInsetsDirectional.symmetric(
                                  vertical: 0, horizontal: 3),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                              vertical: 5),
                          child: TextFont(
                            text: "until-goal-reached".tr().toLowerCase(),
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextFont(
                      text: "repeat-every".tr(),
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TappableTextEntry(
                          title: selectedPeriodLength.toString(),
                          placeholder: "0",
                          showPlaceHolderWhenTextEquals: "0",
                          onTap: () {
                            selectPeriodLength(
                              context: context,
                              selectedPeriodLength: selectedPeriodLength,
                              setSelectedPeriodLength: (period) =>
                                  setSelectedPeriodLength(
                                period: period,
                                selectedRecurrence: selectedRecurrence,
                                setPeriodLength: (selectedPeriodLength,
                                    selectedRecurrenceDisplay) {
                                  this.selectedPeriodLength =
                                      selectedPeriodLength;
                                  this.selectedRecurrenceDisplay =
                                      selectedRecurrenceDisplay;
                                  setState(() {});
                                },
                              ),
                            );
                          },
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          internalPadding: EdgeInsetsDirectional.symmetric(
                              vertical: 4, horizontal: 4),
                          padding: EdgeInsetsDirectional.symmetric(
                              vertical: 0, horizontal: 3),
                        ),
                        TappableTextEntry(
                          title: selectedRecurrenceDisplay
                              .toString()
                              .toLowerCase()
                              .tr()
                              .toLowerCase(),
                          placeholder: "",
                          onTap: () {
                            selectRecurrence(
                              context: context,
                              selectedRecurrence: selectedRecurrence,
                              selectedPeriodLength: selectedPeriodLength,
                              onChanged: (selectedRecurrence,
                                  selectedRecurrenceEnum,
                                  selectedRecurrenceDisplay) {
                                this.selectedRecurrence = selectedRecurrence;
                                this.selectedRecurrenceEnum =
                                    selectedRecurrenceEnum;
                                this.selectedRecurrenceDisplay =
                                    selectedRecurrenceDisplay;
                                setState(() {});
                              },
                            );
                          },
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          internalPadding: EdgeInsetsDirectional.symmetric(
                              vertical: 4, horizontal: 4),
                          padding: EdgeInsetsDirectional.symmetric(
                              vertical: 0, horizontal: 3),
                        ),
                      ],
                    )
                  ],
                ),
              ),
              SizedBox(height: 10),
              HorizontalBreak(
                color: Theme.of(context)
                    .colorScheme
                    .secondaryContainer
                    .withOpacity(0.5),
              ),
              SizedBox(height: 4),
              if (selectedCategory != null)
                SelectCategory(
                  horizontalList: true,
                  listPadding: EdgeInsetsDirectional.symmetric(horizontal: 10),
                  addButton: false,
                  setSelectedCategory: (category) {
                    // Clear the subcategory
                    if (category.categoryPk != selectedCategory?.categoryPk) {
                      setState(() {
                        selectedSubCategory = null;
                      });
                    }

                    setState(() {
                      selectedCategory = category;
                    });
                  },
                  popRoute: false,
                  selectedCategory: selectedCategory,
                ),
              SizedBox(height: 6),
              if (selectedCategory != null)
                SelectSubcategoryChips(
                  setSelectedSubCategory: (category) {
                    if (selectedSubCategory?.categoryPk ==
                        category.categoryPk) {
                      selectedSubCategory = null;
                    } else {
                      selectedSubCategory = category;
                    }
                    setState(
                      () {},
                    );
                  },
                  selectedCategoryPk: selectedCategory!.categoryPk,
                  selectedSubCategoryPk: selectedSubCategory?.categoryPk,
                ),
              SizedBox(height: 9),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                child: editTransferDetails,
              ),
              SizedBox(height: 15),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                child: Button(
                  disabled: selectedCategory == null ||
                      (amountPerInstallmentPayment == null &&
                          numberOfInstallmentPayments == null),
                  onDisabled: () {
                    openSnackbar(
                      SnackbarMessage(
                        title: "cannot-create-installment".tr(),
                        description:
                            "missing-installment-period-and-amount".tr(),
                        icon: appStateSettings["outlinedIcons"]
                            ? Icons.warning_amber_outlined
                            : Icons.warning_amber_rounded,
                      ),
                    );
                  },
                  label: "add-transaction".tr(),
                  width: MediaQuery.sizeOf(context).width,
                  onTap: () async {
                    Transaction transaction = Transaction(
                      transactionPk: "-1",
                      name: selectedTitle,
                      amount: getInstallmentPaymentCalculations(
                        allWallets:
                            Provider.of<AllWallets>(context, listen: false),
                        objective: widget.objective,
                        numberOfInstallmentPayments:
                            numberOfInstallmentPayments,
                        amountPerInstallmentPayment:
                            amountPerInstallmentPayment,
                        amountPerInstallmentPaymentWalletPk: selectedWalletPk,
                      )[1],
                      note: "",
                      categoryFk: selectedCategory?.categoryPk ?? "-1",
                      subCategoryFk: selectedSubCategory?.categoryPk,
                      walletFk: selectedWalletPk,
                      dateCreated: selectedDateTime ?? DateTime.now(),
                      income: widget.objective.income,
                      paid: false,
                      skipPaid: false,
                      createdAnotherFutureTransaction: false,
                      type: TransactionSpecialType.repetitive,
                      periodLength: selectedPeriodLength,
                      reoccurrence: selectedRecurrenceEnum,
                      objectiveFk: widget.objective.objectivePk,
                    );
                    await database.createOrUpdateTransaction(transaction,
                        insert: true);
                    maybePopRoute(context, true);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

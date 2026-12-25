import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/editAssociatedTitlesPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/premiumPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/sharedBudgetSettings.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart';
import 'package:budget/struct/uploadAttachment.dart';
import 'package:budget/widgets/accountAndBackup.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/v2_core/ai/ai_receipt_scanner.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:budget/v2_features/stocks/sheets/add_stock_trade_sheet.dart';
import 'package:flutter/scheduler.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/incomeExpenseTabSelector.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/sliverStickyLabelDivider.dart';
import 'package:budget/widgets/timeDigits.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_core/widgets/vapour_dissolve.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/selectCategory.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/selectChips.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/transactionEntry/transactionEntryTypeButton.dart';
import 'package:budget/widgets/transactionEntry/transactionLabel.dart';
import 'package:budget/widgets/util/contextMenu.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:budget/colors.dart';
import 'package:flutter/services.dart' hide TextInput;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:budget/widgets/util/showTimePicker.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/iconButtonScaled.dart';
import 'package:budget/struct/linkHighlighter.dart';
import 'package:budget/widgets/listItem.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tappableTextEntry.dart';

//TODO
//only show the tags that correspond to selected category
//put recent used tags at the top? when no category selected

dynamic transactionTypeDisplayToEnum = {
  "Default": null,
  "Upcoming": TransactionSpecialType.upcoming,
  "Subscription": TransactionSpecialType.subscription,
  "Repetitive": TransactionSpecialType.repetitive,
  "Borrowed": TransactionSpecialType.debt,
  "Lent": TransactionSpecialType.credit,
  null: "Default",
  TransactionSpecialType.upcoming: "Upcoming",
  TransactionSpecialType.subscription: "Subscription",
  TransactionSpecialType.repetitive: "Repetitive",
  TransactionSpecialType.debt: "Borrowed",
  TransactionSpecialType.credit: "Lent",
};

class AddTransactionPage extends StatefulWidget {
  AddTransactionPage({
    Key? key,
    this.transaction,
    this.selectedBudget,
    this.selectedType,
    this.selectedObjective,
    this.selectedIncome,
    this.useCategorySelectedIncome = false,
    this.selectedAmount,
    this.selectedTitle,
    this.selectedCategory,
    this.selectedSubCategory,
    this.selectedWallet,
    this.selectedDate,
    this.selectedNotes,
    this.startInitialAddTransactionSequence = true,
    this.transferBalancePopup = false,
    this.openOcrOnLaunch = false,
    required this.routesToPopAfterDelete,
  }) : super(key: key);

  //When a transaction is passed in, we are editing that transaction
  final Transaction? transaction;
  final Budget? selectedBudget;
  final TransactionSpecialType? selectedType;
  final Objective? selectedObjective;
  final RoutesToPopAfterDelete routesToPopAfterDelete;
  final bool? selectedIncome;
  final bool useCategorySelectedIncome;
  final double? selectedAmount;
  final String? selectedTitle;
  final TransactionCategory? selectedCategory;
  final TransactionCategory? selectedSubCategory;
  final TransactionWallet? selectedWallet;
  final DateTime? selectedDate;
  final String? selectedNotes;
  final bool startInitialAddTransactionSequence;
  final bool transferBalancePopup;
  final bool openOcrOnLaunch;

  @override
  _AddTransactionPageState createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage>
    with SingleTickerProviderStateMixin {
  final GlobalKey _pageVapourKey = GlobalKey();
  TransactionCategory? selectedCategory;
  TransactionCategory? selectedSubCategory;
  double? selectedAmount;
  String? selectedAmountCalculation;
  String? selectedTitle;
  String? selectedBrandId;
  TransactionSpecialType? selectedType = null;
  DateTime selectedDate = DateTime.now();
  DateTime? selectedEndDate = null;
  int selectedPeriodLength = 1;
  String selectedRecurrence = "Monthly";
  String selectedRecurrenceDisplay = "month";
  BudgetReoccurence selectedRecurrenceEnum = BudgetReoccurence.monthly;
  bool selectedIncome = false;
  bool initiallySettingSelectedIncome = false;
  String? selectedPayer;
  String? selectedObjectivePk;
  String? selectedObjectiveLoanPk;
  String? selectedBudgetPk;
  Budget? selectedBudget;
  bool selectedPaid = true;
  bool selectedBudgetIsShared = false;
  String selectedWalletPk = appStateSettings["selectedWalletPk"];
  bool notesInputFocused = false;
  bool showMoreOptions = false;
  List<String> selectedExcludedBudgetPks = [];
  late bool isAddedToLoanObjective =
      widget.selectedObjective?.type == ObjectiveType.loan ||
          widget.transaction?.objectiveLoanFk != null;
  // bool isSettingUpBalanceTransfer = false;

  String? textAddTransaction = "addtx.save-transaction".tr();

  bool _hasActiveAdvancedOptions() {
    return selectedType != null ||
        selectedObjectivePk != null ||
        selectedObjectiveLoanPk != null ||
        selectedBudgetPk != null ||
        selectedExcludedBudgetPks.isNotEmpty ||
        (widget.transaction != null &&
            widget.transaction!.paid == false &&
            selectedType == null);
  }

  Future<void> selectEndDate(BuildContext context) async {
    final DateTime? picked =
        await showCustomDatePicker(context, selectedEndDate ?? DateTime.now());
    if (picked != null) setSelectedEndDate(picked);
  }

  setSelectedEndDate(DateTime? date) {
    if (date != selectedEndDate) {
      setState(() {
        selectedEndDate = date;
      });
    }
  }

  void clearSelectedCategory() {
    setState(() {
      selectedCategory = null;
      selectedSubCategory = null;
    });
  }

  void setSelectedCategory(TransactionCategory category,
      {bool setIncome = true}) {
    if (isAddedToLoanObjective == false &&
        setIncome &&
        category.categoryPk != "0" &&
        selectedType != TransactionSpecialType.credit &&
        selectedType != TransactionSpecialType.debt) {
      setSelectedIncome(category.income);
    }
    setState(() {
      if (selectedCategory != category) selectedSubCategory = null;
      selectedCategory = category;
    });
    return;
  }

  void setSelectedSubCategory(TransactionCategory? category, {toggle = false}) {
    setState(() {
      if (category == null) {
        selectedSubCategory = null;
      } else if (selectedSubCategory?.categoryPk == category.categoryPk &&
          toggle) {
        selectedSubCategory = null;
      } else {
        selectedSubCategory = category;
      }
    });
    return;
  }

  void setSelectedAmount(double amount, String amountCalculation) {
    if (amount == double.infinity ||
        amount == double.negativeInfinity ||
        amount.isNaN) {
      return;
    }
    if (amount == selectedAmount) {
      selectedAmountCalculation = amountCalculation;
    } else {
      setState(() {
        selectedAmount = amount;
        selectedAmountCalculation = amountCalculation;
      });
    }
    return;
  }

  void setSelectedTitle(String title, {bool setInput = true}) {
    if (setInput) setTextInput(_titleInputController, title);
    selectedTitle = title.trim();
    return;
  }

  void setSelectedTitleController(String title, {bool setInput = true}) {
    if (setInput) setTextInput(_titleInputController, title);
    selectedTitle = title;
    return;
  }

  void setSelectedNoteController(String note, {bool setInput = true}) {
    if (setInput) setTextInput(_noteInputController, note);
    return;
  }

  void setSelectedType(String type) {
    setState(() {
      selectedType = transactionTypeDisplayToEnum[type];
      if (selectedType == TransactionSpecialType.credit) {
        selectedIncome = false;
      } else if (selectedType == TransactionSpecialType.debt) {
        selectedIncome = true;
      }

      if (widget.transaction != null &&
          selectedType == null &&
          widget.transaction?.type == null &&
          widget.transaction?.paid == false) {
        selectedPaid = false;
      } else if (widget.transaction != null && selectedType != null) {
        selectedPaid = widget.transaction!.paid;
      } else if (selectedType == null) {
        selectedPaid = true;
      } else {
        selectedPaid = false;
      }

      if ((widget.transaction?.type != TransactionSpecialType.credit &&
              selectedType == TransactionSpecialType.credit) ||
          (widget.transaction?.type != TransactionSpecialType.debt &&
              selectedType == TransactionSpecialType.debt)) {
        selectedPaid = true;
      }
      if ((widget.transaction?.type != TransactionSpecialType.subscription &&
              selectedType == TransactionSpecialType.subscription) ||
          (widget.transaction?.type != TransactionSpecialType.repetitive &&
              selectedType == TransactionSpecialType.repetitive) ||
          (widget.transaction?.type != TransactionSpecialType.upcoming &&
              selectedType == TransactionSpecialType.upcoming)) {
        selectedPaid = false;
      }
    });
    return;
  }

  void setSelectedPayer(String payer) {
    setState(() {
      selectedPayer = payer;
    });
    return;
  }

  void setSelectedBudgetPk(Budget? selectedBudgetPassed,
      {bool isSharedBudget = false}) {
    setState(() {
      selectedBudgetPk =
          selectedBudgetPassed == null ? null : selectedBudgetPassed.budgetPk;
      selectedBudget = selectedBudgetPassed;
      selectedBudgetIsShared = isSharedBudget;
      if (selectedBudgetPk != null && selectedPayer == null)
        selectedPayer = appStateSettings["currentUserEmail"] ?? "";
      if (isSharedBudget == false || selectedBudgetPassed?.sharedKey == null) {
        selectedPayer = null;
      }
    });
    return;
  }

  void setSelectedExcludedBudgetPks(List<String>? budgetPks) {
    setState(() {
      selectedExcludedBudgetPks = budgetPks ?? [];
    });
    return;
  }

  void setSelectedObjectivePk(String? selectedObjectivePkPassed) {
    setState(() {
      selectedObjectivePk = selectedObjectivePkPassed;
      setSelectedLoanObjectivePk(null);
    });
    return;
  }

  void setSelectedLoanObjectivePk(String? selectedLoanObjectivePkPassed) {
    setState(() {
      selectedObjectiveLoanPk = selectedLoanObjectivePkPassed;
      if (selectedLoanObjectivePkPassed == null) {
        isAddedToLoanObjective = false;
      } else {
        isAddedToLoanObjective = true;
        selectedObjectivePk = null;
        if (selectedType == TransactionSpecialType.credit ||
            selectedType == TransactionSpecialType.debt)
          setSelectedType("Default");
      }
    });
    return;
  }

  TransactionWallet? getSelectedWallet({required bool listen}) {
    return Provider.of<AllWallets>(context, listen: listen)
        .indexedByPk[selectedWalletPk];
  }

  void setSelectedIncome(bool value, {bool initiallySetting = false}) {
    setState(() {
      selectedIncome = value;
      initiallySettingSelectedIncome = initiallySetting;

      // Flip credit/debt selection if income/expense changed
      if (selectedType == TransactionSpecialType.credit &&
          selectedIncome == true) {
        setSelectedType("Borrowed");
      } else if (selectedType == TransactionSpecialType.debt &&
          selectedIncome == false) {
        setSelectedType("Lent");
      }
    });
  }

  void setSelectedWalletPk(String selectedWalletPkPassed) {
    setState(() {
      selectedWalletPk = selectedWalletPkPassed;
    });
  }

  Future<Transaction> addDefaultMissingValues(Transaction transaction) async {
    bool getSelectedPaid = selectedPaid;
    try {
      if ((widget.transaction?.budgetFksExclude?.length ?? 0) > 0) {
        getSelectedPaid = (await database
                .getTransactionFromPk(widget.transaction!.transactionPk))
            .paid;
      }
    } catch (e) {}

    return transaction.copyWith(
      reoccurrence:
          Value(transaction.reoccurrence ?? BudgetReoccurence.monthly),
      periodLength: Value(transaction.periodLength ?? 1),
      paid: getSelectedPaid,
    );
  }

  bool lockAddTransaction = false;
  Future<bool> addTransaction() async {
    if (lockAddTransaction) return false;
    lockAddTransaction = true;

    bool result = await addTransactionLocked();
    //Wait for the UI frame to finish updating to allow smooth animation afterwards
    await SchedulerBinding.instance.endOfFrame;

    lockAddTransaction = false;
    savingHapticFeedback();
    return result;
  }

  Future<bool> addTransactionLocked() async {
    if (appStateSettings["canShowTransactionActionButtonTip"] == true &&
        selectedType != null) {
      await openBottomSheet(
        context,
        fullSnap: true,
        PopupFramework(
          title: "transaction-type".tr(),
          child: Column(
            children: [
              SelectTransactionTypePopup(
                setTransactionType: (type) {},
                selectedTransactionType: null,
                onlyShowOneTransactionType: selectedType,
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 12),
                child: Row(
                  children: [
                    Flexible(
                      child: Button(
                        color: Theme.of(context).colorScheme.tertiaryContainer,
                        textColor:
                            Theme.of(context).colorScheme.onTertiaryContainer,
                        label: "do-not-show-again".tr(),
                        onTap: () {
                          updateSettings(
                              "canShowTransactionActionButtonTip", false,
                              updateGlobalState: false);
                          popRoute(context);
                        },
                        expandedLayout: true,
                      ),
                    ),
                    SizedBox(width: 10),
                    Flexible(
                      child: Button(
                        label: "ok".tr(),
                        onTap: () {
                          popRoute(context);
                        },
                        expandedLayout: true,
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
      );
    }
    try {
      print("Added transaction");
      if (selectedTitle != null &&
          selectedCategory != null &&
          selectedTitle != "") {
        // if (selectedSubCategory != null) {
        //   await addAssociatedTitles(selectedTitle!, selectedSubCategory!);
        // } else {
        //   await addAssociatedTitles(selectedTitle!, selectedCategory!);
        // }
        await addAssociatedTitles(selectedTitle!, selectedCategory!);
      }

      Transaction createdTransaction = await createTransaction();

      if (widget.transaction != null) {
        // Only ask if changes were made that will affect other balance correction
        // set in the logic of updateCloselyRelatedBalanceTransfer

        // If these fields are touched they will not trigger the popup
        if ((await addDefaultMissingValues(widget.transaction!)).copyWith(
              dateTimeModified: Value(null),
              walletFk: "",
              name: "",
              note: "",
              income: false,
              amount: widget.transaction!.amount.abs(),
              objectiveFk: Value(null),
              objectiveLoanFk: Value(null),
            ) !=
            createdTransaction.copyWith(
              dateTimeModified: Value(null),
              walletFk: "",
              name: "",
              note: "",
              income: false,
              amount: createdTransaction.amount.abs(),
              objectiveFk: Value(null),
              objectiveLoanFk: Value(null),
            )) {
          Transaction? closelyRelatedTransferCorrectionTransaction =
              await database.getCloselyRelatedBalanceCorrectionTransaction(
                  widget.transaction!);

          if (closelyRelatedTransferCorrectionTransaction != null) {
            await openPopup(
              context,
              title: "update-both-transfers-question".tr(),
              description: "update-both-transfers-question-description".tr(),
              descriptionWidget: IgnorePointer(
                child: Column(
                  children: [
                    HorizontalBreak(
                        padding:
                            EdgeInsetsDirectional.only(top: 15, bottom: 10)),
                    TransactionEntry(
                      useHorizontalPaddingConstrained: false,
                      openPage: Container(),
                      transaction: createTransaction(),
                      containerColor: Theme.of(context)
                          .colorScheme
                          .secondaryContainer
                          .withOpacity(0.4),
                      customPadding: EdgeInsetsDirectional.zero,
                    ),
                    SizedBox(height: 5),
                    TransactionEntry(
                      useHorizontalPaddingConstrained: false,
                      openPage: Container(),
                      transaction: closelyRelatedTransferCorrectionTransaction,
                      containerColor: Colors.transparent,
                      customPadding: EdgeInsetsDirectional.zero,
                    ),
                  ],
                ),
              ),
              onCancel: () {
                popRoute(context);
              },
              onCancelLabel: "only-current".tr(),
              onSubmit: () async {
                AllWallets allWallets =
                    Provider.of<AllWallets>(context, listen: false);
                await database.updateCloselyRelatedBalanceTransfer(
                  allWallets,
                  createdTransaction,
                  closelyRelatedTransferCorrectionTransaction,
                );
                popRoute(context);
              },
              onSubmitLabel: "update-both".tr(),
            );
          }
        }
      }

      final int? rowId = await database.createOrUpdateTransaction(
        insert: widget.transaction == null,
        createdTransaction,
        originalTransaction: widget.transaction,
      );

      if (rowId != null) {
        final Transaction transactionJustAdded =
            await database.getTransactionFromRowId(rowId);
        print("Transaction just added:");
        print(transactionJustAdded);

        // Do the flash animation only if the date was changed
        if (transactionJustAdded.dateCreated !=
            widget.transaction?.dateCreated) {
          flashTransaction(transactionJustAdded.transactionPk);

          // If a new transaction with an added date of 5 minutes of less before, flash only a bit
          if (widget.transaction == null &&
              transactionJustAdded.dateCreated.isAfter(
                DateTime.now().subtract(
                  Duration(minutes: 5),
                ),
              )) {
            flashTransaction(transactionJustAdded.transactionPk, flashCount: 2);
          } else {
            flashTransaction(transactionJustAdded.transactionPk);
          }
        }
      }

      if ([
        TransactionSpecialType.repetitive,
        TransactionSpecialType.subscription,
        TransactionSpecialType.upcoming
      ].contains(createdTransaction.type)) {
        setUpcomingNotifications(context);
      }

      // recentlyAddedTransactionID.value =

      if (widget.transaction == null &&
          appStateSettings["purchaseID"] == null) {
        updateSettings("premiumPopupAddTransactionCount",
            (appStateSettings["premiumPopupAddTransactionCount"] ?? 0) + 1,
            updateGlobalState: false);
      }

      if (mounted) {
        showDistortionWaveOverlay(
          context,
          type: DistortionWaveType.vertical,
          palette: selectedIncome
              ? DistortionWavePalette.green
              : DistortionWavePalette.colorful,
          waveStyle: DistortionWaveStyle.subtle,
        );
      }

      return true;
    } catch (e) {
      HapticService.instance.play(Haptic.error);
      if (e.toString() == "category-no-longer-exists") {
        openSnackbar(SnackbarMessage(
          title: "cannot-create-transaction".tr(),
          description: "category-no-longer-exists".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_amber_outlined
              : Icons.warning_amber_rounded,
        ));
        clearSelectedCategory();
      } else {
        openSnackbar(SnackbarMessage(
          title: "cannot-create-transaction".tr(),
          description: e.toString(),
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_amber_outlined
              : Icons.warning_amber_rounded,
        ));
      }
      return false;
    }
  }

  Transaction createTransaction({bool removeShared = false}) {
    bool? createdAnotherFutureTransaction = widget.transaction != null
        ? widget.transaction!.createdAnotherFutureTransaction
        : (selectedType == TransactionSpecialType.subscription ||
                selectedType == TransactionSpecialType.repetitive
            ? false
            : null);
    bool paid = widget.transaction != null
        ? widget.transaction!.paid
        : selectedType == null;
    bool skipPaid = widget.transaction != null
        ? widget.transaction!.skipPaid
        : selectedType == null;

    if (selectedType != null &&
        widget.transaction != null &&
        widget.transaction!.type != selectedType) {
      createdAnotherFutureTransaction = false;

      if ([TransactionSpecialType.credit, TransactionSpecialType.debt]
          .contains(selectedType)) {
        paid = true;
        skipPaid = false;
      } else {
        paid = false;
        skipPaid = false;
      }
    }

    Transaction createdTransaction = Transaction(
      transactionPk:
          widget.transaction != null ? widget.transaction!.transactionPk : "-1",
      pairedTransactionFk: widget.transaction?.pairedTransactionFk,
      name: (selectedTitle ?? "").trim(),
      amount: (selectedIncome || selectedAmount == 0 //Prevent negative 0
          ? (selectedAmount ?? 0).abs()
          : (selectedAmount ?? 0).abs() * -1),
      note: BrandTagCodec.encodeNoteWithBrand(
        _noteInputController.text,
        selectedBrandId,
      ),
      categoryFk: selectedCategory?.categoryPk ?? "-1",
      subCategoryFk: selectedSubCategory?.categoryPk,
      dateCreated: selectedDate,
      endDate: selectedEndDate,
      dateTimeModified: null,
      income: selectedIncome,
      walletFk: selectedWalletPk,
      paid: selectedPaid,
      skipPaid: skipPaid,
      type: selectedType,
      reoccurrence: selectedRecurrenceEnum,
      periodLength: selectedPeriodLength <= 0 && selectedType != null
          ? 1
          : selectedPeriodLength,
      methodAdded:
          widget.transaction != null ? widget.transaction!.methodAdded : null,
      createdAnotherFutureTransaction: createdAnotherFutureTransaction,
      sharedKey: removeShared == false && widget.transaction != null
          ? widget.transaction!.sharedKey
          : null,
      sharedOldKey:
          widget.transaction != null ? widget.transaction!.sharedOldKey : null,
      transactionOwnerEmail: selectedPayer,
      transactionOriginalOwnerEmail:
          removeShared == false && widget.transaction != null
              ? widget.transaction!.transactionOriginalOwnerEmail
              : null,
      sharedStatus: removeShared == false && widget.transaction != null
          ? widget.transaction!.sharedStatus
          : null,
      sharedDateUpdated: removeShared == false && widget.transaction != null
          ? widget.transaction!.sharedDateUpdated
          : null,
      sharedReferenceBudgetPk: selectedBudgetPk,
      upcomingTransactionNotification: widget.transaction != null
          ? widget.transaction!.upcomingTransactionNotification
          : null,
      originalDateDue: widget.transaction != null
          ? widget.transaction!.originalDateDue
          : null,
      objectiveFk: selectedObjectivePk,
      objectiveLoanFk: selectedObjectiveLoanPk,
      budgetFksExclude:
          selectedExcludedBudgetPks.isEmpty ? null : selectedExcludedBudgetPks,
    );

    return createdTransaction;
  }

  Transaction? transactionInitial;

  // If a change was made, show the discard changes popup
  // When creating a new entry only
  void showDiscardChangesPopupIfNotEditing() {
    Transaction transactionCreated = createTransaction();
    if (transactionCreated != transactionInitial &&
        widget.transaction == null) {
      discardChangesPopup(context, forceShow: true);
    } else {
      popRoute(context);
    }
  }

  late TextEditingController _titleInputController;
  late TextEditingController _noteInputController;

  @override
  void dispose() {
    _titleInputController.dispose();
    _noteInputController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.transaction != null) {
      //We are editing a transaction
      //Fill in the information from the passed in transaction
      _titleInputController =
          new TextEditingController(text: widget.transaction!.name);
      selectedBrandId =
          BrandTagCodec.extractBrandIdFromNote(widget.transaction!.note);
      _noteInputController = new LinkHighlighter(
        initialText:
            BrandTagCodec.stripBrandTagFromNote(widget.transaction!.note),
      );
      selectedTitle = widget.transaction!.name;
      selectedDate = widget.transaction!.dateCreated;
      selectedEndDate = widget.transaction!.endDate;
      selectedWalletPk = widget.transaction!.walletFk;
      selectedAmount = widget.transaction!.amount.abs();
      selectedType = widget.transaction!.type;
      selectedPeriodLength = widget.transaction!.periodLength ?? 1;
      selectedRecurrenceEnum =
          widget.transaction!.reoccurrence ?? BudgetReoccurence.monthly;
      selectedRecurrence = enumRecurrence[selectedRecurrenceEnum];
      if (selectedPeriodLength == 1) {
        selectedRecurrenceDisplay = nameRecurrence[selectedRecurrence];
      } else {
        selectedRecurrenceDisplay = namesRecurrence[selectedRecurrence];
      }
      selectedPaid = widget.transaction!.paid;
      selectedIncome = widget.transaction!.income;
      selectedPayer = widget.transaction!.transactionOwnerEmail;
      selectedBudgetPk = widget.transaction!.sharedReferenceBudgetPk;
      selectedObjectivePk = widget.transaction!.objectiveFk;
      selectedObjectiveLoanPk = widget.transaction!.objectiveLoanFk;
      selectedExcludedBudgetPks = widget.transaction!.budgetFksExclude ?? [];
      // var amountString = widget.transaction!.amount.toStringAsFixed(2);
      // if (amountString.substring(amountString.length - 2) == "00") {
      //   selectedAmountCalculation =
      //       amountString.substring(0, amountString.length - 3);
      // } else {
      //   selectedAmountCalculation = amountString;
      // }
      textAddTransaction = "addtx.save-changes".tr();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        updateInitial();
      });
    } else {
      if (widget.selectedType != null) {
        setSelectedType(transactionTypeDisplayToEnum[widget.selectedType]);
      }

      _titleInputController = new TextEditingController();
      _noteInputController = new LinkHighlighter();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _runAfterRouteTransition(() async {
          if (!mounted) return;
          if (widget.transferBalancePopup) {
            openTransferBalancePopup();
            return;
          }
          if (widget.openOcrOnLaunch) {
            _scanReceiptAndPrefill();
            return;
          }
          await premiumPopupAddTransaction(context);
          if (!mounted) return;
          if (widget.startInitialAddTransactionSequence == false) return;
          if (appStateSettings["askForTransactionTitle"]) {
            openBottomSheet(
              context,
              // Only allow full snap when entering a title
              popupWithKeyboard: true,
              SelectTitle(
                selectedTitle: selectedTitle,
                selectedBrandId: selectedBrandId,
                onBrandChanged: (brandId) {
                  setState(() {
                    selectedBrandId = brandId;
                  });
                },
                setSelectedNote: setSelectedNoteController,
                setSelectedTitle: setSelectedTitleController,
                setSelectedCategory: setSelectedCategory,
                setSelectedSubCategory: setSelectedSubCategory,
                next: () {
                  afterSetTitle();
                },
                noteInputController: _noteInputController,
                setSelectedNoteController: setSelectedNoteController,
                setSelectedDateTime: (DateTime date) {
                  setState(() {
                    selectedDate = date;
                  });
                },
                selectedDate: widget.selectedDate,
              ),
            );
          } else {
            afterSetTitle();
          }
        });
      });
    }
    if (widget.selectedBudget != null) {
      selectedBudget = widget.selectedBudget;
      selectedBudgetPk = widget.selectedBudget!.budgetPk;
      selectedPayer = appStateSettings["currentUserEmail"];
      selectedBudgetIsShared = widget.selectedBudget!.sharedKey != null;
    }
    if (widget.selectedObjective != null) {
      if (widget.selectedObjective?.type == ObjectiveType.loan) {
        selectedObjectiveLoanPk = widget.selectedObjective!.objectivePk;
      } else {
        selectedObjectivePk = widget.selectedObjective!.objectivePk;
      }
    }
    if (widget.selectedAmount != null) {
      selectedAmount = (widget.selectedAmount ?? 0).abs();
      selectedIncome = (widget.selectedAmount ?? -1).isNegative == false;
    }
    if (widget.selectedCategory != null) {
      selectedCategory = widget.selectedCategory;
      if (widget.useCategorySelectedIncome)
        selectedIncome = selectedCategory?.income ?? selectedIncome;
    }
    if (widget.selectedSubCategory != null) {
      selectedSubCategory = widget.selectedSubCategory;
    }
    if (widget.selectedTitle != null) {
      selectedTitle = widget.selectedTitle;
      Future.delayed(Duration.zero, () {
        setSelectedTitle(widget.selectedTitle ?? "");
      });
    }
    if (widget.selectedIncome != null) {
      selectedIncome = widget.selectedIncome!;
    }
    if (widget.selectedWallet != null) {
      selectedWalletPk = widget.selectedWallet!.walletPk;
    }
    if (widget.selectedDate != null) {
      selectedDate = widget.selectedDate!;
    }
    if (widget.selectedNotes != null) {
      setSelectedNoteController(widget.selectedNotes ?? "");
    }
    if (widget.transaction == null) {
      Future.delayed(Duration.zero, () {
        transactionInitial = createTransaction();
      });
    }

    if (_hasActiveAdvancedOptions()) {
      showMoreOptions = true;
    }
  }

  /// Defers heavy post-launch overlays (e.g. SelectTitle bottom sheet + keyboard)
  /// until the incoming page route transition finishes so the slide animation
  /// stays locked at 60/120fps without frame contention.
  void _runAfterRouteTransition(VoidCallback action) {
    final Animation<double>? routeAnim = ModalRoute.of(context)?.animation;
    if (routeAnim == null || routeAnim.status == AnimationStatus.completed) {
      action();
      return;
    }
    void listener(AnimationStatus status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        routeAnim.removeStatusListener(listener);
        if (mounted && status == AnimationStatus.completed) {
          action();
        }
      }
    }
    routeAnim.addStatusListener(listener);
  }

  updateInitial() async {
    if (widget.transaction != null) {
      TransactionCategory? getSelectedCategory =
          await database.getCategoryInstance(widget.transaction!.categoryFk);

      TransactionCategory? getSelectedSubCategory =
          widget.transaction!.subCategoryFk == null
              ? null
              : await database.getCategoryInstanceOrNull(
                  widget.transaction!.subCategoryFk!);
      Budget? getBudget;
      try {
        getBudget = await database.getBudgetInstance(
            widget.transaction!.sharedReferenceBudgetPk ?? "-1");
      } catch (e) {}

      // Fix the default value when a transaction is opened but excluded from a budget
      bool getSelectedPaid = selectedPaid;
      try {
        if ((widget.transaction?.budgetFksExclude?.length ?? 0) > 0) {
          getSelectedPaid = (await database
                  .getTransactionFromPk(widget.transaction!.transactionPk))
              .paid;
        }
      } catch (e) {}

      if (!mounted) return;
      setState(() {
        selectedPaid = getSelectedPaid;
        selectedCategory = getSelectedCategory;
        selectedSubCategory = getSelectedSubCategory;
        selectedBudget = getBudget;
        selectedBudgetIsShared =
            getBudget == null ? false : getBudget.sharedKey != null;
        if (_hasActiveAdvancedOptions()) {
          showMoreOptions = true;
        }
      });
    }
  }

  Future afterSetTitle() async {
    MainAndSubcategory mainAndSubcategory = await selectCategorySequence(
      context,
      selectedCategory: selectedCategory,
      setSelectedCategory: (TransactionCategory category) {
        setSelectedCategory(category,
            setIncome: initiallySettingSelectedIncome == false);
      },
      selectedSubCategory: selectedSubCategory,
      setSelectedSubCategory: setSelectedSubCategory,
      setSelectedIncome: (value) {
        setSelectedIncome(value == true, initiallySetting: value != null);
      },
      skipIfSet: true,
      selectedIncomeInitial: null,
      extraWidgetAfter: Column(
        children: [
          SelectAddedBudget(
            setSelectedBudget: setSelectedBudgetPk,
            selectedBudgetPk: selectedBudgetPk,
            extraHorizontalPadding: 13,
            wrapped: false,
          ),
          SelectObjective(
            setSelectedObjective: setSelectedObjectivePk,
            selectedObjectivePk: selectedObjectivePk,
            extraHorizontalPadding: 13,
            wrapped: false,
            objectiveType: ObjectiveType.goal,
          ),
        ],
      ),
    );

    if (mainAndSubcategory.main != null &&
        mainAndSubcategory.ignoredSubcategorySelection == false) {
      selectAmountPopup(
        next: () async {
          await addTransaction();
          popRoute(context);
          popRoute(context);
        },
        nextLabel: textAddTransaction,
      );
    }
  }

  selectAmountPopup({VoidCallback? next, String? nextLabel}) async {
    await openBottomSheet(
      context,
      fullSnap: true,
      PopupFramework(
        title: "enter-amount".tr(),
        hasPadding: false,
        underTitleSpace: false,
        child: SelectAmount(
          enableWalletPicker: true,
          selectedWalletPk: selectedWalletPk,
          setSelectedWalletPk: setSelectedWalletPk,
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
          walletPkForCurrency: selectedWalletPk,
          // onlyShowCurrencyIcon:
          //     appStateSettings[
          //             "selectedWalletPk"] ==
          //         selectedWalletPk,
          onlyShowCurrencyIcon: true,
          amountPassed: (selectedAmount ?? "0").toString(),
          setSelectedAmount: setSelectedAmount,
          next: next ??
              () async {
                popRoute(context);
              },
          nextLabel: nextLabel ?? "set-amount".tr(),
        ),
      ),
    );
  }

  // void initializeBalanceTransfer() async {
  //   if (isSettingUpBalanceTransfer == false) {
  //     isSettingUpBalanceTransfer = true;
  //     TransactionCategory balanceCorrectionCategory =
  //         await initializeBalanceCorrectionCategory();
  //     setSelectedCategory(balanceCorrectionCategory);
  //     setSelectedWalletPk(appStateSettings["selectedWalletPk"]);
  //     setState(() {});
  //   }
  // }

  // void resetInitializeBalanceTransfer() {
  //   if (isSettingUpBalanceTransfer == true) {
  //     print("RESET");
  //     clearSelectedCategory();
  //     setState(() {
  //       isSettingUpBalanceTransfer = false;
  //     });
  //   }
  // }

  Future openTransferBalancePopup() async {
    bool? initialIsNegative;
    if (selectedObjectiveLoanPk != null) {
      initialIsNegative = selectedIncome;
    }
    dynamic result = await openBottomSheet(
      context,
      fullSnap: true,
      TransferBalancePopup(
        allowEditWallet: true,
        wallet: Provider.of<AllWallets>(context, listen: false)
            .indexedByPk[appStateSettings["selectedWalletPk"]]!,
        showAllEditDetails: true,
        initialAmount: selectedAmount,
        initialDate: selectedDate,
        initialTitle: selectedTitle,
        initialObjectiveLoanPk: selectedObjectiveLoanPk,
        initialIsNegative: initialIsNegative,
      ),
    );
    if (result == true) {
      popRoute(context);
    }
  }

  void openSelectSpecialTransactionTypeInfo() {
    openBottomSheet(
      context,
      fullSnap: false,
      PopupFramework(
        title: "select-transaction-type".tr(),
        child: SelectTransactionTypePopup(
          setTransactionType: (type) {
            setSelectedType(
              transactionTypeDisplayToEnum[type],
            );
          },
          selectedTransactionType: selectedType,
          transactionTypesToShow:
              getTransactionSpecialTypesToShowGivenInitialTypeWhenAddingTransaction(
            widget.selectedType,
            isAddedToLoanObjective,
          ),
        ),
      ),
    );
  }

  Future<void> _scanReceiptAndPrefill() async {
    final outcome = await OcrScannerPage.open(
      context,
      returnParsedOnly: true,
      prefs: sharedPreferences,
    );
    if (outcome == null || !mounted) return;

    final res = outcome.scanResult;
    if (res.documentKind == ReceiptDocumentKind.stockTradeOrder &&
        res.stockOrder != null) {
      await showAddStockTradeSheet(
        context,
        prefillOrder: res.stockOrder!,
      );
      return;
    }
    final parsed = res.parsed;
    final isIncome = res.direction == 'income';

    if (parsed.amountMinor != null && parsed.amountMinor! > 0) {
      setSelectedAmount(
        parsed.amountMinor!.toDouble(),
        parsed.amountMinor!.toString(),
      );
      setSelectedIncome(isIncome);
    }
    if (parsed.merchantOrTitle.isNotEmpty) {
      setSelectedTitle(parsed.merchantOrTitle);
    }
    setState(() {
      selectedDate = parsed.occurredAt;
    });
    if (res.displayNote.isNotEmpty) {
      setSelectedNoteController(res.displayNote);
    }

    if (parsed.needsManualReview) {
      openSnackbar(
        SnackbarMessage(
          icon: Icons.document_scanner_rounded,
          title: "addtx.scan-review-title".tr(),
          description: parsed.merchantOrTitle,
        ),
      );
    }
  }

  bool _isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  Color _cardColor(BuildContext context) {
    final bool isDark = _isDark(context);
    if (appStateSettings["materialYou"] == true) {
      return Color.alphaBlend(
        Theme.of(context)
            .colorScheme
            .secondaryContainer
            .withOpacity(isDark ? 0.34 : 0.42),
        Theme.of(context).colorScheme.background,
      );
    }
    return isDark
        ? const Color(0xFF1C1C1E)
        : getColor(context, "lightDarkAccentHeavyLight");
  }

  Color _cardBorderColor(BuildContext context) {
    return _isDark(context)
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);
  }

  Color _dividerColor(BuildContext context) {
    return _isDark(context)
        ? Colors.white.withOpacity(0.07)
        : Colors.black.withOpacity(0.06);
  }

  Color _mutedTextColor(BuildContext context) {
    return getColor(context, "black").withOpacity(0.56);
  }

  Color _semanticAccentColor(BuildContext context) {
    if (isAddedToLoanObjective ||
        selectedType == TransactionSpecialType.debt ||
        selectedType == TransactionSpecialType.credit) {
      return selectedIncome
          ? getColor(context, "unPaidOverdue")
          : getColor(context, "unPaidUpcoming");
    }
    return selectedIncome
        ? getColor(context, "incomeAmount")
        : getColor(context, "expenseAmount");
  }

  String _formatTime(BuildContext context, DateTime dateTime) {
    final bool use24Hour =
        isSetting24HourFormat() ?? isSystem24HourFormat(context);
    final String minute = dateTime.minute.toString().padLeft(2, '0');
    if (use24Hour) {
      final String hour = dateTime.hour.toString().padLeft(2, '0');
      return "$hour:$minute";
    }
    final int hour12 = dateTime.hour == 0
        ? 12
        : (dateTime.hour > 12 ? dateTime.hour - 12 : dateTime.hour);
    final String period = dateTime.hour >= 12 ? "PM" : "AM";
    return "$hour12:$minute $period";
  }

  String _getSpecialTypeLabel(TransactionSpecialType? type) {
    switch (type) {
      case null:
        return "addtx.type-default".tr();
      case TransactionSpecialType.upcoming:
        return "addtx.type-upcoming".tr();
      case TransactionSpecialType.subscription:
        return "addtx.type-subscription".tr();
      case TransactionSpecialType.repetitive:
        return "addtx.type-repetitive".tr();
      case TransactionSpecialType.credit:
        return "addtx.type-lent".tr();
      case TransactionSpecialType.debt:
        return "addtx.type-borrowed".tr();
    }
  }

  IconData _getSpecialTypeIcon(TransactionSpecialType? type) {
    if (type == null) {
      return appStateSettings["outlinedIcons"]
          ? Icons.check_circle_outlined
          : Icons.check_circle_rounded;
    }
    return getTransactionTypeIcon(type);
  }

  String _getAdvancedOptionsSummary() {
    final List<String> active = [];
    if (selectedType != null) {
      active.add(_getSpecialTypeLabel(selectedType));
    }
    if (selectedBudget != null) {
      active.add(selectedBudget!.name);
    } else if (selectedBudgetPk != null) {
      active.add("budget".tr());
    }
    if (selectedObjectivePk != null) {
      active.add("goal".tr());
    }
    if (selectedObjectiveLoanPk != null) {
      active.add("loan".tr());
    }
    if (selectedType == null && selectedPaid == false) {
      active.add("addtx.excluded-from-balance".tr());
    }
    if (selectedExcludedBudgetPks.isNotEmpty) {
      active.add(
        "${"exclude-from-budget".tr()} (${selectedExcludedBudgetPks.length})",
      );
    }
    if (active.isEmpty) {
      return "addtx.more-options-hint".tr();
    }
    return active.join(" • ");
  }

  Future<void> _handleBackOrDismiss() async {
    if (widget.transaction != null) {
      discardChangesPopup(
        context,
        previousObject: await addDefaultMissingValues(widget.transaction!),
        currentObject: createTransaction(),
      );
    } else {
      showDiscardChangesPopupIfNotEditing();
    }
  }

  Future<void> _openWalletPicker() async {
    await openBottomSheet(
      context,
      PopupFramework(
        title: "select-account".tr(),
        child: StreamBuilder<List<WalletWithDetails>>(
          stream: database.watchAllWalletsWithDetails(),
          builder: (context, snapshot) {
            final List<WalletWithDetails> wallets = snapshot.data ?? [];
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (wallets.isEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 16),
                    child: TextFont(
                      text: "no-accounts-found".tr(),
                      fontSize: 15,
                      textColor: _mutedTextColor(context),
                    ),
                  )
                else
                  RadioItems<WalletWithDetails?>(
                    initial: null,
                    items: <WalletWithDetails?>[...wallets],
                    getSelected: (WalletWithDetails? item) {
                      return item?.wallet.walletPk == selectedWalletPk;
                    },
                    displayFilter: (WalletWithDetails? item) {
                      return item?.wallet.name ?? "";
                    },
                    colorFilter: (WalletWithDetails? item) {
                      if (item == null) return null;
                      return dynamicPastel(
                        context,
                        lightenPastel(
                          HexColor(
                            item.wallet.colour,
                            defaultColor: Theme.of(context).colorScheme.primary,
                          ),
                          amount: 0.2,
                        ),
                        amount: 0.1,
                      );
                    },
                    getEndInfo: (WalletWithDetails? item) {
                      if (item == null) return "";
                      final double totalSpent = item.totalSpent ?? 0;
                      return convertToMoney(
                        Provider.of<AllWallets>(context),
                        totalSpent,
                        finalNumber: totalSpent,
                        currencyKey: item.wallet.currency,
                        decimals: item.wallet.decimals,
                        addCurrencyName: true,
                      );
                    },
                    onChanged: (WalletWithDetails? item) {
                      if (item != null) {
                        setSelectedWalletPk(item.wallet.walletPk);
                      }
                      popRoute(context);
                    },
                    onLongPress: (WalletWithDetails? item) {
                      if (item != null) {
                        pushRoute(
                          context,
                          AddWalletPage(
                            wallet: item.wallet,
                            routesToPopAfterDelete:
                                RoutesToPopAfterDelete.PreventDelete,
                          ),
                        );
                      }
                    },
                  ),
                const SizedBox(height: 12),
                LowKeyButton(
                  text: "addtx.add-account".tr(),
                  onTap: () {
                    popRoute(context);
                    pushRoute(
                      context,
                      AddWalletPage(
                        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openSubcategoryPicker(
      List<TransactionCategory> subCategories) async {
    if (selectedCategory == null) return;
    await openBottomSheet(
      context,
      PopupFramework(
        title: "select-subcategory".tr(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioItems<TransactionCategory?>(
              initial: selectedSubCategory,
              items: <TransactionCategory?>[null, ...subCategories],
              getSelected: (TransactionCategory? item) {
                return selectedSubCategory?.categoryPk == item?.categoryPk;
              },
              displayFilter: (TransactionCategory? item) {
                return item?.name ?? "addtx.none-selected".tr();
              },
              colorFilter: (TransactionCategory? item) {
                if (item == null) return null;
                return HexColor(
                  item.colour,
                  defaultColor: Theme.of(context).colorScheme.primary,
                );
              },
              onChanged: (TransactionCategory? item) {
                setSelectedSubCategory(item);
                popRoute(context);
              },
              onLongPress: (TransactionCategory? item) {
                if (item != null) {
                  pushRoute(
                    context,
                    AddCategoryPage(
                      category: item,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 12),
            LowKeyButton(
              text: "addtx.add-subcategory".tr(),
              onTap: () {
                popRoute(context);
                pushRoute(
                  context,
                  AddCategoryPage(
                    routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                    mainCategoryPkWhenSubCategory:
                        selectedCategory!.categoryPk,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAddedBudgetPicker(List<Budget> budgets) async {
    await openBottomSheet(
      context,
      PopupFramework(
        title: "addtx.select-budget".tr(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioItems<Budget?>(
              initial: selectedBudget,
              items: <Budget?>[null, ...budgets],
              getSelected: (Budget? item) {
                return selectedBudgetPk == item?.budgetPk;
              },
              displayFilter: (Budget? item) {
                return item?.name ?? "no-budget".tr();
              },
              colorFilter: (Budget? item) {
                if (item == null) return null;
                return HexColor(
                  item.colour,
                  defaultColor: Theme.of(context).colorScheme.primary,
                );
              },
              onChanged: (Budget? item) {
                setSelectedBudgetPk(
                  item,
                  isSharedBudget: item?.sharedKey != null,
                );
                popRoute(context);
              },
              onLongPress: (Budget? item) {
                if (item != null) {
                  pushRoute(
                    context,
                    AddBudgetPage(
                      budget: item,
                      routesToPopAfterDelete:
                          RoutesToPopAfterDelete.PreventDelete,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 12),
            LowKeyButton(
              text: "addtx.add-budget".tr(),
              onTap: () {
                popRoute(context);
                pushRoute(
                  context,
                  AddBudgetPage(
                    isAddedOnlyBudget: true,
                    routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPayerPicker(List<String> members) async {
    await openBottomSheet(
      context,
      PopupFramework(
        title: "addtx.select-payer".tr(),
        child: RadioItems<String?>(
          initial: selectedPayer,
          items: <String?>[...members],
          getSelected: (String? item) {
            return selectedPayer == item;
          },
          displayFilter: (String? item) {
            return item == null ? "" : getMemberNickname(item);
          },
          onChanged: (String? item) {
            if (item != null) {
              setSelectedPayer(item);
            }
            popRoute(context);
          },
          onLongPress: (String? item) {
            if (item != null) {
              memberPopup(context, item);
            }
          },
        ),
      ),
    );
  }

  Future<void> _openObjectivePicker(
    List<Objective> objectives,
    ObjectiveType objectiveType,
  ) async {
    final bool isLoan = objectiveType == ObjectiveType.loan;
    final String? currentPk =
        isLoan ? selectedObjectiveLoanPk : selectedObjectivePk;
    await openBottomSheet(
      context,
      PopupFramework(
        title: isLoan ? "addtx.select-loan".tr() : "addtx.select-goal".tr(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioItems<Objective?>(
              initial: null,
              items: <Objective?>[null, ...objectives],
              getSelected: (Objective? item) {
                return currentPk == item?.objectivePk;
              },
              displayFilter: (Objective? item) {
                return item?.name ?? (isLoan ? "no-loan".tr() : "no-goal".tr());
              },
              colorFilter: (Objective? item) {
                if (item == null) return null;
                return HexColor(
                  item.colour,
                  defaultColor: Theme.of(context).colorScheme.primary,
                );
              },
              onChanged: (Objective? item) {
                if (isLoan) {
                  setSelectedLoanObjectivePk(item?.objectivePk);
                  if (item != null) {
                    setSelectedIncome(item.income);
                  }
                } else {
                  setSelectedObjectivePk(item?.objectivePk);
                }
                popRoute(context);
              },
              onLongPress: (Objective? item) {
                if (item != null) {
                  pushRoute(
                    context,
                    AddObjectivePage(
                      objective: item,
                      routesToPopAfterDelete:
                          RoutesToPopAfterDelete.PreventDelete,
                      objectiveType: objectiveType,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 12),
            LowKeyButton(
              text: isLoan ? "addtx.add-loan".tr() : "addtx.add-goal".tr(),
              onTap: () {
                popRoute(context);
                pushRoute(
                  context,
                  AddObjectivePage(
                    objectiveType: objectiveType,
                    routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openExcludeBudgetsPicker(List<Budget> budgets) async {
    final List<String> localExcluded =
        List<String>.from(selectedExcludedBudgetPks);
    await openBottomSheet(
      context,
      PopupFramework(
        title: "exclude-from-budget".tr(),
        child: StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final Budget budget in budgets)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 6),
                    child: Tappable(
                      borderRadius: 14,
                      color: localExcluded.contains(budget.budgetPk)
                          ? Theme.of(context)
                              .colorScheme
                              .secondaryContainer
                              .withOpacity(0.7)
                          : Colors.transparent,
                      onTap: () {
                        setSheetState(() {
                          if (localExcluded.contains(budget.budgetPk)) {
                            localExcluded.remove(budget.budgetPk);
                          } else {
                            localExcluded.add(budget.budgetPk);
                          }
                        });
                        setSelectedExcludedBudgetPks(
                            List<String>.from(localExcluded));
                      },
                      onLongPress: () {
                        pushRoute(
                          context,
                          AddBudgetPage(
                            budget: budget,
                            routesToPopAfterDelete:
                                RoutesToPopAfterDelete.PreventDelete,
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: HexColor(
                                  budget.colour,
                                  defaultColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFont(
                                text: budget.name,
                                fontSize: 16,
                                fontWeight:
                                    localExcluded.contains(budget.budgetPk)
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                maxLines: 2,
                              ),
                            ),
                            Checkbox(
                              value: localExcluded.contains(budget.budgetPk),
                              activeColor:
                                  Theme.of(context).colorScheme.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              onChanged: (_) {
                                setSheetState(() {
                                  if (localExcluded.contains(budget.budgetPk)) {
                                    localExcluded.remove(budget.budgetPk);
                                  } else {
                                    localExcluded.add(budget.budgetPk);
                                  }
                                });
                                setSelectedExcludedBudgetPks(
                                    List<String>.from(localExcluded));
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Button(
                  label: "done".tr(),
                  onTap: () {
                    popRoute(context);
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsDirectional? padding,
    Color? borderColor,
    double borderRadius = 20,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? _cardBorderColor(context),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: padding != null ? Padding(padding: padding, child: child) : child,
      ),
    );
  }

  Widget _buildIconBadge({
    required Color backgroundColor,
    required Widget child,
  }) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(child: child),
    );
  }

  Widget _buildRowDivider(BuildContext context, {double startIndent = 67}) {
    return Container(
      height: 1,
      margin: EdgeInsetsDirectional.only(start: startIndent, end: 16),
      color: _dividerColor(context),
    );
  }

  Widget _buildFieldRow({
    required BuildContext context,
    required Widget leading,
    required String label,
    required String value,
    bool isPlaceholder = false,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    Widget? trailing,
  }) {
    return Tappable(
      color: Colors.transparent,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFont(
                    text: label,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    textColor: _mutedTextColor(context),
                    maxLines: 1,
                  ),
                  const SizedBox(height: 2),
                  TextFont(
                    text: value,
                    fontSize: 15.5,
                    fontWeight:
                        isPlaceholder ? FontWeight.w500 : FontWeight.w600,
                    textColor: isPlaceholder
                        ? _mutedTextColor(context)
                        : getColor(context, "black"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                Icon(
                  appStateSettings["outlinedIcons"]
                      ? Icons.chevron_right_outlined
                      : Icons.chevron_right_rounded,
                  size: 20,
                  color: _mutedTextColor(context),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentButton({
    required BuildContext context,
    required bool isSelected,
    required String label,
    required IconData icon,
    required Color activeColor,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    final bool isDark = _isDark(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isSelected
            ? activeColor.withOpacity(isDark ? 0.22 : 0.13)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? activeColor.withOpacity(isDark ? 0.45 : 0.35)
              : Colors.transparent,
          width: 1,
        ),
      ),
      child: Tappable(
        color: Colors.transparent,
        borderRadius: 12,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: compact ? 8 : 12,
            vertical: 10,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: compact ? 16 : 18,
                color: isSelected ? activeColor : _mutedTextColor(context),
              ),
              SizedBox(width: compact ? 4 : 6),
              Flexible(
                child: TextFont(
                  text: label,
                  fontSize: compact ? 13.5 : 14.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  textColor:
                      isSelected ? activeColor : _mutedTextColor(context),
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

  Widget _buildSegmentedSwitcher(
    BuildContext context, {
    required bool enableBalanceTransferTab,
  }) {
    final bool showTransferTab =
        appStateSettings["showTransactionsBalanceTransferTab"] == true &&
            enableBalanceTransferTab;

    final String expenseLabel = isAddedToLoanObjective
        ? "paid".tr()
        : selectedType == TransactionSpecialType.debt ||
                selectedType == TransactionSpecialType.credit
            ? "addtx.type-lent".tr()
            : selectedCategory?.categoryPk == "0"
                ? "transfer-out".tr()
                : "addtx.expense".tr();

    final String incomeLabel = isAddedToLoanObjective
        ? "collected".tr()
        : selectedType == TransactionSpecialType.debt ||
                selectedType == TransactionSpecialType.credit
            ? "addtx.type-borrowed".tr()
            : selectedCategory?.categoryPk == "0"
                ? "transfer-in".tr()
                : "addtx.income".tr();

    final Color expenseColor = isAddedToLoanObjective ||
            selectedType == TransactionSpecialType.debt ||
            selectedType == TransactionSpecialType.credit
        ? getColor(context, "unPaidUpcoming")
        : getColor(context, "expenseAmount");

    final Color incomeColor = isAddedToLoanObjective ||
            selectedType == TransactionSpecialType.debt ||
            selectedType == TransactionSpecialType.credit
        ? getColor(context, "unPaidOverdue")
        : getColor(context, "incomeAmount");

    return GestureDetector(
      onLongPress: () async {
        if (enableBalanceTransferTab) {
          await openBottomSheet(
            context,
            PopupFramework(
              hasPadding: false,
              child: ShowTransactionsBalanceTransferTabSettingToggle(),
            ),
          );
          setState(() {});
        }
      },
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _cardBorderColor(context),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildSegmentButton(
                context: context,
                isSelected: !selectedIncome,
                label: expenseLabel,
                icon: Icons.remove_rounded,
                activeColor: expenseColor,
                compact: showTransferTab,
                onTap: () => setSelectedIncome(false),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _buildSegmentButton(
                context: context,
                isSelected: selectedIncome,
                label: incomeLabel,
                icon: Icons.add_rounded,
                activeColor: incomeColor,
                compact: showTransferTab,
                onTap: () => setSelectedIncome(true),
              ),
            ),
            if (showTransferTab) ...[
              const SizedBox(width: 4),
              Expanded(
                child: _buildSegmentButton(
                  context: context,
                  isSelected: false,
                  label: "transfer".tr(),
                  icon: appStateSettings["outlinedIcons"]
                      ? Icons.compare_arrows_outlined
                      : Icons.compare_arrows_rounded,
                  activeColor: Theme.of(context).colorScheme.primary,
                  compact: true,
                  onTap: openTransferBalancePopup,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeroAmountCard(BuildContext context) {
    final AllWallets allWallets = Provider.of<AllWallets>(context);
    final TransactionWallet? wallet = getSelectedWallet(listen: true);
    final String? primaryCurrency =
        allWallets.indexedByPk[appStateSettings["selectedWalletPk"]]?.currency;
    final bool isForeignCurrency = allWallets.list.length > 1 &&
        selectedWalletPk != appStateSettings["selectedWalletPk"] &&
        wallet?.currency != primaryCurrency;
    final Color accentColor = _semanticAccentColor(context);
    final bool isDark = _isDark(context);

    final String formattedAmount = convertToMoney(
      allWallets,
      selectedAmount ?? 0,
      decimals: wallet?.decimals,
      currencyKey: wallet?.currency,
      addCurrencyName: wallet?.currency != primaryCurrency,
    );
    final String prefixSign =
        (selectedAmount != null && selectedAmount! > 0)
            ? (selectedIncome ? "+" : "−")
            : "";

    final String? convertedPrimaryAmount = isForeignCurrency
        ? convertToMoney(
            allWallets,
            (selectedAmount ?? 0) *
                amountRatioToPrimaryCurrencyGivenPk(
                  allWallets,
                  selectedWalletPk,
                ),
          )
        : null;

    return _buildCard(
      context: context,
      borderRadius: 22,
      borderColor: selectedAmount != null
          ? accentColor.withOpacity(isDark ? 0.30 : 0.22)
          : _cardBorderColor(context),
      child: CustomContextMenu(
        buttonItems: [
          ContextMenuButtonItem(
            type: ContextMenuButtonType.copy,
            onPressed: () {
              ContextMenuController.removeAny();
              final AllWallets walletsNoListen =
                  Provider.of<AllWallets>(context, listen: false);
              copyToClipboard(
                convertToMoney(
                  walletsNoListen,
                  currencyKey:
                      walletsNoListen.indexedByPk[selectedWalletPk]?.currency,
                  selectedAmount ?? 0,
                  finalNumber: selectedAmount ?? 0,
                  decimals: getSelectedWallet(listen: false)?.decimals,
                ),
              );
            },
          ),
          ContextMenuButtonItem(
            type: ContextMenuButtonType.paste,
            onPressed: () async {
              ContextMenuController.removeAny();
              final double? amount = await readAmountFromClipboard();
              if (amount != null) {
                setSelectedAmount(amount, amount.toString());
              }
            },
          ),
        ],
        tappableBuilder: (onLongPress) {
          return Tappable(
            color: Colors.transparent,
            borderRadius: 22,
            onLongPress: onLongPress,
            onTap: selectAmountPopup,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 20,
                vertical: 22,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (selectedType != null)
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      margin: const EdgeInsetsDirectional.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(isDark ? 0.18 : 0.11),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _getSpecialTypeIcon(selectedType),
                            size: 14,
                            color: accentColor,
                          ),
                          const SizedBox(width: 5),
                          TextFont(
                            text: _getSpecialTypeLabel(selectedType),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            textColor: accentColor,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 6),
                      child: TextFont(
                        text: "addtx.amount-label".tr(),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        textColor: _mutedTextColor(context),
                        maxLines: 1,
                      ),
                    ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: FittedBox(
                      key: ValueKey(
                        "${selectedWalletPk}_${selectedAmount}_${selectedIncome}",
                      ),
                      fit: BoxFit.scaleDown,
                      child: Text(
                        "$prefixSign$formattedAmount",
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: getResolvedFontFamily(),
                          fontFamilyFallback: const ['Inter'],
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: selectedAmount == null
                              ? getColor(context, "black").withOpacity(0.32)
                              : accentColor,
                        ),
                      ),
                    ),
                  ),
                  if (convertedPrimaryAmount != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 6),
                      child: TextFont(
                        text: "≈ $convertedPrimaryAmount",
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        textColor: _mutedTextColor(context),
                        maxLines: 1,
                      ),
                    )
                  else if (selectedAmount == null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 6),
                      child: TextFont(
                        text: "addtx.tap-to-enter-amount".tr(),
                        fontSize: 12.5,
                        textColor: _mutedTextColor(context),
                        maxLines: 1,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPrimaryFieldsCard(BuildContext context) {
    final AllWallets allWallets = Provider.of<AllWallets>(context);
    final TransactionWallet? wallet = getSelectedWallet(listen: true);
    final bool isDark = _isDark(context);

    final Color categoryAccentColor = selectedCategory != null
        ? HexColor(
            selectedCategory!.colour,
            defaultColor: Theme.of(context).colorScheme.primary,
          )
        : Theme.of(context).colorScheme.primary;

    final Color walletAccentColor = HexColor(
      wallet?.colour,
      defaultColor: Theme.of(context).colorScheme.primary,
    );

    final String formattedDate = getWordedDateShortMore(
      selectedDate,
      includeYear: selectedDate.year != DateTime.now().year,
    );
    final String formattedTime = _formatTime(context, selectedDate);

    return _buildCard(
      context: context,
      child: Column(
        children: [
          // 1. Category Row
          _buildFieldRow(
            context: context,
            leading: selectedCategory != null
                ? _buildIconBadge(
                    backgroundColor: dynamicPastel(
                      context,
                      categoryAccentColor,
                      amountLight: 0.72,
                      amountDark: 0.62,
                    ),
                    child: IgnorePointer(
                      child: CategoryIcon(
                        tintEnabled: false,
                        canEditByLongPress: false,
                        noBackground: true,
                        category: selectedCategory,
                        size: 22,
                        sizePadding: 0,
                        margin: EdgeInsetsDirectional.zero,
                      ),
                    ),
                  )
                : _buildIconBadge(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primary
                        .withOpacity(isDark ? 0.18 : 0.10),
                    child: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.category_outlined
                          : Icons.category_rounded,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
            label: "addtx.category".tr(),
            value: selectedCategory?.name ?? "select-category".tr(),
            isPlaceholder: selectedCategory == null,
            onTap: () async {
              await selectCategorySequence(
                context,
                selectedCategory: selectedCategory,
                setSelectedCategory: setSelectedCategory,
                selectedSubCategory: selectedSubCategory,
                setSelectedSubCategory: setSelectedSubCategory,
                skipIfSet: false,
                selectedIncomeInitial: selectedIncome,
              );
            },
            onLongPress: selectedCategory == null
                ? null
                : () async {
                    await pushRoute(
                      context,
                      AddCategoryPage(
                        category: selectedCategory,
                        routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                      ),
                    );
                    if (selectedCategory != null) {
                      final TransactionCategory category = await database
                          .getCategory(selectedCategory!.categoryPk)
                          .$2;
                      setSelectedCategory(
                        category,
                        setIncome: selectedCategory?.income != category.income,
                      );
                    }
                  },
          ),

          // 1b. Subcategory Row (shown only when selected category has subcategories)
          if (selectedCategory != null)
            StreamBuilder<List<TransactionCategory>>(
              stream: database.watchAllSubCategoriesOfMainCategory(
                  selectedCategory!.categoryPk),
              builder: (context, snapshot) {
                final List<TransactionCategory> subCategories =
                    snapshot.data ?? [];
                return AnimatedExpanded(
                  expand: subCategories.isNotEmpty,
                  child: Column(
                    children: [
                      _buildRowDivider(context),
                      _buildFieldRow(
                        context: context,
                        leading: selectedSubCategory != null
                            ? _buildIconBadge(
                                backgroundColor: dynamicPastel(
                                  context,
                                  HexColor(
                                    selectedSubCategory!.colour,
                                    defaultColor: categoryAccentColor,
                                  ),
                                  amountLight: 0.72,
                                  amountDark: 0.62,
                                ),
                                child: IgnorePointer(
                                  child: CategoryIcon(
                                    tintEnabled: false,
                                    canEditByLongPress: false,
                                    noBackground: true,
                                    category: selectedSubCategory,
                                    size: 20,
                                    sizePadding: 0,
                                    margin: EdgeInsetsDirectional.zero,
                                  ),
                                ),
                              )
                            : _buildIconBadge(
                                backgroundColor: categoryAccentColor
                                    .withOpacity(isDark ? 0.16 : 0.10),
                                child: Icon(
                                  appStateSettings["outlinedIcons"]
                                      ? Icons.subdirectory_arrow_right_outlined
                                      : Icons.subdirectory_arrow_right_rounded,
                                  size: 20,
                                  color: categoryAccentColor,
                                ),
                              ),
                        label: "addtx.subcategory".tr(),
                        value: selectedSubCategory?.name ??
                            "addtx.none-selected".tr(),
                        isPlaceholder: selectedSubCategory == null,
                        onTap: () => _openSubcategoryPicker(subCategories),
                      ),
                    ],
                  ),
                );
              },
            ),

          _buildRowDivider(context),

          // 2. Account / Wallet Row
          _buildFieldRow(
            context: context,
            leading: BrandTagCodec.decodeWalletIcon(wallet?.iconName) != null
                ? BrandIconWidget(
                    brandId: BrandTagCodec.decodeWalletIcon(wallet?.iconName)!,
                    size: 38,
                    borderRadius: 12,
                    padding: 4,
                  )
                : _buildIconBadge(
                    backgroundColor:
                        walletAccentColor.withOpacity(isDark ? 0.22 : 0.13),
                    child: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.account_balance_wallet_outlined
                          : Icons.account_balance_wallet_rounded,
                      size: 20,
                      color: walletAccentColor,
                    ),
                  ),
            label: "addtx.account-wallet".tr(),
            value: wallet != null
                ? getWalletStringName(allWallets, wallet)
                : "select-account".tr(),
            isPlaceholder: wallet == null,
            onTap: _openWalletPicker,
            onLongPress: wallet == null
                ? null
                : () {
                    pushRoute(
                      context,
                      AddWalletPage(
                        wallet: wallet,
                        routesToPopAfterDelete:
                            RoutesToPopAfterDelete.PreventDelete,
                      ),
                    );
                  },
          ),

          _buildRowDivider(context),

          // 3. Date & Time Row
          _buildFieldRow(
            context: context,
            leading: _buildIconBadge(
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .primary
                  .withOpacity(isDark ? 0.18 : 0.10),
              child: Icon(
                appStateSettings["outlinedIcons"]
                    ? Icons.calendar_today_outlined
                    : Icons.calendar_today_rounded,
                size: 19,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            label: "addtx.date-time".tr(),
            value: formattedDate,
            onTap: () async {
              final DateTime? picked =
                  await showCustomDatePicker(context, selectedDate);
              if (picked != null) {
                setState(() {
                  selectedDate = selectedDate.copyWith(
                    year: picked.year,
                    month: picked.month,
                    day: picked.day,
                  );
                });
              }
            },
            onLongPress: () {
              final DateTime now = DateTime.now();
              if (DateTime(
                    selectedDate.year,
                    selectedDate.month,
                    selectedDate.day,
                    selectedDate.hour,
                    selectedDate.minute,
                  ) !=
                  DateTime(
                    now.year,
                    now.month,
                    now.day,
                    now.hour,
                    now.minute,
                  )) {
                openSnackbar(
                  SnackbarMessage(
                    title: "date-reset".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.today_outlined
                        : Icons.today_rounded,
                    description: "set-to-current-date-and-time".tr(),
                  ),
                );
              }
              setState(() {
                selectedDate = now;
              });
            },
            trailing: Tappable(
              borderRadius: 10,
              color: Theme.of(context)
                  .colorScheme
                  .secondaryContainer
                  .withOpacity(isDark ? 0.65 : 0.75),
              onTap: () async {
                final TimeOfDay? pickedTime = await showCustomTimePicker(
                  context,
                  TimeOfDay(
                    hour: selectedDate.hour,
                    minute: selectedDate.minute,
                  ),
                );
                if (pickedTime != null) {
                  setState(() {
                    selectedDate = selectedDate.copyWith(
                      hour: pickedTime.hour,
                      minute: pickedTime.minute,
                    );
                  });
                }
              },
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.access_time_outlined
                          : Icons.access_time_rounded,
                      size: 15,
                      color:
                          Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      formattedTime,
                      style: TextStyle(
                        fontFamily: getResolvedFontFamily(),
                        fontFamilyFallback: const ['Inter'],
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: Theme.of(context)
                            .colorScheme
                            .onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(BuildContext context) {
    return _buildCard(
      context: context,
      padding: const EdgeInsetsDirectional.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2, bottom: 10),
            child: TextFont(
              text: "addtx.details-section".tr(),
              fontSize: 13,
              fontWeight: FontWeight.w600,
              textColor: _mutedTextColor(context),
              maxLines: 1,
            ),
          ),
          TitleInput(
            padding: EdgeInsetsDirectional.zero,
            clearWhenUnfocused: true,
            tryToCompleteSearch: true,
            setSelectedTitle: (title) {
              setSelectedTitle(title, setInput: false);
            },
            titleInputController: _titleInputController,
            setSelectedCategory: setSelectedCategory,
            setSelectedSubCategory: setSelectedSubCategory,
          ),
          AnimatedBuilder(
            animation: Listenable.merge([
              _titleInputController,
              _noteInputController,
            ]),
            builder: (context, _) {
              final combinedQuery =
                  '${_titleInputController.text} ${_noteInputController.text}'
                      .trim();
              return BrandSuggestionStrip(
                queryText: combinedQuery,
                selectedBrandId: selectedBrandId,
                preferBanks: false,
                padding: const EdgeInsetsDirectional.only(top: 8, bottom: 2),
                onSelect: (brand) {
                  setState(() {
                    selectedBrandId = brand.id;
                  });
                },
                onClear: () {
                  setState(() {
                    selectedBrandId = null;
                  });
                },
                onOpenPicker: () async {
                  final res = await showBrandPickerSheet(
                    context,
                    initialBrandId: selectedBrandId,
                    preferBanks: false,
                    initialQuery: selectedBrandId == null ? combinedQuery : null,
                  );
                  if (!mounted || res == null) return;
                  if (res == kBrandPickerCleared) {
                    setState(() => selectedBrandId = null);
                  } else if (res is BrandItem) {
                    setState(() => selectedBrandId = res.id);
                  }
                },
              );
            },
          ),
          const SizedBox(height: 10),
          TransactionNotesTextInput(
            noteInputController: _noteInputController,
            setNotesInputFocused: (isFocused) {
              setState(() {
                notesInputFocused = isFocused;
              });
            },
            setSelectedNoteController: setSelectedNoteController,
          ),
        ],
      ),
    );
  }

  Widget _buildRepeatScheduleBox(BuildContext context) {
    final bool isDark = _isDark(context);
    final Color pillBg = Theme.of(context)
        .colorScheme
        .secondaryContainer
        .withOpacity(isDark ? 0.65 : 0.75);
    final Color pillFg = Theme.of(context).colorScheme.onSecondaryContainer;
    final int? numberRepeats =
        widget.transaction?.createdAnotherFutureTransaction == true
            ? null
            : countTransactionOccurrences(
                type: selectedType,
                reoccurrence: selectedRecurrenceEnum,
                periodLength: selectedPeriodLength,
                dateCreated: selectedDate,
                endDate: selectedEndDate,
              );

    return Container(
      margin: const EdgeInsetsDirectional.only(start: 16, end: 16, bottom: 14),
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .secondaryContainer
            .withOpacity(isDark ? 0.25 : 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _dividerColor(context),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextFont(
                  text: "repeat-every".tr(),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  textColor: _mutedTextColor(context),
                  maxLines: 1,
                ),
              ),
              Tappable(
                borderRadius: 10,
                color: pillBg,
                onTap: () {
                  selectPeriodLength(
                    context: context,
                    selectedPeriodLength: selectedPeriodLength,
                    setSelectedPeriodLength: (period) =>
                        setSelectedPeriodLength(
                      period: period,
                      selectedRecurrence: selectedRecurrence,
                      setPeriodLength:
                          (selectedPeriodLength, selectedRecurrenceDisplay) {
                        this.selectedPeriodLength = selectedPeriodLength;
                        this.selectedRecurrenceDisplay =
                            selectedRecurrenceDisplay;
                        setState(() {});
                      },
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: TextFont(
                    text: selectedPeriodLength.toString(),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    textColor: pillFg,
                    maxLines: 1,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tappable(
                borderRadius: 10,
                color: pillBg,
                onTap: () {
                  selectRecurrence(
                    context: context,
                    selectedRecurrence: selectedRecurrence,
                    selectedPeriodLength: selectedPeriodLength,
                    onChanged: (selectedRecurrence, selectedRecurrenceEnum,
                        selectedRecurrenceDisplay) {
                      this.selectedRecurrence = selectedRecurrence;
                      this.selectedRecurrenceEnum = selectedRecurrenceEnum;
                      this.selectedRecurrenceDisplay =
                          selectedRecurrenceDisplay;
                      setState(() {});
                    },
                  );
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: TextFont(
                    text: selectedRecurrenceDisplay
                        .toString()
                        .toLowerCase()
                        .tr()
                        .toLowerCase(),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    textColor: pillFg,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextFont(
                text: "addtx.end-date".tr(),
                fontSize: 14,
                fontWeight: FontWeight.w500,
                textColor: _mutedTextColor(context),
                maxLines: 1,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Tappable(
                        borderRadius: 10,
                        color: pillBg,
                        onTap: () => selectEndDate(context),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: TextFont(
                            text: selectedEndDate == null
                                ? (selectedObjectiveLoanPk != null
                                    ? "until-loan-reached".tr()
                                    : selectedObjectivePk != null
                                        ? "until-goal-reached".tr()
                                        : "until-forever".tr())
                                : getWordedDateShort(
                                    selectedEndDate!,
                                    includeYear: selectedEndDate!.year !=
                                        DateTime.now().year,
                                  ),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            textColor: pillFg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    if (numberRepeats != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6),
                        child: TextFont(
                          text: "(×$numberRepeats)",
                          fontSize: 12.5,
                          textColor: _mutedTextColor(context),
                          maxLines: 1,
                        ),
                      ),
                    if (selectedEndDate != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 4),
                        child: Tappable(
                          borderRadius: 20,
                          color: Colors.transparent,
                          onTap: () => setSelectedEndDate(null),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: _mutedTextColor(context),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdvancedOptionsCard(BuildContext context) {
    final bool isDark = _isDark(context);
    final List<dynamic> availableTypes =
        getTransactionSpecialTypesToShowGivenInitialTypeWhenAddingTransaction(
      widget.selectedType,
      isAddedToLoanObjective,
    );
    final bool hasActiveAdvanced = _hasActiveAdvancedOptions();

    return _buildCard(
      context: context,
      child: Column(
        children: [
          // Collapsible Header Row
          Tappable(
            color: Colors.transparent,
            onTap: () {
              setState(() {
                showMoreOptions = !showMoreOptions;
              });
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              child: Row(
                children: [
                  _buildIconBadge(
                    backgroundColor: hasActiveAdvanced
                        ? Theme.of(context)
                            .colorScheme
                            .primary
                            .withOpacity(isDark ? 0.22 : 0.13)
                        : getColor(context, "black")
                            .withOpacity(isDark ? 0.08 : 0.05),
                    child: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.tune_outlined
                          : Icons.tune_rounded,
                      size: 20,
                      color: hasActiveAdvanced
                          ? Theme.of(context).colorScheme.primary
                          : _mutedTextColor(context),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFont(
                          text: "addtx.more-options".tr(),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        TextFont(
                          text: _getAdvancedOptionsSummary(),
                          fontSize: 12.5,
                          textColor: hasActiveAdvanced
                              ? Theme.of(context).colorScheme.primary
                              : _mutedTextColor(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 220),
                    turns: showMoreOptions ? 0.5 : 0.0,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 22,
                      color: _mutedTextColor(context),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expanded Content
          AnimatedExpanded(
            expand: showMoreOptions,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildRowDivider(context, startIndent: 16),

                // Transaction Type (Wrapped Pills — never clipped!)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextFont(
                              text: "transaction-type".tr(),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              textColor: _mutedTextColor(context),
                              maxLines: 1,
                            ),
                          ),
                          Tappable(
                            color: Colors.transparent,
                            borderRadius: 20,
                            onTap: openSelectSpecialTransactionTypeInfo,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                appStateSettings["outlinedIcons"]
                                    ? Icons.info_outlined
                                    : Icons.info_outline_rounded,
                                size: 18,
                                color: _mutedTextColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final dynamic item in availableTypes)
                            Builder(
                              builder: (context) {
                                final bool isSpecialType =
                                    item is TransactionSpecialType ||
                                        item == null;
                                final TransactionSpecialType? typedItem =
                                    item is TransactionSpecialType
                                        ? item
                                        : null;
                                final bool isSelected =
                                    isSpecialType && selectedType == typedItem;
                                final Color activeColor =
                                    Theme.of(context).colorScheme.primary;
                                final String label = isSpecialType
                                    ? _getSpecialTypeLabel(typedItem)
                                    : "installments".tr();

                                return Tappable(
                                  borderRadius: 12,
                                  color: isSelected
                                      ? activeColor
                                          .withOpacity(isDark ? 0.24 : 0.14)
                                      : getColor(context, "black")
                                          .withOpacity(isDark ? 0.06 : 0.04),
                                  onLongPress:
                                      openSelectSpecialTransactionTypeInfo,
                                  onTap: () async {
                                    if (item == "installments") {
                                      openPopup(
                                        context,
                                        title: "track-installments".tr(),
                                        description:
                                            "track-installments-description"
                                                .tr(),
                                        icon:
                                            navBarIconsData["goals"]!.iconData,
                                        onSubmit: () async {
                                          popRoute(context);
                                          final dynamic result =
                                              await startCreatingInstallment(
                                                  context: context);
                                          if (result == true) {
                                            popRoute(context);
                                          }
                                        },
                                        onSubmitLabel: "ok".tr(),
                                        onCancel: () {
                                          popRoute(context);
                                        },
                                        onCancelLabel: "cancel".tr(),
                                      );
                                    } else if (isSpecialType) {
                                      setSelectedType(
                                        transactionTypeDisplayToEnum[typedItem],
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding:
                                        const EdgeInsetsDirectional.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? activeColor.withOpacity(0.5)
                                            : _dividerColor(context),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isSpecialType
                                              ? _getSpecialTypeIcon(typedItem)
                                              : navBarIconsData["goals"]!
                                                  .iconData,
                                          size: 16,
                                          color: isSelected
                                              ? activeColor
                                              : _mutedTextColor(context),
                                        ),
                                        const SizedBox(width: 6),
                                        TextFont(
                                          text: label,
                                          fontSize: 13.5,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          textColor: isSelected
                                              ? activeColor
                                              : getColor(context, "black")
                                                  .withOpacity(0.82),
                                          maxLines: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Repeat Schedule (when repetitive or subscription)
                AnimatedExpanded(
                  expand: selectedType == TransactionSpecialType.repetitive ||
                      selectedType == TransactionSpecialType.subscription,
                  child: _buildRepeatScheduleBox(context),
                ),

                // Added Budget Row
                StreamBuilder<List<Budget>>(
                  stream: database.watchAllAddableBudgets(),
                  builder: (context, snapshot) {
                    final List<Budget> budgets = snapshot.data ?? [];
                    if (budgets.isEmpty) return const SizedBox.shrink();
                    final Budget? currentBudget = budgets
                        .cast<Budget?>()
                        .firstWhere((b) => b?.budgetPk == selectedBudgetPk,
                            orElse: () => selectedBudget);
                    final Color budgetColor = HexColor(
                      currentBudget?.colour,
                      defaultColor: Theme.of(context).colorScheme.primary,
                    );
                    return Column(
                      children: [
                        _buildRowDivider(context, startIndent: 16),
                        _buildFieldRow(
                          context: context,
                          leading: _buildIconBadge(
                            backgroundColor: currentBudget != null
                                ? budgetColor
                                    .withOpacity(isDark ? 0.22 : 0.13)
                                : getColor(context, "black")
                                    .withOpacity(isDark ? 0.08 : 0.05),
                            child: Icon(
                              navBarIconsData["budgets"]!.iconData,
                              size: 19,
                              color: currentBudget != null
                                  ? budgetColor
                                  : _mutedTextColor(context),
                            ),
                          ),
                          label: "budget".tr(),
                          value: currentBudget?.name ?? "no-budget".tr(),
                          isPlaceholder: currentBudget == null,
                          onTap: () => _openAddedBudgetPicker(budgets),
                        ),
                      ],
                    );
                  },
                ),

                // Shared Budget Payer Row
                AnimatedExpanded(
                  expand: selectedBudgetPk != null &&
                      selectedBudgetIsShared == true &&
                      (selectedBudget?.sharedMembers?.isNotEmpty ?? false),
                  child: Column(
                    children: [
                      _buildRowDivider(context),
                      _buildFieldRow(
                        context: context,
                        leading: _buildIconBadge(
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(isDark ? 0.18 : 0.10),
                          child: Icon(
                            appStateSettings["outlinedIcons"]
                                ? Icons.person_outlined
                                : Icons.person_rounded,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        label: "addtx.payer".tr(),
                        value: selectedPayer != null && selectedPayer != ""
                            ? getMemberNickname(selectedPayer!)
                            : "addtx.none-selected".tr(),
                        isPlaceholder:
                            selectedPayer == null || selectedPayer == "",
                        onTap: () => _openPayerPicker(
                          <String>[...(selectedBudget?.sharedMembers ?? [])],
                        ),
                      ),
                    ],
                  ),
                ),

                // Goal Row
                AnimatedExpanded(
                  expand: isAddedToLoanObjective == false,
                  child: StreamBuilder<List<Objective>>(
                    stream: database.watchAllObjectives(
                      objectiveType: ObjectiveType.goal,
                      archivedLast: true,
                    ),
                    builder: (context, snapshot) {
                      final List<Objective> goals = snapshot.data ?? [];
                      if (goals.isEmpty) return const SizedBox.shrink();
                      final Objective? currentGoal = goals
                          .cast<Objective?>()
                          .firstWhere(
                              (o) => o?.objectivePk == selectedObjectivePk,
                              orElse: () => null);
                      final Color goalColor = HexColor(
                        currentGoal?.colour,
                        defaultColor: Theme.of(context).colorScheme.primary,
                      );
                      return Column(
                        children: [
                          _buildRowDivider(context, startIndent: 16),
                          _buildFieldRow(
                            context: context,
                            leading: _buildIconBadge(
                              backgroundColor: currentGoal != null
                                  ? goalColor
                                      .withOpacity(isDark ? 0.22 : 0.13)
                                  : getColor(context, "black")
                                      .withOpacity(isDark ? 0.08 : 0.05),
                              child: Icon(
                                navBarIconsData["goals"]!.iconData,
                                size: 19,
                                color: currentGoal != null
                                    ? goalColor
                                    : _mutedTextColor(context),
                              ),
                            ),
                            label: "goal".tr(),
                            value: currentGoal?.name ?? "no-goal".tr(),
                            isPlaceholder: currentGoal == null,
                            onTap: () =>
                                _openObjectivePicker(goals, ObjectiveType.goal),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // Loan Row
                StreamBuilder<List<Objective>>(
                  stream: database.watchAllObjectives(
                    objectiveType: ObjectiveType.loan,
                    archivedLast: true,
                  ),
                  builder: (context, snapshot) {
                    final List<Objective> loans = snapshot.data ?? [];
                    if (loans.isEmpty) return const SizedBox.shrink();
                    final Objective? currentLoan = loans
                        .cast<Objective?>()
                        .firstWhere(
                            (o) => o?.objectivePk == selectedObjectiveLoanPk,
                            orElse: () => null);
                    final Color loanColor = HexColor(
                      currentLoan?.colour,
                      defaultColor: Theme.of(context).colorScheme.primary,
                    );
                    return Column(
                      children: [
                        _buildRowDivider(context, startIndent: 16),
                        _buildFieldRow(
                          context: context,
                          leading: _buildIconBadge(
                            backgroundColor: currentLoan != null
                                ? loanColor.withOpacity(isDark ? 0.22 : 0.13)
                                : getColor(context, "black")
                                    .withOpacity(isDark ? 0.08 : 0.05),
                            child: Icon(
                              navBarIconsData["loans"]?.iconData ??
                                  Icons.handshake_rounded,
                              size: 19,
                              color: currentLoan != null
                                  ? loanColor
                                  : _mutedTextColor(context),
                            ),
                          ),
                          label: "loan".tr(),
                          value: currentLoan?.name ?? "no-loan".tr(),
                          isPlaceholder: currentLoan == null,
                          onTap: () =>
                              _openObjectivePicker(loans, ObjectiveType.loan),
                        ),
                      ],
                    );
                  },
                ),

                // Include Amount Switch (for regular transactions)
                if (selectedType == null) ...[
                  _buildRowDivider(context, startIndent: 16),
                  Tappable(
                    color: Colors.transparent,
                    onTap: () {
                      setState(() {
                        selectedPaid = !selectedPaid;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          _buildIconBadge(
                            backgroundColor: selectedPaid
                                ? Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withOpacity(isDark ? 0.18 : 0.10)
                                : getColor(context, "black")
                                    .withOpacity(isDark ? 0.08 : 0.05),
                            child: Icon(
                              selectedPaid
                                  ? (appStateSettings["outlinedIcons"]
                                      ? Icons.check_circle_outlined
                                      : Icons.check_circle_rounded)
                                  : (appStateSettings["outlinedIcons"]
                                      ? Icons.cancel_outlined
                                      : Icons.cancel_rounded),
                              size: 20,
                              color: selectedPaid
                                  ? Theme.of(context).colorScheme.primary
                                  : _mutedTextColor(context),
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: TextFont(
                              text: "include-amount".tr(),
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              maxLines: 2,
                            ),
                          ),
                          Switch.adaptive(
                            value: selectedPaid,
                            activeColor: Theme.of(context).colorScheme.primary,
                            onChanged: (value) {
                              setState(() {
                                selectedPaid = value;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Exclude from Budget Row
                StreamBuilder<List<Budget>>(
                  stream: database.watchAllNonAddableBudgets(),
                  builder: (context, snapshot) {
                    final List<Budget> budgets = snapshot.data ?? [];
                    if (budgets.isEmpty) return const SizedBox.shrink();
                    String excludedSummary = "addtx.none-selected".tr();
                    if (selectedExcludedBudgetPks.length == 1) {
                      final Budget? matched = budgets
                          .cast<Budget?>()
                          .firstWhere(
                              (b) =>
                                  b?.budgetPk ==
                                  selectedExcludedBudgetPks.first,
                              orElse: () => null);
                      excludedSummary = matched?.name ??
                          "1 ${"addtx.budgets-unit".tr()}";
                    } else if (selectedExcludedBudgetPks.length > 1) {
                      excludedSummary =
                          "${selectedExcludedBudgetPks.length} ${"addtx.budgets-unit".tr()}";
                    }
                    return Column(
                      children: [
                        _buildRowDivider(context, startIndent: 16),
                        _buildFieldRow(
                          context: context,
                          leading: _buildIconBadge(
                            backgroundColor: selectedExcludedBudgetPks.isNotEmpty
                                ? getColor(context, "warningOrange")
                                    .withOpacity(isDark ? 0.22 : 0.14)
                                : getColor(context, "black")
                                    .withOpacity(isDark ? 0.08 : 0.05),
                            child: Icon(
                              appStateSettings["outlinedIcons"]
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_off_rounded,
                              size: 19,
                              color: selectedExcludedBudgetPks.isNotEmpty
                                  ? getColor(context, "warningOrange")
                                  : _mutedTextColor(context),
                            ),
                          ),
                          label: "exclude-from-budget".tr(),
                          value: excludedSummary,
                          isPlaceholder: selectedExcludedBudgetPks.isEmpty,
                          onTap: () => _openExcludeBudgetsPicker(budgets),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataFooter(BuildContext context) {
    final bool showDebugInfo =
        appStateSettings["showTransactionPk"] == true ||
            appStateSettings["showMethodAdded"] == true;
    final bool showSyncedInfo = widget.transaction != null &&
        widget.transaction!.sharedDateUpdated != null;

    if (!showDebugInfo && !showSyncedInfo) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 14, start: 8, end: 8),
      child: Column(
        children: [
          if (widget.transaction?.methodAdded != null &&
              appStateSettings["showMethodAdded"] == true)
            TextFont(
              text:
                  "${"addtx.added-via".tr()}: ${widget.transaction?.methodAdded?.name.toString().capitalizeFirstofEach ?? ""}",
              fontSize: 12.5,
              textColor: _mutedTextColor(context),
              textAlign: TextAlign.center,
              maxLines: 3,
            ),
          if (appStateSettings["showTransactionPk"] == true &&
              widget.transaction != null)
            TextFont(
              text: widget.transaction!.transactionPk,
              fontSize: 12.5,
              textColor: _mutedTextColor(context),
              textAlign: TextAlign.center,
              maxLines: 3,
            ),
          if (showSyncedInfo)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6),
              child: TextFont(
                text:
                    "${"synced".tr()} ${getTimeAgo(widget.transaction!.sharedDateUpdated!).toLowerCase()}\n${"addtx.created-by".tr()} ${widget.transaction!.transactionOriginalOwnerEmail ?? ""}",
                fontSize: 12.5,
                textColor: _mutedTextColor(context),
                textAlign: TextAlign.center,
                maxLines: 4,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStickyBottomBar(BuildContext context) {
    final bool isEditingSpecial =
        widget.transaction != null && selectedType != null;

    Widget primaryButton;
    if (selectedCategory == null) {
      primaryButton = Button(
        borderRadius: 16,
        hasBottomExtraSafeArea: false,
        label: "select-category".tr(),
        onTap: () {
          selectCategorySequence(
            context,
            selectedCategory: selectedCategory,
            setSelectedCategory: setSelectedCategory,
            selectedSubCategory: selectedSubCategory,
            setSelectedSubCategory: setSelectedSubCategory,
            skipIfSet: false,
            selectedIncomeInitial: selectedIncome,
          );
        },
      );
    } else if (selectedAmount == null) {
      primaryButton = Button(
        borderRadius: 16,
        hasBottomExtraSafeArea: false,
        label: "enter-amount".tr(),
        onTap: () {
          selectAmountPopup();
        },
      );
    } else {
      primaryButton = Button(
        borderRadius: 16,
        hasBottomExtraSafeArea: false,
        label: widget.transaction != null
            ? "addtx.save-changes".tr()
            : (textAddTransaction ?? "addtx.save-transaction".tr()),
        onTap: () async {
          final bool result = await addTransaction();
          if (result) popRoute(context);
        },
      );
    }

    return Align(
      alignment: AlignmentDirectional.bottomCenter,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.background,
          border: Border(
            top: BorderSide(
              color: _cardBorderColor(context),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                child: Row(
                  children: [
                    Expanded(child: primaryButton),
                    AnimatedSizeSwitcher(
                      clipBehavior: Clip.none,
                      child: isEditingSpecial
                          ? Padding(
                              key: const ValueKey(1),
                              padding:
                                  const EdgeInsetsDirectional.only(start: 10),
                              child: Button(
                                borderRadius: 16,
                                hasBottomExtraSafeArea: false,
                                color: isTransactionActionDealtWith(
                                        createTransaction())
                                    ? Theme.of(context)
                                        .colorScheme
                                        .tertiaryContainer
                                    : null,
                                textColor: isTransactionActionDealtWith(
                                        createTransaction())
                                    ? Theme.of(context)
                                        .colorScheme
                                        .onTertiaryContainer
                                    : null,
                                label: getTransactionActionNameFromType(
                                        createTransaction())
                                    .tr(),
                                onTap: () async {
                                  if (widget.transaction != null &&
                                      selectedType != null) {
                                    await openTransactionActionFromType(
                                      context,
                                      createTransaction(),
                                      runBefore: () async {
                                        await addTransaction();
                                        popRoute(context);
                                      },
                                    );
                                  }
                                },
                              ),
                            )
                          : const SizedBox.shrink(key: ValueKey(2)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool enableBalanceTransferTab = widget.transaction == null &&
        Provider.of<AllWallets>(context).indexedByPk.keys.length > 1;
    final bool isDoubleColumn = enableDoubleColumn(context);

    final Widget switcher = _buildSegmentedSwitcher(
      context,
      enableBalanceTransferTab: enableBalanceTransferTab,
    );
    final Widget heroAmount = _buildHeroAmountCard(context);
    final Widget primaryFields = _buildPrimaryFieldsCard(context);
    final Widget detailsCard = _buildDetailsCard(context);
    final Widget advancedCard = _buildAdvancedOptionsCard(context);
    final Widget metadataFooter = _buildMetadataFooter(context);

    final Color pageBgColor =
        (context.maybePro?.bgBase ?? Theme.of(context).colorScheme.background)
            .withOpacity(1.0);

    return WillPopScope(
      onWillPop: () async {
        await _handleBackOrDismiss();
        return false;
      },
      child: RepaintBoundary(
        key: _pageVapourKey,
        child: PageFramework(
        expandedHeight: 56,
        belowAppBarPaddingWhenCenteredTitleSmall: 0,
        backgroundColor: pageBgColor,
        appBarBackgroundColor: pageBgColor,
        appBarBackgroundColorStart: pageBgColor,
        resizeToAvoidBottomInset: true,
        title: widget.transaction == null
            ? (isAddedToLoanObjective
                ? "add-record".tr()
                : "add-transaction".tr())
            : (isAddedToLoanObjective
                ? "edit-record".tr()
                : "edit-transaction".tr()),
        dragDownToDismiss: true,
        onBackButton: _handleBackOrDismiss,
        onDragDownToDismiss: _handleBackOrDismiss,
        actions: [
          if (widget.transaction == null)
            IconButton(
              padding: const EdgeInsetsDirectional.all(15),
              tooltip: "addtx.scan-receipt".tr(),
              onPressed: _scanReceiptAndPrefill,
              icon: Icon(
                appStateSettings["outlinedIcons"]
                    ? Icons.document_scanner_outlined
                    : Icons.document_scanner_rounded,
              ),
            ),
          if (widget.transaction != null)
            GestureDetector(
              onLongPress: () async {
                final bool result = await addTransaction();
                if (result) {
                  popRoute(context);
                  duplicateTransaction(
                    context,
                    widget.transaction!.transactionPk,
                    useCurrentDate: true,
                  );
                }
              },
              child: IconButton(
                padding: const EdgeInsetsDirectional.all(15),
                tooltip: "duplicate".tr(),
                onPressed: () async {
                  final bool result = await addTransaction();
                  if (result) {
                    popRoute(context);
                    duplicateTransaction(
                      context,
                      widget.transaction!.transactionPk,
                    );
                  }
                },
                icon: Icon(
                  appStateSettings["outlinedIcons"]
                      ? Icons.file_copy_outlined
                      : Icons.file_copy_rounded,
                ),
              ),
            ),
          if (widget.transaction != null)
            IconButton(
              padding: const EdgeInsetsDirectional.all(15),
              tooltip: "delete-transaction".tr(),
              onPressed: () async {
                deleteTransactionPopup(
                  context,
                  transaction: widget.transaction!,
                  category: selectedCategory,
                  routesToPopAfterDelete: widget.routesToPopAfterDelete,
                  vapourBoundaryKey: _pageVapourKey,
                );
              },
              icon: Icon(
                appStateSettings["outlinedIcons"]
                    ? Icons.delete_outlined
                    : Icons.delete_rounded,
                color: getColor(context, "expenseAmount"),
              ),
            ),
        ],
        overlay: MinimizeKeyboardFABOverlay(isEnabled: notesInputFocused),
        staticOverlay: _buildStickyBottomBar(context),
        listWidgets: [
          if (!isDoubleColumn)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      switcher,
                      const SizedBox(height: 12),
                      heroAmount,
                      const SizedBox(height: 12),
                      primaryFields,
                      const SizedBox(height: 12),
                      detailsCard,
                      const SizedBox(height: 12),
                      advancedCard,
                      metadataFooter,
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            )
          else
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 20, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            switcher,
                            const SizedBox(height: 14),
                            heroAmount,
                            const SizedBox(height: 14),
                            detailsCard,
                            const SizedBox(height: 120),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            primaryFields,
                            const SizedBox(height: 14),
                            advancedCard,
                            metadataFooter,
                            const SizedBox(height: 120),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}

class SelectIncludeAmount extends StatelessWidget {
  const SelectIncludeAmount(
      {required this.selectedPaid, required this.onSwitched, super.key});
  final bool selectedPaid;
  final Function(bool) onSwitched;

  @override
  Widget build(BuildContext context) {
    return SettingsContainerSwitch(
      icon: selectedPaid
          ? appStateSettings["outlinedIcons"]
              ? Icons.check_circle_outlined
              : Icons.check_circle_rounded
          : appStateSettings["outlinedIcons"]
              ? Icons.cancel_outlined
              : Icons.cancel_rounded,
      title: "include-amount".tr(),
      enableBorderRadius: true,
      backgroundColor:
          Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.7),
      initialValue: selectedPaid,
      onSwitched: onSwitched,
    );
  }
}

class SelectedWalletButton extends StatelessWidget {
  const SelectedWalletButton({
    Key? key,
    required this.onTap,
    required this.selectedWalletName,
  }) : super(key: key);
  final VoidCallback onTap;
  final String selectedWalletName;
  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      borderRadius: 10,
      child: Padding(
        padding:
            const EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          children: [
            ButtonIcon(
              onTap: onTap,
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.account_balance_wallet_outlined
                  : Icons.account_balance_wallet_rounded,
              size: 41,
            ),
            SizedBox(width: 15),
            Expanded(
              child: TextFont(
                text: selectedWalletName,
                fontWeight: FontWeight.bold,
                fontSize: 26,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DateButton extends StatefulWidget {
  const DateButton({
    Key? key,
    required this.initialSelectedDate,
    required this.initialSelectedTime,
    required this.setSelectedDate,
    required this.setSelectedTime,
    this.internalPadding =
        const EdgeInsetsDirectional.only(start: 20, top: 6, bottom: 6, end: 4),
    this.timeBackgroundColor,
  }) : super(key: key);
  final DateTime initialSelectedDate;
  final TimeOfDay initialSelectedTime;
  final Function(DateTime) setSelectedDate;
  final Function(TimeOfDay) setSelectedTime;
  final EdgeInsetsDirectional internalPadding;
  final Color? timeBackgroundColor;

  @override
  State<DateButton> createState() => _DateButtonState();
}

class _DateButtonState extends State<DateButton> {
  late DateTime selectedDate = widget.initialSelectedDate;
  late TimeOfDay selectedTime = widget.initialSelectedTime;

  @override
  Widget build(BuildContext context) {
    String wordedDate = getWordedDateShortMore(selectedDate,
        includeYear: selectedDate.year != DateTime.now().year);
    String wordedDateShort = getWordedDateShort(selectedDate,
        includeYear: selectedDate.year != DateTime.now().year);

    return Tappable(
      color: Colors.transparent,
      onLongPress: () {
        if (DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day,
              selectedTime.hour,
              selectedTime.minute,
            ) !=
            DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
              DateTime.now().hour,
              DateTime.now().minute,
            )) {
          openSnackbar(
            SnackbarMessage(
              title: "date-reset".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.today_outlined
                  : Icons.today_rounded,
              description: "set-to-current-date-and-time".tr(),
            ),
          );
        }
        widget.setSelectedDate(DateTime.now());
        widget.setSelectedTime(TimeOfDay.now());
        setState(() {
          selectedDate = DateTime.now();
          selectedTime = TimeOfDay.now();
        });
      },
      onTap: () async {
        final DateTime picked =
            (await showCustomDatePicker(context, selectedDate) ?? selectedDate);
        setState(() {
          selectedDate = selectedDate.copyWith(
            year: picked.year,
            month: picked.month,
            day: picked.day,
            hour: selectedTime.hour,
            minute: selectedTime.minute,
          );
        });
        widget.setSelectedDate(selectedDate);
      },
      borderRadius: 10,
      child: Padding(
        padding: widget.internalPadding,
        child: Row(
          children: [
            IgnorePointer(
              child: ButtonIcon(
                onTap: () {},
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.calendar_month_outlined
                    : Icons.calendar_month_rounded,
                size: 41,
              ),
            ),
            SizedBox(width: 15),
            Expanded(
              child: TextFont(
                text: wordedDate,
                fontWeight: FontWeight.bold,
                fontSize: 23,
                minFontSize: 18,
                maxLines: 1,
                autoSizeText: true,
                overflowReplacement: TextFont(
                  text: wordedDateShort,
                  fontWeight: FontWeight.bold,
                  fontSize: 23,
                  minFontSize: 15,
                  maxLines: 1,
                  autoSizeText: true,
                ),
              ),
            ),
            SizedBox(width: 10),
            Tappable(
              color: Colors.transparent,
              onTap: () async {
                TimeOfDay? newTime = await showCustomTimePicker(
                  context,
                  selectedTime,
                );
                if (newTime != null) {
                  setState(() {
                    selectedTime = newTime;
                  });
                }
                widget.setSelectedTime(newTime ?? selectedTime);
              },
              borderRadius: 5,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(4),
                child: TimeDigits(
                  timeOfDay: TimeOfDay(
                    hour: selectedTime.hour,
                    minute: selectedTime.minute,
                  ),
                  backgroundColor: widget.timeBackgroundColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SelectTitle extends StatefulWidget {
  SelectTitle({
    Key? key,
    required this.setSelectedTitle,
    required this.setSelectedNote,
    required this.setSelectedCategory,
    required this.setSelectedSubCategory,
    required this.setSelectedDateTime,
    this.selectedTitle,
    this.selectedBrandId,
    this.onBrandChanged,
    this.selectedDate,
    required this.noteInputController,
    required this.setSelectedNoteController,
    this.next,
    this.disableAskForNote = false,
    this.customTitleInputWidgetBuilder,
  }) : super(key: key);
  final Function(String) setSelectedTitle;
  final Function(String) setSelectedNote;
  final Function(TransactionCategory) setSelectedCategory;
  final Function(TransactionCategory) setSelectedSubCategory;
  final Function(DateTime) setSelectedDateTime;
  final String? selectedTitle;
  final String? selectedBrandId;
  final ValueChanged<String?>? onBrandChanged;
  final DateTime? selectedDate;
  final TextEditingController noteInputController;
  final dynamic Function(String, {bool setInput}) setSelectedNoteController;
  final VoidCallback? next;
  final bool disableAskForNote;
  final Widget Function(FocusNode enterTitleFocus)?
      customTitleInputWidgetBuilder;

  @override
  _SelectTitleState createState() => _SelectTitleState();
}

class _SelectTitleState extends State<SelectTitle> {
  int selectedIndex = 0;
  String selectedText = "";
  String? _selectedBrandId;
  TransactionAssociatedTitleWithCategory? selectedAssociatedTitle;
  DateTime selectedDateTime = DateTime.now();
  bool customDateTimeSelected = false;
  bool get foundFromCategory {
    return selectedAssociatedTitle?.type == TitleType.CategoryName ||
        selectedAssociatedTitle?.type == TitleType.SubCategoryName;
  }

  FocusNode enterTitleFocus = FocusNode();

  @override
  void dispose() {
    enterTitleFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    _selectedBrandId = widget.selectedBrandId;
    selectedText = widget.selectedTitle ?? "";
    if (widget.selectedDate != null) {
      selectedDateTime = widget.selectedDate ?? DateTime.now();
      customDateTimeSelected = true;
    }

    super.initState();
  }

  void selectTitle() async {
    if (selectedAssociatedTitle?.category != null) {
      if (selectedAssociatedTitle?.type == TitleType.SubCategoryName ||
          selectedAssociatedTitle?.category.mainCategoryPk != null) {
        if (selectedAssociatedTitle!.category.mainCategoryPk != null) {
          widget.setSelectedCategory(await database.getCategoryInstance(
              selectedAssociatedTitle!.category.mainCategoryPk!));
          widget.setSelectedSubCategory(selectedAssociatedTitle!.category);
        }
      } else {
        widget.setSelectedCategory(selectedAssociatedTitle!.category);
      }

      if (foundFromCategory == false)
        widget.setSelectedTitle(selectedAssociatedTitle?.title.title ?? "");
      else
        widget.setSelectedTitle("");
    }

    popRoute(context);
    if (widget.next != null) {
      widget.next!();
    }
  }

  void resetTitleSearch() {
    setState(() {
      selectedAssociatedTitle = null;
    });
    // Update the size of the bottom sheet
    Future.delayed(Duration(milliseconds: 300), () {
      bottomSheetControllerGlobal.snapToExtent(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: customDateTimeSelected == true &&
              getPlatform() == PlatformOS.isAndroid &&
              getIsFullScreen(context)
          ? null
          : "enter-title".tr(),
      outsideExtraWidget: customDateTimeSelected
          ? null
          : OutsideExtraWidgetIconButton(
              iconData: appStateSettings["outlinedIcons"]
                  ? Icons.calendar_month_outlined
                  : Icons.calendar_month_rounded,
              onPressed: () async {
                DateTime? dateTimeSelected =
                    await selectDateAndTimeSequence(context, selectedDateTime);
                if (dateTimeSelected != null) {
                  setState(() {
                    customDateTimeSelected = true;
                    selectedDateTime = dateTimeSelected;
                  });
                  widget.setSelectedDateTime(selectedDateTime);
                }
                // Update the size of the bottom sheet
                Future.delayed(Duration(milliseconds: 100), () {
                  bottomSheetControllerGlobal.snapToExtent(0);
                  enterTitleFocus.requestFocus();
                });
              },
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedExpanded(
            expand: customDateTimeSelected,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 13),
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: 300),
                child: DateButton(
                  internalPadding: EdgeInsetsDirectional.zero,
                  key: ValueKey(selectedDateTime.toString()),
                  initialSelectedDate: selectedDateTime,
                  initialSelectedTime: TimeOfDay(
                      hour: selectedDateTime.hour,
                      minute: selectedDateTime.minute),
                  setSelectedDate: (date) {
                    selectedDateTime = date;
                    widget.setSelectedDateTime(selectedDateTime);
                    enterTitleFocus.requestFocus();
                  },
                  setSelectedTime: (time) {
                    selectedDateTime = selectedDateTime.copyWith(
                        hour: time.hour, minute: time.minute);
                    widget.setSelectedDateTime(selectedDateTime);
                    enterTitleFocus.requestFocus();
                  },
                  timeBackgroundColor: (appStateSettings["materialYou"]
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : getColor(context, "canvasContainer")),
                ),
              ),
            ),
          ),
          ...(widget.customTitleInputWidgetBuilder != null
              ? [widget.customTitleInputWidgetBuilder!(enterTitleFocus)]
              : [
                  TextInput(
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.title_outlined
                        : Icons.title_rounded,
                    initialValue: widget.selectedTitle,
                    autoFocus: true,
                    focusNode: enterTitleFocus,
                    onEditingComplete: selectTitle,
                    onChanged: (text) async {
                      selectedText = text;
                      widget.setSelectedTitle(text.trim());

                      if (text.trim() == "" || text.trim().length < 2) {
                        resetTitleSearch();
                        return;
                      }

                      TransactionAssociatedTitleWithCategory?
                          selectedTitleLocal =
                          (await database.getSimilarAssociatedTitles(
                                  title: text, limit: 1))
                              .firstOrNull;

                      if (selectedTitleLocal != null) {
                        // Update the size of the bottom sheet
                        Future.delayed(Duration(milliseconds: 100), () {
                          bottomSheetControllerGlobal.snapToExtent(0);
                        });
                        setState(() {
                          selectedAssociatedTitle = selectedTitleLocal;
                        });
                      } else {
                        resetTitleSearch();
                      }
                    },
                    labelText: "title-placeholder".tr(),
                    padding: EdgeInsetsDirectional.zero,
                  ),
                  if (widget.onBrandChanged != null)
                    AnimatedBuilder(
                      animation: widget.noteInputController,
                      builder: (context, _) {
                        final combinedQuery =
                            '$selectedText ${widget.noteInputController.text}'
                                .trim();
                        return BrandSuggestionStrip(
                          queryText: combinedQuery,
                          selectedBrandId: _selectedBrandId,
                          preferBanks: false,
                          padding: const EdgeInsetsDirectional.only(top: 10),
                          onSelect: (brand) {
                            setState(() => _selectedBrandId = brand.id);
                            widget.onBrandChanged?.call(brand.id);
                          },
                          onClear: () {
                            setState(() => _selectedBrandId = null);
                            widget.onBrandChanged?.call(null);
                          },
                          onOpenPicker: () async {
                            final res = await showBrandPickerSheet(
                              context,
                              initialBrandId: _selectedBrandId,
                              preferBanks: false,
                              initialQuery: _selectedBrandId == null
                                  ? combinedQuery
                                  : null,
                            );
                            if (!mounted || res == null) return;
                            if (res == kBrandPickerCleared) {
                              setState(() => _selectedBrandId = null);
                              widget.onBrandChanged?.call(null);
                            } else if (res is BrandItem) {
                              setState(() => _selectedBrandId = res.id);
                              widget.onBrandChanged?.call(res.id);
                            }
                          },
                        );
                      },
                    ),
                  AnimatedSizeSwitcher(
                    sizeDuration: Duration(milliseconds: 400),
                    sizeCurve: Curves.easeInOut,
                    child: selectedAssociatedTitle == null
                        ? Container(
                            key: ValueKey(0),
                          )
                        : Container(
                            key: ValueKey(
                                selectedAssociatedTitle?.category.categoryPk),
                            padding: EdgeInsetsDirectional.only(top: 13),
                            child: Tappable(
                              borderRadius: 15,
                              color: Colors.transparent,
                              onTap: () {
                                selectTitle();
                              },
                              child: Row(
                                children: [
                                  CategoryIcon(
                                    categoryPk: "-1",
                                    size: 40,
                                    category: selectedAssociatedTitle?.category,
                                    margin: EdgeInsetsDirectional.zero,
                                    onTap: () {
                                      selectTitle();
                                    },
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        TextFont(
                                          text: selectedAssociatedTitle
                                                  ?.category.name ??
                                              "",
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        !foundFromCategory
                                            ? TextFont(
                                                text: "",
                                                richTextSpan: generateSpans(
                                                  context: context,
                                                  fontSize: 16,
                                                  mainText:
                                                      selectedAssociatedTitle
                                                              ?.title.title ??
                                                          "",
                                                  boldedText:
                                                      selectedAssociatedTitle
                                                          ?.partialTitleString,
                                                ),
                                              )
                                            : Container(),
                                      ],
                                    ),
                                  )
                                ],
                              ),
                            ),
                          ),
                  ),
                  if (widget.disableAskForNote == false &&
                          getIsFullScreen(context) ||
                      appStateSettings["askForTransactionNoteWithTitle"])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 13),
                      child: Container(
                        child: TransactionNotesTextInput(
                          noteInputController: widget.noteInputController,
                          setNotesInputFocused: (isFocused) {},
                          setSelectedNoteController: (note,
                              {bool setInput = true}) {
                            widget.setSelectedNoteController(note,
                                setInput: setInput);
                          },
                        ),
                      ),
                    ),
                  // AnimatedSwitcher(
                  //   duration: Duration(milliseconds: 300),
                  //   child: CategoryIcon(
                  //     key: ValueKey(selectedCategory?.categoryPk ?? ""),
                  //     margin: EdgeInsetsDirectional.zero,
                  //     categoryPk: selectedCategory?.categoryPk ?? 0,
                  //     size: 55,
                  //     onTap: () {
                  //       openBottomSheet(
                  //         context,
                  //         PopupFramework(
                  //           title: "select-category".tr(),
                  //           child: SelectCategory(
                  //             setSelectedCategory: (TransactionCategory category) {
                  //               widget.setSelectedCategory(category);
                  //               setState(() {
                  //                 selectedCategory = category;
                  //               });
                  //             },
                  //           ),
                  //         ),
                  //       );
                  //     },
                  //   ),
                  // ),
                  SizedBox(height: 15),
                  widget.next != null
                      ? Button(
                          label: "select-category".tr(),
                          onTap: () {
                            popRoute(context);
                            if (widget.next != null) {
                              widget.next!();
                            }
                          },
                        )
                      : SizedBox.shrink(),
                ])
        ],
      ),
    );
  }
}

// class SelectTag extends StatefulWidget {
//   SelectTag({Key? key, this.setSelectedCategory}) : super(key: key);
//   final Function(TransactionCategoryOld)? setSelectedCategory;

//   @override
//   _SelectTagState createState() => _SelectTagState();
// }

// class _SelectTagState extends State<SelectTag> {
//   int selectedIndex = 0;
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsetsDirectional.only(bottom: 8.0),
//       child: Center(
//         child: Wrap(
//           alignment: WrapAlignment.center,
//           spacing: 10,
//           children: listTag()
//               .asMap()
//               .map(
//                 (index, tag) => MapEntry(
//                   index,
//                   TagIcon(
//                     tag: tag,
//                     size: 17,
//                     onTap: () {},
//                   ),
//                 ),
//               )
//               .values
//               .toList(),
//         ),
//       ),
//     );
//   }
// }

class SelectText extends StatefulWidget {
  SelectText({
    Key? key,
    required this.setSelectedText,
    this.selectedText,
    this.labelText = "",
    this.next,
    this.nextWithInput,
    this.placeholder,
    this.icon,
    this.autoFocus = true,
    this.readOnly = false,
    this.textCapitalization = TextCapitalization.none,
    this.requestLateAutoFocus = false,
    this.popContext = true,
    this.popContextWhenSet = false,
    this.inputFormatters,
    this.backgroundColor,
    this.widgetBeside,
    required this.buttonLabel,
    this.maxLength,
    this.enableButton = true,
  }) : super(key: key);
  final Function(String) setSelectedText;
  final String? selectedText;
  final VoidCallback? next;
  final Function(String)? nextWithInput;
  final String labelText;
  final String? placeholder;
  final IconData? icon;
  final bool autoFocus;
  final bool readOnly;
  final TextCapitalization textCapitalization;
  final bool requestLateAutoFocus;
  final bool popContext;
  final bool popContextWhenSet;
  final List<TextInputFormatter>? inputFormatters;
  final Color? backgroundColor;
  final Widget? widgetBeside;
  final String? buttonLabel;
  final int? maxLength;
  final bool enableButton;

  @override
  _SelectTextState createState() => _SelectTextState();
}

class _SelectTextState extends State<SelectText> {
  String? input = "";
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    input = widget.selectedText;
    _focusNode = new FocusNode();
    if (widget.requestLateAutoFocus)
      Future.delayed(Duration(milliseconds: 250), () {
        if (mounted) _focusNode.requestFocus();
      });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  onEditingComplete() {
    widget.setSelectedText(input ?? "");
    if (widget.popContext) {
      popRoute(context, input);
    }
    if (widget.next != null) {
      widget.next!();
    }
    if (widget.nextWithInput != null) {
      widget.nextWithInput!(input ?? "");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextInput(
                maxLength: widget.maxLength,
                backgroundColor: widget.backgroundColor,
                inputFormatters: widget.inputFormatters,
                focusNode: _focusNode,
                textCapitalization: widget.textCapitalization,
                icon: widget.icon != null
                    ? widget.icon
                    : appStateSettings["outlinedIcons"]
                        ? Icons.title_outlined
                        : Icons.title_rounded,
                initialValue: widget.selectedText,
                autoFocus: widget.autoFocus,
                readOnly: widget.readOnly,
                onEditingComplete: onEditingComplete,
                onChanged: (text) {
                  input = text;
                  widget.setSelectedText(input!);
                  if (widget.popContextWhenSet) {
                    popRoute(context, input);
                  }
                },
                labelText: widget.placeholder ?? widget.labelText,
                padding: EdgeInsetsDirectional.zero,
              ),
            ),
            if (widget.widgetBeside != null) widget.widgetBeside!,
          ],
        ),
        SizedBox(
          height: widget.buttonLabel != null ? 15 : 5,
        ),
        if (widget.buttonLabel != null)
          Button(
            label: widget.buttonLabel ?? "",
            onTap: onEditingComplete,
            disabled: !widget.enableButton,
          ),
      ],
    );
  }
}

class EnterTextButton extends StatefulWidget {
  const EnterTextButton({
    Key? key,
    required this.title,
    required this.placeholder,
    this.defaultValue,
    required this.setSelectedText,
    this.icon,
  }) : super(key: key);

  final String title;
  final String placeholder;
  final String? defaultValue;
  final Function(String) setSelectedText;
  final IconData? icon;

  @override
  State<EnterTextButton> createState() => _EnterTextButtonState();
}

class _EnterTextButtonState extends State<EnterTextButton> {
  late TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    if (widget.defaultValue != null) {
      _textController = new TextEditingController(text: widget.defaultValue);
    }
  }

  @override
  void dispose() {
    if (widget.defaultValue != null) {
      _textController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 19),
      child: Tappable(
        color: getColor(context, "canvasContainer"),
        onTap: () {
          openBottomSheet(
            context,
            popupWithKeyboard: true,
            PopupFramework(
              title: widget.title,
              child: SelectText(
                setSelectedText: (text) {
                  setTextInput(_textController, text);
                  widget.setSelectedText(text);
                },
                labelText: widget.title,
                selectedText: _textController.text,
                placeholder: widget.placeholder,
                buttonLabel: null,
              ),
            ),
          );
        },
        borderRadius: 15,
        child: IgnorePointer(
          child: TextInput(
            padding: EdgeInsetsDirectional.zero,
            readOnly: true,
            labelText: widget.placeholder,
            icon: widget.icon,
            controller: _textController,
          ),
        ),
      ),
    );
  }
}

Future<bool> addAssociatedTitles(
    String selectedTitle, TransactionCategory selectedCategory) async {
  if (appStateSettings["autoAddAssociatedTitles"]) {
    try {
      TransactionAssociatedTitleWithCategory? foundTitle =
          (await database.getSimilarAssociatedTitles(
        title: selectedTitle,
        limit: 1,
      ))
              .firstOrNull;

      if (foundTitle?.type == TitleType.CategoryName ||
          foundTitle?.type == TitleType.SubCategoryName) {
        return false;
      }

      print("Found associated title: " + foundTitle.toString());

      if (foundTitle != null &&
          (foundTitle.category.categoryPk == selectedCategory.categoryPk ||
              foundTitle.category.mainCategoryPk ==
                  selectedCategory.categoryPk) &&
          (foundTitle.partialTitleString?.trim() == selectedTitle.trim() ||
              (foundTitle.partialTitleString == null &&
                  foundTitle.title.title.trim() == selectedTitle.trim()))) {
        // If there is an existing title, move to top
        print("Already has this title, moving to top");

        // This is more efficient than shifting the associated title since this uses batching
        await database.deleteAssociatedTitle(
            foundTitle.title.associatedTitlePk, foundTitle.title.order);
        int length = await database.getAmountOfAssociatedTitles();
        await database.createOrUpdateAssociatedTitle(
            foundTitle.title.copyWith(order: length));
        return true;
      } else {
        // If there is no existing title, create one
        print("Creating new associated title");
        int length = await database.getAmountOfAssociatedTitles();
        await database.createOrUpdateAssociatedTitle(
          insert: true,
          TransactionAssociatedTitle(
            associatedTitlePk: "-1",
            categoryFk: selectedCategory.categoryPk,
            isExactMatch: false,
            title: selectedTitle.trim(),
            dateCreated: DateTime.now(),
            dateTimeModified: null,
            order: length,
          ),
        );
      }
    } catch (e) {
      print("Error adding associated title: " + e.toString());
    }
  }
  return true;
}

class SelectAddedBudget extends StatefulWidget {
  const SelectAddedBudget({
    required this.setSelectedBudget,
    this.selectedBudgetPk,
    this.extraHorizontalPadding,
    this.wrapped,
    this.horizontalBreak,
    super.key,
  });
  final Function(Budget?, {bool isSharedBudget}) setSelectedBudget;
  final String? selectedBudgetPk;
  final double? extraHorizontalPadding;
  final bool? wrapped;
  final bool? horizontalBreak;

  @override
  State<SelectAddedBudget> createState() => _SelectAddedBudgetState();
}

class _SelectAddedBudgetState extends State<SelectAddedBudget> {
  late String? selectedBudgetPk = widget.selectedBudgetPk;

  @override
  void didUpdateWidget(covariant SelectAddedBudget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (selectedBudgetPk != widget.selectedBudgetPk) {
      setState(() {
        selectedBudgetPk = widget.selectedBudgetPk;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Budget>>(
      stream: database.watchAllAddableBudgets(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          if (snapshot.data!.length <= 0) return Container();
          return HorizontalBreakAbove(
            enabled:
                enableDoubleColumn(context) && widget.horizontalBreak == true,
            child: Padding(
                padding: const EdgeInsetsDirectional.only(top: 5),
                child: SelectChips(
                  allowMultipleSelected: false,
                  wrapped: widget.wrapped ?? enableDoubleColumn(context),
                  extraHorizontalPadding: widget.extraHorizontalPadding,
                  onLongPress: (Budget? item) {
                    pushRoute(
                      context,
                      AddBudgetPage(
                        budget: item,
                        routesToPopAfterDelete:
                            RoutesToPopAfterDelete.PreventDelete,
                      ),
                    );
                  },
                  extraWidgetAfter: SelectChipsAddButtonExtraWidget(
                    openPage: AddBudgetPage(
                      isAddedOnlyBudget: true,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                    ),
                  ),
                  items: [null, ...snapshot.data!],
                  getLabel: (Budget? item) {
                    return item?.name ?? "no-budget".tr();
                  },
                  onSelected: (Budget? item) {
                    widget.setSelectedBudget(
                      item,
                      isSharedBudget: item?.sharedKey != null,
                    );
                    setState(() {
                      selectedBudgetPk = item?.budgetPk;
                    });
                  },
                  getSelected: (Budget? item) {
                    return selectedBudgetPk == item?.budgetPk;
                  },
                  getCustomBorderColor: (Budget? item) {
                    return dynamicPastel(
                      context,
                      lightenPastel(
                        HexColor(
                          item?.colour,
                          defaultColor: Theme.of(context).colorScheme.primary,
                        ),
                        amount: 0.3,
                      ),
                      amount: 0.4,
                    );
                  },
                )),
          );
        } else {
          return Container();
        }
      },
    );
  }
}

class SelectObjective extends StatefulWidget {
  const SelectObjective({
    required this.setSelectedObjective,
    this.selectedObjectivePk,
    this.extraHorizontalPadding,
    this.wrapped,
    this.horizontalBreak = false,
    required this.objectiveType,
    this.setSelectedIncome,
    super.key,
  });
  final Function(String?) setSelectedObjective;
  final String? selectedObjectivePk;
  final double? extraHorizontalPadding;
  final bool? wrapped;
  final bool horizontalBreak;
  final ObjectiveType objectiveType;
  final Function(bool isIncome)? setSelectedIncome;

  @override
  State<SelectObjective> createState() => _SelectObjectiveState();
}

class _SelectObjectiveState extends State<SelectObjective> {
  late String? selectedObjectivePk = widget.selectedObjectivePk;

  @override
  void didUpdateWidget(covariant SelectObjective oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (selectedObjectivePk != widget.selectedObjectivePk) {
      setState(() {
        selectedObjectivePk = widget.selectedObjectivePk;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Objective>>(
      stream: database.watchAllObjectives(
          objectiveType: widget.objectiveType, archivedLast: true),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          if (snapshot.data!.length <= 0) return Container();
          return HorizontalBreakAbove(
            enabled:
                enableDoubleColumn(context) && widget.horizontalBreak == true,
            child: Padding(
                padding: const EdgeInsetsDirectional.only(top: 5),
                child: SelectChips(
                  allowMultipleSelected: false,
                  wrapped: widget.wrapped ?? enableDoubleColumn(context),
                  extraHorizontalPadding: widget.extraHorizontalPadding,
                  onLongPress: (Objective? item) {
                    pushRoute(
                      context,
                      AddObjectivePage(
                        objective: item,
                        routesToPopAfterDelete:
                            RoutesToPopAfterDelete.PreventDelete,
                        objectiveType: widget.objectiveType,
                      ),
                    );
                  },
                  extraWidgetAfter: SelectChipsAddButtonExtraWidget(
                    openPage: AddObjectivePage(
                      objectiveType: widget.objectiveType,
                      routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                    ),
                  ),
                  items: [null, ...snapshot.data!],
                  getLabel: (Objective? item) {
                    return item?.name ??
                        (widget.objectiveType == ObjectiveType.loan
                            ? "no-loan".tr()
                            : "no-goal".tr());
                  },
                  onSelected: (Objective? item) {
                    widget.setSelectedObjective(
                      item?.objectivePk,
                    );
                    if (item?.type == ObjectiveType.loan &&
                        widget.setSelectedIncome != null) {
                      widget.setSelectedIncome!(item?.income ?? false);
                    }
                    setState(() {
                      selectedObjectivePk = item?.objectivePk;
                    });
                  },
                  getSelected: (Objective? item) {
                    return selectedObjectivePk == item?.objectivePk;
                  },
                  getCustomBorderColor: (Objective? item) {
                    return dynamicPastel(
                      context,
                      lightenPastel(
                        HexColor(
                          item?.colour,
                          defaultColor: Theme.of(context).colorScheme.primary,
                        ),
                        amount: 0.3,
                      ),
                      amount: 0.4,
                    );
                  },
                )),
          );
        } else {
          return Container();
        }
      },
    );
  }
}

class SelectExcludeBudget extends StatefulWidget {
  const SelectExcludeBudget({
    required this.setSelectedExcludedBudgets,
    this.selectedExcludedBudgetPks,
    this.extraHorizontalPadding,
    this.wrapped,
    super.key,
  });
  final Function(List<String>?) setSelectedExcludedBudgets;
  final List<String>? selectedExcludedBudgetPks;
  final double? extraHorizontalPadding;
  final bool? wrapped;

  @override
  State<SelectExcludeBudget> createState() => _SelectExcludeBudgetState();
}

class _SelectExcludeBudgetState extends State<SelectExcludeBudget> {
  late List<String> selectedExcludedBudgetPks =
      widget.selectedExcludedBudgetPks ?? [];

  @override
  void didUpdateWidget(covariant SelectExcludeBudget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (selectedExcludedBudgetPks != widget.selectedExcludedBudgetPks) {
      setState(() {
        selectedExcludedBudgetPks = widget.selectedExcludedBudgetPks ?? [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Budget>>(
      stream: database.watchAllNonAddableBudgets(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          if (snapshot.data!.length <= 0)
            return Padding(
              padding: const EdgeInsetsDirectional.only(
                  start: 17, end: 17, top: 6, bottom: 15),
              child: Row(
                children: [
                  TextFont(
                    text: "no-budgets-found".tr(),
                    fontSize: 15,
                    textAlign: TextAlign.start,
                  ),
                ],
              ),
            );
          return Padding(
              padding: const EdgeInsetsDirectional.only(top: 5),
              child: SelectChips(
                wrapped: widget.wrapped ?? enableDoubleColumn(context),
                extraHorizontalPadding: widget.extraHorizontalPadding,
                onLongPress: (Budget item) {
                  pushRoute(
                    context,
                    AddBudgetPage(
                      budget: item,
                      routesToPopAfterDelete:
                          RoutesToPopAfterDelete.PreventDelete,
                    ),
                  );
                },
                extraWidgetAfter: SelectChipsAddButtonExtraWidget(
                  openPage: AddBudgetPage(
                    routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                  ),
                ),
                items: snapshot.data!,
                getLabel: (Budget item) {
                  return item.name;
                },
                onSelected: (Budget item) {
                  // widget.setSelectedBudget(
                  //   item,
                  //   isSharedBudget: item?.sharedKey != null,
                  // );
                  // setState(() {
                  //   selectedBudgetPk = item?.budgetPk;
                  // });
                  if (selectedExcludedBudgetPks.contains(item.budgetPk)) {
                    selectedExcludedBudgetPks.remove(item.budgetPk);
                  } else {
                    selectedExcludedBudgetPks.add(item.budgetPk);
                  }
                  widget.setSelectedExcludedBudgets(selectedExcludedBudgetPks);
                },
                getSelected: (Budget item) {
                  return (selectedExcludedBudgetPks).contains(item.budgetPk);
                },
                getCustomBorderColor: (Budget? item) {
                  return dynamicPastel(
                    context,
                    lightenPastel(
                      HexColor(
                        item?.colour,
                        defaultColor: Theme.of(context).colorScheme.primary,
                      ),
                      amount: 0.3,
                    ),
                    amount: 0.4,
                  );
                },
              ));
        } else {
          return Container();
        }
      },
    );
  }
}

class HorizontalBreakAbove extends StatelessWidget {
  const HorizontalBreakAbove({
    required this.child,
    this.enabled = true,
    this.padding = const EdgeInsetsDirectional.symmetric(vertical: 10),
    super.key,
  });
  final Widget child;
  final bool enabled;
  final EdgeInsetsDirectional padding;

  @override
  Widget build(BuildContext context) {
    if (enabled == false) return child;
    return Column(
      children: [
        // Divider(indent: 10, endIndent: 10),
        HorizontalBreak(padding: padding),
        child,
      ],
    );
  }
}

class HorizontalBreak extends StatelessWidget {
  const HorizontalBreak(
      {this.padding = const EdgeInsetsDirectional.symmetric(vertical: 10),
      this.color,
      super.key});
  final EdgeInsetsDirectional padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: padding,
      height: 2,
      decoration: BoxDecoration(
        color: color ?? getColor(context, "dividerColor"),
        borderRadius: BorderRadiusDirectional.all(Radius.circular(15)),
      ),
    );
  }
}

void deleteTransactionPopup(
  BuildContext context, {
  required Transaction transaction,
  required TransactionCategory? category,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
  GlobalKey? vapourBoundaryKey,
}) async {
  String? transactionName =
      await getTransactionLabel(transaction, category: category);
  DeletePopupAction? action = await openDeletePopup(
    context,
    title: "delete-transaction-question".tr(),
    subtitle: transactionName,
    enableVapour: false,
  );
  if (action == DeletePopupAction.Delete) {
    if (vapourBoundaryKey != null && context.mounted) {
      await triggerVapourDissolve(context, vapourBoundaryKey);
    } else if (context.mounted) {
      await triggerVapourDissolveForTransactions(
        context,
        [transaction.transactionPk],
      );
    }
    await checkToDeleteCloselyRelatedBalanceCorrectionTransaction(context,
        transaction: transaction);
    if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
      popAllRoutes(context);
    } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
      popRoute(context);
    }
    openLoadingPopupTryCatch(() async {
      await database.deleteTransaction(transaction.transactionPk);
      openSnackbar(
        SnackbarMessage(
          title: "deleted-transaction".tr(),
          icon: Icons.delete,
          description: transactionName,
        ),
      );
    });
  }
}

Future checkToDeleteCloselyRelatedBalanceCorrectionTransaction(
  BuildContext context, {
  required Transaction transaction,
}) async {
  if (transaction.categoryFk == "0") {
    Transaction? closelyRelatedTransferCorrectionTransaction = await database
        .getCloselyRelatedBalanceCorrectionTransaction(transaction);
    if (closelyRelatedTransferCorrectionTransaction != null) {
      await openPopup(
        context,
        title: "delete-both-transfers-question".tr(),
        description: "delete-both-transfers-question-description".tr(),
        descriptionWidget: IgnorePointer(
          child: Column(
            children: [
              HorizontalBreak(
                  padding: EdgeInsetsDirectional.only(top: 15, bottom: 10)),
              TransactionEntry(
                useHorizontalPaddingConstrained: false,
                openPage: Container(),
                transaction: transaction,
                containerColor: Theme.of(context)
                    .colorScheme
                    .secondaryContainer
                    .withOpacity(0.4),
                customPadding: EdgeInsetsDirectional.zero,
              ),
              SizedBox(height: 5),
              TransactionEntry(
                useHorizontalPaddingConstrained: false,
                openPage: Container(),
                transaction: closelyRelatedTransferCorrectionTransaction,
                containerColor: Colors.transparent,
                customPadding: EdgeInsetsDirectional.zero,
              ),
            ],
          ),
        ),
        onCancel: () {
          popRoute(context);
        },
        onCancelLabel: "only-current".tr(),
        onSubmit: () async {
          openLoadingPopupTryCatch(() async {
            await database.deleteTransaction(
                closelyRelatedTransferCorrectionTransaction.transactionPk);
          });
          popRoute(context);
        },
        onSubmitLabel: "delete-both".tr(),
      );
    }
  }
}

Future deleteTransactionsPopup(
  BuildContext context, {
  required List<String> transactionPks,
  required RoutesToPopAfterDelete routesToPopAfterDelete,
}) async {
  DeletePopupAction? action = await openDeletePopup(
    context,
    title: "delete-selected-transactions".tr(),
    subtitle: transactionPks.length.toString() +
        " " +
        (transactionPks.length == 1
            ? "transaction".tr().toLowerCase()
            : "transactions".tr().toLowerCase()),
    enableVapour: false,
  );
  if (action == DeletePopupAction.Delete) {
    if (context.mounted) {
      await triggerVapourDissolveForTransactions(context, transactionPks);
    }
    if (routesToPopAfterDelete == RoutesToPopAfterDelete.All) {
      popAllRoutes(context);
    } else if (routesToPopAfterDelete == RoutesToPopAfterDelete.One) {
      popRoute(context);
    }
    openLoadingPopupTryCatch(() async {
      await database.deleteTransactions(transactionPks);
      openSnackbar(
        SnackbarMessage(
          title: "deleted-transactions".tr(),
          icon: Icons.delete,
          description: transactionPks.length.toString() +
              " " +
              (transactionPks.length == 1
                  ? "transaction".tr().toLowerCase()
                  : "transactions".tr().toLowerCase()),
        ),
      );
    });
  }
  return action;
}

class SelectTransactionTypePopup extends StatelessWidget {
  const SelectTransactionTypePopup({
    required this.setTransactionType,
    this.selectedTransactionType,
    this.onlyShowOneTransactionType,
    this.transactionTypesToShow,
    super.key,
  });
  final Function(TransactionSpecialType? transactionType) setTransactionType;
  final TransactionSpecialType? selectedTransactionType;
  final TransactionSpecialType? onlyShowOneTransactionType;
  final List<dynamic>? transactionTypesToShow;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (onlyShowOneTransactionType == null)
          TransactionTypeInfoEntry(
            selectedTransactionType: selectedTransactionType,
            setTransactionType: setTransactionType,
            transactionTypesToShow: transactionTypesToShow,
            transactionType: null,
            title: "default".tr(),
            onTap: () {
              setTransactionType(null);
              popRoute(context);
            },
            icon: appStateSettings["outlinedIcons"]
                ? Icons.check_circle_outlined
                : Icons.check_circle_rounded,
          ),
        TransactionTypeInfoEntry(
          selectedTransactionType: selectedTransactionType,
          setTransactionType: setTransactionType,
          transactionTypesToShow: transactionTypesToShow,
          transactionType: TransactionSpecialType.upcoming,
          title: "upcoming".tr(),
          childrenDescription: [
            ListItem(
              "upcoming-transaction-type-description-1".tr(),
            ),
            ListItem(
              "upcoming-transaction-type-description-2".tr(),
            ),
          ],
          onlyShowOneTransactionType: onlyShowOneTransactionType,
        ),
        TransactionTypeInfoEntry(
          selectedTransactionType: selectedTransactionType,
          setTransactionType: setTransactionType,
          transactionTypesToShow: transactionTypesToShow,
          transactionType: TransactionSpecialType.subscription,
          title: "subscription".tr(),
          childrenDescription: [
            ListItem(
              "subscription-transaction-type-description-1".tr(),
            ),
            ListItem(
              "subscription-transaction-type-description-2".tr(),
            ),
            ListItem(
              // Indicating the next one will be auto created when current marked as paid
              "repetitive-transaction-type-description-3".tr(),
            ),
          ],
          onlyShowOneTransactionType: onlyShowOneTransactionType,
        ),
        TransactionTypeInfoEntry(
          selectedTransactionType: selectedTransactionType,
          setTransactionType: setTransactionType,
          transactionTypesToShow: transactionTypesToShow,
          transactionType: TransactionSpecialType.repetitive,
          title: "repetitive".tr(),
          childrenDescription: [
            ListItem(
              "repetitive-transaction-type-description-1".tr(),
            ),
            ListItem(
              // Indicating the next one will be auto created when current marked as paid
              "repetitive-transaction-type-description-2".tr(),
            ),
            ListItem(
              "repetitive-transaction-type-description-3".tr(),
            ),
          ],
          onlyShowOneTransactionType: onlyShowOneTransactionType,
        ),
        TransactionTypeInfoEntry(
          selectedTransactionType: selectedTransactionType,
          setTransactionType: setTransactionType,
          transactionTypesToShow: transactionTypesToShow,
          transactionType: TransactionSpecialType.credit,
          title: "lent".tr(),
          childrenDescription: [
            ListItem(
              "lent-transaction-type-description-1".tr(),
            ),
            ListItem(
              "lent-transaction-type-description-2".tr(),
            ),
          ],
          onlyShowOneTransactionType: onlyShowOneTransactionType,
        ),
        TransactionTypeInfoEntry(
          selectedTransactionType: selectedTransactionType,
          setTransactionType: setTransactionType,
          transactionTypesToShow: transactionTypesToShow,
          transactionType: TransactionSpecialType.debt,
          title: "borrowed".tr(),
          childrenDescription: [
            ListItem(
              "borrowed-transaction-type-description-1".tr(),
            ),
            ListItem(
              "borrowed-transaction-type-description-2".tr(),
            ),
          ],
          onlyShowOneTransactionType: onlyShowOneTransactionType,
        ),
        SizedBox(height: 13),
        Tappable(
          color: appStateSettings["materialYou"] == true
              ? dynamicPastel(
                  context,
                  Theme.of(context).colorScheme.secondaryContainer,
                  amount: 0.5,
                )
              : getColor(context, "canvasContainer"),
          borderRadius: getPlatform() == PlatformOS.isIOS ? 10 : 15,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(vertical: 15),
            child: Column(
              children: [
                SizedBox(height: 8),
                Padding(
                  padding:
                      const EdgeInsetsDirectional.symmetric(horizontal: 20),
                  child: TextFont(
                    maxLines: 5,
                    fontSize: 16,
                    textAlign: TextAlign.center,
                    text: "mark-transaction-help-description".tr(),
                  ),
                ),
                SizedBox(height: 18),
                IgnorePointer(
                  child: TransactionEntry(
                    highlightActionButton: true,
                    useHorizontalPaddingConstrained: false,
                    openPage: Container(),
                    containerColor: Theme.of(context)
                        .colorScheme
                        .background
                        .withOpacity(0.5),
                    transaction: Transaction(
                      transactionPk: "-1",
                      name: "",
                      amount: 100,
                      note: "",
                      categoryFk: "-1",
                      walletFk: appStateSettings["selectedWalletPk"],
                      dateCreated: DateTime.now(),
                      income: false,
                      paid: false,
                      skipPaid: false,
                      type: TransactionSpecialType.upcoming,
                    ),
                  ),
                ),
                SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (TransactionSpecialType type
                        in TransactionSpecialType.values)
                      IgnorePointer(
                        child: TransactionEntryActionButton(
                          padding:
                              EdgeInsetsDirectional.symmetric(horizontal: 6),
                          allowOpenIntoObjectiveLoanPage: false,
                          transaction: Transaction(
                            transactionPk: "-1",
                            name: "",
                            amount: 0,
                            note: "",
                            categoryFk: "-1",
                            subCategoryFk: null,
                            walletFk: "",
                            dateCreated: DateTime.now(),
                            income: false,
                            paid: [
                              TransactionSpecialType.credit,
                              TransactionSpecialType.debt
                            ].contains(type)
                                ? true
                                : false,
                            skipPaid: false,
                            type: type,
                          ),
                          iconColor: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class TransactionTypeInfoEntry extends StatelessWidget {
  final Function(TransactionSpecialType? transactionType) setTransactionType;
  final TransactionSpecialType? selectedTransactionType;
  final List<Widget>? childrenDescription;
  final String title;
  final IconData? icon;
  final TransactionSpecialType? transactionType;
  final TransactionSpecialType? onlyShowOneTransactionType;
  final VoidCallback? onTap;
  final List<dynamic>? transactionTypesToShow;

  TransactionTypeInfoEntry({
    Key? key,
    required this.setTransactionType,
    required this.selectedTransactionType,
    this.childrenDescription,
    required this.title,
    this.icon,
    required this.transactionType,
    this.onlyShowOneTransactionType,
    this.onTap,
    this.transactionTypesToShow,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (transactionTypesToShow?.contains(transactionType) == false)
      return SizedBox.shrink();
    if (onlyShowOneTransactionType == null ||
        onlyShowOneTransactionType == transactionType) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: 13),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButtonStacked(
                filled: selectedTransactionType == transactionType,
                alignStart: true,
                alignBeside: true,
                padding: EdgeInsetsDirectional.symmetric(
                    horizontal: 20, vertical: 20),
                text: title,
                iconData: icon ?? getTransactionTypeIcon(transactionType),
                onTap: onTap ??
                    () {
                      setTransactionType(transactionType);
                      popRoute(context);
                    },
                afterWidget: childrenDescription == null
                    ? null
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: childrenDescription ?? [],
                      ),
              ),
            ),
          ],
        ),
      );
    } else {
      return SizedBox.shrink();
    }
  }
}

class MainAndSubcategory {
  MainAndSubcategory(
      {this.main, this.sub, this.ignoredSubcategorySelection = false});

  TransactionCategory? main;
  TransactionCategory? sub;
  bool ignoredSubcategorySelection;

  @override
  String toString() {
    return 'main: $main, sub: $sub, ignoredSubcategorySelection: $ignoredSubcategorySelection';
  }
}

// ignoredSubcategorySelection is true if the subcategory is skipped
Future<MainAndSubcategory> selectCategorySequence(
  BuildContext context, {
  Widget? extraWidgetAfter,
  Widget? extraWidgetBefore,
  bool? skipIfSet,
  required TransactionCategory? selectedCategory,
  required Function(TransactionCategory)? setSelectedCategory,
  required TransactionCategory? selectedSubCategory,
  required Function(TransactionCategory?)? setSelectedSubCategory,
  Function(bool?)? setSelectedIncome,
  required bool?
      selectedIncomeInitial, // if this is null, always show all categories
  String? subtitle,
  bool allowReorder = true,
}) async {
  MainAndSubcategory mainAndSubcategory = MainAndSubcategory();
  dynamic result = await openBottomSheet(
    context,
    SelectCategoryWithIncomeExpenseSelector(
      subtitle: subtitle,
      extraWidgetAfter: extraWidgetAfter,
      extraWidgetBefore: extraWidgetBefore,
      skipIfSet: skipIfSet,
      selectedCategory: selectedCategory,
      setSelectedCategory: setSelectedCategory,
      selectedSubCategory: selectedSubCategory,
      setSelectedSubCategory: setSelectedSubCategory,
      setSelectedIncome: setSelectedIncome,
      selectedIncomeInitial: selectedIncomeInitial,
      allowReorder: allowReorder,
    ),
  );
  if (result != null && result is TransactionCategory) {
    mainAndSubcategory.main = result;
    int subCategoriesOfMain = await database
        .getAmountOfSubCategories(mainAndSubcategory.main!.categoryPk);
    if (subCategoriesOfMain > 0) {
      dynamic result2 = await openBottomSheet(
        context,
        PopupFramework(
          title: "select-subcategory".tr(),
          child: SelectCategory(
            skipIfSet: skipIfSet,
            selectedCategory: selectedSubCategory,
            setSelectedCategory: setSelectedSubCategory,
            mainCategoryPks: [mainAndSubcategory.main!.categoryPk],
            allowRearrange: false,
            header: [
              LayoutBuilder(builder: (context, constraints) {
                return Column(
                  children: [
                    Tappable(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      onTap: () {
                        if (setSelectedSubCategory != null)
                          setSelectedSubCategory(null);
                        popRoute(context, false);
                      },
                      borderRadius: 18,
                      child: Container(
                        height: constraints.maxWidth < 70
                            ? constraints.maxWidth
                            : 66,
                        width: constraints.maxWidth < 70
                            ? constraints.maxWidth
                            : 66,
                        child: Center(
                          child: Icon(
                            appStateSettings["outlinedIcons"]
                                ? Icons.block_outlined
                                : Icons.block_rounded,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      margin: EdgeInsetsDirectional.only(top: 2),
                      child: Center(
                        child: TextFont(
                          textAlign: TextAlign.center,
                          text: "none".tr(),
                          fontSize: 10,
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      );
      if (result2 is TransactionCategory) {
        mainAndSubcategory.sub = result2;
      }
      if (result2 == null) {
        mainAndSubcategory.ignoredSubcategorySelection = true;
      }
      if (result2 == false) {
        return mainAndSubcategory;
      }
    }
  }
  return mainAndSubcategory;
}

class SelectCategoryWithIncomeExpenseSelector extends StatefulWidget {
  const SelectCategoryWithIncomeExpenseSelector({
    required this.extraWidgetAfter,
    required this.extraWidgetBefore,
    required this.skipIfSet,
    required this.selectedCategory,
    required this.setSelectedCategory,
    required this.selectedSubCategory,
    required this.setSelectedSubCategory,
    required this.setSelectedIncome,
    required this.selectedIncomeInitial,
    this.allowReorder = true,
    this.subtitle,
    super.key,
  });

  final Widget? extraWidgetAfter;
  final Widget? extraWidgetBefore;
  final bool? skipIfSet;
  final TransactionCategory? selectedCategory;
  final Function(TransactionCategory)? setSelectedCategory;
  final TransactionCategory? selectedSubCategory;
  final Function(TransactionCategory?)? setSelectedSubCategory;
  final Function(bool?)? setSelectedIncome;
  final bool? selectedIncomeInitial;
  final bool allowReorder;
  final String? subtitle;

  @override
  State<SelectCategoryWithIncomeExpenseSelector> createState() =>
      _SelectCategoryWithIncomeExpenseSelectorState();
}

class _SelectCategoryWithIncomeExpenseSelectorState
    extends State<SelectCategoryWithIncomeExpenseSelector> {
  late bool? selectedIncome =
      appStateSettings["showAllCategoriesWhenSelecting"] == true
          ? null
          : widget.selectedIncomeInitial;

  void setSelectedIncome(bool? value) {
    if (widget.setSelectedIncome != null) widget.setSelectedIncome!(value);
    setState(() {
      selectedIncome = value;
    });
    Future.delayed(Duration(milliseconds: 100), () {
      bottomSheetControllerGlobal.snapToExtent(0,
          duration: Duration(milliseconds: 400));
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: widget.setSelectedIncome == null ? "select-category".tr() : null,
      subtitle: widget.subtitle,
      hasPadding: false,
      outsideExtraWidget: widget.setSelectedIncome != null
          // Hide option to rearrange because income/expense selector is shown
          ? null
          : CustomPopupMenuButton(
              showButtons: false,
              keepOutFirst: false,
              buttonPadding: getPlatform() == PlatformOS.isIOS ? 15 : 20,
              items: [
                if (widget.selectedIncomeInitial != null)
                  DropdownItemMenu(
                    id: "toggle-selected-income",
                    label: selectedIncome == null
                        ? (widget.selectedIncomeInitial == true
                            ? "only-income-categories".tr()
                            : "only-expense-categories".tr())
                        : "show-all-categories".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.grid_on_outlined
                        : Icons.grid_on_rounded,
                    action: () {
                      if (selectedIncome == null) {
                        setSelectedIncome(widget.selectedIncomeInitial);
                        updateSettings("showAllCategoriesWhenSelecting", false,
                            updateGlobalState: false);
                      } else {
                        setSelectedIncome(null);
                        updateSettings("showAllCategoriesWhenSelecting", true,
                            updateGlobalState: false);
                      }
                    },
                  ),
                if (widget.allowReorder)
                  DropdownItemMenu(
                    id: "reorder-categories",
                    label: "reorder-categories".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.flip_to_front_outlined
                        : Icons.flip_to_front_rounded,
                    action: () async {
                      popRoute(context);
                      openBottomSheet(context, ReorderCategoriesPopup());
                    },
                  ),
              ],
            ),
      child: Column(
        children: [
          if (widget.extraWidgetBefore != null) widget.extraWidgetBefore!,
          if (widget.setSelectedIncome != null)
            IncomeExpenseButtonSelector(setSelectedIncome: (value) {
              setSelectedIncome(value);
            }),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 18, end: 18),
            child: SelectCategory(
              skipIfSet: widget.skipIfSet,
              selectedCategory: widget.selectedCategory,
              setSelectedCategory: widget.setSelectedCategory,
              selectedIncome: selectedIncome,
              allowRearrange: false,
              // selectedIncome == null && widget.selectedIncomeInitial == null,
            ),
          ),
          if (widget.extraWidgetAfter != null) widget.extraWidgetAfter!,
        ],
      ),
    );
  }
}

class ReorderCategoriesPopup extends StatelessWidget {
  const ReorderCategoriesPopup({super.key});

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: "reorder-categories".tr(),
      subtitle: "drag-and-drop-categories-to-rearrange".tr(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 8.0),
            child: SelectCategory(
              skipIfSet: false,
              selectedIncome: null, // needs to be null
              addButton: false,
            ),
          ),
          Button(
            label: "done".tr(),
            onTap: () {
              popRoute(context);
            },
          )
        ],
      ),
    );
  }
}

String? getFileIdFromUrl(String url) {
  RegExp regExp = RegExp(r"/d/([a-zA-Z0-9_-]+)");
  Match? match = regExp.firstMatch(url);
  if (match != null && match.groupCount >= 1) {
    return match.group(1)!;
  } else {
    return null;
  }
}

Future<List<int>?> getGoogleDriveFileImageData(String url) async {
  dynamic result = await openLoadingPopupTryCatch(
    () async {
      String? fileId = getFileIdFromUrl(url);
      if (fileId == null) throw ("No file id found!");

      if (googleUser == null) {
        await signInGoogle(drivePermissionsAttachments: true);
      }

      final authHeaders = await googleUser!.authHeaders;
      final authenticateClient = GoogleAuthClient(authHeaders);
      drive.DriveApi driveApi = drive.DriveApi(authenticateClient);

      List<int> dataStore = [];

      drive.File fileMetadata =
          await driveApi.files.get(fileId, $fields: 'size') as drive.File;
      int totalBytes = int.parse(fileMetadata.size ?? "0");

      dynamic response = await driveApi.files
          .get(fileId, downloadOptions: drive.DownloadOptions.fullMedia);

      num receivedBytes = 0;

      loadingProgressKey.currentState?.setProgressPercentage(0);

      await for (var data in response.stream) {
        dataStore.insertAll(dataStore.length, data);
        receivedBytes += data.length;
        double progress = receivedBytes / totalBytes;
        loadingProgressKey.currentState?.setProgressPercentage(progress);
      }
      loadingProgressKey.currentState?.setProgressPercentage(0);
      return dataStore;
    },
    onError: (error) {
      loadingProgressKey.currentState?.setProgressPercentage(0);
      print(error);
    },
  );
  if (result is List<int>) return result;
  return null;
}

class RenderImageData extends StatelessWidget {
  const RenderImageData(
      {required this.imageData, required this.openLinkOnError, super.key});
  final List<int>? imageData;
  final VoidCallback openLinkOnError;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: () {
        openLinkOnError();
      },
      child: Image.memory(
        Uint8List.fromList(imageData ?? []),
        errorBuilder: (context, error, stackTrace) => Center(
          child: Tappable(
            onTap: openLinkOnError,
            color: Colors.transparent,
            borderRadius: 15,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 20, vertical: 25),
              child: Column(
                children: [
                  TextFont(
                    fontSize: 18,
                    text: "failed-to-preview-image".tr(),
                    textAlign: TextAlign.center,
                    maxLines: 4,
                  ),
                  SizedBox(height: 15),
                  LowKeyButton(onTap: openLinkOnError, text: "open-link".tr()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LinkInNotes extends StatelessWidget {
  const LinkInNotes({
    required this.link,
    required this.onTap,
    this.onLongPress,
    this.iconData,
    this.iconDataAfter,
    this.color,
    this.extraWidget,
    super.key,
  });
  final String link;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final IconData? iconData;
  final IconData? iconDataAfter;
  final Color? color;
  final Widget? extraWidget;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      onLongPress: onLongPress,
      color: color ??
          darkenPastel(
            (appStateSettings["materialYou"]
                ? Theme.of(context).colorScheme.secondaryContainer
                : getColor(context, "canvasContainer")),
            amount:
                Theme.of(context).brightness == Brightness.light ? 0.07 : 0.25,
          ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
            start: 15, end: extraWidget == null ? 15 : 0, top: 10, bottom: 10),
        child: Row(
          children: [
            Icon(
              iconData ??
                  (appStateSettings["outlinedIcons"]
                      ? Icons.link_outlined
                      : Icons.link_rounded),
            ),
            SizedBox(width: 10),
            Expanded(
              child: TextFont(
                text: getDomainNameFromURL(link),
                fontSize: 16,
                maxLines: 1,
              ),
            ),
            if (iconDataAfter != null) Icon(iconDataAfter),
            if (extraWidget != null) extraWidget!,
          ],
        ),
      ),
    );
  }
}

class TransactionNotesTextInput extends StatefulWidget {
  const TransactionNotesTextInput({
    required this.noteInputController,
    required this.setNotesInputFocused,
    required this.setSelectedNoteController,
    super.key,
  });
  final TextEditingController noteInputController;
  final Function(bool) setNotesInputFocused;
  final Function(String note, {bool setInput}) setSelectedNoteController;

  @override
  State<TransactionNotesTextInput> createState() =>
      _TransactionNotesTextInputState();
}

class _TransactionNotesTextInputState extends State<TransactionNotesTextInput> {
  bool notesInputFocused = false;
  late List<String> extractedLinks =
      extractLinks(widget.noteInputController.text);

  void addAttachmentLinkToNote(String? link) {
    if (link == null) return;
    String noteUpdated = widget.noteInputController.text +
        (widget.noteInputController.text == "" ? "" : "\n") +
        (link) +
        " ";

    widget.setSelectedNoteController(noteUpdated);
    updateExtractedLinks(noteUpdated);
  }

  void removeLinkFromNote(String link) {
    String originalText = widget.noteInputController.text;
    String noteUpdated =
        widget.noteInputController.text.replaceAll(link + " ", "");
    if (noteUpdated == originalText) {
      noteUpdated = widget.noteInputController.text.replaceAll(link + "\n", "");
    }
    widget.setSelectedNoteController(noteUpdated);
    updateExtractedLinks(noteUpdated);
  }

  void updateExtractedLinks(String text) {
    List<String> newlyExtractedLinks = extractLinks(text);
    if (newlyExtractedLinks.toString() != extractedLinks.toString()) {
      setState(() {
        extractedLinks = newlyExtractedLinks;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    widget.noteInputController.addListener(_printLatestValue);
  }

  @override
  void dispose() {
    widget.noteInputController.removeListener(_printLatestValue);
    super.dispose();
  }

  void _printLatestValue() {
    updateExtractedLinks(widget.noteInputController.text);
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadiusDirectional.circular(
          getPlatform() == PlatformOS.isIOS ? 8 : 15),
      child: Column(
        children: [
          Focus(
            child: TextInput(
              // Allow the user to edit the notes and scroll freely
              // they have a check button to finish editing
              handleOnTapOutside: false,
              borderRadius: BorderRadius.zero,
              padding: EdgeInsetsDirectional.zero,
              labelText: "notes-placeholder".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.sticky_note_2_outlined
                  : Icons.sticky_note_2_rounded,
              controller: widget.noteInputController,
              keyboardType: TextInputType.multiline,
              maxLines: null,
              minLines: 3,
              onChanged: (text) async {
                widget.setSelectedNoteController(text, setInput: false);
                updateExtractedLinks(text);
              },
            ),
            onFocusChange: (hasFocus) {
              if (hasFocus == false && notesInputFocused == true) {
                notesInputFocused = false;
                widget.setNotesInputFocused(false);
              } else if (hasFocus == true && notesInputFocused == false) {
                notesInputFocused = true;
                widget.setNotesInputFocused(true);
              }
            },
          ),
          HorizontalBreak(
            padding: EdgeInsetsDirectional.zero,
            color: appStateSettings["materialYou"]
                ? dynamicPastel(
                    context,
                    Theme.of(context).colorScheme.secondaryContainer,
                    amount: 0.1,
                    inverse: true,
                  )
                : getColor(context, "lightDarkAccent"),
          ),
          LinkInNotes(
            color: (appStateSettings["materialYou"]
                ? Theme.of(context).colorScheme.secondaryContainer
                : getColor(context, "canvasContainer")),
            link: "add-attachment".tr(),
            iconData: appStateSettings["outlinedIcons"]
                ? Icons.attachment_outlined
                : Icons.attachment_rounded,
            iconDataAfter: appStateSettings["outlinedIcons"]
                ? Icons.add_outlined
                : Icons.add_rounded,
            onTap: () async {
              openBottomSheet(
                context,
                // We need to use the custom controller because the ask for title popup uses the default controller
                // Which we need to control separately
                useCustomController: true,
                reAssignBottomSheetControllerGlobal: false,
                PopupFramework(
                  title: "add-attachment".tr().capitalizeFirstofEach,
                  subtitle: "add-attachment-description".tr(),
                  child: Column(
                    children: [
                      if (kIsWeb == false)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 13),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButtonStacked(
                                  filled: false,
                                  alignStart: true,
                                  alignBeside: true,
                                  padding: EdgeInsetsDirectional.symmetric(
                                      horizontal: 20, vertical: 20),
                                  text: "take-photo".tr(),
                                  iconData: appStateSettings["outlinedIcons"]
                                      ? Icons.camera_alt_outlined
                                      : Icons.camera_alt_rounded,
                                  onTap: () async {
                                    popRoute(context);
                                    if (await checkLockedFeatureIfInDemoMode(
                                            context) ==
                                        true) {
                                      String? result = await getPhotoAndUpload(
                                          source: ImageSource.camera);
                                      if (result != null)
                                        addAttachmentLinkToNote(result);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (kIsWeb == false)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 13),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButtonStacked(
                                  filled: false,
                                  alignStart: true,
                                  alignBeside: true,
                                  padding: EdgeInsetsDirectional.symmetric(
                                      horizontal: 20, vertical: 20),
                                  text: "select-photo".tr(),
                                  iconData: appStateSettings["outlinedIcons"]
                                      ? Icons.photo_library_outlined
                                      : Icons.photo_library_rounded,
                                  onTap: () async {
                                    popRoute(context);
                                    if (await checkLockedFeatureIfInDemoMode(
                                            context) ==
                                        true) {
                                      String? result = await getPhotoAndUpload(
                                          source: ImageSource.gallery);
                                      addAttachmentLinkToNote(result);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 13),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButtonStacked(
                                filled: false,
                                alignStart: true,
                                alignBeside: true,
                                padding: EdgeInsetsDirectional.symmetric(
                                    horizontal: 20, vertical: 20),
                                text: "select-file".tr(),
                                iconData: appStateSettings["outlinedIcons"]
                                    ? Icons.file_open_outlined
                                    : Icons.file_open_rounded,
                                onTap: () async {
                                  popRoute(context);
                                  if (await checkLockedFeatureIfInDemoMode(
                                          context) ==
                                      true) {
                                    String? result = await getFileAndUpload();
                                    addAttachmentLinkToNote(result);
                                  }
                                },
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
          AnimatedSizeSwitcher(
            child: extractedLinks.length <= 0
                ? Container(
                    key: ValueKey(1),
                  )
                : Column(
                    children: [
                      for (String link in extractedLinks)
                        LinkInNotes(
                          link: link,
                          onLongPress: () {
                            copyToClipboard(link);
                          },
                          onTap: () async {
                            openUrl(link);
                          },
                          extraWidget: Row(
                            children: [
                              if (link.contains("drive.google.com"))
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                      end: 3, start: 5),
                                  child: IconButtonScaled(
                                    iconData: appStateSettings["outlinedIcons"]
                                        ? Icons.photo_outlined
                                        : Icons.photo_rounded,
                                    iconSize: 16,
                                    scale: 1.6,
                                    onTap: () async {
                                      List<int>? result =
                                          await getGoogleDriveFileImageData(
                                              link);
                                      if (result == null) {
                                        openUrl(link);
                                      } else {
                                        openBottomSheet(
                                          context,
                                          PopupFramework(
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadiusDirectional
                                                      .circular(getPlatform() ==
                                                              PlatformOS.isIOS
                                                          ? 10
                                                          : 15),
                                              child: RenderImageData(
                                                imageData: result,
                                                openLinkOnError: () {
                                                  openUrl(link);
                                                },
                                              ),
                                            ),
                                          ),
                                        );
                                        // Update the size of the bottom sheet
                                        Future.delayed(
                                            Duration(milliseconds: 300), () {
                                          bottomSheetControllerGlobal
                                              .snapToExtent(0);
                                        });
                                      }
                                    },
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                    end: 11, start: 5),
                                child: IconButtonScaled(
                                  iconData: appStateSettings["outlinedIcons"]
                                      ? Icons.remove_outlined
                                      : Icons.remove_rounded,
                                  iconSize: 16,
                                  scale: 1.6,
                                  onTap: () {
                                    openPopup(
                                      context,
                                      icon: appStateSettings["outlinedIcons"]
                                          ? Icons.link_off_outlined
                                          : Icons.link_off_rounded,
                                      title: "remove-link-question".tr(),
                                      description:
                                          "remove-link-description".tr(),
                                      onCancel: () {
                                        popRoute(context);
                                      },
                                      onCancelLabel: "cancel".tr(),
                                      onSubmit: () {
                                        removeLinkFromNote(link);
                                        popRoute(context);
                                      },
                                      onSubmitLabel: "remove".tr(),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

Future<void> selectPeriodLength({
  required BuildContext context,
  required int selectedPeriodLength,
  required setSelectedPeriodLength(double period),
}) async {
  openBottomSheet(
    context,
    PopupFramework(
      title: "enter-period-length".tr(),
      child: SelectAmountValue(
        enableDecimal: false,
        amountPassed: selectedPeriodLength.toString(),
        setSelectedAmount: (amount, _) {
          setSelectedPeriodLength(amount);
        },
        next: () async {
          popRoute(context);
        },
        nextLabel: "set-period-length".tr(),
      ),
    ),
  );
}

Future<void> selectRecurrence(
    {required BuildContext context,
    required String selectedRecurrence,
    required int selectedPeriodLength,
    required onChanged(
      String selectedRecurrence,
      BudgetReoccurence selectedRecurrenceEnum,
      String selectedRecurrenceDisplay,
    )}) async {
  openBottomSheet(
    context,
    PopupFramework(
      title: "select-period".tr(),
      child: RadioItems(
        items: ["Daily", "Weekly", "Monthly", "Yearly"],
        initial: selectedRecurrence,
        displayFilter: (item) {
          return item.toString().toLowerCase().tr();
        },
        onChanged: (value) {
          String selectedRecurrence = value;
          BudgetReoccurence selectedRecurrenceEnum = enumRecurrence[value];
          String selectedRecurrenceDisplay;
          if (selectedPeriodLength == 1) {
            selectedRecurrenceDisplay = nameRecurrence[value].toString().tr();
          } else {
            selectedRecurrenceDisplay = namesRecurrence[value].toString().tr();
          }
          onChanged(selectedRecurrence, selectedRecurrenceEnum,
              selectedRecurrenceDisplay);
          popRoute(
            context,
          );
        },
      ),
    ),
  );
}

void setSelectedPeriodLength({
  required double period,
  required String selectedRecurrence,
  required setPeriodLength(
    int selectedPeriodLength,
    String selectedRecurrenceDisplay,
  ),
}) {
  int selectedPeriodLength;
  String selectedRecurrenceDisplay;
  try {
    selectedPeriodLength = period.toInt();

    if (selectedPeriodLength == 1) {
      selectedRecurrenceDisplay = nameRecurrence[selectedRecurrence];
    } else {
      selectedRecurrenceDisplay = namesRecurrence[selectedRecurrence];
    }
    setPeriodLength(selectedPeriodLength, selectedRecurrenceDisplay);
  } catch (e) {
    selectedPeriodLength = 0;
    if (selectedPeriodLength == 1) {
      selectedRecurrenceDisplay = nameRecurrence[selectedRecurrence];
    } else {
      selectedRecurrenceDisplay = namesRecurrence[selectedRecurrence];
    }
    setPeriodLength(selectedPeriodLength, selectedRecurrenceDisplay);
  }
  return;
}

class SelectSubcategoryChips extends StatelessWidget {
  const SelectSubcategoryChips(
      {required this.selectedCategoryPk,
      required this.selectedSubCategoryPk,
      required this.setSelectedSubCategory,
      this.padding = EdgeInsetsDirectional.zero,
      super.key});
  final String selectedCategoryPk;
  final String? selectedSubCategoryPk;
  final Function(TransactionCategory category) setSelectedSubCategory;
  final EdgeInsetsDirectional padding;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TransactionCategory>>(
      stream: database.watchAllSubCategoriesOfMainCategory(selectedCategoryPk),
      builder: (context, snapshot) {
        List<TransactionCategory> subCategories = snapshot.data ?? [];
        return AnimatedSizeSwitcher(
          child: (subCategories.length <= 0)
              ? Container()
              : Column(
                  children: [
                    Padding(
                      padding: padding,
                      child: SelectChips(
                        allowMultipleSelected: false,
                        selectedColor: Theme.of(context)
                            .colorScheme
                            .background
                            .withOpacity(0.6),
                        onLongPress: (category) {
                          pushRoute(
                            context,
                            AddCategoryPage(
                              category: category,
                              routesToPopAfterDelete:
                                  RoutesToPopAfterDelete.One,
                            ),
                          );
                        },
                        items: subCategories,
                        getSelected: (TransactionCategory category) {
                          return selectedSubCategoryPk == category.categoryPk;
                        },
                        onSelected: (TransactionCategory category) {
                          setSelectedSubCategory(category);
                        },
                        getCustomSelectedColor: (TransactionCategory category) {
                          return dynamicPastel(
                            context,
                            lightenPastel(
                              HexColor(
                                category.colour,
                                defaultColor:
                                    Theme.of(context).colorScheme.primary,
                              ),
                              amount: 0.3,
                            ),
                            amountDark: 0.55,
                            amountLight: 0.3,
                          ).withOpacity(
                            Theme.of(context).brightness == Brightness.light
                                ? 0.8
                                : 1,
                          );
                        },
                        getCustomBorderColor: (TransactionCategory category) {
                          if (selectedSubCategoryPk == category.categoryPk)
                            return lightenPastel(
                              HexColor(
                                category.colour,
                                defaultColor:
                                    Theme.of(context).colorScheme.primary,
                              ),
                              amount: Theme.of(context).brightness ==
                                      Brightness.light
                                  ? 0.8
                                  : 0.4,
                            ).withOpacity(
                              Theme.of(context).brightness == Brightness.light
                                  ? 0.8
                                  : 0.65,
                            );
                          return dynamicPastel(
                            context,
                            lightenPastel(
                              HexColor(
                                category.colour,
                                defaultColor:
                                    Theme.of(context).colorScheme.primary,
                              ),
                              amount: 0.3,
                            ),
                            amount: 0.4,
                          ).withOpacity(
                            Theme.of(context).brightness == Brightness.light
                                ? 0.5
                                : 0.7,
                          );
                        },
                        getLabel: (TransactionCategory category) {
                          return category.name;
                        },
                        extraWidgetAfter: SelectChipsAddButtonExtraWidget(
                          openPage: AddCategoryPage(
                            routesToPopAfterDelete: RoutesToPopAfterDelete.One,
                            mainCategoryPkWhenSubCategory: selectedCategoryPk,
                          ),
                        ),
                        getAvatar: (TransactionCategory category) {
                          return LayoutBuilder(builder: (context, constraints) {
                            return CategoryIcon(
                              categoryPk: "-1",
                              category: category,
                              emojiSize: constraints.maxWidth * 0.73,
                              emojiScale: 1.2,
                              size: constraints.maxWidth,
                              sizePadding: 0,
                              noBackground: true,
                              canEditByLongPress: false,
                              margin: EdgeInsetsDirectional.zero,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

List<dynamic>
    getTransactionSpecialTypesToShowGivenInitialTypeWhenAddingTransaction(
        TransactionSpecialType? transactionType, bool isAddedToLoanObjective) {
  List<dynamic> defaultList = [
    null,
    ...TransactionSpecialType.values,
    //"installments"
  ];
  if (isAddedToLoanObjective)
    return [
      null,
      TransactionSpecialType.upcoming,
      TransactionSpecialType.repetitive,
      TransactionSpecialType.subscription,
    ];
  else if (transactionType == null)
    return defaultList;
  else if ([TransactionSpecialType.credit, TransactionSpecialType.debt]
      .contains(transactionType))
    return [TransactionSpecialType.credit, TransactionSpecialType.debt];
  else if ([
    TransactionSpecialType.subscription,
  ].contains(transactionType))
    return [TransactionSpecialType.subscription];
  else if ([
    TransactionSpecialType.upcoming,
    TransactionSpecialType.repetitive,
    TransactionSpecialType.subscription,
  ].contains(transactionType))
    return [
      TransactionSpecialType.upcoming,
      TransactionSpecialType.repetitive,
      TransactionSpecialType.subscription
    ];
  return defaultList;
}

class TitleInput extends StatefulWidget {
  const TitleInput({
    required this.setSelectedTitle,
    this.titleInputController,
    this.titleInputScrollController,
    required this.setSelectedCategory,
    required this.setSelectedSubCategory,
    this.padding = const EdgeInsetsDirectional.symmetric(horizontal: 22),
    this.alsoSearchCategories = true,
    this.onNewRecommendedTitle,
    this.onRecommendedTitleTapped,
    this.handleOnRecommendedTitleTapped = true,
    this.unfocusWhenRecommendedTapped = true,
    this.onSubmitted,
    this.autoFocus,
    this.showCategoryIconForRecommendedTitles = true,
    this.labelText,
    this.textToSearchFilter,
    this.getTextToExclude,
    this.onDeleteButton,
    this.tryToCompleteSearch = false,
    this.resizePopupWhenChanged = false,
    this.focusNode,
    this.clearWhenUnfocused = false,
    this.maxLines,
    super.key,
  });
  final Function(String title) setSelectedTitle;
  final TextEditingController? titleInputController;
  final ScrollController? titleInputScrollController;
  final Function(TransactionCategory category) setSelectedCategory;
  final Function(TransactionCategory category) setSelectedSubCategory;
  final EdgeInsetsDirectional padding;
  final bool alsoSearchCategories;
  final VoidCallback? onNewRecommendedTitle;
  final Function(TransactionAssociatedTitleWithCategory)?
      onRecommendedTitleTapped;
  final bool handleOnRecommendedTitleTapped;
  final bool unfocusWhenRecommendedTapped;
  final Function(String)? onSubmitted;
  final bool? autoFocus;
  final bool showCategoryIconForRecommendedTitles;
  final String? labelText;
  final String Function(String)? textToSearchFilter;
  final List<String> Function(String)? getTextToExclude;
  final VoidCallback? onDeleteButton;
  final bool tryToCompleteSearch;
  final bool resizePopupWhenChanged;
  final FocusNode? focusNode;
  final bool clearWhenUnfocused;
  final int? maxLines;

  @override
  State<TitleInput> createState() => _TitleInputState();
}

class _TitleInputState extends State<TitleInput> {
  late TextEditingController _titleInputController;

  @override
  void initState() {
    super.initState();
    if (widget.titleInputController == null) {
      _titleInputController = new TextEditingController();
    } else {
      _titleInputController = widget.titleInputController!;
    }
  }

  List<TransactionAssociatedTitleWithCategory> foundAssociatedTitles = [];

  void fixResizingPopup() {
    Future.delayed(Duration(milliseconds: 100), () {
      bottomSheetControllerGlobal.snapToExtent(1,
          duration: Duration(milliseconds: 625));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.padding,
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(
            getPlatform() == PlatformOS.isIOS ? 8 : 15),
        child: Column(
          children: [
            Focus(
              onFocusChange: (value) {
                if (value == false && widget.clearWhenUnfocused == true)
                  setState(() {
                    foundAssociatedTitles = [];
                  });
              },
              child: TextInput(
                // To allow the user to select and scroll to the dropdown options
                handleOnTapOutside: false,
                maxLines: widget.maxLines,
                focusNode: widget.focusNode,
                scrollController: widget.titleInputScrollController,
                borderRadius: BorderRadius.zero,
                padding: EdgeInsetsDirectional.zero,
                labelText: widget.labelText ?? "title-placeholder".tr(),
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.title_outlined
                    : Icons.title_rounded,
                controller: _titleInputController,
                onChanged: (text) async {
                  widget.setSelectedTitle(text);
                  List<TransactionAssociatedTitleWithCategory>
                      newFoundAssociatedTitles = [];
                  if (text.trim() != "") {
                    newFoundAssociatedTitles =
                        await database.getSimilarAssociatedTitles(
                      title: widget.textToSearchFilter != null
                          ? widget.textToSearchFilter!(text)
                          : text,
                      excludeTitles: widget.getTextToExclude != null
                          ? widget.getTextToExclude!(text)
                          : [],
                      limit: enableDoubleColumn(context) ? 5 : 3,
                      alsoSearchCategories: widget.alsoSearchCategories,
                      tryToCompleteSearch: widget.tryToCompleteSearch,
                    );
                  }

                  if (foundAssociatedTitles.toString() !=
                      newFoundAssociatedTitles.toString()) {
                    if (widget.resizePopupWhenChanged) fixResizingPopup();
                    if (widget.onNewRecommendedTitle != null)
                      widget.onNewRecommendedTitle!();
                  }

                  foundAssociatedTitles = newFoundAssociatedTitles;
                  setState(() {});
                },
                onSubmitted: widget.onSubmitted,
                autoFocus:
                    widget.autoFocus ?? kIsWeb && getIsFullScreen(context),
              ),
            ),
            AnimatedSizeSwitcher(
              child: foundAssociatedTitles.length <= 0
                  ? Container(
                      key: ValueKey(0),
                    )
                  : AnimatedSize(
                      key: ValueKey(1),
                      duration: Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      alignment: AlignmentDirectional.topCenter,
                      child: Column(
                        children: [
                          HorizontalBreak(
                            padding: EdgeInsetsDirectional.zero,
                            color: dynamicPastel(
                              context,
                              Theme.of(context).colorScheme.secondaryContainer,
                              amount: 0.1,
                              inverse: true,
                            ),
                          ),
                          for (TransactionAssociatedTitleWithCategory foundAssociatedTitle
                              in foundAssociatedTitles)
                            Container(
                              color: appStateSettings["materialYou"]
                                  ? Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer
                                  : getColor(context, "canvasContainer"),
                              child: Tappable(
                                borderRadius: 0,
                                color: Colors.transparent,
                                onTap: () async {
                                  if (widget.handleOnRecommendedTitleTapped) {
                                    if (foundAssociatedTitle
                                            .category.mainCategoryPk !=
                                        null) {
                                      widget.setSelectedCategory(
                                          await database.getCategoryInstance(
                                              foundAssociatedTitle
                                                  .category.mainCategoryPk!));
                                      widget.setSelectedSubCategory(
                                          foundAssociatedTitle.category);
                                    } else {
                                      widget.setSelectedCategory(
                                          foundAssociatedTitle.category);
                                    }

                                    if (foundAssociatedTitle.type !=
                                            TitleType.CategoryName &&
                                        foundAssociatedTitle.type !=
                                            TitleType.SubCategoryName) {
                                      widget.setSelectedTitle(
                                          foundAssociatedTitle.title.title);
                                      setTextInput(_titleInputController,
                                          foundAssociatedTitle.title.title);
                                    } else {
                                      widget.setSelectedTitle("");
                                      setTextInput(_titleInputController, "");
                                    }

                                    if (widget.unfocusWhenRecommendedTapped)
                                      FocusScope.of(context).unfocus();
                                  }

                                  setState(() {
                                    foundAssociatedTitles = [];
                                  });

                                  if (widget.onRecommendedTitleTapped != null)
                                    widget.onRecommendedTitleTapped!(
                                        foundAssociatedTitle);
                                  if (widget.resizePopupWhenChanged)
                                    fixResizingPopup();
                                },
                                child: Row(
                                  children: [
                                    if (widget
                                        .showCategoryIconForRecommendedTitles)
                                      IgnorePointer(
                                        child: CategoryIcon(
                                          categoryPk: foundAssociatedTitle
                                              .title.categoryFk,
                                          size: 23,
                                          margin: EdgeInsetsDirectional.zero,
                                          sizePadding: 16,
                                          borderRadius: 0,
                                        ),
                                      ),
                                    SizedBox(width: 13),
                                    Expanded(
                                        child: Padding(
                                      padding: widget
                                              .showCategoryIconForRecommendedTitles
                                          ? EdgeInsetsDirectional.zero
                                          : const EdgeInsetsDirectional.only(
                                              bottom: 12, top: 11, start: 5),
                                      child: TextFont(
                                        text: "",
                                        richTextSpan: generateSpans(
                                          context: context,
                                          fontSize: 16,
                                          mainText:
                                              foundAssociatedTitle.title.title,
                                          boldedText: foundAssociatedTitle
                                              .partialTitleString,
                                        ),
                                      ),
                                    )),
                                    Opacity(
                                      opacity: 0.65,
                                      child: foundAssociatedTitle.type ==
                                                  TitleType.CategoryName ||
                                              foundAssociatedTitle.type ==
                                                  TitleType.SubCategoryName
                                          ? Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .symmetric(
                                                      horizontal: 7.5),
                                              child: Icon(
                                                appStateSettings[
                                                        "outlinedIcons"]
                                                    ? Icons.category_outlined
                                                    : Icons.category_rounded,
                                                size: 20,
                                              ),
                                            )
                                          : IconButtonScaled(
                                              iconData: appStateSettings[
                                                      "outlinedIcons"]
                                                  ? Icons.clear_outlined
                                                  : Icons.clear_rounded,
                                              iconSize: 18,
                                              scale: 1.1,
                                              onTap: () async {
                                                if (widget.onDeleteButton !=
                                                    null)
                                                  widget.onDeleteButton!();
                                                if (widget
                                                    .resizePopupWhenChanged)
                                                  fixResizingPopup();

                                                DeletePopupAction? action =
                                                    await deleteAssociatedTitlePopup(
                                                  context,
                                                  title: foundAssociatedTitle
                                                      .title,
                                                  routesToPopAfterDelete:
                                                      RoutesToPopAfterDelete
                                                          .None,
                                                );
                                                if (action ==
                                                    DeletePopupAction.Delete) {
                                                  foundAssociatedTitles.remove(
                                                      foundAssociatedTitle);
                                                  setState(() {});
                                                }
                                              },
                                            ),
                                    ),
                                    SizedBox(width: 5),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

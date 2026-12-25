import 'package:budget/database/tables.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/dropdownSelect.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/selectColor.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/tappableTextEntry.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/currencyPicker.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:budget/widgets/util/widgetSize.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

class AddWalletPage extends StatefulWidget {
  AddWalletPage({
    Key? key,
    this.wallet,
    required this.routesToPopAfterDelete,
    this.runWhenOpen,
    this.initialIsSecurities = false,
  }) : super(key: key);

  //When a wallet is passed in, we are editing that wallet
  final TransactionWallet? wallet;
  final RoutesToPopAfterDelete routesToPopAfterDelete;
  final VoidCallback? runWhenOpen;
  final bool initialIsSecurities;

  @override
  _AddWalletPageState createState() => _AddWalletPageState();
}

class _AddWalletPageState extends State<AddWalletPage> {
  bool? canAddWallet;

  String? selectedTitle;
  late Color? selectedColor =
      widget.wallet?.colour == null ? null : HexColor(widget.wallet?.colour);
  String? selectedIconName;
  Map<String, dynamic> currencies = {};
  bool customCurrencyIcon = false;
  String? searchCurrency = "";
  String selectedCurrency =
      getDevicesDefaultCurrencyCode(); //if no currency selected use empty string
  int selectedDecimals = 0;
  bool _decimalsManuallyEdited = false;
  FocusNode _titleFocusNode = FocusNode();

  // Securities / stock account configuration (stored in 1:1 `wallet_stock_configs`)
  bool _isSecurities = false;
  bool _wasSecuritiesInitially = false;
  bool _showStockConfigAdvanced = false;
  bool _excludeTradesFromSpending = true;
  bool _countDividendAsIncome = true;
  final TextEditingController _buyFeeCtrl = TextEditingController(text: "0.15");
  final TextEditingController _sellFeeCtrl = TextEditingController(text: "0.15");
  final TextEditingController _sellTaxCtrl = TextEditingController(text: "0.10");
  final TextEditingController _divTaxCtrl = TextEditingController(text: "5.0");
  final TextEditingController _marginRateCtrl =
      TextEditingController(text: "12.0");

  double _parseRate(TextEditingController ctrl, double fallback) {
    final cleaned = ctrl.text.trim().replaceAll(',', '.');
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed < 0 || parsed > 100) return fallback;
    return parsed;
  }

  String _formatRate(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(1);
    return value.toString();
  }

  void setSelectedTitle(String title) {
    setState(() {
      selectedTitle = title;
    });
    determineBottomButton();
    return;
  }

  void setSelectedColor(Color? color) {
    selectedColor = color;
    determineBottomButton();
    return;
  }

  void setSelectedBrand(BrandItem? brand) {
    setState(() {
      selectedIconName = BrandTagCodec.encodeWalletIcon(brand?.id);
      if (brand != null && selectedColor == null && brand.brandColor != null) {
        selectedColor = brand.brandColor;
      }
    });
    determineBottomButton();
  }

  Future<void> _openWalletBrandPicker() async {
    final currentBrandId = BrandTagCodec.decodeWalletIcon(selectedIconName);
    final res = await showBrandPickerSheet(
      context,
      initialBrandId: currentBrandId,
      preferBanks: !_isSecurities,
      initialQuery: currentBrandId == null ? selectedTitle : null,
      initialCategory: _isSecurities ? 'Securities' : null,
    );
    if (!mounted || res == null) return;
    if (res == kBrandPickerCleared) {
      setSelectedBrand(null);
    } else if (res is BrandItem) {
      setSelectedBrand(res);
    }
  }

  void setSelectedCurrency(String currencyKey) {
    setState(() {
      selectedCurrency = currencyKey;
      if (widget.wallet == null && !_decimalsManuallyEdited) {
        selectedDecimals =
            const {'vnd', 'jpy', 'krw'}.contains(currencyKey.toLowerCase())
                ? 0
                : 2;
      }
    });
    determineBottomButton();
    return;
  }

  Future addWallet({bool popContext = true}) async {
    print("Added wallet");
    final int? rowId = await database.createOrUpdateWallet(
        insert: widget.wallet == null, await createTransactionWallet());

    String? resolvedWalletPk = widget.wallet?.walletPk;
    TransactionWallet? walletJustAdded;
    if (widget.wallet == null && rowId != null) {
      walletJustAdded = await database.getWalletFromRowId(rowId);
      resolvedWalletPk = walletJustAdded.walletPk;
    }

    // Save or soft-delete 1:1 securities metadata
    if (resolvedWalletPk != null && resolvedWalletPk != "-1") {
      if (_isSecurities) {
        final cfg = StockWalletConfigModel(
          walletPk: resolvedWalletPk,
          brokerBrandId: BrandTagCodec.decodeWalletIcon(selectedIconName),
          buyFeeRatePct: _parseRate(_buyFeeCtrl, 0.15),
          sellFeeRatePct: _parseRate(_sellFeeCtrl, 0.15),
          sellTaxRatePct: _parseRate(_sellTaxCtrl, 0.10),
          dividendTaxRatePct: _parseRate(_divTaxCtrl, 5.0),
          marginInterestRatePct: _parseRate(_marginRateCtrl, 12.0),
          excludeTradesFromSpending: _excludeTradesFromSpending,
          countDividendAsIncome: _countDividendAsIncome,
        );
        await database.upsertWalletStockConfig(cfg);
      } else if (_wasSecuritiesInitially) {
        await database.upsertWalletStockConfig(
          StockWalletConfigModel(walletPk: resolvedWalletPk),
          deleted: true,
        );
      }
    }

    // set initial amount
    if (widget.wallet == null && initialBalance != 0 && walletJustAdded != null) {
      await correctWalletBalance(context, initialBalance, initialBalance,
          walletJustAdded, DateTime.now(), "");
    }

    if (popContext) {
      savingHapticFeedback();
      popRoute(context);
    } else {
      walletInitial = await createTransactionWallet();
      _wasSecuritiesInitially = _isSecurities;
    }
  }

  Future<TransactionWallet> createTransactionWallet() async {
    int numberOfWallets = (await database.getTotalCountOfWallets())[0] ?? 0;
    return TransactionWallet(
      walletPk: widget.wallet != null ? widget.wallet!.walletPk : "-1",
      name: selectedTitle ?? "",
      colour: toHexString(selectedColor),
      iconName: selectedIconName,
      dateCreated:
          widget.wallet != null ? widget.wallet!.dateCreated : DateTime.now(),
      dateTimeModified: null,
      order: widget.wallet != null ? widget.wallet!.order : numberOfWallets,
      currency: selectedCurrency,
      decimals: selectedDecimals,
      homePageWidgetDisplay: widget.wallet != null
          ? widget.wallet!.homePageWidgetDisplay
          : defaultWalletHomePageWidgetDisplay,
    );
  }

  void populateCurrencies() {
    Future.delayed(Duration.zero, () async {
      setState(() {
        //Set to false because we can't save until we made some changes
        canAddWallet = false;
        currencies = currenciesJSON;
      });
    });
  }

  TransactionWallet? walletInitial;

  void showDiscardChangesPopupIfNotEditing() async {
    TransactionWallet walletCreated = await createTransactionWallet();
    walletCreated =
        walletCreated.copyWith(dateCreated: walletInitial?.dateCreated);
    if (walletCreated != walletInitial && widget.wallet == null) {
      discardChangesPopup(context, forceShow: true);
    } else {
      popRoute(context);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.wallet != null) {
      //We are editing a wallet
      //Fill in the information from the passed in wallet
      //Outside of future.delayed because of textinput when in web mode initial value
      selectedTitle = widget.wallet!.name;
      selectedColor = widget.wallet!.colour == null
          ? null
          : HexColor(widget.wallet!.colour);
      selectedIconName = widget.wallet!.iconName;
      selectedCurrency = widget.wallet!.currency ?? "vnd";
      selectedDecimals = widget.wallet!.decimals;
      _loadExistingStockConfig(widget.wallet!.walletPk);
    } else if (widget.initialIsSecurities) {
      _isSecurities = true;
      selectedCurrency = "vnd";
      selectedDecimals = 0;
    }
    populateCurrencies();
    Future.delayed(Duration.zero, () async {
      if (widget.runWhenOpen != null) widget.runWhenOpen!();
      walletInitial = await createTransactionWallet();
    });
  }

  Future<void> _loadExistingStockConfig(String walletPk) async {
    final existing = await database.getWalletStockConfig(walletPk);
    if (!mounted || existing == null) return;
    setState(() {
      _isSecurities = true;
      _wasSecuritiesInitially = true;
      _buyFeeCtrl.text = _formatRate(existing.buyFeeRatePct);
      _sellFeeCtrl.text = _formatRate(existing.sellFeeRatePct);
      _sellTaxCtrl.text = _formatRate(existing.sellTaxRatePct);
      _divTaxCtrl.text = _formatRate(existing.dividendTaxRatePct);
      _marginRateCtrl.text = _formatRate(existing.marginInterestRatePct);
      _excludeTradesFromSpending = existing.excludeTradesFromSpending;
      _countDividendAsIncome = existing.countDividendAsIncome;
    });
    determineBottomButton();
  }

  @override
  void dispose() {
    _buyFeeCtrl.dispose();
    _sellFeeCtrl.dispose();
    _sellTaxCtrl.dispose();
    _divTaxCtrl.dispose();
    _marginRateCtrl.dispose();
    super.dispose();
  }

  determineBottomButton() {
    if (selectedTitle != null && selectedCurrency != "") {
      if (canAddWallet != true)
        this.setState(() {
          canAddWallet = true;
        });
    } else {
      if (canAddWallet != false)
        this.setState(() {
          canAddWallet = false;
        });
    }
  }

  void searchCurrencies(String searchTerm) async {
    if (searchTerm == "") {
      populateCurrencies();
    } else {
      Map<String, dynamic> outCurrencies = {};
      for (String key in currenciesJSON.keys) {
        dynamic currency = currenciesJSON[key];
        if ((currency["CountryName"] != null &&
                currency["CountryName"]
                    .toLowerCase()
                    .contains(searchTerm.toLowerCase())) ||
            (currency["Currency"] != null &&
                currency["Currency"]
                    .toLowerCase()
                    .contains(searchTerm.toLowerCase())) ||
            (currency["Code"] != null &&
                currency["Code"]
                    .toLowerCase()
                    .contains(searchTerm.toLowerCase()))) {
          outCurrencies[key] = currency;
        }
      }
      setState(() {
        currencies = outCurrencies;
      });
    }
  }

  void openDecimalPrecisionPopup() async {
    bool limitReached = false;
    await openBottomSheet(
      context,
      PopupFramework(
        title: "decimal-precision".tr(),
        subtitle: "decimal-precision-description".tr(),
        child: SelectAmountValue(
          enableDecimal: false,
          amountPassed: selectedDecimals.toString(),
          setSelectedAmount: (amount, amountString) {
            if (amountString == "") amount = 0;
            _decimalsManuallyEdited = true;
            selectedDecimals = amount.toInt();
            if (amount > 12) {
              selectedDecimals = 12;
              limitReached = true;
            } else if (amount < 0) {
              selectedDecimals = 0;
            }
            setState(() {});
          },
          next: () async {
            popRoute(context);
          },
          nextLabel: "set-amount".tr(),
        ),
      ),
    );
    if (limitReached)
      openSnackbar(
        SnackbarMessage(
          title: "maximum-precision".tr(),
          description: "maximum-precision-description".tr(),
          icon: appStateSettings["outlinedIcons"]
              ? Symbols.decimal_increase_sharp
              : Symbols.decimal_increase_rounded,
        ),
      );
    determineBottomButton();
  }

  double initialBalance = 0;
  openEnterInitialBalanceBottomSheet() {
    openBottomSheet(
      context,
      fullSnap: true,
      PopupFramework(
        title: "enter-amount".tr(),
        hasPadding: false,
        underTitleSpace: false,
        child: SelectAmount(
          enableWalletPicker: false,
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
          onlyShowCurrencyIcon: true,
          selectedWalletPk: appStateSettings["selectedWalletPk"],
          amountPassed: initialBalance.toString(),
          setSelectedAmount: (amount, _) {
            setState(() {
              initialBalance = amount;
            });
          },
          next: () async {
            popRoute(context);
          },
          currencyKey: selectedCurrency,
          nextLabel: "set-amount".tr(),
          allowZero: true,
          decimals: selectedDecimals == 2 ? null : selectedDecimals,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> currencyList = [];
    for (int index = 0; index < currencies.keys.length; index++) {
      String key = currencies.keys.toList()[index];
      currencyList.add(Padding(
        padding:
            const EdgeInsetsDirectional.only(start: 18.0, end: 18, bottom: 5),
        child: Tappable(
          color: selectedCurrency == key
              ? Theme.of(context).colorScheme.secondaryContainer
              : getColor(context, "lightDarkAccent"),
          borderRadius: 13,
          onTap: () {
            FocusScopeNode currentFocus = FocusScope.of(context);
            if (!currentFocus.hasPrimaryFocus) {
              currentFocus.unfocus();
            }
            setSelectedCurrency(key);
          },
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 17, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    TextFont(
                      text: currencies[key]?["CountryName"] ??
                          currencies[key]?["Currency"] ??
                          "",
                    ),
                  ],
                ),
                Row(
                  children: [
                    TextFont(
                        text: (currencies[key]?["Symbol"] ?? "") +
                            " " +
                            (currencies[key]?["Code"] ?? "")),
                  ],
                )
              ],
            ),
          ),
        ),
      ));
    }

    return WillPopScope(
      onWillPop: () async {
        if (widget.wallet != null) {
          discardChangesPopup(
            context,
            previousObject: walletInitial,
            currentObject: await createTransactionWallet(),
          );
        } else {
          showDiscardChangesPopupIfNotEditing();
        }
        return false;
      },
      child: PageFramework(
        resizeToAvoidBottomInset: true,
        dragDownToDismiss: true,
        horizontalPaddingConstrained: true,
        title: widget.wallet == null ? "add-account".tr() : "edit-account".tr(),
        onBackButton: () async {
          if (widget.wallet != null) {
            discardChangesPopup(
              context,
              previousObject: walletInitial,
              currentObject: await createTransactionWallet(),
            );
          } else {
            showDiscardChangesPopupIfNotEditing();
          }
        },
        onDragDownToDismiss: () async {
          if (widget.wallet != null) {
            discardChangesPopup(
              context,
              previousObject: walletInitial,
              currentObject: await createTransactionWallet(),
            );
          } else {
            showDiscardChangesPopupIfNotEditing();
          }
        },
        actions: [
          CustomPopupMenuButton(
            showButtons: enableDoubleColumn(context),
            keepOutFirst: true,
            items: [
              if (widget.wallet != null &&
                  widget.wallet!.walletPk != "0" &&
                  widget.routesToPopAfterDelete !=
                      RoutesToPopAfterDelete.PreventDelete)
                DropdownItemMenu(
                  id: "delete-account",
                  label: "delete-account".tr(),
                  icon: appStateSettings["outlinedIcons"]
                      ? Icons.delete_outlined
                      : Icons.delete_rounded,
                  action: () {
                    deleteWalletPopup(
                      context,
                      wallet: widget.wallet!,
                      routesToPopAfterDelete: widget.routesToPopAfterDelete,
                    );
                  },
                ),
            ],
          ),
        ],
        staticOverlay: Align(
          alignment: AlignmentDirectional.bottomCenter,
          child: selectedTitle == "" || selectedTitle == null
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
              : SaveBottomButton(
                  label: widget.wallet == null
                      ? "add-account".tr()
                      : "save-changes".tr(),
                  onTap: () async {
                    await addWallet();
                  },
                  disabled: !(canAddWallet ?? false),
                ),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 12, end: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _openWalletBrandPicker,
                      child: Builder(
                        builder: (context) {
                          final brandId =
                              BrandTagCodec.decodeWalletIcon(selectedIconName);
                          if (brandId != null) {
                            return BrandIconWidget(
                              brandId: brandId,
                              size: 46,
                              borderRadius: 13,
                              padding: 4,
                            );
                          }
                          return Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: getColor(context, "lightDarkAccent"),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withOpacity(0.25),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.account_balance_rounded,
                              size: 22,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextInput(
                      autoFocus: kIsWeb && getIsFullScreen(context),
                      focusNode: _titleFocusNode,
                      labelText: "name-placeholder".tr(),
                      bubbly: false,
                      initialValue: selectedTitle,
                      onChanged: (text) {
                        setSelectedTitle(text);
                      },
                      padding: EdgeInsetsDirectional.only(start: 4, end: 7),
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      topContentPadding: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 4),
              child: _buildAccountTypeSelector(context),
            ),
          ),
          if (_isSecurities)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 20, 4),
                child: _buildSecuritiesConfigCard(context),
              ),
            ),
          SliverToBoxAdapter(
            child: BrandSuggestionStrip(
              queryText: selectedTitle ?? "",
              selectedBrandId: BrandTagCodec.decodeWalletIcon(selectedIconName),
              preferBanks: !_isSecurities,
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 4),
              onSelect: (brand) => setSelectedBrand(brand),
              onClear: () => setSelectedBrand(null),
              onOpenPicker: _openWalletBrandPicker,
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 14),
          ),
          SliverToBoxAdapter(
            child: Container(
              height: 65,
              child: SelectColor(
                horizontalList: true,
                selectedColor: selectedColor,
                setSelectedColor: setSelectedColor,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 15),
          ),
          SliverToBoxAdapter(
            child: widget.wallet == null ||
                    widget.routesToPopAfterDelete ==
                        RoutesToPopAfterDelete.PreventDelete
                ? SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 24,
                      end: 24,
                      bottom: 10,
                    ),
                    child: SettingsContainer(
                      isOutlined: true,
                      onTap: () async {
                        if (widget.wallet != null)
                          mergeWalletPopup(
                            context,
                            walletOriginal: widget.wallet!,
                            routesToPopAfterDelete:
                                widget.routesToPopAfterDelete,
                          );
                      },
                      title: "merge-account".tr(),
                      icon: appStateSettings["outlinedIcons"]
                          ? Icons.merge_outlined
                          : Icons.merge_rounded,
                      iconScale: 1,
                      isWideOutlined: true,
                    ),
                  ),
          ),
          if (widget.wallet != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 20,
                  end: 20,
                  bottom: 10,
                ),
                child: WidgetSizeBuilder(widgetBuilder: (Size? size) {
                  return Container(
                    height: size?.height,
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 4),
                            child: SettingsContainer(
                              isOutlinedColumn: true,
                              isOutlined: true,
                              onTap: () async {
                                // Save any changes made to the wallet
                                await addWallet(popContext: false);
                                TransactionWallet wallet =
                                    await createTransactionWallet();
                                openBottomSheet(
                                  context,
                                  fullSnap: true,
                                  CorrectBalancePopup(wallet: wallet),
                                );
                              },
                              title: "correct-total-balance".tr(),
                              icon: appStateSettings["outlinedIcons"]
                                  ? Icons.library_add_outlined
                                  : Icons.library_add_rounded,
                              iconScale: 1,
                              isWideOutlined: true,
                              horizontalPadding: 5,
                            ),
                          ),
                        ),
                        if (Provider.of<AllWallets>(context)
                                .indexedByPk
                                .keys
                                .length >
                            1)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 4),
                              child: SettingsContainer(
                                isOutlinedColumn: true,
                                isOutlined: true,
                                onTap: () async {
                                  if (widget.wallet != null) {
                                    // Save any changes made to the wallet
                                    await addWallet(popContext: false);
                                    TransactionWallet wallet =
                                        await createTransactionWallet();
                                    openBottomSheet(
                                      context,
                                      fullSnap: true,
                                      TransferBalancePopup(
                                        wallet: wallet,
                                        allowEditWallet: false,
                                      ),
                                    );
                                  }
                                },
                                title: "transfer-balance".tr(),
                                icon: appStateSettings["outlinedIcons"]
                                    ? Icons.compare_arrows_outlined
                                    : Icons.compare_arrows_rounded,
                                iconScale: 1,
                                isWideOutlined: true,
                                horizontalPadding: 5,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 4),
                            child: SettingsContainer(
                              isOutlinedColumn: true,
                              isOutlined: true,
                              onTap: () async {
                                openDecimalPrecisionPopup();
                              },
                              title: "decimal-precision".tr(),
                              icon: appStateSettings["outlinedIcons"]
                                  ? Symbols.decimal_increase_sharp
                                  : Symbols.decimal_increase_rounded,
                              iconScale: 1,
                              isWideOutlined: true,
                              horizontalPadding: 5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          if (widget.wallet == null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 20,
                  end: 20,
                  bottom: 12,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: getColor(context, "lightDarkAccent"),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white12
                          : Colors.black12,
                    ),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextFont(
                                text: isVietnameseLocale(context)
                                    ? "Số dư ban đầu"
                                    : "Initial balance",
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Flexible(
                              child: TappableTextEntry(
                                title: convertToMoney(
                                  Provider.of<AllWallets>(context),
                                  currencyKey: selectedCurrency,
                                  initialBalance,
                                  decimals: selectedDecimals,
                                ),
                                placeholder: convertToMoney(
                                  Provider.of<AllWallets>(context),
                                  currencyKey: selectedCurrency,
                                  initialBalance,
                                ),
                                showPlaceHolderWhenTextEquals: convertToMoney(
                                  Provider.of<AllWallets>(context),
                                  currencyKey: selectedCurrency,
                                  0,
                                ),
                                onTap: () {
                                  openEnterInitialBalanceBottomSheet();
                                },
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                internalPadding: EdgeInsetsDirectional.symmetric(
                                    vertical: 2, horizontal: 6),
                                padding: EdgeInsetsDirectional.symmetric(
                                    vertical: 4, horizontal: 2),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white10
                            : Colors.black12,
                      ),
                      Tappable(
                        borderRadius: 18,
                        color: Colors.transparent,
                        onTap: () async {
                          openDecimalPrecisionPopup();
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                          child: Row(
                            children: [
                              Icon(
                                appStateSettings["outlinedIcons"]
                                    ? Symbols.decimal_increase_sharp
                                    : Symbols.decimal_increase_rounded,
                                size: 20,
                                color: getColor(context, "textLight"),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextFont(
                                      text: "decimal-precision".tr(),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    TextFont(
                                      text: isVietnameseLocale(context)
                                          ? (selectedDecimals == 0
                                              ? "Số nguyên (phù hợp VNĐ)"
                                              : "Hiển thị $selectedDecimals chữ số sau dấu phẩy")
                                          : (selectedDecimals == 0
                                              ? "Whole numbers (recommended for VND)"
                                              : (selectedDecimals == 1
                                                  ? "Show 1 decimal place"
                                                  : "Show $selectedDecimals decimal places")),
                                      fontSize: 11.5,
                                      textColor: getColor(context, "textLight"),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: TextFont(
                                  text: "$selectedDecimals",
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  textColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: getColor(context, "textLight"),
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 22,
                end: 22,
                top: 4,
                bottom: 2,
              ),
              child: TextFont(
                text: isVietnameseLocale(context) ? "Đơn vị tiền tệ" : "Currency",
                fontSize: 13,
                fontWeight: FontWeight.w700,
                textColor: getColor(context, "textLight"),
              ),
            ),
          ),
          CurrencyPicker(
            showExchangeRateInfoNotice: true,
            onSelected: setSelectedCurrency,
            initialCurrency: selectedCurrency,
            onHasFocus: () {
              // Disable scroll when focus - because iOS header height is different than that of Android.
              // Future.delayed(Duration(milliseconds: 500), () {
              //   addWalletPageKey.currentState?.scrollTo(250);
              // });
            },
          ),
          SliverToBoxAdapter(child: SizedBox(height: 65)),
          // SliverToBoxAdapter(
          //   child: KeyboardHeightAreaAnimated(),
          // ),
        ],
      ),
    );
  }

  Widget _buildAccountTypeSelector(BuildContext context) {
    final isVi = isVietnameseLocale(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final cardBg = getColor(context, "lightDarkAccent");

    Widget option({
      required bool securities,
      required IconData icon,
      required String title,
      required String subtitle,
    }) {
      final selected = _isSecurities == securities;
      return Expanded(
        child: Tappable(
          borderRadius: 14,
          color: selected ? primary.withOpacity(isDark ? 0.22 : 0.12) : cardBg,
          onTap: () {
            setState(() {
              _isSecurities = securities;
              if (securities && widget.wallet == null) {
                selectedCurrency = "vnd";
                selectedDecimals = 0;
              }
            });
            determineBottomButton();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? primary
                    : (isDark ? Colors.white12 : Colors.black12),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: selected ? primary : null),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFont(
                        text: title,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        maxLines: 1,
                      ),
                      TextFont(
                        text: subtitle,
                        fontSize: 10.5,
                        textColor: getColor(context, "textLight"),
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(
          securities: false,
          icon: Icons.account_balance_wallet_rounded,
          title: isVi ? "Ví thường" : "Regular",
          subtitle: isVi ? "Tiền mặt / NH" : "Cash / Bank",
        ),
        const SizedBox(width: 8),
        option(
          securities: true,
          icon: Icons.candlestick_chart_rounded,
          title: isVi ? "Chứng khoán" : "Securities",
          subtitle: isVi ? "Tiền + CP + Margin" : "Cash + Stocks + Margin",
        ),
      ],
    );
  }

  Widget _buildSecuritiesConfigCard(BuildContext context) {
    final isVi = isVietnameseLocale(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    Widget rateField(String label, TextEditingController ctrl) {
      return Expanded(
        child: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => determineBottomButton(),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(fontSize: 11.5),
            isDense: true,
            suffixText: '%',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: getColor(context, "lightDarkAccent"),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: primary.withOpacity(isDark ? 0.35 : 0.25),
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(
              () => _showStockConfigAdvanced = !_showStockConfigAdvanced,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 18, color: primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFont(
                          text: isVi
                              ? "Cấu hình phí, thuế & Margin"
                              : "Fees, Tax & Margin",
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        TextFont(
                          text: isVi
                              ? "Mua ${_buyFeeCtrl.text}% · Bán ${_sellFeeCtrl.text}% + ${_sellTaxCtrl.text}% · Cổ tức ${_divTaxCtrl.text}%"
                              : "Buy ${_buyFeeCtrl.text}% · Sell ${_sellFeeCtrl.text}% + ${_sellTaxCtrl.text}% · Div ${_divTaxCtrl.text}%",
                          fontSize: 11,
                          textColor: getColor(context, "textLight"),
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showStockConfigAdvanced
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                ],
              ),
            ),
          ),
          if (_showStockConfigAdvanced)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      rateField(isVi ? "Phí mua" : "Buy fee", _buyFeeCtrl),
                      const SizedBox(width: 8),
                      rateField(isVi ? "Phí bán" : "Sell fee", _sellFeeCtrl),
                      const SizedBox(width: 8),
                      rateField(isVi ? "Thuế bán" : "Sell tax", _sellTaxCtrl),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      rateField(isVi ? "Thuế cổ tức" : "Dividend tax", _divTaxCtrl),
                      const SizedBox(width: 8),
                      rateField(isVi ? "Lãi Margin/năm" : "Margin rate/yr", _marginRateCtrl),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      isVi
                          ? "Tính cổ tức tiền là thu nhập"
                          : "Count cash dividends as income",
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isVi
                          ? "Sau khấu trừ thuế TNCN tại nguồn (mặc định 5%)"
                          : "After withholding tax (default 5%)",
                      style: const TextStyle(fontSize: 11),
                    ),
                    value: _countDividendAsIncome,
                    onChanged: (v) {
                      setState(() => _countDividendAsIncome = v);
                      determineBottomButton();
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      isVi
                          ? "Loại tiền mua/bán CP khỏi chi tiêu"
                          : "Exclude stock trades from spending",
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isVi
                          ? "Khuyến nghị bật để ngân sách không bị đội ảo"
                          : "Recommended so budgets stay accurate",
                      style: const TextStyle(fontSize: 11),
                    ),
                    value: _excludeTradesFromSpending,
                    onChanged: (v) {
                      setState(() => _excludeTradesFromSpending = v);
                      determineBottomButton();
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class CorrectBalancePopup extends StatefulWidget {
  const CorrectBalancePopup({
    required this.wallet,
    this.showAllEditDetails = false,
    super.key,
  });
  final TransactionWallet wallet;
  final bool showAllEditDetails;

  @override
  State<CorrectBalancePopup> createState() => _CorrectBalancePopupState();
}

class _CorrectBalancePopupState extends State<CorrectBalancePopup> {
  double enteredAmount = 0;
  bool isNegative = false;
  TimeOfDay? selectedTime = null;
  DateTime? selectedDateTime = null;
  String selectedTitle = "";

  @override
  Widget build(BuildContext context) {
    Widget editTransferDetails = Column(
      children: [
        TextInput(
          icon: appStateSettings["outlinedIcons"]
              ? Icons.title_outlined
              : Icons.title_rounded,
          autoFocus: widget.showAllEditDetails == false,
          onChanged: (text) async {
            selectedTitle = text;
          },
          onEditingComplete: widget.showAllEditDetails == true
              ? null
              : () {
                  if (widget.showAllEditDetails) maybePopRoute(context);
                },
          initialValue: selectedTitle,
          labelText: "transfer-balance".tr(),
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
      title: "correct-balance".tr(),
      subtitle: widget.wallet.name,
      underTitleSpace: false,
      outsideExtraWidget: widget.showAllEditDetails
          ? null
          : OutsideExtraWidgetIconButton(
              iconData: appStateSettings["outlinedIcons"]
                  ? Icons.edit_outlined
                  : Icons.edit_rounded,
              onPressed: () async {
                await openBottomSheet(
                  context,
                  popupWithKeyboard: true,
                  PopupFramework(
                    child: editTransferDetails,
                    title: "transaction-details".tr(),
                  ),
                );
                setState(() {});
              },
            ),
      child: StreamBuilder<double?>(
        stream: database.watchTotalOfWalletNoConversion(
          widget.wallet.walletPk,
        ),
        builder: (context, snapshot) {
          double totalWalletAmount = snapshot.data ?? 0;
          return Column(
            children: [
              if (widget.showAllEditDetails)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 15),
                  child: editTransferDetails,
                ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextFont(
                    autoSizeText: true,
                    maxLines: 1,
                    minFontSize: 16,
                    text: convertToMoney(
                      Provider.of<AllWallets>(context),
                      totalWalletAmount,
                      currencyKey: widget.wallet.currency,
                      decimals: widget.wallet.decimals,
                    ),
                    textAlign: TextAlign.center,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.symmetric(horizontal: 10),
                    child: Icon(
                      appStateSettings["outlinedIcons"]
                          ? Icons.arrow_forward_outlined
                          : Icons.arrow_forward_rounded,
                    ),
                  ),
                  AnimatedSizeSwitcher(
                    clipBehavior: Clip.none,
                    child: TextFont(
                      key: ValueKey(enteredAmount.toString()),
                      autoSizeText: true,
                      maxLines: 1,
                      minFontSize: 16,
                      text: convertToMoney(
                        Provider.of<AllWallets>(context),
                        enteredAmount,
                        currencyKey: widget.wallet.currency,
                        decimals: widget.wallet.decimals,
                        forceAbsoluteZero: false,
                      ),
                      textAlign: TextAlign.center,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 5),
              Builder(builder: (context) {
                double difference = (enteredAmount - totalWalletAmount);
                return AmountWithColorAndArrow(
                  showIncomeArrow: true,
                  totalSpent: difference,
                  fontSize: 20,
                  iconSize: 24,
                  iconWidth: 15,
                  countNumberDuration: Duration(milliseconds: 300),
                  currencyKey: widget.wallet.currency,
                );
              }),
              SizedBox(height: 8),
              SelectAmount(
                // Rerender when has data, so that the initialValue of negative-amount if correct
                // Also render if no data, because that means the wallet is empty
                // We still want users to be able to correct the amount
                key: ValueKey(snapshot.hasData == false),
                extraWidgetAboveNumbers: SettingsContainerSwitch(
                  title: "negative-amount".tr(),
                  onSwitched: (value) {
                    setState(() {
                      isNegative = value;
                      if (isNegative == true)
                        enteredAmount = enteredAmount.abs() * -1;
                      else
                        enteredAmount = enteredAmount.abs();
                    });
                  },
                  enableBorderRadius: true,
                  initialValue: totalWalletAmount < 0,
                  syncWithInitialValue: false,
                  runOnSwitchedInitially: true,
                  icon: appStateSettings["outlinedIcons"]
                      ? Icons.exposure_outlined
                      : Icons.exposure_rounded,
                ),
                showEnteredNumber: false,
                amountPassed: "0",
                setSelectedAmount: (amount, calculation) {
                  setState(() {
                    if (isNegative == true)
                      enteredAmount = amount.abs() * -1;
                    else
                      enteredAmount = amount.abs();
                  });
                },
                allowZero: true,
                next: () async {
                  await correctWalletBalance(
                    context,
                    enteredAmount - totalWalletAmount,
                    enteredAmount,
                    widget.wallet,
                    selectedDateTime,
                    selectedTitle,
                  );
                  savingHapticFeedback();
                  popRoute(context);
                },
                nextLabel: "update-total-balance".tr(),
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<bool> correctWalletBalance(
    BuildContext context,
    double differenceAmount,
    double newAmount,
    TransactionWallet wallet,
    DateTime? dateTime,
    String title) async {
  String transferString = wallet.name +
      ": " +
      convertToMoney(
        Provider.of<AllWallets>(context, listen: false),
        newAmount,
        currencyKey: wallet.currency,
        decimals: wallet.decimals,
      );

  String note = "updated-total-balance".tr() + "\n" + transferString;

  await createCorrectionTransaction(
    differenceAmount,
    wallet,
    note: note,
    dateTime: dateTime,
    title: title,
  );

  openSnackbar(
    SnackbarMessage(
      title: "updated-total-balance".tr(),
      description: transferString,
      icon: appStateSettings["outlinedIcons"]
          ? Icons.library_add_outlined
          : Icons.library_add_rounded,
    ),
  );

  return true;
}

Future<TransactionCategory> initializeBalanceCorrectionCategory() async {
  try {
    return await database.getCategory("0").$2;
  } catch (e) {
    print(
        e.toString() + "- creating default category amount balancing category");
    int numberOfCategories =
        (await database.getTotalCountOfCategories())[0] ?? 0;

    await database.createOrUpdateCategory(
      insert: false,
      updateSharedEntry: false,
      TransactionCategory(
        categoryPk: "0",
        name: "default-category-account-amount-balancing".tr(),
        colour: toHexString(Colors.blueGrey),
        iconName: "charts.png",
        dateCreated: DateTime.now(),
        dateTimeModified: null,
        order: numberOfCategories,
        income: false,
      ),
    );
    return await database.getCategory("0").$2;
  }
}

Future<String?> createCorrectionTransaction(
  double amount,
  TransactionWallet wallet, {
  String? note,
  DateTime? dateTime,
  String? title,
  String? pairedTransactionFk,
  String? objectiveLoanPk,
}) async {
  await initializeBalanceCorrectionCategory();

  int? rowId = await database.createOrUpdateTransaction(
    insert: true,
    updateSharedEntry: false,
    Transaction(
      pairedTransactionFk: pairedTransactionFk,
      transactionPk: "-1",
      name: title ?? "",
      amount: amount,
      note: note ?? "",
      categoryFk: "0",
      walletFk: wallet.walletPk,
      dateCreated: dateTime ?? DateTime.now(),
      income: amount > 0,
      paid: true,
      skipPaid: false,
      objectiveLoanFk: objectiveLoanPk,
    ),
  );
  if (rowId != null) {
    final Transaction transactionJustAdded =
        await database.getTransactionFromRowId(rowId);
    return transactionJustAdded.transactionPk;
  }
  return null;
}

class TransferBalancePopup extends StatefulWidget {
  const TransferBalancePopup({
    required this.wallet,
    required this.allowEditWallet,
    this.showAllEditDetails = false,
    this.initialAmount,
    this.initialDate,
    this.initialTitle,
    this.initialObjectiveLoanPk,
    this.initialIsNegative,
    this.initialToWallet,
    super.key,
  });
  final TransactionWallet? wallet;
  final bool allowEditWallet;
  final bool showAllEditDetails;
  final double? initialAmount;
  final DateTime? initialDate;
  final String? initialTitle;
  final String? initialObjectiveLoanPk;
  final bool? initialIsNegative;
  final TransactionWallet? initialToWallet;

  @override
  State<TransferBalancePopup> createState() => _TransferBalancePopupState();
}

class _TransferBalancePopupState extends State<TransferBalancePopup> {
  DateTime dateInitialized = DateTime.now();
  late double enteredAmount = widget.initialAmount ?? 0;
  late bool isNegative = widget.initialIsNegative ?? false;
  late TransactionWallet? walletFrom = widget.wallet;
  late TransactionWallet? walletTo = widget.initialToWallet;
  late TimeOfDay? selectedTime = widget.initialDate != null
      ? TimeOfDay(
          hour: widget.initialDate!.hour, minute: widget.initialDate!.minute)
      : null;
  late DateTime? selectedDateTime = widget.initialDate ?? null;
  late String selectedTitle = widget.initialTitle ?? "";
  late TransactionWallet? walletForCurrency =
      Provider.of<AllWallets>(context, listen: false)
                  .indexedByPk[appStateSettings["selectedWalletPk"]]
                  ?.currency ==
              widget.wallet?.currency
          ? widget.wallet
          : Provider.of<AllWallets>(context, listen: false)
              .indexedByPk[appStateSettings["selectedWalletPk"]];

  // double transferFee = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () async {
      if (widget.wallet == null) {
        walletFrom = await database
            .getWalletInstance(appStateSettings["selectedWalletPk"]);
        setState(() {});
      }
    });
  }

  Widget walletSelector(TransactionWallet? wallet,
      Function(TransactionWallet wallet) onSelected) {
    return Opacity(
      opacity: wallet == null ? 0.5 : 1,
      child: AnimatedSizeSwitcher(
        clipBehavior: Clip.none,
        child: Tappable(
          key: ValueKey(wallet?.walletPk),
          color: getColor(context, "lightDarkAccentHeavyLight"),
          borderRadius: 12,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: HexColor(wallet?.colour,
                        defaultColor: Theme.of(context).colorScheme.primary)
                    .withOpacity(0.7),
                width: 2,
              ),
              borderRadius: BorderRadiusDirectional.all(Radius.circular(12)),
            ),
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12, vertical: 8),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 2),
              child: TextFont(
                text: (wallet?.name ?? "select-account".tr()) +
                    (wallet != null
                        ? "\n" + (wallet.currency ?? "").toUpperCase()
                        : ""),
                fontSize: 17,
                textAlign: TextAlign.center,
                maxLines: 3,
              ),
            ),
          ),
          onTap: () async {
            dynamic result = await selectWalletPopup(
              context,
              selectedWallet: wallet,
              allowEditWallet: widget.allowEditWallet,
            );
            if (result is TransactionWallet) {
              onSelected(result);
            }
          },
        ),
      ),
    );
  }

  Future<void> transferBalance() async {
    AllWallets allWallets = Provider.of<AllWallets>(context, listen: false);

    // Convert the entered amount to the primary currency, then create transactions
    if (walletForCurrency != null) {
      enteredAmount = enteredAmount *
          amountRatioToPrimaryCurrencyGivenPk(
              allWallets, walletForCurrency!.walletPk);
    }

    TransactionWallet walletFrom = this.walletFrom ??
        Provider.of<AllWallets>(context, listen: false)
            .indexedByPk[appStateSettings["selectedWalletPk"]]!;
    if (walletTo == null) {
      dynamic result = await selectWalletPopup(
        context,
        selectedWallet: walletTo,
        allowEditWallet: widget.allowEditWallet,
      );
      if (result is TransactionWallet) {
        setState(() {
          walletTo = result;
        });
      }
      return;
    }

    if (walletFrom.walletPk == walletTo?.walletPk) {
      openSnackbar(
        SnackbarMessage(
          icon: appStateSettings["outlinedIcons"]
              ? Icons.warning_outlined
              : Icons.warning_rounded,
          title: "same-accounts".tr(),
          description: "select-2-different-accounts".tr(),
        ),
      );
      return;
    }

    String transferString = getWalletStringName(allWallets, walletFrom) +
        (isNegative ? " ← " : " → ") +
        getWalletStringName(allWallets, walletTo);

    String note = "transferred-balance".tr() + "\n" + transferString;

    // Want these times to be the same so we know the pairing of balance corrections
    DateTime selectedDateTimeSetToNow = selectedDateTime ?? DateTime.now();

    String? transactionPk = await createCorrectionTransaction(
      enteredAmount *
          getAmountRatioWalletTransferTo(allWallets, walletTo!.walletPk),
      walletTo!,
      note: note,
      dateTime: selectedDateTimeSetToNow.add(Duration(seconds: 1)),
      title: selectedTitle == ""
          ? (allWallets.indexedByPk[walletTo!.walletPk]!.name +
              " " +
              (isNegative ? "transfer-out".tr() : "transfer-in".tr()))
          : selectedTitle,
    );

    await createCorrectionTransaction(
      objectiveLoanPk: widget.initialObjectiveLoanPk,
      pairedTransactionFk: transactionPk,
      enteredAmount *
          getAmountRatioWalletTransferFrom(allWallets, walletFrom.walletPk),
      walletFrom,
      note: note,
      dateTime: selectedDateTimeSetToNow,
      title: selectedTitle == ""
          ? (allWallets.indexedByPk[walletFrom.walletPk]!.name +
              " " +
              (isNegative == false ? "transfer-out".tr() : "transfer-in".tr()))
          : selectedTitle,
    );
    // Deal with transfer fee
    // if (transferFee != 0) {
    //   String transferFeeNote = "transfer-fee".tr() +
    //       "\n" +
    //       "from".tr().capitalizeFirst +
    //       " " +
    //       walletFrom.name;
    //   await createCorrectionTransaction(
    //     (transferFee *
    //                 getAmountRatioWalletTransferFrom(
    //                     allWallets, walletFrom.walletPk))
    //             .abs() *
    //         -1,
    //     walletFrom,
    //     note: transferFeeNote,
    //     // Subtract 2 seconds so it's not in close proximity to the other paired balance correction
    //     // This is because getCloselyRelatedBalanceCorrectionTransaction relies on the time...
    //     dateTime: selectedDateTimeSetToNow
    //         .subtract(Duration(seconds: 2)),
    //     title: selectedTitle == ""
    //         ? "transfer-fee".tr()
    //         : selectedTitle,
    //   );
    // }

    openSnackbar(
      SnackbarMessage(
        title: "transferred-balance".tr(),
        description: transferString,
        icon: appStateSettings["outlinedIcons"]
            ? Icons.compare_arrows_outlined
            : Icons.compare_arrows_rounded,
      ),
    );
    savingHapticFeedback();
    if (DemoModeManager.isActive) {
      DemoTourController.instance.notifyEvent(DemoTourEvents.transferCompleted);
    }
    popRoute(context, true);
  }

  @override
  Widget build(BuildContext context) {
    Widget editTransferDetails = Column(
      children: [
        TextInput(
          icon: appStateSettings["outlinedIcons"]
              ? Icons.title_outlined
              : Icons.title_rounded,
          autoFocus: widget.showAllEditDetails == false,
          onChanged: (text) async {
            selectedTitle = text;
          },
          initialValue: selectedTitle,
          labelText: "transfer-balance".tr(),
          padding: EdgeInsetsDirectional.zero,
        ),
        SizedBox(height: 13),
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
      title: "transfer-balance".tr(),
      underTitleSpace: false,
      outsideExtraWidget: widget.showAllEditDetails
          ? null
          : OutsideExtraWidgetIconButton(
              iconData: null,
              customIconWidget: SelectedIconForIconButton(
                iconData: appStateSettings["outlinedIcons"]
                    ? Icons.edit_outlined
                    : Icons.edit_rounded,
                isSelected:
                    selectedDateTime != null || selectedTitle.trim() != "",
              ),
              onPressed: () async {
                await openBottomSheet(
                  context,
                  popupWithKeyboard: true,
                  PopupFramework(
                    child: Column(
                      children: [
                        editTransferDetails,
                        SizedBox(height: 13),
                        Button(
                          label: "set-details".tr(),
                          onTap: () {
                            popRoute(context);
                          },
                        ),
                      ],
                    ),
                    title: "transaction-details".tr(),
                  ),
                );
                setState(() {});
              }),
      child: Column(
        children: [
          if (widget.showAllEditDetails)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 10),
              child: editTransferDetails,
            ),
          SizedBox(height: 13),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 10,
            children: [
              walletSelector(walletFrom, (wallet) {
                setState(() {
                  walletFrom = wallet;
                });
              }),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
                child: Tappable(
                  color: dynamicPastel(
                    context,
                    Theme.of(context)
                        .colorScheme
                        .secondaryContainer
                        .withOpacity(0.5),
                    inverse: true,
                  ),
                  borderRadius: 100,
                  onTap: () {
                    setState(() {
                      isNegative = !isNegative;
                      if (isNegative == true)
                        enteredAmount = enteredAmount.abs() * -1;
                      else
                        enteredAmount = enteredAmount.abs();
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(8.0),
                    child: AnimatedRotation(
                      duration: Duration(milliseconds: 1200),
                      turns: isNegative ? 0.5 : 1,
                      curve: ElasticOutCurve(0.6),
                      child: Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.arrow_forward_outlined
                            : Icons.arrow_forward_rounded,
                      ),
                    ),
                  ),
                ),
              ),
              walletSelector(walletTo, (wallet) {
                setState(() {
                  walletTo = wallet;
                });
              }),
            ],
          ),
          SelectAmount(
            amountTappableBuilder: (onLongPress, amountConverted) {
              return Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 3, top: 6),
                child: Center(
                  child: Tappable(
                    onLongPress: onLongPress,
                    color: Colors.transparent,
                    borderRadius: 15,
                    onTap: Provider.of<AllWallets>(context)
                            .allContainSameCurrency()
                        ? null
                        : () async {
                            // Always ensure that the current widget.wallet appears in the list!

                            Set<String> uniqueCurrencies = {
                              widget.wallet?.currency ?? ""
                            };
                            List<TransactionWallet> duplicateCurrencyWallets =
                                [];

                            for (TransactionWallet wallet
                                in Provider.of<AllWallets>(context,
                                        listen: false)
                                    .list) {
                              if (!uniqueCurrencies
                                  .add(wallet.currency ?? "")) {
                                duplicateCurrencyWallets.add(wallet);
                              }
                            }

                            duplicateCurrencyWallets.removeWhere(
                                (w) => w.walletPk == widget.wallet?.walletPk);

                            dynamic result = await selectWalletPopup(
                              context,
                              removeWalletPks: duplicateCurrencyWallets
                                  .map((wallet) => wallet.walletPk)
                                  .toList(),
                              title: "select-currency".tr(),
                              selectedWallet: walletForCurrency,
                              allowEditWallet: false,
                              currencyOnly: true,
                            );
                            if (result is TransactionWallet)
                              setState(() {
                                walletForCurrency = result;
                              });
                          },
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                          vertical: 7, horizontal: 11),
                      child: AnimatedSizeSwitcher(
                        clipBehavior: Clip.none,
                        child: TextFont(
                          key: ValueKey(enteredAmount.toString() +
                              (walletForCurrency?.currency ?? "")),
                          autoSizeText: true,
                          maxLines: 1,
                          minFontSize: 16,
                          text: convertToMoney(
                            Provider.of<AllWallets>(context),
                            enteredAmount
                                .abs(), //We flip the arrow instead of showing negative
                            addCurrencyName: true,
                            currencyKey: walletForCurrency?.currency ?? null,
                          ),
                          textAlign: TextAlign.center,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
            // extraWidgetAboveNumbers: SettingsContainerSwitch(
            //   title: "withdraw-amount".tr(),
            //   onSwitched: (value) {
            //     setState(() {
            //       isNegative = value;
            //       if (isNegative == true)
            //         enteredAmount = enteredAmount.abs() * -1;
            //       else
            //         enteredAmount = enteredAmount.abs();
            //     });
            //   },
            //   enableBorderRadius: true,
            //   initialValue: false,
            //   syncWithInitialValue: false,
            //   runOnSwitchedInitially: true,
            // ),
            hideNextButton: true,
            showCalculation: false,
            amountPassed: enteredAmount.toString(),
            setSelectedAmount: (amount, calculation) {
              setState(() {
                if (isNegative == true)
                  enteredAmount = amount.abs() * -1;
                else
                  enteredAmount = amount.abs();
              });
            },
            allowZero: true,
          ),
          Row(
            children: [
              // Padding(
              //   padding: const EdgeInsetsDirectional.only(end: 5),
              //   child: Button(
              //     label: transferFee == 0
              //         ? "transfer-fee".tr()
              //         : convertToMoney(
              //             Provider.of<AllWallets>(context),
              //             transferFee.abs(),
              //             addCurrencyName: true,
              //           ),
              //     onTap: () async {
              //       await openBottomSheet(
              //         context,
              //         fullSnap: true,
              //         PopupFramework(
              //           title: "transfer-fee".tr(),
              //           subtitle: "deducted-from".tr().capitalizeFirst +
              //               " " +
              //               walletFrom.name,
              //           hasPadding: false,
              //           underTitleSpace: false,
              //           child: SelectAmount(
              //             padding: EdgeInsetsDirectional.symmetric(horizontal: 18),
              //             onlyShowCurrencyIcon: true,
              //             allowZero: true,
              //             allDecimals: true,
              //             convertToMoney: true,
              //             setSelectedAmount: (amount, __) {
              //               transferFee = amount;
              //             },
              //             amountPassed: transferFee.toString(),
              //             next: () {
              //               popRoute(context);
              //             },
              //             nextLabel: "set-amount".tr(),
              //             currencyKey: null,
              //             enableWalletPicker: false,
              //           ),
              //         ),
              //       );
              //       setState(() {});
              //     },
              //     color: Theme.of(context).colorScheme.tertiaryContainer,
              //     textColor: Theme.of(context).colorScheme.onTertiaryContainer,
              //   ),
              // ),
              Expanded(
                child: DemoTourTarget(
                  id: DemoTourTargetIds.transferConfirmBtn,
                  borderRadius: 16,
                  child: Button(
                    expandedLayout: true,
                    label: walletTo == null
                        ? "select-account".tr()
                        : "transfer-amount".tr(),
                    onTap: transferBalance,
                  ),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }
}

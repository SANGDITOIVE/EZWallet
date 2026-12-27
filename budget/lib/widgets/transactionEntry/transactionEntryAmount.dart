import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/countNumber.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/src/provider.dart';

import 'incomeAmountArrow.dart';

class TransactionEntryAmount extends StatelessWidget {
  const TransactionEntryAmount({
    required this.transaction,
    required this.showOtherCurrency,
    required this.unsetCustomCurrency,
    super.key,
  });
  final Transaction transaction;
  final bool showOtherCurrency;
  final bool unsetCustomCurrency;

  @override
  Widget build(BuildContext context) {
    final allWallets = Provider.of<AllWallets>(context);
    final wallet = allWallets.indexedByPk[transaction.walletFk];
    final resolved = resolveDisplayAmountForWallet(
      allWallets,
      amount: transaction.amount.abs(),
      walletCurrency: wallet?.currency,
    );
    final double count = resolved.amount;
    final String? primaryCurrencyKey =
        resolved.missingRate ? resolved.sourceCurrencyKey : null;
    final bool showUnconvertedLabel = resolved.showUnconvertedBadge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            CountNumber(
              count: count,
              duration: Duration(milliseconds: 1000),
              initialCount: count,
              textBuilder: (number) {
                return Row(
                  children: [
                    AnimatedSizeSwitcher(
                      child:
                          ((transaction.type == TransactionSpecialType.credit ||
                                      transaction.type ==
                                          TransactionSpecialType.debt) &&
                                  transaction.paid == false)
                              ? SizedBox.shrink()
                              : IncomeOutcomeArrow(
                                  isIncome: transaction.income,
                                  color: getTransactionAmountColor(
                                    context,
                                    transaction,
                                  ),
                                  width: 15,
                                  iconSize: 24,
                                ),
                    ),
                    TextFont(
                      text: convertToMoney(
                        allWallets,
                        number,
                        finalNumber: count,
                        currencyKey: primaryCurrencyKey,
                        decimals: resolved.missingRate
                            ? (wallet?.decimals ?? 2)
                            : null,
                      ),
                      fontSize: 19 - (showOtherCurrency ? 1 : 0),
                      fontWeight: FontWeight.bold,
                      textColor:
                          getTransactionAmountColor(context, transaction),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
        // Original amount (or unconverted status when rates are missing — T1):
        AnimatedSizeSwitcher(
          child: showUnconvertedLabel
              ? TextFont(
                  key: ValueKey(2),
                  text:
                      '${resolved.sourceCurrencyKey?.toUpperCase() ?? ''} · ${'currency.unconverted'.tr()}',
                  fontSize: 11,
                  textColor: ProTokens.of(context).textSecondary,
                )
              : showOtherCurrency
                  ? TextFont(
                      key: ValueKey(1),
                      text: convertToMoney(
                        allWallets,
                        transaction.amount.abs(),
                        decimals: wallet?.decimals ?? 2,
                        currencyKey: wallet?.currency,
                        addCurrencyName: true,
                      ),
                      fontSize: 12,
                      textColor: getTransactionAmountColor(context, transaction),
                    )
                  : Container(
                      key: ValueKey(0),
                    ),
        ),
      ],
    );
  }
}

Color getTransactionAmountColor(BuildContext context, Transaction transaction) {
  Color color = transaction.objectiveLoanFk != null && transaction.paid
      ? transaction.income
          ? ProTokens.of(context).expense
          : ProTokens.of(context).info
      : (transaction.type == TransactionSpecialType.credit ||
                  transaction.type == TransactionSpecialType.debt) &&
              transaction.paid
          ? transaction.type == TransactionSpecialType.credit
              ? ProTokens.of(context).info
              : transaction.type == TransactionSpecialType.debt
                  ? ProTokens.of(context).expense
                  : ProTokens.of(context).textSecondary
          : (transaction.type == TransactionSpecialType.credit ||
                      transaction.type == TransactionSpecialType.debt) &&
                  transaction.paid == false
              ? ProTokens.of(context).textSecondary
              : transaction.paid
                  ? transaction.income == true
                      ? ProTokens.of(context).income
                      : ProTokens.of(context).expense
                  : transaction.skipPaid
                      ? ProTokens.of(context).textSecondary
                      : transaction.dateCreated.millisecondsSinceEpoch <=
                              DateTime.now().millisecondsSinceEpoch
                          ? ProTokens.of(context).textSecondary
                          // ProTokens.of(context).expense
                          : ProTokens.of(context).textSecondary;
  if (transaction.paid == true && transaction.categoryFk == "0") {
    if (appStateSettings["balanceTransferAmountColor"] == "no-color") {
      return ProTokens.of(context).textPrimary.withOpacity(0.95);
    } else {
      return dynamicPastel(context, color,
          inverse: true, amountLight: 0.3, amountDark: 0.25);
    }
  }
  return color;
}

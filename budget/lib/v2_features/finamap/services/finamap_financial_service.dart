import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';

/// Financial aggregation rules for FinaMap MVP (per plan Section 5 / P1.3).
///
/// Computes **gross confirmed expense only**:
/// - Includes: `!tx.income && tx.paid && !tx.skipPaid`
/// - Excludes:
///   - Internal transfers (`pairedTransactionFk != null && isNotEmpty`)
///   - Loans / debts (`type == TransactionSpecialType.credit || debt`)
///   - Balance adjustments (`categoryFk == '0'`)
///   - Deleted transactions (absent from [allTransactions])
/// - Multi-currency: converts each transaction's `abs(amount)` from its wallet
///   currency into [primaryCurrency] using current [exchangeRates].
/// - Explicitly reports `includesRefundDeduction = false` because EZWallet's
///   `Transactions` table currently has no dedicated refund field.
class FinaMapFinancialService {
  const FinaMapFinancialService._();

  static bool isCountableExpense(Transaction tx) {
    if (tx.income) return false;
    if (!tx.paid || tx.skipPaid) return false;
    if (tx.pairedTransactionFk != null &&
        tx.pairedTransactionFk!.trim().isNotEmpty) {
      return false;
    }
    if (tx.type == TransactionSpecialType.credit ||
        tx.type == TransactionSpecialType.debt) {
      return false;
    }
    if (tx.categoryFk == '0') {
      return false;
    }
    return true;
  }

  /// Converts [amount] from [fromCurrency] to [primaryCurrency].
  /// [exchangeRates] follows EZWallet convention: units of currency per 1 USD
  /// (or normalized base). If either currency is missing, returns [amount].
  static double convertToPrimaryCurrency({
    required double amount,
    required String? fromCurrency,
    required String primaryCurrency,
    required Map<String, double> exchangeRates,
  }) {
    final src = (fromCurrency ?? primaryCurrency).trim().toLowerCase();
    final dst = primaryCurrency.trim().toLowerCase();
    if (src.isEmpty || dst.isEmpty || src == dst) return amount;
    final srcRate = exchangeRates[src];
    final dstRate = exchangeRates[dst];
    if (srcRate == null || dstRate == null || srcRate <= 0 || dstRate <= 0) {
      return amount;
    }
    return (amount / srcRate) * dstRate;
  }

  static Map<String, PlaceSpendingSummary> computeSpendingByPlace({
    required List<Transaction> allTransactions,
    required List<FinaMapTxLink> links,
    required Map<String, TransactionWallet> walletsByPk,
    required String primaryCurrency,
    Map<String, double> exchangeRates = const <String, double>{},
  }) {
    final txByPk = <String, Transaction>{
      for (final tx in allTransactions) tx.transactionPk: tx,
    };

    final totals = <String, double>{};
    final counts = <String, int>{};

    for (final link in links) {
      if (link.deleted) continue;
      final tx = txByPk[link.transactionPk];
      if (tx == null) continue;
      if (!isCountableExpense(tx)) continue;
      final wallet = walletsByPk[tx.walletFk];
      final converted = convertToPrimaryCurrency(
        amount: tx.amount.abs(),
        fromCurrency: wallet?.currency,
        primaryCurrency: primaryCurrency,
        exchangeRates: exchangeRates,
      );
      totals[link.placeId] = (totals[link.placeId] ?? 0.0) + converted;
      counts[link.placeId] = (counts[link.placeId] ?? 0) + 1;
    }

    final result = <String, PlaceSpendingSummary>{};
    for (final entry in totals.entries) {
      result[entry.key] = PlaceSpendingSummary(
        grossExpensePrimary: entry.value.roundToDouble(),
        transactionCount: counts[entry.key] ?? 0,
        includesRefundDeduction: false,
      );
    }
    return result;
  }

  static PlaceSpendingSummary computeSpendingForPlace({
    required String placeId,
    required List<Transaction> allTransactions,
    required List<FinaMapTxLink> links,
    required Map<String, TransactionWallet> walletsByPk,
    required String primaryCurrency,
    Map<String, double> exchangeRates = const <String, double>{},
  }) {
    final all = computeSpendingByPlace(
      allTransactions: allTransactions,
      links: links,
      walletsByPk: walletsByPk,
      primaryCurrency: primaryCurrency,
      exchangeRates: exchangeRates,
    );
    return all[placeId] ??
        const PlaceSpendingSummary(
          grossExpensePrimary: 0,
          transactionCount: 0,
          includesRefundDeduction: false,
        );
  }
}

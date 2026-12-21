/// Strict VNĐ integer amount mapper between v2 tables (`amount_minor: INTEGER`)
/// and Cashew's legacy `Transactions.amount` (`REAL`, negative for expense, positive for income).
class VndAmountMapper {
  const VndAmountMapper._();

  /// Converts a raw double amount into rounded integer VNĐ (`>= 0`).
  static int toMinorInt(double rawAmount) {
    if (rawAmount.isNaN || rawAmount.isInfinite) {
      throw ArgumentError.value(rawAmount, 'rawAmount', 'Amount must be finite');
    }
    return rawAmount.abs().round();
  }

  /// Converts integer VNĐ (`amountMinor`) into Cashew's signed `REAL` ledger value.
  /// Cashew convention: expenses are negative (`-amount`), income is positive (`+amount`).
  static double toCashewSignedDouble(int amountMinor, {required bool isIncome}) {
    final absVal = amountMinor.abs().toDouble();
    return isIncome ? absVal : -absVal;
  }

  /// Converts a Cashew `Transactions.amount` double back into rounded integer VNĐ.
  static int fromCashewDouble(double cashewAmount) {
    return toMinorInt(cashewAmount);
  }

  /// Formats integer VNĐ using Vietnamese dot grouping (e.g., `150.000 ₫`).
  static String formatVnd(
    int amountMinor, {
    bool showSign = false,
    bool isIncome = true,
    String suffix = ' ₫',
  }) {
    final absVal = amountMinor.abs();
    final digits = absVal.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromRight = digits.length - i;
      buffer.write(digits[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buffer.write('.');
      }
    }
    final signPrefix = showSign
        ? (absVal == 0 ? '' : (isIncome ? '+' : '-'))
        : (amountMinor < 0 ? '-' : '');
    return '$signPrefix${buffer.toString()}$suffix';
  }

  /// Formats integer VNĐ compactly for tight badges/subtitles (e.g., `12,5tr`, `850k`, `1,2tỷ`).
  static String formatCompactVnd(int amountMinor) {
    final absVal = amountMinor.abs();
    final sign = amountMinor < 0 ? '-' : '';
    if (absVal >= 1000000000) {
      return '$sign${(absVal / 1000000000).toStringAsFixed(absVal % 1000000000 == 0 ? 0 : 1)}tỷ';
    }
    if (absVal >= 1000000) {
      return '$sign${(absVal / 1000000).toStringAsFixed(absVal % 1000000 == 0 ? 0 : 1)}tr';
    }
    if (absVal >= 1000) {
      return '$sign${(absVal / 1000).round()}k';
    }
    return '$sign${absVal}đ';
  }
}

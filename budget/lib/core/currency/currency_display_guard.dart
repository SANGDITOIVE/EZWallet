// Path: lib/core/currency/currency_display_guard.dart
import 'package:flutter/foundation.dart';

/// Pure result of resolving how to display a monetary amount across currencies.
///
/// Enforces invariant **T1**: never attach a target currency symbol (`£`, `$`,
/// etc.) to an unconverted number from another currency when no exchange rate
/// is available.
@immutable
class CurrencyDisplayResolution {
  const CurrencyDisplayResolution({
    required this.amount,
    required this.currencyKey,
    required this.sourceCurrencyKey,
    required this.targetCurrencyKey,
    required this.isConverted,
    required this.missingRate,
    required this.ratioApplied,
  });

  final double amount;
  final String? currencyKey;
  final String? sourceCurrencyKey;
  final String? targetCurrencyKey;
  final bool isConverted;
  final bool missingRate;
  final double ratioApplied;

  /// True when the amount belongs to a different currency than the primary
  /// display currency and no exchange rate was loaded or configured.
  bool get showUnconvertedBadge => missingRate && !isConverted;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CurrencyDisplayResolution &&
          other.amount == amount &&
          other.currencyKey == currencyKey &&
          other.sourceCurrencyKey == sourceCurrencyKey &&
          other.targetCurrencyKey == targetCurrencyKey &&
          other.isConverted == isConverted &&
          other.missingRate == missingRate &&
          other.ratioApplied == ratioApplied;

  @override
  int get hashCode => Object.hash(
        amount,
        currencyKey,
        sourceCurrencyKey,
        targetCurrencyKey,
        isConverted,
        missingRate,
        ratioApplied,
      );
}

String? _normalizeCurrency(String? key) {
  if (key == null) return null;
  final trimmed = key.trim().toLowerCase();
  return trimmed.isEmpty ? null : trimmed;
}

double? _lookupRate(
  String currencyKey,
  Map<dynamic, dynamic>? customRates,
  Map<dynamic, dynamic>? cachedRates,
) {
  // USD is the pivot currency of the exchange-rate map.
  if (currencyKey == 'usd') {
    final dynamic customUsd = customRates?['usd'];
    if (customUsd is num && customUsd.isFinite && customUsd > 0) {
      return customUsd.toDouble();
    }
    return 1.0;
  }

  final dynamic custom = customRates?[currencyKey] ??
      customRates?[currencyKey.toUpperCase()];
  if (custom is num && custom.isFinite && custom > 0) {
    return custom.toDouble();
  }

  final dynamic cached = cachedRates?[currencyKey] ??
      cachedRates?[currencyKey.toUpperCase()];
  if (cached is num && cached.isFinite && cached > 0) {
    return cached.toDouble();
  }

  return null;
}

/// Checks whether a valid conversion rate exists between [sourceCurrency] and
/// [targetCurrency] given [customRates] and [cachedRates].
bool hasValidExchangeRate({
  required String? sourceCurrency,
  required String? targetCurrency,
  Map<dynamic, dynamic>? customRates,
  Map<dynamic, dynamic>? cachedRates,
}) {
  final src = _normalizeCurrency(sourceCurrency);
  final tgt = _normalizeCurrency(targetCurrency);
  if (src == null || tgt == null || src == tgt) return true;

  final srcRate = _lookupRate(src, customRates, cachedRates);
  final tgtRate = _lookupRate(tgt, customRates, cachedRates);
  return srcRate != null && tgtRate != null;
}

/// Resolves the safe amount and currency symbol to render on screen.
///
/// - Same currency: returns original amount with `isConverted: false`, `missingRate: false`.
/// - Different currency WITH valid rates: converts accurately and returns
///   `targetCurrency` with `isConverted: true`, `missingRate: false`.
/// - Different currency WITHOUT valid rates: **refuses** to pretend ratio is `1.0`.
///   Returns the original `amount` paired with its true `sourceCurrency` and
///   `missingRate: true` so the UI never displays `-£150,000` for `₫150,000`.
CurrencyDisplayResolution resolveCurrencyDisplay({
  required double amount,
  required String? sourceCurrency,
  required String? targetCurrency,
  Map<dynamic, dynamic>? customRates,
  Map<dynamic, dynamic>? cachedRates,
}) {
  final src = _normalizeCurrency(sourceCurrency);
  final tgt = _normalizeCurrency(targetCurrency);

  if (src == null || tgt == null || src == tgt) {
    return CurrencyDisplayResolution(
      amount: amount,
      currencyKey: src ?? tgt,
      sourceCurrencyKey: src,
      targetCurrencyKey: tgt,
      isConverted: false,
      missingRate: false,
      ratioApplied: 1.0,
    );
  }

  final srcRate = _lookupRate(src, customRates, cachedRates);
  final tgtRate = _lookupRate(tgt, customRates, cachedRates);

  if (srcRate == null || tgtRate == null) {
    return CurrencyDisplayResolution(
      amount: amount,
      currencyKey: src,
      sourceCurrencyKey: src,
      targetCurrencyKey: tgt,
      isConverted: false,
      missingRate: true,
      ratioApplied: 1.0,
    );
  }

  final ratio = tgtRate / srcRate;
  return CurrencyDisplayResolution(
    amount: amount * ratio,
    currencyKey: tgt,
    sourceCurrencyKey: src,
    targetCurrencyKey: tgt,
    isConverted: true,
    missingRate: false,
    ratioApplied: ratio,
  );
}

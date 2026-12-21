import 'package:budget/core/currency/currency_display_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('T1: resolveCurrencyDisplay', () {
    test('same currency returns original amount with no conversion badge', () {
      final res = resolveCurrencyDisplay(
        amount: 150000,
        sourceCurrency: 'vnd',
        targetCurrency: 'vnd',
      );
      expect(res.amount, 150000);
      expect(res.currencyKey, 'vnd');
      expect(res.isConverted, isFalse);
      expect(res.missingRate, isFalse);
      expect(res.showUnconvertedBadge, isFalse);
    });

    test('different currency WITHOUT exchange rate refuses silent 1:1', () {
      final res = resolveCurrencyDisplay(
        amount: 150000,
        sourceCurrency: 'vnd',
        targetCurrency: 'gbp',
        cachedRates: const <String, dynamic>{},
        customRates: const <String, dynamic>{},
      );
      expect(res.amount, 150000);
      expect(res.currencyKey, 'vnd'); // NOT 'gbp' (£)!
      expect(res.isConverted, isFalse);
      expect(res.missingRate, isTrue);
      expect(res.showUnconvertedBadge, isTrue);
    });

    test('different currency WITH cached rates converts accurately', () {
      // Pivot = USD: 1 USD = 25000 VND, 1 USD = 0.8 GBP
      final res = resolveCurrencyDisplay(
        amount: 250000,
        sourceCurrency: 'vnd',
        targetCurrency: 'gbp',
        cachedRates: const <String, dynamic>{
          'vnd': 25000.0,
          'gbp': 0.8,
        },
      );
      expect(res.currencyKey, 'gbp');
      expect(res.amount, closeTo(8.0, 0.0001));
      expect(res.isConverted, isTrue);
      expect(res.missingRate, isFalse);
      expect(res.showUnconvertedBadge, isFalse);
    });

    test('custom rate overrides cached rate', () {
      final res = resolveCurrencyDisplay(
        amount: 100000,
        sourceCurrency: 'vnd',
        targetCurrency: 'usd',
        cachedRates: const <String, dynamic>{'vnd': 25000.0},
        customRates: const <String, dynamic>{'vnd': 20000.0},
      );
      expect(res.currencyKey, 'usd');
      expect(res.amount, closeTo(5.0, 0.0001));
      expect(res.isConverted, isTrue);
      expect(res.missingRate, isFalse);
    });

    test('handles zero or negative corrupt rates as missing', () {
      final res = resolveCurrencyDisplay(
        amount: 150000,
        sourceCurrency: 'vnd',
        targetCurrency: 'gbp',
        cachedRates: const <String, dynamic>{
          'vnd': 0,
          'gbp': 0.8,
        },
      );
      expect(res.missingRate, isTrue);
      expect(res.currencyKey, 'vnd');
      expect(res.amount, 150000);
    });

    test('is case-insensitive for currency codes', () {
      expect(
        hasValidExchangeRate(
          sourceCurrency: 'VND',
          targetCurrency: 'GBP',
          cachedRates: const <String, dynamic>{
            'vnd': 25000.0,
            'gbp': 0.8,
          },
        ),
        isTrue,
      );
      expect(
        hasValidExchangeRate(
          sourceCurrency: 'VND',
          targetCurrency: 'GBP',
          cachedRates: const <String, dynamic>{'vnd': 25000.0},
        ),
        isFalse,
      );
    });
  });
}

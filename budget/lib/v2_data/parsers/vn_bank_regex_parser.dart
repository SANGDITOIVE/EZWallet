import 'package:easy_localization/easy_localization.dart';

import 'bank_rule_engine.dart';

enum VnBankSource {
  bidv,
  vietcombank,
  mbBank,
  momo,
  vnpay,
  shopeePay,
  techcombank,
  acb,
  vpbank,
  tpbank,
  vietinbank,
  agribank,
  sacombank,
  cake,
  timo,
  zaloPay,
  viettelMoney,
  genericVnBank,
}

class ParsedVnTransaction {
  final VnBankSource bankSource;
  final String packageName;
  final String merchantOrTitle;
  final int amountMinor;
  final String direction; // expense | income
  final double confidence;
  final DateTime occurredAt;
  final String sanitizedSnippet;
  final String dedupeHash;

  const ParsedVnTransaction({
    required this.bankSource,
    required this.packageName,
    required this.merchantOrTitle,
    required this.amountMinor,
    required this.direction,
    required this.confidence,
    required this.occurredAt,
    required this.sanitizedSnippet,
    required this.dedupeHash,
  });
}

/// 100% 0-Token local Regex parser for Vietnamese banks & e-wallets.
/// Delegates to data-driven [BankRuleEngine] (bundled JSON + OTA + local fallback).
class VnBankRegexParser {
  const VnBankRegexParser._();

  static VnBankSource detectSource({
    required String packageName,
    required String title,
    required String body,
  }) {
    final cfg = BankRuleEngine.instance.detectSourceConfig(
      packageName: packageName,
      title: title,
      body: body,
    );
    return BankRuleEngine.mapSourceIdToEnum(cfg?.id);
  }

  /// Parses a notification payload; returns `null` if OTP, promo spam, or unparseable.
  static ParsedVnTransaction? parse({
    required String packageName,
    required String title,
    required String body,
    required DateTime occurredAt,
    List<RegExp> extraIgnoreRegexes = const [],
    LocalRuleMatcherFn? localFallbackMatcher,
  }) {
    return BankRuleEngine.instance.parse(
      packageName: packageName,
      title: title,
      body: body,
      occurredAt: occurredAt,
      extraIgnoreRegexes: extraIgnoreRegexes,
      localFallbackMatcher: localFallbackMatcher,
    );
  }

  /// Parses `500.000`, `500,000`, `1.250.000`, or `500000` into integer VNĐ.
  static int? parseVndDigits(String rawDigits) {
    final cleaned = rawDigits.replaceAll(RegExp(r'[.,\s]'), '');
    return int.tryParse(cleaned);
  }

  static String sourceLabel(VnBankSource source) {
    switch (source) {
      case VnBankSource.bidv:
        return 'BIDV';
      case VnBankSource.vietcombank:
        return 'Vietcombank';
      case VnBankSource.mbBank:
        return 'MB Bank';
      case VnBankSource.momo:
        return 'MoMo';
      case VnBankSource.vnpay:
        return 'VNPAY';
      case VnBankSource.shopeePay:
        return 'ShopeePay';
      case VnBankSource.techcombank:
        return 'Techcombank';
      case VnBankSource.acb:
        return 'ACB';
      case VnBankSource.vpbank:
        return 'VPBank';
      case VnBankSource.tpbank:
        return 'TPBank';
      case VnBankSource.vietinbank:
        return 'VietinBank';
      case VnBankSource.agribank:
        return 'Agribank';
      case VnBankSource.sacombank:
        return 'Sacombank';
      case VnBankSource.cake:
        return 'Cake';
      case VnBankSource.timo:
        return 'Timo';
      case VnBankSource.zaloPay:
        return 'ZaloPay';
      case VnBankSource.viettelMoney:
        return 'Viettel Money';
      case VnBankSource.genericVnBank:
        return 'v2.inbox.source_bank'.tr();
    }
  }
}

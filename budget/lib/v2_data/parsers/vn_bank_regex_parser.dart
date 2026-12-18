import 'package:easy_localization/easy_localization.dart';

import 'notification_sanitizer.dart';

enum VnBankSource {
  bidv,
  vietcombank,
  mbBank,
  momo,
  vnpay,
  shopeePay,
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

/// 100% 0-Token local Regex parser for Vietnamese banks & e-wallets:
/// BIDV, Vietcombank, MB Bank, MoMo, VNPAY, ShopeePay.
class VnBankRegexParser {
  const VnBankRegexParser._();

  static final RegExp _signedAmountRegex = RegExp(
    r'([+-])\s*(\d{1,3}(?:[.,]\d{3})+|\d{4,12})\s*(?:VNĐ|VND|đ|d)(?=\s|$|[.,;!?])',
    caseSensitive: false,
  );

  static final RegExp _unsignedAmountRegex = RegExp(
    r'(\d{1,3}(?:[.,]\d{3})+|\d{4,12})\s*(?:VNĐ|VND|đ)(?=\s|$|[.,;!?])',
    caseSensitive: false,
  );

  static final RegExp _balanceExcludeRegex = RegExp(
    r'(?:^|[.;,])\s*(?:SD|Số dư cuối|So du cuoi|Số dư hiện tại|So du hien tai|SD hiện tại|SD cuối|Số dư|So du)\s*:?\s*[+-]?\s*(\d{1,3}(?:[.,]\d{3})+|\d+)\s*(?:VNĐ|VND|đ)?',
    caseSensitive: false,
  );

  static final List<RegExp> _expenseVerbs = [
    RegExp(r'thanh\s*to[aá]n', caseSensitive: false),
    RegExp(r'chuy[eể]n\s*ti[eề]n', caseSensitive: false),
    RegExp(r'chuy[eể]n\s*kho[aả]n', caseSensitive: false),
    RegExp(r'r[uú]t\s*ti[eề]n', caseSensitive: false),
    RegExp(r'tr[uừ]\s*ti[eề]n', caseSensitive: false),
    RegExp(r'chi\s*ti[eê]u', caseSensitive: false),
    RegExp(r'mua\s*h[aà]ng', caseSensitive: false),
    RegExp(r'ghi\s*n[oợ]', caseSensitive: false),
    RegExp(r'bi[eế]n\s*[dđ][oộ]ng\s*gi[aả]m', caseSensitive: false),
  ];

  static final List<RegExp> _incomeVerbs = [
    RegExp(r'nh[aậ]n\s*[dđ][uư][oơợ]c', caseSensitive: false),
    RegExp(r'nh[aậ]n\s*ti[eề]n', caseSensitive: false),
    RegExp(r'ho[aà]n\s*ti[eề]n', caseSensitive: false),
    RegExp(r'c[oộ]ng\s*ti[eề]n', caseSensitive: false),
    RegExp(r'ti[eề]n\s*v[aà]o', caseSensitive: false),
    RegExp(r'ghi\s*c[oó]', caseSensitive: false),
    RegExp(r'n[aạ]p\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng', caseSensitive: false),
  ];

  static VnBankSource detectSource({
    required String packageName,
    required String title,
    required String body,
  }) {
    final pkg = packageName.toLowerCase();
    if (pkg.contains('bidv')) return VnBankSource.bidv;
    if (pkg.contains('vcb')) return VnBankSource.vietcombank;
    if (pkg.contains('mbmobile')) return VnBankSource.mbBank;
    if (pkg.contains('momo')) return VnBankSource.momo;
    if (pkg.contains('vnpay')) return VnBankSource.vnpay;
    if (pkg.contains('airpay') || pkg.contains('shopeepay')) {
      return VnBankSource.shopeePay;
    }

    final combined = '$title $body'.toLowerCase();
    if (combined.contains('bidv')) return VnBankSource.bidv;
    if (combined.contains('vietcombank') || combined.contains('vcb')) {
      return VnBankSource.vietcombank;
    }
    if (combined.contains('mb bank') || combined.contains('mbbank')) {
      return VnBankSource.mbBank;
    }
    if (combined.contains('momo')) return VnBankSource.momo;
    if (combined.contains('vnpay')) return VnBankSource.vnpay;
    if (combined.contains('shopeepay')) return VnBankSource.shopeePay;
    return VnBankSource.genericVnBank;
  }

  /// Parses a notification payload; returns `null` if OTP, promo spam, or unparseable.
  static ParsedVnTransaction? parse({
    required String packageName,
    required String title,
    required String body,
    required DateTime occurredAt,
    List<RegExp> extraIgnoreRegexes = const [],
  }) {
    final combinedRaw = '$title. $body'.trim();
    if (NotificationSanitizer.containsOtp(combinedRaw)) return null;
    if (NotificationSanitizer.isPromotionalSpam(combinedRaw)) return null;
    if (extraIgnoreRegexes.any((re) => re.hasMatch(combinedRaw))) return null;

    final sanitized = NotificationSanitizer.sanitizeSnippet(combinedRaw);
    if (sanitized == null) return null;

    // Strip trailing balance snippet before extracting transaction amount so we
    // don't accidentally pick the remaining account balance as the spend amount.
    final withoutBalance = sanitized.replaceAll(_balanceExcludeRegex, ' ');

    String? direction;
    int? amountMinor;
    double confidence = 0.7;

    final signedMatch = _signedAmountRegex.firstMatch(withoutBalance);
    if (signedMatch != null) {
      final sign = signedMatch.group(1);
      amountMinor = parseVndDigits(signedMatch.group(2)!);
      direction = sign == '+' ? 'income' : 'expense';
      confidence = 0.95;
    } else {
      final unsignedMatch = _unsignedAmountRegex.firstMatch(withoutBalance);
      if (unsignedMatch != null) {
        amountMinor = parseVndDigits(unsignedMatch.group(1)!);
        confidence = 0.85;
      }
    }

    if (amountMinor == null || amountMinor <= 0) return null;

    if (direction == null) {
      final isIncome = _incomeVerbs.any((re) => re.hasMatch(withoutBalance));
      final isExpense = _expenseVerbs.any((re) => re.hasMatch(withoutBalance));
      if (isIncome && !isExpense) {
        direction = 'income';
      } else if (isExpense) {
        direction = 'expense';
      } else {
        // Default unknown direction with amount keyword to expense only if
        // clearly transactional (avoid guessing random numbers)
        return null;
      }
    }

    final source = detectSource(packageName: packageName, title: title, body: body);
    final merchant = _extractMerchantOrTitle(
      source: source,
      title: title,
      body: withoutBalance,
      direction: direction,
    );

    final dedupeHash = NotificationSanitizer.computeDedupeHash(
      packageName: packageName,
      direction: direction,
      amountMinor: amountMinor,
      occurredAt: occurredAt,
      merchantOrTitle: merchant,
    );

    return ParsedVnTransaction(
      bankSource: source,
      packageName: packageName,
      merchantOrTitle: merchant,
      amountMinor: amountMinor,
      direction: direction,
      confidence: confidence,
      occurredAt: occurredAt,
      sanitizedSnippet: sanitized,
      dedupeHash: dedupeHash,
    );
  }

  /// Parses `500.000`, `500,000`, `1.250.000`, or `500000` into integer VNĐ.
  static int? parseVndDigits(String rawDigits) {
    final cleaned = rawDigits.replaceAll(RegExp(r'[.,\s]'), '');
    return int.tryParse(cleaned);
  }

  static String _extractMerchantOrTitle({
    required VnBankSource source,
    required String title,
    required String body,
    required String direction,
  }) {
    final patterns = [
      RegExp(r'(?:tại|tai|cho|ở|o|tới|toi|từ|tu)\s+([A-Za-zÀ-ỹ0-9\s&._-]{2,40})',
          caseSensitive: false),
      RegExp(r'(?:ND|Noi dung|Nội dung)\s*:?\s*([A-Za-zÀ-ỹ0-9\s&._-]{2,48})',
          caseSensitive: false),
    ];

    for (final re in patterns) {
      final m = re.firstMatch(body);
      if (m != null) {
        final candidate = m.group(1)!.trim().replaceAll(RegExp(r'[.,;]+$'), '');
        if (candidate.length >= 2 &&
            !RegExp(r'^\d+$').hasMatch(candidate) &&
            !candidate.toLowerCase().startsWith('tk ')) {
          return candidate;
        }
      }
    }

    if (title.trim().isNotEmpty) {
      return title.trim();
    }
    return '${_sourceLabel(source)} (${direction == 'income' ? 'v2.common.income'.tr() : 'v2.common.expense'.tr()})';
  }

  static String _sourceLabel(VnBankSource source) {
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
      case VnBankSource.genericVnBank:
        return 'v2.inbox.source_bank'.tr();
    }
  }
}

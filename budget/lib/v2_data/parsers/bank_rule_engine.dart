import 'dart:convert';

import 'package:flutter/services.dart';

import 'notification_sanitizer.dart';
import 'vn_bank_regex_parser.dart';

/// A single additive parsing template for a bank or e-wallet source.
class BankRuleTemplate {
  final String templateId;
  final int priority;
  final RegExp amountRegex;
  final String directionMode; // from_sign | from_verbs | expense | income
  final RegExp? merchantRegex;

  const BankRuleTemplate({
    required this.templateId,
    required this.priority,
    required this.amountRegex,
    required this.directionMode,
    this.merchantRegex,
  });

  static BankRuleTemplate? tryFromJson(Map<String, dynamic> json) {
    final id = (json['templateId'] ?? '').toString().trim();
    final rawAmount = (json['amountRegex'] ?? '').toString().trim();
    if (id.isEmpty || rawAmount.isEmpty) return null;
    try {
      final amountRe = RegExp(rawAmount, caseSensitive: false);
      final rawMerchant = (json['merchantRegex'] ?? '').toString().trim();
      final merchantRe = rawMerchant.isNotEmpty
          ? RegExp(rawMerchant, caseSensitive: false)
          : null;
      return BankRuleTemplate(
        templateId: id,
        priority: (json['priority'] as num?)?.toInt() ?? 50,
        amountRegex: amountRe,
        directionMode: (json['directionMode'] ?? 'from_verbs').toString(),
        merchantRegex: merchantRe,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Configuration for one Vietnamese bank or e-wallet source.
class BankRuleSourceConfig {
  final String id;
  final String displayName;
  final List<String> packageNames;
  final List<String> sourceHints;
  final List<BankRuleTemplate> templates;

  const BankRuleSourceConfig({
    required this.id,
    required this.displayName,
    required this.packageNames,
    required this.sourceHints,
    this.templates = const [],
  });

  static BankRuleSourceConfig? tryFromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final displayName = (json['displayName'] ?? id).toString().trim();
    if (id.isEmpty) return null;
    final pkgs = (json['packageNames'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().toLowerCase().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final hints = (json['sourceHints'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().toLowerCase().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final templates = (json['templates'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(BankRuleTemplate.tryFromJson)
        .whereType<BankRuleTemplate>()
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));

    return BankRuleSourceConfig(
      id: id,
      displayName: displayName,
      packageNames: pkgs,
      sourceHints: hints,
      templates: templates,
    );
  }
}

/// A compiled rule pack loaded from OTA cache, bundled JSON asset, or fallback.
class BankRulePack {
  final int schemaVersion;
  final int rulesVersion;
  final int minAppBuild;
  final List<RegExp> globalBalanceExcludePatterns;
  final RegExp globalSignedAmountRegex;
  final RegExp globalUnsignedAmountRegex;
  final List<RegExp> globalExpenseVerbs;
  final List<RegExp> globalIncomeVerbs;
  final List<RegExp> globalMerchantPatterns;
  final List<BankRuleSourceConfig> sources;

  const BankRulePack({
    required this.schemaVersion,
    required this.rulesVersion,
    required this.minAppBuild,
    required this.globalBalanceExcludePatterns,
    required this.globalSignedAmountRegex,
    required this.globalUnsignedAmountRegex,
    required this.globalExpenseVerbs,
    required this.globalIncomeVerbs,
    required this.globalMerchantPatterns,
    required this.sources,
  });

  static BankRulePack? tryFromJsonString(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;
      return tryFromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  static BankRulePack? tryFromJson(Map<String, dynamic> json) {
    try {
      final schemaVersion = (json['schemaVersion'] as num?)?.toInt() ?? 1;
      if (schemaVersion != 1) return null;
      final rulesVersion = (json['rulesVersion'] as num?)?.toInt() ?? 1;
      final minAppBuild = (json['minAppBuild'] as num?)?.toInt() ?? 0;

      List<RegExp> compileList(dynamic raw) {
        if (raw is! List) return const [];
        final out = <RegExp>[];
        for (final item in raw) {
          final pattern = item.toString().trim();
          if (pattern.isEmpty) continue;
          try {
            out.add(RegExp(pattern, caseSensitive: false));
          } catch (_) {}
        }
        return out;
      }

      final signedStr = (json['globalSignedAmountRegex'] ?? '').toString().trim();
      final unsignedStr =
          (json['globalUnsignedAmountRegex'] ?? '').toString().trim();
      if (signedStr.isEmpty || unsignedStr.isEmpty) return null;

      final sources = (json['sources'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BankRuleSourceConfig.tryFromJson)
          .whereType<BankRuleSourceConfig>()
          .toList();

      return BankRulePack(
        schemaVersion: schemaVersion,
        rulesVersion: rulesVersion,
        minAppBuild: minAppBuild,
        globalBalanceExcludePatterns:
            compileList(json['globalBalanceExcludePatterns']),
        globalSignedAmountRegex: RegExp(signedStr, caseSensitive: false),
        globalUnsignedAmountRegex: RegExp(unsignedStr, caseSensitive: false),
        globalExpenseVerbs: compileList(json['globalExpenseVerbs']),
        globalIncomeVerbs: compileList(json['globalIncomeVerbs']),
        globalMerchantPatterns: compileList(json['globalMerchantPatterns']),
        sources: sources,
      );
    } catch (_) {
      return null;
    }
  }

  static final BankRulePack builtInFallback = BankRulePack(
    schemaVersion: 1,
    rulesVersion: 2026122001,
    minAppBuild: 2459,
    globalBalanceExcludePatterns: [
      RegExp(
        r'(?:^|[.;,])\s*(?:SD|Số dư cuối|So du cuoi|Số dư hiện tại|So du hien tai|SD hiện tại|SD cuối|Số dư|So du|Balance|Bal)\s*:?\s*[+-]?\s*(\d{1,3}(?:[.,]\d{3})+|\d+)\s*(?:VNĐ|VND|đ|d)?',
        caseSensitive: false,
      ),
    ],
    globalSignedAmountRegex: RegExp(
      r'([+-])\s*(\d{1,3}(?:[.,]\d{3})+|\d{4,12})\s*(?:VNĐ|VND|đ|d)(?=\s|$|[.,;!?])',
      caseSensitive: false,
    ),
    globalUnsignedAmountRegex: RegExp(
      r'(\d{1,3}(?:[.,]\d{3})+|\d{4,12})\s*(?:VNĐ|VND|đ)(?=\s|$|[.,;!?])',
      caseSensitive: false,
    ),
    globalExpenseVerbs: [
      RegExp(r'thanh\s*to[aá]n', caseSensitive: false),
      RegExp(r'chuy[eể]n\s*ti[eề]n', caseSensitive: false),
      RegExp(r'chuy[eể]n\s*kho[aả]n', caseSensitive: false),
      RegExp(r'r[uú]t\s*ti[eề]n', caseSensitive: false),
      RegExp(r'tr[uừ]\s*ti[eề]n', caseSensitive: false),
      RegExp(r'chi\s*ti[eê]u', caseSensitive: false),
      RegExp(r'mua\s*h[aà]ng', caseSensitive: false),
      RegExp(r'ghi\s*n[oợ]', caseSensitive: false),
      RegExp(r'bi[eế]n\s*[dđ][oộ]ng\s*gi[aả]m', caseSensitive: false),
      RegExp(r'\bdebited\b', caseSensitive: false),
      RegExp(r'\bspent\b', caseSensitive: false),
      RegExp(r'\bpurchase\b', caseSensitive: false),
      RegExp(r'\bpaid\b', caseSensitive: false),
    ],
    globalIncomeVerbs: [
      RegExp(r'nh[aậ]n\s*[dđ][uư][oơợ]c', caseSensitive: false),
      RegExp(r'nh[aậ]n\s*ti[eề]n', caseSensitive: false),
      RegExp(r'ho[aà]n\s*ti[eề]n', caseSensitive: false),
      RegExp(r'c[oộ]ng\s*ti[eề]n', caseSensitive: false),
      RegExp(r'ti[eề]n\s*v[aà]o', caseSensitive: false),
      RegExp(r'ghi\s*c[oó]', caseSensitive: false),
      RegExp(r'n[aạ]p\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng', caseSensitive: false),
      RegExp(r'\bcredited\b', caseSensitive: false),
      RegExp(r'\breceived\b', caseSensitive: false),
      RegExp(r'\brefund(?:ed)?\b', caseSensitive: false),
    ],
    globalMerchantPatterns: [
      RegExp(
        r'(?:tại|tai|cho|ở|o|tới|toi|từ|tu|at|from|to)\s+([A-Za-zÀ-ỹ0-9\s&._-]{2,40})',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:ND|Noi dung|Nội dung|Ref|Content)\s*:?\s*([A-Za-zÀ-ỹ0-9\s&._-]{2,48})',
        caseSensitive: false,
      ),
    ],
    sources: const [
      BankRuleSourceConfig(
        id: 'bidv',
        displayName: 'BIDV',
        packageNames: ['com.vnpay.bidv'],
        sourceHints: ['bidv'],
      ),
      BankRuleSourceConfig(
        id: 'vietcombank',
        displayName: 'Vietcombank',
        packageNames: ['com.vcb'],
        sourceHints: ['vietcombank', 'vcb'],
      ),
      BankRuleSourceConfig(
        id: 'mbBank',
        displayName: 'MB Bank',
        packageNames: ['com.mbmobile'],
        sourceHints: ['mb bank', 'mbbank'],
      ),
      BankRuleSourceConfig(
        id: 'techcombank',
        displayName: 'Techcombank',
        packageNames: ['vn.com.techcombank.bb.app', 'com.techcombank.bb.app'],
        sourceHints: ['techcombank', 'tcb'],
      ),
      BankRuleSourceConfig(
        id: 'acb',
        displayName: 'ACB',
        packageNames: ['mobile.acb.com.vn'],
        sourceHints: ['acb one', 'ngân hàng á châu', 'acb'],
      ),
      BankRuleSourceConfig(
        id: 'vpbank',
        displayName: 'VPBank',
        packageNames: ['com.vnpay.vpbankonline', 'com.vpbank.neo'],
        sourceHints: ['vpbank', 'vpbank neo'],
      ),
      BankRuleSourceConfig(
        id: 'tpbank',
        displayName: 'TPBank',
        packageNames: ['com.tpb.mb.gprsandroid'],
        sourceHints: ['tpbank', 'tienphongbank'],
      ),
      BankRuleSourceConfig(
        id: 'vietinbank',
        displayName: 'VietinBank',
        packageNames: ['com.vietinbank.ipay'],
        sourceHints: ['vietinbank', 'ipay'],
      ),
      BankRuleSourceConfig(
        id: 'agribank',
        displayName: 'Agribank',
        packageNames: ['com.vnpay.agribank3g'],
        sourceHints: ['agribank'],
      ),
      BankRuleSourceConfig(
        id: 'sacombank',
        displayName: 'Sacombank',
        packageNames: ['com.sacombank.ewallet', 'com.sacombank.mbanking'],
        sourceHints: ['sacombank'],
      ),
      BankRuleSourceConfig(
        id: 'cake',
        displayName: 'Cake',
        packageNames: ['xyz.be.cake'],
        sourceHints: ['cake by vpbank', 'ngân hàng số cake'],
      ),
      BankRuleSourceConfig(
        id: 'timo',
        displayName: 'Timo',
        packageNames: ['io.lifestyle.plus'],
        sourceHints: ['timo'],
      ),
      BankRuleSourceConfig(
        id: 'momo',
        displayName: 'MoMo',
        packageNames: ['com.mservice.momotransfer'],
        sourceHints: ['momo'],
      ),
      BankRuleSourceConfig(
        id: 'vnpay',
        displayName: 'VNPAY',
        packageNames: ['com.vnpay.wallet', 'vn.com.vnpay.merchant'],
        sourceHints: ['vnpay'],
      ),
      BankRuleSourceConfig(
        id: 'shopeePay',
        displayName: 'ShopeePay',
        packageNames: ['com.airpay.vn', 'com.shopeepay.vn'],
        sourceHints: ['shopeepay', 'airpay'],
      ),
      BankRuleSourceConfig(
        id: 'zaloPay',
        displayName: 'ZaloPay',
        packageNames: ['vn.com.vng.zalopay'],
        sourceHints: ['zalopay'],
      ),
      BankRuleSourceConfig(
        id: 'viettelMoney',
        displayName: 'Viettel Money',
        packageNames: ['com.bplus.vtpay'],
        sourceHints: ['viettel money', 'viettelpay'],
      ),
    ],
  );
}

/// Optional locally learned rule (lower priority than official OTA/bundled rules).
class LocalLearnedBankRuleMatch {
  final int amountMinor;
  final String direction;
  final double confidence;

  const LocalLearnedBankRuleMatch({
    required this.amountMinor,
    required this.direction,
    required this.confidence,
  });
}

typedef LocalRuleMatcherFn = LocalLearnedBankRuleMatch? Function({
  required String packageName,
  required String bodyWithoutBalance,
});

/// Data-driven 0-token rule engine supporting OTA JSON packs, bundled assets,
/// and optional local self-healing fallback rules.
class BankRuleEngine {
  BankRuleEngine._();

  static final BankRuleEngine instance = BankRuleEngine._();
  static const String bundledAssetPath = 'assets/rules/vn_bank_rules.json';

  BankRulePack _activePack = BankRulePack.builtInFallback;
  bool _bundledLoaded = false;

  BankRulePack get activePack => _activePack;

  /// Loads the bundled JSON asset if no newer OTA pack is active.
  Future<void> ensureBundledLoaded() async {
    if (_bundledLoaded) return;
    _bundledLoaded = true;
    try {
      final raw = await rootBundle.loadString(bundledAssetPath);
      final parsed = BankRulePack.tryFromJsonString(raw);
      if (parsed != null && parsed.rulesVersion >= _activePack.rulesVersion) {
        _activePack = parsed;
      }
    } catch (_) {
      // Keep builtInFallback when running headless or if asset unavailable.
    }
  }

  /// Applies a validated OTA JSON rule pack if its version is newer or forced.
  bool applyJsonPack(String rawJson, {bool force = false}) {
    final parsed = BankRulePack.tryFromJsonString(rawJson);
    if (parsed == null) return false;
    if (!force && parsed.rulesVersion < _activePack.rulesVersion) {
      return false;
    }
    _activePack = parsed;
    return true;
  }

  /// Resets to built-in fallback (used in tests).
  void resetToFallback() {
    _activePack = BankRulePack.builtInFallback;
    _bundledLoaded = false;
  }

  String stripBalances(String text) {
    var out = text;
    for (final re in _activePack.globalBalanceExcludePatterns) {
      out = out.replaceAll(re, ' ');
    }
    return out;
  }

  BankRuleSourceConfig? detectSourceConfig({
    required String packageName,
    required String title,
    required String body,
  }) {
    final pkg = packageName.toLowerCase().trim();
    if (pkg.isNotEmpty) {
      for (final src in _activePack.sources) {
        for (final p in src.packageNames) {
          if (pkg == p || pkg.contains(p)) return src;
        }
      }
    }
    final combined = '$title $body'.toLowerCase();
    for (final src in _activePack.sources) {
      for (final hint in src.sourceHints) {
        if (combined.contains(hint)) return src;
      }
    }
    return null;
  }

  static VnBankSource mapSourceIdToEnum(String? sourceId) {
    switch (sourceId) {
      case 'bidv':
        return VnBankSource.bidv;
      case 'vietcombank':
        return VnBankSource.vietcombank;
      case 'mbBank':
        return VnBankSource.mbBank;
      case 'momo':
        return VnBankSource.momo;
      case 'vnpay':
        return VnBankSource.vnpay;
      case 'shopeePay':
        return VnBankSource.shopeePay;
      case 'techcombank':
        return VnBankSource.techcombank;
      case 'acb':
        return VnBankSource.acb;
      case 'vpbank':
        return VnBankSource.vpbank;
      case 'tpbank':
        return VnBankSource.tpbank;
      case 'vietinbank':
        return VnBankSource.vietinbank;
      case 'agribank':
        return VnBankSource.agribank;
      case 'sacombank':
        return VnBankSource.sacombank;
      case 'cake':
        return VnBankSource.cake;
      case 'timo':
        return VnBankSource.timo;
      case 'zaloPay':
        return VnBankSource.zaloPay;
      case 'viettelMoney':
        return VnBankSource.viettelMoney;
      default:
        return VnBankSource.genericVnBank;
    }
  }

  ParsedVnTransaction? parse({
    required String packageName,
    required String title,
    required String body,
    required DateTime occurredAt,
    List<RegExp> extraIgnoreRegexes = const [],
    LocalRuleMatcherFn? localFallbackMatcher,
  }) {
    final combinedRaw = '$title. $body'.trim();
    if (NotificationSanitizer.containsOtp(combinedRaw)) return null;
    if (NotificationSanitizer.isPromotionalSpam(combinedRaw)) return null;
    if (extraIgnoreRegexes.any((re) => re.hasMatch(combinedRaw))) return null;

    final sanitized = NotificationSanitizer.sanitizeSnippet(combinedRaw);
    if (sanitized == null) return null;

    final withoutBalance = stripBalances(sanitized);
    final sourceCfg = detectSourceConfig(
      packageName: packageName,
      title: title,
      body: body,
    );
    final sourceEnum = mapSourceIdToEnum(sourceCfg?.id);

    String? direction;
    int? amountMinor;
    double confidence = 0.7;
    RegExp? templateMerchantRegex;

    // 1. Try source-specific additive templates first (sorted by priority).
    if (sourceCfg != null) {
      for (final tpl in sourceCfg.templates) {
        final m = tpl.amountRegex.firstMatch(withoutBalance);
        if (m == null) continue;
        if (tpl.directionMode == 'from_sign' && m.groupCount >= 2) {
          final sign = m.group(1);
          final digits = m.group(2);
          final parsedAmt = digits != null ? VnBankRegexParser.parseVndDigits(digits) : null;
          if (parsedAmt != null && parsedAmt > 0) {
            amountMinor = parsedAmt;
            direction = sign == '+' ? 'income' : 'expense';
            confidence = 0.95;
            templateMerchantRegex = tpl.merchantRegex;
            break;
          }
        } else if (m.groupCount >= 1) {
          final digits = m.group(1);
          final parsedAmt = digits != null ? VnBankRegexParser.parseVndDigits(digits) : null;
          if (parsedAmt != null && parsedAmt > 0) {
            amountMinor = parsedAmt;
            if (tpl.directionMode == 'expense' || tpl.directionMode == 'income') {
              direction = tpl.directionMode;
              confidence = 0.92;
            } else {
              confidence = 0.88;
            }
            templateMerchantRegex = tpl.merchantRegex;
            break;
          }
        }
      }
    }

    // 2. Global signed / unsigned amount regex fallback.
    if (amountMinor == null) {
      final signedMatch = _activePack.globalSignedAmountRegex.firstMatch(withoutBalance);
      if (signedMatch != null) {
        final sign = signedMatch.group(1);
        amountMinor = VnBankRegexParser.parseVndDigits(signedMatch.group(2)!);
        direction = sign == '+' ? 'income' : 'expense';
        confidence = 0.95;
      } else {
        final unsignedMatch =
            _activePack.globalUnsignedAmountRegex.firstMatch(withoutBalance);
        if (unsignedMatch != null) {
          amountMinor = VnBankRegexParser.parseVndDigits(unsignedMatch.group(1)!);
          confidence = 0.85;
        }
      }
    }

    // 3. Resolve direction from global verbs if still null.
    if (amountMinor != null && amountMinor > 0 && direction == null) {
      final isIncome =
          _activePack.globalIncomeVerbs.any((re) => re.hasMatch(withoutBalance));
      final isExpense =
          _activePack.globalExpenseVerbs.any((re) => re.hasMatch(withoutBalance));
      if (isIncome && !isExpense) {
        direction = 'income';
      } else if (isExpense) {
        direction = 'expense';
      }
    }

    // 4. Local self-healing rule fallback (lower priority than official rules).
    if ((amountMinor == null || amountMinor <= 0 || direction == null) &&
        localFallbackMatcher != null) {
      final localMatch = localFallbackMatcher(
        packageName: packageName,
        bodyWithoutBalance: withoutBalance,
      );
      if (localMatch != null && localMatch.amountMinor > 0) {
        amountMinor = localMatch.amountMinor;
        direction = localMatch.direction;
        confidence = localMatch.confidence;
      }
    }

    if (amountMinor == null || amountMinor <= 0 || direction == null) {
      return null;
    }

    final merchant = _extractMerchantOrTitle(
      sourceDisplayName: sourceCfg?.displayName,
      source: sourceEnum,
      title: title,
      body: withoutBalance,
      direction: direction,
      templateMerchantRegex: templateMerchantRegex,
    );

    final dedupeHash = NotificationSanitizer.computeDedupeHash(
      packageName: packageName,
      direction: direction,
      amountMinor: amountMinor,
      occurredAt: occurredAt,
      merchantOrTitle: merchant,
    );

    return ParsedVnTransaction(
      bankSource: sourceEnum,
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

  String _extractMerchantOrTitle({
    required String? sourceDisplayName,
    required VnBankSource source,
    required String title,
    required String body,
    required String direction,
    RegExp? templateMerchantRegex,
  }) {
    final patterns = <RegExp>[
      if (templateMerchantRegex != null) templateMerchantRegex,
      ..._activePack.globalMerchantPatterns,
    ];

    for (final re in patterns) {
      final m = re.firstMatch(body);
      if (m != null && m.groupCount >= 1) {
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
    final label = sourceDisplayName ?? VnBankRegexParser.sourceLabel(source);
    return '$label (${direction == 'income' ? 'Thu' : 'Chi'})';
  }
}

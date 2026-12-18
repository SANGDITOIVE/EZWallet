import '../../database/tables.dart';
import 'notification_sanitizer.dart';

class CategorySuggestion {
  final String categoryId;
  final String? walletId;
  final double confidence;
  final bool learnedFromUserRule;

  const CategorySuggestion({
    required this.categoryId,
    this.walletId,
    required this.confidence,
    required this.learnedFromUserRule,
  });
}

/// 0-Token local category & wallet matcher.
/// Priority 1: User-learned `merchant_category_rules` from SQLite.
/// Priority 2: Built-in Vietnamese merchant keyword table.
class LocalCategoryMatcher {
  const LocalCategoryMatcher._();

  static final Map<String, List<String>> _builtInKeywords = {
    'coffee': [
      'highlands',
      'phuc long',
      'phúc long',
      'starbucks',
      'the coffee house',
      'katinat',
      'cà phê',
      'ca phe',
      'coffee',
      'trà sữa',
      'tra sua',
      'gong cha',
      'koi the',
    ],
    'food': [
      'grabfood',
      'shopeefood',
      'befood',
      'phở',
      'pho',
      'bún',
      'bun',
      'cơm',
      'com tam',
      'nhà hàng',
      'nha hang',
      'kfc',
      'lotteria',
      'jollibee',
      'pizza',
      'ăn uống',
    ],
    'transport': [
      'grab',
      'xanh sm',
      'be ',
      'petrolimex',
      'pvoil',
      'xăng',
      'xang',
      'gửi xe',
      'gui xe',
      'vetc',
      'epass',
      'vé xe',
    ],
    'groceries': [
      'winmart',
      'vinmart',
      'circle k',
      'gs25',
      'familymart',
      'coopmart',
      'bách hóa xanh',
      'bach hoa xanh',
      'lotte mart',
      'aeon',
      'siêu thị',
      'sieu thi',
    ],
    'bills': [
      'evn',
      'tiền điện',
      'tien dien',
      'tiền nước',
      'tien nuoc',
      'viettel',
      'vnpt',
      'fpt',
      'internet',
      'mobifone',
      'vinaphone',
    ],
  };

  static CategorySuggestion? suggest({
    required String merchantOrTitle,
    required String snippet,
    required List<MerchantCategoryRuleEntry> learnedRules,
    String? packageName,
    List<TransactionWallet>? userWallets,
    String? fallbackWalletPk,
  }) {
    final normalizedTitle = NotificationSanitizer.normalizeMerchant(merchantOrTitle);
    final normalizedAll = NotificationSanitizer.normalizeMerchant('$merchantOrTitle $snippet');

    String? resolveWallet(String? candidateId) {
      if (userWallets != null) {
        return matchExistingWalletPk(
          packageName: packageName,
          rawWalletIdOrHint: candidateId,
          userWallets: userWallets,
          fallbackWalletPk: fallbackWalletPk,
        );
      }
      return candidateId ?? inferWalletFromPackage(packageName);
    }

    // 1. Check user-learned rules first (highest priority, sorted by hitCount)
    final sortedRules = List<MerchantCategoryRuleEntry>.from(learnedRules)
      ..sort((a, b) => b.hitCount.compareTo(a.hitCount));

    for (final rule in sortedRules) {
      if (rule.normalizedMerchant.isEmpty) continue;
      if (normalizedTitle.contains(rule.normalizedMerchant) ||
          normalizedAll.contains(rule.normalizedMerchant) ||
          rule.normalizedMerchant == normalizedTitle) {
        return CategorySuggestion(
          categoryId: rule.categoryId,
          walletId: resolveWallet(rule.walletId),
          confidence: 0.98,
          learnedFromUserRule: true,
        );
      }
    }

    // 2. Fallback to 0-token VN keyword heuristics
    final inferredWallet = resolveWallet(null);
    for (final entry in _builtInKeywords.entries) {
      for (final kw in entry.value) {
        if (normalizedAll.contains(kw)) {
          return CategorySuggestion(
            categoryId: entry.key,
            walletId: inferredWallet,
            confidence: 0.78,
            learnedFromUserRule: false,
          );
        }
      }
    }

    if (inferredWallet != null) {
      return CategorySuggestion(
        categoryId: 'other',
        walletId: inferredWallet,
        confidence: 0.5,
        learnedFromUserRule: false,
      );
    }

    return null;
  }

  /// Extracts search keywords for a bank/e-wallet from a package name or
  /// legacy phantom wallet ID (e.g. `com.vnpay.bidv` or `wallet_bidv`).
  static List<String> bankKeywordsForHint(String? hint) {
    if (hint == null || hint.trim().isEmpty) return const [];
    final h = hint.toLowerCase();
    if (h.contains('bidv')) return const ['bidv'];
    if (h.contains('vcb') || h.contains('vietcombank')) {
      return const ['vietcombank', 'vcb'];
    }
    if (h.contains('mbmobile') || h == 'wallet_mb' || h.contains('mbbank')) {
      return const ['mb bank', 'mbbank', 'mb'];
    }
    if (h.contains('momo')) return const ['momo'];
    if (h.contains('vnpay')) return const ['vnpay'];
    if (h.contains('airpay') || h.contains('shopeepay')) {
      return const ['shopeepay', 'shopee'];
    }
    if (h.contains('zalopay')) return const ['zalopay', 'zalo'];
    if (h.contains('techcombank') || h == 'wallet_tcb') {
      return const ['techcombank', 'tcb'];
    }
    if (h.contains('tpb') || h.contains('tpbank')) {
      return const ['tpbank', 'tpb'];
    }
    if (h.contains('vpbank')) return const ['vpbank'];
    if (h.contains('vietinbank')) return const ['vietinbank', 'ctg'];
    if (h.contains('acb')) return const ['acb'];
    return const [];
  }

  /// Matches a notification package or raw wallet hint ONLY against the user's
  /// real existing wallets in SQLite. Never fabricates phantom wallet IDs.
  static String? matchExistingWalletPk({
    String? packageName,
    String? rawWalletIdOrHint,
    required List<TransactionWallet> userWallets,
    String? fallbackWalletPk,
  }) {
    if (userWallets.isEmpty) return fallbackWalletPk;

    // 1. Exact walletPk match against real user wallets
    if (rawWalletIdOrHint != null && rawWalletIdOrHint.isNotEmpty) {
      for (final w in userWallets) {
        if (w.walletPk == rawWalletIdOrHint) return w.walletPk;
      }
    }

    // 2. Keyword match against user's wallet names (e.g. "Tiền tài khoản BIDV")
    final keywords = <String>{
      ...bankKeywordsForHint(packageName),
      ...bankKeywordsForHint(rawWalletIdOrHint),
    };
    if (keywords.isNotEmpty) {
      for (final w in userWallets) {
        final lowerName = w.name.toLowerCase();
        for (final kw in keywords) {
          if (lowerName.contains(kw)) {
            return w.walletPk;
          }
        }
      }
    }

    // 3. Fallback to an existing real wallet (preferring explicit fallbackWalletPk)
    if (fallbackWalletPk != null &&
        userWallets.any((w) => w.walletPk == fallbackWalletPk)) {
      return fallbackWalletPk;
    }
    return userWallets.first.walletPk;
  }

  static String? inferWalletFromPackage(String? packageName) {
    if (packageName == null) return null;
    final pkg = packageName.toLowerCase();
    if (pkg.contains('bidv')) return 'wallet_bidv';
    if (pkg.contains('vcb')) return 'wallet_vcb';
    if (pkg.contains('mbmobile')) return 'wallet_mb';
    if (pkg.contains('momo')) return 'wallet_momo';
    if (pkg.contains('vnpay')) return 'wallet_vnpay';
    if (pkg.contains('airpay') || pkg.contains('shopeepay')) return 'wallet_shopeepay';
    if (pkg.contains('zalopay')) return 'wallet_zalopay';
    if (pkg.contains('techcombank')) return 'wallet_tcb';
    if (pkg.contains('tpb')) return 'wallet_tpbank';
    if (pkg.contains('vpbank')) return 'wallet_vpbank';
    if (pkg.contains('vietinbank')) return 'wallet_vietinbank';
    if (pkg.contains('acb')) return 'wallet_acb';
    return null;
  }
}

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'notification_sanitizer.dart';

/// Zero-PII structural payload safe to transmit when anonymous rule improvement
/// is enabled. Contains no amounts, account numbers, names, or transfer notes.
class StructuralSignalPayload {
  final int schemaVersion;
  final int appBuild;
  final String packageName;
  final String direction; // expense | income
  final String abstractTemplate;
  final String patternHash;
  final String ephemeralBucket;

  const StructuralSignalPayload({
    required this.schemaVersion,
    required this.appBuild,
    required this.packageName,
    required this.direction,
    required this.abstractTemplate,
    required this.patternHash,
    required this.ephemeralBucket,
  });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'appBuild': appBuild,
        'packageName': packageName,
        'direction': direction,
        'abstractTemplate': abstractTemplate,
        'patternHash': patternHash,
        'ephemeralBucket': ephemeralBucket,
      };
}

/// Two-layer 0-PII structural fingerprinter.
/// Layer 1: Hard-drops OTPs, CVVs, verification codes, and promotional spam.
/// Layer 2: Tokenizes amounts, balances, dates, times, IDs, and replaces EVERY
/// word outside a strict VN+EN financial structure allowlist with `<TXT>`.
class StructuralFingerprint {
  const StructuralFingerprint._();

  static const int currentSchemaVersion = 1;

  static final RegExp _balanceRegex = RegExp(
    r'(?:SD|Số dư cuối|So du cuoi|Số dư hiện tại|So du hien tai|SD hiện tại|SD cuối|Số dư|So du|Balance|Bal)\s*:?\s*[+-]?\s*(?:\d{1,3}(?:[.,]\d{3})+|\d+)\s*(?:VNĐ|VND|đ|d)?',
    caseSensitive: false,
  );

  static final RegExp _signedAmountRegex = RegExp(
    r'[+-]\s*(?:\d{1,3}(?:[.,]\d{3})+|\d{4,12})\s*(?:VNĐ|VND|đ|d)(?=\s|$|[.,;!?])',
    caseSensitive: false,
  );

  static final RegExp _unsignedAmountRegex = RegExp(
    r'(?:\d{1,3}(?:[.,]\d{3})+|\d{4,12})\s*(?:VNĐ|VND|đ)(?=\s|$|[.,;!?])',
    caseSensitive: false,
  );

  static final RegExp _dateRegex = RegExp(
    r'\b\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?\b',
  );

  static final RegExp _timeRegex = RegExp(
    r'\b\d{1,2}:\d{2}(?::\d{2})?\b',
  );

  static final RegExp _maskedOrIdRegex = RegExp(
    r'(?:\*{2,}\d{2,6}|\b[A-Za-z]{1,4}\d{4,16}\b|\b\d{4,20}\b)',
  );

  static final RegExp _anyNumberRegex = RegExp(r'\b\d+(?:[.,]\d+)*\b');

  static final RegExp _rawFourDigitsCheck = RegExp(r'\d{4,}');

  /// Strict allowlist of structural Vietnamese & English financial keywords.
  /// Any token NOT in this set is replaced with `<TXT>` so personal names,
  /// merchant names, and transfer notes can never leak.
  static const Set<String> structuralAllowlist = {
    // Vietnamese financial structure keywords (with & without diacritics)
    'tk', 'stk', 'tài', 'tai', 'khoản', 'khoan', 'thẻ', 'the', 'ví', 'vi',
    'sd', 'số', 'so', 'dư', 'du', 'cuối', 'cuoi', 'hiện', 'hien', 'tại',
    'gd', 'ps', 'giao', 'dịch', 'dich', 'biến', 'bien', 'động', 'dong',
    'thay', 'đổi', 'doi', 'tăng', 'tang', 'giảm', 'giam',
    'tiền', 'tien', 'vnd', 'vnđ', 'đ', 'd', 'phí', 'phi', 'vat',
    'thanh', 'toán', 'toan', 'chuyển', 'chuyen', 'nhận', 'nhan',
    'rút', 'rut', 'nạp', 'nap', 'hoàn', 'hoan', 'trừ', 'tru', 'cộng', 'cong',
    'chi', 'tiêu', 'tieu', 'mua', 'hàng', 'hang', 'ghi', 'nợ', 'no', 'có', 'co',
    'vào', 'vao', 'ra', 'từ', 'tu', 'tới', 'toi', 'đến', 'den', 'cho', 'ở', 'o',
    'lúc', 'luc', 'ngày', 'ngay', 'nd', 'nội', 'noi', 'dung', 'mã', 'ma',
    'thành', 'công', 'bạn', 'ban', 'vừa', 'vua', 'đã', 'da',
    'được', 'duoc', 'của', 'cua', 'quý', 'quy', 'khách', 'khach',
    'hóa', 'hoa', 'đơn', 'don', 'cước', 'cuoc', 'mặt', 'mat', 'atm', 'qr',
    // English financial structure keywords
    'account', 'acct', 'card', 'wallet', 'balance', 'bal', 'amount', 'amt',
    'transaction', 'tx', 'debited', 'credited', 'spent', 'paid', 'payment',
    'purchase', 'transfer', 'transferred', 'received', 'refund', 'refunded',
    'withdraw', 'withdrawal', 'deposit', 'fee', 'at', 'from', 'to', 'on',
    'for', 'ref', 'content', 'your', 'was', 'has', 'been', 'successful',
    // Punctuation / sign connectors
    ':', '-', '+', '/', '.', ',', ';',
  };

  /// Builds an anonymized [StructuralSignalPayload], or returns `null` if the
  /// input is sensitive (OTP/spam), empty, or fails the post-sanitization check.
  static StructuralSignalPayload? extract({
    required String packageName,
    required String rawSnippet,
    required String direction,
    required int appBuild,
    required String deviceSeed,
    DateTime? nowUtc,
  }) {
    final pkg = packageName.trim();
    if (pkg.isEmpty) return null;
    if (direction != 'expense' && direction != 'income') return null;

    final trimmed = rawSnippet.trim();
    if (trimmed.isEmpty) return null;

    // Layer 1: Hard drop OTP, CVV, and promo spam.
    if (NotificationSanitizer.containsOtp(trimmed)) return null;
    if (NotificationSanitizer.isPromotionalSpam(trimmed)) return null;

    final template = buildAbstractTemplate(trimmed);
    if (template == null || template.isEmpty) return null;

    // Defense-in-depth: refuse if 4+ consecutive digits somehow remain.
    if (_rawFourDigitsCheck.hasMatch(template)) return null;

    final hashInput = '$pkg|$direction|$template';
    final patternHash = sha256.convert(utf8.encode(hashInput)).toString();

    final dayUtc = (nowUtc ?? DateTime.now().toUtc());
    final dayKey =
        '${dayUtc.year.toString().padLeft(4, '0')}-${dayUtc.month.toString().padLeft(2, '0')}-${dayUtc.day.toString().padLeft(2, '0')}';
    final hmac = Hmac(sha256, utf8.encode(dayKey));
    final ephemeralBucket =
        hmac.convert(utf8.encode(deviceSeed)).toString().substring(0, 24);

    return StructuralSignalPayload(
      schemaVersion: currentSchemaVersion,
      appBuild: appBuild,
      packageName: pkg,
      direction: direction,
      abstractTemplate: template,
      patternHash: patternHash,
      ephemeralBucket: ephemeralBucket,
    );
  }

  /// Transforms a notification snippet into a strict allowlist-only structural
  /// template with all personal / numerical values replaced by placeholders.
  static String? buildAbstractTemplate(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;

    s = s.replaceAll(_balanceRegex, ' <BAL> ');
    s = s.replaceAll(_signedAmountRegex, ' <AMT_SIGNED> ');
    s = s.replaceAll(_unsignedAmountRegex, ' <AMT> ');
    s = s.replaceAll(_timeRegex, ' <TIME> ');
    s = s.replaceAll(_dateRegex, ' <DATE> ');
    s = s.replaceAll(_maskedOrIdRegex, ' <ID> ');
    s = s.replaceAll(_anyNumberRegex, ' <NUM> ');

    // Tokenize keeping placeholders `<...>` intact and separating words.
    final rawTokens = RegExp(
      r'<[A-Z_]+>|[A-Za-zÀ-ỹ]+|[+-]',
    ).allMatches(s).map((m) => m.group(0)!).toList();

    if (rawTokens.isEmpty) return null;

    final out = <String>[];
    for (final tok in rawTokens) {
      if (tok.startsWith('<') && tok.endsWith('>')) {
        out.add(tok);
        continue;
      }
      final lower = tok.toLowerCase();
      if (structuralAllowlist.contains(lower)) {
        out.add(lower);
      } else {
        if (out.isEmpty || out.last != '<TXT>') {
          out.add('<TXT>');
        }
      }
    }

    // Must contain at least one amount/number/ID placeholder to be structurally useful.
    final hasStructuralPlaceholder = out.any(
      (t) => t == '<AMT_SIGNED>' || t == '<AMT>' || t == '<NUM>',
    );
    if (!hasStructuralPlaceholder) return null;

    final joined = out.join(' ').trim();
    if (joined.length > 320) {
      return joined.substring(0, 320).trim();
    }
    return joined;
  }
}

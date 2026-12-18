import 'dart:convert';

import 'package:crypto/crypto.dart';

/// 0-Token Dart Sanitizer (defense-in-depth mirror of Kotlin `NotificationSanitizer`).
/// Never logs or persists raw OTP messages or unmasked bank account numbers.
class NotificationSanitizer {
  const NotificationSanitizer._();

  static final List<RegExp> _otpPatterns = [
    RegExp(r'\botp\b', caseSensitive: false),
    RegExp(r'smart\s*otp', caseSensitive: false),
    RegExp(r'digital\s*otp', caseSensitive: false),
    RegExp(r'm[aã]\s*x[aá]c\s*(th[uự]c|nh[aậ]n)', caseSensitive: false),
    RegExp(r'ma\s*xac\s*(thuc|nhan)', caseSensitive: false),
    RegExp(r'verification\s*code', caseSensitive: false),
    RegExp(r'm[aã]\s*k[ií]ch\s*ho[aạ]t', caseSensitive: false),
    RegExp(r'\bcvv\b', caseSensitive: false),
    RegExp(r'kh[oô]ng\s*chia\s*s[eẻ]\s*m[aã]', caseSensitive: false),
  ];

  static final List<RegExp> _promoPatterns = [
    RegExp(r'khuy[eế]n\s*m[aã]i', caseSensitive: false),
    RegExp(r'khuyen\s*mai', caseSensitive: false),
    RegExp(r'\bvoucher\b', caseSensitive: false),
    RegExp(r'\bflash\s*sale\b', caseSensitive: false),
    RegExp(r'ưu\s*đãi\s*đặc\s*biệt', caseSensitive: false),
    RegExp(r'gi[aả]m\s*ngay\s*\d+%', caseSensitive: false),
    RegExp(r't[aặ]ng\s*qu[aà]', caseSensitive: false),
    RegExp(r'm[oở]\s*th[eẻ]\s*ngay', caseSensitive: false),
    RegExp(r'ho[aà]n\s*ti[eề]n\s*l[eê]n\s*[dđ][eế]n', caseSensitive: false),
  ];

  static final RegExp _longDigitsRegex = RegExp(
    r'\b(\d{4})(\d{4,12})(\d{4})\b(?!\s*(?:VN[ĐD]|đ)\b)',
    caseSensitive: false,
  );
  static final RegExp _medAccountRegex = RegExp(
    r'((?:TK|STK|T[aà]i\s*kho[aả]n|S[oố]\s*TK|th[eẻ]|card)\s*:?\s*)(\d{4,})(\d{4})\b',
    caseSensitive: false,
  );

  static bool containsOtp(String raw) {
    if (raw.trim().isEmpty) return false;
    return _otpPatterns.any((re) => re.hasMatch(raw));
  }

  static bool isPromotionalSpam(String raw) {
    if (raw.trim().isEmpty) return false;
    return _promoPatterns.any((re) => re.hasMatch(raw));
  }

  static String? sanitizeSnippet(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (containsOtp(trimmed)) return null;

    var out = trimmed.replaceAllMapped(_longDigitsRegex, (m) => '****${m.group(3)}');
    out = out.replaceAllMapped(_medAccountRegex, (m) => '${m.group(1)}****${m.group(3)}');
    return out;
  }

  static String normalizeMerchant(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[^a-z0-9àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ\s]'), '')
        .trim();
  }

  static String computeDedupeHash({
    required String packageName,
    required String direction,
    required int amountMinor,
    required DateTime occurredAt,
    required String merchantOrTitle,
  }) {
    final minuteBucket =
        occurredAt.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    final payload =
        '$packageName|$direction|$amountMinor|$minuteBucket|${normalizeMerchant(merchantOrTitle)}';
    return sha256.convert(utf8.encode(payload)).toString();
  }
}

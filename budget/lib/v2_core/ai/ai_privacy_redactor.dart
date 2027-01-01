import 'package:budget/v2_data/parsers/notification_sanitizer.dart';

/// Privacy redactor wrapping [NotificationSanitizer] to strip sensitive
/// financial and personal identifiers before any text or ledger payload leaves
/// the device for an AI provider.
class AiPrivacyRedactor {
  const AiPrivacyRedactor._();

  static final RegExp _apiKeyRegex = RegExp(
    r'\b(?:sk-ant-[A-Za-z0-9_\-]{8,}|sk-or-[A-Za-z0-9_\-]{8,}|sk-[A-Za-z0-9_\-]{12,}|gsk_[A-Za-z0-9_\-]{12,}|AIza[0-9A-Za-z_\-]{16,})',
  );

  static final RegExp _emailRegex = RegExp(
    r'\b[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}\b',
  );

  /// Matches Vietnamese mobile numbers (+84xxxxxxxxx, 84xxxxxxxxx, 0xxxxxxxxx).
  static final RegExp _vnPhoneRegex = RegExp(
    r'(?<!\d)(?:\+84|84|0)[35789]\d{8}(?!\d)',
  );

  /// Matches labeled account/card numbers (e.g. "STK 1234567890", "TK: 0012345678").
  static final RegExp _labeledAccountRegex = RegExp(
    r'((?:TK|STK|T[aà]i\s*kho[aả]n|S[oố]\s*TK|th[eẻ]|card|account|acct)\s*:?\s*)(\d{4,})(\d{4})\b',
    caseSensitive: false,
  );

  /// Matches standalone 8–19 digit account/card numbers NOT followed by a currency unit.
  static final RegExp _standaloneAccountDigitsRegex = RegExp(
    r'(?<!\d)\d{4,15}(\d{4})(?!\d)(?!\s*(?:VN[ĐD]|đ|d|VND|USD|EUR|JPY|GBP|k|tr|m|trieu|triệu|nghin|nghìn|tỷ|ty)\b)',
    caseSensitive: false,
  );

  /// Matches numeric OTP codes following explicit OTP/verification keywords.
  static final RegExp _otpCodeRegex = RegExp(
    r'((?:otp|smart\s*otp|digital\s*otp|m[aã]\s*x[aá]c\s*(?:th[uự]c|nh[aậ]n)|ma\s*xac\s*(?:thuc|nhan)|verification\s*code|cvv|pin)\s*(?:is|l[aà]|:)?\s*)(\d{3,8})\b',
    caseSensitive: false,
  );

  /// Keys whose string values are treated as free-text user notes and cleared
  /// when `hideSensitiveNotes` is enabled.
  static const Set<String> _noteKeys = {
    'note',
    'notes',
    'memo',
    'description',
    'rawtext',
    'rawnote',
    'comment',
  };

  /// Redacts sensitive values from a single string.
  ///
  /// When [hideSensitiveNotes] is `true` and [isNote] is `true`, returns `''`
  /// so personal transaction notes never leave the device.
  static String redactText(
    String raw, {
    bool hideSensitiveNotes = false,
    bool isNote = false,
  }) {
    if (hideSensitiveNotes && isNote) return '';
    if (raw.isEmpty) return raw;

    var out = raw;
    // Strip OTP-heavy lines cleanly (while preserving non-OTP lines if multi-line).
    if (NotificationSanitizer.containsOtp(out)) {
      if (out.contains('\n')) {
        out = out
            .split('\n')
            .map((line) => NotificationSanitizer.containsOtp(line)
                ? '[REDACTED_OTP]'
                : line)
            .join('\n');
      } else {
        // Mask explicit OTP digits first; if whole message looks like an OTP SMS, drop it.
        final maskedOtp = out.replaceAllMapped(
          _otpCodeRegex,
          (m) => '${m.group(1)}[REDACTED]',
        );
        out = maskedOtp == out ? '[REDACTED_OTP]' : maskedOtp;
      }
    }

    // Apply NotificationSanitizer account masking where it doesn't return null.
    final sanitized = NotificationSanitizer.sanitizeSnippet(out);
    if (sanitized != null) {
      out = sanitized;
    }

    out = out.replaceAll(_apiKeyRegex, '[REDACTED_KEY]');
    out = out.replaceAll(_emailRegex, '[REDACTED_EMAIL]');
    out = out.replaceAll(_vnPhoneRegex, '[REDACTED_PHONE]');
    out = out.replaceAllMapped(
      _labeledAccountRegex,
      (m) => '${m.group(1)}****${m.group(3)}',
    );
    out = out.replaceAllMapped(
      _standaloneAccountDigitsRegex,
      (m) => '****${m.group(1)}',
    );

    return out;
  }

  /// Recursively redacts strings inside nested Maps and Lists while leaving
  /// numbers, booleans, nulls, and identifier keys intact.
  static dynamic redactPayload(
    dynamic value, {
    bool hideSensitiveNotes = false,
    String? parentKey,
  }) {
    final normalizedKey = parentKey?.toLowerCase();
    final isNoteKey = normalizedKey != null && _noteKeys.contains(normalizedKey);

    if (value == null || value is num || value is bool) {
      return value;
    }
    if (value is String) {
      if (_isIdentifierKey(normalizedKey)) {
        return value;
      }
      return redactText(
        value,
        hideSensitiveNotes: hideSensitiveNotes,
        isNote: isNoteKey,
      );
    }
    if (value is List) {
      return value
          .map(
            (item) => redactPayload(
              item,
              hideSensitiveNotes: hideSensitiveNotes,
              parentKey: parentKey,
            ),
          )
          .toList(growable: false);
    }
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((k, v) {
        final keyStr = k.toString();
        result[keyStr] = redactPayload(
          v,
          hideSensitiveNotes: hideSensitiveNotes,
          parentKey: keyStr,
        );
      });
      return result;
    }
    return value;
  }

  static bool _isIdentifierKey(String? lowerKey) {
    if (lowerKey == null) return false;
    return lowerKey == 'id' ||
        lowerKey == 'txid' ||
        lowerKey == 'txpk' ||
        lowerKey == 'transactionpk' ||
        lowerKey == 'walletpk' ||
        lowerKey == 'categorypk' ||
        lowerKey == 'budgetpk' ||
        lowerKey == 'objectivepk' ||
        lowerKey == 'agentid' ||
        lowerKey == 'sessionid' ||
        lowerKey == 'reportid' ||
        lowerKey == 'proposalid' ||
        lowerKey == 'date' ||
        lowerKey == 'periodstart' ||
        lowerKey == 'periodend';
  }
}

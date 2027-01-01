import 'package:budget/v2_core/ai/ai_privacy_redactor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AiPrivacyRedactor', () {
    test('redacts OTP, bank account, phone, email, and API keys', () {
      const sample =
          'STK 12345678901234 goi 0912345678 email user@example.com key sk-1234567890abcdefg gsk_abcdef123456789 AIzaSyAbCdEfGhIjKlMnOpQr';
      final redacted = AiPrivacyRedactor.redactText(sample);
      expect(redacted, isNot(contains('12345678901234')));
      expect(redacted, contains('****1234'));
      expect(redacted, isNot(contains('0912345678')));
      expect(redacted, contains('[REDACTED_PHONE]'));
      expect(redacted, isNot(contains('user@example.com')));
      expect(redacted, contains('[REDACTED_EMAIL]'));
      expect(redacted, isNot(contains('sk-1234567890abcdefg')));
      expect(redacted, isNot(contains('gsk_abcdef123456789')));
      expect(redacted, isNot(contains('AIzaSyAbCdEfGhIjKlMnOpQr')));
    });

    test('redacts OTP messages without leaking digits', () {
      final single = AiPrivacyRedactor.redactText('Ma OTP cua ban la 482913');
      expect(single, isNot(contains('482913')));

      final multi = AiPrivacyRedactor.redactText(
        'Thanh toan Grab 50000 VND\nSmart OTP: 998877\nCam on ban',
      );
      expect(multi, contains('Grab 50000 VND'));
      expect(multi, isNot(contains('998877')));
      expect(multi, contains('[REDACTED_OTP]'));
    });

    test('keeps currency numbers intact while masking account numbers', () {
      const sample = 'Chuyen 15000000 VND den TK: 001122334455';
      final redacted = AiPrivacyRedactor.redactText(sample);
      expect(redacted, contains('15000000 VND'));
      expect(redacted, isNot(contains('001122334455')));
      expect(redacted, contains('****4455'));
    });

    test('strips note keys only when hideSensitiveNotes is true', () {
      final payload = {
        'txId': 'tx_123456789012',
        'amount': -150000,
        'title': 'Cà phê Highlands',
        'note': 'Họp riêng với sếp 0987654321',
        'items': [
          {
            'txId': 'tx_999',
            'memo': 'Thanh toán nội bộ user@corp.vn',
          }
        ],
      };

      final visibleNotes = AiPrivacyRedactor.redactPayload(
        payload,
        hideSensitiveNotes: false,
      ) as Map<String, dynamic>;
      expect(visibleNotes['txId'], 'tx_123456789012');
      expect(visibleNotes['amount'], -150000);
      expect(visibleNotes['note'], contains('Họp riêng'));
      expect(visibleNotes['note'], contains('[REDACTED_PHONE]'));
      expect(
        ((visibleNotes['items'] as List).first as Map)['memo'],
        contains('[REDACTED_EMAIL]'),
      );

      final hiddenNotes = AiPrivacyRedactor.redactPayload(
        payload,
        hideSensitiveNotes: true,
      ) as Map<String, dynamic>;
      expect(hiddenNotes['txId'], 'tx_123456789012');
      expect(hiddenNotes['title'], 'Cà phê Highlands');
      expect(hiddenNotes['note'], '');
      expect(((hiddenNotes['items'] as List).first as Map)['memo'], '');
    });
  });
}

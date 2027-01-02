import 'dart:convert';

import 'package:budget/v2_core/network/wifi_only_download_prefs.dart';
import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_data/parsers/bank_rule_engine.dart';
import 'package:budget/v2_data/parsers/rules_ota_updater.dart';
import 'package:budget/v2_data/parsers/structural_fingerprint.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Step 2 — StructuralFingerprint Zero-PII Guarantee', () {
    final now = DateTime.utc(2026, 12, 20, 12, 0);

    test('strips all personal names, transfer notes, account numbers, amounts, and balances', () {
      final sensitiveSamples = <({
        String pkg,
        String raw,
        String direction,
        List<String> forbiddenSubstrings,
      })>[
        (
          pkg: 'com.VCB',
          raw: 'SD TK 001122334455 -250,000 VND luc 14:25 20/12/2026 tai HIGHLANDS COFFEE. ND: Nguyen Van Hung tra no tien nha. SD: 15,430,000 VND',
          direction: 'expense',
          forbiddenSubstrings: [
            '001122334455',
            '250,000',
            '250000',
            '15,430,000',
            'highlands',
            'coffee',
            'nguyen',
            'hung',
            'nha',
            '14:25',
            '20/12/2026',
          ],
        ),
        (
          pkg: 'com.mbmobile',
          raw: 'TK 0987654321 GD: +12,500,000VND FT26354918273 tu CONG TY TNHH PHAM MINH TUAN. SD 42,000,000VND',
          direction: 'income',
          forbiddenSubstrings: [
            '0987654321',
            '12,500,000',
            'FT26354918273',
            'pham',
            'minh',
            'tuan',
            '42,000,000',
          ],
        ),
        (
          pkg: 'com.mservice.momotransfer',
          raw: 'Bạn vừa thanh toán 89.000đ cho Quán Phở Thìn Lò Đúc (SĐT 0912345678)',
          direction: 'expense',
          forbiddenSubstrings: [
            '89.000',
            'phở',
            'thìn',
            'đúc',
            '0912345678',
          ],
        ),
        (
          pkg: 'io.lifestyle.plus',
          raw: 'Your account 8822991144 was debited 1,250,000 VND at Apple Store Saigon. Ref: MacBook repair for Le Quang Dai. Balance: 8,900,000 VND',
          direction: 'expense',
          forbiddenSubstrings: [
            '8822991144',
            '1,250,000',
            'apple',
            'saigon',
            'macbook',
            'quang',
            'dai',
            '8,900,000',
          ],
        ),
      ];

      for (final sample in sensitiveSamples) {
        final payload = StructuralFingerprint.extract(
          packageName: sample.pkg,
          rawSnippet: sample.raw,
          direction: sample.direction,
          appBuild: 2459,
          deviceSeed: 'test-device-seed',
          nowUtc: now,
        );
        expect(payload, isNotNull, reason: 'Should extract template for ${sample.pkg}');
        final lowerTemplate = payload!.abstractTemplate.toLowerCase();

        // Zero raw digits remaining anywhere in template
        expect(RegExp(r'\d').hasMatch(payload.abstractTemplate), isFalse,
            reason: 'Digits leaked in: ${payload.abstractTemplate}');

        for (final forbidden in sample.forbiddenSubstrings) {
          expect(lowerTemplate.contains(forbidden.toLowerCase()), isFalse,
              reason: 'PII "$forbidden" leaked in: ${payload.abstractTemplate}');
        }
      }
    });

    test('hard-drops OTP, CVV, and promotional spam', () {
      final blocked = [
        'Ma xac thuc OTP cua quy khach la 482910. Khong chia se ma nay.',
        'Smart OTP: 991827 cho giao dich -500,000 VND',
        'Ma CVV the 4111222233334444 la 123',
        'Khuyen mai giam ngay 50% voucher 100.000đ khi thanh toan MoMo',
      ];
      for (final msg in blocked) {
        final payload = StructuralFingerprint.extract(
          packageName: 'com.VCB',
          rawSnippet: msg,
          direction: 'expense',
          appBuild: 2459,
          deviceSeed: 'seed',
          nowUtc: now,
        );
        expect(payload, isNull, reason: 'Blocked message should return null: $msg');
      }
    });

    test('ephemeralBucket rotates daily so devices cannot be tracked across days', () {
      final day1 = StructuralFingerprint.extract(
        packageName: 'com.VCB',
        rawSnippet: 'TK 12345678 -50,000 VND tai Circle K',
        direction: 'expense',
        appBuild: 2459,
        deviceSeed: 'same-device',
        nowUtc: DateTime.utc(2026, 12, 20),
      )!;
      final day2 = StructuralFingerprint.extract(
        packageName: 'com.VCB',
        rawSnippet: 'TK 12345678 -50,000 VND tai Circle K',
        direction: 'expense',
        appBuild: 2459,
        deviceSeed: 'same-device',
        nowUtc: DateTime.utc(2026, 12, 21),
      )!;

      expect(day1.patternHash, equals(day2.patternHash));
      expect(day1.ephemeralBucket, isNot(equals(day2.ephemeralBucket)));
    });

    test('AutoRuleConsentPrefs defaults to true and persists opt-out', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      expect(AutoRuleConsentPrefs.isEnabled(prefs), isTrue);
      await AutoRuleConsentPrefs.setEnabled(prefs, false);
      expect(AutoRuleConsentPrefs.isEnabled(prefs), isFalse);
      await AutoRuleConsentPrefs.setEnabled(prefs, true);
      expect(AutoRuleConsentPrefs.isEnabled(prefs), isTrue);
    });
  });

  group('RulesOtaUpdater UTF-8 & SHA-256 integrity', () {
    tearDown(() {
      WifiOnlyDownloadPrefs.isOnWifiOverride = null;
      BankRuleEngine.instance.resetToFallback();
    });

    test('applies newer UTF-8 Vietnamese rules even without charset header', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      WifiOnlyDownloadPrefs.isOnWifiOverride = () async => true;
      BankRuleEngine.instance.resetToFallback();

      const nextVersion = 2027010201;
      final rulesJson = jsonEncode({
        'schemaVersion': 1,
        'rulesVersion': nextVersion,
        'minAppBuild': 2459,
        'globalBalanceExcludePatterns': [r'(?:SD|Số dư)\s*:?\s*\d+'],
        'globalSignedAmountRegex': r'([+-])\s*(\d+)\s*(?:đ|VND)',
        'globalUnsignedAmountRegex': r'(\d+)\s*(?:đ|VND)',
        'globalExpenseVerbs': ['thanh toán'],
        'globalIncomeVerbs': ['nhận tiền'],
        'globalMerchantPatterns': [r'tại\s+(.+)'],
        'sources': [
          {
            'id': 'vietcombank',
            'displayName': 'Ngân hàng Ngoại thương',
            'packageNames': ['com.VCB'],
            'sourceHints': ['vietcombank'],
            'templates': [
              {
                'templateId': 'vcb_utf8_test',
                'priority': 100,
                'amountRegex': r'([+-])\s*(\d+)\s*(?:đ|VND)',
                'directionMode': 'from_sign',
              }
            ],
          }
        ],
      });
      final rulesBytes = utf8.encode(rulesJson);
      final digest = sha256.convert(rulesBytes).toString();
      final manifestBytes = utf8.encode(jsonEncode({
        'schemaVersion': 1,
        'rulesVersion': nextVersion,
        'minAppBuild': 2459,
        'rulesUrl': 'https://example.invalid/v1/rules',
        'sha256': digest,
      }));

      final client = MockClient((req) async {
        // Deliberately omit charset=utf-8 to mimic servers returning bare application/json.
        if (req.url.path.endsWith('/manifest')) {
          return http.Response.bytes(
            manifestBytes,
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response.bytes(
          rulesBytes,
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final updated = await RulesOtaUpdater.checkAndApplyUpdate(
        prefs: prefs,
        manifestUrlOverride: 'https://example.invalid/v1/rules/manifest',
        client: client,
        force: true,
        nowUtc: DateTime.utc(2027, 1, 2, 12, 0),
      );

      expect(updated, isTrue);
      expect(BankRuleEngine.instance.activePack.rulesVersion, equals(nextVersion));
      expect(
        BankRuleEngine.instance.activePack.sources.first.displayName,
        equals('Ngân hàng Ngoại thương'),
      );
    });

    test('rejects tampered rules payload when SHA-256 does not match', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      WifiOnlyDownloadPrefs.isOnWifiOverride = () async => true;
      BankRuleEngine.instance.resetToFallback();
      final initialVersion = BankRuleEngine.instance.activePack.rulesVersion;

      final tamperedBytes = utf8.encode(jsonEncode({
        'schemaVersion': 1,
        'rulesVersion': initialVersion + 999,
        'sources': [],
      }));
      final manifestBytes = utf8.encode(jsonEncode({
        'schemaVersion': 1,
        'rulesVersion': initialVersion + 999,
        'minAppBuild': 2459,
        'rulesUrl': 'https://example.invalid/v1/rules',
        'sha256': '0' * 64,
      }));

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/manifest')) {
          return http.Response.bytes(
            manifestBytes,
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response.bytes(
          tamperedBytes,
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final updated = await RulesOtaUpdater.checkAndApplyUpdate(
        prefs: prefs,
        manifestUrlOverride: 'https://example.invalid/v1/rules/manifest',
        client: client,
        force: true,
        nowUtc: DateTime.utc(2027, 1, 2, 12, 0),
      );

      expect(updated, isFalse);
      expect(BankRuleEngine.instance.activePack.rulesVersion, equals(initialVersion));
    });
  });
}

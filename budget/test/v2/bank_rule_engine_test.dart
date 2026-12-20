import 'dart:io';

import 'package:budget/v2_data/parsers/bank_rule_engine.dart';
import 'package:budget/v2_data/parsers/vn_bank_regex_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    BankRuleEngine.instance.resetToFallback();
  });

  group('Step 1 — Data-Driven BankRuleEngine & Bundled VN Rules', () {
    final now = DateTime.utc(2026, 12, 20, 12, 0);

    test('bundled assets/rules/vn_bank_rules.json parses cleanly and has 17 sources', () {
      final file = File('assets/rules/vn_bank_rules.json');
      expect(file.existsSync(), isTrue);
      final raw = file.readAsStringSync();
      final applied = BankRuleEngine.instance.applyJsonPack(raw, force: true);
      expect(applied, isTrue);
      expect(BankRuleEngine.instance.activePack.sources.length, greaterThanOrEqualTo(17));
    });

    test('parses expanded VN banks & e-wallets (Techcombank, ACB, VPBank, TPBank, VietinBank, ZaloPay, Cake, Timo, Viettel Money)', () {
      final raw = File('assets/rules/vn_bank_rules.json').readAsStringSync();
      BankRuleEngine.instance.applyJsonPack(raw, force: true);

      final cases = <({
        String pkg,
        String title,
        String body,
        VnBankSource expectedSource,
        int expectedAmount,
        String expectedDirection,
      })>[
        (
          pkg: 'vn.com.techcombank.bb.app',
          title: 'Techcombank',
          body: 'TK 19031234567890 GD: -125,000 VND tai HIGHLANDS COFFEE. So du: 4,500,000 VND',
          expectedSource: VnBankSource.techcombank,
          expectedAmount: 125000,
          expectedDirection: 'expense',
        ),
        (
          pkg: 'mobile.acb.com.vn',
          title: 'ACB ONE',
          body: 'TK 88112233 +5,000,000 VND tu CONG TY TNHH ABC. SD: 12,000,000 VND',
          expectedSource: VnBankSource.acb,
          expectedAmount: 5000000,
          expectedDirection: 'income',
        ),
        (
          pkg: 'com.vpbank.neo',
          title: 'VPBank NEO',
          body: 'TK 0912345678 thay doi -85,000 VND. ND: Mua cafe',
          expectedSource: VnBankSource.vpbank,
          expectedAmount: 85000,
          expectedDirection: 'expense',
        ),
        (
          pkg: 'com.tpb.mb.gprsandroid',
          title: 'TPBank',
          body: 'TK 0123456789 PS: -340,000 VND tai Circle K. SD: 1,200,000 VND',
          expectedSource: VnBankSource.tpbank,
          expectedAmount: 340000,
          expectedDirection: 'expense',
        ),
        (
          pkg: 'com.vietinbank.ipay',
          title: 'VietinBank iPay',
          body: 'TK 101001234567 GD: +2,000,000 VND ND: Chuyen khoan',
          expectedSource: VnBankSource.vietinbank,
          expectedAmount: 2000000,
          expectedDirection: 'income',
        ),
        (
          pkg: 'vn.com.vng.zalopay',
          title: 'ZaloPay',
          body: 'Bạn vừa thanh toán 69.000đ cho Bách Hóa Xanh',
          expectedSource: VnBankSource.zaloPay,
          expectedAmount: 69000,
          expectedDirection: 'expense',
        ),
        (
          pkg: 'xyz.be.cake',
          title: 'Cake by VPBank',
          body: 'Tài khoản của bạn vừa nhận tiền 350.000đ từ Nguyễn An',
          expectedSource: VnBankSource.cake,
          expectedAmount: 350000,
          expectedDirection: 'income',
        ),
        (
          pkg: 'io.lifestyle.plus',
          title: 'Timo',
          body: 'Your account was debited 150,000 VND at Starbucks. Balance: 2,000,000 VND',
          expectedSource: VnBankSource.timo,
          expectedAmount: 150000,
          expectedDirection: 'expense',
        ),
        (
          pkg: 'com.bplus.vtpay',
          title: 'Viettel Money',
          body: 'Thanh toán cước internet 220.000đ thành công',
          expectedSource: VnBankSource.viettelMoney,
          expectedAmount: 220000,
          expectedDirection: 'expense',
        ),
      ];

      for (final c in cases) {
        final parsed = VnBankRegexParser.parse(
          packageName: c.pkg,
          title: c.title,
          body: c.body,
          occurredAt: now,
        );
        expect(parsed, isNotNull, reason: 'Failed to parse ${c.title}');
        expect(parsed!.bankSource, c.expectedSource);
        expect(parsed.amountMinor, c.expectedAmount);
        expect(parsed.direction, c.expectedDirection);
      }
    });

    test('ReDoS guard: parses adversarial 2000-char string in < 25ms', () {
      final raw = File('assets/rules/vn_bank_rules.json').readAsStringSync();
      BankRuleEngine.instance.applyJsonPack(raw, force: true);

      final noisy = '${'a1,234.567 ' * 180} -99,000 VND tai TestStore';
      final sw = Stopwatch()..start();
      final parsed = VnBankRegexParser.parse(
        packageName: 'com.VCB',
        title: 'VCB',
        body: noisy,
        occurredAt: now,
      );
      sw.stop();

      expect(parsed, isNotNull);
      expect(parsed!.amountMinor, 99000);
      expect(sw.elapsedMilliseconds, lessThan(25));
    });

    test('rejects invalid or older OTA JSON packs safely', () {
      final okInvalid = BankRuleEngine.instance.applyJsonPack('{"broken": true}');
      expect(okInvalid, isFalse);

      final olderJson = File('assets/rules/vn_bank_rules.json')
          .readAsStringSync()
          .replaceFirst('"rulesVersion": 2026122001', '"rulesVersion": 1');
      final okOlder = BankRuleEngine.instance.applyJsonPack(olderJson);
      expect(okOlder, isFalse);
    });
  });
}

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/parsers/local_category_matcher.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_data/parsers/notification_sanitizer.dart';
import 'package:budget/v2_data/parsers/transfer_pair_detector.dart';
import 'package:budget/v2_data/parsers/vn_bank_regex_parser.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 3 — 0-Token VN Bank Regex Parser (32 cases)', () {
    final now = DateTime.utc(2026, 12, 17, 10, 15);

    final validCases = <({
      String name,
      String pkg,
      String title,
      String body,
      VnBankSource bank,
      int amount,
      String direction,
    })>[
      (
        name: '1. BIDV expense comma',
        pkg: 'com.vnpay.bidv',
        title: 'BIDV SmartBanking',
        body: 'TK 123456789012 thay doi -500,000 VND tai Highlands Coffee. SD: 2,000,000 VND',
        bank: VnBankSource.bidv,
        amount: 500000,
        direction: 'expense',
      ),
      (
        name: '2. BIDV income dot',
        pkg: 'com.vnpay.bidv',
        title: 'BIDV SmartBanking',
        body: 'TK 123456789012 thay doi +1.500.000 VND ND: Luong thang 12',
        bank: VnBankSource.bidv,
        amount: 1500000,
        direction: 'income',
      ),
      (
        name: '3. BIDV thanh toan unsigned',
        pkg: 'com.vnpay.bidv',
        title: 'BIDV',
        body: 'Thanh toán hóa đơn tiền điện 320.000đ thành công',
        bank: VnBankSource.bidv,
        amount: 320000,
        direction: 'expense',
      ),
      (
        name: '4. VCB expense comma',
        pkg: 'com.VCB',
        title: 'VCB Digibank',
        body: 'SD TK 001122334455 -55,000 VND tai Phuc Long. SD: 5,100,000 VND',
        bank: VnBankSource.vietcombank,
        amount: 55000,
        direction: 'expense',
      ),
      (
        name: '5. VCB income comma',
        pkg: 'com.VCB',
        title: 'VCB Digibank',
        body: 'SD TK 001122334455 +2,500,000 VND tu NGUYEN VAN A',
        bank: VnBankSource.vietcombank,
        amount: 2500000,
        direction: 'income',
      ),
      (
        name: '6. VCB dot separator',
        pkg: 'com.VCB',
        title: 'Vietcombank',
        body: 'Biến động số dư -120.000 VNĐ tại WinMart',
        bank: VnBankSource.vietcombank,
        amount: 120000,
        direction: 'expense',
      ),
      (
        name: '7. MB Bank expense',
        pkg: 'com.mbmobile',
        title: 'MB Bank',
        body: 'TK 0901234567 GD: -45,000VND tai Circle K. SD 1,200,000VND',
        bank: VnBankSource.mbBank,
        amount: 45000,
        direction: 'expense',
      ),
      (
        name: '8. MB Bank income',
        pkg: 'com.mbmobile',
        title: 'MB Bank',
        body: 'Bien dong so du: +3.000.000 VND tu Cong ty ABC',
        bank: VnBankSource.mbBank,
        amount: 3000000,
        direction: 'income',
      ),
      (
        name: '9. MB Bank transfer out',
        pkg: 'com.mbmobile',
        title: 'MBBank',
        body: 'Chuyển khoản thành công 250.000đ tới MoMo',
        bank: VnBankSource.mbBank,
        amount: 250000,
        direction: 'expense',
      ),
      (
        name: '10. MoMo payment dot',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Bạn vừa thanh toán 55.000đ cho GrabFood',
        bank: VnBankSource.momo,
        amount: 55000,
        direction: 'expense',
      ),
      (
        name: '11. MoMo receive plus',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Bạn đã nhận được +500.000đ từ BIDV',
        bank: VnBankSource.momo,
        amount: 500000,
        direction: 'income',
      ),
      (
        name: '12. MoMo receive unsigned',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Bạn đã nhận được 200,000đ từ Trần Bình',
        bank: VnBankSource.momo,
        amount: 200000,
        direction: 'income',
      ),
      (
        name: '13. MoMo transfer out',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Chuyển tiền thành công 1.200.000đ cho Lê Hoa',
        bank: VnBankSource.momo,
        amount: 1200000,
        direction: 'expense',
      ),
      (
        name: '14. VNPAY QR payment',
        pkg: 'com.vnpay.wallet',
        title: 'VNPAY',
        body: 'Thanh toán thành công VNPAY-QR 185.000 VND tại Katinat',
        bank: VnBankSource.vnpay,
        amount: 185000,
        direction: 'expense',
      ),
      (
        name: '15. VNPAY refund',
        pkg: 'vn.com.vnpay.merchant',
        title: 'VNPAY',
        body: 'Hoàn tiền giao dịch VNPAY 75.000 VND',
        bank: VnBankSource.vnpay,
        amount: 75000,
        direction: 'income',
      ),
      (
        name: '16. ShopeePay order',
        pkg: 'com.airpay.vn',
        title: 'ShopeePay',
        body: 'Thanh toán đơn hàng ShopeePay 89.000đ tại ShopeeFood',
        bank: VnBankSource.shopeePay,
        amount: 89000,
        direction: 'expense',
      ),
      (
        name: '17. ShopeePay refund',
        pkg: 'com.airpay.vn',
        title: 'ShopeePay',
        body: 'Hoàn tiền ShopeePay 25.000đ cho đơn hủy',
        bank: VnBankSource.shopeePay,
        amount: 25000,
        direction: 'income',
      ),
      (
        name: '18. Large VNĐ amount 15tr',
        pkg: 'com.VCB',
        title: 'VCB Digibank',
        body: 'SD TK 998877665544 -15.000.000 VND tai Apple Store',
        bank: VnBankSource.vietcombank,
        amount: 15000000,
        direction: 'expense',
      ),
      (
        name: '19. No-separator 50000d',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Bạn vừa thanh toán 50000đ cho Bún bò Huế',
        bank: VnBankSource.momo,
        amount: 50000,
        direction: 'expense',
      ),
      (
        name: '20. Withdraw cash ATM',
        pkg: 'com.vnpay.bidv',
        title: 'BIDV',
        body: 'Rút tiền mặt tại ATM BIDV 1,000,000 VND',
        bank: VnBankSource.bidv,
        amount: 1000000,
        direction: 'expense',
      ),
      (
        name: '21. Nap tien vi MoMo',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Nạp tiền thành công 300.000đ vào ví MoMo',
        bank: VnBankSource.momo,
        amount: 300000,
        direction: 'income',
      ),
      (
        name: '22. ShopeePay comma format',
        pkg: 'com.airpay.vn',
        title: 'ShopeePay',
        body: 'Thanh toán đơn hàng ShopeePay 142,000đ',
        bank: VnBankSource.shopeePay,
        amount: 142000,
        direction: 'expense',
      ),
    ];

    for (final c in validCases) {
      test(c.name, () {
        final parsed = VnBankRegexParser.parse(
          packageName: c.pkg,
          title: c.title,
          body: c.body,
          occurredAt: now,
        );
        expect(parsed, isNotNull, reason: 'Expected valid parse for ${c.name}');
        expect(parsed!.bankSource, c.bank);
        expect(parsed.amountMinor, c.amount);
        expect(parsed.direction, c.direction);
        // Must redact long account numbers
        expect(parsed.sanitizedSnippet.contains('123456789012'), isFalse);
        expect(parsed.sanitizedSnippet.contains('001122334455'), isFalse);
      });
    }

    final rejectedCases = <({String name, String pkg, String title, String body})>[
      (
        name: '23. Reject VCB SmartOTP',
        pkg: 'com.VCB',
        title: 'VCB Digibank',
        body: 'Ma xac thuc SmartOTP cua quy khach la 918273. Tuyet doi khong chia se.',
      ),
      (
        name: '24. Reject BIDV OTP uppercase',
        pkg: 'com.vnpay.bidv',
        title: 'BIDV',
        body: 'OTP giao dich 500,000 VND la 112233',
      ),
      (
        name: '25. Reject MoMo OTP',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo',
        body: 'Mã xác thực OTP đăng nhập của bạn là 445566',
      ),
      (
        name: '26. Reject English verification code',
        pkg: 'com.mbmobile',
        title: 'MB Bank',
        body: 'Your verification code is 778899 for 200,000 VND',
      ),
      (
        name: '27. Reject CVV alert',
        pkg: 'com.VCB',
        title: 'VCB',
        body: 'Không chia sẻ mã CVV thẻ 1234567812345678',
      ),
      (
        name: '28. Reject MoMo voucher spam',
        pkg: 'com.mservice.momotransfer',
        title: 'MoMo Khuyến mãi',
        body: 'Tặng quà voucher giảm ngay 50% khi thanh toán 100.000đ',
      ),
      (
        name: '29. Reject ShopeePay flash sale',
        pkg: 'com.airpay.vn',
        title: 'ShopeePay',
        body: 'Flash sale ưu đãi đặc biệt hoàn tiền lên đến 500.000đ',
      ),
      (
        name: '30. Reject BIDV credit card promo',
        pkg: 'com.vnpay.bidv',
        title: 'BIDV',
        body: 'Mở thẻ ngay nhận quà 1.000.000 VND khuyến mãi tháng 12',
      ),
      (
        name: '31. Reject empty notification',
        pkg: 'com.VCB',
        title: '',
        body: '',
      ),
      (
        name: '32. Reject text without VND amount',
        pkg: 'com.mbmobile',
        title: 'MB Bank',
        body: 'Cập nhật ứng dụng lên phiên bản mới nhất',
      ),
    ];

    for (final c in rejectedCases) {
      test(c.name, () {
        final parsed = VnBankRegexParser.parse(
          packageName: c.pkg,
          title: c.title,
          body: c.body,
          occurredAt: now,
        );
        expect(parsed, isNull, reason: 'Expected rejection for ${c.name}');
      });
    }
  });

  group('Phase 3 — Transfer Pair Detector & App-Killed Native Queue Ingestion', () {
    test('BIDV -500k + MoMo +500k within 30s auto-links as 1 transfer pair; >3min does not',
        () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      final bridge = NativeQueueBridge(db);
      final t0 = DateTime.utc(2026, 12, 17, 11, 0, 0);

      final inserted = await bridge.ingestItems([
        NativeQueuedItem(
          queueId: 'q1',
          packageName: 'com.vnpay.bidv',
          title: 'BIDV SmartBanking',
          sanitizedBody: 'TK 112233445566 thay doi -500,000 VND ND: Chuyen sang MoMo',
          postedAt: t0,
        ),
        NativeQueuedItem(
          queueId: 'q2',
          packageName: 'com.mservice.momotransfer',
          title: 'MoMo',
          sanitizedBody: 'Bạn đã nhận được +500.000đ từ BIDV',
          postedAt: t0.add(const Duration(seconds: 30)),
        ),
        NativeQueuedItem(
          queueId: 'q3',
          packageName: 'com.VCB',
          title: 'VCB',
          sanitizedBody: 'SD TK 998877665544 -200,000 VND',
          postedAt: t0.add(const Duration(minutes: 10)),
        ),
        NativeQueuedItem(
          queueId: 'q4',
          packageName: 'com.mbmobile',
          title: 'MB Bank',
          sanitizedBody: 'Bien dong so du: +200,000 VND',
          postedAt: t0.add(const Duration(minutes: 15)), // 5 min apart > 3 min
        ),
        NativeQueuedItem(
          queueId: 'q_otp',
          packageName: 'com.VCB',
          title: 'VCB OTP',
          sanitizedBody: 'Ma xac thuc OTP la 123456',
          postedAt: t0,
        ),
      ]);

      expect(inserted, 4);

      // Main Cashew ledger MUST NOT change until user swipes right!
      expect(await db.select(db.transactions).get(), isEmpty);

      final pending = await db.select(db.pendingTransactions).get();
      expect(pending.length, 4);
      final bidv = pending.firstWhere((p) => p.rawAppPkg == 'com.vnpay.bidv');
      final momo =
          pending.firstWhere((p) => p.rawAppPkg == 'com.mservice.momotransfer');
      expect(bidv.direction, 'transfer');
      expect(momo.direction, 'transfer');
      expect(bidv.pairedPendingId, momo.id);
      expect(momo.pairedPendingId, bidv.id);

      final vcb = pending.firstWhere((p) => p.rawAppPkg == 'com.VCB');
      final mb = pending.firstWhere((p) => p.rawAppPkg == 'com.mbmobile');
      expect(vcb.pairedPendingId, isNull);
      expect(mb.pairedPendingId, isNull);
      expect(vcb.direction, 'expense');
      expect(mb.direction, 'income');

      // Ensure OTP never leaked into pending_transactions
      expect(
        pending.any((p) => p.sanitizedSnippet.toLowerCase().contains('otp')),
        isFalse,
      );
      expect(
        NotificationSanitizer.sanitizeSnippet('OTP la 999888'),
        isNull,
      );

      await db.close();
    });

    test('TransferPairDetector ignores already paired or non-pending entries', () {
      final t0 = DateTime.utc(2026, 12, 17, 12, 0);
      final matches = TransferPairDetector.findMatches([
        PendingTransactionEntry(
          id: 'a',
          source: 'notification',
          merchantOrTitle: 'Out',
          amountMinor: 100000,
          direction: 'expense',
          confidence: 0.9,
          dedupeHash: 'h1',
          status: 'approved', // already approved
          occurredAt: t0,
          createdAt: t0,
          sanitizedSnippet: 's1',
        ),
        PendingTransactionEntry(
          id: 'b',
          source: 'notification',
          merchantOrTitle: 'In',
          amountMinor: 100000,
          direction: 'income',
          confidence: 0.9,
          dedupeHash: 'h2',
          status: 'pending',
          occurredAt: t0.add(const Duration(seconds: 20)),
          createdAt: t0,
          sanitizedSnippet: 's2',
        ),
      ]);
      expect(matches, isEmpty);
    });

    test('LocalCategoryMatcher prioritizes learned rules over built-in keywords', () {
      final learned = [
        MerchantCategoryRuleEntry(
          id: 'r1',
          normalizedMerchant: 'highlands',
          categoryId: 'cat_custom_cafe',
          walletId: 'wallet_vcb',
          hitCount: 3,
          updatedAt: DateTime.utc(2026, 12, 17),
        ),
      ];
      final suggestion = LocalCategoryMatcher.suggest(
        merchantOrTitle: 'HIGHLANDS COFFEE',
        snippet: 'GD -55,000 VND tai HIGHLANDS COFFEE',
        learnedRules: learned,
        packageName: 'com.VCB',
      );
      expect(suggestion, isNotNull);
      expect(suggestion!.categoryId, 'cat_custom_cafe');
      expect(suggestion.learnedFromUserRule, isTrue);
    });

    test('8-digit unformatted VND amount (10000000 VND) is never redacted as account number',
        () {
      final parsed = VnBankRegexParser.parse(
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        body: 'TK 123456789012 thanh toán 10000000 VND tại Apple Store',
        occurredAt: DateTime.utc(2026, 12, 17, 13, 0),
      );
      expect(parsed, isNotNull);
      expect(parsed!.amountMinor, 10000000);
      expect(parsed.direction, 'expense');
      expect(parsed.sanitizedSnippet.contains('123456789012'), isFalse);
      expect(parsed.sanitizedSnippet.contains('****9012'), isTrue);
    });
  });
}

import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/receipt_ocr/receipt_ocr_factory.dart';
import 'package:budget/v2_features/receipt_ocr/receipt_ocr_provider.dart';
import 'package:budget/v2_features/receipt_ocr/share_intent_bridge.dart';
import 'package:budget/v2_features/receipt_ocr/vn_receipt_post_processor.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_localization_helper.dart';

class _FakeReceiptOcrProvider implements ReceiptOcrProvider {
  final ReceiptOcrRawResult nextResult;

  _FakeReceiptOcrProvider(this.nextResult);

  @override
  bool get supportsOfflineOcr => true;

  @override
  Future<ReceiptOcrRawResult> recognizeImage(String imagePath) async =>
      nextResult;

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  group('Phase 5 — Offline 0-Token Receipt OCR & VN Post-Processor', () {
    final fixedNow = DateTime(2026, 12, 17, 15, 30);

    test('1. WinMart supermarket thermal bill ignores cash tendered & change',
        () {
      const receipt = '''
WINMART+ PHU NHUAN
DC: 120 Phan Xich Long, TP.HCM
MST: 0104918404
Ngay: 17/12/2026 14:22:10
Sữa tươi Vinamilk 2x 38.000  76.000
Bánh mì sandwich              24.000
Thịt ba rọi 300g              69.000
TỔNG CỘNG                    169.000
Tiền khách đưa               200.000
Tiền thối lại                 31.000
Cam on quy khach!
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, contains('WINMART+'));
      expect(parsed.amountMinor, 169000);
      expect(parsed.occurredAt, DateTime(2026, 12, 17, 14, 22, 10));
      expect(parsed.needsManualReview, isFalse);
      expect(parsed.confidence, greaterThanOrEqualTo(0.85));
    });

    test('2. Co.opmart receipt ignores Thành tiền table header & VAT, picks Khách phải trả',
        () {
      const receipt = '''
CO.OPMART LY THUONG KIET
Hoa don ban le
Tên hàng        SL   Đơn giá   Thành tiền
Nước mắm Nam Ngư 1   45.000    45.000
Dầu ăn Simply 2L 1   125.000   125.000
Tiết kiệm                    -10.000
VAT 8%                        12.800
KHÁCH PHẢI TRẢ               170.000đ
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, contains('CO.OPMART'));
      expect(parsed.amountMinor, 170000);
      expect(parsed.needsManualReview, isFalse);
    });

    test('3. Highlands Coffee bill repairs thermal typos O->0 and I/l->1', () {
      const receipt = '''
HIGHLANDS COFFEE
So ban: 12
Phin Sữa Đá (L)          55.000
Trà Sen Vàng (L)         6O.OOO
TỔNG THANH TOÁN         I15.OOOd
17/12/2026 09:15
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'HIGHLANDS COFFEE');
      expect(parsed.amountMinor, 115000);
      expect(parsed.occurredAt, DateTime(2026, 12, 17, 9, 15));
    });

    test('4. Phúc Long wrapped total on next line + S->5 typo repair', () {
      const receipt = '''
PHUC LONG COFFEE & TEA
Trà Oolong Sữa (M)   5O.OOO
Topping trân châu    1O.OOO
TỔNG CỘNG:
6O.OOO VNĐ
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, contains('PHUC LONG'));
      expect(parsed.amountMinor, 60000);

      // Verify explicit S->5 repair in numeric tokens while leaving words intact
      expect(VnReceiptPostProcessor.repairNumericToken('S5.000'), 55000);
      expect(VnReceiptPostProcessor.repairNumericToken('5O.OOO'), 50000);
      expect(VnReceiptPostProcessor.repairNumericToken('BILLS'), isNull);
    });

    test('5. Vietcombank transfer screenshot extracts recipient & amount', () {
      const receipt = '''
VCB Digibank
Chuyển tiền thành công
500,000 VND
Mã GD: 9988776655
Người nhận: NGUYEN VAN BAO
Nội dung: Tien an trua
17/12/2026 12:08
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'NGUYEN VAN BAO');
      expect(parsed.amountMinor, 500000);
      expect(parsed.occurredAt, DateTime(2026, 12, 17, 12, 8));
    });

    test('6. MB Bank transfer receipt handles 1.250.000 VNĐ dot grouping', () {
      const receipt = '''
MB Bank
Giao dịch thành công
Số tiền: 1.250.000 VNĐ
Tên người nhận: CONG TY DIEN LUC
Thời gian: 14:40 16/12/2026
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'CONG TY DIEN LUC');
      expect(parsed.amountMinor, 1250000);
      expect(parsed.occurredAt, DateTime(2026, 12, 16, 14, 40));
    });

    test('7. MoMo payment receipt extracts Tổng thanh toán', () {
      const receipt = '''
MoMo Thanh Toán
CIRCLE K VIETNAM
Hotline: 1900545441
Giảm giá voucher: 15.000đ
Tổng thanh toán: 189.000đ
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'CIRCLE K VIETNAM');
      expect(parsed.amountMinor, 189000);
    });

    test('8. GrabFood delivery receipt ignores voucher discount & picks Tổng cộng',
        () {
      const receipt = '''
GrabFood
Cơm Tấm Sà Bì Chưởng
Tạm tính: 95.000₫
Phí giao hàng: 16.000₫
Khuyến mãi: -25.000₫
Tổng cộng: 86.000₫
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'GrabFood');
      expect(parsed.amountMinor, 86000);
    });

    test('9. ShopeeFood receipt with dash date format dd-MM-yyyy', () {
      const receipt = '''
ShopeeFood
Bún Đậu Cô Khàn
Tổng thanh toán: 142.500 đ
Ngày: 15-12-2026 19:05
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'ShopeeFood');
      expect(parsed.amountMinor, 142500);
      expect(parsed.occurredAt, DateTime(2026, 12, 15, 19, 5));
    });

    test('10. Restaurant bill with English TOTAL and .00 decimal cents', () {
      const receipt = '''
PHO 24 NGUYEN HUE
2x Pho Dac Biet       130,000.00
2x Tra Da              10,000.00
TOTAL                 140,000.00
''';
      final parsed = VnReceiptPostProcessor.parseRawText(receipt, now: fixedNow);
      expect(parsed.merchantOrTitle, 'PHO 24 NGUYEN HUE');
      expect(parsed.amountMinor, 140000);
    });

    test('11. Blurry / empty OCR returns safe manual-review fallback without crash',
        () {
      const blurryRaw = ReceiptOcrRawResult(
        fullText: '',
        lines: [],
        requiresManualEntry: true,
        errorMessage: 'Ảnh quá mờ',
      );
      final parsed = VnReceiptPostProcessor.parse(blurryRaw, now: fixedNow);
      expect(parsed.amountMinor, isNull);
      expect(parsed.needsManualReview, isTrue);
      expect(parsed.merchantOrTitle, 'Hóa đơn cần kiểm tra');
      expect(parsed.warningMessage, 'Ảnh quá mờ');
    });

    test('12. Receipt snippet redacts OTP/sensitive codes & pipeline saves source=ocr cleanly',
        () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(() => db.close());

      // Seed a learned merchant rule for Highlands Coffee
      await db.into(db.merchantCategoryRules).insert(
            MerchantCategoryRulesCompanion.insert(
              id: 'rule_hl',
              normalizedMerchant: 'highlands coffee',
              categoryId: 'coffee',
              walletId: const Value('wallet_momo'),
              hitCount: const Value(3),
              updatedAt: fixedNow.toUtc(),
            ),
          );

      final fakeProvider = _FakeReceiptOcrProvider(
        const ReceiptOcrRawResult(
          fullText: 'HIGHLANDS COFFEE\nTổng cộng: 75.000 đ\nMa OTP: 123456',
          lines: [
            ReceiptOcrLine(text: 'HIGHLANDS COFFEE', normalizedY: 0.1),
            ReceiptOcrLine(text: 'Tổng cộng: 75.000 đ', normalizedY: 0.7),
            ReceiptOcrLine(text: 'Ma OTP: 123456', normalizedY: 0.9),
          ],
        ),
      );

      final pipeline = ReceiptOcrPipeline(
        db: db,
        provider: fakeProvider,
        now: () => fixedNow.toUtc(),
      );
      final res = await pipeline.processImageToPending('/tmp/receipt.jpg');
      expect(res, isNotNull);
      expect(res!.entry.source, 'ocr');
      expect(res.entry.amountMinor, 75000);
      expect(res.entry.suggestedCategoryId, 'coffee');
      expect(res.entry.suggestedWalletId, 'wallet_momo');
      expect(res.entry.sanitizedSnippet.toLowerCase(), isNot(contains('otp')));

      // Blurry fallback pipeline inserts pending entry with amountMinor == 0 (never crashes)
      final blurryPipeline = ReceiptOcrPipeline(
        db: db,
        provider: ManualReceiptFallbackProvider(),
        now: () => fixedNow.toUtc(),
      );
      final blurryRes =
          await blurryPipeline.processImageToPending('/tmp/blurry.jpg');
      expect(blurryRes, isNotNull);
      expect(blurryRes!.entry.amountMinor, 0);
      expect(blurryRes.parsed.needsManualReview, isTrue);

      // Sync changelog recorded both pending creations; ledger Transactions remains 0
      final changelog = await db.select(db.syncChangelog).get();
      expect(changelog.length, 2);
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('ManualReceiptFallbackProvider disables offline ML Kit cleanly', () async {
      final fallback = ManualReceiptFallbackProvider();
      expect(fallback.supportsOfflineOcr, isFalse);
      final raw = await fallback.recognizeImage('fake.jpg');
      expect(raw.requiresManualEntry, isTrue);
      // On desktop test host (Windows), factory must return ManualReceiptFallbackProvider
      final platformProvider = createPlatformReceiptOcrProvider();
      expect(platformProvider.supportsOfflineOcr, isFalse);
    });
  });
}

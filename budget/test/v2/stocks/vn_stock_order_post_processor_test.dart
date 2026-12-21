import 'package:budget/v2_features/receipt_ocr/vn_stock_order_post_processor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VnStockOrderPostProcessor', () {
    final fixedNow = DateTime(2026, 6, 10, 14, 15);

    test('normalizes thousand-VND and full-VND prices correctly', () {
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('47.05'), 47050);
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('47,05'), 47050);
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('125.5'), 125500);
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('47,050'), 47050);
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('47.050'), 47050);
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('125500'), 125500);
      expect(VnStockOrderPostProcessor.normalizeStockPriceToVnd('47'), 47000);
    });

    test('parses VPS SmartOne buy matched order', () {
      const sample = '''
VPS SmartOne
Thông báo khớp lệnh
Lệnh mua FPT
KL khớp: 500
Giá khớp: 125.5
Giá trị khớp: 62,750,000
Phí GD: 94,125
10/06/2026 10:25
''';
      expect(VnStockOrderPostProcessor.looksLikeStockOrder(sample), isTrue);
      final parsed = VnStockOrderPostProcessor.parseRawText(sample, now: fixedNow);
      expect(parsed.side, 'buy');
      expect(parsed.symbol, 'FPT');
      expect(parsed.quantity, 500);
      expect(parsed.priceVnd, 125500);
      expect(parsed.grossAmountVnd, 62750000);
      expect(parsed.feeVnd, 94125);
      expect(parsed.brokerBrandId, 'vps');
      expect(parsed.isComplete, isTrue);
    });

    test('parses TCBS TCInvest sell matched order with tax and fee', () {
      const sample = '''
TCInvest - TCBS
Khớp lệnh bán HPG
Mã CK: HPG
Khối lượng khớp: 1,000
Giá khớp TB: 26,450
Thành tiền: 26,450,000
Phí giao dịch: 39,675
Thuế TNCN: 26,450
''';
      expect(VnStockOrderPostProcessor.looksLikeStockOrder(sample), isTrue);
      final parsed = VnStockOrderPostProcessor.parseRawText(sample, now: fixedNow);
      expect(parsed.side, 'sell');
      expect(parsed.symbol, 'HPG');
      expect(parsed.quantity, 1000);
      expect(parsed.priceVnd, 26450);
      expect(parsed.grossAmountVnd, 26450000);
      expect(parsed.feeVnd, 39675);
      expect(parsed.taxVnd, 26450);
      expect(parsed.brokerBrandId, 'tcbs');
      expect(parsed.needsManualReview, isFalse);
    });

    test('parses SSI iBoard and DNSE EntradeX broker signatures', () {
      const ssi = '''
SSI iBoard
Sổ lệnh đã khớp
Mua VCB
SL: 200 cp
Giá khớp: 92.3
''';
      final pSsi = VnStockOrderPostProcessor.parseRawText(ssi, now: fixedNow);
      expect(pSsi.brokerBrandId, 'ssi');
      expect(pSsi.symbol, 'VCB');
      expect(pSsi.quantity, 200);
      expect(pSsi.priceVnd, 92300);

      const dnse = '''
EntradeX DNSE
Chi tiết lệnh bán MWG
KL khớp: 300
Giá khớp: 61,200
''';
      final pDnse = VnStockOrderPostProcessor.parseRawText(dnse, now: fixedNow);
      expect(pDnse.brokerBrandId, 'dnse');
      expect(pDnse.side, 'sell');
      expect(pDnse.symbol, 'MWG');
      expect(pDnse.quantity, 300);
      expect(pDnse.priceVnd, 61200);
    });
  });
}

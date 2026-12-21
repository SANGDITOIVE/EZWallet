import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/stocks/stock_accounting_engine.dart';
import 'package:budget/v2_core/voice/voice_transaction_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

TransactionWallet _wallet(String pk, String name) => TransactionWallet(
      walletPk: pk,
      name: name,
      colour: null,
      iconName: null,
      dateCreated: DateTime(2026, 1, 1),
      dateTimeModified: DateTime(2026, 1, 1),
      order: 0,
      currency: 'vnd',
      decimals: 0,
      homePageWidgetDisplay: const [],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('VoiceTransactionParser Vietnam stock trades', () {
    final wallets = [
      _wallet('bidv', 'BIDV'),
      _wallet('vcb', 'Vietcombank'),
      _wallet('entrade', 'Entrade X'),
    ];
    const secPks = {'entrade'};

    test('parses buy stock with bank funding wallet (MBB example)', () async {
      final res = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'nay tôi mua mã MBB giá 20.500đ 50 cổ thì bằng tiền BIDV',
        categories: const [],
        wallets: wallets,
        learnedRules: const [],
        securitiesWalletPks: secPks,
      );

      expect(res.isStockTrade, isTrue);
      expect(res.kind, VoiceTxKind.stockBuy);
      final st = res.stockTrade!;
      expect(st.side, StockTradeSide.buy);
      expect(st.symbol, 'MBB');
      expect(st.quantity, 50);
      expect(st.priceVnd, 20500);
      expect(st.securitiesWalletPk, 'entrade');
      expect(st.fundingWalletPk, 'bidv');
    });

    test('parses sell stock with shorthand price and destination bank', () async {
      final res = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'nay tôi bán 100 cổ FPT giá 132.5 chuyển về Vietcombank',
        categories: const [],
        wallets: wallets,
        learnedRules: const [],
        securitiesWalletPks: secPks,
      );

      expect(res.isStockTrade, isTrue);
      expect(res.kind, VoiceTxKind.stockSell);
      final st = res.stockTrade!;
      expect(st.side, StockTradeSide.sell);
      expect(st.symbol, 'FPT');
      expect(st.quantity, 100);
      expect(st.priceVnd, 132500);
      expect(st.securitiesWalletPk, 'entrade');
      expect(st.fundingWalletPk, 'vcb');
    });

    test('normalizes EF1VFVN30 alias to official E1VFVN30', () async {
      final res = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'mua mã EF1VFVN30 giá 34.100đ 100 cổ',
        categories: const [],
        wallets: wallets,
        learnedRules: const [],
        securitiesWalletPks: secPks,
      );

      expect(res.isStockTrade, isTrue);
      expect(res.stockTrade!.symbol, 'E1VFVN30');
      expect(res.stockTrade!.quantity, 100);
      expect(res.stockTrade!.priceVnd, 34100);
    });

    test('does not misclassify normal shopping as stock trade', () async {
      final res = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'mua cà phê Highlands hết 55k bằng BIDV',
        categories: const [],
        wallets: wallets,
        learnedRules: const [],
        securitiesWalletPks: secPks,
      );

      expect(res.isStockTrade, isFalse);
      expect(res.kind, VoiceTxKind.expense);
    });
  });
}

import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:budget/v2_core/voice/voice_transaction_parser.dart';
import 'package:budget/v2_core/widgets/slide_to_confirm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NavTokens tablet balance', () {
    test('vertical pill width and action orb diameter match at 68dp', () {
      expect(NavTokens.verticalPillWidth, 68.0);
      expect(NavTokens.actionOrbDiameter, 68.0);
      expect(NavTokens.tabletContentLeftGutter, 100.0);
    });
  });

  group('VnTradingCalendar.formatSessionBadge localization', () {
    test('returns English and Vietnamese labels for closed/after-hours', () {
      // Saturday in ICT (UTC+7)
      final saturday = VnTradingCalendar.fromIctWallClock(2026, 4, 18, 10, 0);
      expect(
        VnTradingCalendar.formatSessionBadge('CLOSE', saturday,
            isVietnamese: true),
        'Cuối tuần',
      );
      expect(
        VnTradingCalendar.formatSessionBadge('CLOSE', saturday,
            isVietnamese: false),
        'Weekend',
      );
    });

    test('returns English and Vietnamese labels for ENDED during trading hours',
        () {
      // Wednesday 10:00 ICT (morning continuous)
      final wedMorning = VnTradingCalendar.fromIctWallClock(2026, 4, 15, 10, 0);
      expect(
        VnTradingCalendar.formatSessionBadge('ENDED', wedMorning,
            isVietnamese: true),
        'Đóng cửa',
      );
      expect(
        VnTradingCalendar.formatSessionBadge('ENDED', wedMorning,
            isVietnamese: false),
        'Closed',
      );
      expect(
        VnTradingCalendar.formatSessionBadge('LO', wedMorning,
            isVietnamese: true),
        'Phiên sáng',
      );
      expect(
        VnTradingCalendar.formatSessionBadge('LO', wedMorning,
            isVietnamese: false),
        'Morning',
      );
    });
  });

  group('VoiceTransactionParser.detectLoanIntent', () {
    test('detects lending vs borrowing/repaid vs non-loan', () {
      expect(
        VoiceTransactionParser.detectLoanIntent('Hôm nay cho vay Minh 2 triệu'),
        isTrue,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Cho bạn mượn 500k'),
        isTrue,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Nợ được trả 1 triệu'),
        isNull,
      );
      expect(
        VoiceTransactionParser.detectLoanIntentKind('Nợ được trả 1 triệu'),
        VoiceLoanIntent.repaid,
      );
      expect(
        VoiceTransactionParser.detectLoanIntentKind('Đã trả nợ Minh 500k'),
        VoiceLoanIntent.repaid,
      );
      expect(
        VoiceTransactionParser.detectLoanIntentKind('Thu nợ Lan 300k'),
        VoiceLoanIntent.repaid,
      );
      expect(
        VoiceTransactionParser.detectLoanIntentKind(
          'Nhận lại tiền cho vay 2 triệu',
        ),
        VoiceLoanIntent.repaid,
      );
      expect(
        VoiceTransactionParser.detectLoanIntentKind(
          'Đã trả lại tiền mượn 500k',
        ),
        VoiceLoanIntent.repaid,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Đi vay tiền mua xe'),
        isFalse,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Vay Minh 2 triệu'),
        isFalse,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Mượn Lan 500k'),
        isFalse,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Cho Minh vay 2 triệu'),
        isTrue,
      );
      expect(
        VoiceTransactionParser.detectLoanIntent('Ăn phở buổi sáng 45k'),
        isNull,
      );
    });
  });

  group('SlideToConfirm bi-directional center thumb', () {
    testWidgets('dragging right past threshold triggers onConfirm',
        (tester) async {
      int confirmed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: SlideToConfirm(
                  label: 'Slide to save',
                  resetAfter: null,
                  onConfirm: () async {
                    confirmed += 1;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(SlideToConfirm));
      await tester.dragFrom(center, const Offset(130, 0));
      await tester.pumpAndSettle();
      expect(confirmed, 1);
    });

    testWidgets('dragging left past threshold triggers onConfirm',
        (tester) async {
      int confirmed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: SlideToConfirm(
                  label: 'Slide to save',
                  resetAfter: null,
                  onConfirm: () async {
                    confirmed += 1;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(SlideToConfirm));
      await tester.dragFrom(center, const Offset(-130, 0));
      await tester.pumpAndSettle();
      expect(confirmed, 1);
    });

    testWidgets('short drag does not trigger onConfirm', (tester) async {
      int confirmed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: SlideToConfirm(
                  label: 'Slide to save',
                  resetAfter: null,
                  onConfirm: () async {
                    confirmed += 1;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(SlideToConfirm));
      await tester.dragFrom(center, const Offset(25, 0));
      await tester.pumpAndSettle();
      expect(confirmed, 0);
    });
  });
}

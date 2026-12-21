import 'package:budget/v2_core/stocks/vn_trading_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VnTradingCalendar', () {
    test('detects all Vietnam trading sessions accurately in ICT (UTC+7)', () {
      // Wednesday 2026-06-10 (non-holiday)
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 8, 59),
        ),
        VnMarketSession.closedAfterHours,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 9, 0),
        ),
        VnMarketSession.ato,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 10, 15),
        ),
        VnMarketSession.morningContinuous,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 12, 0),
        ),
        VnMarketSession.lunchBreak,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 13, 30),
        ),
        VnMarketSession.afternoonContinuous,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 14, 35),
        ),
        VnMarketSession.atc,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 14, 50),
        ),
        VnMarketSession.plo,
      );
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 15, 1),
        ),
        VnMarketSession.closedAfterHours,
      );
    });

    test('detects weekends and official 2026 Vietnam holidays', () {
      // Saturday
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 6, 13, 10, 0),
        ),
        VnMarketSession.closedWeekend,
      );
      // 30/4 Reunification Day 2026
      expect(
        VnTradingCalendar.currentSession(
          VnTradingCalendar.fromIctWallClock(2026, 4, 30, 10, 0),
        ),
        VnMarketSession.closedHoliday,
      );
      expect(
        VnTradingCalendar.isPollingActive(
          VnTradingCalendar.fromIctWallClock(2026, 4, 30, 10, 0),
        ),
        isFalse,
      );
    });

    test('computes T+2.5 settlement across normal week, weekend, and holidays', () {
      // Monday 2026-06-08 10:00 -> Wednesday 2026-06-10 13:00 ICT
      final monBuy = VnTradingCalendar.fromIctWallClock(2026, 6, 8, 10, 0);
      final monSettle = VnTradingCalendar.computeSettleAt(monBuy);
      final monIct = VnTradingCalendar.toIctWallClock(monSettle);
      expect([monIct.year, monIct.month, monIct.day, monIct.hour, monIct.minute],
          [2026, 6, 10, 13, 0]);

      // Friday 2026-06-12 -> skips Sat/Sun -> Tuesday 2026-06-16 13:00 ICT
      final friBuy = VnTradingCalendar.fromIctWallClock(2026, 6, 12, 14, 0);
      final friSettle = VnTradingCalendar.computeSettleAt(friBuy);
      final friIct = VnTradingCalendar.toIctWallClock(friSettle);
      expect([friIct.year, friIct.month, friIct.day, friIct.hour, friIct.minute],
          [2026, 6, 16, 13, 0]);

      // Wednesday 2026-04-29 -> skips 30/4, 1/5, Sat 2/5, Sun 3/5 -> Tue 2026-05-05 13:00 ICT
      final preHoliday = VnTradingCalendar.fromIctWallClock(2026, 4, 29, 9, 30);
      final preHolidaySettle = VnTradingCalendar.computeSettleAt(preHoliday);
      final holIct = VnTradingCalendar.toIctWallClock(preHolidaySettle);
      expect([holIct.year, holIct.month, holIct.day, holIct.hour, holIct.minute],
          [2026, 5, 5, 13, 0]);

      // Before 13:00 ICT on T+2 is still pending; at 13:00 ICT it is settled
      expect(
        VnTradingCalendar.isShareSettled(
          monSettle,
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 12, 59),
        ),
        isFalse,
      );
      expect(
        VnTradingCalendar.isShareSettled(
          monSettle,
          VnTradingCalendar.fromIctWallClock(2026, 6, 10, 13, 0),
        ),
        isTrue,
      );
    });

    test('detects stale cached quotes older than 1 trading day', () {
      // Friday close viewed on Sunday is NOT stale (0 trading days missed)
      final friClose = VnTradingCalendar.fromIctWallClock(2026, 6, 12, 15, 0);
      final sun = VnTradingCalendar.fromIctWallClock(2026, 6, 14, 18, 0);
      expect(VnTradingCalendar.isQuoteStale(friClose, sun), isFalse);

      // Friday close viewed on Monday is NOT stale (1 trading day elapsed)
      final mon = VnTradingCalendar.fromIctWallClock(2026, 6, 15, 10, 0);
      expect(VnTradingCalendar.isQuoteStale(friClose, mon), isFalse);

      // Friday close viewed on Tuesday IS stale (> 1 trading day missed)
      final tue = VnTradingCalendar.fromIctWallClock(2026, 6, 16, 10, 0);
      expect(VnTradingCalendar.isQuoteStale(friClose, tue), isTrue);

      // Null fetchedAt is always stale
      expect(VnTradingCalendar.isQuoteStale(null, tue), isTrue);
    });
  });
}

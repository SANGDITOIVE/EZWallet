/// Vietnam stock exchange session and T+2.5 settlement calendar (ICT / UTC+7).
/// Pure Dart so it can be unit-tested independently of device timezone.
enum VnMarketSession {
  ato,
  morningContinuous,
  lunchBreak,
  afternoonContinuous,
  atc,
  plo,
  closedWeekend,
  closedHoliday,
  closedAfterHours,
}

extension VnMarketSessionX on VnMarketSession {
  bool get isTradingNow =>
      this == VnMarketSession.ato ||
      this == VnMarketSession.morningContinuous ||
      this == VnMarketSession.afternoonContinuous ||
      this == VnMarketSession.atc ||
      this == VnMarketSession.plo;

  String get labelVi {
    switch (this) {
      case VnMarketSession.ato:
        return 'ATO';
      case VnMarketSession.morningContinuous:
        return 'Phiên sáng';
      case VnMarketSession.lunchBreak:
        return 'Nghỉ trưa';
      case VnMarketSession.afternoonContinuous:
        return 'Phiên chiều';
      case VnMarketSession.atc:
        return 'ATC';
      case VnMarketSession.plo:
        return 'PLO';
      case VnMarketSession.closedWeekend:
        return 'Cuối tuần';
      case VnMarketSession.closedHoliday:
        return 'Nghỉ lễ';
      case VnMarketSession.closedAfterHours:
        return 'Đóng cửa';
    }
  }

  String get labelEn {
    switch (this) {
      case VnMarketSession.ato:
        return 'ATO';
      case VnMarketSession.morningContinuous:
        return 'Morning';
      case VnMarketSession.lunchBreak:
        return 'Lunch break';
      case VnMarketSession.afternoonContinuous:
        return 'Afternoon';
      case VnMarketSession.atc:
        return 'ATC';
      case VnMarketSession.plo:
        return 'PLO';
      case VnMarketSession.closedWeekend:
        return 'Weekend';
      case VnMarketSession.closedHoliday:
        return 'Holiday';
      case VnMarketSession.closedAfterHours:
        return 'Closed';
    }
  }
}

class VnTradingCalendar {
  const VnTradingCalendar._();

  static const Duration _ictOffset = Duration(hours: 7);

  /// Standard Vietnam stock exchange holidays (HOSE/HNX/UPCOM) for 2025-2027,
  /// formatted as `yyyy-MM-dd` in ICT.
  static const Set<String> _holidaysIct = {
    // 2025
    '2025-01-01',
    '2025-01-27', '2025-01-28', '2025-01-29', '2025-01-30', '2025-01-31',
    '2025-04-07',
    '2025-04-30', '2025-05-01', '2025-05-02',
    '2025-09-01', '2025-09-02',
    // 2026
    '2026-01-01', '2026-01-02',
    '2026-02-16', '2026-02-17', '2026-02-18', '2026-02-19', '2026-02-20',
    '2026-04-27', // Hung Kings observed (10/3 lunar = Apr 26 Sun)
    '2026-04-30', '2026-05-01',
    '2026-09-01', '2026-09-02',
    // 2027
    '2027-01-01',
    '2027-02-04', '2027-02-05', '2027-02-08', '2027-02-09', '2027-02-10',
    '2027-04-16',
    '2027-04-30', '2027-05-03',
    '2027-09-02', '2027-09-03',
  };

  /// Converts any [DateTime] to wall-clock Vietnam time (`UTC+7`) stored in a
  /// UTC [DateTime] container so `.year/.month/.day/.hour/.minute` reflect ICT
  /// regardless of device timezone.
  static DateTime toIctWallClock(DateTime dt) => dt.toUtc().add(_ictOffset);

  /// Converts ICT wall-clock Y/M/D H:m back to a real UTC [DateTime].
  static DateTime fromIctWallClock(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
  ]) {
    return DateTime.utc(year, month, day, hour, minute).subtract(_ictOffset);
  }

  static String dateKeyIct(DateTime dt) {
    final ict = toIctWallClock(dt);
    final m = ict.month.toString().padLeft(2, '0');
    final d = ict.day.toString().padLeft(2, '0');
    return '${ict.year}-$m-$d';
  }

  static bool isHolidayIctDate(DateTime ictWallClock) {
    final m = ictWallClock.month.toString().padLeft(2, '0');
    final d = ictWallClock.day.toString().padLeft(2, '0');
    return _holidaysIct.contains('${ictWallClock.year}-$m-$d');
  }

  static bool isTradingDay(DateTime dt) {
    final ict = toIctWallClock(dt);
    if (ict.weekday == DateTime.saturday || ict.weekday == DateTime.sunday) {
      return false;
    }
    return !isHolidayIctDate(ict);
  }

  static VnMarketSession currentSession(DateTime now) {
    final ict = toIctWallClock(now);
    if (ict.weekday == DateTime.saturday || ict.weekday == DateTime.sunday) {
      return VnMarketSession.closedWeekend;
    }
    if (isHolidayIctDate(ict)) {
      return VnMarketSession.closedHoliday;
    }
    final minutes = ict.hour * 60 + ict.minute;
    if (minutes >= 9 * 60 && minutes < 9 * 60 + 15) {
      return VnMarketSession.ato;
    }
    if (minutes >= 9 * 60 + 15 && minutes < 11 * 60 + 30) {
      return VnMarketSession.morningContinuous;
    }
    if (minutes >= 11 * 60 + 30 && minutes < 13 * 60) {
      return VnMarketSession.lunchBreak;
    }
    if (minutes >= 13 * 60 && minutes < 14 * 60 + 30) {
      return VnMarketSession.afternoonContinuous;
    }
    if (minutes >= 14 * 60 + 30 && minutes < 14 * 60 + 45) {
      return VnMarketSession.atc;
    }
    if (minutes >= 14 * 60 + 45 && minutes <= 15 * 60) {
      return VnMarketSession.plo;
    }
    return VnMarketSession.closedAfterHours;
  }

  /// True when foreground 30s polling should run (Mon-Fri non-holiday, 09:00-15:05 ICT).
  static bool isPollingActive(DateTime now) {
    final ict = toIctWallClock(now);
    if (ict.weekday == DateTime.saturday || ict.weekday == DateTime.sunday) {
      return false;
    }
    if (isHolidayIctDate(ict)) return false;
    final minutes = ict.hour * 60 + ict.minute;
    return minutes >= 9 * 60 && minutes <= 15 * 60 + 5;
  }

  /// Computes Vietnam T+2.5 settlement UTC timestamp:
  /// Trade executed on day T (or rolled forward to next trading day if entered
  /// on a weekend/holiday) settles at 13:00 ICT on the 2nd subsequent business day.
  static DateTime computeSettleAt(DateTime executedAt) {
    var cursor = toIctWallClock(executedAt);
    cursor = DateTime.utc(cursor.year, cursor.month, cursor.day);

    // If bought on a non-trading day, T+0 starts on the next trading day.
    while (cursor.weekday == DateTime.saturday ||
        cursor.weekday == DateTime.sunday ||
        isHolidayIctDate(cursor)) {
      cursor = cursor.add(const Duration(days: 1));
    }

    var businessDaysAdded = 0;
    while (businessDaysAdded < 2) {
      cursor = cursor.add(const Duration(days: 1));
      if (cursor.weekday == DateTime.saturday ||
          cursor.weekday == DateTime.sunday ||
          isHolidayIctDate(cursor)) {
        continue;
      }
      businessDaysAdded++;
    }

    // Settled at 13:00 ICT (afternoon session of T+2)
    return fromIctWallClock(cursor.year, cursor.month, cursor.day, 13, 0);
  }

  static bool isShareSettled(DateTime? settleAt, DateTime now) {
    if (settleAt == null) return true;
    return !now.toUtc().isBefore(settleAt.toUtc());
  }

  /// True when a cached quote is older than 1 full Vietnam trading day
  /// (ignoring weekends & VN exchange holidays), so UI can show a subtle
  /// "Dữ liệu cũ" warning badge.
  static bool isQuoteStale(DateTime? fetchedAt, DateTime now) {
    if (fetchedAt == null) return true;
    final startIct = toIctWallClock(fetchedAt);
    final endIct = toIctWallClock(now);
    var cursor = DateTime.utc(startIct.year, startIct.month, startIct.day);
    final target = DateTime.utc(endIct.year, endIct.month, endIct.day);
    if (!cursor.isBefore(target)) return false;
    var missedTradingDays = 0;
    while (cursor.isBefore(target)) {
      cursor = cursor.add(const Duration(days: 1));
      if (cursor.weekday != DateTime.saturday &&
          cursor.weekday != DateTime.sunday &&
          !isHolidayIctDate(cursor)) {
        missedTradingDays++;
        if (missedTradingDays > 1) return true;
      }
    }
    return false;
  }

  /// Counts whole calendar-trading days remaining until settlement (`0` if settled).
  static int remainingTradingDaysToSettle(DateTime? settleAt, DateTime now) {
    if (settleAt == null || isShareSettled(settleAt, now)) return 0;
    final nowIct = toIctWallClock(now);
    final settleIct = toIctWallClock(settleAt);
    var cursor = DateTime.utc(nowIct.year, nowIct.month, nowIct.day);
    final target =
        DateTime.utc(settleIct.year, settleIct.month, settleIct.day);
    if (!cursor.isBefore(target)) return 0;
    var count = 0;
    while (cursor.isBefore(target)) {
      cursor = cursor.add(const Duration(days: 1));
      if (cursor.weekday != DateTime.saturday &&
          cursor.weekday != DateTime.sunday &&
          !isHolidayIctDate(cursor)) {
        count++;
      }
    }
    return count;
  }

  /// Maps upstream VCI/Entrade session strings to concise localized badge text.
  static String formatSessionBadge(
    String? rawSession,
    DateTime now, {
    bool isVietnamese = true,
  }) {
    final s = (rawSession ?? '').trim().toUpperCase();
    final calSession = currentSession(now);
    if (!calSession.isTradingNow) {
      return isVietnamese ? calSession.labelVi : calSession.labelEn;
    }
    switch (s) {
      case 'ATO':
        return 'ATO';
      case 'ATC':
        return 'ATC';
      case 'LO':
      case 'CONT':
      case 'CONTINUOUS':
        return isVietnamese ? calSession.labelVi : calSession.labelEn;
      case 'ENDED':
      case 'CLOSE':
      case 'CLOSED':
        return isVietnamese ? 'Đóng cửa' : 'Closed';
      default:
        return isVietnamese ? calSession.labelVi : calSession.labelEn;
    }
  }
}

import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/cashflow/cashflow_event_repository.dart';
import 'package:flutter/foundation.dart';

@immutable
class CashFlowScheduledItem {
  final String id;
  final String title;
  final double amount; // positive magnitude
  final bool isIncome;
  final DateTime date;
  final String source; // recurring | upcoming | custom | ics
  final String note;
  final bool canDelete;

  const CashFlowScheduledItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.date,
    required this.source,
    this.note = '',
    this.canDelete = false,
  });

  double get signedAmount => isIncome ? amount.abs() : -amount.abs();
}

@immutable
class CashFlowDayPoint {
  final DateTime date;
  final double delta;
  final double runningBalance;
  final List<CashFlowScheduledItem> items;

  const CashFlowDayPoint({
    required this.date,
    required this.delta,
    required this.runningBalance,
    required this.items,
  });
}

@immutable
class CashFlowForecastReport {
  final int horizonDays;
  final DateTime startDate;
  final double startingBalance;
  final double endingBalance;
  final double lowestBalance;
  final DateTime lowestBalanceDate;
  final double totalInflow;
  final double totalOutflow;
  final int deficitDaysCount;
  final DateTime? firstDeficitDate;
  final List<CashFlowDayPoint> dailyPoints;
  final List<CashFlowScheduledItem> upcomingItems;

  const CashFlowForecastReport({
    required this.horizonDays,
    required this.startDate,
    required this.startingBalance,
    required this.endingBalance,
    required this.lowestBalance,
    required this.lowestBalanceDate,
    required this.totalInflow,
    required this.totalOutflow,
    required this.deficitDaysCount,
    required this.firstDeficitDate,
    required this.dailyPoints,
    required this.upcomingItems,
  });

  bool get hasDeficit => deficitDaysCount > 0;

  Map<String, dynamic> toToolJson() => <String, dynamic>{
        'horizonDays': horizonDays,
        'startingBalance': startingBalance.round(),
        'endingBalance': endingBalance.round(),
        'lowestBalance': lowestBalance.round(),
        'lowestBalanceDate':
            '${lowestBalanceDate.year}-${lowestBalanceDate.month.toString().padLeft(2, '0')}-${lowestBalanceDate.day.toString().padLeft(2, '0')}',
        'totalInflow': totalInflow.round(),
        'totalOutflow': totalOutflow.round(),
        'deficitDaysCount': deficitDaysCount,
        'firstDeficitDate': firstDeficitDate == null
            ? null
            : '${firstDeficitDate!.year}-${firstDeficitDate!.month.toString().padLeft(2, '0')}-${firstDeficitDate!.day.toString().padLeft(2, '0')}',
        'upcomingCount': upcomingItems.length,
        'nextItems': upcomingItems
            .take(8)
            .map((e) => <String, dynamic>{
                  'title': e.title,
                  'amount': e.amount.round(),
                  'isIncome': e.isIncome,
                  'date':
                      '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}-${e.date.day.toString().padLeft(2, '0')}',
                  'source': e.source,
                })
            .toList(growable: false),
      };
}

/// Pure 0-token forecast engine combining wallet balances, recurring /
/// subscription / upcoming ledger items, and custom Cash Flow Calendar events.
class CashFlowForecastEngine {
  const CashFlowForecastEngine._();

  static DateTime _dayOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static DateTime _addMonthsClamped(DateTime dt, int months) {
    final total = (dt.year * 12 + (dt.month - 1)) + months;
    final y = total ~/ 12;
    final m = (total % 12) + 1;
    final lastDay = DateTime(y, m + 1, 0).day;
    final d = dt.day.clamp(1, lastDay);
    return DateTime(y, m, d);
  }

  static DateTime? _advanceByReoccurrence(
    DateTime current,
    BudgetReoccurence? rec,
    int periodLength,
  ) {
    final step = periodLength <= 0 ? 1 : periodLength;
    switch (rec) {
      case BudgetReoccurence.daily:
        return current.add(Duration(days: step));
      case BudgetReoccurence.weekly:
        return current.add(Duration(days: 7 * step));
      case BudgetReoccurence.monthly:
        return _addMonthsClamped(current, step);
      case BudgetReoccurence.yearly:
        return _addMonthsClamped(current, 12 * step);
      case BudgetReoccurence.custom:
      case null:
        return null;
    }
  }

  static Future<CashFlowForecastReport> computeForecast(
    FinanceDatabase db, {
    int horizonDays = 30,
    DateTime? now,
  }) async {
    final clampedHorizon = horizonDays.clamp(7, 180);
    final today = _dayOnly(now ?? DateTime.now());
    final endDate = today.add(Duration(days: clampedHorizon));

    final wallets = await db.getAllWallets();
    final txs = await db.select(db.transactions).get();
    final customEvents = await CashFlowEventRepository(db).listEvents();

    // Active wallet balances (matches Cashew signed convention: income+, expense-)
    final walletIds = wallets.map((w) => w.walletPk).toSet();
    double startingBalance = 0;
    for (final tx in txs) {
      if (!tx.paid) continue;
      if (walletIds.isNotEmpty && !walletIds.contains(tx.walletFk)) continue;
      startingBalance += tx.amount;
    }

    final scheduled = <CashFlowScheduledItem>[];

    // 1. Project recurring, subscription, and upcoming transactions
    for (final tx in txs) {
      final type = tx.type;
      if (type == null) continue;
      final amt = tx.amount.abs();
      if (amt <= 0) continue;

      if (type == TransactionSpecialType.upcoming) {
        if (!tx.paid) {
          final due = _dayOnly(tx.originalDateDue ?? tx.dateCreated);
          final effectiveDate = due.isBefore(today) ? today : due;
          if (!effectiveDate.isAfter(endDate)) {
            scheduled.add(
              CashFlowScheduledItem(
                id: 'tx_up_${tx.transactionPk}',
                title: tx.name.trim().isNotEmpty ? tx.name.trim() : 'Khoản sắp tới',
                amount: amt,
                isIncome: tx.income,
                date: effectiveDate,
                source: 'upcoming',
                note: tx.note,
              ),
            );
          }
        }
        continue;
      }

      if (type == TransactionSpecialType.subscription ||
          type == TransactionSpecialType.repetitive) {
        final endRule = tx.endDate != null ? _dayOnly(tx.endDate!) : null;
        final base = _dayOnly(tx.originalDateDue ?? tx.dateCreated);
        final periodLen = tx.periodLength ?? 1;
        final rec = tx.reoccurrence;

        if (!tx.paid && !base.isAfter(endDate)) {
          final effectiveDate = base.isBefore(today) ? today : base;
          if (endRule == null || !effectiveDate.isAfter(endRule)) {
            scheduled.add(
              CashFlowScheduledItem(
                id: 'tx_rec_${tx.transactionPk}_${effectiveDate.millisecondsSinceEpoch}',
                title: tx.name.trim().isNotEmpty ? tx.name.trim() : 'Định kỳ',
                amount: amt,
                isIncome: tx.income,
                date: effectiveDate,
                source: 'recurring',
                note: tx.note,
              ),
            );
          }
        }

        if (rec == null || rec == BudgetReoccurence.custom) continue;

        var next = _advanceByReoccurrence(base, rec, periodLen);
        int guard = 0;
        while (next != null && guard < 240) {
          guard++;
          if (endRule != null && next.isAfter(endRule)) break;
          if (next.isAfter(endDate)) break;
          if (!next.isBefore(today)) {
            scheduled.add(
              CashFlowScheduledItem(
                id: 'tx_rec_${tx.transactionPk}_${next.millisecondsSinceEpoch}',
                title: tx.name.trim().isNotEmpty ? tx.name.trim() : 'Định kỳ',
                amount: amt,
                isIncome: tx.income,
                date: next,
                source: 'recurring',
                note: tx.note,
              ),
            );
          }
          next = _advanceByReoccurrence(next, rec, periodLen);
        }
      }
    }

    // 2. Project custom & .ics events
    for (final ev in customEvents) {
      final base = _dayOnly(ev.date);
      if (ev.amountMinor <= 0) continue;
      if (ev.recurrence == 'monthly') {
        var cursor = base;
        int guard = 0;
        while (!cursor.isAfter(endDate) && guard < 36) {
          guard++;
          if (!cursor.isBefore(today)) {
            scheduled.add(
              CashFlowScheduledItem(
                id: '${ev.id}_${cursor.year}${cursor.month}',
                title: ev.title,
                amount: ev.amountMinor.toDouble(),
                isIncome: ev.isIncome,
                date: cursor,
                source: ev.source,
                note: ev.note,
                canDelete: true,
              ),
            );
          }
          cursor = _addMonthsClamped(base, guard);
        }
      } else if (!base.isBefore(today) && !base.isAfter(endDate)) {
        scheduled.add(
          CashFlowScheduledItem(
            id: ev.id,
            title: ev.title,
            amount: ev.amountMinor.toDouble(),
            isIncome: ev.isIncome,
            date: base,
            source: ev.source,
            note: ev.note,
            canDelete: true,
          ),
        );
      }
    }

    // Deduplicate recurring projections that collide on the exact same title+date+amount
    final seen = <String>{};
    final deduped = <CashFlowScheduledItem>[];
    for (final item in scheduled) {
      final key =
          '${item.date.year}-${item.date.month}-${item.date.day}|${item.title.toLowerCase()}|${item.amount.round()}|${item.isIncome}';
      if (seen.add(key)) {
        deduped.add(item);
      }
    }
    deduped.sort((a, b) => a.date.compareTo(b.date));

    // Bucket by day and compute running balance curve
    final byDay = <DateTime, List<CashFlowScheduledItem>>{};
    for (final item in deduped) {
      byDay.putIfAbsent(_dayOnly(item.date), () => []).add(item);
    }

    double running = startingBalance;
    double lowest = startingBalance;
    DateTime lowestDate = today;
    double totalIn = 0;
    double totalOut = 0;
    int deficitDays = 0;
    DateTime? firstDeficit;

    final points = <CashFlowDayPoint>[];
    for (int i = 0; i <= clampedHorizon; i++) {
      final d = today.add(Duration(days: i));
      final items = byDay[d] ?? const <CashFlowScheduledItem>[];
      double delta = 0;
      for (final it in items) {
        if (it.isIncome) {
          totalIn += it.amount;
          delta += it.amount;
        } else {
          totalOut += it.amount;
          delta -= it.amount;
        }
      }
      running += delta;
      if (running < lowest) {
        lowest = running;
        lowestDate = d;
      }
      if (running < 0) {
        deficitDays++;
        firstDeficit ??= d;
      }
      points.add(
        CashFlowDayPoint(
          date: d,
          delta: delta,
          runningBalance: running,
          items: items,
        ),
      );
    }

    return CashFlowForecastReport(
      horizonDays: clampedHorizon,
      startDate: today,
      startingBalance: startingBalance,
      endingBalance: running,
      lowestBalance: lowest,
      lowestBalanceDate: lowestDate,
      totalInflow: totalIn,
      totalOutflow: totalOut,
      deficitDaysCount: deficitDays,
      firstDeficitDate: firstDeficit,
      dailyPoints: points,
      upcomingItems: deduped,
    );
  }
}

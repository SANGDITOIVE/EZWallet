import '../../database/tables.dart';

class TransferPairMatch {
  final PendingTransactionEntry outgoingExpense;
  final PendingTransactionEntry incomingIncome;
  final Duration timeDelta;

  const TransferPairMatch({
    required this.outgoingExpense,
    required this.incomingIncome,
    required this.timeDelta,
  });
}

/// 0-Token Internal Transfer Pair Detector (`kehoach.md` Phase 3):
/// Matches two pending items that have:
/// - Identical `amountMinor` (> 0)
/// - Opposite direction (`expense` vs `income`)
/// - `|occurredAt1 - occurredAt2| <= 3 minutes`
/// - Unpaired (`pairedPendingId == null`) and `status == 'pending'`
class TransferPairDetector {
  static const Duration maxTimeDifference = Duration(minutes: 3);

  const TransferPairDetector._();

  static List<TransferPairMatch> findMatches(
    List<PendingTransactionEntry> entries,
  ) {
    final candidates = entries
        .where((e) =>
            e.status == 'pending' &&
            e.pairedPendingId == null &&
            e.amountMinor > 0 &&
            (e.direction == 'expense' || e.direction == 'income'))
        .toList()
      ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));

    final usedIds = <String>{};
    final matches = <TransferPairMatch>[];

    for (var i = 0; i < candidates.length; i++) {
      final a = candidates[i];
      if (usedIds.contains(a.id)) continue;

      for (var j = i + 1; j < candidates.length; j++) {
        final b = candidates[j];
        if (usedIds.contains(b.id)) continue;
        if (a.amountMinor != b.amountMinor) continue;
        if (a.direction == b.direction) continue;

        final delta = b.occurredAt.difference(a.occurredAt).abs();
        if (delta > maxTimeDifference) continue;

        // Avoid pairing exact same package if both are same wallet unless needed
        final expense = a.direction == 'expense' ? a : b;
        final income = a.direction == 'income' ? a : b;
        usedIds.add(a.id);
        usedIds.add(b.id);
        matches.add(TransferPairMatch(
          outgoingExpense: expense,
          incomingIncome: income,
          timeDelta: delta,
        ));
        break;
      }
    }

    return matches;
  }
}

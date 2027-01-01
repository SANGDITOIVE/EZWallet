import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:flutter/foundation.dart';

@immutable
class ReconciliationHypothesis {
  final String kind; // 'exact_match' | 'wrong_sign' | 'unlinked_transfer' | 'subset_2' | 'subset_3' | 'adjustment'
  final String title;
  final String explanation;
  final List<String> involvedTxPks;
  final double confidence;
  final AiFixProposal? proposal;

  const ReconciliationHypothesis({
    required this.kind,
    required this.title,
    required this.explanation,
    this.involvedTxPks = const [],
    required this.confidence,
    this.proposal,
  });

  Map<String, dynamic> toCompactJson() => {
        'kind': kind,
        'title': title,
        'explanation': explanation,
        'txIds': involvedTxPks,
        'confidence': confidence,
      };
}

@immutable
class ReconciliationResult {
  final String walletPk;
  final String walletName;
  final double ledgerBalance;
  final double actualBalance;
  final double delta; // actual - ledger
  final bool isBalanced;
  final List<ReconciliationHypothesis> hypotheses;
  final Set<String> validTxIds;

  const ReconciliationResult({
    required this.walletPk,
    required this.walletName,
    required this.ledgerBalance,
    required this.actualBalance,
    required this.delta,
    required this.isBalanced,
    required this.hypotheses,
    required this.validTxIds,
  });

  Map<String, dynamic> toCompactJson() => {
        'wallet': walletName,
        'ledgerBalance': (ledgerBalance * 100).roundToDouble() / 100.0,
        'actualBalance': (actualBalance * 100).roundToDouble() / 100.0,
        'delta': (delta * 100).roundToDouble() / 100.0,
        'isBalanced': isBalanced,
        'hypotheses': hypotheses.map((h) => h.toCompactJson()).toList(),
      };
}

/// Fast (<10ms) deterministic wallet balance reconciliation engine.
///
/// Finds exact 1-tx, wrong-sign `|delta|/2`, unlinked cross-wallet transfer,
/// and bounded 2–3 tx subset-sum explanations for `delta = actual - ledger`.
class AiReconciliationEngine {
  const AiReconciliationEngine._();

  static const int _maxPoolSize = 60;
  static const double _tolerance = 1.0; // allow rounding noise <= 1 unit

  static Future<ReconciliationResult> reconcileWallet(
    FinanceDatabase db,
    AllWallets allWallets, {
    required String walletPk,
    required double actualBalance,
    int lookbackDays = 45,
    DateTime? now,
  }) async {
    final currentNow = now ?? DateTime.now();
    final cutoff = currentNow.subtract(Duration(days: lookbackDays));
    final wallets = await db.getAllWallets();
    final walletNameMap = {for (final w in wallets) w.walletPk: w.name};
    final walletName = walletNameMap[walletPk] ?? walletPk;

    final allTxs = await db.select(db.transactions).get();
    double ledgerBalance = 0;
    final walletRecent = <Transaction>[];
    final otherWalletRecent = <Transaction>[];

    for (final tx in allTxs) {
      if (!tx.paid) continue;
      if (tx.walletFk == walletPk) {
        ledgerBalance += tx.amount;
        if (tx.categoryFk != '0' &&
            tx.amount != 0 &&
            !tx.dateCreated.isBefore(cutoff)) {
          walletRecent.add(tx);
        }
      } else if (tx.categoryFk != '0' &&
          tx.amount != 0 &&
          !tx.dateCreated.isBefore(cutoff)) {
        otherWalletRecent.add(tx);
      }
    }

    final delta = actualBalance - ledgerBalance;
    if (delta.abs() < 0.01) {
      return ReconciliationResult(
        walletPk: walletPk,
        walletName: walletName,
        ledgerBalance: ledgerBalance,
        actualBalance: actualBalance,
        delta: 0,
        isBalanced: true,
        hypotheses: const [],
        validTxIds: const {},
      );
    }

    walletRecent.sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
    otherWalletRecent.sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
    final pool = walletRecent.take(_maxPoolSize).toList(growable: false);
    final hypotheses = <ReconciliationHypothesis>[];
    final validTxIds = <String>{};

    // If removing tx lowers ledger by tx.amount, removing tx changes balance by -tx.amount.
    // So match tx where -tx.amount ≈ delta (duplicate/extra entry in ledger).
    for (final tx in pool) {
      if ((-tx.amount - delta).abs() <= _tolerance) {
        validTxIds.add(tx.transactionPk);
        hypotheses.add(
          ReconciliationHypothesis(
            kind: 'exact_match',
            title: 'Nghi ghi trùng / thừa: ${_label(tx)}',
            explanation:
                'Xóa giao dịch này sẽ đưa số dư sổ khớp với số dư thực tế.',
            involvedTxPks: [tx.transactionPk],
            confidence: 0.90,
            proposal: AiFixProposal(
              proposalId: 'rec_del_${tx.transactionPk}',
              actionType: AiFixActionType.deleteDuplicate,
              title: 'Xóa giao dịch thừa',
              description: _label(tx),
              primaryTxPk: tx.transactionPk,
              walletPk: walletPk,
              confidence: 0.90,
            ),
          ),
        );
        if (hypotheses.length >= 3) break;
      }
    }

    // Wrong-sign check: flipping tx shifts ledger by -2 * tx.amount.
    for (final tx in pool) {
      if ((-2 * tx.amount - delta).abs() <= _tolerance) {
        validTxIds.add(tx.transactionPk);
        hypotheses.add(
          ReconciliationHypothesis(
            kind: 'wrong_sign',
            title: 'Nghi ghi sai thu/chi: ${_label(tx)}',
            explanation: tx.amount > 0
                ? 'Độ lệch bằng 2 lần khoản này. Đổi thành chi sẽ khớp.'
                : 'Độ lệch bằng 2 lần khoản này. Đổi thành thu sẽ khớp.',
            involvedTxPks: [tx.transactionPk],
            confidence: 0.94,
            proposal: AiFixProposal(
              proposalId: 'rec_flip_${tx.transactionPk}',
              actionType: AiFixActionType.flipSign,
              title: tx.amount > 0 ? 'Đổi thành chi' : 'Đổi thành thu',
              description: _label(tx),
              primaryTxPk: tx.transactionPk,
              walletPk: walletPk,
              confidence: 0.94,
            ),
          ),
        );
        if (hypotheses.length >= 6) break;
      }
    }

    // Missing transfer clue from another wallet (magnitude matches |delta|).
    for (final other in otherWalletRecent.take(40)) {
      if ((other.amount.abs() - delta.abs()).abs() <= _tolerance) {
        validTxIds.add(other.transactionPk);
        hypotheses.add(
          ReconciliationHypothesis(
            kind: 'unlinked_transfer',
            title: 'Khớp giao dịch bên ví "${walletNameMap[other.walletFk] ?? other.walletFk}"',
            explanation:
                'Ví kia có giao dịch "${_label(other)}" cùng độ lớn với phần chênh lệch.',
            involvedTxPks: [other.transactionPk],
            confidence: 0.72,
          ),
        );
        break;
      }
    }

    // Bounded 2-tx subset-sum: removing a+b shifts ledger by -(a+b) == delta.
    bool foundSubset2 = false;
    for (var i = 0; i < pool.length && !foundSubset2; i++) {
      for (var j = i + 1; j < pool.length; j++) {
        final sumRemoved = -(pool[i].amount + pool[j].amount);
        if ((sumRemoved - delta).abs() <= _tolerance) {
          validTxIds
            ..add(pool[i].transactionPk)
            ..add(pool[j].transactionPk);
          hypotheses.add(
            ReconciliationHypothesis(
              kind: 'subset_2',
              title: 'Tổ hợp 2 giao dịch khớp đúng độ lệch',
              explanation:
                  '"${_label(pool[i])}" và "${_label(pool[j])}" cộng lại khớp chính xác phần chênh lệch.',
              involvedTxPks: [pool[i].transactionPk, pool[j].transactionPk],
              confidence: 0.78,
            ),
          );
          foundSubset2 = true;
          break;
        }
      }
    }

    // Bounded 3-tx subset-sum via rounded hash map: O(N^2) <= 1,800 steps.
    if (!foundSubset2 && pool.length >= 3) {
      final indexByRounded = <int, int>{};
      final targetRounded = (-delta).round();
      bool found3 = false;
      for (var i = 0; i < pool.length && !found3; i++) {
        final a = pool[i].amount.round();
        for (var j = i + 1; j < pool.length; j++) {
          final b = pool[j].amount.round();
          final needed = targetRounded - a - b;
          final k = indexByRounded[needed];
          if (k != null && k != i && k != j) {
            final actualSum =
                -(pool[k].amount + pool[i].amount + pool[j].amount);
            if ((actualSum - delta).abs() <= _tolerance * 2) {
              validTxIds
                ..add(pool[k].transactionPk)
                ..add(pool[i].transactionPk)
                ..add(pool[j].transactionPk);
              hypotheses.add(
                ReconciliationHypothesis(
                  kind: 'subset_3',
                  title: 'Tổ hợp 3 giao dịch khớp độ lệch',
                  explanation:
                      '"${_label(pool[k])}", "${_label(pool[i])}" và "${_label(pool[j])}" cộng lại khớp phần chênh.',
                  involvedTxPks: [
                    pool[k].transactionPk,
                    pool[i].transactionPk,
                    pool[j].transactionPk,
                  ],
                  confidence: 0.65,
                ),
              );
              found3 = true;
              break;
            }
          }
        }
        indexByRounded[a] = i;
      }
    }

    // Always include a clean balance-adjustment fallback proposal.
    hypotheses.add(
      ReconciliationHypothesis(
        kind: 'adjustment',
        title: 'Tạo bút toán điều chỉnh số dư',
        explanation:
            'Ghi nhận khoản điều chỉnh (không tính vào chi tiêu/thu nhập) để đưa ví "$walletName" về đúng số dư thực tế.',
        confidence: 1.0,
        proposal: AiFixProposal(
          proposalId: 'rec_adj_${walletPk}_${currentNow.millisecondsSinceEpoch}',
          actionType: AiFixActionType.createAdjustment,
          title: 'Điều chỉnh số dư ví',
          description: 'Cân bằng ví "$walletName" về số dư thực tế.',
          walletPk: walletPk,
          adjustmentAmount: delta,
          confidence: 1.0,
        ),
      ),
    );

    hypotheses.sort((a, b) {
      if (a.kind == 'adjustment' && b.kind != 'adjustment') return 1;
      if (b.kind == 'adjustment' && a.kind != 'adjustment') return -1;
      return b.confidence.compareTo(a.confidence);
    });

    return ReconciliationResult(
      walletPk: walletPk,
      walletName: walletName,
      ledgerBalance: ledgerBalance,
      actualBalance: actualBalance,
      delta: delta,
      isBalanced: false,
      hypotheses: hypotheses,
      validTxIds: validTxIds,
    );
  }

  static String _label(Transaction tx) =>
      tx.name.trim().isNotEmpty ? tx.name.trim() : 'Giao dịch';
}

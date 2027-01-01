import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/charts/v2_accounting_engine.dart';
import 'package:flutter/foundation.dart';

@immutable
class AuditFinding {
  final String findingId;
  final AiAuditAnomalyType type;
  final AiAuditSeverity severity;
  final String title;
  final String reason;
  final String primaryTxPk;
  final String? secondaryTxPk;
  final double amount;
  final String walletName;
  final DateTime occurredAt;
  final AiFixProposal? proposal;

  const AuditFinding({
    required this.findingId,
    required this.type,
    required this.severity,
    required this.title,
    required this.reason,
    required this.primaryTxPk,
    this.secondaryTxPk,
    required this.amount,
    required this.walletName,
    required this.occurredAt,
    this.proposal,
  });

  Map<String, dynamic> toCompactJson() => {
        'id': findingId,
        'type': type.name,
        'severity': severity.name,
        'title': title,
        'reason': reason,
        'txId': primaryTxPk,
        if (secondaryTxPk != null) 'txId2': secondaryTxPk,
        'amount': (amount * 100).roundToDouble() / 100.0,
        'wallet': walletName,
        'date':
            '${occurredAt.year}-${occurredAt.month.toString().padLeft(2, '0')}-${occurredAt.day.toString().padLeft(2, '0')}',
      };
}

@immutable
class AuditReport {
  final int lookbackDays;
  final int scannedCount;
  final List<AuditFinding> findings;
  final Set<String> validTxIds;

  const AuditReport({
    required this.lookbackDays,
    required this.scannedCount,
    required this.findings,
    required this.validTxIds,
  });

  int countByType(AiAuditAnomalyType type) =>
      findings.where((f) => f.type == type).length;

  Map<String, dynamic> toCompactJson() => {
        'lookbackDays': lookbackDays,
        'scannedCount': scannedCount,
        'totalFindings': findings.length,
        'findings': findings.take(20).map((f) => f.toCompactJson()).toList(),
      };
}

/// Deterministic 0-token transaction auditor checking 6 anomaly categories:
/// 1. `duplicate`
/// 2. `unlinkedTransfer`
/// 3. `wrongSign`
/// 4. `categoryMismatch`
/// 5. `amountOutlier`
/// 6. `abnormalRecurring`
class AiTransactionAuditorEngine {
  const AiTransactionAuditorEngine._();

  static const List<String> _expenseKeywords = [
    'grab',
    'be ',
    'xanh sm',
    'shopee',
    'lazada',
    'tiki',
    'coffee',
    'cà phê',
    'ca phe',
    'highlands',
    'starbucks',
    'ăn ',
    'an trua',
    'an toi',
    'trà sữa',
    'tra sua',
    'xăng',
    'do xang',
    'tiền điện',
    'tien dien',
    'tiền nước',
    'tien nuoc',
    'internet',
    'viettel',
    'vinaphone',
    'mobifone',
    'mua ',
    'thanh toan',
    'thanh toán',
  ];

  static const List<String> _refundKeywords = [
    'hoàn tiền',
    'hoan tien',
    'refund',
    'cashback',
    'hoàn trả',
    'hoan tra',
  ];

  static const List<String> _incomeKeywords = [
    'lương',
    'luong',
    'thưởng',
    'thuong',
    'cổ tức',
    'co tuc',
    'thu nhập',
    'thu nhap',
    'salary',
    'bonus',
    'tiền lãi',
  ];

  static const List<String> _initialBalanceKeywords = [
    'số dư ban đầu',
    'so du ban dau',
    'số dư đầu kỳ',
    'so du dau ky',
    'khởi tạo số dư',
    'khoi tao so du',
    'điều chỉnh số dư',
    'dieu chinh so du',
    'cân bằng số dư',
    'can bang so du',
    'initial balance',
    'opening balance',
    'starting balance',
    'balance correction',
    'updated-total-balance',
  ];

  static const List<String> _transferKeywords = [
    'chuyển tiền',
    'chuyen tien',
    'chuyển khoản',
    'chuyen khoan',
    'chuyển ví',
    'chuyen vi',
    'chuyển nội bộ',
    'chuyen noi bo',
    'nạp ví',
    'nap vi',
    'rút ví',
    'rut vi',
    'transfer out',
    'transfer in',
    'transferred balance',
    'internal transfer',
  ];

  static const List<String> _strongOutgoingExpenseKeywords = [
    'chuyển tiền cho',
    'chuyen tien cho',
    'chuyển khoản cho',
    'chuyen khoan cho',
    'ck cho ',
    'gửi tiền cho',
    'gui tien cho',
    'chuyển tiền tới',
    'chuyen tien toi',
    'chuyển tiền đến',
    'chuyen tien den',
    'biếu ',
    'bieu ',
  ];

  static const List<String> _incomingTransferKeywords = [
    'nhận chuyển tiền',
    'nhan chuyen tien',
    'nhận chuyển khoản',
    'nhan chuyen khoan',
    'được chuyển',
    'duoc chuyen',
    'nhận tiền từ',
    'nhan tien tu',
  ];

  static const List<String> _ambiguousAccountPhrases = [
    'tài khoản thanh toán',
    'tai khoan thanh toan',
    'viettel money',
    'viettelpay',
  ];

  static String _norm(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool isInitialBalanceOrAdjustment(
    Transaction tx,
    TransactionCategory? cat,
  ) {
    if (tx.categoryFk == '0') return true;
    final combined = '${_norm(tx.name)} ${_norm(tx.note)} ${_norm(cat?.name ?? '')}';
    return _initialBalanceKeywords.any(combined.contains);
  }

  static bool _mentionsOtherUserWallet(
    String normalizedCombined,
    Iterable<String> otherWalletNames,
  ) {
    for (final rawName in otherWalletNames) {
      final normWallet = _norm(rawName);
      if (normWallet.length < 2) continue;
      final pattern = RegExp(
        r'(^|[^a-z0-9\u00C0-\u024F\u1E00-\u1EFF])' +
            RegExp.escape(normWallet) +
            r'($|[^a-z0-9\u00C0-\u024F\u1E00-\u1EFF])',
      );
      if (pattern.hasMatch(normalizedCombined)) return true;
    }
    return false;
  }

  static bool isTransferTransaction(
    Transaction tx,
    TransactionCategory? cat, {
    Iterable<String> otherWalletNames = const [],
    bool hasOppositeWalletPair = false,
  }) {
    final hasPaired =
        tx.pairedTransactionFk != null && tx.pairedTransactionFk!.isNotEmpty;
    if (V2AccountingEngine.classifyIsTransfer(
      pairedTransactionFk: hasPaired ? tx.pairedTransactionFk : null,
      budgetFksExclude: tx.budgetFksExclude,
    )) {
      return true;
    }
    final noteTrimmed = tx.note.trimLeft();
    if (noteTrimmed.startsWith('[Transfer Out]') ||
        noteTrimmed.startsWith('[Transfer In]')) {
      return true;
    }
    if (hasOppositeWalletPair) {
      return true;
    }
    final combined = '${_norm(tx.name)} ${_norm(tx.note)} ${_norm(cat?.name ?? '')}';
    return _transferKeywords.any(combined.contains) &&
        _mentionsOtherUserWallet(combined, otherWalletNames);
  }

  static bool _isPairedTransfer(Transaction tx) {
    final hasPaired =
        tx.pairedTransactionFk != null && tx.pairedTransactionFk!.isNotEmpty;
    return V2AccountingEngine.classifyIsTransfer(
      pairedTransactionFk: hasPaired ? tx.pairedTransactionFk : null,
      budgetFksExclude: tx.budgetFksExclude,
    );
  }

  static String _stripAmbiguousPhrases(String text) {
    var out = text;
    for (final phrase in _ambiguousAccountPhrases) {
      out = out.replaceAll(phrase, ' ');
    }
    return out;
  }

  static Future<AuditReport> auditTransactions(
    FinanceDatabase db,
    AllWallets allWallets, {
    int lookbackDays = 30,
    DateTime? now,
    Map<String, dynamic>? settings,
    Set<String>? dismissedFindingIds,
  }) async {
    final l = AiCopilotL10n.current;
    final currentNow = now ?? DateTime.now();
    final cutoff = currentNow.subtract(Duration(days: lookbackDays));
    Set<String> dismissed = dismissedFindingIds ?? const <String>{};
    if (dismissedFindingIds == null) {
      try {
        dismissed =
            await AiCopilotStorageRepository(db).listDismissedRawKeys('audit');
      } catch (_) {}
    }
    final wallets = await db.getAllWallets();
    final walletNameMap = {for (final w in wallets) w.walletPk: w.name};
    final cats = await db.getAllCategories(includeSubCategories: true);
    final catMap = {for (final c in cats) c.categoryPk: c};

    final allTxs = await db.select(db.transactions).get();
    final paidTxs = allTxs
        .where((t) =>
            t.paid &&
            t.amount != 0 &&
            !isInitialBalanceOrAdjustment(t, catMap[t.categoryFk]))
        .toList()
      ..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));

    final recent = paidTxs
        .where((t) =>
            !t.dateCreated.isBefore(cutoff) &&
            !t.dateCreated.isAfter(currentNow.add(const Duration(days: 1))))
        .toList();

    final findings = <AuditFinding>[];
    final validTxIds = <String>{};

    // Build historical statistics from ALL paid non-transfer transactions.
    final merchantCatCounts = <String, Map<String, int>>{};
    final catAmounts = <String, List<double>>{};
    final merchantByMonth = <String, Map<String, List<Transaction>>>{};

    for (final tx in paidTxs) {
      if (_isPairedTransfer(tx)) continue;
      final normName = _norm(tx.name);
      if (normName.isNotEmpty) {
        final counts =
            merchantCatCounts.putIfAbsent(normName, () => <String, int>{});
        counts[tx.categoryFk] = (counts[tx.categoryFk] ?? 0) + 1;

        if (tx.amount < 0) {
          final ym =
              '${tx.dateCreated.year}-${tx.dateCreated.month.toString().padLeft(2, '0')}';
          merchantByMonth
              .putIfAbsent(normName, () => <String, List<Transaction>>{})
              .putIfAbsent(ym, () => <Transaction>[])
              .add(tx);
        }
      }
      if (tx.amount < 0) {
        catAmounts
            .putIfAbsent(tx.categoryFk, () => <double>[])
            .add(tx.amount.abs());
      }
    }

    // 1. DUPLICATE detection
    final dupPairs = <String>{};
    for (var i = 0; i < recent.length; i++) {
      final a = recent[i];
      if (_isPairedTransfer(a)) continue;
      for (var j = i + 1; j < recent.length; j++) {
        final b = recent[j];
        if (_isPairedTransfer(b)) continue;
        if (a.walletFk != b.walletFk) continue;
        if ((a.amount - b.amount).abs() > 0.01) continue;
        final minsDiff = a.dateCreated.difference(b.dateCreated).inMinutes.abs();
        final sameDay = a.dateCreated.year == b.dateCreated.year &&
            a.dateCreated.month == b.dateCreated.month &&
            a.dateCreated.day == b.dateCreated.day;
        final normA = _norm(a.name);
        final normB = _norm(b.name);
        final sameName = normA.isNotEmpty && normA == normB;
        if (minsDiff <= 15 || (sameDay && sameName)) {
          final pairKey = '${a.transactionPk}|${b.transactionPk}';
          if (!dupPairs.add(pairKey)) continue;
          validTxIds
            ..add(a.transactionPk)
            ..add(b.transactionPk);
          findings.add(
            AuditFinding(
              findingId: 'dup_${a.transactionPk}_${b.transactionPk}',
              type: AiAuditAnomalyType.duplicate,
              severity: AiAuditSeverity.high,
              title: a.name.isNotEmpty
                  ? a.name
                  : l.t('Giao dịch trùng lặp', 'Duplicate transaction'),
              reason: minsDiff <= 15
                  ? l.t(
                      'Cùng ví, cùng số tiền, cách $minsDiff phút.',
                      'Same wallet and amount, $minsDiff min apart.',
                    )
                  : l.t(
                      'Cùng ví, cùng tên và số tiền trong ngày.',
                      'Same wallet, name, and amount on the same day.',
                    ),
              primaryTxPk: a.transactionPk,
              secondaryTxPk: b.transactionPk,
              amount: a.amount,
              walletName: walletNameMap[a.walletFk] ?? a.walletFk,
              occurredAt: a.dateCreated,
              proposal: AiFixProposal(
                proposalId: 'fix_dup_${a.transactionPk}',
                actionType: AiFixActionType.deleteDuplicate,
                title: l.t('Xóa bản ghi trùng', 'Delete duplicate'),
                description: l.t(
                  'Xóa giao dịch lặp lại lúc ${_hhmm(a.dateCreated)}',
                  'Delete repeated entry at ${_hhmm(a.dateCreated)}',
                ),
                primaryTxPk: a.transactionPk,
                walletPk: a.walletFk,
                confidence: minsDiff <= 15 ? 0.92 : 0.85,
              ),
            ),
          );
        }
      }
    }

    // 2. UNLINKED TRANSFER detection
    final transferPairs = <String>{};
    final unlinkedTransferTxPks = <String>{};
    for (var i = 0; i < recent.length; i++) {
      final a = recent[i];
      if (a.pairedTransactionFk != null && a.pairedTransactionFk!.isNotEmpty) {
        continue;
      }
      for (var j = i + 1; j < recent.length; j++) {
        final b = recent[j];
        if (b.pairedTransactionFk != null && b.pairedTransactionFk!.isNotEmpty) {
          continue;
        }
        if (a.walletFk == b.walletFk) continue;
        if ((a.amount > 0) == (b.amount > 0)) continue;
        if ((a.amount.abs() - b.amount.abs()).abs() > 0.01) continue;
        final hoursDiff = a.dateCreated.difference(b.dateCreated).inHours.abs();
        if (hoursDiff > 24) continue;
        final key = '${a.transactionPk}|${b.transactionPk}';
        if (!transferPairs.add(key)) continue;
        unlinkedTransferTxPks
          ..add(a.transactionPk)
          ..add(b.transactionPk);
        validTxIds
          ..add(a.transactionPk)
          ..add(b.transactionPk);
        findings.add(
          AuditFinding(
            findingId: 'tr_${a.transactionPk}_${b.transactionPk}',
            type: AiAuditAnomalyType.unlinkedTransfer,
            severity: AiAuditSeverity.medium,
            title: l.t('Chuyển ví chưa ghép', 'Unlinked wallet transfer'),
            reason: l.t(
              'Cùng số tiền trái dấu giữa hai ví trong $hoursDiff giờ.',
              'Opposite amounts across two wallets within $hoursDiff h.',
            ),
            primaryTxPk: a.transactionPk,
            secondaryTxPk: b.transactionPk,
            amount: a.amount.abs(),
            walletName: walletNameMap[a.walletFk] ?? a.walletFk,
            occurredAt: a.dateCreated,
            proposal: AiFixProposal(
              proposalId: 'fix_tr_${a.transactionPk}',
              actionType: AiFixActionType.linkTransfer,
              title: l.t('Ghép chuyển ví', 'Link transfer'),
              description: l.t(
                'Ghép hai dòng thành một lần chuyển ví.',
                'Link both entries as one wallet transfer.',
              ),
              primaryTxPk: a.transactionPk,
              secondaryTxPk: b.transactionPk,
              confidence: 0.90,
            ),
          ),
        );
      }
    }

    // 3, 4, 5. Per-transaction checks
    for (final tx in recent) {
      if (_isPairedTransfer(tx)) continue;
      final cat = catMap[tx.categoryFk];
      if (isInitialBalanceOrAdjustment(tx, cat)) continue;
      final normName = _norm(tx.name);
      final combinedLower = '${_norm(tx.name)} ${_norm(tx.note)}';
      final scrubbedForKeywords = _stripAmbiguousPhrases(combinedLower);
      final isRefund = _refundKeywords.any(combinedLower.contains);
      final hasExpenseKw = _expenseKeywords.any(scrubbedForKeywords.contains);
      final hasIncomeKw = _incomeKeywords.any(scrubbedForKeywords.contains);

      // 3. WRONG SIGN (skip only verified/paired transfers, transfers to own wallets, and initial balances)
      final otherWalletNames = wallets
          .where((w) => w.walletPk != tx.walletFk)
          .map((w) => w.name);
      final isTransfer = isTransferTransaction(
        tx,
        cat,
        otherWalletNames: otherWalletNames,
        hasOppositeWalletPair: unlinkedTransferTxPks.contains(tx.transactionPk),
      );
      final isIncomingTransfer =
          _incomingTransferKeywords.any(combinedLower.contains);
      final hasStrongOutgoingExpense =
          _strongOutgoingExpenseKeywords.any(scrubbedForKeywords.contains);
      final wrongPositiveExpense = !isTransfer &&
          tx.amount > 0 &&
          !isRefund &&
          !isIncomingTransfer &&
          !hasIncomeKw &&
          ((cat?.income != true && hasExpenseKw) || hasStrongOutgoingExpense);
      final wrongNegativeIncome = !isTransfer &&
          tx.amount < 0 &&
          (cat?.income == true || hasIncomeKw);
      if (wrongPositiveExpense || wrongNegativeIncome) {
        validTxIds.add(tx.transactionPk);
        findings.add(
          AuditFinding(
            findingId: 'sign_${tx.transactionPk}',
            type: AiAuditAnomalyType.wrongSign,
            severity: AiAuditSeverity.high,
            title: tx.name.isNotEmpty
                ? tx.name
                : (cat?.name ?? l.t('Sai dấu', 'Wrong sign')),
            reason: wrongPositiveExpense
                ? l.t(
                    'Giống khoản chi nhưng đang ghi là thu.',
                    'Looks like an expense recorded as income.',
                  )
                : l.t(
                    'Thuộc nhóm thu nhưng đang ghi là chi.',
                    'Income category recorded as an expense.',
                  ),
            primaryTxPk: tx.transactionPk,
            amount: tx.amount,
            walletName: walletNameMap[tx.walletFk] ?? tx.walletFk,
            occurredAt: tx.dateCreated,
            proposal: AiFixProposal(
              proposalId: 'fix_sign_${tx.transactionPk}',
              actionType: AiFixActionType.flipSign,
              title: wrongPositiveExpense
                  ? l.t('Đổi thành chi', 'Change to expense')
                  : l.t('Đổi thành thu', 'Change to income'),
              description: wrongPositiveExpense
                  ? l.t(
                      'Đổi từ khoản thu sang khoản chi.',
                      'Switch from income to expense.',
                    )
                  : l.t(
                      'Đổi từ khoản chi sang khoản thu.',
                      'Switch from expense to income.',
                    ),
              primaryTxPk: tx.transactionPk,
              walletPk: tx.walletFk,
              confidence: 0.88,
            ),
          ),
        );
      }

      // 4. CATEGORY MISMATCH
      if (normName.isNotEmpty) {
        final counts = merchantCatCounts[normName];
        if (counts != null) {
          final total = counts.values.fold<int>(0, (s, v) => s + v);
          if (total >= 3) {
            String? dominantCat;
            int dominantCount = 0;
            counts.forEach((cid, cnt) {
              if (cnt > dominantCount) {
                dominantCount = cnt;
                dominantCat = cid;
              }
            });
            if (dominantCat != null &&
                dominantCat != tx.categoryFk &&
                dominantCount / total >= 0.75) {
              validTxIds.add(tx.transactionPk);
              final newName = catMap[dominantCat!]?.name ?? dominantCat!;
              findings.add(
                AuditFinding(
                  findingId: 'cat_${tx.transactionPk}',
                  type: AiAuditAnomalyType.categoryMismatch,
                  severity: AiAuditSeverity.low,
                  title: tx.name,
                  reason: l.t(
                    'Thường gắn "$newName" ($dominantCount/$total lần trước).',
                    'Usually "$newName" ($dominantCount/$total times).',
                  ),
                  primaryTxPk: tx.transactionPk,
                  amount: tx.amount,
                  walletName: walletNameMap[tx.walletFk] ?? tx.walletFk,
                  occurredAt: tx.dateCreated,
                  proposal: AiFixProposal(
                    proposalId: 'fix_cat_${tx.transactionPk}',
                    actionType: AiFixActionType.updateCategory,
                    title: l.t('Đổi sang "$newName"', 'Change to "$newName"'),
                    description: l.t(
                      'Đồng bộ danh mục theo thói quen cũ.',
                      'Match your usual category.',
                    ),
                    primaryTxPk: tx.transactionPk,
                    targetCategoryPk: dominantCat,
                    confidence: dominantCount / total,
                  ),
                ),
              );
            }
          }
        }
      }

      // 5. AMOUNT OUTLIER (possible extra-zero typo)
      if (tx.amount < 0) {
        final history = catAmounts[tx.categoryFk];
        if (history != null && history.length >= 5) {
          final sorted = List<double>.from(history)..sort();
          final median = sorted[sorted.length ~/ 2];
          final absAmt = tx.amount.abs();
          if (median > 0 && absAmt >= median * 5.0) {
            final ratio = absAmt / median;
            final extraZero = ratio >= 8.5 && ratio <= 11.5;
            validTxIds.add(tx.transactionPk);
            findings.add(
              AuditFinding(
                findingId: 'out_${tx.transactionPk}',
                type: AiAuditAnomalyType.amountOutlier,
                severity: AiAuditSeverity.medium,
                title: tx.name.isNotEmpty
                    ? tx.name
                    : (cat?.name ?? l.t('Số tiền bất thường', 'Unusual amount')),
                reason: extraZero
                    ? l.t(
                        'Cao gấp ${ratio.toStringAsFixed(1)} lần bình thường, coi chừng thừa số 0.',
                        '${ratio.toStringAsFixed(1)}x higher than usual; check for an extra zero.',
                      )
                    : l.t(
                        'Cao gấp ${ratio.toStringAsFixed(1)} lần mức bình thường.',
                        '${ratio.toStringAsFixed(1)}x higher than your usual amount.',
                      ),
                primaryTxPk: tx.transactionPk,
                amount: tx.amount,
                walletName: walletNameMap[tx.walletFk] ?? tx.walletFk,
                occurredAt: tx.dateCreated,
              ),
            );
          }
        }
      }
    }

    // 6. ABNORMAL RECURRING (price hike >= 20% or double charge within 10 days)
    final currentYm =
        '${currentNow.year}-${currentNow.month.toString().padLeft(2, '0')}';
    final flaggedRecurring = <String>{};
    merchantByMonth.forEach((merchant, monthsMap) {
      if (monthsMap.length < 3) return; // need >= 2 prior months + current
      final currentList = monthsMap[currentYm];
      if (currentList == null || currentList.isEmpty) return;

      final priorMeans = <double>[];
      monthsMap.forEach((ym, txs) {
        if (ym == currentYm) return;
        final avg = txs.fold<double>(0, (s, t) => s + t.amount.abs()) / txs.length;
        priorMeans.add(avg);
      });
      if (priorMeans.length < 2) return;
      final baseline =
          priorMeans.fold<double>(0, (s, v) => s + v) / priorMeans.length;
      final sortedCurrent = List<Transaction>.from(currentList)
        ..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));
      final latest = sortedCurrent.first;

      if (baseline > 0 && latest.amount.abs() >= baseline * 1.2) {
        if (flaggedRecurring.add('hike_${latest.transactionPk}')) {
          final pct = ((latest.amount.abs() - baseline) / baseline) * 100.0;
          validTxIds.add(latest.transactionPk);
          findings.add(
            AuditFinding(
              findingId: 'rec_hike_${latest.transactionPk}',
              type: AiAuditAnomalyType.abnormalRecurring,
              severity: AiAuditSeverity.medium,
              title: l.t(
                '${latest.name} (tăng giá định kỳ)',
                '${latest.name} (recurring price hike)',
              ),
              reason: l.t(
                'Tăng ${pct.toStringAsFixed(0)}% so với mức trung bình trước đó.',
                'Up ${pct.toStringAsFixed(0)}% compared to prior average.',
              ),
              primaryTxPk: latest.transactionPk,
              amount: latest.amount,
              walletName: walletNameMap[latest.walletFk] ?? latest.walletFk,
              occurredAt: latest.dateCreated,
            ),
          );
        }
      }

      if (sortedCurrent.length >= 2) {
        final daysGap = sortedCurrent[0]
            .dateCreated
            .difference(sortedCurrent[1].dateCreated)
            .inDays
            .abs();
        if (daysGap <= 10 &&
            flaggedRecurring.add('dbl_${sortedCurrent[0].transactionPk}')) {
          validTxIds
            ..add(sortedCurrent[0].transactionPk)
            ..add(sortedCurrent[1].transactionPk);
          findings.add(
            AuditFinding(
              findingId: 'rec_dbl_${sortedCurrent[0].transactionPk}',
              type: AiAuditAnomalyType.abnormalRecurring,
              severity: AiAuditSeverity.high,
              title: l.t(
                '${sortedCurrent[0].name} (trừ lặp định kỳ)',
                '${sortedCurrent[0].name} (repeated charge)',
              ),
              reason: l.t(
                'Xuất hiện 2 lần chỉ cách nhau ${math.max(1, daysGap)} ngày.',
                'Charged twice within ${math.max(1, daysGap)} days.',
              ),
              primaryTxPk: sortedCurrent[0].transactionPk,
              secondaryTxPk: sortedCurrent[1].transactionPk,
              amount: sortedCurrent[0].amount,
              walletName: walletNameMap[sortedCurrent[0].walletFk] ??
                  sortedCurrent[0].walletFk,
              occurredAt: sortedCurrent[0].dateCreated,
            ),
          );
        }
      }
    });

    findings.sort((a, b) {
      final sev = a.severity.index.compareTo(b.severity.index);
      if (sev != 0) return sev;
      return b.occurredAt.compareTo(a.occurredAt);
    });

    final activeFindings = dismissed.isEmpty
        ? findings
        : findings
            .where((f) => !dismissed.contains(f.findingId))
            .toList(growable: false);

    return AuditReport(
      lookbackDays: lookbackDays,
      scannedCount: recent.length,
      findings: activeFindings,
      validTxIds: validTxIds,
    );
  }

  static String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

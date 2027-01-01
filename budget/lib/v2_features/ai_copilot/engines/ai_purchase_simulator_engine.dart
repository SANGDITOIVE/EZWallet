import 'dart:math' as math;

import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:flutter/foundation.dart';

enum PurchaseVerdict {
  safe,
  caution,
  risky,
}

@immutable
class PurchaseSimulationResult {
  final String itemName;
  final double listPrice;
  final double totalCost;
  final bool isInstallment;
  final int installmentMonths;
  final double installmentFeePercent;
  final double monthlyPayment;
  final double liquidCashBalance;
  final double upcomingBills30d;
  final double cashAfterPurchaseAndBills;
  final double monthlyBudgetLimit;
  final double budgetUsedPctBefore;
  final double budgetUsedPctAfter;
  final double safeDailyBefore;
  final double safeDailyAfter;
  final double avgMonthlySurplus;
  final int estimatedGoalDelayDays;
  final PurchaseVerdict verdict;
  final List<String> reasons;

  const PurchaseSimulationResult({
    required this.itemName,
    required this.listPrice,
    required this.totalCost,
    required this.isInstallment,
    required this.installmentMonths,
    required this.installmentFeePercent,
    required this.monthlyPayment,
    required this.liquidCashBalance,
    required this.upcomingBills30d,
    required this.cashAfterPurchaseAndBills,
    required this.monthlyBudgetLimit,
    required this.budgetUsedPctBefore,
    required this.budgetUsedPctAfter,
    required this.safeDailyBefore,
    required this.safeDailyAfter,
    required this.avgMonthlySurplus,
    required this.estimatedGoalDelayDays,
    required this.verdict,
    required this.reasons,
  });

  Map<String, dynamic> toCompactJson() => {
        'item': itemName,
        'listPrice': _r(listPrice),
        'totalCost': _r(totalCost),
        'isInstallment': isInstallment,
        'months': installmentMonths,
        'feePct': installmentFeePercent,
        'monthlyPay': _r(monthlyPayment),
        'liquidCash': _r(liquidCashBalance),
        'bills30d': _r(upcomingBills30d),
        'cashLeftAfter': _r(cashAfterPurchaseAndBills),
        'budgetPctBefore': _r(budgetUsedPctBefore),
        'budgetPctAfter': _r(budgetUsedPctAfter),
        'dailyBefore': _r(safeDailyBefore),
        'dailyAfter': _r(safeDailyAfter),
        'avgMonthlySurplus': _r(avgMonthlySurplus),
        'goalDelayDays': estimatedGoalDelayDays,
        'verdict': verdict.name,
      };

  static double _r(double v) => (v * 100).roundToDouble() / 100.0;
}

/// Deterministic 0-token "Có nên mua món X không?" affordability simulator.
class AiPurchaseSimulatorEngine {
  const AiPurchaseSimulatorEngine._();

  static Future<PurchaseSimulationResult> simulatePurchase(
    FinanceDatabase db,
    AllWallets allWallets, {
    required String itemName,
    required double price,
    bool isInstallment = false,
    int installmentMonths = 1,
    double installmentFeePercent = 0,
    String? walletPk,
    required AiFinancialProfile profile,
    Map<String, dynamic>? settings,
    DateTime? now,
  }) async {
    final resolvedSettings = settings ?? _safeSettings();
    final currentNow = now ?? DateTime.now();
    final months = isInstallment ? math.max(2, installmentMonths) : 1;
    final totalCost =
        isInstallment ? price * (1.0 + installmentFeePercent / 100.0) : price;
    final monthlyPay = totalCost / months;

    double ratioFor(String wPk) {
      if (allWallets.list.isEmpty) return 1.0;
      try {
        return amountRatioToPrimaryCurrencyGivenPk(
          allWallets,
          wPk,
          appStateSettingsPassed: resolvedSettings,
        );
      } catch (_) {
        return 1.0;
      }
    }

    // Exclude securities wallets from liquid cash.
    final stockConfigs = await db.getActiveSecuritiesConfigs();
    final securitiesWalletPks = stockConfigs.map((c) => c.walletPk).toSet();

    final allTxs = await db.select(db.transactions).get();
    final monthStart = DateTime(currentNow.year, currentNow.month, 1);
    final monthEnd =
        DateTime(currentNow.year, currentNow.month + 1, 0, 23, 59, 59, 999);
    final threeMonthsAgo =
        DateTime(currentNow.year, currentNow.month - 3, 1);
    final billsHorizon = currentNow.add(const Duration(days: 30));

    double liquidCash = 0;
    double bills30d = 0;
    double monthSpent = 0;
    double inc3m = 0;
    double exp3m = 0;

    for (final tx in allTxs) {
      final ratio = ratioFor(tx.walletFk);
      final converted = tx.amount * ratio;

      if (tx.paid) {
        final includeCash = walletPk != null && walletPk.isNotEmpty
            ? tx.walletFk == walletPk
            : !securitiesWalletPks.contains(tx.walletFk);
        if (includeCash) {
          liquidCash += converted;
        }
        if (tx.categoryFk != '0') {
          if (!tx.dateCreated.isBefore(monthStart) &&
              !tx.dateCreated.isAfter(monthEnd) &&
              converted < 0) {
            monthSpent += converted.abs();
          }
          if (!tx.dateCreated.isBefore(threeMonthsAgo) &&
              tx.dateCreated.isBefore(monthStart)) {
            if (converted > 0) {
              inc3m += converted;
            } else if (converted < 0) {
              exp3m += converted.abs();
            }
          }
        }
      } else if (!tx.skipPaid &&
          tx.amount < 0 &&
          !tx.dateCreated.isAfter(billsHorizon)) {
        bills30d += converted.abs();
      }
    }

    final avgMonthlySurplus = (inc3m - exp3m) / 3.0;
    final cashImpactNow = isInstallment ? monthlyPay : totalCost;
    final cashAfter = liquidCash - bills30d - cashImpactNow;

    // Resolve monthly budget limit or profile cap.
    final budgets = (await db.getAllBudgets())
        .where((b) => !b.archived)
        .toList(growable: false);
    double budgetLimit = profile.monthlySpendingCap;
    for (final b in budgets) {
      final range = getBudgetDate(b, currentNow);
      final inRange =
          !currentNow.isBefore(range.start) && !currentNow.isAfter(range.end);
      if (inRange) {
        budgetLimit = budgetAmountToPrimaryCurrency(allWallets, b);
        if (b.pinned) break;
      }
    }

    final daysLeft = math.max(1, monthEnd.day - currentNow.day + 1);
    final budgetPctBefore =
        budgetLimit > 0 ? (monthSpent / budgetLimit) * 100.0 : 0.0;
    final budgetPctAfter = budgetLimit > 0
        ? ((monthSpent + cashImpactNow) / budgetLimit) * 100.0
        : 0.0;
    final safeDailyBefore =
        budgetLimit > 0 ? math.max(0.0, (budgetLimit - monthSpent) / daysLeft) : 0.0;
    final safeDailyAfter = budgetLimit > 0
        ? math.max(0.0, (budgetLimit - monthSpent - cashImpactNow) / daysLeft)
        : 0.0;

    final dailySurplus =
        avgMonthlySurplus > 0 ? avgMonthlySurplus / 30.0 : 0.0;
    final delayDays = (dailySurplus > 0 && totalCost > 0)
        ? (totalCost / dailySurplus).round()
        : 0;

    final l = AiCopilotL10n.current;
    // Deterministic verdict rules
    final reasons = <String>[];
    var score = 0;

    if (cashAfter < 0) {
      score += 3;
      reasons.add(
        l.t(
          'Tiền mặt sau hóa đơn 30 ngày sẽ bị âm.',
          'Cash after 30-day bills would go negative.',
        ),
      );
    } else if (cashAfter < bills30d * 0.5) {
      score += 1;
      reasons.add(
        l.t(
          'Dự phòng tiền mặt sau khi mua khá mỏng.',
          'Cash cushion after purchase would be thin.',
        ),
      );
    }

    if (budgetLimit > 0 && budgetPctAfter > 100) {
      score += 2;
      reasons.add(
        l.t(
          'Sẽ làm vượt ngân sách tháng (${budgetPctAfter.toStringAsFixed(0)}%).',
          'Would exceed monthly budget (${budgetPctAfter.toStringAsFixed(0)}%).',
        ),
      );
    } else if (budgetLimit > 0 && budgetPctAfter >= 85) {
      score += 1;
      reasons.add(
        l.t(
          'Sát trần ngân sách tháng (${budgetPctAfter.toStringAsFixed(0)}%).',
          'Close to monthly budget limit (${budgetPctAfter.toStringAsFixed(0)}%).',
        ),
      );
    }

    if (isInstallment && avgMonthlySurplus > 0) {
      final ratio = monthlyPay / avgMonthlySurplus;
      if (ratio > 0.5) {
        score += 2;
        reasons.add(
          l.t(
            'Khoản trả góp chiếm ${(ratio * 100).toStringAsFixed(0)}% thặng dư tháng.',
            'Installment takes ${(ratio * 100).toStringAsFixed(0)}% of monthly surplus.',
          ),
        );
      } else if (ratio > 0.3) {
        score += 1;
        reasons.add(
          l.t(
            'Khoản trả góp chiếm ${(ratio * 100).toStringAsFixed(0)}% thặng dư tháng.',
            'Installment takes ${(ratio * 100).toStringAsFixed(0)}% of monthly surplus.',
          ),
        );
      }
    } else if (isInstallment && avgMonthlySurplus <= 0) {
      score += 2;
      reasons.add(
        l.t(
          'Dòng tiền 3 tháng gần đây chưa có thặng dư để gánh trả góp.',
          'No positive surplus in the past 3 months to cover installments.',
        ),
      );
    }

    if (isInstallment && installmentFeePercent >= 6) {
      score += 1;
      reasons.add(
        l.t(
          'Phí chuyển đổi trả góp cao (${installmentFeePercent.toStringAsFixed(1)}%).',
          'High installment conversion fee (${installmentFeePercent.toStringAsFixed(1)}%).',
        ),
      );
    }

    final PurchaseVerdict verdict;
    if (score >= 3) {
      verdict = PurchaseVerdict.risky;
    } else if (score >= 1) {
      verdict = PurchaseVerdict.caution;
    } else {
      verdict = PurchaseVerdict.safe;
      reasons.add(
        l.t(
          'Nằm trong ngưỡng an toàn của tiền mặt và ngân sách hiện tại.',
          'Within safe limits of your cash and monthly budget.',
        ),
      );
    }

    return PurchaseSimulationResult(
      itemName: itemName.trim().isEmpty
          ? l.t('Món đồ dự kiến', 'Planned item')
          : itemName.trim(),
      listPrice: price,
      totalCost: totalCost,
      isInstallment: isInstallment,
      installmentMonths: months,
      installmentFeePercent: installmentFeePercent,
      monthlyPayment: monthlyPay,
      liquidCashBalance: liquidCash,
      upcomingBills30d: bills30d,
      cashAfterPurchaseAndBills: cashAfter,
      monthlyBudgetLimit: budgetLimit,
      budgetUsedPctBefore: budgetPctBefore,
      budgetUsedPctAfter: budgetPctAfter,
      safeDailyBefore: safeDailyBefore,
      safeDailyAfter: safeDailyAfter,
      avgMonthlySurplus: avgMonthlySurplus,
      estimatedGoalDelayDays: delayDays,
      verdict: verdict,
      reasons: reasons,
    );
  }

  static Map<String, dynamic> _safeSettings() {
    try {
      return appStateSettings;
    } catch (_) {
      return const <String, dynamic>{};
    }
  }
}

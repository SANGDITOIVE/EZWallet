import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/tax/tax_tag_repository.dart';
import 'package:drift/drift.dart' show OrderingTerm;

const int kMaxPluginTransactionsQueryLimit = 200;
const int kMaxPluginLedgerResponseBytes = 120 * 1024; // 120 KB under 128 KB bridge cap

/// Strictly read-only ledger gateway for Phase 2 sandboxed plugins.
/// Exposes zero insert/update/delete operations.
class PluginLedgerReadService {
  final FinanceDatabase db;

  const PluginLedgerReadService(this.db);

  bool _isCountablePaid(Transaction tx) => tx.paid && !tx.skipPaid;

  bool _isTransferPair(Transaction tx) =>
      tx.pairedTransactionFk != null && tx.pairedTransactionFk!.isNotEmpty;

  int _toMinor(double amount) => amount.round();

  Future<Map<String, int>> _computeWalletBalances() async {
    final txs = await db.select(db.transactions).get();
    final Map<String, int> balances = {};
    for (final tx in txs) {
      if (!_isCountablePaid(tx)) continue;
      balances[tx.walletFk] = (balances[tx.walletFk] ?? 0) + _toMinor(tx.amount);
    }
    return balances;
  }

  Future<Map<String, dynamic>> getSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final now = DateTime.now();
    final effectiveFrom = from ?? DateTime(now.year, now.month, 1);
    final effectiveTo = to ?? DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);

    final wallets = await db.getAllWallets();
    final categories = await db.getAllCategories();
    final budgets = await db.getAllBudgets();
    final objectives = await db.getAllObjectivesWithoutType();
    final txs = await db.select(db.transactions).get();

    final Map<String, String> categoryNames = {
      for (final c in categories) c.categoryPk: c.name,
    };

    final Map<String, int> walletBalances = {};
    int incomeMinor = 0;
    int expenseMinor = 0;
    int txCount = 0;
    int subscriptionCount = 0;
    final Map<String, int> expenseByCategory = {};

    for (final tx in txs) {
      if (tx.type == TransactionSpecialType.subscription ||
          tx.type == TransactionSpecialType.repetitive ||
          tx.type == TransactionSpecialType.upcoming) {
        subscriptionCount++;
      }

      if (!_isCountablePaid(tx)) continue;
      final amtMinor = _toMinor(tx.amount);
      walletBalances[tx.walletFk] = (walletBalances[tx.walletFk] ?? 0) + amtMinor;

      if (tx.dateCreated.isBefore(effectiveFrom) ||
          tx.dateCreated.isAfter(effectiveTo)) {
        continue;
      }
      if (_isTransferPair(tx)) continue;

      txCount++;
      if (tx.income) {
        incomeMinor += amtMinor.abs();
      } else {
        final exp = amtMinor.abs();
        expenseMinor += exp;
        expenseByCategory[tx.categoryFk] =
            (expenseByCategory[tx.categoryFk] ?? 0) + exp;
      }
    }

    int totalBalanceMinor = 0;
    final walletList = wallets.map((w) {
      final bal = walletBalances[w.walletPk] ?? 0;
      totalBalanceMinor += bal;
      return {
        'walletPk': w.walletPk,
        'name': w.name,
        'currency': w.currency ?? '',
        'balanceMinor': bal,
      };
    }).toList(growable: false);

    final topCatEntries = expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topExpenseCategories = topCatEntries.take(8).map((e) {
      final double sharePct =
          expenseMinor > 0 ? (e.value * 100.0 / expenseMinor) : 0.0;
      return {
        'categoryPk': e.key,
        'name': categoryNames[e.key] ?? e.key,
        'expenseMinor': e.value,
        'sharePct': double.parse(sharePct.toStringAsFixed(2)),
      };
    }).toList(growable: false);

    final activeBudgetCount = budgets.where((b) => !b.archived).length;
    final goalCount =
        objectives.where((o) => o.type == ObjectiveType.goal && !o.archived).length;
    final loanCount =
        objectives.where((o) => o.type == ObjectiveType.loan && !o.archived).length;

    return {
      'period': {
        'from': effectiveFrom.toIso8601String(),
        'to': effectiveTo.toIso8601String(),
      },
      'totals': {
        'incomeMinor': incomeMinor,
        'expenseMinor': expenseMinor,
        'netMinor': incomeMinor - expenseMinor,
        'transactionCount': txCount,
      },
      'walletCount': wallets.length,
      'totalBalanceMinor': totalBalanceMinor,
      'wallets': walletList,
      'topExpenseCategories': topExpenseCategories,
      'activeBudgetCount': activeBudgetCount,
      'goalCount': goalCount,
      'loanCount': loanCount,
      'subscriptionCount': subscriptionCount,
    };
  }

  Future<Map<String, dynamic>> listWallets() async {
    final wallets = await db.getAllWallets();
    final balances = await _computeWalletBalances();
    return {
      'wallets': wallets
          .map(
            (w) => {
              'walletPk': w.walletPk,
              'name': w.name,
              'currency': w.currency ?? '',
              'decimals': w.decimals,
              'balanceMinor': balances[w.walletPk] ?? 0,
            },
          )
          .toList(growable: false),
    };
  }

  Future<Map<String, dynamic>> listCategories() async {
    final categories = await db.getAllCategories();
    return {
      'categories': categories
          .map(
            (c) => {
              'categoryPk': c.categoryPk,
              'name': c.name,
              'income': c.income,
              'mainCategoryPk': c.mainCategoryPk,
              'iconName': c.iconName,
            },
          )
          .toList(growable: false),
    };
  }

  Future<Map<String, dynamic>> listBudgets() async {
    final budgets = await db.getAllBudgets();
    final txs = await db.select(db.transactions).get();

    final list = budgets.map((b) {
      final walletFilter = b.walletFks ?? const <String>[];
      final catInclude = b.categoryFks ?? const <String>[];
      final catExclude = b.categoryFksExclude ?? const <String>[];
      final limitMinor = _toMinor(b.amount).abs();

      int spentMinor = 0;
      for (final tx in txs) {
        if (!_isCountablePaid(tx) || _isTransferPair(tx)) continue;
        if (tx.dateCreated.isBefore(b.startDate) ||
            tx.dateCreated.isAfter(b.endDate)) {
          continue;
        }
        if (tx.income != b.income) continue;
        if (walletFilter.isNotEmpty && !walletFilter.contains(tx.walletFk)) {
          continue;
        }
        if (catInclude.isNotEmpty && !catInclude.contains(tx.categoryFk)) {
          continue;
        }
        if (catExclude.contains(tx.categoryFk)) {
          continue;
        }
        if (tx.budgetFksExclude != null &&
            tx.budgetFksExclude!.contains(b.budgetPk)) {
          continue;
        }
        spentMinor += _toMinor(tx.amount).abs();
      }

      return {
        'budgetPk': b.budgetPk,
        'name': b.name,
        'limitMinor': limitMinor,
        'spentMinor': spentMinor,
        'remainingMinor': limitMinor - spentMinor,
        'startDate': b.startDate.toIso8601String(),
        'endDate': b.endDate.toIso8601String(),
        'reoccurrence': b.reoccurrence?.name,
        'income': b.income,
        'archived': b.archived,
        'categoryFks': catInclude,
        'walletFks': walletFilter,
      };
    }).toList(growable: false);

    return {'budgets': list};
  }

  Future<Map<String, dynamic>> listGoals() async {
    final objectives = await db.getAllObjectivesWithoutType();
    final txs = await db.select(db.transactions).get();

    final Map<String, int> totalsByObj = {};
    for (final tx in txs) {
      if (!_isCountablePaid(tx) || tx.objectiveFk == null) continue;
      totalsByObj[tx.objectiveFk!] =
          (totalsByObj[tx.objectiveFk!] ?? 0) + _toMinor(tx.amount).abs();
    }

    final goals = objectives
        .where((o) => o.type == ObjectiveType.goal)
        .map((o) {
          final targetMinor = _toMinor(o.amount).abs();
          final currentMinor = totalsByObj[o.objectivePk] ?? 0;
          final double progressPct =
              targetMinor > 0 ? (currentMinor * 100.0 / targetMinor) : 0.0;
          return {
            'objectivePk': o.objectivePk,
            'name': o.name,
            'targetMinor': targetMinor,
            'currentMinor': currentMinor,
            'progressPct': double.parse(progressPct.toStringAsFixed(2)),
            'income': o.income,
            'archived': o.archived,
            'dateCreated': o.dateCreated.toIso8601String(),
            'endDate': o.endDate?.toIso8601String(),
          };
        })
        .toList(growable: false);

    return {'goals': goals};
  }

  Future<Map<String, dynamic>> listLoans() async {
    final objectives = await db.getAllObjectivesWithoutType();
    final txs = await db.select(db.transactions).get();

    final Map<String, int> paidByObj = {};
    final List<Map<String, dynamic>> standaloneItems = [];
    int creditTotalMinor = 0;
    int debtTotalMinor = 0;

    for (final tx in txs) {
      final objId = tx.objectiveLoanFk ?? tx.objectiveFk;
      if (objId != null && _isCountablePaid(tx)) {
        paidByObj[objId] = (paidByObj[objId] ?? 0) + _toMinor(tx.amount).abs();
      }
      final isCreditOrDebt = tx.type == TransactionSpecialType.credit ||
          tx.type == TransactionSpecialType.debt;
      if (isCreditOrDebt && objId == null) {
        final amtMinor = _toMinor(tx.amount).abs();
        if (tx.paid) {
          if (tx.type == TransactionSpecialType.credit) {
            creditTotalMinor += amtMinor;
          } else {
            debtTotalMinor += amtMinor;
          }
        }
        standaloneItems.add({
          'transactionPk': tx.transactionPk,
          'name': tx.name,
          'amountMinor': amtMinor,
          'specialType': tx.type?.name,
          'income': tx.income,
          'paid': tx.paid,
          'dateCreated': tx.dateCreated.toIso8601String(),
          'walletFk': tx.walletFk,
          'note': tx.note,
        });
      }
    }

    final loanObjectives = objectives
        .where((o) => o.type == ObjectiveType.loan)
        .map((o) {
          final targetMinor = _toMinor(o.amount).abs();
          final currentMinor = paidByObj[o.objectivePk] ?? 0;
          final remainingMinor = (targetMinor - currentMinor).clamp(0, targetMinor);
          if (!o.archived) {
            if (o.income) {
              creditTotalMinor += remainingMinor;
            } else {
              debtTotalMinor += remainingMinor;
            }
          }
          return {
            'objectivePk': o.objectivePk,
            'name': o.name,
            'targetMinor': targetMinor,
            'currentMinor': currentMinor,
            'remainingMinor': remainingMinor,
            'isCredit': o.income,
            'archived': o.archived,
            'dateCreated': o.dateCreated.toIso8601String(),
            'endDate': o.endDate?.toIso8601String(),
          };
        })
        .toList(growable: false);

    return {
      'loanObjectives': loanObjectives,
      'standaloneItems': standaloneItems,
      'creditTotalMinor': creditTotalMinor,
      'debtTotalMinor': debtTotalMinor,
      'netMinor': creditTotalMinor - debtTotalMinor,
    };
  }

  Future<Map<String, dynamic>> listSubscriptions() async {
    final txs = await (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();

    final subs = txs
        .where((tx) =>
            tx.type == TransactionSpecialType.subscription ||
            tx.type == TransactionSpecialType.repetitive ||
            tx.type == TransactionSpecialType.upcoming)
        .map(
          (tx) => {
            'transactionPk': tx.transactionPk,
            'name': tx.name,
            'amountMinor': _toMinor(tx.amount).abs(),
            'income': tx.income,
            'specialType': tx.type?.name,
            'periodLength': tx.periodLength,
            'reoccurrence': tx.reoccurrence?.name,
            'dateCreated': tx.dateCreated.toIso8601String(),
            'paid': tx.paid,
            'walletFk': tx.walletFk,
            'categoryFk': tx.categoryFk,
          },
        )
        .toList(growable: false);

    return {'subscriptions': subs};
  }

  Future<Map<String, dynamic>> queryTransactions({
    DateTime? from,
    DateTime? to,
    String? walletId,
    String? categoryId,
    String? direction,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final clampedLimit = limit.clamp(1, kMaxPluginTransactionsQueryLimit);
    final safeOffset = offset < 0 ? 0 : offset;
    final normDirection = direction?.trim().toLowerCase();
    final normSearch = search?.trim().toLowerCase();

    final wallets = await db.getAllWallets();
    final categories = await db.getAllCategories();
    final walletNames = {for (final w in wallets) w.walletPk: w.name};
    final categoryNames = {for (final c in categories) c.categoryPk: c.name};

    final allRows = await (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.dateCreated)]))
        .get();

    final filtered = allRows.where((tx) {
      if (from != null && tx.dateCreated.isBefore(from)) return false;
      if (to != null && tx.dateCreated.isAfter(to)) return false;
      if (walletId != null && walletId.isNotEmpty && tx.walletFk != walletId) {
        return false;
      }
      if (categoryId != null &&
          categoryId.isNotEmpty &&
          tx.categoryFk != categoryId) {
        return false;
      }
      if (normDirection == 'income' && !tx.income) return false;
      if (normDirection == 'expense' && tx.income) return false;
      if (normSearch != null && normSearch.isNotEmpty) {
        final inName = tx.name.toLowerCase().contains(normSearch);
        final inNote = tx.note.toLowerCase().contains(normSearch);
        if (!inName && !inNote) return false;
      }
      return true;
    }).toList(growable: false);

    final totalCount = filtered.length;
    final slice = filtered.skip(safeOffset).take(clampedLimit).toList();
    final taxTags = await TaxTagRepository(db).listAllTags();

    final items = slice
        .map(
          (tx) => {
            'transactionPk': tx.transactionPk,
            'name': tx.name,
            'amountMinor': _toMinor(tx.amount),
            'direction': tx.income ? 'income' : 'expense',
            'walletId': tx.walletFk,
            'walletName': walletNames[tx.walletFk] ?? tx.walletFk,
            'categoryId': tx.categoryFk,
            'categoryName': categoryNames[tx.categoryFk] ?? tx.categoryFk,
            'dateCreated': tx.dateCreated.toIso8601String(),
            'note': tx.note,
            'paid': tx.paid,
            'specialType': tx.type?.name,
            'objectiveId': tx.objectiveFk ?? tx.objectiveLoanFk,
            'isTransfer': _isTransferPair(tx),
            'taxTag': taxTags[tx.transactionPk]?.wireValue,
          },
        )
        .toList(growable: true);

    bool truncated = false;
    bool hasMore = (safeOffset + items.length) < totalCount;

    Map<String, dynamic> buildPayload() => {
          'items': items,
          'totalCount': totalCount,
          'limit': clampedLimit,
          'offset': safeOffset,
          'hasMore': hasMore,
          'truncated': truncated,
        };

    while (items.isNotEmpty &&
        utf8.encode(jsonEncode(buildPayload())).length >
            kMaxPluginLedgerResponseBytes) {
      items.removeLast();
      truncated = true;
      hasMore = true;
    }

    return buildPayload();
  }

  Future<Map<String, dynamic>> getTaxSummary({
    int? year,
    int? quarter,
  }) async {
    final summary = await TaxTagRepository(db).summarizeByPeriod(
      year: year,
      quarter: quarter,
    );
    return summary.toJson();
  }
}

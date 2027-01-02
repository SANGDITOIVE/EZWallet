import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:flutter/foundation.dart';

/// Reserved core storage namespace synced automatically via `plugin_storage`
/// in Google Drive Delta Sync and full `.sqlite` Backup/Restore.
const String kTaxCoreStorageId = 'ezwallet-core-tax';

enum TaxTagKind {
  taxDeductible('tax_deductible', 'Khấu trừ thuế', 'Tax Deductible'),
  companyReimbursable(
    'company_reimbursable',
    'Hoàn tiền công ty',
    'Reimbursable',
  ),
  businessExpense(
    'business_expense',
    'Chi phí KD / Freelance',
    'Business / Freelance',
  );

  const TaxTagKind(this.wireValue, this.labelVi, this.labelEn);
  final String wireValue;
  final String labelVi;
  final String labelEn;

  String label({required bool isVi}) => isVi ? labelVi : labelEn;

  static TaxTagKind? fromWire(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    for (final k in TaxTagKind.values) {
      if (k.wireValue == clean) return k;
    }
    return null;
  }
}

@immutable
class TaxTaggedItem {
  final String transactionPk;
  final String title;
  final double amount;
  final DateTime date;
  final String categoryName;
  final TaxTagKind tag;

  const TaxTaggedItem({
    required this.transactionPk,
    required this.title,
    required this.amount,
    required this.date,
    required this.categoryName,
    required this.tag,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'transactionPk': transactionPk,
        'title': title,
        'amount': amount.round(),
        'date':
            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'categoryName': categoryName,
        'tag': tag.wireValue,
        'tagLabel': tag.labelVi,
      };
}

@immutable
class TaxDeductionSummary {
  final int year;
  final int? quarter;
  final int totalDeductibleVnd;
  final int totalReimbursableVnd;
  final int totalBusinessVnd;
  final int estimatedPitSavingsVnd;
  final List<TaxTaggedItem> items;

  const TaxDeductionSummary({
    required this.year,
    this.quarter,
    required this.totalDeductibleVnd,
    required this.totalReimbursableVnd,
    required this.totalBusinessVnd,
    required this.estimatedPitSavingsVnd,
    required this.items,
  });

  int get grandTotalVnd =>
      totalDeductibleVnd + totalReimbursableVnd + totalBusinessVnd;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'year': year,
        'quarter': quarter,
        'totalDeductible': totalDeductibleVnd,
        'totalReimbursable': totalReimbursableVnd,
        'totalBusiness': totalBusinessVnd,
        'grandTotal': grandTotalVnd,
        'estimatedPitSavings': estimatedPitSavingsVnd,
        'count': items.length,
        'items': items.take(100).map((e) => e.toJson()).toList(growable: false),
      };

  String toCsv() {
    final buf = StringBuffer('Date,Title,Category,Tag,AmountVND\n');
    for (final it in items) {
      final d =
          '${it.date.year}-${it.date.month.toString().padLeft(2, '0')}-${it.date.day.toString().padLeft(2, '0')}';
      final safeTitle = '"${it.title.replaceAll('"', '""')}"';
      final safeCat = '"${it.categoryName.replaceAll('"', '""')}"';
      buf.writeln('$d,$safeTitle,$safeCat,${it.tag.wireValue},${it.amount.round()}');
    }
    return buf.toString();
  }
}

/// Synced Tax & Deduction tagging repository backed by `plugin_storage`
/// (`ezwallet-core-tax` / `tx:<transactionPk>`).
class TaxTagRepository {
  static const String _prefix = 'tx:';

  final FinanceDatabase db;

  TaxTagRepository(this.db);

  Future<TaxTagKind?> getTag(String transactionPk) async {
    final pk = transactionPk.trim();
    if (pk.isEmpty) return null;
    final raw = await db.getPluginStorageValue(kTaxCoreStorageId, '$_prefix$pk');
    return TaxTagKind.fromWire(raw);
  }

  Future<void> setTag(String transactionPk, TaxTagKind? tag) async {
    final pk = transactionPk.trim();
    if (pk.isEmpty) return;
    if (tag == null) {
      await db.removePluginStorageKey(kTaxCoreStorageId, '$_prefix$pk');
    } else {
      await db.setPluginStorageValueAtomic(
        kTaxCoreStorageId,
        '$_prefix$pk',
        tag.wireValue,
      );
    }
  }

  Future<Map<String, TaxTagKind>> listAllTags() async {
    final entries =
        await db.listPluginStorageEntriesByPrefix(kTaxCoreStorageId, _prefix);
    final map = <String, TaxTagKind>{};
    for (final entry in entries) {
      final pk = entry.storageKey.substring(_prefix.length);
      final tag = TaxTagKind.fromWire(entry.valueJson);
      if (pk.isNotEmpty && tag != null) {
        map[pk] = tag;
      }
    }
    return map;
  }

  Future<TaxDeductionSummary> summarizeByPeriod({
    int? year,
    int? quarter,
    double estimatedPitRate = 0.10,
  }) async {
    final targetYear = year ?? DateTime.now().year;
    final tags = await listAllTags();
    if (tags.isEmpty) {
      return TaxDeductionSummary(
        year: targetYear,
        quarter: quarter,
        totalDeductibleVnd: 0,
        totalReimbursableVnd: 0,
        totalBusinessVnd: 0,
        estimatedPitSavingsVnd: 0,
        items: const [],
      );
    }

    final txs = await db.select(db.transactions).get();
    final cats = await db.getAllCategories();
    final catNames = {for (final c in cats) c.categoryPk: c.name};

    int deductible = 0;
    int reimbursable = 0;
    int business = 0;
    final items = <TaxTaggedItem>[];

    for (final tx in txs) {
      final tag = tags[tx.transactionPk];
      if (tag == null) continue;
      if (tx.dateCreated.year != targetYear) continue;
      if (quarter != null && quarter >= 1 && quarter <= 4) {
        final q = ((tx.dateCreated.month - 1) ~/ 3) + 1;
        if (q != quarter) continue;
      }
      final int amt = tx.amount.abs().round();
      switch (tag) {
        case TaxTagKind.taxDeductible:
          deductible += amt;
          break;
        case TaxTagKind.companyReimbursable:
          reimbursable += amt;
          break;
        case TaxTagKind.businessExpense:
          business += amt;
          break;
      }
      items.add(
        TaxTaggedItem(
          transactionPk: tx.transactionPk,
          title: tx.name.trim().isNotEmpty ? tx.name.trim() : '(Không tên)',
          amount: tx.amount.abs(),
          date: tx.dateCreated,
          categoryName: catNames[tx.categoryFk] ?? '',
          tag: tag,
        ),
      );
    }

    items.sort((a, b) => b.date.compareTo(a.date));
    final pitSavings = ((deductible + business) * estimatedPitRate).round();

    return TaxDeductionSummary(
      year: targetYear,
      quarter: quarter,
      totalDeductibleVnd: deductible,
      totalReimbursableVnd: reimbursable,
      totalBusinessVnd: business,
      estimatedPitSavingsVnd: pitSavings,
      items: items,
    );
  }
}

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';

import 'import_models.dart';
import 'smart_category_classifier.dart';

/// Persists validated multi-entity drafts (wallets, categories, goals,
/// borrowed/lent loans, and transactions + smart title associations) into Cashew DB.
class SmartImportExecutor {
  const SmartImportExecutor._();

  static const _walletPalette = <Color>[
    Color(0xFF4A7FD4),
    Color(0xFF2E9E75),
    Color(0xFFE07A3F),
    Color(0xFF7B5AC8),
    Color(0xFFD6517D),
    Color(0xFF00897B),
  ];

  static Future<SmartImportExecutionSummary> execute({
    required FinanceDatabase db,
    required SmartImportBundle bundle,
    required String fallbackWalletPk,
    void Function(double percent, String label)? onProgress,
  }) async {
    final errors = <String>[];
    var walletsCreated = 0;
    var categoriesCreated = 0;
    var goalsCreated = 0;
    var loansCreated = 0;
    var transactionsInserted = 0;
    var titlesLearned = 0;

    onProgress?.call(5, 'Đang kiểm tra ví...');
    final existingWallets = await db.getAllWallets();
    final walletPkByNorm = <String, String>{};
    for (final w in existingWallets) {
      walletPkByNorm[SmartCategoryClassifier.normalizeVi(w.name)] = w.walletPk;
    }

    var walletCount = (await db.getTotalCountOfWallets()).firstOrNull ?? existingWallets.length;

    Future<String> resolveOrCreateWallet({
      required String name,
      String currency = 'vnd',
      double? initialBalance,
      bool createInitialBalanceTxn = false,
    }) async {
      final cleanName = name.trim().isEmpty ? 'Tiền mặt' : name.trim();
      final norm = SmartCategoryClassifier.normalizeVi(cleanName);
      final existingPk = walletPkByNorm[norm];
      if (existingPk != null) return existingPk;

      final color = _walletPalette[walletCount % _walletPalette.length];
      final rowId = await db.createOrUpdateWallet(
        insert: true,
        TransactionWallet(
          walletPk: '-1',
          name: cleanName,
          colour: toHexString(color),
          dateCreated: DateTime.now(),
          dateTimeModified: DateTime.now(),
          order: walletCount++,
          currency: currency.trim().isEmpty ? 'vnd' : currency.trim().toLowerCase(),
          decimals: currency.trim().toLowerCase() == 'vnd' ? 0 : 2,
          homePageWidgetDisplay: defaultWalletHomePageWidgetDisplay,
        ),
      );
      final created = await db.getWalletFromRowId(rowId);
      walletPkByNorm[norm] = created.walletPk;
      walletsCreated++;

      if (createInitialBalanceTxn &&
          initialBalance != null &&
          initialBalance != 0) {
        await _ensureBalanceCorrectionCategory(db);
        await db.createOrUpdateTransaction(
          insert: true,
          updateSharedEntry: false,
          Transaction(
            transactionPk: '-1',
            name: 'Số dư ban đầu',
            note: 'Nhập tự động cho ví $cleanName',
            amount: initialBalance,
            categoryFk: '0',
            walletFk: created.walletPk,
            dateCreated: DateTime.now(),
            dateTimeModified: DateTime.now(),
            income: initialBalance > 0,
            paid: true,
            skipPaid: false,
            methodAdded: MethodAdded.csv,
          ),
        );
        transactionsInserted++;
      }

      return created.walletPk;
    }

    // Step 1: Create selected wallets (with optional initial balance)
    final unselectedWalletNorms = <String>{
      for (final wDraft in bundle.wallets.where((w) => !w.selected))
        SmartCategoryClassifier.normalizeVi(wDraft.name),
    };
    for (final wDraft in bundle.wallets.where((w) => w.selected)) {
      try {
        await resolveOrCreateWallet(
          name: wDraft.name,
          currency: wDraft.currency,
          initialBalance: wDraft.initialBalance,
          createInitialBalanceTxn: wDraft.existingWalletPk == null,
        );
      } catch (e) {
        errors.add('Ví "${wDraft.name}": $e');
      }
    }

    // Helper fallback wallet PK if any row references no wallet
    final effectiveFallbackWalletPk = existingWallets
            .any((w) => w.walletPk == fallbackWalletPk)
        ? fallbackWalletPk
        : (existingWallets.firstOrNull?.walletPk ??
            walletPkByNorm.values.firstOrNull ??
            '0');

    Future<String> resolveTxWalletPk(String walletName) async {
      final clean = walletName.trim();
      if (clean.isEmpty) return effectiveFallbackWalletPk;
      final norm = SmartCategoryClassifier.normalizeVi(clean);
      if (walletPkByNorm.containsKey(norm)) {
        return walletPkByNorm[norm]!;
      }
      if (unselectedWalletNorms.contains(norm)) {
        return effectiveFallbackWalletPk;
      }
      return resolveOrCreateWallet(name: clean);
    }

    // Step 2: Load & prepare categories
    onProgress?.call(20, 'Đang đồng bộ danh mục...');
    final existingCategories =
        await db.getAllCategories(includeSubCategories: true);
    final categoryByPk = <String, TransactionCategory>{
      for (final c in existingCategories) c.categoryPk: c,
    };
    final categoryByNorm = <String, TransactionCategory>{
      for (final c in existingCategories)
        if (c.categoryPk != '0')
          SmartCategoryClassifier.normalizeVi(c.name): c,
    };
    var catCount = (await db.getTotalCountOfCategories()).firstOrNull ??
        existingCategories.length;

    Future<TransactionCategory> resolveOrCreateCategory({
      required String name,
      String? preferredPk,
      String? iconName,
      required bool isIncome,
      String? mainCategoryPk,
    }) async {
      if (preferredPk != null && categoryByPk.containsKey(preferredPk)) {
        return categoryByPk[preferredPk]!;
      }
      final cleanName = name.trim().isEmpty
          ? (isIncome ? 'Thu nhập' : 'Chi tiêu khác')
          : name.trim();
      final norm = SmartCategoryClassifier.normalizeVi(cleanName);
      final existing = categoryByNorm[norm];
      if (existing != null) return existing;

      final color = _walletPalette[catCount % _walletPalette.length];
      final String resolvedIconName = !isPlaceholderOrEmptyIcon(iconName)
          ? iconName!
          : suggestVectorIconName(cleanName, isIncome: isIncome);
      final rowId = await db.createOrUpdateCategory(
        insert: true,
        updateSharedEntry: false,
        TransactionCategory(
          categoryPk: '-1',
          name: cleanName,
          colour: toHexString(color),
          dateCreated: DateTime.now(),
          dateTimeModified: DateTime.now(),
          order: catCount++,
          income: isIncome,
          iconName: resolvedIconName,
          mainCategoryPk: mainCategoryPk,
          methodAdded: MethodAdded.csv,
        ),
      );
      final created = await db.getCategoryFromRowId(rowId);
      categoryByPk[created.categoryPk] = created;
      categoryByNorm[norm] = created;
      categoriesCreated++;
      return created;
    }

    // Step 3: Resolve or create selected Goals (`ObjectiveType.goal`)
    onProgress?.call(38, 'Đang nhập mục tiêu...');
    final existingGoals =
        await db.getAllObjectives(objectiveType: ObjectiveType.goal);
    final goalPkByNorm = <String, String>{
      for (final g in existingGoals)
        SmartCategoryClassifier.normalizeVi(g.name): g.objectivePk,
    };
    var goalOrder = (await db.getTotalCountOfObjectives(
          objectiveType: ObjectiveType.goal,
        ))
            .firstOrNull ??
        existingGoals.length;

    final selectedGoals = bundle.goals.where((g) => g.selected).toList();
    for (final gDraft in selectedGoals) {
      try {
        final norm = SmartCategoryClassifier.normalizeVi(gDraft.name);
        if (goalPkByNorm.containsKey(norm)) continue;

        final wPk = await resolveOrCreateWallet(name: gDraft.walletName);
        final color = _walletPalette[goalOrder % _walletPalette.length];
        final rowId = await db.createOrUpdateObjective(
          insert: true,
          Objective(
            objectivePk: '-1',
            type: ObjectiveType.goal,
            name: gDraft.name.trim(),
            amount: gDraft.targetAmount.abs(),
            order: goalOrder++,
            colour: toHexString(color),
            dateCreated: gDraft.dateCreated,
            endDate: gDraft.endDate,
            dateTimeModified: DateTime.now(),
            iconName: suggestVectorIconName(gDraft.name, isGoal: true),
            income: gDraft.isSavingsGoal,
            pinned: true,
            archived: false,
            walletFk: wPk,
          ),
        );
        final createdGoal = await db.getObjectiveFromRowId(rowId);
        goalPkByNorm[norm] = createdGoal.objectivePk;
        goalsCreated++;

        // Create initial contribution transaction if currentAmount > 0 and no child tx already references this goal
        final hasLinkedTx = bundle.transactions.any(
          (t) =>
              t.selected &&
              t.linkedGoalName != null &&
              SmartCategoryClassifier.normalizeVi(t.linkedGoalName!) == norm,
        );
        if (gDraft.currentAmount > 0 && !hasLinkedTx) {
          final cat = await resolveOrCreateCategory(
            name: gDraft.isSavingsGoal ? 'Tiết kiệm mục tiêu' : 'Mục tiêu chi tiêu',
            iconName: 'mi:savings',
            isIncome: gDraft.isSavingsGoal,
          );
          await db.createOrUpdateTransaction(
            insert: true,
            updateSharedEntry: false,
            Transaction(
              transactionPk: '-1',
              name: gDraft.name.trim(),
              note: 'Tiến độ mục tiêu ban đầu (nhập từ tệp)',
              amount: gDraft.isSavingsGoal
                  ? gDraft.currentAmount.abs()
                  : -gDraft.currentAmount.abs(),
              categoryFk: cat.categoryPk,
              walletFk: wPk,
              dateCreated: gDraft.dateCreated,
              dateTimeModified: DateTime.now(),
              income: gDraft.isSavingsGoal,
              paid: true,
              skipPaid: false,
              objectiveFk: createdGoal.objectivePk,
              methodAdded: MethodAdded.csv,
            ),
          );
          transactionsInserted++;
        }
      } catch (e) {
        errors.add('Mục tiêu "${gDraft.name}": $e');
      }
    }

    // Step 4: Resolve or create Đang nợ & Đang cho nợ
    onProgress?.call(55, 'Đang nhập khoản nợ & cho nợ...');
    final existingLoans =
        await db.getAllObjectives(objectiveType: ObjectiveType.loan);
    final loanPkByNorm = <String, String>{
      for (final l in existingLoans)
        '${l.income ? 1 : 0}|${SmartCategoryClassifier.normalizeVi(l.name)}':
            l.objectivePk,
    };
    var loanOrder = (await db.getTotalCountOfObjectives(
          objectiveType: ObjectiveType.loan,
        ))
            .firstOrNull ??
        existingLoans.length;

    final selectedLoans = bundle.loans.where((l) => l.selected).toList();
    for (final lDraft in selectedLoans) {
      try {
        final wPk = await resolveOrCreateWallet(name: lDraft.walletName);
        final principalIsIncome = !lDraft.isLent;
        final cat = await resolveOrCreateCategory(
          name: lDraft.categoryName ??
              (lDraft.isLent ? 'Cho vay' : 'Vay nợ'),
          iconName: 'mi:handshake',
          isIncome: principalIsIncome,
        );

        if (lDraft.asLongTermObjective) {
          final key =
              '${lDraft.isLent ? 1 : 0}|${SmartCategoryClassifier.normalizeVi(lDraft.name)}';
          var loanPk = loanPkByNorm[key];
          if (loanPk == null) {
            final color = _walletPalette[loanOrder % _walletPalette.length];
            final rowId = await db.createOrUpdateObjective(
              insert: true,
              Objective(
                objectivePk: '-1',
                type: ObjectiveType.loan,
                name: lDraft.name.trim(),
                amount: 0,
                order: loanOrder++,
                colour: toHexString(color),
                dateCreated: lDraft.dateCreated,
                endDate: lDraft.dueDate,
                dateTimeModified: DateTime.now(),
                iconName: 'mi:handshake',
                income: lDraft.isLent,
                pinned: true,
                archived: false,
                walletFk: wPk,
              ),
            );
            final createdLoan = await db.getObjectiveFromRowId(rowId);
            loanPk = createdLoan.objectivePk;
            loanPkByNorm[key] = loanPk;
            loansCreated++;
          }

          // Principal transaction (Cashew convention: Lent -> expense `-`; Borrowed -> income `+`)
          await db.createOrUpdateTransaction(
            insert: true,
            updateSharedEntry: false,
            Transaction(
              transactionPk: '-1',
              name: lDraft.name.trim(),
              note: lDraft.note,
              amount: lDraft.isLent
                  ? -lDraft.principalAmount.abs()
                  : lDraft.principalAmount.abs(),
              categoryFk: cat.categoryPk,
              walletFk: wPk,
              dateCreated: lDraft.dateCreated,
              dateTimeModified: DateTime.now(),
              income: principalIsIncome,
              paid: true,
              skipPaid: false,
              objectiveLoanFk: loanPk,
              methodAdded: MethodAdded.csv,
            ),
          );
          transactionsInserted++;

          if (lDraft.settledAmount > 0) {
            final settledCat = await resolveOrCreateCategory(
              name: lDraft.categoryName ??
                  (lDraft.isLent ? 'Thu hồi nợ' : 'Trả nợ'),
              iconName: 'mi:handshake',
              isIncome: lDraft.isLent,
            );
            await db.createOrUpdateTransaction(
              insert: true,
              updateSharedEntry: false,
              Transaction(
                transactionPk: '-1',
                name: '${lDraft.isLent ? "Thu" : "Trả"}: ${lDraft.name.trim()}',
                note: 'Đã thanh toán / thu hồi (nhập từ tệp)',
                amount: lDraft.isLent
                    ? lDraft.settledAmount.abs()
                    : -lDraft.settledAmount.abs(),
                categoryFk: settledCat.categoryPk,
                walletFk: wPk,
                dateCreated: lDraft.dateCreated,
                dateTimeModified: DateTime.now(),
                income: lDraft.isLent,
                paid: true,
                skipPaid: false,
                objectiveLoanFk: loanPk,
                methodAdded: MethodAdded.csv,
              ),
            );
            transactionsInserted++;
          }
        } else {
          // One-time Debt / Credit transaction
          final specialType = lDraft.isLent
              ? TransactionSpecialType.credit
              : TransactionSpecialType.debt;
          await db.createOrUpdateTransaction(
            insert: true,
            updateSharedEntry: false,
            Transaction(
              transactionPk: '-1',
              name: lDraft.name.trim(),
              note: lDraft.note,
              amount: lDraft.isLent
                  ? -lDraft.principalAmount.abs()
                  : lDraft.principalAmount.abs(),
              categoryFk: cat.categoryPk,
              walletFk: wPk,
              dateCreated: lDraft.dateCreated,
              dateTimeModified: DateTime.now(),
              income: principalIsIncome,
              paid: true,
              skipPaid: false,
              type: specialType,
              methodAdded: MethodAdded.csv,
            ),
          );
          loansCreated++;
          transactionsInserted++;
        }
      } catch (e) {
        errors.add('Khoản nợ "${lDraft.name}": $e');
      }
    }

    // Step 5: Batch insert Transactions & deduplicated AssociatedTitles
    final selectedTx = bundle.transactions.where((t) => t.selected).toList();
    final txCompanions = <TransactionsCompanion>[];
    final titleMap = <String, AssociatedTitlesCompanion>{};

    for (var i = 0; i < selectedTx.length; i++) {
      final tDraft = selectedTx[i];
      if (i % 15 == 0 || i == selectedTx.length - 1) {
        final pct = 65 + (i / (selectedTx.isEmpty ? 1 : selectedTx.length)) * 30;
        onProgress?.call(pct, 'Đang nhập giao dịch ${i + 1}/${selectedTx.length}...');
      }

      try {
        final wPk = await resolveTxWalletPk(tDraft.walletName);

        final mainCat = await resolveOrCreateCategory(
          name: tDraft.categoryName,
          preferredPk: tDraft.matchedCategoryPk,
          iconName: tDraft.iconName,
          isIncome: tDraft.isIncome,
        );

        String? subCatPk;
        if (tDraft.subCategoryName != null &&
            tDraft.subCategoryName!.trim().isNotEmpty) {
          final subCat = await resolveOrCreateCategory(
            name: tDraft.subCategoryName!,
            preferredPk: tDraft.matchedSubCategoryPk,
            iconName: tDraft.iconName,
            isIncome: mainCat.income,
            mainCategoryPk: mainCat.categoryPk,
          );
          if (subCat.categoryPk != mainCat.categoryPk) {
            subCatPk = subCat.categoryPk;
          }
        }

        String? goalPk;
        if (tDraft.linkedGoalName != null &&
            tDraft.linkedGoalName!.trim().isNotEmpty) {
          goalPk = goalPkByNorm[
              SmartCategoryClassifier.normalizeVi(tDraft.linkedGoalName!)];
        }

        var txn = Transaction(
          transactionPk: '-1',
          name: tDraft.title.trim(),
          amount: tDraft.signedAmount,
          note: tDraft.note,
          categoryFk: mainCat.categoryPk,
          subCategoryFk: subCatPk,
          walletFk: wPk,
          dateCreated: tDraft.date,
          dateTimeModified: DateTime.now(),
          income: tDraft.isIncome,
          paid: tDraft.paid,
          skipPaid: false,
          type: tDraft.specialType,
          objectiveFk: goalPk,
          methodAdded: MethodAdded.csv,
        );
        txn = db.cleanseTransactionForLongTermLoan(txn);

        txCompanions.add(
          txn.toCompanion(true).copyWith(transactionPk: const Value.absent()),
        );

        if (tDraft.title.trim().isNotEmpty && mainCat.categoryPk != '0') {
          final tTitle = tDraft.title.trim();
          titleMap[tTitle.toLowerCase()] = AssociatedTitlesCompanion(
            associatedTitlePk: const Value.absent(),
            categoryFk: Value(mainCat.categoryPk),
            title: Value(tTitle),
            dateCreated: Value(tDraft.date),
            dateTimeModified: Value(DateTime.now()),
            order: const Value(0),
            isExactMatch: const Value(false),
          );
        }
      } catch (e) {
        errors.add('Dòng #${tDraft.rowIndex}: $e');
      }
    }

    if (txCompanions.isNotEmpty) {
      await db.createBatchTransactionsOnly(txCompanions);
      transactionsInserted += txCompanions.length;
    }

    if (titleMap.isNotEmpty) {
      final existingTitles = await db.getAllAssociatedTitles();
      final existingTitleSet = <String>{
        for (final t in existingTitles) t.title.trim().toLowerCase(),
      };
      final titlesToInsert = titleMap.entries
          .where((e) => !existingTitleSet.contains(e.key))
          .map((e) => e.value)
          .toList();
      if (titlesToInsert.isNotEmpty) {
        await db.createBatchAssociatedTitlesOnly(titlesToInsert);
        await db.fixOrderAssociatedTitles();
        titlesLearned = titlesToInsert.length;
      }
    }

    onProgress?.call(100, 'Hoàn tất nhập dữ liệu!');
    return SmartImportExecutionSummary(
      walletsCreated: walletsCreated,
      categoriesCreated: categoriesCreated,
      goalsCreated: goalsCreated,
      loansCreated: loansCreated,
      transactionsInserted: transactionsInserted,
      titlesLearned: titlesLearned,
      errors: errors,
    );
  }

  static Future<void> _ensureBalanceCorrectionCategory(
      FinanceDatabase db) async {
    try {
      await db.getCategoryInstance('0');
    } catch (_) {
      final count = (await db.getTotalCountOfCategories()).firstOrNull ?? 0;
      await db.createOrUpdateCategory(
        insert: false,
        updateSharedEntry: false,
        TransactionCategory(
          categoryPk: '0',
          name: 'Cân bằng số dư',
          colour: toHexString(Colors.blueGrey),
          iconName: 'mi:balance',
          dateCreated: DateTime.now(),
          dateTimeModified: DateTime.now(),
          order: count,
          income: false,
        ),
      );
    }
  }
}

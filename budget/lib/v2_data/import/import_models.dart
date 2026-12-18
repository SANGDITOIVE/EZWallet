import 'package:budget/database/tables.dart';

enum ImportSourceKind {
  csv,
  tsv,
  googleSheet,
  pdf,
}

enum CategoryMatchOrigin {
  fileExplicit,
  fileAlias,
  userLearned,
  localKeyword,
  groqAi,
  fallback,
  manual,
}

class ImportedWalletDraft {
  String name;
  String currency;
  double? initialBalance;
  bool selected;
  String? existingWalletPk;

  ImportedWalletDraft({
    required this.name,
    this.currency = 'vnd',
    this.initialBalance,
    this.selected = true,
    this.existingWalletPk,
  });
}

class ImportedGoalDraft {
  String name;
  double targetAmount;
  double currentAmount;
  bool isSavingsGoal;
  DateTime dateCreated;
  DateTime? endDate;
  String walletName;
  bool selected;
  String? existingObjectivePk;
  bool enhancedByAi;

  ImportedGoalDraft({
    required this.name,
    required this.targetAmount,
    this.currentAmount = 0,
    this.isSavingsGoal = true,
    required this.dateCreated,
    this.endDate,
    required this.walletName,
    this.selected = true,
    this.existingObjectivePk,
    this.enhancedByAi = false,
  });
}

class ImportedLoanDraft {
  String name;

  /// `false` = Đang nợ (Borrowed / Debt), `true` = Đang cho nợ (Lent / Credit).
  bool isLent;
  double principalAmount;
  double settledAmount;
  DateTime dateCreated;
  DateTime? dueDate;
  String walletName;
  String note;
  String? categoryName;

  /// `true` creates/links an `Objective(ObjectiveType.loan)` + principal/repayment txns;
  /// `false` creates a one-time `TransactionSpecialType.debt` / `.credit` transaction.
  bool asLongTermObjective;
  bool selected;
  String? existingObjectivePk;
  bool enhancedByAi;

  ImportedLoanDraft({
    required this.name,
    required this.isLent,
    required this.principalAmount,
    this.settledAmount = 0,
    required this.dateCreated,
    this.dueDate,
    required this.walletName,
    this.note = '',
    this.categoryName,
    this.asLongTermObjective = true,
    this.selected = true,
    this.existingObjectivePk,
    this.enhancedByAi = false,
  });
}

class ImportedTransactionDraft {
  final int rowIndex;
  DateTime date;
  double signedAmount;
  String title;
  String note;
  String rawCategory;
  String rawSubCategory;
  String categoryName;
  String? subCategoryName;
  String? matchedCategoryPk;
  String? matchedSubCategoryPk;
  String? iconName;
  CategoryMatchOrigin categoryOrigin;
  double confidence;
  String walletName;
  String? linkedGoalName;
  String? linkedLoanName;
  TransactionSpecialType? specialType;
  bool paid;
  bool selected;
  bool ambiguousIntent;

  ImportedTransactionDraft({
    required this.rowIndex,
    required this.date,
    required this.signedAmount,
    required this.title,
    this.note = '',
    this.rawCategory = '',
    this.rawSubCategory = '',
    required this.categoryName,
    this.subCategoryName,
    this.matchedCategoryPk,
    this.matchedSubCategoryPk,
    this.iconName,
    required this.categoryOrigin,
    required this.confidence,
    required this.walletName,
    this.linkedGoalName,
    this.linkedLoanName,
    this.specialType,
    this.paid = true,
    this.selected = true,
    this.ambiguousIntent = false,
  });

  bool get isIncome => signedAmount > 0;
}

class SmartImportBundle {
  final ImportSourceKind sourceKind;
  final String sourceLabel;
  final List<ImportedWalletDraft> wallets;
  final List<ImportedGoalDraft> goals;
  final List<ImportedLoanDraft> loans;
  final List<ImportedTransactionDraft> transactions;
  final List<String> skippedWarnings;
  final List<List<String>>? rawCsvTable;
  final String? rawPdfText;
  final bool aiAttempted;
  final int aiEnhancedCount;
  final String? aiWarning;
  final String suggestedDefaultCurrency;

  const SmartImportBundle({
    required this.sourceKind,
    required this.sourceLabel,
    required this.wallets,
    required this.goals,
    required this.loans,
    required this.transactions,
    this.skippedWarnings = const [],
    this.rawCsvTable,
    this.rawPdfText,
    this.aiAttempted = false,
    this.aiEnhancedCount = 0,
    this.aiWarning,
    this.suggestedDefaultCurrency = 'vnd',
  });

  int get totalSelectedCount =>
      wallets.where((w) => w.selected).length +
      goals.where((g) => g.selected).length +
      loans.where((l) => l.selected).length +
      transactions.where((t) => t.selected).length;

  bool get isEmpty =>
      wallets.isEmpty && goals.isEmpty && loans.isEmpty && transactions.isEmpty;
}

class SmartImportExecutionSummary {
  final int walletsCreated;
  final int categoriesCreated;
  final int goalsCreated;
  final int loansCreated;
  final int transactionsInserted;
  final int titlesLearned;
  final List<String> errors;

  const SmartImportExecutionSummary({
    this.walletsCreated = 0,
    this.categoriesCreated = 0,
    this.goalsCreated = 0,
    this.loansCreated = 0,
    this.transactionsInserted = 0,
    this.titlesLearned = 0,
    this.errors = const [],
  });
}

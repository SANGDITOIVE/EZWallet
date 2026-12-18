import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/groq_import_assistant.dart';
import 'package:csv/csv.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:intl/intl.dart';

import 'import_models.dart';
import 'pdf_text_extractor.dart';
import 'smart_category_classifier.dart';

enum _CsvSectionKind {
  transactions,
  wallets,
  goals,
  loansBorrowed,
  loansLent,
}

enum _CsvRowKind {
  transaction,
  wallet,
  goal,
  loanBorrowed,
  loanLent,
  ignore,
}

class _ColumnIndices {
  int date = -1;
  int amount = -1;
  int debit = -1;
  int credit = -1;
  int type = -1;
  int income = -1;
  int category = -1;
  int subCategory = -1;
  int title = -1;
  int note = -1;
  int wallet = -1;
  int currency = -1;
  int objective = -1;
  int target = -1;
  int current = -1;
  int endDate = -1;
  int paid = -1;
  int balance = -1;
}

/// Hybrid 2-stage smart financial import parser:
/// Stage 1: Deterministic local multi-entity parser (CSV/TSV/Google Sheet/PDF) + category cascade.
/// Stage 2 (optional supplementary): Groq AI for ambiguous notes & unstructured PDF text.
class SmartImportParser {
  const SmartImportParser._();

  static const _minusChars = <String>[
    '-',
    '—',
    '−',
    '–',
    '‐',
    '⁃',
    '‑',
    '‒',
    '―',
  ];

  /// Parses diverse Vietnamese/International monetary strings:
  /// `-50.000 ₫`, `1.250.000`, `(150.000)`, `50k`, `1.5tr`, `1tr5`, `$12.50`.
  static double? parseAmountSmart(String rawInput, {bool preferVnd = true}) {
    var s = rawInput.trim();
    if (s.isEmpty || s == '-' || s == '--' || s == 'N/A' || s == 'null') {
      return null;
    }

    var isNegative = false;
    // Accounting parentheses e.g. "(150.000)"
    if (s.startsWith('(') && s.endsWith(')')) {
      isNegative = true;
      s = s.substring(1, s.length - 1).trim();
    }

    for (final m in _minusChars) {
      if (s.contains(m)) {
        // Ignore hyphen inside currency tags like USD-
        final trimmedLeft = s.trimLeft();
        if (trimmedLeft.startsWith(m) || s.contains('$m ')) {
          isNegative = true;
        } else if (m != '-') {
          isNegative = true;
        } else if (RegExp(r'^[^0-9]*-').hasMatch(s)) {
          isNegative = true;
        }
      }
    }

    final lowerRaw = s.toLowerCase();
    if (RegExp(r'\b(dr|debit)\b').hasMatch(lowerRaw)) {
      isNegative = true;
    } else if (RegExp(r'\b(cr|credit)\b').hasMatch(lowerRaw)) {
      isNegative = false;
    }

    var localPreferVnd = preferVnd;
    if (lowerRaw.contains(r'$') ||
        lowerRaw.contains('usd') ||
        lowerRaw.contains('eur') ||
        lowerRaw.contains('£')) {
      localPreferVnd = false;
    } else if (lowerRaw.contains('₫') ||
        lowerRaw.contains('vnd') ||
        lowerRaw.contains('vnđ') ||
        RegExp(r'(?:^|\d)\s*đ\b').hasMatch(lowerRaw)) {
      localPreferVnd = true;
    }

    // Handle Vietnamese shorthand like "1tr5" -> 1_500_000 or "50k" -> 50_000
    final normLower = SmartCategoryClassifier.normalizeVi(s);
    final compactTr =
        RegExp(r'(\d+)\s*(?:tr|trieu)\s*(\d+)').firstMatch(normLower);
    if (compactTr != null) {
      final whole = double.parse(compactTr.group(1)!);
      final fracStr = compactTr.group(2)!;
      final frac = int.parse(fracStr) / math.pow(10, fracStr.length);
      final val = (whole + frac) * 1000000;
      return isNegative ? -val : val;
    }

    var multiplier = 1.0;
    if (RegExp(r'(?:tr|trieu)\b').hasMatch(normLower)) {
      multiplier = 1000000.0;
      localPreferVnd = false;
    } else if (RegExp(r'(?:k|nghin|ngan)\b').hasMatch(normLower)) {
      multiplier = 1000.0;
      localPreferVnd = false;
    } else if (RegExp(r'\b(?:ty|billion)\b').hasMatch(normLower)) {
      multiplier = 1000000000.0;
      localPreferVnd = false;
    }

    // Keep digits, dots, commas only
    var cleaned = s.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (cleaned.isEmpty || !RegExp(r'\d').hasMatch(cleaned)) {
      return null;
    }

    cleaned = _normalizeNumericSeparators(cleaned, preferVnd: localPreferVnd);
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return null;
    }
    final result = parsed.abs() * multiplier;
    return isNegative ? -result : result;
  }

  static String _normalizeNumericSeparators(
    String cleaned, {
    required bool preferVnd,
  }) {
    final dotCount = '.'.allMatches(cleaned).length;
    final commaCount = ','.allMatches(cleaned).length;

    if (dotCount == 0 && commaCount == 0) {
      return cleaned;
    }

    if (dotCount > 0 && commaCount > 0) {
      // Whichever appears last is the decimal separator
      final lastDot = cleaned.lastIndexOf('.');
      final lastComma = cleaned.lastIndexOf(',');
      if (lastComma > lastDot) {
        return cleaned.replaceAll('.', '').replaceAll(',', '.');
      } else {
        return cleaned.replaceAll(',', '');
      }
    }

    if (dotCount > 1) {
      // e.g. 1.250.000
      return cleaned.replaceAll('.', '');
    }
    if (commaCount > 1) {
      // e.g. 1,250,000
      return cleaned.replaceAll(',', '');
    }

    // Single dot or single comma
    final sep = dotCount == 1 ? '.' : ',';
    final parts = cleaned.split(sep);
    if (parts.length != 2) {
      return cleaned.replaceAll(sep, '');
    }
    final left = parts[0];
    final right = parts[1];

    if (right.isEmpty) {
      return left;
    }
    if (right.length == 3 && left.isNotEmpty && left != '0') {
      // In Vietnamese numbers (`50.000`, `120,000`) 3 trailing digits is thousands grouping.
      if (sep == ',' || preferVnd) {
        return '$left$right';
      }
    }
    // Otherwise treat as decimal separator (e.g. `12.50`, `1.5`, `0.25`)
    return '$left.$right';
  }

  /// Parses flexible dates: ISO, dd/MM/yyyy, dd-MM-yyyy, yyyy/MM/dd, MM/dd/yyyy, Excel serial.
  static DateTime? parseDateSmart(String rawInput, {String customFormat = ''}) {
    var s = rawInput.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (s.isEmpty) return null;

    if (customFormat.trim().isNotEmpty) {
      try {
        final d = DateFormat(customFormat.trim()).parseStrict(s);
        if (d.year >= 1970 && d.year <= 2150) return _stripSubSecond(d);
      } catch (_) {}
    }

    // ISO-8601 fast path
    final iso = DateTime.tryParse(s);
    if (iso != null && iso.year >= 1970 && iso.year <= 2150) {
      return _stripSubSecond(iso);
    }

    // Numeric day/month/year patterns (supports optional HH:mm[:ss])
    final dmy = RegExp(
      r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$',
    ).firstMatch(s);
    if (dmy != null) {
      final p1 = int.parse(dmy.group(1)!);
      final p2 = int.parse(dmy.group(2)!);
      var year = int.parse(dmy.group(3)!);
      if (year < 100) year += 2000;
      final hour = int.tryParse(dmy.group(4) ?? '0') ?? 0;
      final min = int.tryParse(dmy.group(5) ?? '0') ?? 0;
      final sec = int.tryParse(dmy.group(6) ?? '0') ?? 0;

      // Default Vietnamese dd/MM/yyyy unless p2 > 12 (MM/dd/yyyy)
      var day = p1;
      var month = p2;
      if (month > 12 && day <= 12) {
        final tmp = day;
        day = month;
        month = tmp;
      }
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31 && year >= 1970) {
        return DateTime(year, month, day, hour, min, sec);
      }
    }

    // yyyy/MM/dd or yyyy-MM-dd HH:mm
    final ymd = RegExp(
      r'^(\d{4})[/.\-](\d{1,2})[/.\-](\d{1,2})(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$',
    ).firstMatch(s);
    if (ymd != null) {
      final year = int.parse(ymd.group(1)!);
      final month = int.parse(ymd.group(2)!);
      final day = int.parse(ymd.group(3)!);
      final hour = int.tryParse(ymd.group(4) ?? '0') ?? 0;
      final min = int.tryParse(ymd.group(5) ?? '0') ?? 0;
      final sec = int.tryParse(ymd.group(6) ?? '0') ?? 0;
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31 && year >= 1970) {
        return DateTime(year, month, day, hour, min, sec);
      }
    }

    // Excel serial number (e.g. 45280)
    final serial = double.tryParse(s);
    if (serial != null && serial >= 30000 && serial <= 80000) {
      final base = DateTime(1899, 12, 30);
      final days = serial.floor();
      final ms = ((serial - days) * 86400000).round();
      return _stripSubSecond(base.add(Duration(days: days, milliseconds: ms)));
    }

    return null;
  }

  static DateTime _stripSubSecond(DateTime d) =>
      DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second);

  static String decodeCsvBytes(Uint8List bytes) {
    if (bytes.isEmpty) return '';
    // UTF-8 BOM
    var slice = bytes;
    if (slice.length >= 3 &&
        slice[0] == 0xEF &&
        slice[1] == 0xBB &&
        slice[2] == 0xBF) {
      slice = Uint8List.sublistView(slice, 3);
    }
    try {
      return utf8.decode(slice);
    } catch (_) {
      return latin1.decode(slice, allowInvalid: true);
    }
  }

  /// Main entry point: parses CSV / TSV / Google Sheet / PDF bytes (Stage 1)
  /// and runs supplementary Groq AI (Stage 2) if enabled & needed.
  static Future<SmartImportBundle> analyzeBytes({
    required Uint8List bytes,
    required String fileName,
    required ImportSourceKind sourceKind,
    required List<TransactionCategory> existingCategories,
    required List<TransactionWallet> existingWallets,
    List<TransactionAssociatedTitle> associatedTitles = const [],
    List<MerchantCategoryRuleEntry> learnedRules = const [],
    List<Objective> existingObjectives = const [],
    String defaultWalletName = 'Tiền mặt',
    String defaultCurrency = 'vnd',
    GroqImportAssistant? groqAssistant,
    bool enableAi = true,
  }) async {
    SmartImportBundle stage1;
    if (sourceKind == ImportSourceKind.pdf || PdfTextExtractor.looksLikePdf(bytes)) {
      stage1 = parsePdfBytes(
        pdfBytes: bytes,
        fileName: fileName,
        existingCategories: existingCategories,
        existingWallets: existingWallets,
        associatedTitles: associatedTitles,
        learnedRules: learnedRules,
        existingObjectives: existingObjectives,
        defaultWalletName: defaultWalletName,
        defaultCurrency: defaultCurrency,
      );
    } else {
      final text = decodeCsvBytes(bytes);
      stage1 = parseCsvString(
        csvString: text,
        sourceLabel: fileName,
        sourceKind: sourceKind,
        existingCategories: existingCategories,
        existingWallets: existingWallets,
        associatedTitles: associatedTitles,
        learnedRules: learnedRules,
        existingObjectives: existingObjectives,
        defaultWalletName: defaultWalletName,
        defaultCurrency: defaultCurrency,
      );
    }

    if (!enableAi || groqAssistant == null || !groqAssistant.isConfigured) {
      return stage1;
    }

    return enhanceBundleWithAi(
      bundle: stage1,
      groqAssistant: groqAssistant,
      existingCategories: existingCategories,
      existingWallets: existingWallets,
      associatedTitles: associatedTitles,
      learnedRules: learnedRules,
      existingObjectives: existingObjectives,
      defaultWalletName: defaultWalletName,
    );
  }

  /// Stage 1 deterministic parser for CSV / TSV / Google Sheet.
  static SmartImportBundle parseCsvString({
    required String csvString,
    required String sourceLabel,
    ImportSourceKind sourceKind = ImportSourceKind.csv,
    required List<TransactionCategory> existingCategories,
    required List<TransactionWallet> existingWallets,
    List<TransactionAssociatedTitle> associatedTitles = const [],
    List<MerchantCategoryRuleEntry> learnedRules = const [],
    List<Objective> existingObjectives = const [],
    String defaultWalletName = 'Tiền mặt',
    String defaultCurrency = 'vnd',
  }) {
    var normalized = csvString
        .replaceFirst('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');

    final delimiter = _detectDelimiter(normalized, fallback: sourceKind == ImportSourceKind.tsv ? '\t' : ',');
    final detectedKind = (delimiter == '\t' && sourceKind == ImportSourceKind.csv)
        ? ImportSourceKind.tsv
        : sourceKind;

    final rawRows = CsvToListConverter(
      fieldDelimiter: delimiter,
      eol: '\n',
      shouldParseNumbers: false,
    ).convert(normalized);

    final table = _cleanTableRows(rawRows);
    if (table.isEmpty) {
      return SmartImportBundle(
        sourceKind: detectedKind,
        sourceLabel: sourceLabel,
        wallets: const [],
        goals: const [],
        loans: const [],
        transactions: const [],
        skippedWarnings: ['v2.import.warn_empty_csv'.tr()],
        rawCsvTable: table,
        suggestedDefaultCurrency: defaultCurrency,
      );
    }

    final headerIdx = _findHeaderRowIndex(table);
    final headers = table[headerIdx];
    final cols = _detectColumns(headers);

    final walletMap = <String, ImportedWalletDraft>{};
    final goalMap = <String, ImportedGoalDraft>{};
    final loans = <ImportedLoanDraft>[];
    final transactions = <ImportedTransactionDraft>[];
    final warnings = <String>[];

    final existingWalletsByNorm = <String, TransactionWallet>{
      for (final w in existingWallets)
        SmartCategoryClassifier.normalizeVi(w.name): w,
    };
    final existingObjectivesByNorm = <String, Objective>{
      for (final o in existingObjectives)
        SmartCategoryClassifier.normalizeVi(o.name): o,
    };

    void ensureWalletDraft(String name, {String? currency, double? initialBalance}) {
      final clean = name.trim().isEmpty ? defaultWalletName : name.trim();
      final norm = SmartCategoryClassifier.normalizeVi(clean);
      final existing = existingWalletsByNorm[norm];
      final current = walletMap[norm];
      final cleanCurrency =
          (currency ?? '').trim().isNotEmpty ? currency!.trim().toLowerCase() : (existing?.currency ?? defaultCurrency);
      if (current == null) {
        walletMap[norm] = ImportedWalletDraft(
          name: existing?.name ?? clean,
          currency: cleanCurrency,
          initialBalance: initialBalance,
          existingWalletPk: existing?.walletPk,
        );
      } else {
        if ((currency ?? '').trim().isNotEmpty) {
          current.currency = cleanCurrency;
        }
        if (initialBalance != null) {
          current.initialBalance = initialBalance;
        }
      }
    }

    void ensureGoalDraft({
      required String name,
      required double targetAmount,
      double currentAmount = 0,
      required bool isSavingsGoal,
      required DateTime dateCreated,
      DateTime? endDate,
      required String walletName,
    }) {
      final clean = name.trim();
      if (clean.isEmpty) return;
      final norm = SmartCategoryClassifier.normalizeVi(clean);
      final existing = existingObjectivesByNorm[norm];
      final prev = goalMap[norm];
      if (prev == null) {
        goalMap[norm] = ImportedGoalDraft(
          name: existing?.name ?? clean,
          targetAmount: targetAmount > 0 ? targetAmount : (existing?.amount ?? 0),
          currentAmount: currentAmount,
          isSavingsGoal: existing?.income ?? isSavingsGoal,
          dateCreated: dateCreated,
          endDate: endDate ?? existing?.endDate,
          walletName: walletName,
          existingObjectivePk: existing?.objectivePk,
        );
      } else {
        if (targetAmount > prev.targetAmount) prev.targetAmount = targetAmount;
        if (currentAmount > 0) prev.currentAmount += currentAmount;
        if (endDate != null) prev.endDate ??= endDate;
      }
    }

    var activeSection = _CsvSectionKind.transactions;
    final startRow = _hasAnyRecognizedHeader(cols) ? headerIdx + 1 : 0;

    for (var i = startRow; i < table.length; i++) {
      final row = table[i];
      final nonEmptyCells = row.where((c) => c.trim().isNotEmpty).toList();
      if (nonEmptyCells.isEmpty) continue;

      // Support sectioned multi-table CSVs (e.g. a row like "=== WALLETS ===" or "## Đang nợ")
      if (nonEmptyCells.length == 1) {
        final sectionDetected = _detectSectionHeader(nonEmptyCells.first);
        if (sectionDetected != null) {
          activeSection = sectionDetected;
          continue;
        }
      }
      // If a subsequent header row appears inside a multi-section CSV, re-map columns
      if (_looksLikeHeaderRow(row)) {
        final maybeCols = _detectColumns(row);
        if (_hasAnyRecognizedHeader(maybeCols)) {
          _copyCols(cols, maybeCols);
          continue;
        }
      }

      String readCol(int idx) =>
          (idx >= 0 && idx < row.length) ? row[idx].trim() : '';

      final rawType = readCol(cols.type);
      final rawCategory = readCol(cols.category);
      final rawSubCategory = readCol(cols.subCategory);
      final rawTitle = readCol(cols.title);
      final rawNote = readCol(cols.note);
      final rawWallet = readCol(cols.wallet);
      final rawCurrency = readCol(cols.currency);
      final rawObjective = readCol(cols.objective);
      final rawIncome = readCol(cols.income);
      final rawPaid = readCol(cols.paid);
      final rawDate = readCol(cols.date);
      final rawEndDate = readCol(cols.endDate);

      final walletName = rawWallet.isNotEmpty ? rawWallet : defaultWalletName;
      final currencyCode = rawCurrency.isNotEmpty
          ? rawCurrency.toLowerCase()
          : defaultCurrency.toLowerCase();
      final preferVnd = currencyCode == 'vnd' || currencyCode == 'vnđ';

      // Resolve signed amount (single column or Debit/Credit split)
      var signedAmount = _extractRowSignedAmount(
        row: row,
        cols: cols,
        rawType: rawType,
        rawIncome: rawIncome,
        preferVnd: preferVnd,
      );

      final targetAmount = cols.target >= 0
          ? parseAmountSmart(readCol(cols.target), preferVnd: preferVnd)?.abs()
          : null;
      final currentAmount = cols.current >= 0
          ? parseAmountSmart(readCol(cols.current), preferVnd: preferVnd)?.abs()
          : null;
      final balanceAmount = cols.balance >= 0
          ? parseAmountSmart(readCol(cols.balance), preferVnd: preferVnd)
          : null;

      final parsedDate = parseDateSmart(rawDate) ?? DateTime.now();
      final parsedEndDate =
          rawEndDate.isNotEmpty ? parseDateSmart(rawEndDate) : null;

      final rowKind = _classifyCsvRowKind(
        activeSection: activeSection,
        rawType: rawType,
        rawCategory: rawCategory,
        title: rawTitle,
        note: rawNote,
        signedAmount: signedAmount,
        targetAmount: targetAmount,
        balanceAmount: balanceAmount,
      );

      if (rowKind == _CsvRowKind.ignore) {
        continue;
      }

      if (rowKind == _CsvRowKind.wallet) {
        final wName = rawWallet.isNotEmpty
            ? rawWallet
            : (rawTitle.isNotEmpty ? rawTitle : rawNote);
        if (wName.isNotEmpty) {
          ensureWalletDraft(
            wName,
            currency: currencyCode,
            initialBalance: balanceAmount ?? signedAmount,
          );
        }
        continue;
      }

      if (rowKind == _CsvRowKind.goal) {
        final goalName = rawObjective.isNotEmpty
            ? rawObjective
            : (rawTitle.isNotEmpty ? rawTitle : rawNote);
        if (goalName.isEmpty) {
          warnings.add('v2.import.warn_goal_missing_name'.tr(args: ['${i + 1}']));
          continue;
        }
        ensureWalletDraft(walletName, currency: currencyCode);
        final resolvedTarget = (targetAmount != null && targetAmount > 0)
            ? targetAmount
            : (signedAmount?.abs() ?? 0);
        final resolvedCurrent = currentAmount ??
            ((targetAmount != null && signedAmount != null && signedAmount != 0)
                ? signedAmount.abs()
                : 0.0);
        final isSavings = _inferGoalIsSavings(
          rawType: rawType,
          rawIncome: rawIncome,
          signedAmount: signedAmount,
          title: rawTitle,
          note: rawNote,
        );
        ensureGoalDraft(
          name: goalName,
          targetAmount: resolvedTarget,
          currentAmount: resolvedCurrent,
          isSavingsGoal: isSavings,
          dateCreated: parsedDate,
          endDate: parsedEndDate,
          walletName: walletName,
        );
        continue;
      }

      if (rowKind == _CsvRowKind.loanBorrowed ||
          rowKind == _CsvRowKind.loanLent) {
        final isLent = rowKind == _CsvRowKind.loanLent;
        final amountVal = (signedAmount ?? targetAmount ?? balanceAmount)?.abs();
        if (amountVal == null || amountVal == 0) {
          warnings.add('v2.import.warn_loan_missing_amount'.tr(args: ['${i + 1}']));
          continue;
        }
        ensureWalletDraft(walletName, currency: currencyCode);
        final loanName = _extractLoanName(
          rawObjective: rawObjective,
          title: rawTitle,
          note: rawNote,
          isLent: isLent,
        );
        final isOneTimeCashew = rawType.contains('TransactionSpecialType.');
        final paidDone = _parseBool(rawPaid);
        final settled = paidDone == true
            ? amountVal
            : (currentAmount != null && currentAmount > 0
                ? currentAmount
                : 0.0);

        final normCat = !SmartCategoryClassifier.isPlaceholderCategory(rawCategory)
            ? rawCategory
            : (isLent ? 'Cho vay' : 'Vay nợ');

        final normLoan = SmartCategoryClassifier.normalizeVi(loanName);
        final existingLoan = existingObjectivesByNorm[normLoan];

        loans.add(
          ImportedLoanDraft(
            name: existingLoan?.name ?? loanName,
            isLent: isLent,
            principalAmount: amountVal,
            settledAmount: isOneTimeCashew ? 0 : settled,
            dateCreated: parsedDate,
            dueDate: parsedEndDate,
            walletName: walletName,
            note: rawNote.isNotEmpty ? rawNote : rawTitle,
            categoryName: normCat,
            asLongTermObjective: !isOneTimeCashew,
            existingObjectivePk: existingLoan?.objectivePk,
          ),
        );
        continue;
      }

      // Ordinary Transaction
      if (signedAmount == null || signedAmount == 0) {
        // Check if this row looks like a Goal or Wallet headerless entry before skipping
        if (rawWallet.isNotEmpty && balanceAmount != null) {
          ensureWalletDraft(
            rawWallet,
            currency: currencyCode,
            initialBalance: balanceAmount,
          );
          continue;
        }
        warnings.add('v2.import.warn_row_unreadable_amount'
            .tr(args: ['${i + 1}', '$rawTitle $rawNote']));
        continue;
      }

      ensureWalletDraft(walletName, currency: currencyCode);

      // Handle explicit linked Goal column on a transaction row
      String? linkedGoalName;
      if (rawObjective.isNotEmpty) {
        linkedGoalName = rawObjective;
        ensureGoalDraft(
          name: rawObjective,
          targetAmount: targetAmount ?? signedAmount.abs(),
          isSavingsGoal: signedAmount > 0,
          dateCreated: parsedDate,
          endDate: parsedEndDate,
          walletName: walletName,
        );
      }

      final displayTitle = rawTitle.isNotEmpty
          ? rawTitle
          : (rawNote.isNotEmpty
              ? _shortenTitle(rawNote)
              : (!SmartCategoryClassifier.isPlaceholderCategory(rawCategory)
                  ? rawCategory
                  : (signedAmount > 0 ? 'Thu nhập' : 'Chi tiêu')));

      final match = SmartCategoryClassifier.classify(
        rawCategory: rawCategory,
        rawSubCategory: rawSubCategory,
        title: displayTitle,
        note: rawNote,
        isIncome: signedAmount > 0,
        existingCategories: existingCategories,
        associatedTitles: associatedTitles,
        learnedRules: learnedRules,
      );

      final isAmbiguousIntent = _looksLikeAmbiguousLoanOrGoalNote(
        title: displayTitle,
        note: rawNote,
        rawType: rawType,
        rawCategory: rawCategory,
      );

      transactions.add(
        ImportedTransactionDraft(
          rowIndex: i + 1,
          date: parsedDate,
          signedAmount: signedAmount,
          title: displayTitle,
          note: rawNote,
          rawCategory: rawCategory,
          rawSubCategory: rawSubCategory,
          categoryName: match.categoryName,
          subCategoryName: match.subCategoryName,
          matchedCategoryPk: match.matchedCategoryPk,
          matchedSubCategoryPk: match.matchedSubCategoryPk,
          iconName: match.iconName,
          categoryOrigin: match.origin,
          confidence: match.confidence,
          walletName: walletName,
          linkedGoalName: linkedGoalName,
          paid: _parseBool(rawPaid) ?? true,
          ambiguousIntent: isAmbiguousIntent,
        ),
      );
    }

    return SmartImportBundle(
      sourceKind: detectedKind,
      sourceLabel: sourceLabel,
      wallets: walletMap.values.toList(),
      goals: goalMap.values.toList(),
      loans: loans,
      transactions: transactions,
      skippedWarnings: warnings,
      rawCsvTable: table,
      suggestedDefaultCurrency: defaultCurrency,
    );
  }

  /// Stage 1 deterministic parser for PDF bank statements & tabular financial PDFs.
  static SmartImportBundle parsePdfBytes({
    required Uint8List pdfBytes,
    required String fileName,
    required List<TransactionCategory> existingCategories,
    required List<TransactionWallet> existingWallets,
    List<TransactionAssociatedTitle> associatedTitles = const [],
    List<MerchantCategoryRuleEntry> learnedRules = const [],
    List<Objective> existingObjectives = const [],
    String defaultWalletName = 'Tiền mặt',
    String defaultCurrency = 'vnd',
  }) {
    final extraction = PdfTextExtractor.extract(pdfBytes);
    final lines = extraction.lines;
    final detectedWallet = _detectBankOrWalletFromPdf(lines) ?? defaultWalletName;

    final walletMap = <String, ImportedWalletDraft>{};
    final goalMap = <String, ImportedGoalDraft>{};
    final loans = <ImportedLoanDraft>[];
    final transactions = <ImportedTransactionDraft>[];
    final warnings = <String>[];

    final existingWalletsByNorm = <String, TransactionWallet>{
      for (final w in existingWallets)
        SmartCategoryClassifier.normalizeVi(w.name): w,
    };
    final existingObjectivesByNorm = <String, Objective>{
      for (final o in existingObjectives)
        SmartCategoryClassifier.normalizeVi(o.name): o,
    };

    void ensureWallet(String name, {double? initialBalance, String? currency}) {
      final clean = name.trim().isEmpty ? detectedWallet : name.trim();
      final norm = SmartCategoryClassifier.normalizeVi(clean);
      final existing = existingWalletsByNorm[norm];
      final existingDraft = walletMap[norm];
      if (existingDraft == null) {
        walletMap[norm] = ImportedWalletDraft(
          name: existing?.name ?? clean,
          currency: (currency ?? existing?.currency ?? defaultCurrency).toLowerCase(),
          initialBalance: initialBalance,
          existingWalletPk: existing?.walletPk,
        );
      } else if (initialBalance != null) {
        existingDraft.initialBalance = initialBalance;
      }
    }

    var activeSection = _CsvSectionKind.transactions;
    var hasDebitCreditHeaders = false;

    final dateInLineRe = RegExp(
      r'(?:^|\b)(\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}|\d{4}[/\-.]\d{1,2}[/\-.]\d{1,2})(?:\b|$)',
    );
    final amountTokenRe = RegExp(
      r'(?:\(\s*[0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,]\d+)?\s*\)|[+\-−–—]?\s*\d[\d.,]*\s*(?:k|tr|trieu|vnđ|vnd|đ|₫|usd|\$)?)',
      caseSensitive: false,
    );

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final normLine = SmartCategoryClassifier.normalizeVi(line);

      if ((normLine.contains('ghi no') && normLine.contains('ghi co')) ||
          (normLine.contains('debit') && normLine.contains('credit')) ||
          (normLine.contains('tien ra') && normLine.contains('tien vao'))) {
        hasDebitCreditHeaders = true;
      }

      final sec = _detectSectionHeader(line);
      if (sec != null && !dateInLineRe.hasMatch(line)) {
        activeSection = sec;
        continue;
      }

      // Skip obvious bank header / page footer lines
      if (normLine.startsWith('trang ') ||
          normLine.startsWith('page ') ||
          normLine.contains('so du dau ky') ||
          normLine.contains('so du cuoi ky')) {
        continue;
      }

      // Sectioned Wallets / Goals / Loans inside structured PDF reports
      if (activeSection == _CsvSectionKind.wallets) {
        final parts = line.split(RegExp(r'\t+|\s{2,}|\|'));
        if (parts.isNotEmpty) {
          final wName = parts.first.trim();
          double? bal;
          for (final p in parts.skip(1)) {
            bal = parseAmountSmart(p, preferVnd: true) ?? bal;
          }
          if (wName.length >= 2 && bal != null) {
            ensureWallet(wName, initialBalance: bal);
          }
        }
        continue;
      }

      if (activeSection == _CsvSectionKind.goals) {
        final parts = line.split(RegExp(r'\t+|\s{2,}|\|'));
        final nums = parts
            .map((p) => parseAmountSmart(p, preferVnd: true))
            .whereType<double>()
            .map((e) => e.abs())
            .where((e) => e > 0)
            .toList();
        if (nums.isNotEmpty && parts.first.trim().isNotEmpty) {
          final gName = parts.first.trim();
          final normG = SmartCategoryClassifier.normalizeVi(gName);
          final ex = existingObjectivesByNorm[normG];
          final target = nums.first;
          final current = nums.length > 1 ? nums[1] : 0.0;
          ensureWallet(detectedWallet);
          goalMap[normG] = ImportedGoalDraft(
            name: ex?.name ?? gName,
            targetAmount: target,
            currentAmount: current,
            isSavingsGoal: !normLine.contains('chi tieu') && !normLine.contains('expense'),
            dateCreated: DateTime.now(),
            walletName: detectedWallet,
            existingObjectivePk: ex?.objectivePk,
          );
        }
        continue;
      }

      if (activeSection == _CsvSectionKind.loansBorrowed ||
          activeSection == _CsvSectionKind.loansLent) {
        final isLent = activeSection == _CsvSectionKind.loansLent;
        final parts = line.split(RegExp(r'\t+|\s{2,}|\|'));
        final dateMatch = dateInLineRe.firstMatch(line);
        final dt = dateMatch != null
            ? (parseDateSmart(dateMatch.group(1)!) ?? DateTime.now())
            : DateTime.now();
        final nums = parts
            .map((p) => parseAmountSmart(p, preferVnd: true))
            .whereType<double>()
            .map((e) => e.abs())
            .where((e) => e > 0)
            .toList();
        if (nums.isNotEmpty) {
          final lName = parts.firstWhere(
            (p) => !dateInLineRe.hasMatch(p) && parseAmountSmart(p) == null,
            orElse: () => line,
          ).trim();
          if (lName.isNotEmpty) {
            ensureWallet(detectedWallet);
            loans.add(
              ImportedLoanDraft(
                name: lName,
                isLent: isLent,
                principalAmount: nums.first,
                settledAmount: nums.length > 1 ? nums[1] : 0,
                dateCreated: dt,
                walletName: detectedWallet,
                note: line,
                categoryName: isLent ? 'Cho vay' : 'Vay nợ',
              ),
            );
          }
        }
        continue;
      }

      // Bank statement / transaction table row matching: must start with or contain a date + >= 1 valid amount
      final dateMatch = dateInLineRe.firstMatch(line);
      if (dateMatch == null) continue;
      final date = parseDateSmart(dateMatch.group(1)!);
      if (date == null) continue;

      final afterDate = line.substring(dateMatch.end).trim();
      final columns = line.split('\t');

      // Gather candidate numeric cells in order (excluding pure time strings like 14:30)
      final amountCandidates = <_PdfAmountMatch>[];
      if (columns.length >= 3) {
        for (final cell in columns.skip(1)) {
          final trimmedCell = cell.trim();
          if (trimmedCell.isEmpty || dateInLineRe.hasMatch(trimmedCell)) continue;
          if (RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(trimmedCell)) continue;
          if (RegExp(r'^[0-9.,+\-−–()\s₫đvnđVNDkKtrTR]+$')
              .hasMatch(trimmedCell)) {
            final val = parseAmountSmart(trimmedCell, preferVnd: true);
            if (val != null) {
              amountCandidates.add(_PdfAmountMatch(trimmedCell, val, -1));
            }
          }
        }
      }

      if (amountCandidates.isEmpty) {
        for (final m in amountTokenRe.allMatches(afterDate)) {
          final token = m.group(0)!.trim();
          // Skip clock times or standalone day numbers (< 100 without sign/currency/suffix)
          final hasSuffixOrSep = RegExp(r'[.,kK]|tr|₫|đ|\$|\+|-').hasMatch(token);
          if (!hasSuffixOrSep) continue;
          final beforeIdx = m.start > 0 ? afterDate[m.start - 1] : ' ';
          if (beforeIdx == '/' || beforeIdx == ':') continue;
          final val = parseAmountSmart(token, preferVnd: true);
          if (val != null && val.abs() >= 100) {
            amountCandidates.add(_PdfAmountMatch(token, val, m.start));
          }
        }
      }

      if (amountCandidates.isEmpty) continue;

      double? txnAmount;
      if (hasDebitCreditHeaders && amountCandidates.length >= 2) {
        final c0 = amountCandidates[0].value.abs();
        final c1 = amountCandidates[1].value.abs();
        if (c0 > 0 && c1 == 0) {
          txnAmount = -c0;
        } else if (c1 > 0 && c0 == 0) {
          txnAmount = c1;
        } else {
          txnAmount = amountCandidates.first.value;
        }
      } else {
        // When a bank statement lists [TxnAmount, RunningBalance], take the first non-zero amount.
        final firstNonZero =
            amountCandidates.where((c) => c.value != 0).firstOrNull;
        txnAmount = firstNonZero?.value;
      }

      if (txnAmount == null || txnAmount == 0) continue;

      // Determine sign heuristically if unsigned positive number looks like a debit description
      final signed = _inferPdfLineSign(txnAmount, afterDate);

      // Extract clean description by stripping numeric amount tokens & clock prefix
      var desc = columns.length >= 3
          ? columns
              .where((c) =>
                  c.trim().isNotEmpty &&
                  !dateInLineRe.hasMatch(c.trim()) &&
                  parseAmountSmart(c.trim()) == null)
              .join(' ')
          : afterDate;

      for (final cand in amountCandidates) {
        desc = desc.replaceAll(cand.raw, ' ');
      }
      desc = desc
          .replaceFirst(RegExp(r'^\d{1,2}:\d{2}(?::\d{2})?\s*'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (desc.isEmpty) {
        desc = signed > 0 ? 'Tiền vào tài khoản' : 'Chi tiêu từ sao kê';
      }

      ensureWallet(detectedWallet);

      final title = _shortenTitle(desc);
      final match = SmartCategoryClassifier.classify(
        rawCategory: '',
        title: title,
        note: desc,
        isIncome: signed > 0,
        existingCategories: existingCategories,
        associatedTitles: associatedTitles,
        learnedRules: learnedRules,
      );

      transactions.add(
        ImportedTransactionDraft(
          rowIndex: i + 1,
          date: date,
          signedAmount: signed,
          title: title,
          note: desc,
          categoryName: match.categoryName,
          subCategoryName: match.subCategoryName,
          matchedCategoryPk: match.matchedCategoryPk,
          matchedSubCategoryPk: match.matchedSubCategoryPk,
          iconName: match.iconName,
          categoryOrigin: match.origin,
          confidence: match.confidence,
          walletName: detectedWallet,
          ambiguousIntent: _looksLikeAmbiguousLoanOrGoalNote(
            title: title,
            note: desc,
            rawType: '',
            rawCategory: '',
          ),
        ),
      );
    }

    if (transactions.isEmpty &&
        goalMap.isEmpty &&
        loans.isEmpty &&
        walletMap.isEmpty) {
      warnings.add(
        extraction.fullText.trim().isEmpty
            ? 'v2.import.warn_pdf_scanned_image'.tr()
            : 'v2.import.warn_pdf_unstructured'.tr(),
      );
    }

    return SmartImportBundle(
      sourceKind: ImportSourceKind.pdf,
      sourceLabel: fileName,
      wallets: walletMap.values.toList(),
      goals: goalMap.values.toList(),
      loans: loans,
      transactions: transactions,
      skippedWarnings: warnings,
      rawPdfText: extraction.fullText,
      suggestedDefaultCurrency: defaultCurrency,
    );
  }

  /// Stage 2 Supplementary Groq AI enrichment & unstructured PDF recovery.
  static Future<SmartImportBundle> enhanceBundleWithAi({
    required SmartImportBundle bundle,
    required GroqImportAssistant groqAssistant,
    required List<TransactionCategory> existingCategories,
    required List<TransactionWallet> existingWallets,
    List<TransactionAssociatedTitle> associatedTitles = const [],
    List<MerchantCategoryRuleEntry> learnedRules = const [],
    List<Objective> existingObjectives = const [],
    String defaultWalletName = 'Tiền mặt',
  }) async {
    if (!groqAssistant.isConfigured) {
      return bundle;
    }

    final expenseCategories = existingCategories
        .where((c) => c.categoryPk != '0' && !c.income)
        .map((c) => c.name)
        .toList();
    final incomeCategories = existingCategories
        .where((c) => c.categoryPk != '0' && c.income)
        .map((c) => c.name)
        .toList();
    final walletNames = <String>{
      ...existingWallets.map((w) => w.name),
      ...bundle.wallets.map((w) => w.name),
    }.toList();
    final goalNames = <String>{
      ...existingObjectives
          .where((o) => o.type == ObjectiveType.goal)
          .map((o) => o.name),
      ...bundle.goals.map((g) => g.name),
    }.toList();
    final loanNames = <String>{
      ...existingObjectives
          .where((o) => o.type == ObjectiveType.loan)
          .map((o) => o.name),
      ...bundle.loans.map((l) => l.name),
    }.toList();

    final wallets = List<ImportedWalletDraft>.from(bundle.wallets);
    final goals = List<ImportedGoalDraft>.from(bundle.goals);
    final loans = List<ImportedLoanDraft>.from(bundle.loans);
    final transactions = List<ImportedTransactionDraft>.from(bundle.transactions);
    var aiAttempted = bundle.aiAttempted;
    var aiEnhancedCount = bundle.aiEnhancedCount;
    String? aiWarning = bundle.aiWarning;

    // 2A. If PDF deterministic extraction found < 2 items from non-empty text, call Groq PDF extractor
    final totalDeterministic =
        wallets.length + goals.length + loans.length + transactions.length;
    if (bundle.sourceKind == ImportSourceKind.pdf &&
        totalDeterministic < 2 &&
        (bundle.rawPdfText ?? '').trim().length >= 30) {
      aiAttempted = true;
      final pdfPayload = await groqAssistant.extractRecordsFromPdfText(
        pdfText: bundle.rawPdfText!,
        expenseCategories: expenseCategories,
        incomeCategories: incomeCategories,
        existingWallets: walletNames,
      );
      if (pdfPayload.warning != null) {
        aiWarning = pdfPayload.warning;
      }

      final wExistingByNorm = <String, TransactionWallet>{
        for (final w in existingWallets)
          SmartCategoryClassifier.normalizeVi(w.name): w,
      };
      void ensureW(String name, {String? currency, double? initialBalance}) {
        final clean = name.trim().isEmpty ? defaultWalletName : name.trim();
        final norm = SmartCategoryClassifier.normalizeVi(clean);
        if (!wallets.any((w) => SmartCategoryClassifier.normalizeVi(w.name) == norm)) {
          final ex = wExistingByNorm[norm];
          wallets.add(
            ImportedWalletDraft(
              name: ex?.name ?? clean,
              currency: (currency ?? ex?.currency ?? bundle.suggestedDefaultCurrency)
                  .toLowerCase(),
              initialBalance: initialBalance,
              existingWalletPk: ex?.walletPk,
            ),
          );
        }
      }

      for (final w in pdfPayload.wallets) {
        final wName = (w['name'] ?? '').toString().trim();
        if (wName.isEmpty) continue;
        final bal = _readNum(w['initialBalance']);
        ensureW(
          wName,
          currency: w['currency']?.toString(),
          initialBalance: bal,
        );
        aiEnhancedCount++;
      }

      for (final g in pdfPayload.goals) {
        final gName = (g['name'] ?? '').toString().trim();
        final target = (_readNum(g['targetAmount']) ?? 0).abs();
        if (gName.isEmpty || target <= 0) continue;
        final wName = (g['wallet'] ?? '').toString().trim();
        ensureW(wName);
        goals.add(
          ImportedGoalDraft(
            name: gName,
            targetAmount: target,
            currentAmount: (_readNum(g['currentAmount']) ?? 0).abs(),
            isSavingsGoal: g['isSavings'] != false,
            dateCreated: DateTime.now(),
            endDate: parseDateSmart(g['endDate']?.toString() ?? ''),
            walletName: wName.isEmpty ? defaultWalletName : wName,
            enhancedByAi: true,
          ),
        );
        aiEnhancedCount++;
      }

      for (final l in pdfPayload.loans) {
        final lName = (l['name'] ?? '').toString().trim();
        final principal = (_readNum(l['principalAmount']) ?? 0).abs();
        if (lName.isEmpty || principal <= 0) continue;
        final isLent = l['isLent'] == true;
        final wName = (l['wallet'] ?? '').toString().trim();
        ensureW(wName);
        loans.add(
          ImportedLoanDraft(
            name: lName,
            isLent: isLent,
            principalAmount: principal,
            settledAmount: (_readNum(l['settledAmount']) ?? 0).abs(),
            dateCreated:
                parseDateSmart(l['date']?.toString() ?? '') ?? DateTime.now(),
            dueDate: parseDateSmart(l['dueDate']?.toString() ?? ''),
            walletName: wName.isEmpty ? defaultWalletName : wName,
            note: (l['note'] ?? '').toString().trim(),
            categoryName: isLent ? 'Cho vay' : 'Vay nợ',
            enhancedByAi: true,
          ),
        );
        aiEnhancedCount++;
      }

      var rowIdx = 1;
      for (final t in pdfPayload.transactions) {
        final amt = _readNum(t['amount']);
        if (amt == null || amt == 0) continue;
        final title = (t['title'] ?? '').toString().trim();
        final note = (t['note'] ?? '').toString().trim();
        final rawCat = (t['category'] ?? '').toString().trim();
        final wName = (t['wallet'] ?? '').toString().trim();
        ensureW(wName);
        final match = SmartCategoryClassifier.classify(
          rawCategory: rawCat,
          title: title.isEmpty ? note : title,
          note: note,
          isIncome: amt > 0,
          existingCategories: existingCategories,
          associatedTitles: associatedTitles,
          learnedRules: learnedRules,
        );
        transactions.add(
          ImportedTransactionDraft(
            rowIndex: rowIdx++,
            date: parseDateSmart(t['date']?.toString() ?? '') ?? DateTime.now(),
            signedAmount: amt,
            title: title.isNotEmpty
                ? title
                : (note.isNotEmpty ? _shortenTitle(note) : match.categoryName),
            note: note,
            rawCategory: rawCat,
            categoryName: match.categoryName,
            subCategoryName: match.subCategoryName,
            matchedCategoryPk: match.matchedCategoryPk,
            matchedSubCategoryPk: match.matchedSubCategoryPk,
            iconName: match.iconName,
            categoryOrigin: CategoryMatchOrigin.groqAi,
            confidence: math.max(match.confidence, 0.86),
            walletName: wName.isEmpty ? defaultWalletName : wName,
          ),
        );
        aiEnhancedCount++;
      }
    }

    // 2B. Classify & disambiguate ONLY low-confidence or ambiguous-intent rows (deduplicated!)
    final groups = <String, List<ImportedTransactionDraft>>{};
    final signals = <AmbiguousImportSignal>[];
    final signalKeys = <String, int>{};

    for (final tx in transactions) {
      if (tx.confidence >= 0.78 && !tx.ambiguousIntent) continue;
      final sigKey = [
        SmartCategoryClassifier.normalizeVi(tx.title),
        SmartCategoryClassifier.normalizeVi(tx.note),
        SmartCategoryClassifier.normalizeVi(tx.rawCategory),
        tx.signedAmount >= 0 ? '+' : '-',
      ].join('|');
      groups.putIfAbsent(sigKey, () => []).add(tx);
      if (!signalKeys.containsKey(sigKey) && signals.length < 70) {
        final keyId = signals.length + 1;
        signalKeys[sigKey] = keyId;
        signals.add(
          AmbiguousImportSignal(
            keyId: keyId,
            title: tx.title,
            note: tx.note,
            rawCategory: tx.rawCategory,
            signedAmount: tx.signedAmount,
            walletHint: tx.walletName,
          ),
        );
      }
    }

    if (signals.isNotEmpty) {
      aiAttempted = true;
      final aiRes = await groqAssistant.enhanceAmbiguousItems(
        signals: signals,
        expenseCategories: expenseCategories,
        incomeCategories: incomeCategories,
        walletNames: walletNames,
        goalNames: goalNames,
        loanNames: loanNames,
      );
      if (aiRes.warning != null) {
        aiWarning = aiRes.warning;
      }

      if (aiRes.suggestionsById.isNotEmpty) {
        final toPromoteRemove = <ImportedTransactionDraft>{};

        for (final entry in signalKeys.entries) {
          final suggestion = aiRes.suggestionsById[entry.value];
          if (suggestion == null) continue;
          final matchedDrafts = groups[entry.key] ?? const [];

          for (final draft in matchedDrafts) {
            if (suggestion.wallet != null &&
                suggestion.wallet!.trim().isNotEmpty) {
              final wNorm =
                  SmartCategoryClassifier.normalizeVi(suggestion.wallet!);
              if (!wallets.any(
                  (w) => SmartCategoryClassifier.normalizeVi(w.name) == wNorm)) {
                wallets.add(
                  ImportedWalletDraft(
                    name: suggestion.wallet!.trim(),
                    currency: bundle.suggestedDefaultCurrency,
                  ),
                );
              }
              draft.walletName = suggestion.wallet!.trim();
            }

            if (suggestion.kind == 'goal' &&
                suggestion.confidence >= 0.78 &&
                SmartCategoryClassifier.isPlaceholderCategory(draft.rawCategory)) {
              final gName = suggestion.counterparty ??
                  suggestion.cleanTitle ??
                  draft.title;
              final normG = SmartCategoryClassifier.normalizeVi(gName);
              final existingGoal = goals
                  .where((g) => SmartCategoryClassifier.normalizeVi(g.name) == normG)
                  .firstOrNull;
              if (existingGoal != null) {
                existingGoal.currentAmount += draft.signedAmount.abs();
                existingGoal.enhancedByAi = true;
              } else {
                goals.add(
                  ImportedGoalDraft(
                    name: gName,
                    targetAmount: draft.signedAmount.abs(),
                    currentAmount: draft.signedAmount.abs(),
                    isSavingsGoal: true,
                    dateCreated: draft.date,
                    walletName: draft.walletName,
                    enhancedByAi: true,
                  ),
                );
              }
              toPromoteRemove.add(draft);
              aiEnhancedCount++;
              continue;
            }

            if ((suggestion.kind == 'loan_borrowed' ||
                    suggestion.kind == 'loan_lent') &&
                suggestion.confidence >= 0.78 &&
                SmartCategoryClassifier.isPlaceholderCategory(draft.rawCategory)) {
              final isLent = suggestion.kind == 'loan_lent';
              final lName = suggestion.counterparty ??
                  suggestion.cleanTitle ??
                  _extractLoanName(
                    rawObjective: '',
                    title: draft.title,
                    note: draft.note,
                    isLent: isLent,
                  );
              loans.add(
                ImportedLoanDraft(
                  name: lName,
                  isLent: isLent,
                  principalAmount: draft.signedAmount.abs(),
                  dateCreated: draft.date,
                  walletName: draft.walletName,
                  note: draft.note.isNotEmpty ? draft.note : draft.title,
                  categoryName: suggestion.category.isNotEmpty
                      ? suggestion.category
                      : (isLent ? 'Cho vay' : 'Vay nợ'),
                  enhancedByAi: true,
                ),
              );
              toPromoteRemove.add(draft);
              aiEnhancedCount++;
              continue;
            }

            if (suggestion.category.isNotEmpty) {
              final resolved = SmartCategoryClassifier.classify(
                rawCategory: suggestion.category,
                title: suggestion.cleanTitle ?? draft.title,
                note: draft.note,
                isIncome: draft.isIncome,
                existingCategories: existingCategories,
              );
              draft.categoryName = resolved.categoryName;
              draft.subCategoryName = resolved.subCategoryName;
              draft.matchedCategoryPk = resolved.matchedCategoryPk;
              draft.matchedSubCategoryPk = resolved.matchedSubCategoryPk;
              draft.iconName = resolved.iconName;
              draft.categoryOrigin = CategoryMatchOrigin.groqAi;
              draft.confidence = math.max(draft.confidence, suggestion.confidence);
              aiEnhancedCount++;
            }

            if (suggestion.cleanTitle != null &&
                suggestion.cleanTitle!.isNotEmpty &&
                draft.title.length > 35) {
              if (draft.note.isEmpty) draft.note = draft.title;
              draft.title = suggestion.cleanTitle!;
            }
          }
        }

        if (toPromoteRemove.isNotEmpty) {
          transactions.removeWhere(toPromoteRemove.contains);
        }
      }
    }

    return SmartImportBundle(
      sourceKind: bundle.sourceKind,
      sourceLabel: bundle.sourceLabel,
      wallets: wallets,
      goals: goals,
      loans: loans,
      transactions: transactions,
      skippedWarnings: bundle.skippedWarnings,
      rawCsvTable: bundle.rawCsvTable,
      rawPdfText: bundle.rawPdfText,
      aiAttempted: aiAttempted,
      aiEnhancedCount: aiEnhancedCount,
      aiWarning: aiWarning,
      suggestedDefaultCurrency: bundle.suggestedDefaultCurrency,
    );
  }

  static double? _readNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return parseAmountSmart(v.toString());
  }

  static String _detectDelimiter(String text, {String fallback = ','}) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(5)
        .toList();
    if (lines.isEmpty) return fallback;

    var bestDelim = fallback;
    var bestScore = -1;
    for (final delim in const [',', ';', '\t']) {
      var hits = 0;
      for (final line in lines) {
        hits += delim.allMatches(line).length;
      }
      if (hits > bestScore && hits >= lines.length) {
        bestScore = hits;
        bestDelim = delim;
      }
    }
    return bestDelim;
  }

  static List<List<String>> _cleanTableRows(List<List<dynamic>> rawRows) {
    if (rawRows.isEmpty) return const [];
    final stringRows = rawRows
        .map((r) => r.map((c) => c.toString().trim()).toList())
        .where((r) => r.any((c) => c.isNotEmpty))
        .toList();
    if (stringRows.isEmpty) return const [];
    final maxCols = stringRows.fold<int>(
      0,
      (prev, el) => el.length > prev ? el.length : prev,
    );
    return stringRows
        .map((r) => r.length == maxCols
            ? r
            : <String>[...r, ...List<String>.filled(maxCols - r.length, '')])
        .toList();
  }

  static int _findHeaderRowIndex(List<List<String>> table) {
    for (var i = 0; i < math.min(table.length, 15); i++) {
      if (_looksLikeHeaderRow(table[i])) return i;
    }
    for (var i = 0; i < table.length; i++) {
      if (table[i].where((c) => c.isNotEmpty).length >= 2) return i;
    }
    return 0;
  }

  static bool _looksLikeHeaderRow(List<String> row) {
    var score = 0;
    for (final cell in row) {
      final n = SmartCategoryClassifier.normalizeVi(cell);
      if (n.isEmpty) continue;
      if (_headerDateAliases.contains(n) ||
          _headerAmountAliases.contains(n) ||
          _headerDebitAliases.contains(n) ||
          _headerCreditAliases.contains(n) ||
          _headerCategoryAliases.contains(n) ||
          _headerWalletAliases.contains(n) ||
          _headerTitleAliases.contains(n) ||
          _headerNoteAliases.contains(n) ||
          _headerTypeAliases.contains(n)) {
        score++;
      }
    }
    return score >= 2;
  }

  static const _headerDateAliases = {
    'date',
    'formatteddate',
    'date created',
    'datecreated',
    'ngay',
    'ngay tao',
    'ngay giao dich',
    'ngay gd',
    'thoi gian',
    'time',
    'transaction date',
    'posting date',
  };
  static const _headerAmountAliases = {
    'amount',
    'so tien',
    'sotien',
    'gia tri',
    'value',
    'total',
    'tong tien',
    'tien',
  };
  static const _headerDebitAliases = {
    'debit',
    'ghi no',
    'phat sinh no',
    'tien ra',
    'so tien chi',
    'chi',
    'withdrawal',
    'outflow',
  };
  static const _headerCreditAliases = {
    'credit',
    'ghi co',
    'phat sinh co',
    'tien vao',
    'so tien thu',
    'thu',
    'deposit',
    'inflow',
  };
  static const _headerTypeAliases = {
    'type',
    'transaction type',
    'loai',
    'loai giao dich',
    'kind',
    'record type',
  };
  static const _headerIncomeAliases = {'income', 'isincome', 'thu chi', 'direction'};
  static const _headerCategoryAliases = {
    'category',
    'category name',
    'categoryname',
    'danh muc',
    'hang muc',
    'phan loai',
  };
  static const _headerSubCategoryAliases = {
    'subcategory',
    'subcategory name',
    'subcategoryname',
    'danh muc con',
    'nhom con',
  };
  static const _headerTitleAliases = {
    'title',
    'name',
    'tieu de',
    'ten',
    'ten khoan',
    'doi tac',
    'merchant',
    'counterparty',
  };
  static const _headerNoteAliases = {
    'note',
    'notes',
    'ghi chu',
    'description',
    'mo ta',
    'noi dung',
    'dien giai',
    'memo',
    'details',
  };
  static const _headerWalletAliases = {
    'wallet',
    'account',
    'account name',
    'accountname',
    'vi',
    'ten vi',
    'tai khoan',
    'nguon tien',
  };
  static const _headerCurrencyAliases = {'currency', 'tien te', 'don vi', 'ccy'};
  static const _headerObjectiveAliases = {
    'objective',
    'goal',
    'muc tieu',
    'saving goal',
    'khoan no',
  };
  static const _headerTargetAliases = {
    'target',
    'target amount',
    'so tien muc tieu',
    'muc tieu so tien',
    'han muc',
  };
  static const _headerCurrentAliases = {
    'current',
    'saved',
    'da tiet kiem',
    'da tra',
    'settled',
    'tien do',
  };
  static const _headerEndDateAliases = {
    'end date',
    'enddate',
    'due date',
    'duedate',
    'deadline',
    'han',
    'ngay dao han',
    'ngay ket thuc',
  };
  static const _headerPaidAliases = {'paid', 'status', 'trang thai', 'da thanh toan'};
  static const _headerBalanceAliases = {
    'balance',
    'initial balance',
    'opening balance',
    'so du',
    'so du ban dau',
    'so du dau ky',
  };

  static _ColumnIndices _detectColumns(List<String> headers) {
    final c = _ColumnIndices();
    for (var i = 0; i < headers.length; i++) {
      final n = SmartCategoryClassifier.normalizeVi(headers[i]);
      if (n.isEmpty) continue;
      if (c.date == -1 && _headerDateAliases.contains(n)) {
        c.date = i;
      } else if (c.amount == -1 && _headerAmountAliases.contains(n)) {
        c.amount = i;
      } else if (c.debit == -1 && _headerDebitAliases.contains(n)) {
        c.debit = i;
      } else if (c.credit == -1 && _headerCreditAliases.contains(n)) {
        c.credit = i;
      } else if (c.type == -1 && _headerTypeAliases.contains(n)) {
        c.type = i;
      } else if (c.income == -1 && _headerIncomeAliases.contains(n)) {
        c.income = i;
      } else if (c.category == -1 && _headerCategoryAliases.contains(n)) {
        c.category = i;
      } else if (c.subCategory == -1 && _headerSubCategoryAliases.contains(n)) {
        c.subCategory = i;
      } else if (c.title == -1 && _headerTitleAliases.contains(n)) {
        c.title = i;
      } else if (c.note == -1 && _headerNoteAliases.contains(n)) {
        c.note = i;
      } else if (c.wallet == -1 && _headerWalletAliases.contains(n)) {
        c.wallet = i;
      } else if (c.currency == -1 && _headerCurrencyAliases.contains(n)) {
        c.currency = i;
      } else if (c.objective == -1 && _headerObjectiveAliases.contains(n)) {
        c.objective = i;
      } else if (c.target == -1 && _headerTargetAliases.contains(n)) {
        c.target = i;
      } else if (c.current == -1 && _headerCurrentAliases.contains(n)) {
        c.current = i;
      } else if (c.endDate == -1 && _headerEndDateAliases.contains(n)) {
        c.endDate = i;
      } else if (c.paid == -1 && _headerPaidAliases.contains(n)) {
        c.paid = i;
      } else if (c.balance == -1 && _headerBalanceAliases.contains(n)) {
        c.balance = i;
      }
    }
    return c;
  }

  static bool _hasAnyRecognizedHeader(_ColumnIndices c) =>
      c.date != -1 ||
      c.amount != -1 ||
      c.debit != -1 ||
      c.credit != -1 ||
      c.title != -1 ||
      c.note != -1;

  static void _copyCols(_ColumnIndices dst, _ColumnIndices src) {
    dst.date = src.date;
    dst.amount = src.amount;
    dst.debit = src.debit;
    dst.credit = src.credit;
    dst.type = src.type;
    dst.income = src.income;
    dst.category = src.category;
    dst.subCategory = src.subCategory;
    dst.title = src.title;
    dst.note = src.note;
    dst.wallet = src.wallet;
    dst.currency = src.currency;
    dst.objective = src.objective;
    dst.target = src.target;
    dst.current = src.current;
    dst.endDate = src.endDate;
    dst.paid = src.paid;
    dst.balance = src.balance;
  }

  static _CsvSectionKind? _detectSectionHeader(String rawText) {
    final norm = SmartCategoryClassifier.normalizeVi(
      rawText.replaceAll(RegExp(r'[=#*\-:]+'), ' '),
    );
    if (norm.isEmpty || norm.length > 48) return null;
    if (norm == 'wallets' ||
        norm == 'accounts' ||
        norm == 'vi' ||
        norm == 'cac vi' ||
        norm == 'tai khoan') {
      return _CsvSectionKind.wallets;
    }
    if (norm == 'goals' ||
        norm == 'objectives' ||
        norm == 'muc tieu' ||
        norm == 'cac muc tieu') {
      return _CsvSectionKind.goals;
    }
    if (norm == 'dang cho no' ||
        norm == 'cho no' ||
        norm == 'cho vay' ||
        norm == 'lent' ||
        norm == 'credit') {
      return _CsvSectionKind.loansLent;
    }
    if (norm == 'dang no' ||
        norm == 'no' ||
        norm == 'vay no' ||
        norm == 'borrowed' ||
        norm == 'debt') {
      return _CsvSectionKind.loansBorrowed;
    }
    if (norm == 'transactions' ||
        norm == 'giao dich' ||
        norm == 'chi tiet' ||
        norm == 'sao ke') {
      return _CsvSectionKind.transactions;
    }
    return null;
  }

  static double? _extractRowSignedAmount({
    required List<String> row,
    required _ColumnIndices cols,
    required String rawType,
    required String rawIncome,
    required bool preferVnd,
  }) {
    String readCol(int idx) =>
        (idx >= 0 && idx < row.length) ? row[idx].trim() : '';

    double? amount;
    if (cols.amount != -1) {
      amount = parseAmountSmart(readCol(cols.amount), preferVnd: preferVnd);
    }

    if ((amount == null || amount == 0) &&
        (cols.debit != -1 || cols.credit != -1)) {
      final debitVal = cols.debit != -1
          ? (parseAmountSmart(readCol(cols.debit), preferVnd: preferVnd)?.abs() ?? 0)
          : 0.0;
      final creditVal = cols.credit != -1
          ? (parseAmountSmart(readCol(cols.credit), preferVnd: preferVnd)?.abs() ?? 0)
          : 0.0;
      if (debitVal > 0 && creditVal == 0) {
        amount = -debitVal;
      } else if (creditVal > 0 && debitVal == 0) {
        amount = creditVal;
      } else if (creditVal != debitVal) {
        amount = creditVal - debitVal;
      }
    }

    if (amount == null) return null;

    // Mint / Cashew explicit polarity flags
    final tNorm = SmartCategoryClassifier.normalizeVi(rawType);
    final incNorm = SmartCategoryClassifier.normalizeVi(rawIncome);
    if (tNorm == 'debit' || tNorm == 'expense' || tNorm == 'chi') {
      amount = -amount.abs();
    } else if (tNorm == 'credit' && !rawType.contains('TransactionSpecialType.')) {
      amount = amount.abs();
    } else if (tNorm == 'income' || tNorm == 'thu') {
      amount = amount.abs();
    } else if (incNorm == 'true' || incNorm == 'thu' || incNorm == '1') {
      amount = amount.abs();
    } else if (incNorm == 'false' || incNorm == 'chi') {
      amount = -amount.abs();
    }
    return amount;
  }

  static _CsvRowKind _classifyCsvRowKind({
    required _CsvSectionKind activeSection,
    required String rawType,
    required String rawCategory,
    required String title,
    required String note,
    required double? signedAmount,
    required double? targetAmount,
    required double? balanceAmount,
  }) {
    final tNorm = SmartCategoryClassifier.normalizeVi(rawType);
    final cNorm = SmartCategoryClassifier.normalizeVi(rawCategory);
    final textNorm = SmartCategoryClassifier.normalizeVi('$title $note');

    // Ignore Cashew special repetitive/upcoming markers only if clearly non-monetary? No, keep!
    if (tNorm == 'wallet' ||
        tNorm == 'account' ||
        tNorm == 'vi' ||
        tNorm == 'tai khoan' ||
        activeSection == _CsvSectionKind.wallets) {
      return _CsvRowKind.wallet;
    }
    if (tNorm == 'goal' ||
        tNorm == 'objective' ||
        tNorm == 'saving goal' ||
        tNorm == 'expense goal' ||
        tNorm == 'muc tieu' ||
        tNorm == 'tiet kiem' ||
        cNorm == 'muc tieu' ||
        activeSection == _CsvSectionKind.goals ||
        (targetAmount != null && targetAmount > 0 && rawType.isEmpty)) {
      return _CsvRowKind.goal;
    }
    if (rawType.contains('TransactionSpecialType.credit') ||
        tNorm == 'lent' ||
        tNorm == 'loan lent' ||
        tNorm == 'loan_lent' ||
        tNorm == 'cho no' ||
        tNorm == 'cho vay' ||
        tNorm == 'dang cho no' ||
        tNorm == 'cho muon' ||
        cNorm == 'cho vay' ||
        cNorm == 'dang cho no' ||
        activeSection == _CsvSectionKind.loansLent) {
      return _CsvRowKind.loanLent;
    }
    if (rawType.contains('TransactionSpecialType.debt') ||
        tNorm == 'borrowed' ||
        tNorm == 'loan borrowed' ||
        tNorm == 'loan_borrowed' ||
        tNorm == 'debt' ||
        tNorm == 'no' ||
        tNorm == 'dang no' ||
        tNorm == 'vay' ||
        tNorm == 'di vay' ||
        tNorm == 'vay no' ||
        cNorm == 'vay no' ||
        cNorm == 'dang no' ||
        activeSection == _CsvSectionKind.loansBorrowed) {
      return _CsvRowKind.loanBorrowed;
    }

    // Also allow Cashew-less heuristic detection when category is blank
    if (SmartCategoryClassifier.isPlaceholderCategory(rawCategory) &&
        signedAmount != null &&
        signedAmount != 0) {
      if (RegExp(r'^(cho\s+\S+.*(vay|muon)|dang cho no|ung truoc cho)\b')
          .hasMatch(textNorm)) {
        return _CsvRowKind.loanLent;
      }
      if (RegExp(r'^(dang no|muon cua|vay cua|vay tien|muon tien)\b')
          .hasMatch(textNorm)) {
        return _CsvRowKind.loanBorrowed;
      }
      if (RegExp(r'^(muc tieu|gop quy|tiet kiem cho)\b').hasMatch(textNorm)) {
        return _CsvRowKind.goal;
      }
    }

    if (signedAmount == null && balanceAmount != null && targetAmount == null) {
      return _CsvRowKind.wallet;
    }

    return _CsvRowKind.transaction;
  }

  static bool _looksLikeAmbiguousLoanOrGoalNote({
    required String title,
    required String note,
    required String rawType,
    required String rawCategory,
  }) {
    if (rawType.isNotEmpty ||
        !SmartCategoryClassifier.isPlaceholderCategory(rawCategory)) {
      return false;
    }
    final n = SmartCategoryClassifier.normalizeVi('$title $note');
    return n.contains('no') ||
        n.contains('vay') ||
        n.contains('muon') ||
        n.contains('tra gop') ||
        n.contains('muc tieu') ||
        n.contains('quy') ||
        n.contains('hoan');
  }

  static bool _inferGoalIsSavings({
    required String rawType,
    required String rawIncome,
    required double? signedAmount,
    required String title,
    required String note,
  }) {
    final t = SmartCategoryClassifier.normalizeVi('$rawType $title $note');
    final inc = SmartCategoryClassifier.normalizeVi(rawIncome);
    if (inc == 'false' || t.contains('expense goal') || t.contains('chi tieu')) {
      return false;
    }
    if (signedAmount != null && signedAmount < 0) return false;
    return true;
  }

  static String _extractLoanName({
    required String rawObjective,
    required String title,
    required String note,
    required bool isLent,
  }) {
    if (rawObjective.trim().isNotEmpty) return rawObjective.trim();
    if (title.trim().isNotEmpty) return title.trim();
    if (note.trim().isNotEmpty) return _shortenTitle(note.trim());
    return isLent ? 'Khoản cho mượn' : 'Khoản đang nợ';
  }

  static bool? _parseBool(String raw) {
    final n = SmartCategoryClassifier.normalizeVi(raw);
    if (n.isEmpty) return null;
    if (n == 'true' || n == '1' || n == 'yes' || n == 'co' || n == 'da tra' || n == 'paid') {
      return true;
    }
    if (n == 'false' || n == '0' || n == 'no' || n == 'chua' || n == 'chua tra') {
      return false;
    }
    return null;
  }

  static String? _detectBankOrWalletFromPdf(List<String> lines) {
    final joined = SmartCategoryClassifier.normalizeVi(lines.take(25).join(' '));
    const banks = <String, String>{
      'vietcombank': 'Vietcombank',
      'vcb': 'Vietcombank',
      'techcombank': 'Techcombank',
      'mb bank': 'MB Bank',
      'mbbank': 'MB Bank',
      'bidv': 'BIDV',
      'vietinbank': 'VietinBank',
      'acb': 'ACB',
      'tpbank': 'TPBank',
      'vpbank': 'VPBank',
      'sacombank': 'Sacombank',
      'vib': 'VIB',
      'hdbank': 'HDBank',
      'momo': 'Ví MoMo',
      'zalopay': 'ZaloPay',
    };
    for (final entry in banks.entries) {
      if (joined.contains(entry.key)) return entry.value;
    }
    return null;
  }

  static double _inferPdfLineSign(double rawVal, String desc) {
    if (rawVal < 0) return rawVal;
    final norm = SmartCategoryClassifier.normalizeVi(desc);
    if (norm.contains('luong') ||
        norm.contains('salary') ||
        norm.contains('hoan tien') ||
        norm.contains('cashback') ||
        norm.contains('nhan chuyen') ||
        norm.contains('tien lai') ||
        norm.contains('refund') ||
        norm.startsWith('nhan ')) {
      return rawVal.abs();
    }
    if (norm.contains('thanh toan') ||
        norm.contains('mua') ||
        norm.contains('pos') ||
        norm.contains('rut tien') ||
        norm.contains('phi ') ||
        norm.contains('chuyen tien') ||
        norm.contains('chuyen khoan') ||
        norm.contains('chi ')) {
      return -rawVal.abs();
    }
    return -rawVal.abs();
  }

  static String _shortenTitle(String text) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= 48) return clean;
    return '${clean.substring(0, 45).trimRight()}...';
  }
}

class _PdfAmountMatch {
  final String raw;
  final double value;
  final int index;

  const _PdfAmountMatch(this.raw, this.value, this.index);
}

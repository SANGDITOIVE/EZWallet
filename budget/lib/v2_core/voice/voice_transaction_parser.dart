import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../database/tables.dart';
import '../../v2_data/parsers/local_category_matcher.dart';
import '../ai/multi_ai_client.dart';
import '../brands/brand_catalog.dart';
import '../stocks/stock_accounting_engine.dart';
import 'voice_brand_learner.dart';
import 'voice_text_cleaner.dart';

enum VoiceTxKind { expense, income, transfer, stockBuy, stockSell }

extension VoiceTxKindX on VoiceTxKind {
  String get directionValue {
    switch (this) {
      case VoiceTxKind.expense:
        return 'expense';
      case VoiceTxKind.income:
        return 'income';
      case VoiceTxKind.transfer:
        return 'transfer';
      case VoiceTxKind.stockBuy:
        return 'stock_buy';
      case VoiceTxKind.stockSell:
        return 'stock_sell';
    }
  }
}

/// Structured stock trade extracted from voice transcript (e.g.
/// "nay tôi mua mã MBB giá 20.500đ 50 cổ bằng tiền BIDV").
class VoiceParsedStockTrade {
  final StockTradeSide side;
  final String symbol;
  final int quantity;
  final int priceVnd;
  final String? securitiesWalletPk;
  final String? fundingWalletPk;

  const VoiceParsedStockTrade({
    required this.side,
    required this.symbol,
    required this.quantity,
    required this.priceVnd,
    this.securitiesWalletPk,
    this.fundingWalletPk,
  });

  bool get isSell => side == StockTradeSide.sell;
}

class VoiceParsedTransaction {
  final VoiceTxKind kind;
  final String title;
  final int amountMinor;
  final String? categoryId;
  final String? walletId;
  final String? toWalletId;
  final String note;
  final String? brandId;
  final String rawTranscript;
  final String cleanedTranscript;
  final bool usedAi;
  final VoiceParsedStockTrade? stockTrade;

  const VoiceParsedTransaction({
    required this.kind,
    required this.title,
    required this.amountMinor,
    this.categoryId,
    this.walletId,
    this.toWalletId,
    this.note = '',
    this.brandId,
    required this.rawTranscript,
    required this.cleanedTranscript,
    this.usedAi = false,
    this.stockTrade,
  });

  bool get isTransfer => kind == VoiceTxKind.transfer;
  bool get isIncome => kind == VoiceTxKind.income;
  bool get isStockTrade =>
      (kind == VoiceTxKind.stockBuy || kind == VoiceTxKind.stockSell) &&
      stockTrade != null;
}

enum VoiceLoanIntent { lent, borrowed, repaid }

class VoiceTransactionParser {
  const VoiceTransactionParser._();

  static final RegExp _transferRegex = RegExp(
    r'(?:^|[\s,.!?;:])(chuyển khoản|chuyển tiền|chuyển|ck|rút tiền|nạp tiền|transfer)(?=$|[\s,.!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _incomeRegex = RegExp(
    r'(?:^|[\s,.!?;:])(nhận lương|lương về|tiền lương|được cho|được tặng|được trả|hoàn tiền|bán được|thu nhập|nhận được|tiền thưởng|lì xì|salary|received|refund|income)(?=$|[\s,.!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _loanLentRegex = RegExp(
    r'(?:^|[\s,.!?;:])(cho\s+(?:[\p{L}\p{N}]+\s+){0,2}(?:vay|mượn|nợ)|cho vay|cho mượn|cho nợ|lent|lend money|loaned)(?=$|[\s,.!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _loanBorrowedRegex = RegExp(
    r'(?:^|[\s,.!?;:])(đi vay|vay nợ|vay tiền|vay|mượn tiền|mượn nợ|mượn|borrowed|borrow)(?=$|[\s,.!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _loanRepaymentRegex = RegExp(
    r'(?:^|[\s,.!?;:])(nợ được trả|trả nợ|đã trả nợ|thu nợ|nhận lại tiền cho vay|nhận lại tiền vay|đã trả lại tiền mượn|trả lại tiền mượn|debt repaid|repay debt)(?=$|[\s,.!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  /// Classifies loan/debt voice intent into lending, borrowing, or repayment/collection.
  static VoiceLoanIntent? detectLoanIntentKind(String transcript) {
    final text = transcript.trim().toLowerCase();
    if (text.isEmpty) return null;
    if (_loanRepaymentRegex.hasMatch(text)) return VoiceLoanIntent.repaid;
    if (_loanLentRegex.hasMatch(text)) return VoiceLoanIntent.lent;
    if (_loanBorrowedRegex.hasMatch(text)) return VoiceLoanIntent.borrowed;
    return null;
  }

  /// Detects loan creation voice intent for `AddObjectivePage`.
  /// Returns `true` when lending (`loans.lent`), `false` when borrowing,
  /// or `null` for non-loan phrases and debt repayments/collections.
  static bool? detectLoanIntent(String transcript) {
    switch (detectLoanIntentKind(transcript)) {
      case VoiceLoanIntent.lent:
        return true;
      case VoiceLoanIntent.borrowed:
        return false;
      case VoiceLoanIntent.repaid:
      case null:
        return null;
    }
  }

  /// 0-token deterministic local parser used both as offline fallback and as
  /// the pre-match hint passed to the online LLM.
  static Future<VoiceParsedTransaction> parseLocal({
    required String rawTranscript,
    required List<TransactionCategory> categories,
    required List<TransactionWallet> wallets,
    required List<MerchantCategoryRuleEntry> learnedRules,
    SharedPreferences? prefs,
    String? fallbackWalletPk,
    Set<String> securitiesWalletPks = const {},
  }) async {
    await BrandCatalogService.instance.ensureLoaded();
    await VoiceBrandLearner.instance.ensureLoaded(prefs);
    final cleaned = VoiceTextCleaner.clean(rawTranscript);
    final lower = cleaned.toLowerCase();

    // 0. Vietnam stock trade detection (highest priority when user mentions ticker + cp/cổ/giá)
    final stockTrade = _tryParseStockTradeLocal(
      cleaned: cleaned,
      lower: lower,
      wallets: wallets,
      securitiesWalletPks: securitiesWalletPks,
      fallbackWalletPk: fallbackWalletPk,
    );
    if (stockTrade != null) {
      final isSell = stockTrade.isSell;
      final gross = stockTrade.quantity * stockTrade.priceVnd;
      return VoiceParsedTransaction(
        kind: isSell ? VoiceTxKind.stockSell : VoiceTxKind.stockBuy,
        title:
            '${isSell ? 'Bán' : 'Mua'} ${stockTrade.quantity} ${stockTrade.symbol}',
        amountMinor: gross,
        walletId: stockTrade.securitiesWalletPk ?? fallbackWalletPk,
        toWalletId: stockTrade.fundingWalletPk,
        note: cleaned,
        rawTranscript: rawTranscript,
        cleanedTranscript: cleaned,
        usedAi: false,
        stockTrade: stockTrade,
      );
    }

    // 1. Direction detection
    final VoiceTxKind kind;
    if (_transferRegex.hasMatch(lower) &&
        RegExp(r'(?:^|[\s,.!?;:])(từ|sang|qua|vào|đến|to|from)(?=$|[\s,.!?;:])',
                caseSensitive: false, unicode: true)
            .hasMatch(lower)) {
      kind = VoiceTxKind.transfer;
    } else if (_incomeRegex.hasMatch(lower)) {
      kind = VoiceTxKind.income;
    } else {
      kind = VoiceTxKind.expense;
    }

    // 2. Amount extraction
    final amountMinor = VoiceTextCleaner.extractAmountVnd(cleaned) ?? 0;

    // 3. Brand matching (0-token: catalog -> self-learned aliases -> Vietnamese phonetics)
    final matchedBrands = BrandCatalogService.instance.suggestForText(
      cleaned,
      preferBanks: false,
      limit: 1,
    );
    BrandItem? brand;
    String? matchedSpokenPhrase;
    String? learnedCategoryPk;
    if (matchedBrands.isNotEmpty) {
      final candidate = matchedBrands.first;
      final normClean = ' ${BrandCatalogService.normalize(cleaned)} ';
      // Only auto-attach brand if it appears as a whole phrase or exact alias
      final keys = [
        candidate.normalizedName,
        candidate.normalizedId,
        ...candidate.normalizedAliases,
      ];
      final hasStrongMatch = keys.any(
        (k) => k.length >= 2 && normClean.contains(' $k '),
      );
      if (hasStrongMatch) {
        brand = candidate;
      }
    }
    if (brand == null) {
      final learnedHit = VoiceBrandLearner.instance.matchInText(cleaned);
      if (learnedHit != null) {
        matchedSpokenPhrase = learnedHit.matchedPhrase;
        learnedCategoryPk = learnedHit.entry.categoryPk;
        if (learnedHit.entry.brandId != null) {
          brand = BrandCatalogService.instance.byId(learnedHit.entry.brandId);
        }
      }
    }

    // 4. Wallet matching (source & optional destination for transfers)
    String? walletId;
    String? toWalletId;
    if (kind == VoiceTxKind.transfer) {
      final pair = _extractTransferWallets(lower, wallets, fallbackWalletPk);
      walletId = pair.$1;
      toWalletId = pair.$2;
    } else {
      walletId = _matchWalletFromText(lower, wallets, fallbackWalletPk);
    }

    // 5. Title & Note extraction
    final titleAndNote = _extractTitleAndNote(
      cleaned: cleaned,
      brand: brand,
      kind: kind,
      matchedSpokenPhrase: matchedSpokenPhrase,
    );
    final title = titleAndNote.$1;
    final note = titleAndNote.$2;

    // 6. Category matching (0-token)
    String? categoryId;
    if (kind != VoiceTxKind.transfer) {
      if (learnedCategoryPk != null &&
          categories.any((c) => c.categoryPk == learnedCategoryPk)) {
        categoryId = learnedCategoryPk;
      }
      if (categoryId == null) {
        final suggestion = LocalCategoryMatcher.suggest(
          merchantOrTitle: title,
          snippet: '$cleaned $note',
          learnedRules: learnedRules,
          userWallets: wallets,
          fallbackWalletPk: walletId ?? fallbackWalletPk,
        );
        if (suggestion != null) {
          categoryId = _mapCategoryHintToRealPk(
            suggestion.categoryId,
            categories,
            isIncome: kind == VoiceTxKind.income,
          );
        }
      }
      categoryId ??= _pickDefaultCategoryPk(
        categories,
        isIncome: kind == VoiceTxKind.income,
      );
    }

    return VoiceParsedTransaction(
      kind: kind,
      title: title,
      amountMinor: amountMinor,
      categoryId: categoryId,
      walletId: walletId ?? fallbackWalletPk,
      toWalletId: toWalletId,
      note: note,
      brandId: brand?.id,
      rawTranscript: rawTranscript,
      cleanedTranscript: cleaned,
      usedAi: false,
    );
  }

  /// Hybrid online parser: runs 0-token local pre-match first, then performs a
  /// single compact JSON call with `maxTokens: 640, temperature: 0.05` so
  /// reasoning/thinking models don't truncate before JSON output.
  static Future<VoiceParsedTransaction> parseOnline({
    required String rawTranscript,
    required List<TransactionCategory> categories,
    required List<TransactionWallet> wallets,
    required List<MerchantCategoryRuleEntry> learnedRules,
    SharedPreferences? prefs,
    MultiAiClient? aiClient,
    String? fallbackWalletPk,
    Set<String> securitiesWalletPks = const {},
  }) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    final local = await parseLocal(
      rawTranscript: rawTranscript,
      categories: categories,
      wallets: wallets,
      learnedRules: learnedRules,
      prefs: sp,
      fallbackWalletPk: fallbackWalletPk,
      securitiesWalletPks: securitiesWalletPks,
    );

    // 0-token fast-path: skip LLM when local deterministic parse is already
    // complete and high-confidence (cuts latency from seconds to ~2ms and saves
    // 100% of AI tokens on clear everyday phrases).
    final cleanedLower = local.cleanedTranscript.toLowerCase();
    final hasCompleteLocalStock = local.stockTrade != null &&
        local.stockTrade!.symbol.isNotEmpty &&
        local.stockTrade!.quantity > 0 &&
        local.stockTrade!.priceVnd > 0;
    final hasCompleteLocalLoan =
        detectLoanIntentKind(cleanedLower) != null && local.amountMinor > 0;
    final wordCount = local.cleanedTranscript
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    final hasStrongBrandFastPath = local.brandId != null &&
        local.amountMinor > 0 &&
        local.kind != VoiceTxKind.transfer &&
        wordCount <= 9;
    if (hasCompleteLocalStock || hasCompleteLocalLoan || hasStrongBrandFastPath) {
      return local;
    }

    final client = aiClient ??
        MultiAiClient.fromPrefs(
          sp,
          timeout: const Duration(seconds: 8),
        );

    if (!client.isConfigured || local.cleanedTranscript.trim().isEmpty) {
      return local;
    }

    final looksLikeStock = local.stockTrade != null ||
        RegExp(
          r'(?:^|[\s,.!?;:])(cổ phiếu|cổ|cp|mã|etf|chứng khoán|lô|khớp)(?=$|[\s,.!?;:])',
          caseSensitive: false,
          unicode: true,
        ).hasMatch(cleanedLower);

    final orderedCats = <TransactionCategory>[
      ...categories.where((c) => c.income == (local.kind == VoiceTxKind.income)),
      ...categories.where((c) => c.income != (local.kind == VoiceTxKind.income)),
    ];
    final catNames = orderedCats
        .take(24)
        .map((c) => '${c.name}${c.income ? "(thu)" : ""}')
        .join(', ');
    final walletNames = wallets.map((w) => w.name).take(12).join(', ');
    final secWalletNames = looksLikeStock
        ? wallets
            .where((w) => securitiesWalletPks.contains(w.walletPk))
            .map((w) => w.name)
            .join(', ')
        : '';
    final brandHint = local.brandId != null
        ? (BrandCatalogService.instance.byId(local.brandId)?.name ??
            local.brandId!)
        : '';

    final learnedHint = local.brandId == null
        ? VoiceBrandLearner.instance.compactPromptHint(maxItems: 6)
        : '';

    final systemPrompt = looksLikeStock
        ? 'Extract ONE Vietnamese tx/stock trade. Fix STT spelling. '
            'JSON only: {"kind":"expense|income|transfer|stock_buy|stock_sell",'
            '"title":"short","amount":int_vnd,"category_name":"exact or empty",'
            '"wallet_name":"exact or empty","to_wallet_name":"exact or empty",'
            '"note":"details","brand_query":"brand or empty",'
            '"stock_symbol":"ticker","stock_qty":int,"stock_price":int_vnd}.'
        : 'Extract ONE Vietnamese personal finance tx. Fix STT spelling & phonetic brands. '
            'JSON only: {"kind":"expense|income|transfer","title":"short",'
            '"amount":int_vnd,"category_name":"exact from list",'
            '"wallet_name":"exact or empty","to_wallet_name":"exact or empty",'
            '"note":"extra details","brand_query":"brand or empty"}.';

    final hintLines = <String>[
      'Text: "${local.cleanedTranscript}"',
      'Cats: [$catNames]',
      'Wallets: [$walletNames]',
      if (secWalletNames.isNotEmpty) 'SecWallets: [$secWalletNames]',
      if (brandHint.isNotEmpty) 'Brand: $brandHint',
      if (local.amountMinor > 0) 'Amt: ${local.amountMinor}',
      if (local.stockTrade != null)
        'Stock: ${local.stockTrade!.side.wireValue} ${local.stockTrade!.symbol} qty=${local.stockTrade!.quantity} price=${local.stockTrade!.priceVnd}',
      if (learnedHint.isNotEmpty) 'LearnedBrands: $learnedHint',
    ];
    final userPrompt = hintLines.join('\n');

    try {
      final res = await client.postJsonCompletion(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
        temperature: 0.0,
        // Keep >= 640 so default reasoning models (gpt-oss-120b, gemini-2.5-flash-lite)
        // never truncate JSON before finishing thinking tokens.
        maxTokens: 640,
      );

      final json = res.json;
      final kindStr = (json['kind'] ?? '').toString().toLowerCase().trim();
      final VoiceTxKind kind;
      if (kindStr == 'stock_buy') {
        kind = VoiceTxKind.stockBuy;
      } else if (kindStr == 'stock_sell') {
        kind = VoiceTxKind.stockSell;
      } else if (kindStr == 'transfer') {
        kind = VoiceTxKind.transfer;
      } else if (kindStr == 'income') {
        kind = VoiceTxKind.income;
      } else if (kindStr == 'expense') {
        kind = VoiceTxKind.expense;
      } else {
        kind = local.kind;
      }

      if (kind == VoiceTxKind.stockBuy || kind == VoiceTxKind.stockSell) {
        final rawSym = (json['stock_symbol'] ?? '').toString().trim();
        final symbol = rawSym.isNotEmpty
            ? normalizeVnTickerAlias(rawSym)
            : (local.stockTrade?.symbol ?? '');
        final aiQty = _parseJsonInt(json['stock_qty']) ?? 0;
        final aiPrice = _parseJsonInt(json['stock_price']) ?? 0;
        final qty = aiQty > 0 ? aiQty : (local.stockTrade?.quantity ?? 0);
        final price = aiPrice > 0 ? aiPrice : (local.stockTrade?.priceVnd ?? 0);
        if (symbol.isNotEmpty) {
          final isSell = kind == VoiceTxKind.stockSell;
          final matchedAiWallet = _matchWalletByName(
            (json['wallet_name'] ?? '').toString().trim(),
            wallets,
          );
          final matchedAiToWallet = _matchWalletByName(
            (json['to_wallet_name'] ?? '').toString().trim(),
            wallets,
          );
          String? secPk = local.stockTrade?.securitiesWalletPk;
          String? fundPk = local.stockTrade?.fundingWalletPk;
          for (final candidate in [matchedAiWallet, matchedAiToWallet]) {
            if (candidate == null) continue;
            if (securitiesWalletPks.contains(candidate)) {
              secPk = candidate;
            } else {
              fundPk ??= candidate;
            }
          }
          secPk ??= securitiesWalletPks.isNotEmpty
              ? securitiesWalletPks.first
              : fallbackWalletPk;
          final st = VoiceParsedStockTrade(
            side: isSell ? StockTradeSide.sell : StockTradeSide.buy,
            symbol: symbol,
            quantity: qty,
            priceVnd: price,
            securitiesWalletPk: secPk,
            fundingWalletPk: fundPk == secPk ? null : fundPk,
          );
          return VoiceParsedTransaction(
            kind: kind,
            title: '${isSell ? 'Bán' : 'Mua'} $qty $symbol',
            amountMinor: qty * price,
            walletId: secPk,
            toWalletId: st.fundingWalletPk,
            note: local.cleanedTranscript,
            rawTranscript: rawTranscript,
            cleanedTranscript: local.cleanedTranscript,
            usedAi: true,
            stockTrade: st,
          );
        }
      }

      final aiTitle = (json['title'] ?? '').toString().trim();
      final aiNote = (json['note'] ?? '').toString().trim();
      final aiAmount = _parseJsonInt(json['amount']);
      final amountMinor = (aiAmount != null && aiAmount > 0)
          ? aiAmount
          : local.amountMinor;

      final aiCatName = (json['category_name'] ?? '').toString().trim();
      final aiWalletName = (json['wallet_name'] ?? '').toString().trim();
      final aiToWalletName = (json['to_wallet_name'] ?? '').toString().trim();
      final aiBrandQuery = (json['brand_query'] ?? '').toString().trim();

      String? brandId = local.brandId;
      if (aiBrandQuery.isNotEmpty) {
        final suggested = BrandCatalogService.instance.suggestForText(
          aiBrandQuery,
          preferBanks: false,
          limit: 1,
        );
        if (suggested.isNotEmpty) {
          final normQ = BrandCatalogService.normalize(aiBrandQuery);
          final b = suggested.first;
          if (b.normalizedName.contains(normQ) ||
              normQ.contains(b.normalizedName) ||
              b.normalizedAliases.any((a) => a == normQ || normQ.contains(a))) {
            brandId = b.id;
          }
        }
      }

      final resolvedWalletId = _matchWalletByName(aiWalletName, wallets) ??
          local.walletId ??
          fallbackWalletPk;
      final resolvedToWalletId = kind == VoiceTxKind.transfer
          ? (_matchWalletByName(aiToWalletName, wallets) ?? local.toWalletId)
          : null;

      String? resolvedCatId = local.categoryId;
      if (kind != VoiceTxKind.transfer && aiCatName.isNotEmpty) {
        resolvedCatId = _matchCategoryByName(
              aiCatName,
              categories,
              isIncome: kind == VoiceTxKind.income,
            ) ??
            local.categoryId;
      }

      return VoiceParsedTransaction(
        kind: kind,
        title: aiTitle.isNotEmpty ? aiTitle : local.title,
        amountMinor: amountMinor,
        categoryId: resolvedCatId,
        walletId: resolvedWalletId,
        toWalletId: resolvedToWalletId,
        note: aiNote.isNotEmpty ? aiNote : local.note,
        brandId: brandId,
        rawTranscript: rawTranscript,
        cleanedTranscript: local.cleanedTranscript,
        usedAi: true,
      );
    } catch (_) {
      return local;
    }
  }

  /// Deterministic offline extractor for spoken Vietnam stock trades, e.g.:
  /// - "nay tôi mua mã MBB giá 20.500đ 50 cổ bằng tiền BIDV"
  /// - "bán 100 cổ phiếu FPT giá 132.5 chuyển về Vietcombank"
  static VoiceParsedStockTrade? _tryParseStockTradeLocal({
    required String cleaned,
    required String lower,
    required List<TransactionWallet> wallets,
    required Set<String> securitiesWalletPks,
    String? fallbackWalletPk,
  }) {
    final hasBuy = RegExp(
      r'(?:^|[\s,.!?;:])(mua|khớp mua|vào lệnh mua)(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    ).hasMatch(lower);
    final hasSell = RegExp(
      r'(?:^|[\s,.!?;:])(bán|khớp bán|chốt lời|cắt lỗ|vào lệnh bán)(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    ).hasMatch(lower);
    if (!hasBuy && !hasSell) return null;

    final hasStockCue = RegExp(
      r'(?:^|[\s,.!?;:])(cổ phiếu|cổ|cp|mã|etf|chứng khoán|lô|khớp)(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    ).hasMatch(lower);
    if (!hasStockCue) return null;

    final isSell = hasSell && !hasBuy;
    final side = isSell ? StockTradeSide.sell : StockTradeSide.buy;

    // 1. Ticker symbol extraction
    const stopWords = {
      'MUA', 'BAN', 'GIA', 'CO', 'CP', 'MA', 'CUA', 'VAO', 'RA', 'TU', 'BANG',
      'TIEN', 'SANG', 'QUA', 'VE', 'DEN', 'NAY', 'HOM', 'TOI', 'MINH', 'VUA',
      'MOI', 'THI', 'VOI', 'HET', 'TON', 'MAT', 'LO', 'ETF', 'CK', 'CHO', 'DA',
      'DUOC', 'KHOANG', 'TAM', 'NGHIN', 'NGAN', 'TRIEU', 'DONG', 'VND',
    };
    String symbol = '';
    final explicitTicker = RegExp(
      r'(?:mã|cổ phiếu|chứng chỉ quỹ|etf)\s+([A-Za-z][A-Za-z0-9]{2,9})\b',
      caseSensitive: false,
      unicode: true,
    ).firstMatch(cleaned);
    if (explicitTicker != null) {
      final candidate = explicitTicker.group(1)!.toUpperCase();
      if (!stopWords.contains(candidate)) {
        symbol = normalizeVnTickerAlias(candidate);
      }
    }
    if (symbol.isEmpty) {
      final tokens = RegExp(r'\b([A-Z][A-Z0-9]{2,8})\b').allMatches(cleaned);
      for (final m in tokens) {
        final c = m.group(1)!.toUpperCase();
        if (stopWords.contains(c)) continue;
        // Skip bank wallet names like BIDV/MB/VCB when preceded by "bằng tiền/từ/về"
        final before = cleaned
            .substring(m.start > 18 ? m.start - 18 : 0, m.start)
            .toLowerCase();
        if (RegExp(r'(bằng tiền|bằng|từ|về|sang|qua)\s*$').hasMatch(before)) {
          continue;
        }
        symbol = normalizeVnTickerAlias(c);
        break;
      }
    }
    if (symbol.isEmpty) return null;

    // 2. Price extraction (VND per share)
    int priceVnd = 0;
    final priceMatch = RegExp(
      r'giá\s+(\d{1,3}(?:[.,]\d{3})+|\d+(?:[.,]\d+)?)\s*(đ|đồng|vnd|d|k|nghìn|ngàn|tr|triệu)?',
      caseSensitive: false,
      unicode: true,
    ).firstMatch(lower);
    if (priceMatch != null) {
      final rawNum = priceMatch.group(1)!;
      final unit = (priceMatch.group(2) ?? '').toLowerCase();
      if (RegExp(r'^\d{1,3}(?:[.,]\d{3})+$').hasMatch(rawNum)) {
        priceVnd = int.tryParse(rawNum.replaceAll(RegExp(r'[.,]'), '')) ?? 0;
      } else {
        final d = double.tryParse(rawNum.replaceAll(',', '.')) ?? 0.0;
        if (unit == 'k' || unit == 'nghìn' || unit == 'ngàn') {
          priceVnd = (d * 1000).round();
        } else if (unit == 'tr' || unit == 'triệu') {
          priceVnd = (d * 1000000).round();
        } else if (d > 0 && d < 500) {
          // Common VN stock shorthand: "giá 20.5" -> 20,500 VND
          priceVnd = (d * 1000).round();
        } else {
          priceVnd = d.round();
        }
      }
    }

    // 3. Quantity extraction
    int quantity = 0;
    final qtyLot = RegExp(
      r'(\d+)\s*lô(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    ).firstMatch(lower);
    if (qtyLot != null) {
      quantity = (int.tryParse(qtyLot.group(1)!) ?? 0) * 100;
    } else {
      final qtyMatch = RegExp(
        r'(\d{1,3}(?:[.,]\d{3})*|\d+)\s*(?:cổ phiếu|cổ|cp)(?=$|[\s,.!?;:])',
        caseSensitive: false,
        unicode: true,
      ).firstMatch(lower);
      if (qtyMatch != null) {
        quantity =
            int.tryParse(qtyMatch.group(1)!.replaceAll(RegExp(r'[.,]'), '')) ??
                0;
      } else {
        final qtyBefore = RegExp(
          r'(?:số lượng|sl)\s*[:=]?\s*(\d{1,3}(?:[.,]\d{3})*|\d+)',
          caseSensitive: false,
          unicode: true,
        ).firstMatch(lower);
        if (qtyBefore != null) {
          quantity = int.tryParse(
                  qtyBefore.group(1)!.replaceAll(RegExp(r'[.,]'), '')) ??
              0;
        }
      }
    }

    // Require at least symbol + (qty or price) to avoid false positives on regular shopping.
    if (quantity <= 0 && priceVnd <= 0) return null;

    // 4. Identify securities wallet vs funding/destination bank wallet (e.g. "bằng tiền BIDV")
    String? secWalletPk;
    String? fundingWalletPk;

    final secWallets =
        wallets.where((w) => securitiesWalletPks.contains(w.walletPk)).toList();
    final normalWallets = wallets
        .where((w) => !securitiesWalletPks.contains(w.walletPk))
        .toList();

    final normText = BrandCatalogService.normalize(lower);
    for (final w in secWallets) {
      final wn = BrandCatalogService.normalize(w.name);
      if (wn.length >= 2 && normText.contains(wn)) {
        secWalletPk = w.walletPk;
        break;
      }
    }
    secWalletPk ??= (fallbackWalletPk != null &&
            securitiesWalletPks.contains(fallbackWalletPk))
        ? fallbackWalletPk
        : (secWallets.isNotEmpty ? secWallets.first.walletPk : null);

    // Extract explicit funding/destination hint after "bằng tiền|từ|bằng|về|sang|qua"
    final fundCue = RegExp(
      r'(?:bằng tiền|chuyển từ|từ ví|từ tài khoản|từ|bằng|chuyển về|rút về|về ví|về|sang)\s+(.+)$',
      caseSensitive: false,
      unicode: true,
    ).firstMatch(lower);
    final fundSearchText = fundCue?.group(1) ?? lower;
    final normFund = BrandCatalogService.normalize(fundSearchText);
    for (final w in normalWallets) {
      final wn = BrandCatalogService.normalize(w.name);
      if (wn.length >= 2 && normFund.contains(wn)) {
        fundingWalletPk = w.walletPk;
        break;
      }
    }
    if (fundingWalletPk == null && fundCue != null && normalWallets.isNotEmpty) {
      fundingWalletPk = LocalCategoryMatcher.matchExistingWalletPk(
        rawWalletIdOrHint: fundSearchText,
        userWallets: normalWallets,
        fallbackWalletPk: null,
      );
    }

    return VoiceParsedStockTrade(
      side: side,
      symbol: symbol,
      quantity: quantity,
      priceVnd: priceVnd,
      securitiesWalletPk: secWalletPk,
      fundingWalletPk: fundingWalletPk,
    );
  }

  static int? _parseJsonInt(dynamic raw) {
    if (raw is int) return raw.abs();
    if (raw is double) return raw.abs().round();
    if (raw is String) {
      final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isNotEmpty) return int.tryParse(digits);
    }
    return null;
  }

  static (String, String) _extractTitleAndNote({
    required String cleaned,
    required BrandItem? brand,
    required VoiceTxKind kind,
    String? matchedSpokenPhrase,
  }) {
    if (cleaned.isEmpty) {
      return (
        kind == VoiceTxKind.transfer
            ? 'Chuyển tiền'
            : (kind == VoiceTxKind.income ? 'Khoản thu' : 'Giao dịch nhanh'),
        '',
      );
    }

    if (kind == VoiceTxKind.transfer) {
      return ('Chuyển tiền', cleaned);
    }

    // Remove common leading phrasing and trailing amount/wallet hints for clean note
    var working = cleaned
        .replaceAll(
          RegExp(
            r'^(vừa tôi mới|tôi vừa mới|vừa mới|tôi mới|mình mới|mới|vừa)\s+',
            caseSensitive: false,
            unicode: true,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\s+(hết|tốn|mất|trả|thanh toán|bằng)\s+\d.*$',
            caseSensitive: false,
            unicode: true,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\s+(bằng tiền mặt|tiền mặt|chuyển khoản|bằng thẻ)\s*$',
            caseSensitive: false,
            unicode: true,
          ),
          '',
        )
        .trim();

    if (brand != null) {
      // Check if user mentioned items after the brand name (e.g. "đi circle K mua đồ bánh bao, trà sữa")
      final normBrand = brand.normalizedName;
      final brandPattern = RegExp(
        '(?:đi|ở|tại|ghé|mua ở|mua tại)?\\s*${RegExp.escape(brand.name)}\\s*(?:mua đồ|mua|uống|ăn)?\\s*',
        caseSensitive: false,
        unicode: true,
      );
      var notePart = working.replaceFirst(brandPattern, '').trim();
      if (notePart.toLowerCase() == working.toLowerCase()) {
        // Fallback diacritic-insensitive split by brand name token
        final lowerW = working.toLowerCase();
        final idx = lowerW.indexOf(normBrand);
        if (idx >= 0) {
          notePart = working.substring(idx + normBrand.length).trim();
          notePart = notePart
              .replaceFirst(
                RegExp(r'^(mua đồ|mua|uống|ăn)\s+',
                    caseSensitive: false, unicode: true),
                '',
              )
              .trim();
        } else {
          // If matched via phonetic phrase (e.g. "ghờ ét 25" or "g hai mươi lăm"),
          // extract everything after the action verb (mua/uống/ăn) cleanly.
          final verbMatch = RegExp(
            r'(?:^|[\s,.!?;:])(mua đồ|mua|uống|ăn)\s+(.+)$',
            caseSensitive: false,
            unicode: true,
          ).firstMatch(working);
          if (verbMatch != null) {
            notePart = (verbMatch.group(2) ?? '').trim();
          } else if (matchedSpokenPhrase != null &&
              matchedSpokenPhrase.isNotEmpty) {
            notePart = '';
          } else {
            notePart = '';
          }
        }
      }
      // Clean trailing "hết ..." spoken words inside notePart
      notePart = notePart
          .replaceAll(
            RegExp(r'\s*(hết|giá|tổng|hết khoảng).*$',
                caseSensitive: false, unicode: true),
            '',
          )
          .replaceAll(RegExp(r'^[,.\-\s]+|[,.\-\s]+$'), '')
          .trim();

      if (notePart.isNotEmpty) {
        notePart = notePart[0].toUpperCase() + notePart.substring(1);
      }
      final verb = RegExp(r'(?:^|[\s,.!?;:])(uống|cafe|cà phê|trà)(?=$|[\s,.!?;:])',
                  caseSensitive: false, unicode: true)
              .hasMatch(working) &&
          !working.toLowerCase().contains('mua đồ')
          ? 'Mua tại ${brand.name}'
          : 'Mua đồ ${brand.name}';
      return (verb, notePart);
    }

    // No brand matched: use concise title & original cleaned transcript as note
    var shortTitle = working
        .replaceAll(
          RegExp(r'\s*(hết|giá|tổng)\s+.*$',
              caseSensitive: false, unicode: true),
          '',
        )
        .trim();
    if (shortTitle.isEmpty) shortTitle = cleaned;
    if (shortTitle.length > 44) {
      shortTitle = '${shortTitle.substring(0, 44).trim()}…';
    } else {
      shortTitle = shortTitle[0].toUpperCase() + shortTitle.substring(1);
    }
    return (shortTitle, shortTitle == cleaned ? '' : cleaned);
  }

  static (String?, String?) _extractTransferWallets(
    String lower,
    List<TransactionWallet> wallets,
    String? fallbackWalletPk,
  ) {
    final match = RegExp(
      r'từ\s+(.+?)\s+(?:sang|qua|đến|vào)\s+(.+)$',
      caseSensitive: false,
      unicode: true,
    ).firstMatch(lower);
    if (match != null) {
      final fromHint = match.group(1)!.trim();
      final toHint = match.group(2)!.trim();
      final fromId = _matchWalletFromText(fromHint, wallets, fallbackWalletPk);
      final toId = _matchWalletFromText(toHint, wallets, null);
      if (fromId != null && toId != null && fromId != toId) {
        return (fromId, toId);
      }
      return (fromId ?? fallbackWalletPk, toId);
    }
    final single = _matchWalletFromText(lower, wallets, fallbackWalletPk);
    String? other;
    if (wallets.length >= 2 && single != null) {
      other = wallets.firstWhere((w) => w.walletPk != single).walletPk;
    }
    return (single, other);
  }

  static String? _matchWalletFromText(
    String lower,
    List<TransactionWallet> wallets,
    String? fallbackWalletPk,
  ) {
    if (wallets.isEmpty) return fallbackWalletPk;

    // 1. Direct cash keyword
    if (RegExp(r'(?:^|[\s,.!?;:])(tiền mặt|tien mat|cash|ví mặt)(?=$|[\s,.!?;:])',
            caseSensitive: false, unicode: true)
        .hasMatch(lower)) {
      for (final w in wallets) {
        final wn = BrandCatalogService.normalize(w.name);
        if (wn.contains('tien mat') || wn.contains('cash')) {
          return w.walletPk;
        }
      }
    }

    // 2. Direct substring match on real wallet name
    final normText = BrandCatalogService.normalize(lower);
    for (final w in wallets) {
      final wn = BrandCatalogService.normalize(w.name);
      if (wn.length >= 2 && normText.contains(wn)) {
        return w.walletPk;
      }
    }

    // 3. Bank/e-wallet keyword match via LocalCategoryMatcher
    final matched = LocalCategoryMatcher.matchExistingWalletPk(
      rawWalletIdOrHint: lower,
      userWallets: wallets,
      fallbackWalletPk: fallbackWalletPk,
    );
    return matched ?? fallbackWalletPk ?? wallets.first.walletPk;
  }

  static String? _matchWalletByName(
    String name,
    List<TransactionWallet> wallets,
  ) {
    final clean = BrandCatalogService.normalize(name);
    if (clean.isEmpty || wallets.isEmpty) return null;
    for (final w in wallets) {
      if (BrandCatalogService.normalize(w.name) == clean) return w.walletPk;
    }
    for (final w in wallets) {
      final wn = BrandCatalogService.normalize(w.name);
      if (wn.contains(clean) || clean.contains(wn)) return w.walletPk;
    }
    return null;
  }

  static String? _matchCategoryByName(
    String name,
    List<TransactionCategory> categories, {
    required bool isIncome,
  }) {
    final clean = BrandCatalogService.normalize(
      name.replaceAll('(thu)', ''),
    );
    if (clean.isEmpty || categories.isEmpty) return null;
    for (final c in categories) {
      if (BrandCatalogService.normalize(c.name) == clean) return c.categoryPk;
    }
    for (final c in categories) {
      final cn = BrandCatalogService.normalize(c.name);
      if ((cn.contains(clean) || clean.contains(cn)) && c.income == isIncome) {
        return c.categoryPk;
      }
    }
    for (final c in categories) {
      final cn = BrandCatalogService.normalize(c.name);
      if (cn.contains(clean) || clean.contains(cn)) return c.categoryPk;
    }
    return null;
  }

  static String? _mapCategoryHintToRealPk(
    String hint,
    List<TransactionCategory> categories, {
    required bool isIncome,
  }) {
    if (categories.isEmpty) return hint;
    // Exact pk match
    for (final c in categories) {
      if (c.categoryPk == hint) return c.categoryPk;
    }
    final keywordsByHint = <String, List<String>>{
      'groceries': ['mua sam', 'shopping', 'tap hoa', 'groceries', 'sieu thi'],
      'food': ['an uong', 'food', 'dining', 'nha hang'],
      'coffee': ['ca phe', 'coffee', 'do uong', 'drink', 'tra sua'],
      'transport': ['di chuyen', 'giao thong', 'transport', 'xang'],
      'bills': ['hoa don', 'bill', 'tien dien', 'utilities'],
      'refund': ['hoan tien', 'refund'],
      'other': ['khac', 'other'],
    };
    final kws = keywordsByHint[hint] ?? [hint];
    for (final c in categories) {
      if (c.income != isIncome) continue;
      final cn = BrandCatalogService.normalize(c.name);
      if (kws.any((k) => cn.contains(k))) {
        return c.categoryPk;
      }
    }
    return null;
  }

  static String? _pickDefaultCategoryPk(
    List<TransactionCategory> categories, {
    required bool isIncome,
  }) {
    final matching = categories.where((c) => c.income == isIncome).toList();
    if (matching.isNotEmpty) return matching.first.categoryPk;
    return categories.isNotEmpty ? categories.first.categoryPk : null;
  }
}

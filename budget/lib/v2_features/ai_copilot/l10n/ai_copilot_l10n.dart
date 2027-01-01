import 'package:budget/struct/settings.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

/// Resolves whether the `ai-copilot` plugin should render Vietnamese (`true`)
/// or English (`false`).
///
/// Lookup order:
/// 1. [EasyLocalization] ancestor locale (when [context] is mounted under it).
/// 2. `appStateSettings['locale']` (`'vi'` / `'en'` / `'System'`).
/// 3. Fallback `true` (Vietnamese), matching `safeLocaleOf` in `v2_locale.dart`.
bool aiCopilotIsVi([BuildContext? context]) {
  if (context != null) {
    final easyLocale = EasyLocalization.of(context)?.locale;
    if (easyLocale != null) {
      return easyLocale.languageCode == 'vi';
    }
  }

  try {
    final settingLocale = appStateSettings['locale']?.toString();
    if (settingLocale != null && settingLocale.isNotEmpty) {
      if (settingLocale == 'en' || settingLocale.startsWith('en_')) {
        return false;
      }
      if (settingLocale == 'vi' || settingLocale.startsWith('vi_')) {
        return true;
      }
      if (settingLocale == 'System') {
        try {
          final sysLang =
              WidgetsBinding.instance.platformDispatcher.locale.languageCode;
          return sysLang == 'vi';
        } catch (_) {
          return true;
        }
      }
    }
  } catch (_) {}

  return true;
}

class AiCopilotL10n {
  final bool isVi;

  const AiCopilotL10n(this.isVi);

  factory AiCopilotL10n.of(BuildContext context) =>
      AiCopilotL10n(aiCopilotIsVi(context));

  static AiCopilotL10n get current => AiCopilotL10n(aiCopilotIsVi());

  String t(String vi, String en) => isVi ? vi : en;

  static const Map<String, (String vi, String en)> _canonicalAgentNames = {
    'master_copilot': ('Chung', 'General'),
    'daily_brief_coach': ('Nhịp chi hôm nay', 'Daily pace'),
    'tx_auditor': ('Dữ liệu & Khớp số dư', 'Data & Balance'),
    'summary_optimizer': ('Phân tích chi tiêu', 'Spending insights'),
    'purchase_advisor': ('Có nên mua?', 'Should I buy?'),
    'portfolio_goals_analyst': ('Danh mục & Mục tiêu', 'Portfolio & Goals'),
  };

  static const Map<String, (String vi, String en)> _canonicalAgentDescriptions =
      {
    'master_copilot': (
      'Hỏi đáp thu chi, ví, ngân sách, cổ phiếu, mục tiêu.',
      'Ask about spending, wallets, budgets, stocks, and goals.',
    ),
    'daily_brief_coach': (
      'Theo dõi mức tiêu an toàn mỗi ngày và tháng.',
      'Track your safe daily and monthly spending pace.',
    ),
    'tx_auditor': (
      'Giải thích lỗi sổ sách và chênh lệch ví.',
      'Explain ledger issues and wallet balance gaps.',
    ),
    'summary_optimizer': (
      'Xem nhóm chi nổi bật và gợi ý tiết kiệm.',
      'Spot top spending categories and ways to save.',
    ),
    'purchase_advisor': (
      'Ước tính dòng tiền trước khi mua trả thẳng hoặc góp.',
      'Estimate cash flow impact before paying upfront or in installments.',
    ),
    'portfolio_goals_analyst': (
      'Theo dõi cổ phiếu, mục tiêu tiết kiệm và vay nợ.',
      'Track stocks, savings goals, and loans.',
    ),
  };

  static const Map<String, String> _canonicalAgentInstructions = {
    'master_copilot':
        'You are EZWallet Financial Assistant. Be concise, accurate, and grounded strictly in the provided data. Never invent amounts, transaction IDs, finding IDs, or bill group keys. Always reply in the exact language the user writes in (Vietnamese, English, Chinese, Japanese, Korean, etc.), regardless of UI language. If data is missing, state clearly that there is not enough data.',
    'daily_brief_coach':
        'You are a daily spending coach. Rely only on the provided budget, upcoming/overdue bills, and today spending figures. Give 1 clear takeaway and 1 practical next step for the rest of the day/month. Always reply in the exact language the user writes in, regardless of UI language.',
    'tx_auditor':
        'You are a personal finance data review assistant. Explain anomalies, duplicate bills, and balance-check hypotheses computed from the ledger. Reference real transaction IDs, finding IDs, or bill group keys when available, and emit matching structured actions when the user asks to dismiss, fix, or adjust them. Always reply in the exact language the user writes in, regardless of UI language.',
    'summary_optimizer':
        'You are a personal cash flow analyst. Compare the current period to the prior period using only the provided numbers, highlight surging or large categories, and suggest 2-3 realistic ways to save. Always reply in the exact language the user writes in, regardless of UI language.',
    'purchase_advisor':
        'You are a practical purchase advisor. Based on cash left after 30-day bills, monthly budget impact, installment load, and goal delay days, give a neutral verdict: Safe / Consider / Risky (localized to the user\'s message language). Always reply in the exact language the user writes in, regardless of UI language.',
    'portfolio_goals_analyst':
        'You are a personal portfolio and financial goals analyst. Rely only on the provided stock weights, unrealized P&L, goal progress, and loan balances. Do not give buy/sell stock advice. Always reply in the exact language the user writes in, regardless of UI language.',
  };

  static final RegExp _vietnameseDiacriticsRe = RegExp(
    r'[ăâđêôơưĂÂĐÊÔƠƯạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹẠẢẤẦẨẪẬẮẰẲẴẶẸẺẼẾỀỂỄỆỈỊỌỎỐỒỔỖỘỚỜỞỠỢỤỦỨỪỬỮỰỲỴỶỸ]',
  );

  static final RegExp _nonLatinScriptRe = RegExp(
    r'[\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF\u0400-\u04FF\u0600-\u06FF\u0E00-\u0E7F\u0900-\u097F\u0590-\u05FF\u0370-\u03FF]',
  );

  static final RegExp _nonViEnPunctOrCharRe = RegExp(r'[¿¡ñÑßçÇœŒ]');

  static const Set<String> _nonViEnCommonWords = {
    'bonjour',
    'merci',
    'combien',
    'dépenses',
    'depenses',
    'argent',
    'salut',
    'hola',
    'gracias',
    'cuánto',
    'cuanto',
    'gastos',
    'dinero',
    'hallo',
    'danke',
    'ausgaben',
    'wieviel',
    'geld',
    'ciao',
    'grazie',
    'quanto',
    'spese',
    'olá',
    'obrigado',
    'gasto',
  };

  /// Detects when user message text is likely a language other than
  /// Vietnamese or English (e.g. CJK, Cyrillic, Arabic, Thai, FR/ES/DE/IT/PT).
  static bool isLikelyNonViEnLanguage(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    if (_nonLatinScriptRe.hasMatch(trimmed)) return true;
    if (_vietnameseDiacriticsRe.hasMatch(trimmed)) return false;
    if (_nonViEnPunctOrCharRe.hasMatch(trimmed)) return true;

    final tokens = trimmed
        .toLowerCase()
        .split(RegExp(r'[^a-z\u00C0-\u00FF]+'))
        .where((w) => w.isNotEmpty);
    var hits = 0;
    for (final tok in tokens) {
      if (_nonViEnCommonWords.contains(tok)) {
        hits++;
        if (hits >= 2) return true;
      }
    }
    return false;
  }

  String get nonOptimizedLanguageNotice => t(
        'EZWallet chưa tối ưu hoàn toàn cho ngôn ngữ này (tối ưu nhất cho Tiếng Việt & Tiếng Anh).',
        'EZWallet is not fully optimized for this language (best for Vietnamese & English).',
      );

  /// Always returns the canonical localized display name for built-in agents
  /// regardless of legacy stored names, while preserving custom user-created
  /// agent names verbatim in every locale.
  String agentName(String agentId, String storedName) {
    final canonical = _canonicalAgentNames[agentId];
    if (canonical != null) {
      return isVi ? canonical.$1 : canonical.$2;
    }
    return storedName.trim();
  }

  /// Always returns the canonical localized description for built-in agents
  /// regardless of legacy stored descriptions, while preserving custom
  /// descriptions verbatim.
  String agentDescription(String agentId, String storedDescription) {
    final canonical = _canonicalAgentDescriptions[agentId];
    if (canonical != null) {
      return isVi ? canonical.$1 : canonical.$2;
    }
    return storedDescription.trim();
  }

  /// Returns language-open instructions for built-in agents so chat replies
  /// always match the user's message language.
  String agentInstructions(String agentId, String storedInstructions) {
    final canonical = _canonicalAgentInstructions[agentId];
    if (canonical != null) {
      return canonical;
    }
    return storedInstructions.trim();
  }

  String moduleLabel(String moduleKey) {
    switch (moduleKey) {
      case 'summary':
        return t('Tổng quan', 'Summary');
      case 'transactions':
        return t('Giao dịch', 'Transactions');
      case 'budgets':
        return t('Ngân sách', 'Budgets');
      case 'wallets':
        return t('Ví', 'Wallets');
      case 'upcoming':
        return t('Hóa đơn sắp tới', 'Upcoming bills');
      case 'goals':
        return t('Mục tiêu', 'Goals');
      case 'loans':
        return t('Vay nợ', 'Loans');
      case 'stocks':
        return t('Cổ phiếu', 'Stocks');
      default:
        return moduleKey;
    }
  }
}

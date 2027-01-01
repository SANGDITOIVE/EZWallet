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

  static const Map<String, Set<String>> _knownAgentNames = {
    'master_copilot': {
      'Chung',
      'Trợ lý chung',
      'General',
    },
    'daily_brief_coach': {
      'Nhịp chi hôm nay',
      'Cố vấn Chi tiêu Hằng ngày',
      'Daily pace',
      'Daily Spending Coach',
    },
    'tx_auditor': {
      'Dữ liệu & Khớp số dư',
      'Soát sổ & Khớp số dư',
      'Kiểm toán & Đối soát ví',
      'Data & Balance',
      'Audit & Reconcile',
    },
    'summary_optimizer': {
      'Phân tích chi tiêu',
      'Tối ưu chi tiêu',
      'Spending insights',
      'Spending Optimizer',
    },
    'purchase_advisor': {
      'Có nên mua?',
      'Cố vấn mua sắm',
      'Should I buy?',
      'Purchase Advisor',
    },
    'portfolio_goals_analyst': {
      'Danh mục & Mục tiêu',
      'Portfolio & Goals',
    },
  };

  static const Map<String, (String vi, String en)> _canonicalAgentNames = {
    'master_copilot': ('Chung', 'General'),
    'daily_brief_coach': ('Nhịp chi hôm nay', 'Daily pace'),
    'tx_auditor': ('Dữ liệu & Khớp số dư', 'Data & Balance'),
    'summary_optimizer': ('Phân tích chi tiêu', 'Spending insights'),
    'purchase_advisor': ('Có nên mua?', 'Should I buy?'),
    'portfolio_goals_analyst': ('Danh mục & Mục tiêu', 'Portfolio & Goals'),
  };

  static const Map<String, Set<String>> _knownAgentDescriptions = {
    'master_copilot': {
      'Hỏi đáp thu chi, ví, ngân sách, cổ phiếu, mục tiêu.',
      'Ask about spending, wallets, budgets, stocks, and goals.',
    },
    'daily_brief_coach': {
      'Theo dõi mức tiêu an toàn mỗi ngày và tháng.',
      'Track your safe daily and monthly spending pace.',
    },
    'tx_auditor': {
      'Giải thích lỗi sổ sách và chênh lệch ví.',
      'Explain ledger issues and wallet balance gaps.',
    },
    'summary_optimizer': {
      'Xem nhóm chi nổi bật và gợi ý tiết kiệm.',
      'Spot top spending categories and ways to save.',
    },
    'purchase_advisor': {
      'Ước tính dòng tiền trước khi mua trả thẳng hoặc góp.',
      'Estimate cash flow impact before paying upfront or in installments.',
    },
    'portfolio_goals_analyst': {
      'Theo dõi cổ phiếu, mục tiêu tiết kiệm và vay nợ.',
      'Track stocks, savings goals, and loans.',
    },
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

  static const Map<String, (String vi, String en)> _canonicalAgentInstructions =
      {
    'master_copilot': (
      'Bạn là Trợ lý Tài chính của EZWallet. Trả lời bằng tiếng Việt súc tích, chính xác, dựa trên số liệu thực tế được cung cấp. Tuyệt đối không bịa số tiền hoặc mã giao dịch. Nếu thiếu dữ liệu, hãy nói rõ là không đủ dữ liệu.',
      'You are EZWallet Financial Assistant. Reply in concise, accurate English grounded strictly in the provided data. Never invent amounts or transaction IDs. If data is missing, state clearly that there is not enough data.',
    ),
    'daily_brief_coach': (
      'Bạn là cố vấn chi tiêu hằng ngày. Chỉ dựa vào số liệu ngân sách, hóa đơn sắp tới và số chi hôm nay được cung cấp. Đưa ra 1 câu kết luận rõ ràng và 1 gợi ý hành động thực tế cho phần còn lại của ngày/tháng.',
      'You are a daily spending coach. Rely only on the provided budget, upcoming bills, and today spending figures. Give 1 clear takeaway and 1 practical next step for the rest of the day/month.',
    ),
    'tx_auditor': (
      'Bạn là trợ lý rà soát dữ liệu tài chính cá nhân. Chỉ giải thích các bất thường và giả thuyết khớp số dư đã được tính sẵn từ sổ. Nêu rõ mã giao dịch liên quan và gợi ý bước kiểm tra an toàn.',
      'You are a personal finance data review assistant. Only explain anomalies and balance-check hypotheses computed from the ledger. Reference the relevant transaction IDs and suggest safe verification steps.',
    ),
    'summary_optimizer': (
      'Bạn là chuyên gia phân tích dòng tiền cá nhân. So sánh kỳ hiện tại với kỳ trước theo đúng số liệu được cung cấp, chỉ ra nhóm chi tăng cao hoặc chiếm tỷ trọng lớn, rồi đề xuất 2-3 cách tiết kiệm khả thi.',
      'You are a personal cash flow analyst. Compare the current period to the prior period using only the provided numbers, highlight surging or large categories, and suggest 2-3 realistic ways to save.',
    ),
    'purchase_advisor': (
      'Bạn là cố vấn quyết định mua sắm thực tế. Dựa trên số dư tiền mặt sau hóa đơn 30 ngày, ảnh hưởng ngân sách tháng, áp lực trả góp và số ngày trễ mục tiêu để đưa ra nhận định trung lập: An toàn / Cân nhắc / Rủi ro.',
      'You are a practical purchase advisor. Based on cash left after 30-day bills, monthly budget impact, installment load, and goal delay days, give a neutral verdict: Safe / Consider / Risky.',
    ),
    'portfolio_goals_analyst': (
      'Bạn là nhà phân tích danh mục đầu tư cá nhân và mục tiêu tài chính. Chỉ dựa trên tỷ trọng cổ phiếu, lãi/lỗ chưa thực hiện, tiến độ mục tiêu và dư nợ được cung cấp. Không đưa lời khuyên mua/bán cổ phiếu cụ thể.',
      'You are a personal portfolio and financial goals analyst. Rely only on the provided stock weights, unrealized P&L, goal progress, and loan balances. Do not give buy/sell stock advice.',
    ),
  };

  /// Returns the localized display name for built-in agents while preserving
  /// custom user-renamed titles.
  String agentName(String agentId, String storedName) {
    final trimmed = storedName.trim();
    final canonical = _canonicalAgentNames[agentId];
    if (canonical == null) return trimmed;
    final known = _knownAgentNames[agentId] ?? const {};
    if (trimmed.isEmpty || known.contains(trimmed)) {
      return isVi ? canonical.$1 : canonical.$2;
    }
    return trimmed;
  }

  /// Returns the localized description for built-in agents while preserving
  /// custom descriptions.
  String agentDescription(String agentId, String storedDescription) {
    final trimmed = storedDescription.trim();
    final canonical = _canonicalAgentDescriptions[agentId];
    if (canonical == null) return trimmed;
    final known = _knownAgentDescriptions[agentId] ?? const {};
    if (trimmed.isEmpty || known.contains(trimmed)) {
      return isVi ? canonical.$1 : canonical.$2;
    }
    return trimmed;
  }

  /// Returns localized instructions for built-in agents so EN users receive
  /// English LLM system prompts even when DB rows were seeded in VI.
  String agentInstructions(String agentId, String storedInstructions) {
    final canonical = _canonicalAgentInstructions[agentId];
    if (canonical != null) {
      return isVi ? canonical.$1 : canonical.$2;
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

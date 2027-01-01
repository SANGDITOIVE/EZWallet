enum EzWidgetTheme {
  light('light'),
  dark('dark');

  final String id;
  const EzWidgetTheme(this.id);

  static EzWidgetTheme fromId(String? id) {
    final normalized = id?.toLowerCase();
    if (normalized == 'dark' || normalized == 'night') {
      return EzWidgetTheme.dark;
    }
    return EzWidgetTheme.light;
  }
}

enum EzWidgetType {
  addTransaction(
    id: 'add_transaction',
    providerClass: 'PlusWidgetProvider',
    cellsWidth: 1,
    cellsHeight: 1,
    titleKey: 'w_add_tx',
    sizeGroupKey: 'w_size_1x1',
  ),
  transfer(
    id: 'transfer',
    providerClass: 'TransferWidgetProvider',
    cellsWidth: 1,
    cellsHeight: 1,
    titleKey: 'w_transfer',
    sizeGroupKey: 'w_size_1x1',
  ),
  todaySpending(
    id: 'today_spending',
    providerClass: 'TodaySpendingWidgetProvider',
    cellsWidth: 1,
    cellsHeight: 1,
    titleKey: 'w_today',
    sizeGroupKey: 'w_size_1x1',
  ),
  shortcuts(
    id: 'shortcuts',
    providerClass: 'ShortcutsWidgetProvider',
    cellsWidth: 2,
    cellsHeight: 1,
    titleKey: 'w_shortcut_actions',
    sizeGroupKey: 'w_size_2x1',
  ),
  netWorth(
    id: 'net_worth',
    providerClass: 'NetWorthWidgetProvider',
    cellsWidth: 2,
    cellsHeight: 1,
    titleKey: 'w_net_worth',
    sizeGroupKey: 'w_size_2x1',
  ),
  incomeExpense(
    id: 'income_expense',
    providerClass: 'IncomeExpenseWidgetProvider',
    cellsWidth: 3,
    cellsHeight: 1,
    titleKey: 'w_month_inout',
    sizeGroupKey: 'w_size_3x1',
  ),
  budget(
    id: 'budget',
    providerClass: 'BudgetWidgetProvider',
    cellsWidth: 2,
    cellsHeight: 2,
    titleKey: 'w_budget_month',
    sizeGroupKey: 'w_size_2x2',
  ),
  categories(
    id: 'categories',
    providerClass: 'CategoriesWidgetProvider',
    cellsWidth: 2,
    cellsHeight: 2,
    titleKey: 'w_categories',
    sizeGroupKey: 'w_size_2x2',
  ),
  loans(
    id: 'loans',
    providerClass: 'LoansWidgetProvider',
    cellsWidth: 2,
    cellsHeight: 2,
    titleKey: 'w_loans',
    sizeGroupKey: 'w_size_2x2',
  ),
  savingsGoal(
    id: 'savings_goal',
    providerClass: 'SavingsGoalWidgetProvider',
    cellsWidth: 2,
    cellsHeight: 2,
    titleKey: 'w_goal',
    sizeGroupKey: 'w_size_2x2',
  ),
  weeklySpending(
    id: 'weekly_spending',
    providerClass: 'WeeklySpendingWidgetProvider',
    cellsWidth: 4,
    cellsHeight: 2,
    titleKey: 'w_weekly',
    sizeGroupKey: 'w_size_4x2',
  ),
  monthlyTrend(
    id: 'monthly_trend',
    providerClass: 'MonthlyTrendWidgetProvider',
    cellsWidth: 4,
    cellsHeight: 2,
    titleKey: 'w_trend',
    sizeGroupKey: 'w_size_4x2',
  ),
  subscriptions(
    id: 'subscriptions',
    providerClass: 'SubscriptionsWidgetProvider',
    cellsWidth: 4,
    cellsHeight: 2,
    titleKey: 'w_subs',
    sizeGroupKey: 'w_size_4x2',
  ),
  dashboard(
    id: 'dashboard',
    providerClass: 'DashboardWidgetProvider',
    cellsWidth: 4,
    cellsHeight: 4,
    titleKey: 'w_dashboard',
    sizeGroupKey: 'w_size_4x4',
  ),
  aiDailyBrief(
    id: 'ai_daily_brief',
    providerClass: 'AiDailyBriefWidgetProvider',
    cellsWidth: 4,
    cellsHeight: 2,
    titleKey: 'w_ai_brief',
    sizeGroupKey: 'w_size_4x2',
  );

  final String id;
  final String providerClass;
  final int cellsWidth;
  final int cellsHeight;
  final String titleKey;
  final String sizeGroupKey;

  const EzWidgetType({
    required this.id,
    required this.providerClass,
    required this.cellsWidth,
    required this.cellsHeight,
    required this.titleKey,
    required this.sizeGroupKey,
  });

  static EzWidgetType? fromId(String? id) {
    for (final w in values) {
      if (w.id == id) return w;
    }
    return null;
  }
}

class WidgetBudgetData {
  final bool hasBudget;
  final String? budgetPk;
  final String name;
  final String title;
  final double usedRaw;
  final double leftRaw;
  final double limitRaw;
  final String usedFormatted;
  final String leftFormatted;
  final String limitFormatted;
  final double percentUsed;
  final bool isOverBudget;

  const WidgetBudgetData({
    required this.hasBudget,
    required this.budgetPk,
    required this.name,
    required this.title,
    required this.usedRaw,
    required this.leftRaw,
    required this.limitRaw,
    required this.usedFormatted,
    required this.leftFormatted,
    required this.limitFormatted,
    required this.percentUsed,
    required this.isOverBudget,
  });

  Map<String, dynamic> toJson() => {
        'hasBudget': hasBudget,
        'budgetPk': budgetPk,
        'name': name,
        'title': title,
        'usedRaw': usedRaw,
        'leftRaw': leftRaw,
        'limitRaw': limitRaw,
        'usedFormatted': usedFormatted,
        'leftFormatted': leftFormatted,
        'limitFormatted': limitFormatted,
        'percentUsed': percentUsed,
        'isOverBudget': isOverBudget,
      };
}

class WidgetCategorySlice {
  final String categoryPk;
  final String name;
  final double amountRaw;
  final String amountFormatted;
  final double percent;
  final String colorHex;
  final String iconName;
  final bool isOther;

  const WidgetCategorySlice({
    required this.categoryPk,
    required this.name,
    required this.amountRaw,
    required this.amountFormatted,
    required this.percent,
    required this.colorHex,
    required this.iconName,
    required this.isOther,
  });

  Map<String, dynamic> toJson() => {
        'categoryPk': categoryPk,
        'name': name,
        'amountRaw': amountRaw,
        'amountFormatted': amountFormatted,
        'percent': percent,
        'colorHex': colorHex,
        'iconName': iconName,
        'isOther': isOther,
      };
}

class WidgetCategoriesData {
  final bool hasData;
  final double totalRaw;
  final String totalFormatted;
  final List<WidgetCategorySlice> slices;

  const WidgetCategoriesData({
    required this.hasData,
    required this.totalRaw,
    required this.totalFormatted,
    required this.slices,
  });

  Map<String, dynamic> toJson() => {
        'hasData': hasData,
        'totalRaw': totalRaw,
        'totalFormatted': totalFormatted,
        'slices': slices.map((s) => s.toJson()).toList(),
      };
}

class WidgetLoansData {
  final bool hasLoans;
  final double owedToYouRaw;
  final double youOweRaw;
  final String owedToYouFormatted;
  final String youOweFormatted;
  final double paidPercent;
  final String remainingFormatted;
  final String? nextDueLabel;
  final int count;

  const WidgetLoansData({
    required this.hasLoans,
    required this.owedToYouRaw,
    required this.youOweRaw,
    required this.owedToYouFormatted,
    required this.youOweFormatted,
    required this.paidPercent,
    required this.remainingFormatted,
    required this.nextDueLabel,
    required this.count,
  });

  Map<String, dynamic> toJson() => {
        'hasLoans': hasLoans,
        'owedToYouRaw': owedToYouRaw,
        'youOweRaw': youOweRaw,
        'owedToYouFormatted': owedToYouFormatted,
        'youOweFormatted': youOweFormatted,
        'paidPercent': paidPercent,
        'remainingFormatted': remainingFormatted,
        'nextDueLabel': nextDueLabel,
        'count': count,
      };
}

class WidgetGoalItem {
  final String objectivePk;
  final String name;
  final double currentRaw;
  final double targetRaw;
  final String currentFormatted;
  final String targetFormatted;
  final double percent;
  final String colorHex;
  final bool isPinned;

  const WidgetGoalItem({
    required this.objectivePk,
    required this.name,
    required this.currentRaw,
    required this.targetRaw,
    required this.currentFormatted,
    required this.targetFormatted,
    required this.percent,
    required this.colorHex,
    required this.isPinned,
  });

  Map<String, dynamic> toJson() => {
        'objectivePk': objectivePk,
        'name': name,
        'currentRaw': currentRaw,
        'targetRaw': targetRaw,
        'currentFormatted': currentFormatted,
        'targetFormatted': targetFormatted,
        'percent': percent,
        'colorHex': colorHex,
        'isPinned': isPinned,
      };
}

class WidgetDayBar {
  final String label;
  final double amountRaw;
  final String amountFormatted;
  final bool isPeak;
  final bool isToday;

  const WidgetDayBar({
    required this.label,
    required this.amountRaw,
    required this.amountFormatted,
    required this.isPeak,
    required this.isToday,
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'amountRaw': amountRaw,
        'amountFormatted': amountFormatted,
        'isPeak': isPeak,
        'isToday': isToday,
      };
}

class WidgetWeeklyData {
  final double totalRaw;
  final double avgRaw;
  final String totalFormatted;
  final String avgFormatted;
  final List<WidgetDayBar> days;

  const WidgetWeeklyData({
    required this.totalRaw,
    required this.avgRaw,
    required this.totalFormatted,
    required this.avgFormatted,
    required this.days,
  });

  Map<String, dynamic> toJson() => {
        'totalRaw': totalRaw,
        'avgRaw': avgRaw,
        'totalFormatted': totalFormatted,
        'avgFormatted': avgFormatted,
        'days': days.map((d) => d.toJson()).toList(),
      };
}

class WidgetTrendPoint {
  final String shortLabel;
  final double incomeRaw;
  final double expenseRaw;
  final double netWorthRaw;

  const WidgetTrendPoint({
    required this.shortLabel,
    required this.incomeRaw,
    required this.expenseRaw,
    required this.netWorthRaw,
  });

  Map<String, dynamic> toJson() => {
        'shortLabel': shortLabel,
        'incomeRaw': incomeRaw,
        'expenseRaw': expenseRaw,
        'netWorthRaw': netWorthRaw,
      };
}

class WidgetTrendData {
  final List<WidgetTrendPoint> months12;
  final String peak3Formatted;
  final String peak6Formatted;
  final String peak12Formatted;

  const WidgetTrendData({
    required this.months12,
    required this.peak3Formatted,
    required this.peak6Formatted,
    required this.peak12Formatted,
  });

  Map<String, dynamic> toJson() => {
        'months12': months12.map((m) => m.toJson()).toList(),
        'peak3Formatted': peak3Formatted,
        'peak6Formatted': peak6Formatted,
        'peak12Formatted': peak12Formatted,
      };
}

class WidgetUpcomingItem {
  final String transactionPk;
  final String name;
  final String dateLabel;
  final double amountRaw;
  final String amountFormatted;
  final bool isOverdue;
  final bool isSubscription;
  final String colorHex;
  final String iconName;
  final String badgeLabel;

  const WidgetUpcomingItem({
    required this.transactionPk,
    required this.name,
    required this.dateLabel,
    required this.amountRaw,
    required this.amountFormatted,
    required this.isOverdue,
    required this.isSubscription,
    required this.colorHex,
    required this.iconName,
    required this.badgeLabel,
  });

  Map<String, dynamic> toJson() => {
        'transactionPk': transactionPk,
        'name': name,
        'dateLabel': dateLabel,
        'amountRaw': amountRaw,
        'amountFormatted': amountFormatted,
        'isOverdue': isOverdue,
        'isSubscription': isSubscription,
        'colorHex': colorHex,
        'iconName': iconName,
        'badgeLabel': badgeLabel,
      };
}

class WidgetRecentTxItem {
  final String transactionPk;
  final String name;
  final String categoryName;
  final double amountRaw;
  final String amountFormatted;
  final bool isIncome;
  final String colorHex;
  final String iconName;

  const WidgetRecentTxItem({
    required this.transactionPk,
    required this.name,
    required this.categoryName,
    required this.amountRaw,
    required this.amountFormatted,
    required this.isIncome,
    required this.colorHex,
    required this.iconName,
  });

  Map<String, dynamic> toJson() => {
        'transactionPk': transactionPk,
        'name': name,
        'categoryName': categoryName,
        'amountRaw': amountRaw,
        'amountFormatted': amountFormatted,
        'isIncome': isIncome,
        'colorHex': colorHex,
        'iconName': iconName,
      };
}

class WidgetAiBriefData {
  final bool pluginActive;
  final bool hasBudget;
  final String statusLevel; // 'ok' | 'warn' | 'over' | 'no_budget' | 'inactive'
  final String slotLabel;
  final String safeDailyFormatted;
  final String todaySpentFormatted;
  final String monthRemainingFormatted;
  final double budgetUsedPct;
  final String headline;
  final String advice;
  final bool usedAi;

  const WidgetAiBriefData({
    required this.pluginActive,
    required this.hasBudget,
    required this.statusLevel,
    required this.slotLabel,
    required this.safeDailyFormatted,
    required this.todaySpentFormatted,
    required this.monthRemainingFormatted,
    required this.budgetUsedPct,
    required this.headline,
    required this.advice,
    this.usedAi = false,
  });

  const WidgetAiBriefData.inactive()
      : pluginActive = false,
        hasBudget = false,
        statusLevel = 'inactive',
        slotLabel = '',
        safeDailyFormatted = '₫0',
        todaySpentFormatted = '₫0',
        monthRemainingFormatted = '₫0',
        budgetUsedPct = 0,
        headline = '',
        advice = '',
        usedAi = false;

  Map<String, dynamic> toJson() => {
        'pluginActive': pluginActive,
        'hasBudget': hasBudget,
        'statusLevel': statusLevel,
        'slotLabel': slotLabel,
        'safeDailyFormatted': safeDailyFormatted,
        'todaySpentFormatted': todaySpentFormatted,
        'monthRemainingFormatted': monthRemainingFormatted,
        'budgetUsedPct': budgetUsedPct,
        'headline': headline,
        'advice': advice,
        'usedAi': usedAi,
      };
}

class WidgetSnapshot {
  final int schemaVersion;
  final int generatedAtMs;
  final String languageCode;
  final String currencySymbol;
  final String maskedAmount;

  final double netWorthRaw;
  final String netWorthFormatted;
  final int netWorthCount;
  final String netWorthCountLabel;
  final double? netWorthMonthChangePct;
  final String? netWorthDeltaLabel;

  final double todaySpentRaw; // negative or 0
  final String todaySpentFormatted; // e.g. "-₫69,000" or "₫0"

  final double monthIncomeRaw;
  final double monthExpenseRaw; // negative or 0
  final double monthBalanceRaw;
  final String monthIncomeFormatted;
  final String monthExpenseFormatted;
  final String monthBalanceFormatted;

  final WidgetBudgetData budget;
  final WidgetCategoriesData categories;
  final WidgetLoansData loans;
  final List<WidgetGoalItem> goals;
  final WidgetWeeklyData weekly;
  final WidgetTrendData trend;
  final List<WidgetUpcomingItem> upcoming;
  final List<WidgetRecentTxItem> recentTransactions;
  final WidgetAiBriefData aiBrief;
  final Map<String, String> strings;

  const WidgetSnapshot({
    this.schemaVersion = 1,
    required this.generatedAtMs,
    required this.languageCode,
    required this.currencySymbol,
    this.maskedAmount = '•••••',
    required this.netWorthRaw,
    required this.netWorthFormatted,
    required this.netWorthCount,
    required this.netWorthCountLabel,
    required this.netWorthMonthChangePct,
    required this.netWorthDeltaLabel,
    required this.todaySpentRaw,
    required this.todaySpentFormatted,
    required this.monthIncomeRaw,
    required this.monthExpenseRaw,
    required this.monthBalanceRaw,
    required this.monthIncomeFormatted,
    required this.monthExpenseFormatted,
    required this.monthBalanceFormatted,
    required this.budget,
    required this.categories,
    required this.loans,
    required this.goals,
    required this.weekly,
    required this.trend,
    required this.upcoming,
    required this.recentTransactions,
    this.aiBrief = const WidgetAiBriefData.inactive(),
    required this.strings,
  });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'generatedAtMs': generatedAtMs,
        'languageCode': languageCode,
        'currencySymbol': currencySymbol,
        'maskedAmount': maskedAmount,
        'netWorthRaw': netWorthRaw,
        'netWorthFormatted': netWorthFormatted,
        'netWorthCount': netWorthCount,
        'netWorthCountLabel': netWorthCountLabel,
        'netWorthMonthChangePct': netWorthMonthChangePct,
        'netWorthDeltaLabel': netWorthDeltaLabel,
        'todaySpentRaw': todaySpentRaw,
        'todaySpentFormatted': todaySpentFormatted,
        'monthIncomeRaw': monthIncomeRaw,
        'monthExpenseRaw': monthExpenseRaw,
        'monthBalanceRaw': monthBalanceRaw,
        'monthIncomeFormatted': monthIncomeFormatted,
        'monthExpenseFormatted': monthExpenseFormatted,
        'monthBalanceFormatted': monthBalanceFormatted,
        'budget': budget.toJson(),
        'categories': categories.toJson(),
        'loans': loans.toJson(),
        'goals': goals.map((g) => g.toJson()).toList(),
        'weekly': weekly.toJson(),
        'trend': trend.toJson(),
        'upcoming': upcoming.map((u) => u.toJson()).toList(),
        'recentTransactions':
            recentTransactions.map((r) => r.toJson()).toList(),
        'aiBrief': aiBrief.toJson(),
        'strings': strings,
      };
}

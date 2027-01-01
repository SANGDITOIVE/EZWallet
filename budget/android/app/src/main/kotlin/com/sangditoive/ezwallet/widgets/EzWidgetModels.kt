package com.sangditoive.ezwallet.widgets

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject

enum class EzWidgetTheme(val id: String) {
    LIGHT("light"),
    DARK("dark");

    companion object {
        fun fromId(id: String?): EzWidgetTheme {
            return when (id?.lowercase()) {
                "dark", "night" -> DARK
                else -> LIGHT
            }
        }
    }
}

enum class EzWidgetType(
    val id: String,
    val providerClassName: String,
    val cellsW: Int,
    val cellsH: Int,
    val tapUri: String,
    val hasGoalPicker: Boolean = false,
    val hasTrendPicker: Boolean = false
) {
    ADD_TRANSACTION(
        id = "add_transaction",
        providerClassName = "com.sangditoive.ezwallet.PlusWidgetProvider",
        cellsW = 1,
        cellsH = 1,
        tapUri = "addTransactionWidget"
    ),
    TRANSFER(
        id = "transfer",
        providerClassName = "com.sangditoive.ezwallet.TransferWidgetProvider",
        cellsW = 1,
        cellsH = 1,
        tapUri = "transferTransactionWidget"
    ),
    TODAY_SPENDING(
        id = "today_spending",
        providerClassName = "com.sangditoive.ezwallet.TodaySpendingWidgetProvider",
        cellsW = 1,
        cellsH = 1,
        tapUri = "ezwallet://transactions"
    ),
    SHORTCUTS(
        id = "shortcuts",
        providerClassName = "com.sangditoive.ezwallet.ShortcutsWidgetProvider",
        cellsW = 2,
        cellsH = 1,
        tapUri = "addTransactionWidget"
    ),
    NET_WORTH(
        id = "net_worth",
        providerClassName = "com.sangditoive.ezwallet.NetWorthWidgetProvider",
        cellsW = 2,
        cellsH = 1,
        tapUri = "netWorthLaunchWidget"
    ),
    INCOME_EXPENSE(
        id = "income_expense",
        providerClassName = "com.sangditoive.ezwallet.IncomeExpenseWidgetProvider",
        cellsW = 3,
        cellsH = 1,
        tapUri = "ezwallet://transactions"
    ),
    BUDGET(
        id = "budget",
        providerClassName = "com.sangditoive.ezwallet.BudgetWidgetProvider",
        cellsW = 2,
        cellsH = 2,
        tapUri = "ezwallet://budgets"
    ),
    CATEGORIES(
        id = "categories",
        providerClassName = "com.sangditoive.ezwallet.CategoriesWidgetProvider",
        cellsW = 2,
        cellsH = 2,
        tapUri = "ezwallet://allspending"
    ),
    LOANS(
        id = "loans",
        providerClassName = "com.sangditoive.ezwallet.LoansWidgetProvider",
        cellsW = 2,
        cellsH = 2,
        tapUri = "ezwallet://loans"
    ),
    SAVINGS_GOAL(
        id = "savings_goal",
        providerClassName = "com.sangditoive.ezwallet.SavingsGoalWidgetProvider",
        cellsW = 2,
        cellsH = 2,
        tapUri = "ezwallet://goals",
        hasGoalPicker = true
    ),
    WEEKLY_SPENDING(
        id = "weekly_spending",
        providerClassName = "com.sangditoive.ezwallet.WeeklySpendingWidgetProvider",
        cellsW = 4,
        cellsH = 2,
        tapUri = "ezwallet://transactions"
    ),
    MONTHLY_TREND(
        id = "monthly_trend",
        providerClassName = "com.sangditoive.ezwallet.MonthlyTrendWidgetProvider",
        cellsW = 4,
        cellsH = 2,
        tapUri = "ezwallet://allspending",
        hasTrendPicker = true
    ),
    SUBSCRIPTIONS(
        id = "subscriptions",
        providerClassName = "com.sangditoive.ezwallet.SubscriptionsWidgetProvider",
        cellsW = 4,
        cellsH = 2,
        tapUri = "ezwallet://subscriptions"
    ),
    DASHBOARD(
        id = "dashboard",
        providerClassName = "com.sangditoive.ezwallet.DashboardWidgetProvider",
        cellsW = 4,
        cellsH = 4,
        tapUri = "ezwallet://home"
    ),
    AI_DAILY_BRIEF(
        id = "ai_daily_brief",
        providerClassName = "com.sangditoive.ezwallet.AiDailyBriefWidgetProvider",
        cellsW = 4,
        cellsH = 2,
        tapUri = "ezwallet://ai-brief"
    );

    companion object {
        fun fromId(id: String?): EzWidgetType? = values().firstOrNull { it.id == id }

        fun fromProviderClass(className: String?): EzWidgetType {
            if (className == "com.sangditoive.ezwallet.NetWorthPlusWidgetProvider") {
                return NET_WORTH
            }
            return values().firstOrNull {
                it.providerClassName == className || it.providerClassName.endsWith(".${className ?: ""}")
            } ?: NET_WORTH
        }
    }
}

data class EzWidgetConfig(
    val theme: EzWidgetTheme = EzWidgetTheme.LIGHT,
    val hideAmounts: Boolean = false,
    val goalPk: String? = null,
    val trendMonths: Int = 6
)

object EzWidgetConfigStore {
    private const val PREFS_NAME = "ezwallet_widget_configs"
    private const val PENDING_PREFIX = "pending_pin_"

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun load(context: Context, appWidgetId: Int): EzWidgetConfig {
        val raw = prefs(context).getString("cfg_$appWidgetId", null)
            ?: return EzWidgetConfig()
        return parse(raw)
    }

    fun hasConfig(context: Context, appWidgetId: Int): Boolean {
        return prefs(context).contains("cfg_$appWidgetId")
    }

    fun save(context: Context, appWidgetId: Int, config: EzWidgetConfig) {
        val obj = JSONObject().apply {
            put("theme", config.theme.id)
            put("hideAmounts", config.hideAmounts)
            put("goalPk", config.goalPk ?: JSONObject.NULL)
            put("trendMonths", config.trendMonths)
        }
        prefs(context).edit().putString("cfg_$appWidgetId", obj.toString()).apply()
    }

    fun delete(context: Context, appWidgetId: Int) {
        prefs(context).edit().remove("cfg_$appWidgetId").apply()
    }

    fun savePendingPin(context: Context, providerShortOrFull: String, config: EzWidgetConfig) {
        val obj = JSONObject().apply {
            put("theme", config.theme.id)
            put("hideAmounts", config.hideAmounts)
            put("goalPk", config.goalPk ?: JSONObject.NULL)
            put("trendMonths", config.trendMonths)
            put("ts", System.currentTimeMillis())
        }
        val simpleName = providerShortOrFull.substringAfterLast('.')
        prefs(context).edit().putString("$PENDING_PREFIX$simpleName", obj.toString()).apply()
    }

    fun consumePendingPinIfUnconfigured(context: Context, appWidgetId: Int, providerClassName: String) {
        if (hasConfig(context, appWidgetId)) return
        val simpleName = providerClassName.substringAfterLast('.')
        val raw = prefs(context).getString("$PENDING_PREFIX$simpleName", null) ?: return
        prefs(context).edit().remove("$PENDING_PREFIX$simpleName").apply()
        val obj = runCatching { JSONObject(raw) }.getOrNull() ?: return
        val ageMs = System.currentTimeMillis() - obj.optLong("ts", 0L)
        if (ageMs in 0..180_000L) {
            save(context, appWidgetId, parse(raw))
        }
    }

    private fun parse(raw: String): EzWidgetConfig {
        return try {
            val obj = JSONObject(raw)
            val goal = if (obj.isNull("goalPk")) null else obj.optString("goalPk", "").takeIf { it.isNotEmpty() }
            val months = obj.optInt("trendMonths", 6).let { if (it == 3 || it == 6 || it == 12) it else 6 }
            EzWidgetConfig(
                theme = EzWidgetTheme.fromId(obj.optString("theme", "light")),
                hideAmounts = obj.optBoolean("hideAmounts", false),
                goalPk = goal,
                trendMonths = months
            )
        } catch (_: Exception) {
            EzWidgetConfig()
        }
    }
}

data class SnapshotBudget(
    val hasBudget: Boolean,
    val budgetPk: String?,
    val name: String,
    val title: String,
    val usedFormatted: String,
    val leftFormatted: String,
    val limitFormatted: String,
    val percentUsed: Double,
    val isOverBudget: Boolean
)

data class SnapshotCategorySlice(
    val name: String,
    val amountRaw: Double,
    val amountFormatted: String,
    val percent: Double,
    val colorHex: String,
    val iconName: String,
    val isOther: Boolean
)

data class SnapshotCategories(
    val hasData: Boolean,
    val totalFormatted: String,
    val slices: List<SnapshotCategorySlice>
)

data class SnapshotLoans(
    val hasLoans: Boolean,
    val owedToYouFormatted: String,
    val youOweFormatted: String,
    val paidPercent: Double,
    val remainingFormatted: String,
    val nextDueLabel: String?
)

data class SnapshotGoal(
    val objectivePk: String,
    val name: String,
    val currentFormatted: String,
    val targetFormatted: String,
    val percent: Double,
    val colorHex: String,
    val isPinned: Boolean
)

data class SnapshotDayBar(
    val label: String,
    val amountRaw: Double,
    val amountFormatted: String,
    val isPeak: Boolean,
    val isToday: Boolean
)

data class SnapshotWeekly(
    val totalFormatted: String,
    val avgFormatted: String,
    val days: List<SnapshotDayBar>
)

data class SnapshotTrendPoint(
    val shortLabel: String,
    val incomeRaw: Double,
    val expenseRaw: Double,
    val netWorthRaw: Double
)

data class SnapshotTrend(
    val months12: List<SnapshotTrendPoint>,
    val peak3Formatted: String,
    val peak6Formatted: String,
    val peak12Formatted: String
)

data class SnapshotUpcomingItem(
    val name: String,
    val dateLabel: String,
    val amountFormatted: String,
    val isOverdue: Boolean,
    val isSubscription: Boolean,
    val colorHex: String,
    val iconName: String,
    val badgeLabel: String
)

data class SnapshotRecentTx(
    val name: String,
    val categoryName: String,
    val amountFormatted: String,
    val isIncome: Boolean,
    val colorHex: String,
    val iconName: String
)

data class SnapshotAiBrief(
    val pluginActive: Boolean,
    val hasBudget: Boolean,
    val statusLevel: String,
    val slotLabel: String,
    val safeDailyFormatted: String,
    val todaySpentFormatted: String,
    val monthRemainingFormatted: String,
    val budgetUsedPct: Double,
    val headline: String,
    val advice: String,
    val usedAi: Boolean
)

data class EzWidgetSnapshot(
    val languageCode: String,
    val currencySymbol: String,
    val maskedAmount: String,
    val netWorthRaw: Double,
    val netWorthFormatted: String,
    val netWorthCountLabel: String,
    val netWorthDeltaLabel: String?,
    val netWorthChangePct: Double?,
    val todaySpentFormatted: String,
    val todaySpentRaw: Double,
    val monthIncomeRaw: Double,
    val monthExpenseRaw: Double,
    val monthIncomeFormatted: String,
    val monthExpenseFormatted: String,
    val monthBalanceFormatted: String,
    val budget: SnapshotBudget,
    val categories: SnapshotCategories,
    val loans: SnapshotLoans,
    val goals: List<SnapshotGoal>,
    val weekly: SnapshotWeekly,
    val trend: SnapshotTrend,
    val upcoming: List<SnapshotUpcomingItem>,
    val recentTransactions: List<SnapshotRecentTx>,
    val aiBrief: SnapshotAiBrief,
    val strings: Map<String, String>
) {
    fun str(key: String): String = strings[key] ?: defaultFallbackString(languageCode, key)

    fun maskIfHidden(value: String, hideAmounts: Boolean): String =
        if (hideAmounts) maskedAmount else value

    companion object {
        private const val SNAPSHOT_KEY = "widget_snapshot_v1"

        fun load(context: Context): EzWidgetSnapshot {
            val prefs = try {
                HomeWidgetPlugin.getData(context)
            } catch (_: Exception) {
                context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
            }
            val rawJson = prefs.getString(SNAPSHOT_KEY, null)
            if (!rawJson.isNullOrBlank()) {
                try {
                    return fromJson(JSONObject(rawJson))
                } catch (_: Exception) {
                }
            }
            return fallbackSnapshot(context, prefs)
        }

        private fun fallbackSnapshot(context: Context, prefs: SharedPreferences): EzWidgetSnapshot {
            val sysLang = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                context.resources.configuration.locales[0]?.language ?: "en"
            } else {
                @Suppress("DEPRECATION")
                context.resources.configuration.locale?.language ?: "en"
            }
            val lang = if (sysLang.startsWith("vi", ignoreCase = true)) "vi" else "en"
            val nwAmount = prefs.getString("netWorthAmount", null) ?: "₫0"
            val nwCount = prefs.getString("netWorthTransactionsNumber", null)
                ?: defaultFallbackString(lang, "w_tx_count").replace("{n}", "0")
            return EzWidgetSnapshot(
                languageCode = lang,
                currencySymbol = "₫",
                maskedAmount = "•••••",
                netWorthRaw = 0.0,
                netWorthFormatted = nwAmount,
                netWorthCountLabel = nwCount,
                netWorthDeltaLabel = null,
                netWorthChangePct = null,
                todaySpentFormatted = "₫0",
                todaySpentRaw = 0.0,
                monthIncomeRaw = 0.0,
                monthExpenseRaw = 0.0,
                monthIncomeFormatted = "₫0",
                monthExpenseFormatted = "₫0",
                monthBalanceFormatted = "₫0",
                budget = SnapshotBudget(false, null, "", defaultFallbackString(lang, "w_budget_month"), "₫0", "₫0", "₫0", 0.0, false),
                categories = SnapshotCategories(false, "₫0", emptyList()),
                loans = SnapshotLoans(false, "₫0", "₫0", 0.0, "₫0", null),
                goals = emptyList(),
                weekly = SnapshotWeekly("₫0", "₫0", emptyList()),
                trend = SnapshotTrend(emptyList(), "", "", ""),
                upcoming = emptyList(),
                recentTransactions = emptyList(),
                aiBrief = SnapshotAiBrief(
                    pluginActive = false,
                    hasBudget = false,
                    statusLevel = "inactive",
                    slotLabel = "",
                    safeDailyFormatted = "₫0",
                    todaySpentFormatted = "₫0",
                    monthRemainingFormatted = "₫0",
                    budgetUsedPct = 0.0,
                    headline = "",
                    advice = "",
                    usedAi = false
                ),
                strings = defaultMap(lang)
            )
        }

        private fun fromJson(obj: JSONObject): EzWidgetSnapshot {
            val lang = obj.optString("languageCode", "en")
            val stringsObj = obj.optJSONObject("strings") ?: JSONObject()
            val stringsMap = HashMap<String, String>()
            val keys = stringsObj.keys()
            while (keys.hasNext()) {
                val k = keys.next()
                stringsMap[k] = stringsObj.optString(k, "")
            }

            val bObj = obj.optJSONObject("budget") ?: JSONObject()
            val budget = SnapshotBudget(
                hasBudget = bObj.optBoolean("hasBudget", false),
                budgetPk = if (bObj.isNull("budgetPk")) null else bObj.optString("budgetPk"),
                name = bObj.optString("name", ""),
                title = bObj.optString("title", defaultFallbackString(lang, "w_budget_month")),
                usedFormatted = bObj.optString("usedFormatted", "₫0"),
                leftFormatted = bObj.optString("leftFormatted", "₫0"),
                limitFormatted = bObj.optString("limitFormatted", "₫0"),
                percentUsed = bObj.optDouble("percentUsed", 0.0),
                isOverBudget = bObj.optBoolean("isOverBudget", false)
            )

            val cObj = obj.optJSONObject("categories") ?: JSONObject()
            val cArr = cObj.optJSONArray("slices") ?: JSONArray()
            val slices = mutableListOf<SnapshotCategorySlice>()
            for (i in 0 until cArr.length()) {
                val s = cArr.optJSONObject(i) ?: continue
                slices.add(
                    SnapshotCategorySlice(
                        name = s.optString("name", ""),
                        amountRaw = s.optDouble("amountRaw", 0.0),
                        amountFormatted = s.optString("amountFormatted", "₫0"),
                        percent = s.optDouble("percent", 0.0),
                        colorHex = s.optString("colorHex", "#4D96FF"),
                        iconName = s.optString("iconName", ""),
                        isOther = s.optBoolean("isOther", false)
                    )
                )
            }
            val categories = SnapshotCategories(
                hasData = cObj.optBoolean("hasData", false),
                totalFormatted = cObj.optString("totalFormatted", "₫0"),
                slices = slices
            )

            val lObj = obj.optJSONObject("loans") ?: JSONObject()
            val loans = SnapshotLoans(
                hasLoans = lObj.optBoolean("hasLoans", false),
                owedToYouFormatted = lObj.optString("owedToYouFormatted", "₫0"),
                youOweFormatted = lObj.optString("youOweFormatted", "₫0"),
                paidPercent = lObj.optDouble("paidPercent", 0.0),
                remainingFormatted = lObj.optString("remainingFormatted", "₫0"),
                nextDueLabel = if (lObj.isNull("nextDueLabel")) null else lObj.optString("nextDueLabel").takeIf { it.isNotEmpty() }
            )

            val gArr = obj.optJSONArray("goals") ?: JSONArray()
            val goals = mutableListOf<SnapshotGoal>()
            for (i in 0 until gArr.length()) {
                val g = gArr.optJSONObject(i) ?: continue
                goals.add(
                    SnapshotGoal(
                        objectivePk = g.optString("objectivePk", ""),
                        name = g.optString("name", ""),
                        currentFormatted = g.optString("currentFormatted", "₫0"),
                        targetFormatted = g.optString("targetFormatted", "₫0"),
                        percent = g.optDouble("percent", 0.0),
                        colorHex = g.optString("colorHex", "#0075DE"),
                        isPinned = g.optBoolean("isPinned", false)
                    )
                )
            }

            val wObj = obj.optJSONObject("weekly") ?: JSONObject()
            val wArr = wObj.optJSONArray("days") ?: JSONArray()
            val dayBars = mutableListOf<SnapshotDayBar>()
            for (i in 0 until wArr.length()) {
                val d = wArr.optJSONObject(i) ?: continue
                dayBars.add(
                    SnapshotDayBar(
                        label = d.optString("label", ""),
                        amountRaw = d.optDouble("amountRaw", 0.0),
                        amountFormatted = d.optString("amountFormatted", "₫0"),
                        isPeak = d.optBoolean("isPeak", false),
                        isToday = d.optBoolean("isToday", false)
                    )
                )
            }
            val weekly = SnapshotWeekly(
                totalFormatted = wObj.optString("totalFormatted", "₫0"),
                avgFormatted = wObj.optString("avgFormatted", "₫0"),
                days = dayBars
            )

            val tObj = obj.optJSONObject("trend") ?: JSONObject()
            val tArr = tObj.optJSONArray("months12") ?: JSONArray()
            val months12 = mutableListOf<SnapshotTrendPoint>()
            for (i in 0 until tArr.length()) {
                val m = tArr.optJSONObject(i) ?: continue
                months12.add(
                    SnapshotTrendPoint(
                        shortLabel = m.optString("shortLabel", ""),
                        incomeRaw = m.optDouble("incomeRaw", 0.0),
                        expenseRaw = m.optDouble("expenseRaw", 0.0),
                        netWorthRaw = m.optDouble("netWorthRaw", 0.0)
                    )
                )
            }
            val trend = SnapshotTrend(
                months12 = months12,
                peak3Formatted = tObj.optString("peak3Formatted", ""),
                peak6Formatted = tObj.optString("peak6Formatted", ""),
                peak12Formatted = tObj.optString("peak12Formatted", "")
            )

            val uArr = obj.optJSONArray("upcoming") ?: JSONArray()
            val upcoming = mutableListOf<SnapshotUpcomingItem>()
            for (i in 0 until uArr.length()) {
                val u = uArr.optJSONObject(i) ?: continue
                upcoming.add(
                    SnapshotUpcomingItem(
                        name = u.optString("name", ""),
                        dateLabel = u.optString("dateLabel", ""),
                        amountFormatted = u.optString("amountFormatted", "₫0"),
                        isOverdue = u.optBoolean("isOverdue", false),
                        isSubscription = u.optBoolean("isSubscription", false),
                        colorHex = u.optString("colorHex", "#0075DE"),
                        iconName = u.optString("iconName", ""),
                        badgeLabel = u.optString("badgeLabel", defaultFallbackString(lang, "w_due_badge"))
                    )
                )
            }

            val rArr = obj.optJSONArray("recentTransactions") ?: JSONArray()
            val recents = mutableListOf<SnapshotRecentTx>()
            for (i in 0 until rArr.length()) {
                val r = rArr.optJSONObject(i) ?: continue
                recents.add(
                    SnapshotRecentTx(
                        name = r.optString("name", ""),
                        categoryName = r.optString("categoryName", ""),
                        amountFormatted = r.optString("amountFormatted", "₫0"),
                        isIncome = r.optBoolean("isIncome", false),
                        colorHex = r.optString("colorHex", "#0075DE"),
                        iconName = r.optString("iconName", "")
                    )
                )
            }

            val aiObj = obj.optJSONObject("aiBrief")
            val aiBrief = if (aiObj != null) {
                SnapshotAiBrief(
                    pluginActive = aiObj.optBoolean("pluginActive", false),
                    hasBudget = aiObj.optBoolean("hasBudget", false),
                    statusLevel = aiObj.optString("statusLevel", "inactive"),
                    slotLabel = aiObj.optString("slotLabel", ""),
                    safeDailyFormatted = aiObj.optString("safeDailyFormatted", "₫0"),
                    todaySpentFormatted = aiObj.optString("todaySpentFormatted", "₫0"),
                    monthRemainingFormatted = aiObj.optString("monthRemainingFormatted", "₫0"),
                    budgetUsedPct = aiObj.optDouble("budgetUsedPct", 0.0),
                    headline = aiObj.optString("headline", ""),
                    advice = aiObj.optString("advice", ""),
                    usedAi = aiObj.optBoolean("usedAi", false)
                )
            } else {
                SnapshotAiBrief(
                    pluginActive = false,
                    hasBudget = false,
                    statusLevel = "inactive",
                    slotLabel = "",
                    safeDailyFormatted = "₫0",
                    todaySpentFormatted = "₫0",
                    monthRemainingFormatted = "₫0",
                    budgetUsedPct = 0.0,
                    headline = "",
                    advice = "",
                    usedAi = false
                )
            }

            return EzWidgetSnapshot(
                languageCode = lang,
                currencySymbol = obj.optString("currencySymbol", "₫"),
                maskedAmount = obj.optString("maskedAmount", "•••••"),
                netWorthRaw = obj.optDouble("netWorthRaw", 0.0),
                netWorthFormatted = obj.optString("netWorthFormatted", "₫0"),
                netWorthCountLabel = obj.optString("netWorthCountLabel", ""),
                netWorthDeltaLabel = if (obj.isNull("netWorthDeltaLabel")) null else obj.optString("netWorthDeltaLabel").takeIf { it.isNotEmpty() },
                netWorthChangePct = if (obj.isNull("netWorthMonthChangePct")) null else obj.optDouble("netWorthMonthChangePct"),
                todaySpentFormatted = obj.optString("todaySpentFormatted", "₫0"),
                todaySpentRaw = obj.optDouble("todaySpentRaw", 0.0),
                monthIncomeRaw = obj.optDouble("monthIncomeRaw", 0.0),
                monthExpenseRaw = obj.optDouble("monthExpenseRaw", 0.0),
                monthIncomeFormatted = obj.optString("monthIncomeFormatted", "₫0"),
                monthExpenseFormatted = obj.optString("monthExpenseFormatted", "₫0"),
                monthBalanceFormatted = obj.optString("monthBalanceFormatted", "₫0"),
                budget = budget,
                categories = categories,
                loans = loans,
                goals = goals,
                weekly = weekly,
                trend = trend,
                upcoming = upcoming,
                recentTransactions = recents,
                aiBrief = aiBrief,
                strings = stringsMap
            )
        }

        private fun defaultMap(lang: String): Map<String, String> =
            if (lang == "vi") mapOf(
                "w_add_tx" to "Thêm giao dịch",
                "w_transfer" to "Chuyển khoản",
                "w_today" to "Chi hôm nay",
                "w_add" to "Thêm",
                "w_scan" to "Quét hóa đơn",
                "w_net_worth" to "Tài sản ròng",
                "w_tx_count" to "{n} giao dịch",
                "w_budget_month" to "Ngân sách",
                "w_used" to "Đã dùng",
                "w_left" to "Còn lại",
                "w_month_inout" to "Thu / Chi tháng này",
                "w_income" to "Thu nhập",
                "w_expense" to "Chi tiêu",
                "w_balance" to "Chênh lệch",
                "w_categories" to "Danh mục chi tiêu",
                "w_total" to "Tổng",
                "w_other" to "Khác",
                "w_loans" to "Khoản vay",
                "w_owed_to_you" to "Người khác nợ bạn",
                "w_you_owe" to "Bạn đang nợ",
                "w_goal" to "Mục tiêu tiết kiệm",
                "w_reached" to "Đạt",
                "w_weekly" to "Chi tiêu tuần",
                "w_avg" to "Trung bình",
                "w_trend" to "Xu hướng tháng",
                "w_subs" to "Đăng ký & Lịch hẹn",
                "w_due_soon" to "Sắp đến hạn",
                "w_dashboard" to "Bảng điều khiển",
                "w_quick_actions" to "Thao tác nhanh",
                "w_recent" to "Giao dịch gần đây",
                "w_history" to "Lịch sử",
                "w_goal_short" to "Mục tiêu",
                "w_this_month" to "tháng này",
                "w_due_badge" to "Đến hạn",
                "w_ai_brief" to "Bản tin AI hằng ngày",
                "w_ai_brief_today_limit" to "Nên tiêu hôm nay",
                "w_ai_brief_month_left" to "Còn lại tháng",
                "w_ai_brief_spent_today" to "Đã chi hôm nay",
                "w_ai_brief_plugin_off" to "Plugin AI Copilot đang tắt — Chạm để mở Kho Plugin",
                "w_ai_brief_empty" to "Đặt ngân sách hoặc hạn mức tháng — Chạm để thiết lập"
            ) else mapOf(
                "w_add_tx" to "Add transaction",
                "w_transfer" to "Transfer",
                "w_today" to "Spent today",
                "w_add" to "Add",
                "w_scan" to "Scan",
                "w_net_worth" to "Net worth",
                "w_tx_count" to "{n} transactions",
                "w_budget_month" to "Budget",
                "w_used" to "Used",
                "w_left" to "Left",
                "w_month_inout" to "This month's income / expense",
                "w_income" to "Income",
                "w_expense" to "Expense",
                "w_balance" to "Balance",
                "w_categories" to "Spending categories",
                "w_total" to "Total",
                "w_other" to "Other",
                "w_loans" to "Loans",
                "w_owed_to_you" to "Owed to you",
                "w_you_owe" to "You owe",
                "w_goal" to "Savings goal",
                "w_reached" to "Reached",
                "w_weekly" to "Weekly spending",
                "w_avg" to "Average",
                "w_trend" to "Monthly trend",
                "w_subs" to "Subscriptions & scheduled",
                "w_due_soon" to "Due soon",
                "w_dashboard" to "Dashboard",
                "w_quick_actions" to "Quick actions",
                "w_recent" to "Recent transactions",
                "w_history" to "History",
                "w_goal_short" to "Goal",
                "w_this_month" to "this month",
                "w_due_badge" to "Due",
                "w_ai_brief" to "AI Daily Brief",
                "w_ai_brief_today_limit" to "Safe today",
                "w_ai_brief_month_left" to "Month left",
                "w_ai_brief_spent_today" to "Spent today",
                "w_ai_brief_plugin_off" to "AI Copilot plugin is off — Tap to open Plugin Store",
                "w_ai_brief_empty" to "Set a budget or monthly cap — Tap to configure"
            )

        private fun defaultFallbackString(lang: String, key: String): String =
            defaultMap(lang)[key] ?: key
    }
}

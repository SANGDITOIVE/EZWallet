package com.sangditoive.ezwallet

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle
import com.sangditoive.ezwallet.widgets.EzWidgetConfigStore
import com.sangditoive.ezwallet.widgets.EzWidgetRemoteViewsHelper
import com.sangditoive.ezwallet.widgets.EzWidgetWorkScheduler

open class BaseEzWidgetProvider : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        runCatching { EzWidgetWorkScheduler.ensureScheduled(context) }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        runCatching { EzWidgetWorkScheduler.ensureScheduled(context) }
        EzWidgetRemoteViewsHelper.updateWidgets(
            context = context,
            appWidgetManager = appWidgetManager,
            appWidgetIds = appWidgetIds,
            providerClassName = this::class.java.name
        )
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        EzWidgetRemoteViewsHelper.updateWidgets(
            context = context,
            appWidgetManager = appWidgetManager,
            appWidgetIds = intArrayOf(appWidgetId),
            providerClassName = this::class.java.name
        )
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (id in appWidgetIds) {
            EzWidgetConfigStore.delete(context, id)
        }
    }
}

class TodaySpendingWidgetProvider : BaseEzWidgetProvider()
class ShortcutsWidgetProvider : BaseEzWidgetProvider()
class BudgetWidgetProvider : BaseEzWidgetProvider()
class IncomeExpenseWidgetProvider : BaseEzWidgetProvider()
class CategoriesWidgetProvider : BaseEzWidgetProvider()
class LoansWidgetProvider : BaseEzWidgetProvider()
class SavingsGoalWidgetProvider : BaseEzWidgetProvider()
class WeeklySpendingWidgetProvider : BaseEzWidgetProvider()
class MonthlyTrendWidgetProvider : BaseEzWidgetProvider()
class SubscriptionsWidgetProvider : BaseEzWidgetProvider()
class DashboardWidgetProvider : BaseEzWidgetProvider()
class PlusWidgetProvider : BaseEzWidgetProvider()
class TransferWidgetProvider : BaseEzWidgetProvider()
class NetWorthWidgetProvider : BaseEzWidgetProvider()
class NetWorthPlusWidgetProvider : BaseEzWidgetProvider()
class AiDailyBriefWidgetProvider : BaseEzWidgetProvider()

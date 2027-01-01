package com.sangditoive.ezwallet.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.work.*
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import java.util.Calendar
import java.util.concurrent.TimeUnit

object EzWidgetWorkScheduler {
    private const val PERIODIC_WORK_NAME = "ezwallet_widget_periodic_refresh"
    private const val ONE_OFF_WORK_NAME = "ezwallet_widget_immediate_sync"
    private const val AI_BRIEF_WORK_NAME = "ezwallet_ai_daily_brief_sync"
    private const val AI_BRIEF_PREFS = "ezwallet_ai_brief_schedule"
    const val ACTION_MIDNIGHT_ROLLOVER = "com.sangditoive.ezwallet.ACTION_WIDGET_MIDNIGHT_ROLLOVER"
    const val ACTION_AI_BRIEF_MORNING = "com.sangditoive.ezwallet.ACTION_AI_BRIEF_MORNING"
    const val ACTION_AI_BRIEF_EVENING = "com.sangditoive.ezwallet.ACTION_AI_BRIEF_EVENING"

    fun ensureScheduled(context: Context) {
        val workManager = WorkManager.getInstance(context.applicationContext)
        val periodic = PeriodicWorkRequestBuilder<EzWidgetSyncWorker>(30, TimeUnit.MINUTES)
            .build()
        workManager.enqueueUniquePeriodicWork(
            PERIODIC_WORK_NAME,
            ExistingPeriodicWorkPolicy.KEEP,
            periodic
        )
        scheduleMidnightRollover(context.applicationContext)
    }

    fun triggerImmediateBackgroundSync(context: Context) {
        val workManager = WorkManager.getInstance(context.applicationContext)
        val req = OneTimeWorkRequestBuilder<EzWidgetSyncWorker>()
            .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
            .build()
        workManager.enqueueUniqueWork(ONE_OFF_WORK_NAME, ExistingWorkPolicy.REPLACE, req)
    }

    fun scheduleMidnightRollover(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val nextMidnight = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        val intent = Intent(context, EzWidgetSystemReceiver::class.java).apply {
            action = ACTION_MIDNIGHT_ROLLOVER
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pendingIntent = PendingIntent.getBroadcast(context, 4201, intent, flags)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, nextMidnight, pendingIntent)
            } else {
                alarmManager.set(AlarmManager.RTC, nextMidnight, pendingIntent)
            }
        } catch (_: Exception) {
        }
    }

    fun configureAiBriefSchedule(
        context: Context,
        enabled: Boolean,
        morningHour: Int,
        morningMinute: Int,
        eveningHour: Int,
        eveningMinute: Int
    ) {
        val prefs = context.applicationContext.getSharedPreferences(AI_BRIEF_PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("enabled", enabled)
            .putInt("morningHour", morningHour.coerceIn(0, 23))
            .putInt("morningMinute", morningMinute.coerceIn(0, 59))
            .putInt("eveningHour", eveningHour.coerceIn(0, 23))
            .putInt("eveningMinute", eveningMinute.coerceIn(0, 59))
            .apply()
        if (!enabled) {
            cancelAiBriefSchedule(context)
            return
        }
        scheduleNextDailyAlarm(
            context = context.applicationContext,
            action = ACTION_AI_BRIEF_MORNING,
            requestCode = 4211,
            hour = morningHour.coerceIn(0, 23),
            minute = morningMinute.coerceIn(0, 59)
        )
        scheduleNextDailyAlarm(
            context = context.applicationContext,
            action = ACTION_AI_BRIEF_EVENING,
            requestCode = 4212,
            hour = eveningHour.coerceIn(0, 23),
            minute = eveningMinute.coerceIn(0, 59)
        )
    }

    fun restoreSavedAiBriefSchedule(context: Context) {
        val prefs = context.applicationContext.getSharedPreferences(AI_BRIEF_PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("enabled", false)) return
        configureAiBriefSchedule(
            context = context,
            enabled = true,
            morningHour = prefs.getInt("morningHour", 7),
            morningMinute = prefs.getInt("morningMinute", 30),
            eveningHour = prefs.getInt("eveningHour", 20),
            eveningMinute = prefs.getInt("eveningMinute", 0)
        )
    }

    fun cancelAiBriefSchedule(context: Context) {
        val prefs = context.applicationContext.getSharedPreferences(AI_BRIEF_PREFS, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("enabled", false).apply()
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        listOf(ACTION_AI_BRIEF_MORNING to 4211, ACTION_AI_BRIEF_EVENING to 4212).forEach { (action, code) ->
            val intent = Intent(context, EzWidgetSystemReceiver::class.java).apply { this.action = action }
            val pi = PendingIntent.getBroadcast(context, code, intent, flags)
            runCatching { alarmManager.cancel(pi) }
        }
    }

    fun triggerAiBriefWorker(context: Context) {
        val workManager = WorkManager.getInstance(context.applicationContext)
        val req = OneTimeWorkRequestBuilder<AiDailyBriefSyncWorker>().build()
        workManager.enqueueUniqueWork(AI_BRIEF_WORK_NAME, ExistingWorkPolicy.REPLACE, req)
    }

    private fun scheduleNextDailyAlarm(
        context: Context,
        action: String,
        requestCode: Int,
        hour: Int,
        minute: Int
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val target = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis() + 5_000L) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }.timeInMillis

        val intent = Intent(context, EzWidgetSystemReceiver::class.java).apply { this.action = action }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pendingIntent = PendingIntent.getBroadcast(context, requestCode, intent, flags)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, target, pendingIntent)
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, target, pendingIntent)
            }
        } catch (_: Exception) {
        }
    }
}

class AiDailyBriefSyncWorker(
    appContext: Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result {
        return try {
            withContext(Dispatchers.Main) {
                var engine: FlutterEngine? = null
                try {
                    val loader = FlutterInjector.instance().flutterLoader()
                    loader.startInitialization(applicationContext)
                    loader.ensureInitializationComplete(applicationContext, null)

                    engine = FlutterEngine(applicationContext)
                    val entrypoint = DartExecutor.DartEntrypoint(
                        loader.findAppBundlePath(),
                        "ezwalletAiDailyBriefBackgroundSync"
                    )
                    engine.dartExecutor.executeDartEntrypoint(entrypoint)
                    // Allow SQLite read, optional AI API call, cache & notification write
                    delay(10_000)
                } finally {
                    engine?.destroy()
                }
                EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(applicationContext)
            }
            Result.success()
        } catch (_: Exception) {
            EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(applicationContext)
            Result.retry()
        }
    }
}

class EzWidgetSyncWorker(
    appContext: Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result {
        return try {
            withContext(Dispatchers.Main) {
                var engine: FlutterEngine? = null
                try {
                    val loader = FlutterInjector.instance().flutterLoader()
                    loader.startInitialization(applicationContext)
                    loader.ensureInitializationComplete(applicationContext, null)

                    engine = FlutterEngine(applicationContext)
                    val entrypoint = DartExecutor.DartEntrypoint(
                        loader.findAppBundlePath(),
                        "ezwalletWidgetBackgroundSync"
                    )
                    engine.dartExecutor.executeDartEntrypoint(entrypoint)
                    // Allow async SQLite + SharedPreferences write to finish cleanly
                    delay(3500)
                } finally {
                    engine?.destroy()
                }
                EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(applicationContext)
            }
            Result.success()
        } catch (_: Exception) {
            EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(applicationContext)
            Result.retry()
        }
    }
}

class EzWidgetSystemReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        when (action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED,
            EzWidgetWorkScheduler.ACTION_MIDNIGHT_ROLLOVER -> {
                EzWidgetWorkScheduler.ensureScheduled(context)
                EzWidgetWorkScheduler.restoreSavedAiBriefSchedule(context)
                EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(context)
                EzWidgetWorkScheduler.triggerImmediateBackgroundSync(context)
            }
            EzWidgetWorkScheduler.ACTION_AI_BRIEF_MORNING,
            EzWidgetWorkScheduler.ACTION_AI_BRIEF_EVENING -> {
                EzWidgetWorkScheduler.restoreSavedAiBriefSchedule(context)
                EzWidgetWorkScheduler.triggerAiBriefWorker(context)
            }
        }
    }
}

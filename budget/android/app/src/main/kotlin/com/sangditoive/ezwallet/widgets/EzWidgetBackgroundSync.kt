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
    const val ACTION_MIDNIGHT_ROLLOVER = "com.sangditoive.ezwallet.ACTION_WIDGET_MIDNIGHT_ROLLOVER"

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
                EzWidgetRemoteViewsHelper.updateAllPlacedWidgets(context)
                EzWidgetWorkScheduler.triggerImmediateBackgroundSync(context)
            }
        }
    }
}

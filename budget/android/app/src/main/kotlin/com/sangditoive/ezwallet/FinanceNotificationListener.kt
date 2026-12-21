package com.sangditoive.ezwallet

import android.app.Notification
import android.content.ComponentName
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import com.sangditoive.ezwallet.widgets.EzWidgetWorkScheduler
import io.flutter.plugin.common.MethodChannel

/**
 * Independent Android NotificationListenerService (`kehoach.md` Phase 3).
 *
 * Operates completely decoupled from Flutter Engine so bank/wallet balance
 * notifications are captured reliably even when the Flutter app is killed.
 */
class FinanceNotificationListener : NotificationListenerService() {

    companion object {
        private val mainHandler = Handler(Looper.getMainLooper())

        @Volatile
        private var channel: MethodChannel? = null

        fun attachChannel(methodChannel: MethodChannel) {
            channel = methodChannel
        }

        fun detachChannel(methodChannel: MethodChannel? = null) {
            if (methodChannel == null || channel === methodChannel) {
                channel = null
            }
        }

        fun notifyFlutterNewNotification() {
            val activeChannel = channel ?: return
            mainHandler.post {
                try {
                    activeChannel.invokeMethod("onPendingNotificationsAvailable", null)
                } catch (_: Throwable) {
                    // Fail-safe when app is in background or Flutter engine is detaching.
                }
            }
        }

        val SUPPORTED_PACKAGES = setOf(
            "com.VCB",                     // Vietcombank
            "com.vnpay.bidv",              // BIDV SmartBanking
            "com.mbmobile",                // MB Bank
            "com.mservice.momotransfer",   // MoMo
            "vn.com.vnpay.merchant",       // VNPAY
            "com.vnpay.wallet",            // VNPAY Wallet
            "com.airpay.vn",               // ShopeePay
            "com.techcombank.bb.app",      // Techcombank
            "com.tpb.mb.gprsandroid",      // TPBank
            "vn.com.vpbank.neobank",       // VPBank NEO
            "com.vietinbank.ipay",         // VietinBank iPay
            "mobile.acb.com.vn",           // ACB ONE
            "com.vnpay.Agribank3g",        // Agribank Plus
            "vn.com.vng.zalopay",          // ZaloPay
            "xyz.be.cake",                 // Cake by VPBank
            "io.timo.digitalbank",         // Timo Digital Bank
            "com.sangditoive.ezwallet"       // Local simulated test notification
        )
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (!SUPPORTED_PACKAGES.contains(pkg)) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        val body = bigText ?: extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()

        if (body.isBlank() && title.isBlank()) return

        val accepted = NativePendingQueueStore.enqueue(
            context = applicationContext,
            packageName = pkg,
            title = title,
            rawText = body,
            postedAtMs = sbn.postTime
        )
        if (accepted) {
            EzWidgetWorkScheduler.triggerImmediateBackgroundSync(applicationContext)
            notifyFlutterNewNotification()
        }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            requestRebind(ComponentName(this, FinanceNotificationListener::class.java))
        }
    }
}

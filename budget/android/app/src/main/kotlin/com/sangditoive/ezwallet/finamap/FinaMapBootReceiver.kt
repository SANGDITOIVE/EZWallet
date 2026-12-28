package com.sangditoive.ezwallet.finamap

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Re-registers battery-smart background auto-scratch after device reboot or
 * APK update — strictly a no-op unless the user explicitly enabled background
 * tracking on THIS device (`noBackupFilesDir`).
 */
class FinaMapBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            FinaMapBackgroundTracker.syncRegistration(context)
        }
    }
}

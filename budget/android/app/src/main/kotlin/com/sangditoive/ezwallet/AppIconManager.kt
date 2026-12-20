package com.sangditoive.ezwallet

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

object AppIconManager {
    private const val PREFS_NAME = "ezwallet_app_icon_prefs"
    private const val KEY_ACTIVE_ICON = "active_icon_id"

    const val ICON_CLASSIC_BLUE = "classic_blue"
    const val ICON_OBSIDIAN_LIME = "obsidian_lime"
    const val ICON_FROSTED_PASTEL = "frosted_pastel"
    const val ICON_MIDNIGHT_NEON = "midnight_neon"

    private val aliasMap = linkedMapOf(
        ICON_CLASSIC_BLUE to ".MainActivityAliasDefault",
        ICON_OBSIDIAN_LIME to ".MainActivityAliasObsidian",
        ICON_FROSTED_PASTEL to ".MainActivityAliasPastel",
        ICON_MIDNIGHT_NEON to ".MainActivityAliasNeon",
    )

    fun getSavedIcon(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val saved = prefs.getString(KEY_ACTIVE_ICON, ICON_CLASSIC_BLUE)
        return if (saved != null && aliasMap.containsKey(saved)) saved else ICON_CLASSIC_BLUE
    }

    fun getCurrentEnabledIcon(context: Context): String {
        val pm = context.packageManager
        for ((iconId, suffix) in aliasMap) {
            val component = ComponentName(context.packageName, "${context.packageName}$suffix")
            val state = pm.getComponentEnabledSetting(component)
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return iconId
            }
        }
        return getSavedIcon(context)
    }

    fun setAppIcon(activity: Activity, requestedId: String): Boolean {
        val targetId = if (aliasMap.containsKey(requestedId)) requestedId else ICON_CLASSIC_BLUE
        val pm = activity.packageManager
        val pkg = activity.packageName

        return try {
            val targetSuffix = aliasMap.getValue(targetId)
            val targetComponent = ComponentName(pkg, "$pkg$targetSuffix")

            // Enable target FIRST so there is never zero enabled launcher aliases.
            if (pm.getComponentEnabledSetting(targetComponent) !=
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            ) {
                pm.setComponentEnabledSetting(
                    targetComponent,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }

            // Disable all other aliases.
            for ((iconId, suffix) in aliasMap) {
                if (iconId == targetId) continue
                val component = ComponentName(pkg, "$pkg$suffix")
                if (pm.getComponentEnabledSetting(component) !=
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                ) {
                    pm.setComponentEnabledSetting(
                        component,
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                        PackageManager.DONT_KILL_APP,
                    )
                }
            }

            activity.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_ACTIVE_ICON, targetId)
                .apply()

            applySplashScreenTheme(activity, targetId)
            true
        } catch (_: Exception) {
            false
        }
    }

    fun splashThemeResFor(iconId: String): Int = when (iconId) {
        ICON_OBSIDIAN_LIME -> R.style.LaunchThemeObsidian
        ICON_FROSTED_PASTEL -> R.style.LaunchThemePastel
        ICON_MIDNIGHT_NEON -> R.style.LaunchThemeNeon
        else -> R.style.LaunchTheme
    }

    fun applyPreCreateTheme(activity: Activity) {
        val iconId = getSavedIcon(activity)
        try {
            activity.setTheme(splashThemeResFor(iconId))
        } catch (_: Exception) {
            // Leave manifest LaunchTheme as fallback.
        }
    }

    fun applySplashScreenTheme(activity: Activity, iconId: String? = null) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                val resolved = iconId ?: getSavedIcon(activity)
                activity.splashScreen.setSplashScreenTheme(splashThemeResFor(resolved))
            } catch (_: Exception) {
                // Best-effort only; some vendor ROMs ignore dynamic splash themes.
            }
        }
    }
}

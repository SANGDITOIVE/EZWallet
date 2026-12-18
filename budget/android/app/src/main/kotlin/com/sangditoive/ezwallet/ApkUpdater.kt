package com.sangditoive.ezwallet

import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import java.io.File

/**
 * Dedicated FileProvider subclass so manifest merger never collides with
 * other Flutter plugins declaring androidx.core.content.FileProvider.
 */
class UpdateFileProvider : FileProvider()

object ApkUpdater {
    fun canRequestPackageInstalls(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return true
        }
        return context.packageManager.canRequestPackageInstalls()
    }

    fun openInstallPermissionSettings(context: Context): Boolean {
        val packageUri = Uri.fromParts("package", context.packageName, null)
        val primaryIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, packageUri)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri)
        }
        primaryIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

        return try {
            context.startActivity(primaryIntent)
            true
        } catch (_: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri)
                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    fun installApk(context: Context, filePath: String): Map<String, Any?> {
        if (filePath.isBlank()) {
            return mapOf("status" to "error", "message" to "Đường dẫn APK trống.")
        }

        val apkFile = File(filePath)
        val canonicalApk = try {
            apkFile.canonicalPath
        } catch (e: Exception) {
            return mapOf("status" to "error", "message" to "Không đọc được tệp APK: ${e.message}")
        }

        val allowedRoots = listOfNotNull(
            runCatching { context.cacheDir.canonicalPath }.getOrNull(),
            runCatching { context.filesDir.canonicalPath }.getOrNull()
        )
        val insideAppStorage = allowedRoots.any { root ->
            canonicalApk == root || canonicalApk.startsWith("$root${File.separator}")
        }
        if (!insideAppStorage) {
            return mapOf("status" to "error", "message" to "Tệp APK không nằm trong thư mục ứng dụng.")
        }

        if (!apkFile.exists() || !apkFile.isFile || apkFile.length() <= 0L) {
            return mapOf("status" to "file_not_found", "message" to "Không tìm thấy tệp APK hợp lệ.")
        }

        if (!canRequestPackageInstalls(context)) {
            return mapOf("status" to "needs_permission")
        }

        return try {
            val authority = "${context.packageName}.update_file_provider"
            val contentUri = FileProvider.getUriForFile(context, authority, apkFile)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(installIntent)
            mapOf("status" to "launched")
        } catch (e: Exception) {
            mapOf(
                "status" to "error",
                "message" to (e.message ?: "Không thể mở trình cài đặt APK.")
            )
        }
    }

    fun getInstalledVersion(context: Context): Map<String, Any> {
        return try {
            val info: PackageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getPackageInfo(
                    context.packageName,
                    PackageManager.PackageInfoFlags.of(0L)
                )
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getPackageInfo(context.packageName, 0)
            }
            mapOf(
                "versionCode" to PackageInfoCompat.getLongVersionCode(info),
                "versionName" to (info.versionName ?: "")
            )
        } catch (_: Exception) {
            mapOf(
                "versionCode" to 0L,
                "versionName" to ""
            )
        }
    }
}

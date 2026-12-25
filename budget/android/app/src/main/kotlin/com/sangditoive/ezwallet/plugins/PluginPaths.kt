package com.sangditoive.ezwallet.plugins

import android.content.Context
import java.io.File

/**
 * Single source of truth for plugin storage paths and identifier validation on Android.
 * Both Kotlin (WebViewAssetLoader) and Dart (via MethodChannel) use this root directory
 * so there is zero path drift between layers.
 */
object PluginPaths {
    private const val ROOT_DIR_NAME = "ezwallet_plugins"
    private const val ORIGIN_SUFFIX = ".plugin.ezwallet.local"

    // Lowercase alphanumeric + hyphen, 3..50 chars, valid DNS label for per-plugin origin.
    private val PLUGIN_ID_REGEX = Regex("^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$")

    // Strict semantic version: MAJOR.MINOR.PATCH
    private val VERSION_REGEX = Regex("^[0-9]+\\.[0-9]+\\.[0-9]+$")

    // Safe relative path inside a plugin version directory.
    private val ENTRY_PATH_REGEX = Regex("^[A-Za-z0-9._/-]+$")

    fun getPluginsRootDir(context: Context): File {
        val dir = File(context.filesDir, ROOT_DIR_NAME)
        if (!dir.exists()) {
            dir.mkdirs()
        }
        return dir.canonicalFile
    }

    fun isValidPluginId(pluginId: String): Boolean = PLUGIN_ID_REGEX.matches(pluginId)

    fun isValidVersion(version: String): Boolean = VERSION_REGEX.matches(version)

    fun normalizeEntryPath(entryPath: String): String {
        val trimmed = entryPath.trim()
        require(trimmed.isNotEmpty()) { "entryPath cannot be empty" }
        require(!trimmed.startsWith("/") && !trimmed.startsWith("\\")) {
            "entryPath must be relative"
        }
        require(!trimmed.contains("\\")) { "entryPath cannot contain backslashes" }
        require(ENTRY_PATH_REGEX.matches(trimmed)) { "entryPath contains disallowed characters" }
        val segments = trimmed.split("/")
        require(segments.none { it.isEmpty() || it == "." || it == ".." }) {
            "entryPath contains invalid path segments"
        }
        return segments.joinToString("/")
    }

    fun originHostForPlugin(pluginId: String): String {
        require(isValidPluginId(pluginId)) { "Invalid pluginId: $pluginId" }
        return "$pluginId$ORIGIN_SUFFIX"
    }

    fun originUrlForPlugin(pluginId: String): String {
        return "https://${originHostForPlugin(pluginId)}"
    }

    fun resolvePluginVersionDir(context: Context, pluginId: String, version: String): File {
        require(isValidPluginId(pluginId)) { "Invalid pluginId: $pluginId" }
        require(isValidVersion(version)) { "Invalid version: $version" }

        val root = getPluginsRootDir(context)
        val candidate = File(File(root, pluginId), version).canonicalFile
        val rootPrefix = root.path + File.separator
        require(candidate.path.startsWith(rootPrefix)) {
            "Resolved plugin directory escapes root"
        }
        return candidate
    }

    fun resolvePluginEntryFile(versionDir: File, entryPath: String): File {
        val normalized = normalizeEntryPath(entryPath)
        val canonicalDir = versionDir.canonicalFile
        val candidate = File(canonicalDir, normalized).canonicalFile
        val dirPrefix = canonicalDir.path + File.separator
        require(candidate.path.startsWith(dirPrefix)) {
            "Resolved entry file escapes plugin directory"
        }
        return candidate
    }
}

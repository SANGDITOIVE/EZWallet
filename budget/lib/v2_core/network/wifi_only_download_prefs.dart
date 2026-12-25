import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared Wi-Fi-only download preference & connectivity check used by
/// Onboarding Step 5, Voice settings, `VoiceModelManager`, and `RulesOtaUpdater`.
///
/// Defaults to `true` (Wi-Fi only) per product policy.
class WifiOnlyDownloadPrefs {
  const WifiOnlyDownloadPrefs._();

  static const String prefKey = 'download_wifi_only_enabled_v1';
  static const bool defaultEnabled = true;

  /// Optional test override returning `true` when on Wi-Fi / Ethernet.
  @visibleForTesting
  static Future<bool> Function()? isOnWifiOverride;

  static bool isEnabled(SharedPreferences? prefs) {
    if (prefs == null) return defaultEnabled;
    return prefs.getBool(prefKey) ?? defaultEnabled;
  }

  static Future<bool> isEnabledAsync([SharedPreferences? prefs]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    return sp.getBool(prefKey) ?? defaultEnabled;
  }

  static Future<void> setEnabled(
    bool value, [
    SharedPreferences? prefs,
  ]) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    await sp.setBool(prefKey, value);
  }

  /// Returns `true` when connected via Wi-Fi or wired Ethernet (unmetered-style).
  static Future<bool> isOnWifi() async {
    final override = isOnWifiOverride;
    if (override != null) return override();
    try {
      final results = await Connectivity().checkConnectivity();
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    } catch (_) {
      // If platform connectivity check is unavailable, fail closed for safety
      // only when caller explicitly enforces Wi-Fi.
      return false;
    }
  }

  /// Returns `true` when a download is permitted under the active Wi-Fi-only setting.
  static Future<bool> canDownloadNow({
    SharedPreferences? prefs,
    bool ignoreWifiOnly = false,
  }) async {
    if (ignoreWifiOnly) return true;
    final wifiOnly = await isEnabledAsync(prefs);
    if (!wifiOnly) return true;
    return isOnWifi();
  }
}

/// Exception thrown when an automatic or manual download is blocked because
/// "Chỉ tải khi có Wi-Fi" is enabled and the device is not on Wi-Fi.
class WifiRequiredException implements Exception {
  final String message;

  const WifiRequiredException([
    this.message =
        'Đang bật "Chỉ tải khi có Wi-Fi". Vui lòng kết nối Wi-Fi hoặc tắt tùy chọn này trong Cài đặt để tải bằng dữ liệu di động.',
  ]);

  @override
  String toString() => message;
}

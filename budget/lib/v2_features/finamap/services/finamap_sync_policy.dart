import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single source of truth controlling whether FinaMap participates in
/// EZWallet multi-device Delta Sync.
///
/// NOTE: Turning this toggle OFF blocks BOTH upload AND download across all
/// 5 Delta Sync touchpoints (outbox/recorder, backfill, snapshot builder,
/// remote apply, and compaction preservation). Full `.sqlite` Drive backups
/// still include local SQLite data and are disclosed explicitly in the UI.
class FinaMapSyncPolicy {
  FinaMapSyncPolicy._();

  static bool? _testOverrideEnabled;

  /// Test-only hook to deterministically toggle sync state without global prefs.
  static void setTestOverride(bool? enabled) {
    _testOverrideEnabled = enabled;
  }

  static bool isFinaMapPlugin(String pluginId) => pluginId == kFinaMapPluginId;

  static bool isFinaMapEntity(String entityType, String entityId) {
    return entityType == 'plugin_storage' &&
        entityId.startsWith('$kFinaMapPluginId::');
  }

  /// Default is `true` (with transparent disclosure notice on activation).
  static bool get isDeltaSyncEnabled {
    final override = _testOverrideEnabled;
    if (override != null) return override;
    try {
      final raw = sharedPreferences.getBool(kFinaMapPrefDeltaSyncEnabled);
      return raw ?? true;
    } catch (_) {
      return true;
    }
  }

  static bool shouldSyncPluginStorage(String pluginId) {
    if (!isFinaMapPlugin(pluginId)) return true;
    return isDeltaSyncEnabled;
  }

  static Future<void> setDeltaSyncEnabled(bool enabled) async {
    _testOverrideEnabled = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kFinaMapPrefDeltaSyncEnabled, enabled);
    try {
      await sharedPreferences.setBool(kFinaMapPrefDeltaSyncEnabled, enabled);
    } catch (_) {}
  }

  static bool get isSyncDisclosed {
    try {
      return sharedPreferences.getBool(kFinaMapPrefSyncDisclosed) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markSyncDisclosed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kFinaMapPrefSyncDisclosed, true);
    try {
      await sharedPreferences.setBool(kFinaMapPrefSyncDisclosed, true);
    } catch (_) {}
  }
}

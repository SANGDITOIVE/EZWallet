import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single source of truth controlling whether the `ai-copilot` plugin
/// participates in EZWallet multi-device Delta Sync.
///
/// Turning this toggle OFF blocks BOTH upload AND download across all
/// 5 Delta Sync touchpoints while keeping remote records preserved untouched.
class AiCopilotSyncPolicy {
  AiCopilotSyncPolicy._();

  static bool? _testOverrideEnabled;

  @pragma('vm:entry-point')
  static void setTestOverride(bool? enabled) {
    _testOverrideEnabled = enabled;
  }

  static bool isAiCopilotPlugin(String pluginId) =>
      pluginId == kAiCopilotPluginId;

  static bool isAiCopilotEntity(String entityType, String entityId) {
    return entityType == 'plugin_storage' &&
        entityId.startsWith('$kAiCopilotPluginId::');
  }

  /// Default is `true` so profiles, custom agents, saved reports, and chat
  /// history sync seamlessly across user devices once the plugin is enabled.
  static bool get isDeltaSyncEnabled {
    final override = _testOverrideEnabled;
    if (override != null) return override;
    try {
      final raw = sharedPreferences.getBool(kAiCopilotPrefDeltaSyncEnabled);
      return raw ?? true;
    } catch (_) {
      return true;
    }
  }

  static bool shouldSyncPluginStorage(String pluginId) {
    if (!isAiCopilotPlugin(pluginId)) return true;
    return isDeltaSyncEnabled;
  }

  static Future<void> setDeltaSyncEnabled(bool enabled) async {
    _testOverrideEnabled = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kAiCopilotPrefDeltaSyncEnabled, enabled);
    try {
      await sharedPreferences.setBool(kAiCopilotPrefDeltaSyncEnabled, enabled);
    } catch (_) {}
  }

  static bool get isSyncDisclosed {
    try {
      return sharedPreferences.getBool(kAiCopilotPrefSyncDisclosed) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markSyncDisclosed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kAiCopilotPrefSyncDisclosed, true);
    try {
      await sharedPreferences.setBool(kAiCopilotPrefSyncDisclosed, true);
    } catch (_) {}
  }

  static bool get hideSensitiveNotes {
    try {
      return sharedPreferences.getBool(kAiCopilotPrefHideSensitiveNotes) ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setHideSensitiveNotes(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kAiCopilotPrefHideSensitiveNotes, value);
    try {
      await sharedPreferences.setBool(kAiCopilotPrefHideSensitiveNotes, value);
    } catch (_) {}
  }

  static bool get tokenSaverEnabled {
    try {
      return sharedPreferences.getBool(kAiCopilotPrefTokenSaver) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setTokenSaverEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kAiCopilotPrefTokenSaver, value);
    try {
      await sharedPreferences.setBool(kAiCopilotPrefTokenSaver, value);
    } catch (_) {}
  }

  static String get lastActiveAgentId {
    try {
      final raw = sharedPreferences.getString(kAiCopilotPrefLastAgentId)?.trim();
      if (raw != null && raw.isNotEmpty) return raw;
    } catch (_) {}
    return 'master_copilot';
  }

  static Future<void> setLastActiveAgentId(String agentId) async {
    final cleaned = agentId.trim().isEmpty ? 'master_copilot' : agentId.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kAiCopilotPrefLastAgentId, cleaned);
    try {
      await sharedPreferences.setString(kAiCopilotPrefLastAgentId, cleaned);
    } catch (_) {}
  }

  /// Device-local home widget field customization (intentionally NOT synced to Drive).
  static List<String> get homeWidgetFields {
    try {
      final raw = sharedPreferences.getStringList(kAiCopilotPrefHomeWidgetFields);
      if (raw != null) {
        final valid = raw
            .where((k) => kAiCopilotAllHomeWidgetFields.contains(k))
            .toList(growable: false);
        if (valid.isNotEmpty) return valid;
      }
    } catch (_) {}
    return List<String>.from(kAiCopilotDefaultHomeWidgetFields);
  }

  static Future<void> setHomeWidgetFields(List<String> fields) async {
    final dedup = <String>[];
    for (final k in fields) {
      if (kAiCopilotAllHomeWidgetFields.contains(k) && !dedup.contains(k)) {
        dedup.add(k);
      }
    }
    final next = dedup.isEmpty
        ? List<String>.from(kAiCopilotDefaultHomeWidgetFields)
        : dedup.take(4).toList(growable: false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(kAiCopilotPrefHomeWidgetFields, next);
    try {
      await sharedPreferences.setStringList(kAiCopilotPrefHomeWidgetFields, next);
    } catch (_) {}
  }
}

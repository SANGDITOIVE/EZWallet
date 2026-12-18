import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Build-time Groq API key injected via `--dart-define-from-file=.groq.env.json`.
/// Never hardcoded into git-tracked source files.
const String kCompiledGroqApiKey =
    String.fromEnvironment('GROQ_API_KEY', defaultValue: '');

/// Runtime configuration & secret-redaction helpers for supplementary Groq AI import.
class GroqConfig {
  const GroqConfig._();

  static const String prefApiKey = 'ezwallet_groq_api_key';
  static const String prefKeyCleared = 'ezwallet_groq_key_cleared';
  static const String prefAiImportEnabled = 'ezwallet_ai_import_enabled';

  static String resolveApiKey(SharedPreferences? prefs) {
    if (prefs?.getBool(prefKeyCleared) == true) {
      return '';
    }
    final custom = (prefs?.getString(prefApiKey) ?? '').trim();
    if (custom.isNotEmpty) {
      return custom;
    }
    return kCompiledGroqApiKey.trim();
  }

  static bool hasApiKey(SharedPreferences? prefs) =>
      resolveApiKey(prefs).isNotEmpty;

  static bool isAiEnabled(SharedPreferences? prefs) =>
      prefs?.getBool(prefAiImportEnabled) ?? true;

  static Future<void> setAiEnabled(SharedPreferences prefs, bool enabled) async {
    await prefs.setBool(prefAiImportEnabled, enabled);
  }

  static Future<void> saveCustomApiKey(
    SharedPreferences prefs,
    String apiKey,
  ) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(prefApiKey);
      await prefs.setBool(prefKeyCleared, true);
    } else {
      await prefs.setString(prefApiKey, trimmed);
      await prefs.setBool(prefKeyCleared, false);
    }
  }

  static String maskApiKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return 'v2.auto.drive_not_configured'.tr();
    if (trimmed.length <= 8) return 'gsk_••••';
    return '${trimmed.substring(0, 4)}••••${trimmed.substring(trimmed.length - 4)}';
  }

  static String redactSecrets(String input, [String? key]) {
    var out = input.replaceAll(RegExp(r'gsk_[A-Za-z0-9_-]+'), 'gsk_***REDACTED***');
    if (key != null && key.trim().isNotEmpty) {
      out = out.replaceAll(key.trim(), 'gsk_***REDACTED***');
    }
    return out;
  }
}

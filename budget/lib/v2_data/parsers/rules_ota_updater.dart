import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/demoModeManager.dart';
import '../../v2_core/network/wifi_only_download_prefs.dart';
import 'auto_rule_consent_prefs.dart';
import 'bank_rule_engine.dart';
import 'structural_fingerprint.dart';

/// Runtime OTA & anonymous signal endpoints injected at build time.
/// When left empty (before Cloudflare deployment), both OTA fetches and signal
/// uploads gracefully no-op with zero network traffic.
class RulesOtaConfig {
  const RulesOtaConfig._();

  static const String manifestUrl = String.fromEnvironment(
    'EZWALLET_RULES_MANIFEST_URL',
    defaultValue: '',
  );

  static const String signalsEndpointUrl = String.fromEnvironment(
    'EZWALLET_SIGNALS_ENDPOINT',
    defaultValue: '',
  );
}

/// Manages cached and over-the-air updates of `vn_bank_rules.json` with SHA-256
/// integrity verification and 24-hour refresh cadence.
class RulesOtaUpdater {
  const RulesOtaUpdater._();

  static const String _cachedRulesKey = 'ota_vn_bank_rules_json_v1';
  static const String _lastCheckMsKey = 'ota_vn_bank_rules_last_check_ms_v1';
  static const Duration refreshInterval = Duration(hours: 24);

  /// Loads bundled asset first, then overlays any newer cached OTA rule pack.
  static Future<void> initialize(SharedPreferences? prefs) async {
    await BankRuleEngine.instance.ensureBundledLoaded();
    if (prefs == null) return;
    final cached = prefs.getString(_cachedRulesKey);
    if (cached != null && cached.trim().isNotEmpty) {
      BankRuleEngine.instance.applyJsonPack(cached);
    }
  }

  /// Checks for an updated rule pack if [manifestUrl] is configured and at
  /// least 24 hours have elapsed (unless [force] is true).
  static Future<bool> checkAndApplyUpdate({
    required SharedPreferences? prefs,
    String? manifestUrlOverride,
    http.Client? client,
    bool force = false,
    DateTime? nowUtc,
  }) async {
    final url = (manifestUrlOverride ?? RulesOtaConfig.manifestUrl).trim();
    if (url.isEmpty) return false;

    final allowedByNetwork =
        await WifiOnlyDownloadPrefs.canDownloadNow(prefs: prefs);
    if (!allowedByNetwork) return false;

    final now = nowUtc ?? DateTime.now().toUtc();
    if (!force && prefs != null) {
      final lastMs = prefs.getInt(_lastCheckMsKey) ?? 0;
      if (now.millisecondsSinceEpoch - lastMs <
          refreshInterval.inMilliseconds) {
        return false;
      }
    }

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final manifestResp = await httpClient
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 8));
      if (manifestResp.statusCode != 200) return false;

      final manifest = jsonDecode(utf8.decode(manifestResp.bodyBytes));
      if (manifest is! Map<String, dynamic>) return false;

      final rulesVersion = (manifest['rulesVersion'] as num?)?.toInt() ?? 0;
      final rulesUrl = (manifest['rulesUrl'] ?? '').toString().trim();
      final expectedSha256 =
          (manifest['sha256'] ?? '').toString().trim().toLowerCase();

      if (rulesUrl.isEmpty || expectedSha256.length != 64) return false;
      if (rulesVersion <= BankRuleEngine.instance.activePack.rulesVersion) {
        await prefs?.setInt(_lastCheckMsKey, now.millisecondsSinceEpoch);
        return false;
      }

      final rulesResp = await httpClient
          .get(Uri.parse(rulesUrl))
          .timeout(const Duration(seconds: 10));
      if (rulesResp.statusCode != 200) return false;

      final rawBytes = rulesResp.bodyBytes;
      final actualSha256 =
          sha256.convert(rawBytes).toString().toLowerCase();
      if (actualSha256 != expectedSha256) {
        // Tampered or corrupted payload: refuse and preserve current rules.
        return false;
      }

      final rawRules = utf8.decode(rawBytes);
      final applied = BankRuleEngine.instance.applyJsonPack(rawRules);
      if (!applied) return false;

      await prefs?.setString(_cachedRulesKey, rawRules);
      await prefs?.setInt(_lastCheckMsKey, now.millisecondsSinceEpoch);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}

/// Uploads Zero-PII [StructuralSignalPayload] to the configured Cloudflare
/// Worker endpoint when [AutoRuleConsentPrefs] is enabled, with a strict daily
/// rate limit (max 5 signals/day).
class SignalUploader {
  const SignalUploader._();

  static const String _dailyDayKey = 'auto_rule_signal_day_v1';
  static const String _dailyCountKey = 'auto_rule_signal_count_v1';
  static const int maxSignalsPerDay = 5;

  static Future<bool> sendIfEligible({
    required SharedPreferences? prefs,
    required StructuralSignalPayload payload,
    String? endpointUrlOverride,
    http.Client? client,
    DateTime? nowUtc,
  }) async {
    if (DemoModeManager.isActive) return false;
    if (!AutoRuleConsentPrefs.isEnabled(prefs)) return false;

    final endpoint =
        (endpointUrlOverride ?? RulesOtaConfig.signalsEndpointUrl).trim();
    if (endpoint.isEmpty) return false;

    final now = nowUtc ?? DateTime.now().toUtc();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    int sentToday = 0;
    if (prefs != null) {
      final storedDay = prefs.getString(_dailyDayKey);
      if (storedDay == today) {
        sentToday = prefs.getInt(_dailyCountKey) ?? 0;
        if (sentToday >= maxSignalsPerDay) return false;
      }
    }

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final resp = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload.toJson()),
          )
          .timeout(const Duration(seconds: 6));

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        if (prefs != null) {
          await prefs.setString(_dailyDayKey, today);
          await prefs.setInt(_dailyCountKey, sentToday + 1);
        }
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}

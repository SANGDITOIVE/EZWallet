import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Official, fixed update source (GitHub repo, owner/name). Users cannot change it
/// at runtime. Override only at build time:
/// `--dart-define=UPDATE_MANIFEST_URL=https://github.com/OWNER/REPO`
const String kDefaultUpdateManifestUrl = String.fromEnvironment(
  'UPDATE_MANIFEST_URL',
  defaultValue: 'https://github.com/SANGDITOIVE/EZWallet',
);

/// Minimum interval between automatic silent update checks on app launch.
const Duration kAutoUpdateCheckCooldown = Duration(hours: 3);

class InAppUpdateConfigStore {
  static const String _keyManifestUrl = 'v2_in_app_update_manifest_url';
  static const String _keyAutoCheck = 'v2_in_app_update_auto_check';
  static const String _keySkippedVersionCode =
      'v2_in_app_update_skipped_version_code';
  static const String _keyLastCheckedAtMs = 'v2_in_app_update_last_checked_ms';

  final SharedPreferences? _prefs;

  const InAppUpdateConfigStore([this._prefs]);

  /// The update source is fixed at build time and can never be changed by the
  /// user. Any value saved by older versions is wiped.
  String getManifestUrl() {
    final prefs = _prefs;
    if (prefs != null && prefs.containsKey(_keyManifestUrl)) {
      prefs.remove(_keyManifestUrl);
    }
    return normalizeUpdateSourceUrl(kDefaultUpdateManifestUrl);
  }

  bool getAutoCheckEnabled() {
    return _prefs?.getBool(_keyAutoCheck) ?? true;
  }

  Future<void> setAutoCheckEnabled(bool enabled) async {
    await _prefs?.setBool(_keyAutoCheck, enabled);
  }

  int? getSkippedVersionCode() {
    return _prefs?.getInt(_keySkippedVersionCode);
  }

  Future<void> setSkippedVersionCode(int? versionCode) async {
    final prefs = _prefs;
    if (prefs == null) return;
    if (versionCode == null) {
      await prefs.remove(_keySkippedVersionCode);
    } else {
      await prefs.setInt(_keySkippedVersionCode, versionCode);
    }
  }

  DateTime? getLastCheckedAt() {
    final ms = _prefs?.getInt(_keyLastCheckedAtMs);
    if (ms == null || ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setLastCheckedAt(DateTime timestamp) async {
    await _prefs?.setInt(_keyLastCheckedAtMs, timestamp.millisecondsSinceEpoch);
  }

  /// Normalizes common GitHub repo/releases links directly into the GitHub
  /// Releases Latest API URL, while leaving direct JSON manifest URLs intact.
  static String normalizeUpdateSourceUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return trimmed;

    if (uri.host.toLowerCase() == 'github.com' ||
        uri.host.toLowerCase() == 'www.github.com') {
      final segments =
          uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
      final looksLikeRepoRoot = segments.length == 2;
      final looksLikeReleasesPage = segments.length >= 3 &&
          segments[2].toLowerCase() == 'releases' &&
          !segments.contains('download');
      if (looksLikeRepoRoot || looksLikeReleasesPage) {
        final owner = segments[0];
        final repo = segments[1].replaceAll(RegExp(r'\.git$'), '');
        return 'https://api.github.com/repos/$owner/$repo/releases/latest';
      }
    }

    return trimmed;
  }

  static void validateUpdateSourceUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.isScheme('https') || uri.isScheme('http')) ||
        uri.host.isEmpty) {
      throw FormatException(
        'v2.update.error_invalid_source_url'.tr(),
      );
    }
  }
}

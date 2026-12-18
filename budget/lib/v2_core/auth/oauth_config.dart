import 'package:flutter/foundation.dart';

/// Platform-aware OAuth 2.0 configuration for Google Drive API (`drive.file`).
///
/// Client IDs MUST be supplied via `--dart-define` (or environment config),
/// never hardcoded with production secrets in the repository.
class OAuthConfig {
  final String webClientId;
  final String androidClientId;
  final String desktopClientId;
  final String desktopLoopbackRedirectUri;
  final List<String> scopes;

  const OAuthConfig({
    required this.webClientId,
    required this.androidClientId,
    required this.desktopClientId,
    this.desktopLoopbackRedirectUri = 'http://127.0.0.1:43821/oauth2callback',
    this.scopes = const [
      'https://www.googleapis.com/auth/userinfo.profile',
      'https://www.googleapis.com/auth/userinfo.email',
      'https://www.googleapis.com/auth/drive.file',
    ],
  });

  factory OAuthConfig.fromEnvironment() {
    return const OAuthConfig(
      webClientId: String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: ''),
      androidClientId:
          String.fromEnvironment('GOOGLE_ANDROID_CLIENT_ID', defaultValue: ''),
      desktopClientId:
          String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID', defaultValue: ''),
      desktopLoopbackRedirectUri: String.fromEnvironment(
        'GOOGLE_DESKTOP_REDIRECT_URI',
        defaultValue: 'http://127.0.0.1:43821/oauth2callback',
      ),
    );
  }

  bool get hasWebConfig => webClientId.trim().isNotEmpty;
  bool get hasAndroidConfig => androidClientId.trim().isNotEmpty;
  bool get hasDesktopConfig => desktopClientId.trim().isNotEmpty;

  bool isConfiguredForCurrentPlatform({TargetPlatform? overridePlatform, bool? overrideIsWeb}) {
    final isWeb = overrideIsWeb ?? kIsWeb;
    if (isWeb) return hasWebConfig;
    final platform = overridePlatform ?? defaultTargetPlatform;
    switch (platform) {
      case TargetPlatform.android:
        return hasAndroidConfig;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
        return hasDesktopConfig;
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return false;
    }
  }
}

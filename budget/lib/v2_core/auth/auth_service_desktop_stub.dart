import 'oauth_config.dart';
import 'auth_service.dart';

/// Web fallback stub (no `dart:io` loopback server on Web).
Future<AuthSession> signInDesktopPkce(
  OAuthConfig config,
  bool interactive, {
  AuthSession? previousSession,
}) {
  throw const AuthNotConfiguredException(
    'Desktop PKCE loopback is not supported on Web.',
  );
}

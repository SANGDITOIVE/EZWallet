import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service_desktop_stub.dart'
    if (dart.library.io) 'auth_service_desktop_io.dart';
import 'oauth_config.dart';

enum AuthStatus {
  unauthenticated,
  authenticating,
  authenticated,
  needsReauth,
  error,
}

class AuthSession {
  final String email;
  final String displayName;
  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;
  final List<String> grantedScopes;

  const AuthSession({
    required this.email,
    required this.displayName,
    required this.accessToken,
    required this.expiresAt,
    this.refreshToken,
    this.grantedScopes = const ['https://www.googleapis.com/auth/drive.file'],
  });

  bool isExpired({DateTime? now, Duration skew = const Duration(minutes: 2)}) {
    final checkTime = (now ?? DateTime.now().toUtc()).add(skew);
    return !expiresAt.toUtc().isAfter(checkTime);
  }

  Map<String, dynamic> toJson() => {
        'email': email,
        'displayName': displayName,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'grantedScopes': grantedScopes,
      };

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      email: (json['email'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      accessToken: (json['accessToken'] ?? '').toString(),
      refreshToken: json['refreshToken']?.toString(),
      expiresAt: DateTime.tryParse((json['expiresAt'] ?? '').toString())?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      grantedScopes: (json['grantedScopes'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

class AuthViewState {
  final AuthStatus status;
  final AuthSession? session;
  final String? errorMessage;
  final String platformLabel;
  final bool isOAuthConfigured;

  const AuthViewState({
    required this.status,
    required this.platformLabel,
    required this.isOAuthConfigured,
    this.session,
    this.errorMessage,
  });

  bool get canSync =>
      status == AuthStatus.authenticated && session != null && !session!.isExpired();

  bool get needsOneTapReauth => status == AuthStatus.needsReauth;

  AuthViewState copyWith({
    AuthStatus? status,
    AuthSession? session,
    bool clearSession = false,
    String? errorMessage,
    bool clearError = false,
    String? platformLabel,
    bool? isOAuthConfigured,
  }) {
    return AuthViewState(
      status: status ?? this.status,
      session: clearSession ? null : (session ?? this.session),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      platformLabel: platformLabel ?? this.platformLabel,
      isOAuthConfigured: isOAuthConfigured ?? this.isOAuthConfigured,
    );
  }
}

/// Abstract token persistence so secrets can live in Keystore/SharedPreferences
/// or an in-memory fake during unit tests.
abstract class AuthTokenStore {
  Future<AuthSession?> read();
  Future<void> write(AuthSession session);
  Future<void> clear();
}

class InMemoryAuthTokenStore implements AuthTokenStore {
  AuthSession? _session;

  @override
  Future<AuthSession?> read() async => _session;

  @override
  Future<void> write(AuthSession session) async {
    _session = session;
  }

  @override
  Future<void> clear() async {
    _session = null;
  }
}

class SharedPrefsAuthTokenStore implements AuthTokenStore {
  static const _storageKey = 'v2_oauth_session_meta_v1';

  @override
  Future<AuthSession?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    // Never persist raw access/refresh tokens in plaintext prefs if avoidable;
    // keep session metadata + expiry so 1-tap re-auth knows which account to re-bind.
    final safeMeta = AuthSession(
      email: session.email,
      displayName: session.displayName,
      accessToken: '',
      refreshToken: null,
      expiresAt: session.expiresAt,
      grantedScopes: session.grantedScopes,
    );
    await prefs.setString(_storageKey, jsonEncode(safeMeta.toJson()));
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}

/// PKCE helper for Desktop/Windows loopback OAuth (`127.0.0.1`) or custom flows.
class PkcePair {
  final String codeVerifier;
  final String codeChallenge;

  const PkcePair({required this.codeVerifier, required this.codeChallenge});

  static PkcePair generate({Random? random}) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final verifier = base64UrlEncode(bytes).replaceAll('=', '');
    final digest = sha256.convert(utf8.encode(verifier));
    final challenge = base64UrlEncode(digest.bytes).replaceAll('=', '');
    return PkcePair(codeVerifier: verifier, codeChallenge: challenge);
  }

  static Uri buildAuthorizationUri({
    required String clientId,
    required String redirectUri,
    required List<String> scopes,
    required String codeChallenge,
    required String state,
  }) {
    return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': scopes.join(' '),
      'access_type': 'offline',
      'prompt': 'consent',
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'state': state,
    });
  }
}

/// Platform-split AuthService contract supporting:
/// - Web/PWA GIS (`google_sign_in_web`)
/// - Android Google Sign-In (`google_sign_in`)
/// - Desktop Native PKCE + Loopback (`127.0.0.1`)
/// - 1-tap Re-auth when Testing-mode refresh token expires after 7 days or returns HTTP 401.
abstract class AuthService {
  String get platformLabel;
  OAuthConfig get config;

  Future<AuthSession?> restoreSession();
  Future<AuthSession> signIn({bool interactive = true});
  Future<AuthSession> reauthenticateOneTap();
  Future<void> signOut();

  Future<Map<String, String>> getAuthHeaders() async {
    var session = await restoreSession();
    if (session != null &&
        (session.accessToken.isEmpty || session.isExpired())) {
      try {
        session = await signIn(interactive: false);
      } catch (e) {
        if (e is AuthReauthRequiredException) rethrow;
        throw AuthReauthRequiredException(e.toString());
      }
    }
    if (session == null || session.accessToken.isEmpty || session.isExpired()) {
      throw AuthReauthRequiredException(
        'v2.auth.session_missing_or_expired'.tr(),
      );
    }
    return {'Authorization': 'Bearer ${session.accessToken}'};
  }
}

class AuthReauthRequiredException implements Exception {
  final String message;
  const AuthReauthRequiredException(this.message);

  @override
  String toString() => 'AuthReauthRequiredException: $message';
}

class AuthNotConfiguredException implements Exception {
  final String message;
  const AuthNotConfiguredException(this.message);

  @override
  String toString() => 'AuthNotConfiguredException: $message';
}

/// Adapter that delegates to a platform callback (real GoogleSignIn or test stub)
/// while enforcing `OAuthConfig` validation and 7-day Testing token expiry handling.
class PlatformAuthService extends AuthService {
  @override
  final String platformLabel;
  @override
  final OAuthConfig config;
  final AuthTokenStore tokenStore;
  final Future<AuthSession> Function(OAuthConfig config, bool interactive)
      _signInDelegate;
  final Future<void> Function()? _signOutDelegate;

  AuthSession? _cachedSession;

  PlatformAuthService({
    required this.platformLabel,
    required this.config,
    required this.tokenStore,
    required Future<AuthSession> Function(OAuthConfig config, bool interactive)
        signInDelegate,
    Future<void> Function()? signOutDelegate,
  })  : _signInDelegate = signInDelegate,
        _signOutDelegate = signOutDelegate;

  @override
  Future<AuthSession?> restoreSession() async {
    if (_cachedSession != null) return _cachedSession;
    _cachedSession = await tokenStore.read();
    return _cachedSession;
  }

  @override
  Future<AuthSession> signIn({bool interactive = true}) async {
    if (platformLabel == 'web' && !config.hasWebConfig) {
      throw AuthNotConfiguredException(
        'v2.auth.missing_web_client_id'.tr(),
      );
    }
    if (platformLabel == 'android' && !config.hasAndroidConfig) {
      throw AuthNotConfiguredException(
        'v2.auth.missing_android_client_id'.tr(),
      );
    }
    if (platformLabel == 'desktop_pkce' && !config.hasDesktopConfig) {
      throw AuthNotConfiguredException(
        'v2.auth.missing_desktop_client_id'.tr(),
      );
    }

    final session = await _signInDelegate(config, interactive);
    _cachedSession = session;
    await tokenStore.write(session);
    return session;
  }

  @override
  Future<AuthSession> reauthenticateOneTap() async {
    return signIn(interactive: true);
  }

  @override
  Future<void> signOut() async {
    _cachedSession = null;
    await tokenStore.clear();
    if (_signOutDelegate != null) {
      await _signOutDelegate!();
    }
  }
}

class AuthController extends StateNotifier<AuthViewState> {
  final AuthService _authService;

  AuthController(this._authService)
      : super(
          AuthViewState(
            status: AuthStatus.unauthenticated,
            platformLabel: _authService.platformLabel,
            isOAuthConfigured: _authService.config.isConfiguredForCurrentPlatform(),
          ),
        );

  Future<void> initialize() async {
    final restored = await _authService.restoreSession();
    if (restored == null) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearSession: true,
        clearError: true,
      );
      return;
    }
    if (restored.accessToken.isEmpty || restored.isExpired()) {
      try {
        final refreshed = await _authService.signIn(interactive: false);
        state = state.copyWith(
          status: AuthStatus.authenticated,
          session: refreshed,
          clearError: true,
        );
        return;
      } catch (_) {
        state = state.copyWith(
          status: AuthStatus.needsReauth,
          session: restored,
          errorMessage: 'v2.auth.drive_session_expired'.tr(),
        );
        return;
      }
    }
    state = state.copyWith(
      status: AuthStatus.authenticated,
      session: restored,
      clearError: true,
    );
  }

  Future<bool> signIn({bool interactive = true}) async {
    state = state.copyWith(status: AuthStatus.authenticating, clearError: true);
    try {
      final session = await _authService.signIn(interactive: interactive);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        session: session,
        clearError: true,
      );
      return true;
    } on AuthNotConfiguredException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.needsReauth,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> reauthenticateOneTap() async {
    state = state.copyWith(status: AuthStatus.authenticating, clearError: true);
    try {
      final session = await _authService.reauthenticateOneTap();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        session: session,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.needsReauth,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  void markTokenExpired([String? reason]) {
    state = state.copyWith(
      status: AuthStatus.needsReauth,
      errorMessage: reason ?? 'v2.auth.drive_token_expired'.tr(),
    );
  }

  Future<void> signOut() async {
    await _authService.signOut();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearSession: true,
      clearError: true,
    );
  }
}

class _GoogleSignInOAuthBridge {
  GoogleSignIn? _client;

  GoogleSignIn _getClient(OAuthConfig config) {
    return _client ??= GoogleSignIn(
      clientId: kIsWeb && config.hasWebConfig ? config.webClientId : null,
      scopes: config.scopes,
    );
  }

  Future<AuthSession> signIn(OAuthConfig config, bool interactive) async {
    final client = _getClient(config);
    GoogleSignInAccount? account;
    if (interactive) {
      account = await client.signIn();
    } else {
      account = await client.signInSilently();
    }
    if (account == null) {
      throw AuthReauthRequiredException(
        'v2.auth.sign_in_cancelled'.tr(),
      );
    }
    final auth = await account.authentication;
    final accessToken = auth.accessToken ?? '';
    if (accessToken.isEmpty) {
      throw AuthReauthRequiredException(
        'v2.auth.no_access_token'.tr(),
      );
    }
    return AuthSession(
      email: account.email,
      displayName: account.displayName ?? account.email,
      accessToken: accessToken,
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 55)),
      grantedScopes: config.scopes,
    );
  }

  Future<void> signOut() async {
    await _client?.signOut();
  }
}

final oauthConfigProvider = Provider<OAuthConfig>((ref) {
  return OAuthConfig.fromEnvironment();
});

final authServiceProvider = Provider<AuthService>((ref) {
  final config = ref.watch(oauthConfigProvider);
  final platformLabel = kIsWeb
      ? 'web'
      : (defaultTargetPlatform == TargetPlatform.android
          ? 'android'
          : 'desktop_pkce');
  final bridge = _GoogleSignInOAuthBridge();
  AuthSession? lastDesktopSession;
  return PlatformAuthService(
    platformLabel: platformLabel,
    config: config,
    tokenStore: SharedPrefsAuthTokenStore(),
    signInDelegate: (cfg, interactive) async {
      if (platformLabel == 'desktop_pkce') {
        final session = await signInDesktopPkce(
          cfg,
          interactive,
          previousSession: lastDesktopSession,
        );
        lastDesktopSession = session;
        return session;
      }
      return bridge.signIn(cfg, interactive);
    },
    signOutDelegate: () async {
      lastDesktopSession = null;
      await bridge.signOut();
    },
  );
});

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthViewState>((ref) {
  return AuthController(ref.watch(authServiceProvider));
});

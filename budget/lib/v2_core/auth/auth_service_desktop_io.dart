import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'auth_service.dart';
import 'oauth_config.dart';

/// Native Desktop (Windows/macOS/Linux) OAuth 2.0 PKCE + `127.0.0.1` loopback.
Future<AuthSession> signInDesktopPkce(
  OAuthConfig config,
  bool interactive, {
  AuthSession? previousSession,
}) async {
  final clientId = config.desktopClientId.trim();
  if (clientId.isEmpty) {
    throw AuthNotConfiguredException('v2.auth.missing_desktop_client_id'.tr());
  }

  final existingRefresh = previousSession?.refreshToken?.trim() ?? '';
  if (!interactive) {
    if (existingRefresh.isEmpty) {
      throw AuthReauthRequiredException('v2.auth.drive_session_expired'.tr());
    }
    return _refreshDesktopToken(
      config: config,
      clientId: clientId,
      refreshToken: existingRefresh,
      previousSession: previousSession,
    );
  }

  final redirectParsed = Uri.parse(config.desktopLoopbackRedirectUri);
  final desiredPort = redirectParsed.hasPort ? redirectParsed.port : 43821;
  final callbackPath =
      redirectParsed.path.isEmpty ? '/oauth2callback' : redirectParsed.path;

  final server =
      await HttpServer.bind(InternetAddress.loopbackIPv4, desiredPort);
  final actualRedirectUri =
      'http://127.0.0.1:${server.port}$callbackPath';

  try {
    final pkce = PkcePair.generate();
    final stateBytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final expectedState = base64UrlEncode(stateBytes).replaceAll('=', '');

    final authUri = PkcePair.buildAuthorizationUri(
      clientId: clientId,
      redirectUri: actualRedirectUri,
      scopes: config.scopes,
      codeChallenge: pkce.codeChallenge,
      state: expectedState,
    );

    final launched = await launchUrl(
      authUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw AuthReauthRequiredException('v2.auth.sign_in_cancelled'.tr());
    }

    final code = await _waitForAuthCode(
      server: server,
      callbackPath: callbackPath,
      expectedState: expectedState,
    ).timeout(const Duration(minutes: 3));

    final tokenBody = <String, String>{
      'grant_type': 'authorization_code',
      'code': code,
      'client_id': clientId,
      'redirect_uri': actualRedirectUri,
      'code_verifier': pkce.codeVerifier,
    };
    if (config.desktopClientSecret.trim().isNotEmpty) {
      tokenBody['client_secret'] = config.desktopClientSecret.trim();
    }

    final tokenRes = await http.post(
      Uri.https('oauth2.googleapis.com', '/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: tokenBody,
    );
    if (tokenRes.statusCode < 200 || tokenRes.statusCode >= 300) {
      throw AuthReauthRequiredException(
        'OAuth token exchange failed (${tokenRes.statusCode})',
      );
    }

    final tokenJson = jsonDecode(tokenRes.body) as Map<String, dynamic>;
    final accessToken = (tokenJson['access_token'] ?? '').toString();
    if (accessToken.isEmpty) {
      throw AuthReauthRequiredException('v2.auth.no_access_token'.tr());
    }
    final refreshToken = tokenJson['refresh_token']?.toString() ??
        (existingRefresh.isNotEmpty ? existingRefresh : null);
    final expiresIn = (tokenJson['expires_in'] as num?)?.toInt() ?? 3600;

    final userInfo = await _fetchUserInfo(accessToken);
    return AuthSession(
      email: userInfo.$1,
      displayName: userInfo.$2,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: DateTime.now()
          .toUtc()
          .add(Duration(seconds: max(60, expiresIn - 120))),
      grantedScopes: config.scopes,
    );
  } on TimeoutException {
    throw AuthReauthRequiredException('v2.auth.sign_in_cancelled'.tr());
  } finally {
    await server.close(force: true);
  }
}

Future<String> _waitForAuthCode({
  required HttpServer server,
  required String callbackPath,
  required String expectedState,
}) async {
  await for (final req in server) {
    if (req.uri.path != callbackPath) {
      req.response
        ..statusCode = HttpStatus.notFound
        ..close();
      continue;
    }

    final err = req.uri.queryParameters['error'];
    final code = req.uri.queryParameters['code'];
    final state = req.uri.queryParameters['state'];

    req.response.headers.contentType = ContentType.html;
    if (err != null || code == null || state != expectedState) {
      req.response
        ..statusCode = HttpStatus.badRequest
        ..write(
          '<html><body style="font-family:sans-serif;padding:24px">'
          '<h3>EZwallet Sign-In Failed</h3>'
          '<p>Error: ${htmlEscape.convert(err ?? 'invalid_state')}</p>'
          '</body></html>',
        );
      await req.response.close();
      throw AuthReauthRequiredException('v2.auth.sign_in_cancelled'.tr());
    }

    req.response
      ..statusCode = HttpStatus.ok
      ..write(
        '<html><body style="font-family:sans-serif;padding:24px">'
        '<h3>EZwallet connected to Google Drive!</h3>'
        '<p>You can close this browser tab and return to EZwallet.</p>'
        '</body></html>',
      );
    await req.response.close();
    return code;
  }
  throw AuthReauthRequiredException('v2.auth.sign_in_cancelled'.tr());
}

Future<AuthSession> _refreshDesktopToken({
  required OAuthConfig config,
  required String clientId,
  required String refreshToken,
  AuthSession? previousSession,
}) async {
  final body = <String, String>{
    'grant_type': 'refresh_token',
    'refresh_token': refreshToken,
    'client_id': clientId,
  };
  if (config.desktopClientSecret.trim().isNotEmpty) {
    body['client_secret'] = config.desktopClientSecret.trim();
  }
  final res = await http.post(
    Uri.https('oauth2.googleapis.com', '/token'),
    headers: {'Content-Type': 'application/x-www-form-urlencoded'},
    body: body,
  );
  if (res.statusCode < 200 || res.statusCode >= 300) {
    throw AuthReauthRequiredException('v2.auth.drive_token_expired'.tr());
  }
  final json = jsonDecode(res.body) as Map<String, dynamic>;
  final accessToken = (json['access_token'] ?? '').toString();
  if (accessToken.isEmpty) {
    throw AuthReauthRequiredException('v2.auth.no_access_token'.tr());
  }
  final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
  return AuthSession(
    email: previousSession?.email ?? '',
    displayName: previousSession?.displayName ?? '',
    accessToken: accessToken,
    refreshToken: refreshToken,
    expiresAt: DateTime.now()
        .toUtc()
        .add(Duration(seconds: max(60, expiresIn - 120))),
    grantedScopes: config.scopes,
  );
}

Future<(String, String)> _fetchUserInfo(String accessToken) async {
  try {
    final res = await http.get(
      Uri.https('www.googleapis.com', '/oauth2/v2/userinfo'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final email = (json['email'] ?? '').toString();
      final name = (json['name'] ?? email).toString();
      return (email, name);
    }
  } catch (_) {}
  return ('', 'Google Drive');
}

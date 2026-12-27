import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class PluginWebViewSupportInfo {
  final bool canOpenSandbox;
  final bool webMessageListenerSupported;
  final bool documentStartScriptSupported;
  final bool serviceWorkerBasicUsageSupported;
  final int androidSdkInt;
  final String webViewPackageName;
  final String webViewVersionName;

  const PluginWebViewSupportInfo({
    required this.canOpenSandbox,
    required this.webMessageListenerSupported,
    required this.documentStartScriptSupported,
    required this.serviceWorkerBasicUsageSupported,
    required this.androidSdkInt,
    required this.webViewPackageName,
    required this.webViewVersionName,
  });

  factory PluginWebViewSupportInfo.fromMap(Map<Object?, Object?> map) {
    return PluginWebViewSupportInfo(
      canOpenSandbox: map['canOpenSandbox'] == true,
      webMessageListenerSupported: map['webMessageListenerSupported'] == true,
      documentStartScriptSupported: map['documentStartScriptSupported'] == true,
      serviceWorkerBasicUsageSupported:
          map['serviceWorkerBasicUsageSupported'] == true,
      androidSdkInt: (map['androidSdkInt'] as num?)?.toInt() ?? 0,
      webViewPackageName: (map['webViewPackageName'] as String?) ?? 'unknown',
      webViewVersionName: (map['webViewVersionName'] as String?) ?? 'unknown',
    );
  }
}

/// Thin Android host bridge for querying the canonical plugins root directory
/// and runtime System WebView capabilities (single source of truth in Kotlin).
class PluginHostChannel {
  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/plugin_host');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<String> getPluginsRootDir() async {
    if (!isSupportedPlatform) {
      throw UnsupportedError('Plugins are only supported on Android.');
    }
    final String? dir = await _channel.invokeMethod<String>('getPluginsRootDir');
    if (dir == null || dir.isEmpty) {
      throw StateError('Host returned empty plugins root directory.');
    }
    return dir;
  }

  static Future<PluginWebViewSupportInfo> checkWebViewSupport() async {
    if (!isSupportedPlatform) {
      return const PluginWebViewSupportInfo(
        canOpenSandbox: false,
        webMessageListenerSupported: false,
        documentStartScriptSupported: false,
        serviceWorkerBasicUsageSupported: false,
        androidSdkInt: 0,
        webViewPackageName: 'unsupported',
        webViewVersionName: 'unsupported',
      );
    }
    final Map<Object?, Object?>? raw = await _channel
        .invokeMethod<Map<Object?, Object?>>('checkWebViewSupport');
    if (raw == null) {
      return const PluginWebViewSupportInfo(
        canOpenSandbox: false,
        webMessageListenerSupported: false,
        documentStartScriptSupported: false,
        serviceWorkerBasicUsageSupported: false,
        androidSdkInt: 0,
        webViewPackageName: 'unknown',
        webViewVersionName: 'unknown',
      );
    }
    return PluginWebViewSupportInfo.fromMap(raw);
  }

  /// Verifies a DER-encoded ECDSA P-256 (SHA256withECDSA) signature via
  /// Android JCA. Always fails closed (returns `false`) on unsupported platforms
  /// or errors.
  static Future<bool> verifyEcdsaP256({
    required String publicKeySpkiBase64,
    required Uint8List payloadBytes,
    required String signatureDerBase64,
  }) async {
    if (!isSupportedPlatform) {
      return false;
    }
    try {
      final bool? verified = await _channel.invokeMethod<bool>(
        'verifyEcdsaP256',
        <String, dynamic>{
          'publicKeySpkiBase64': publicKeySpkiBase64,
          'payloadBytes': payloadBytes,
          'signatureDerBase64': signatureDerBase64,
        },
      );
      return verified == true;
    } catch (_) {
      return false;
    }
  }

  /// Reads a debug-only asset bundled under `android/app/src/debug/assets/`.
  /// Always returns `null` in release builds or non-Android platforms.
  static Future<Uint8List?> readDebugBundledAsset(String assetName) async {
    if (!kDebugMode || !isSupportedPlatform) {
      return null;
    }
    try {
      return await _channel.invokeMethod<Uint8List>(
        'readDebugBundledAsset',
        <String, dynamic>{'assetName': assetName},
      );
    } catch (_) {
      return null;
    }
  }
}

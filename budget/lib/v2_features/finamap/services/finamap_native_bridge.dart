import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FinaMapPermissionStatus {
  final bool fineGranted;
  final bool coarseGranted;
  final bool serviceRunning;
  final String finamapDeviceId;
  final bool recordingActive;
  final bool bgTrackingEnabled;

  const FinaMapPermissionStatus({
    this.fineGranted = false,
    this.coarseGranted = false,
    this.serviceRunning = false,
    this.finamapDeviceId = '',
    this.recordingActive = false,
    this.bgTrackingEnabled = false,
  });

  bool get hasAnyLocationPermission => fineGranted || coarseGranted;

  factory FinaMapPermissionStatus.fromMap(Map<Object?, Object?> map) {
    return FinaMapPermissionStatus(
      fineGranted: map['fineGranted'] == true,
      coarseGranted: map['coarseGranted'] == true,
      serviceRunning: map['serviceRunning'] == true,
      finamapDeviceId: (map['finamapDeviceId'] ?? '').toString(),
      recordingActive: map['recordingActive'] == true,
      bgTrackingEnabled: map['bgTrackingEnabled'] == true,
    );
  }
}

class FinaMapRawFix {
  final String id;
  final double lat;
  final double lng;
  final double accuracyMeters;
  final DateTime capturedAt;

  const FinaMapRawFix({
    required this.id,
    required this.lat,
    required this.lng,
    required this.accuracyMeters,
    required this.capturedAt,
  });

  factory FinaMapRawFix.fromMap(Map<Object?, Object?> map) {
    final ms = (map['capturedAtMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return FinaMapRawFix(
      id: (map['id'] ?? '').toString(),
      lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
      accuracyMeters: (map['accuracy'] as num?)?.toDouble() ?? 999.0,
      capturedAt: DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }
}

class FinaMapNativeBridge {
  FinaMapNativeBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/finamap');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void attachFixListener(void Function(FinaMapRawFix fix)? onFix) {
    if (!isSupportedPlatform) return;
    if (onFix == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLocationFix' && call.arguments is Map) {
        onFix(FinaMapRawFix.fromMap(call.arguments as Map<Object?, Object?>));
      }
    });
  }

  static Future<FinaMapPermissionStatus> getPermissionStatus() async {
    if (!isSupportedPlatform) return const FinaMapPermissionStatus();
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('getPermissionStatus');
      if (raw == null) return const FinaMapPermissionStatus();
      return FinaMapPermissionStatus.fromMap(raw);
    } catch (_) {
      return const FinaMapPermissionStatus();
    }
  }

  static Future<FinaMapPermissionStatus> requestForegroundPermission() async {
    if (!isSupportedPlatform) return const FinaMapPermissionStatus();
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('requestForegroundPermission');
      if (raw == null) return const FinaMapPermissionStatus();
      return FinaMapPermissionStatus.fromMap(raw);
    } catch (_) {
      return const FinaMapPermissionStatus();
    }
  }

  static Future<FinaMapRawFix?> getCurrentLocation({
    int timeoutMs = 6000,
  }) async {
    if (!isSupportedPlatform) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getCurrentLocation',
        <String, dynamic>{'timeoutMs': timeoutMs},
      );
      if (raw == null) return null;
      return FinaMapRawFix.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<({String name, String address})?> reverseGeocode({
    required double lat,
    required double lng,
  }) async {
    if (!isSupportedPlatform) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'reverseGeocode',
        <String, dynamic>{'lat': lat, 'lng': lng},
      );
      if (raw == null) return null;
      return (
        name: (raw['name'] ?? '').toString(),
        address: (raw['address'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<String> getOrCreateDeviceId() async {
    final status = await getPermissionStatus();
    return status.finamapDeviceId;
  }

  static Future<String?> resetDeviceId() async {
    if (!isSupportedPlatform) return null;
    try {
      return await _channel.invokeMethod<String>('resetDeviceId');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> startTrackingSession() async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('startTrackingSession')) ==
          true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopTrackingSession() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('stopTrackingSession');
    } catch (_) {}
  }

  static Future<List<FinaMapRawFix>> drainBufferedLocations() async {
    if (!isSupportedPlatform) return const [];
    try {
      final raw =
          await _channel.invokeMethod<List<Object?>>('drainBufferedLocations');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(FinaMapRawFix.fromMap)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  static Future<void> ackBufferedLocations(List<String> ids) async {
    if (!isSupportedPlatform || ids.isEmpty) return;
    try {
      await _channel.invokeMethod<bool>(
        'ackBufferedLocations',
        <String, dynamic>{'ids': ids},
      );
    } catch (_) {}
  }
}

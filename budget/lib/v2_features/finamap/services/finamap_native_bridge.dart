import 'dart:async';

import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FinaMapPermissionStatus {
  final bool fineGranted;
  final bool coarseGranted;
  final bool backgroundGranted;
  final bool serviceRunning;
  final String finamapDeviceId;
  final bool recordingActive;
  final bool bgTrackingEnabled;

  const FinaMapPermissionStatus({
    this.fineGranted = false,
    this.coarseGranted = false,
    this.backgroundGranted = false,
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
      backgroundGranted: map['backgroundGranted'] == true,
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

  static void Function(FinaMapRawFix fix)? _onFixCb;
  static void Function(FinaMapRawFix fix)? _onLiveLocationCb;
  static void Function(double headingDeg)? _onHeadingCb;

  static void _ensureChannelHandler() {
    if (!isSupportedPlatform) return;
    if (_onFixCb == null && _onLiveLocationCb == null && _onHeadingCb == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onLocationFix':
          if (call.arguments is Map && _onFixCb != null) {
            _onFixCb!(
                FinaMapRawFix.fromMap(call.arguments as Map<Object?, Object?>));
          }
          break;
        case 'onLiveLocation':
          if (call.arguments is Map && _onLiveLocationCb != null) {
            _onLiveLocationCb!(
                FinaMapRawFix.fromMap(call.arguments as Map<Object?, Object?>));
          }
          break;
        case 'onHeadingUpdate':
          if (call.arguments is num && _onHeadingCb != null) {
            _onHeadingCb!((call.arguments as num).toDouble());
          }
          break;
      }
    });
  }

  static void attachFixListener(void Function(FinaMapRawFix fix)? onFix) {
    _onFixCb = onFix;
    _ensureChannelHandler();
  }

  static void attachLiveListeners({
    void Function(FinaMapRawFix fix)? onLiveLocation,
    void Function(double headingDeg)? onHeading,
  }) {
    _onLiveLocationCb = onLiveLocation;
    _onHeadingCb = onHeading;
    _ensureChannelHandler();
  }

  static Future<bool> startLivePreview() async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('startLivePreview')) == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopLivePreview() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('stopLivePreview');
    } catch (_) {}
  }

  static Future<FinaMapPermissionStatus> requestBackgroundPermission() async {
    if (!isSupportedPlatform) return const FinaMapPermissionStatus();
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('requestBackgroundPermission');
      if (raw == null) return const FinaMapPermissionStatus();
      return FinaMapPermissionStatus.fromMap(raw);
    } catch (_) {
      return const FinaMapPermissionStatus();
    }
  }

  static Future<void> openAppLocationSettings() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('openAppLocationSettings');
    } catch (_) {}
  }

  static Future<bool> setBgTrackingEnabled(bool enabled) async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>(
            'setBgTrackingEnabled',
            <String, dynamic>{'enabled': enabled},
          )) ==
          true;
    } catch (_) {
      return false;
    }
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
      final formatted = MultiSourcePoiService.formatVietnameseAddress(
        houseNumber: (raw['subThoroughfare'] ?? '').toString(),
        street: (raw['thoroughfare'] ?? '').toString(),
        ward: (raw['subLocality'] ?? '').toString(),
        district: (raw['subAdminArea'] ?? raw['locality'] ?? '').toString(),
        province: (raw['adminArea'] ?? '').toString(),
        rawLine: (raw['address'] ?? '').toString(),
      );
      final rawFallback = (raw['address'] ?? '').toString().trim();
      return (
        name: (raw['name'] ?? '').toString(),
        address: formatted.isNotEmpty ? formatted : rawFallback,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<
      List<
          ({
            String name,
            String address,
            double lat,
            double lng,
            String countryCode,
          })>> forwardGeocode({
    required String query,
    double? lowerLeftLat,
    double? lowerLeftLng,
    double? upperRightLat,
    double? upperRightLng,
    int maxResults = 8,
  }) async {
    if (!isSupportedPlatform || query.trim().isEmpty) {
      return const [];
    }
    try {
      final raw = await _channel.invokeMethod<List<Object?>>(
        'forwardGeocode',
        <String, dynamic>{
          'query': query.trim(),
          if (lowerLeftLat != null) 'lowerLeftLat': lowerLeftLat,
          if (lowerLeftLng != null) 'lowerLeftLng': lowerLeftLng,
          if (upperRightLat != null) 'upperRightLat': upperRightLat,
          if (upperRightLng != null) 'upperRightLng': upperRightLng,
          'maxResults': maxResults,
        },
      );
      if (raw == null) return const [];
      final out = <({
        String name,
        String address,
        double lat,
        double lng,
        String countryCode,
      })>[];
      for (final item in raw.whereType<Map<Object?, Object?>>()) {
        final lat = (item['lat'] as num?)?.toDouble();
        final lng = (item['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        out.add((
          name: (item['name'] ?? '').toString(),
          address: (item['address'] ?? '').toString(),
          lat: lat,
          lng: lng,
          countryCode: (item['countryCode'] ?? '').toString(),
        ));
      }
      return out;
    } catch (_) {
      return const [];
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

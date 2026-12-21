// Path: lib/core/layout/app_insets.dart
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Optional native Android `WindowInsets` payload measured in logical dp.
@immutable
class NativeWindowInsetsSnapshot {
  const NativeWindowInsetsSnapshot({
    this.top = 0.0,
    this.bottom = 0.0,
    this.left = 0.0,
    this.right = 0.0,
    this.tappableBottom = 0.0,
    this.navigationBarBottom = 0.0,
    this.captionBottom = 0.0,
    this.systemGestureBottom = 0.0,
    this.imeBottom = 0.0,
  });

  final double top;
  final double bottom;
  final double left;
  final double right;
  final double tappableBottom;
  final double navigationBarBottom;
  final double captionBottom;
  final double systemGestureBottom;
  final double imeBottom;

  factory NativeWindowInsetsSnapshot.fromMap(Map<dynamic, dynamic> map) {
    double read(String key) {
      final dynamic raw = map[key];
      if (raw is num && raw.isFinite) return math.max(0.0, raw.toDouble());
      return 0.0;
    }

    return NativeWindowInsetsSnapshot(
      top: read('top'),
      bottom: read('bottom'),
      left: read('left'),
      right: read('right'),
      tappableBottom: read('tappableBottom'),
      navigationBarBottom: read('navigationBarBottom'),
      captionBottom: read('captionBottom'),
      systemGestureBottom: read('systemGestureBottom'),
      imeBottom: read('imeBottom'),
    );
  }

  double get maxSystemBottom => math.max(
        math.max(bottom, captionBottom),
        math.max(tappableBottom, navigationBarBottom),
      );
}

/// Unified safe/taskbar/cutout inset values for positioning floating chrome
/// (fixes T2 taskbar overlap and T4 top clipping on Android tablets).
@immutable
class AppInsets {
  const AppInsets({
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
    required this.keyboardBottom,
    required this.hasNativeInsets,
  });

  final double top;
  final double bottom;
  final double left;
  final double right;
  final double keyboardBottom;
  final bool hasNativeInsets;

  /// Effective bottom clearance including soft keyboard if open.
  double get bottomWithKeyboard => math.max(bottom, keyboardBottom);

  EdgeInsets toEdgeInsets() =>
      EdgeInsets.fromLTRB(left, top, right, bottom);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppInsets &&
          other.top == top &&
          other.bottom == bottom &&
          other.left == left &&
          other.right == right &&
          other.keyboardBottom == keyboardBottom &&
          other.hasNativeInsets == hasNativeInsets;

  @override
  int get hashCode => Object.hash(
        top,
        bottom,
        left,
        right,
        keyboardBottom,
        hasNativeInsets,
      );
}

/// Pure inset resolver combining Flutter `MediaQuery` insets with optional
/// native Android `WindowInsets` so taskbar heights omitted from
/// `MediaQuery.padding.bottom` are always respected.
AppInsets resolveAppInsets({
  required EdgeInsets padding,
  required EdgeInsets viewPadding,
  required EdgeInsets viewInsets,
  EdgeInsets systemGestureInsets = EdgeInsets.zero,
  NativeWindowInsetsSnapshot? native,
}) {
  final double top = math.max(
    math.max(padding.top, viewPadding.top),
    native?.top ?? 0.0,
  );
  final double left = math.max(
    math.max(padding.left, viewPadding.left),
    native?.left ?? 0.0,
  );
  final double right = math.max(
    math.max(padding.right, viewPadding.right),
    native?.right ?? 0.0,
  );

  // Only treat systemGestureInsets.bottom when it is a real bar (do not inflate
  // with huge gesture-drag zones if tappable/navigation bars are already reported).
  final double flutterBottom = math.max(padding.bottom, viewPadding.bottom);
  final double nativeBottom = native?.maxSystemBottom ?? 0.0;
  final double bottom = math.max(
    flutterBottom,
    nativeBottom > 0 ? nativeBottom : math.min(systemGestureInsets.bottom, 48.0),
  );
  final double keyboardBottom = math.max(
    viewInsets.bottom,
    native?.imeBottom ?? 0.0,
  );

  return AppInsets(
    top: top,
    bottom: bottom,
    left: left,
    right: right,
    keyboardBottom: keyboardBottom,
    hasNativeInsets: native != null,
  );
}

/// Lightweight read-only MethodChannel bridge to query Android `WindowInsets`
/// (`tappableElement`, `navigationBars`, `statusBars`, `displayCutout`).
/// Safely returns `null` on non-Android platforms or if unsupported.
class AppInsetsBridge {
  AppInsetsBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.sangditoive.ezwallet/window_insets');

  static NativeWindowInsetsSnapshot? _cached;

  static NativeWindowInsetsSnapshot? get cached => _cached;

  static Future<NativeWindowInsetsSnapshot?> fetch() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final dynamic raw = await _channel.invokeMethod<dynamic>('getWindowInsets');
      if (raw is Map) {
        _cached = NativeWindowInsetsSnapshot.fromMap(raw);
        return _cached;
      }
    } catch (_) {
      // Fallback cleanly to MediaQuery insets.
    }
    return null;
  }

  /// Resolves unified insets synchronously using the latest cached native read.
  static AppInsets of(BuildContext context) {
    final mq = MediaQuery.of(context);
    return resolveAppInsets(
      padding: mq.padding,
      viewPadding: mq.viewPadding,
      viewInsets: mq.viewInsets,
      systemGestureInsets: mq.systemGestureInsets,
      native: _cached,
    );
  }
}

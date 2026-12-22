// Path: lib/widgets/adaptive_nav/dock/dock_models.dart
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:flutter/material.dart';

/// Which horizontal window edge hosts the tablet Dock (both NavOrb & AddOrb).
enum DockSide {
  left('left'),
  right('right');

  const DockSide(this.storageKey);
  final String storageKey;

  static DockSide parse(Object? raw, {DockSide fallback = DockSide.right}) {
    if (raw is String) {
      final String lower = raw.trim().toLowerCase();
      if (lower == 'left' || lower == 'start') return DockSide.left;
      if (lower == 'right' || lower == 'end') return DockSide.right;
    }
    return fallback;
  }
}

/// Presentation style for the tablet navigation menu.
enum DockMode {
  /// Two linked circular orbs fanning out into bubble arcs (default).
  bubble('bubble'),

  /// Persistent vertical floating pill rail + detached AddOrb (no white gutter).
  rail('rail');

  const DockMode(this.storageKey);
  final String storageKey;

  static DockMode parse(Object? raw, {DockMode fallback = DockMode.bubble}) {
    if (raw is String) {
      final String lower = raw.trim().toLowerCase();
      if (lower == 'rail' || lower == 'pill' || lower == 'fixed') {
        return DockMode.rail;
      }
      if (lower == 'bubble' || lower == 'orb') {
        return DockMode.bubble;
      }
    }
    return fallback;
  }
}

/// Storage keys inside `appStateSettings` exclusively governing tablet Dock.
/// Phone (`< 600dp`) never reads or displays these options.
abstract final class DockSettingKeys {
  static const String side = 'tabletDockSide';
  static const String mode = 'tabletDockMode';
  static const String autoDim = 'tabletDockAutoDim';
  static const String listMode = 'tabletDockListMode';
  static const String offsetYMap = 'tabletDockOffsetYMap';

  /// Potential legacy keys checked once during migration without deleting them
  /// so compact/phone code paths stay 100% intact.
  static const List<String> legacySideKeys = <String>[
    'quickAddSide',
    'quickAddPosition',
    'tabletQuickAddSide',
  ];
}

/// Immutable snapshot of all tablet Dock preferences.
@immutable
class DockSettings {
  const DockSettings({
    this.side = DockSide.right,
    this.mode = DockMode.bubble,
    this.autoDim = true,
    this.listMode = false,
    this.offsetYMap = const <String, double>{},
  });

  final DockSide side;
  final DockMode mode;
  final bool autoDim;
  final bool listMode;
  final Map<String, double> offsetYMap;

  /// Migrates legacy quick-add side preferences into `tabletDockSide` if the
  /// unified key has not been explicitly configured yet. Returns `true` if a
  /// migration occurred.
  static bool migrateLegacySide(Map<String, dynamic> settings) {
    if (settings.containsKey(DockSettingKeys.side) &&
        settings[DockSettingKeys.side] is String &&
        (settings[DockSettingKeys.side] as String).isNotEmpty) {
      return false;
    }
    for (final String key in DockSettingKeys.legacySideKeys) {
      final dynamic raw = settings[key];
      if (raw is String && raw.trim().isNotEmpty) {
        final String lower = raw.trim().toLowerCase();
        if (lower.contains('left') || lower.contains('start')) {
          settings[DockSettingKeys.side] = DockSide.left.storageKey;
          return true;
        }
        if (lower.contains('right') || lower.contains('end')) {
          settings[DockSettingKeys.side] = DockSide.right.storageKey;
          return true;
        }
      }
    }
    return false;
  }

  factory DockSettings.fromSettings(Map<String, dynamic> settings) {
    migrateLegacySide(settings);
    final Map<String, double> parsedMap = <String, double>{};
    final dynamic rawMap = settings[DockSettingKeys.offsetYMap];
    if (rawMap is Map) {
      for (final MapEntry<dynamic, dynamic> e in rawMap.entries) {
        final dynamic v = e.value;
        if (e.key is String && v is num && v.isFinite) {
          parsedMap[e.key as String] = v.toDouble().clamp(0.0, 1.0);
        }
      }
    }

    return DockSettings(
      side: DockSide.parse(settings[DockSettingKeys.side]),
      mode: DockMode.parse(settings[DockSettingKeys.mode]),
      autoDim: settings[DockSettingKeys.autoDim] != false,
      listMode: settings[DockSettingKeys.listMode] == true,
      offsetYMap: parsedMap,
    );
  }

  static String slotKey(Orientation orientation, DockSide side) {
    final String orient =
        orientation == Orientation.landscape ? 'landscape' : 'portrait';
    return '${orient}_${side.storageKey}';
  }

  double resolveNormalizedY(Orientation orientation, DockSide targetSide) {
    final String key = slotKey(orientation, targetSide);
    return (offsetYMap[key] ?? DockTokens.defaultNormalizedY).clamp(0.0, 1.0);
  }

  Map<String, double> withNormalizedY(
    Orientation orientation,
    DockSide targetSide,
    double normalizedY,
  ) {
    final Map<String, double> next = Map<String, double>.from(offsetYMap);
    next[slotKey(orientation, targetSide)] = normalizedY.clamp(0.0, 1.0);
    return next;
  }

  DockSettings copyWith({
    DockSide? side,
    DockMode? mode,
    bool? autoDim,
    bool? listMode,
    Map<String, double>? offsetYMap,
  }) {
    return DockSettings(
      side: side ?? this.side,
      mode: mode ?? this.mode,
      autoDim: autoDim ?? this.autoDim,
      listMode: listMode ?? this.listMode,
      offsetYMap: offsetYMap ?? this.offsetYMap,
    );
  }
}

/// Data descriptor for one circular bubble action/destination in `BubbleMenu`.
@immutable
class BubbleItemData {
  const BubbleItemData({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    this.accentColor,
    this.isSelected = false,
    this.isSecondary = false,
    this.tooltip,
    this.onLongPress,
    this.onHoldStart,
    this.onHoldEnd,
    this.onHoldCancel,
    this.dismissOnTap = true,
    this.isActive = false,
    this.morphToStopSquare = false,
    this.activeBgColor,
    this.activeFgColor,
    this.activeGlyph,
    this.activeInlinePanelBuilder,
    this.iconScale = 1.0,
    this.customGlyph,
  });

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? accentColor;
  final bool isSelected;
  final bool isSecondary;
  final String? tooltip;
  final VoidCallback? onLongPress;
  final VoidCallback? onHoldStart;
  final VoidCallback? onHoldEnd;
  final VoidCallback? onHoldCancel;
  final bool dismissOnTap;
  final bool isActive;
  final bool morphToStopSquare;
  final Color? activeBgColor;
  final Color? activeFgColor;
  final Widget? activeGlyph;
  final Widget Function(BuildContext context, double maxWidth, bool labelOnLeft)?
      activeInlinePanelBuilder;
  final double iconScale;
  final Widget? customGlyph;
}

// Path: lib/widgets/adaptive_nav/dock/dock_avoidance.dart
import 'dart:math' as math;

import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:flutter/widgets.dart';

/// Registry allowing floating controls (e.g. Home Edit button, review button,
/// contextual action pills) to publish their screen-space bounding rects so the
/// tablet Dock smoothly shifts vertically out of the way.
class DockAvoidanceRegistry extends ChangeNotifier {
  DockAvoidanceRegistry();

  static final DockAvoidanceRegistry instance = DockAvoidanceRegistry();

  final Map<String, Rect> _rects = <String, Rect>{};

  Iterable<Rect> get rects => _rects.values;

  Map<String, Rect> get snapshot => Map<String, Rect>.unmodifiable(_rects);

  void register(String id, Rect rect) {
    if (rect.isEmpty) {
      unregister(id);
      return;
    }
    final Rect? prev = _rects[id];
    if (prev == rect) return;
    _rects[id] = rect;
    notifyListeners();
  }

  void unregister(String id) {
    if (_rects.remove(id) != null) {
      notifyListeners();
    }
  }

  void clear() {
    if (_rects.isEmpty) return;
    _rects.clear();
    notifyListeners();
  }
}

/// Pure vertical collision-avoidance solver.
///
/// Given a desired Dock top position, shifts it up or down (picking the shorter
/// displacement) whenever its horizontal band overlaps a registered obstacle,
/// always keeping the Dock clamped inside `[minY, maxY]`.
double resolveDockTopY({
  required double desiredTopY,
  required double clusterHeight,
  required double dockLeft,
  required double dockWidth,
  required double minY,
  required double maxY,
  required Iterable<Rect> obstacles,
  double clearance = DockTokens.avoidanceClearance,
}) {
  final double effectiveMaxY = math.max(minY, maxY);
  double current = desiredTopY.clamp(minY, effectiveMaxY);
  if (obstacles.isEmpty) return current;

  final List<Rect> horizontalOverlaps = obstacles.where((Rect obs) {
    if (obs.isEmpty) return false;
    final bool overlapsX =
        obs.right + clearance > dockLeft && obs.left - clearance < dockLeft + dockWidth;
    return overlapsX;
  }).toList();

  if (horizontalOverlaps.isEmpty) return current;

  bool collidesAt(double topY) {
    final double botY = topY + clusterHeight;
    for (final Rect obs in horizontalOverlaps) {
      if (botY + clearance > obs.top && topY - clearance < obs.bottom) {
        return true;
      }
    }
    return false;
  }

  if (!collidesAt(current)) return current;

  // Generate candidate positions immediately above and below every obstacle.
  final List<double> candidates = <double>[];
  for (final Rect obs in horizontalOverlaps) {
    final double above = (obs.top - clearance - clusterHeight).clamp(minY, effectiveMaxY);
    final double below = (obs.bottom + clearance).clamp(minY, effectiveMaxY);
    candidates
      ..add(above)
      ..add(below);
  }

  double? best;
  double bestDist = double.infinity;
  for (final double cand in candidates) {
    if (!collidesAt(cand)) {
      final double dist = (cand - current).abs();
      if (dist < bestDist) {
        bestDist = dist;
        best = cand;
      }
    }
  }

  return best ?? current;
}

/// Drop-in wrapper that registers a child's global bounding rect with
/// [DockAvoidanceRegistry] whenever mounted or laid out on tablet windows.
/// No-op on compact/phone windows (< 600dp).
class DockAvoidanceTarget extends StatefulWidget {
  const DockAvoidanceTarget({
    super.key,
    required this.avoidanceId,
    required this.child,
    this.registry,
  });

  final String avoidanceId;
  final Widget child;
  final DockAvoidanceRegistry? registry;

  @override
  State<DockAvoidanceTarget> createState() => _DockAvoidanceTargetState();
}

class _DockAvoidanceTargetState extends State<DockAvoidanceTarget> {
  DockAvoidanceRegistry get _registry =>
      widget.registry ?? DockAvoidanceRegistry.instance;

  void _report() {
    if (!mounted) return;
    final double width = MediaQuery.sizeOf(context).width;
    if (width < 600.0) {
      _registry.unregister(widget.avoidanceId);
      return;
    }
    final RenderObject? ro = context.findRenderObject();
    if (ro is RenderBox && ro.hasSize && ro.attached) {
      final Offset topLeft = ro.localToGlobal(Offset.zero);
      _registry.register(widget.avoidanceId, topLeft & ro.size);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  @override
  void didUpdateWidget(covariant DockAvoidanceTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avoidanceId != widget.avoidanceId) {
      _registry.unregister(oldWidget.avoidanceId);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  @override
  void dispose() {
    _registry.unregister(widget.avoidanceId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
    return widget.child;
  }
}

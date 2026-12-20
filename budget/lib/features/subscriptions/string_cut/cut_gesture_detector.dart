// Path: lib/features/subscriptions/string_cut/cut_gesture_detector.dart
import 'package:flutter/material.dart';

/// Kiểm tra hai đoạn thẳng `AB` và `CD` có cắt nhau không (dùng cross-product).
bool segmentsIntersect(Offset a, Offset b, Offset c, Offset d) {
  double cross(Offset o, Offset p, Offset q) {
    return (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
  }

  bool onSegment(Offset p, Offset q, Offset r) {
    return q.dx <= (p.dx > r.dx ? p.dx : r.dx) + 0.001 &&
        q.dx + 0.001 >= (p.dx < r.dx ? p.dx : r.dx) &&
        q.dy <= (p.dy > r.dy ? p.dy : r.dy) + 0.001 &&
        q.dy + 0.001 >= (p.dy < r.dy ? p.dy : r.dy);
  }

  final double d1 = cross(a, b, c);
  final double d2 = cross(a, b, d);
  final double d3 = cross(c, d, a);
  final double d4 = cross(c, d, b);

  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
    return true;
  }
  if (d1.abs() < 0.001 && onSegment(a, c, b)) return true;
  if (d2.abs() < 0.001 && onSegment(a, d, b)) return true;
  if (d3.abs() < 0.001 && onSegment(c, a, d)) return true;
  if (d4.abs() < 0.001 && onSegment(c, b, d)) return true;
  return false;
}

/// Vùng bắt cử chỉ kéo cắt ngang sợi dây phía trên thẻ treo.
///
/// Dùng [Listener] trực tiếp trong hit-area rộng ~44dp riêng biệt khỏi thân thẻ
/// để không xung đột với thao tác cuộn ngang của carousel.
class CutGestureDetector extends StatefulWidget {
  const CutGestureDetector({
    super.key,
    required this.child,
    required this.onCut,
    this.enabled = true,
    this.minSwipeSpeed = 120.0, // dp/s
    this.onSlashTrailChanged,
  });

  final Widget child;
  final void Function(Offset localCutPoint) onCut;
  final bool enabled;
  final double minSwipeSpeed;
  final void Function(Offset? start, Offset? end)? onSlashTrailChanged;

  @override
  State<CutGestureDetector> createState() => _CutGestureDetectorState();
}

class _CutGestureDetectorState extends State<CutGestureDetector> {
  Offset? _lastPos;
  DateTime? _lastTime;
  bool _hasCut = false;

  void _reset() {
    _lastPos = null;
    _lastTime = null;
    _hasCut = false;
    widget.onSlashTrailChanged?.call(null, null);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (PointerDownEvent event) {
        _lastPos = event.localPosition;
        _lastTime = DateTime.now();
        _hasCut = false;
      },
      onPointerMove: (PointerMoveEvent event) {
        if (_hasCut) return;
        final Offset? prev = _lastPos;
        final DateTime? prevTime = _lastTime;
        final Offset curr = event.localPosition;
        final DateTime now = DateTime.now();

        _lastPos = curr;
        _lastTime = now;
        if (prev == null || prevTime == null) return;

        final double dtSec =
            (now.microsecondsSinceEpoch - prevTime.microsecondsSinceEpoch) /
                1e6;
        final double dist = (curr - prev).distance;
        final double speed = dtSec > 0.0005 ? dist / dtSec : dist * 120;

        widget.onSlashTrailChanged?.call(prev, curr);

        final Size? size = context.size;
        if (size == null) return;
        final Offset stringTop = Offset(size.width / 2, 0);
        final Offset stringBottom = Offset(size.width / 2, size.height);

        final bool crossed =
            segmentsIntersect(prev, curr, stringTop, stringBottom);
        final bool fastEnough = speed >= widget.minSwipeSpeed || dist >= 18.0;

        if (crossed && fastEnough) {
          _hasCut = true;
          final Offset mid = Offset(
            size.width / 2,
            ((prev.dy + curr.dy) / 2).clamp(4.0, size.height - 4.0),
          );
          widget.onCut(mid);
        }
      },
      onPointerUp: (_) => _reset(),
      onPointerCancel: (_) => _reset(),
      child: widget.child,
    );
  }
}

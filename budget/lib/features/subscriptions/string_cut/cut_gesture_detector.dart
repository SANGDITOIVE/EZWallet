// Path: lib/features/subscriptions/string_cut/cut_gesture_detector.dart
import 'package:flutter/gestures.dart';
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

/// GestureRecognizer giành quyền xử lý ngay khi chạm vào vùng dây treo,
/// ngăn `ListView` cuộn ngang kéo cả dàn thẻ đi khi người dùng muốn cắt dây.
class _ImmediateCutGestureRecognizer extends OneSequenceGestureRecognizer {
  _ImmediateCutGestureRecognizer({
    required this.onPointerDownCallback,
    required this.onPointerMoveCallback,
    required this.onPointerEndCallback,
  });

  final void Function(PointerDownEvent event) onPointerDownCallback;
  final void Function(PointerMoveEvent event) onPointerMoveCallback;
  final VoidCallback onPointerEndCallback;

  int? _activePointer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
    onPointerDownCallback(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    if (event is PointerMoveEvent) {
      onPointerMoveCallback(event);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      final int pointer = event.pointer;
      _activePointer = null;
      stopTrackingPointer(pointer);
      onPointerEndCallback();
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    if (_activePointer == pointer) {
      _activePointer = null;
      onPointerEndCallback();
    }
  }

  @override
  String get debugDescription => 'immediate_string_cut';
}

/// Vùng bắt cử chỉ kéo cắt ngang sợi dây phía trên thẻ treo.
///
/// Dùng [RawGestureDetector] với recognizer ưu tiên để cô lập hoàn toàn khỏi
/// thao tác cuộn ngang của carousel ngay cả khi có từ 2 thẻ trở lên.
class CutGestureDetector extends StatefulWidget {
  const CutGestureDetector({
    super.key,
    required this.child,
    required this.onCut,
    this.enabled = true,
    this.minSwipeSpeed = 0.0,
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
  Offset? _startPos;
  Offset? _lastPos;
  bool _hasCut = false;

  void _reset() {
    _startPos = null;
    _lastPos = null;
    _hasCut = false;
    widget.onSlashTrailChanged?.call(null, null);
  }

  void _handleDown(PointerDownEvent event) {
    _startPos = event.localPosition;
    _lastPos = event.localPosition;
    _hasCut = false;
  }

  void _handleMove(PointerMoveEvent event) {
    if (_hasCut || !widget.enabled) return;
    final Offset? prev = _lastPos;
    final Offset? start = _startPos;
    final Offset curr = event.localPosition;

    _lastPos = curr;
    if (prev == null || start == null) return;

    widget.onSlashTrailChanged?.call(prev, curr);

    final Size? size = context.size;
    if (size == null) return;
    final Offset stringTop = Offset(size.width / 2, 0);
    final Offset stringBottom = Offset(size.width / 2, size.height);

    final bool crossed =
        segmentsIntersect(prev, curr, stringTop, stringBottom) ||
            segmentsIntersect(start, curr, stringTop, stringBottom);
    final double horizTravel = (curr.dx - start.dx).abs();

    if (crossed && horizTravel >= 10.0) {
      _hasCut = true;
      final Offset mid = Offset(
        size.width / 2,
        ((prev.dy + curr.dy) / 2).clamp(4.0, size.height - 4.0),
      );
      widget.onCut(mid);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        _ImmediateCutGestureRecognizer: GestureRecognizerFactoryWithHandlers<
            _ImmediateCutGestureRecognizer>(
          () => _ImmediateCutGestureRecognizer(
            onPointerDownCallback: _handleDown,
            onPointerMoveCallback: _handleMove,
            onPointerEndCallback: _reset,
          ),
          (_ImmediateCutGestureRecognizer instance) {},
        ),
      },
      child: widget.child,
    );
  }
}

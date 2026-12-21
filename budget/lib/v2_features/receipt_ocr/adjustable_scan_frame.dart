import 'package:flutter/material.dart';

/// Named preset framing ratios in normalized `[0..1]` container space.
class ScanFramePresets {
  const ScanFramePresets._();

  static const Rect billVertical = Rect.fromLTWH(0.10, 0.13, 0.80, 0.56);
  static const Rect stockOrder = Rect.fromLTWH(0.05, 0.24, 0.90, 0.36);
  static const Rect full = Rect.fromLTWH(0.04, 0.06, 0.92, 0.88);
}

enum _DragHandle {
  move,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  bottom,
  left,
  right,
}

/// Interactive draggable & resizable scan/crop reticle.
/// Coordinates are stored and emitted as normalized `[0..1]` [Rect] values
/// relative to the parent widget's rendered [Size].
class AdjustableScanFrame extends StatefulWidget {
  final Rect normalizedRect;
  final ValueChanged<Rect> onChanged;
  final Color accentColor;
  final double minWidth;
  final double minHeight;
  final EdgeInsets safeBoundsPadding;

  const AdjustableScanFrame({
    super.key,
    required this.normalizedRect,
    required this.onChanged,
    required this.accentColor,
    this.minWidth = 110,
    this.minHeight = 80,
    this.safeBoundsPadding = EdgeInsets.zero,
  });

  @override
  State<AdjustableScanFrame> createState() => _AdjustableScanFrameState();
}

class _AdjustableScanFrameState extends State<AdjustableScanFrame> {
  _DragHandle? _activeHandle;

  Rect _toPxRect(Size size) => Rect.fromLTWH(
        widget.normalizedRect.left * size.width,
        widget.normalizedRect.top * size.height,
        widget.normalizedRect.width * size.width,
        widget.normalizedRect.height * size.height,
      );

  Rect _clampAndNormalize(Rect pxRect, Size size) {
    final minX = widget.safeBoundsPadding.left;
    final minY = widget.safeBoundsPadding.top;
    final maxX = (size.width - widget.safeBoundsPadding.right).clamp(minX + widget.minWidth, size.width);
    final maxY = (size.height - widget.safeBoundsPadding.bottom).clamp(minY + widget.minHeight, size.height);

    var l = pxRect.left;
    var t = pxRect.top;
    var r = pxRect.right;
    var b = pxRect.bottom;

    if (r - l < widget.minWidth) {
      final mid = (l + r) / 2;
      l = mid - widget.minWidth / 2;
      r = mid + widget.minWidth / 2;
    }
    if (b - t < widget.minHeight) {
      final mid = (t + b) / 2;
      t = mid - widget.minHeight / 2;
      b = mid + widget.minHeight / 2;
    }

    if (l < minX) {
      final shift = minX - l;
      l = minX;
      if (_activeHandle == _DragHandle.move) r += shift;
    }
    if (r > maxX) {
      final shift = r - maxX;
      r = maxX;
      if (_activeHandle == _DragHandle.move) l = (l - shift).clamp(minX, maxX - widget.minWidth);
    }
    if (t < minY) {
      final shift = minY - t;
      t = minY;
      if (_activeHandle == _DragHandle.move) b += shift;
    }
    if (b > maxY) {
      final shift = b - maxY;
      b = maxY;
      if (_activeHandle == _DragHandle.move) t = (t - shift).clamp(minY, maxY - widget.minHeight);
    }

    r = r.clamp(l + widget.minWidth, maxX);
    b = b.clamp(t + widget.minHeight, maxY);

    return Rect.fromLTRB(
      (l / size.width).clamp(0.0, 1.0),
      (t / size.height).clamp(0.0, 1.0),
      (r / size.width).clamp(0.0, 1.0),
      (b / size.height).clamp(0.0, 1.0),
    );
  }

  void _applyDelta(Offset delta, Size size) {
    final handle = _activeHandle;
    if (handle == null) return;
    final cur = _toPxRect(size);
    Rect next;
    switch (handle) {
      case _DragHandle.move:
        next = cur.shift(delta);
        break;
      case _DragHandle.topLeft:
        next = Rect.fromLTRB(
          (cur.left + delta.dx).clamp(0.0, cur.right - widget.minWidth),
          (cur.top + delta.dy).clamp(0.0, cur.bottom - widget.minHeight),
          cur.right,
          cur.bottom,
        );
        break;
      case _DragHandle.topRight:
        next = Rect.fromLTRB(
          cur.left,
          (cur.top + delta.dy).clamp(0.0, cur.bottom - widget.minHeight),
          (cur.right + delta.dx).clamp(cur.left + widget.minWidth, size.width),
          cur.bottom,
        );
        break;
      case _DragHandle.bottomLeft:
        next = Rect.fromLTRB(
          (cur.left + delta.dx).clamp(0.0, cur.right - widget.minWidth),
          cur.top,
          cur.right,
          (cur.bottom + delta.dy).clamp(cur.top + widget.minHeight, size.height),
        );
        break;
      case _DragHandle.bottomRight:
        next = Rect.fromLTRB(
          cur.left,
          cur.top,
          (cur.right + delta.dx).clamp(cur.left + widget.minWidth, size.width),
          (cur.bottom + delta.dy).clamp(cur.top + widget.minHeight, size.height),
        );
        break;
      case _DragHandle.top:
        next = Rect.fromLTRB(
          cur.left,
          (cur.top + delta.dy).clamp(0.0, cur.bottom - widget.minHeight),
          cur.right,
          cur.bottom,
        );
        break;
      case _DragHandle.bottom:
        next = Rect.fromLTRB(
          cur.left,
          cur.top,
          cur.right,
          (cur.bottom + delta.dy).clamp(cur.top + widget.minHeight, size.height),
        );
        break;
      case _DragHandle.left:
        next = Rect.fromLTRB(
          (cur.left + delta.dx).clamp(0.0, cur.right - widget.minWidth),
          cur.top,
          cur.right,
          cur.bottom,
        );
        break;
      case _DragHandle.right:
        next = Rect.fromLTRB(
          cur.left,
          cur.top,
          (cur.right + delta.dx).clamp(cur.left + widget.minWidth, size.width),
          cur.bottom,
        );
        break;
    }
    widget.onChanged(_clampAndNormalize(next, size));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        if (size.width <= 0 || size.height <= 0) return const SizedBox.shrink();
        final r = _toPxRect(size);
        const cornerHit = 38.0;
        const edgeHit = 22.0;

        Widget buildHandle({
          required _DragHandle handle,
          required double left,
          required double top,
          required double width,
          required double height,
        }) {
          return Positioned(
            left: left,
            top: top,
            width: width,
            height: height,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => setState(() => _activeHandle = handle),
              onPanUpdate: (d) => _applyDelta(d.delta, size),
              onPanEnd: (_) => setState(() => _activeHandle = null),
              onPanCancel: () => setState(() => _activeHandle = null),
            ),
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            // Translucent scrim outside the frame + bright rounded corner brackets
            IgnorePointer(
              child: CustomPaint(
                painter: _ScrimAndCornersPainter(
                  frameRect: r,
                  accentColor: widget.accentColor,
                  isDragging: _activeHandle != null,
                ),
              ),
            ),

            // Drag interior to reposition
            buildHandle(
              handle: _DragHandle.move,
              left: r.left + 16,
              top: r.top + 16,
              width: (r.width - 32).clamp(24.0, size.width),
              height: (r.height - 32).clamp(24.0, size.height),
            ),

            // 4 edge resize bars
            buildHandle(
              handle: _DragHandle.top,
              left: r.left + cornerHit / 2,
              top: r.top - edgeHit / 2,
              width: (r.width - cornerHit).clamp(16.0, size.width),
              height: edgeHit,
            ),
            buildHandle(
              handle: _DragHandle.bottom,
              left: r.left + cornerHit / 2,
              top: r.bottom - edgeHit / 2,
              width: (r.width - cornerHit).clamp(16.0, size.width),
              height: edgeHit,
            ),
            buildHandle(
              handle: _DragHandle.left,
              left: r.left - edgeHit / 2,
              top: r.top + cornerHit / 2,
              width: edgeHit,
              height: (r.height - cornerHit).clamp(16.0, size.height),
            ),
            buildHandle(
              handle: _DragHandle.right,
              left: r.right - edgeHit / 2,
              top: r.top + cornerHit / 2,
              width: edgeHit,
              height: (r.height - cornerHit).clamp(16.0, size.height),
            ),

            // 4 corner resize handles (generous touch targets)
            buildHandle(
              handle: _DragHandle.topLeft,
              left: r.left - cornerHit / 2,
              top: r.top - cornerHit / 2,
              width: cornerHit,
              height: cornerHit,
            ),
            buildHandle(
              handle: _DragHandle.topRight,
              left: r.right - cornerHit / 2,
              top: r.top - cornerHit / 2,
              width: cornerHit,
              height: cornerHit,
            ),
            buildHandle(
              handle: _DragHandle.bottomLeft,
              left: r.left - cornerHit / 2,
              top: r.bottom - cornerHit / 2,
              width: cornerHit,
              height: cornerHit,
            ),
            buildHandle(
              handle: _DragHandle.bottomRight,
              left: r.right - cornerHit / 2,
              top: r.bottom - cornerHit / 2,
              width: cornerHit,
              height: cornerHit,
            ),
          ],
        );
      },
    );
  }
}

class _ScrimAndCornersPainter extends CustomPainter {
  final Rect frameRect;
  final Color accentColor;
  final bool isDragging;

  const _ScrimAndCornersPainter({
    required this.frameRect,
    required this.accentColor,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final holeRRect = RRect.fromRectAndRadius(frameRect, const Radius.circular(18));
    final hole = Path()..addRRect(holeRRect);
    final scrim = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withOpacity(isDragging ? 0.56 : 0.44),
    );

    // Subtle full border
    canvas.drawRRect(
      holeRRect,
      Paint()
        ..color = Colors.white.withOpacity(isDragging ? 0.65 : 0.34)
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke,
    );

    // Rule-of-thirds light guides only while adjusting frame
    if (isDragging) {
      final gp = Paint()
        ..color = Colors.white.withOpacity(0.22)
        ..strokeWidth = 0.8;
      canvas.drawLine(
        Offset(frameRect.left + frameRect.width / 3, frameRect.top),
        Offset(frameRect.left + frameRect.width / 3, frameRect.bottom),
        gp,
      );
      canvas.drawLine(
        Offset(frameRect.left + frameRect.width * 2 / 3, frameRect.top),
        Offset(frameRect.left + frameRect.width * 2 / 3, frameRect.bottom),
        gp,
      );
      canvas.drawLine(
        Offset(frameRect.left, frameRect.top + frameRect.height / 3),
        Offset(frameRect.right, frameRect.top + frameRect.height / 3),
        gp,
      );
      canvas.drawLine(
        Offset(frameRect.left, frameRect.top + frameRect.height * 2 / 3),
        Offset(frameRect.right, frameRect.top + frameRect.height * 2 / 3),
        gp,
      );
    }

    // Thick corner L-brackets
    final bp = Paint()
      ..color = accentColor
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 26.0;
    const rad = 16.0;
    final l = frameRect.left;
    final t = frameRect.top;
    final r = frameRect.right;
    final b = frameRect.bottom;

    canvas.drawPath(
      Path()
        ..moveTo(l, t + len)
        ..lineTo(l, t + rad)
        ..quadraticBezierTo(l, t, l + rad, t)
        ..lineTo(l + len, t),
      bp,
    );
    canvas.drawPath(
      Path()
        ..moveTo(r - len, t)
        ..lineTo(r - rad, t)
        ..quadraticBezierTo(r, t, r, t + rad)
        ..lineTo(r, t + len),
      bp,
    );
    canvas.drawPath(
      Path()
        ..moveTo(l, b - len)
        ..lineTo(l, b - rad)
        ..quadraticBezierTo(l, b, l + rad, b)
        ..lineTo(l + len, b),
      bp,
    );
    canvas.drawPath(
      Path()
        ..moveTo(r - len, b)
        ..lineTo(r - rad, b)
        ..quadraticBezierTo(r, b, r, b - rad)
        ..lineTo(r, b - len),
      bp,
    );

    // Subtle edge drag pill indicators
    final ep = Paint()
      ..color = Colors.white.withOpacity(0.75)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(frameRect.center.dx - 16, t),
      Offset(frameRect.center.dx + 16, t),
      ep,
    );
    canvas.drawLine(
      Offset(frameRect.center.dx - 16, b),
      Offset(frameRect.center.dx + 16, b),
      ep,
    );
    canvas.drawLine(
      Offset(l, frameRect.center.dy - 14),
      Offset(l, frameRect.center.dy + 14),
      ep,
    );
    canvas.drawLine(
      Offset(r, frameRect.center.dy - 14),
      Offset(r, frameRect.center.dy + 14),
      ep,
    );
  }

  @override
  bool shouldRepaint(covariant _ScrimAndCornersPainter oldDelegate) =>
      oldDelegate.frameRect != frameRect ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.isDragging != isDragging;
}

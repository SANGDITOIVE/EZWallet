import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Pure-Flutter image crop helper (zero external dependencies).
/// Decodes raw bytes into a [ui.Image], crops using a normalized rectangle
/// (`0..1` coordinates relative to the displayed image), and encodes back to PNG.
Future<Uint8List?> cropImageBytesNormalized({
  required Uint8List sourceBytes,
  required Rect normalizedRect,
  int maxDimension = 1600,
}) async {
  try {
    final safeLeft = normalizedRect.left.clamp(0.0, 0.96);
    final safeTop = normalizedRect.top.clamp(0.0, 0.96);
    final safeRight = normalizedRect.right.clamp(safeLeft + 0.04, 1.0);
    final safeBottom = normalizedRect.bottom.clamp(safeTop + 0.04, 1.0);

    // Skip expensive re-encode when crop covers nearly the whole frame.
    if (safeLeft <= 0.01 &&
        safeTop <= 0.01 &&
        safeRight >= 0.99 &&
        safeBottom >= 0.99) {
      return sourceBytes;
    }

    final codec = await ui.instantiateImageCodec(sourceBytes);
    final frame = await codec.getNextFrame();
    final srcImg = frame.image;
    final imgW = srcImg.width.toDouble();
    final imgH = srcImg.height.toDouble();

    final srcRect = Rect.fromLTRB(
      safeLeft * imgW,
      safeTop * imgH,
      safeRight * imgW,
      safeBottom * imgH,
    );

    var outW = srcRect.width;
    var outH = srcRect.height;
    if (outW > maxDimension || outH > maxDimension) {
      final scale = maxDimension / (outW > outH ? outW : outH);
      outW *= scale;
      outH *= scale;
    }
    final targetW = outW.round().clamp(16, maxDimension);
    final targetH = outH.round().clamp(16, maxDimension);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      srcImg,
      srcRect,
      Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final cropped = await picture.toImage(targetW, targetH);
    final byteData = await cropped.toByteData(format: ui.ImageByteFormat.png);

    srcImg.dispose();
    cropped.dispose();
    picture.dispose();
    codec.dispose();

    return byteData?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

/// Maps a reticle rectangle in viewport coordinates onto normalized `[0..1]`
/// image coordinates when the camera preview is rendered with `BoxFit.cover`.
Rect mapViewportRectToCoverImageNormalized({
  required Rect viewportFrame,
  required Size viewportSize,
  required Size imageSize,
}) {
  if (viewportSize.width <= 0 ||
      viewportSize.height <= 0 ||
      imageSize.width <= 0 ||
      imageSize.height <= 0) {
    return const Rect.fromLTWH(0, 0, 1, 1);
  }
  final fitted = applyBoxFit(BoxFit.cover, imageSize, viewportSize);
  final destSize = fitted.destination;
  final dx = (destSize.width - viewportSize.width) / 2.0;
  final dy = (destSize.height - viewportSize.height) / 2.0;

  final left = ((viewportFrame.left + dx) / destSize.width).clamp(0.0, 0.96);
  final top = ((viewportFrame.top + dy) / destSize.height).clamp(0.0, 0.96);
  final right = ((viewportFrame.right + dx) / destSize.width).clamp(left + 0.04, 1.0);
  final bottom = ((viewportFrame.bottom + dy) / destSize.height).clamp(top + 0.04, 1.0);
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Maps a crop rectangle over an image rendered with `BoxFit.contain` back into
/// normalized `[0..1]` source image coordinates.
Rect mapViewportRectToContainImageNormalized({
  required Rect viewportFrame,
  required Size viewportSize,
  required Size imageSize,
}) {
  if (viewportSize.width <= 0 ||
      viewportSize.height <= 0 ||
      imageSize.width <= 0 ||
      imageSize.height <= 0) {
    return const Rect.fromLTWH(0, 0, 1, 1);
  }
  final fitted = applyBoxFit(BoxFit.contain, imageSize, viewportSize);
  final destSize = fitted.destination;
  final offsetX = (viewportSize.width - destSize.width) / 2.0;
  final offsetY = (viewportSize.height - destSize.height) / 2.0;

  final left = ((viewportFrame.left - offsetX) / destSize.width).clamp(0.0, 0.96);
  final top = ((viewportFrame.top - offsetY) / destSize.height).clamp(0.0, 0.96);
  final right = ((viewportFrame.right - offsetX) / destSize.width).clamp(left + 0.04, 1.0);
  final bottom = ((viewportFrame.bottom - offsetY) / destSize.height).clamp(top + 0.04, 1.0);
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Reads the pixel dimensions of encoded image bytes.
Future<Size?> decodeImageSize(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final size = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
    frame.image.dispose();
    codec.dispose();
    return size;
  } catch (_) {
    return null;
  }
}

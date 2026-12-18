import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'receipt_ocr_provider.dart';

/// Offline 0-token ML Kit OCR provider compiled ONLY on `dart.library.io` targets.
class MlKitReceiptOcrProvider implements ReceiptOcrProvider {
  final TextRecognizer _recognizer;

  MlKitReceiptOcrProvider({TextRecognizer? recognizer})
      : _recognizer =
            recognizer ?? TextRecognizer(script: TextRecognitionScript.latin);

  @override
  bool get supportsOfflineOcr => true;

  @override
  Future<ReceiptOcrRawResult> recognizeImage(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await _recognizer.processImage(inputImage);
      final rawLines = <({String text, double top, double bottom})>[];
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final text = line.text.trim();
          if (text.isEmpty) continue;
          final box = line.boundingBox;
          rawLines.add((text: text, top: box.top, bottom: box.bottom));
        }
      }
      if (rawLines.isEmpty) {
        return ReceiptOcrRawResult(
          fullText: recognized.text,
          lines: const [],
          requiresManualEntry: true,
          errorMessage: 'v2.ocr.no_text_detected'.tr(),
          imagePath: imagePath,
        );
      }

      rawLines.sort((a, b) => a.top.compareTo(b.top));
      final minTop = rawLines.map((l) => l.top).reduce(math.min);
      final maxBottom = rawLines.map((l) => l.bottom).reduce(math.max);
      final span = math.max(1.0, maxBottom - minTop);

      final mapped = <ReceiptOcrLine>[];
      for (var i = 0; i < rawLines.length; i++) {
        final l = rawLines[i];
        final ny = span <= 1.0 && rawLines.length > 1
            ? i / (rawLines.length - 1)
            : ((l.top - minTop) / span).clamp(0.0, 1.0);
        mapped.add(
          ReceiptOcrLine(
            text: l.text,
            normalizedY: ny,
          ),
        );
      }

      return ReceiptOcrRawResult(
        fullText: mapped.map((e) => e.text).join('\n'),
        lines: mapped,
        requiresManualEntry: false,
        imagePath: imagePath,
      );
    } catch (_) {
      return ReceiptOcrRawResult(
        fullText: '',
        lines: const [],
        requiresManualEntry: true,
        errorMessage: 'v2.ocr.read_image_failed'.tr(),
        imagePath: imagePath,
      );
    }
  }

  @override
  Future<void> dispose() => _recognizer.close();
}

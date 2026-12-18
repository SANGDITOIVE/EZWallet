import 'package:easy_localization/easy_localization.dart';

class ReceiptOcrLine {
  final String text;
  final double normalizedY;
  final double confidence;

  const ReceiptOcrLine({
    required this.text,
    required this.normalizedY,
    this.confidence = 0.85,
  });
}

class ReceiptOcrRawResult {
  final String fullText;
  final List<ReceiptOcrLine> lines;
  final bool requiresManualEntry;
  final String? errorMessage;
  final String? imagePath;

  const ReceiptOcrRawResult({
    required this.fullText,
    required this.lines,
    this.requiresManualEntry = false,
    this.errorMessage,
    this.imagePath,
  });
}

/// Platform-split Receipt OCR contract (Phase 5).
/// Zero AI tokens: Mobile uses offline Google ML Kit; Web/Desktop uses manual fallback.
abstract class ReceiptOcrProvider {
  bool get supportsOfflineOcr;

  Future<ReceiptOcrRawResult> recognizeImage(String imagePath);

  Future<void> dispose();
}

/// Fallback provider for Web/Desktop targets where ML Kit native libs are excluded.
class ManualReceiptFallbackProvider implements ReceiptOcrProvider {
  @override
  bool get supportsOfflineOcr => false;

  @override
  Future<ReceiptOcrRawResult> recognizeImage(String imagePath) async {
    return ReceiptOcrRawResult(
      fullText: '',
      lines: const [],
      requiresManualEntry: true,
      errorMessage: 'v2.ocr.web_desktop_manual_fallback'.tr(),
      imagePath: imagePath,
    );
  }

  @override
  Future<void> dispose() async {}
}

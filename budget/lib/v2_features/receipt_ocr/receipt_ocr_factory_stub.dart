import 'receipt_ocr_provider.dart';

ReceiptOcrProvider createPlatformReceiptOcrProvider() {
  return ManualReceiptFallbackProvider();
}

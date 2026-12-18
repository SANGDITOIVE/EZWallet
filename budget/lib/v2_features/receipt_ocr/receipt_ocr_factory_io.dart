import 'dart:io' show Platform;

import 'mlkit_receipt_ocr_provider.dart';
import 'receipt_ocr_provider.dart';

ReceiptOcrProvider createPlatformReceiptOcrProvider() {
  if (Platform.isAndroid || Platform.isIOS) {
    return MlKitReceiptOcrProvider();
  }
  return ManualReceiptFallbackProvider();
}

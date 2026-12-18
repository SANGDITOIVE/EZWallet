# Unused optional ML Kit text recognition scripts (FinanceOS only uses TextRecognitionScript.latin)
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# Keep v2 native Android bridge, listener, sanitizer, updater, and share intent handler
-keep class com.sangditoive.ezwallet.FinanceNotificationListener { *; }
-keep class com.sangditoive.ezwallet.NativePendingQueueStore { *; }
-keep class com.sangditoive.ezwallet.NotificationSanitizer { *; }
-keep class com.sangditoive.ezwallet.ShareIntentHandler { *; }
-keep class com.sangditoive.ezwallet.ApkUpdater { *; }
-keep class com.sangditoive.ezwallet.UpdateFileProvider { *; }

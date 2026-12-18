# Unused optional ML Kit text recognition scripts (FinanceOS only uses TextRecognitionScript.latin)
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# Keep v2 native Android bridge, listener, sanitizer, and share intent handler
-keep class com.budget.tracker_app.FinanceNotificationListener { *; }
-keep class com.budget.tracker_app.NativePendingQueueStore { *; }
-keep class com.budget.tracker_app.NotificationSanitizer { *; }
-keep class com.budget.tracker_app.ShareIntentHandler { *; }

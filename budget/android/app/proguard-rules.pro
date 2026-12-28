# Keep reflection / generics / annotations / WebView JS bridge metadata
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,JavascriptInterface
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Unused optional ML Kit text recognition scripts (FinanceOS only uses TextRecognitionScript.latin)
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# Optional transitive warnings common with Google APIs / Play Core / AndroidX under R8
-dontwarn org.slf4j.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn com.google.j2objc.annotations.**
-dontwarn com.google.appengine.**

# Keep all EZWallet native Kotlin/Java classes (MainActivity, AppIconManager, Plugin sandbox & verifier,
# Home Widgets, WorkManager workers, NotificationListener, Updater, ShareIntentHandler, FileProvider)
-keep class com.sangditoive.ezwallet.** { *; }

# Keep JNI & native bindings for offline Voice (sherpa_onnx / onnxruntime)
-keep class com.k2fsa.sherpa.onnx.** { *; }
-keep class ai.onnxruntime.** { *; }

# Keep MLKit OCR, Google Play Services, Google APIs (Drive backup)
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.api.** { *; }

# Keep WorkManager & WebKit (WebMessageListener / AssetLoader)
-keep class androidx.work.** { *; }
-keep class androidx.webkit.** { *; }

# Keep Flutter plugin classes and local notifications receivers
-keep class io.flutter.plugins.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Keep MapLibre GL Native SDK & Flutter plugin classes
-keep class org.maplibre.** { *; }
-dontwarn org.maplibre.**
-dontwarn com.google.android.gms.location.**

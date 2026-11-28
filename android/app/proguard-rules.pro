# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Mobile Scanner / ML Kit
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# Video Player / Media3
-keep class androidx.media3.** { *; }
-dontwarn androidx.media3.**

# Google Play Core / Deferred Components
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**


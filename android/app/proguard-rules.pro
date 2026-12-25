# Gene - Dec, 23, 2026: R8/ProGuard keep rules for release builds
-keep class com.vaya.vaya.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep tracelet and Play Services location APIs
-keep class com.tracelet.** { *; }
-keep class com.google.android.gms.location.** { *; }
-keep class com.google.android.gms.common.** { *; }

# Keep Drift / SQLite native bindings
-keep class org.sqlite.** { *; }
-keep class com.simolus3.sqlite3.** { *; }

# Ignore optional annotation classes
-dontwarn java.lang.instrument.ClassFileTransformer
-dontwarn org.jetbrains.annotations.**
-dontwarn javax.annotation.**
-dontwarn com.google.errorprone.annotations.**

# Gene - Dec, 25, 2026: ignore optional Play Core split classes pulled in by Flutter embedding
-dontwarn com.google.android.play.core.**

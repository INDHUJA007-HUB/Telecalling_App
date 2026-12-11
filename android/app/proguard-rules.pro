# Keep app entry points and custom MethodChannel handlers.
-keep class com.myconnect.myconnect.** { *; }

# Keep Flutter and Firebase annotations / reflection targets.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class com.google.firebase.messaging.** { *; }
-keep class com.google.firebase.iid.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Dart's dart:io WebSocket & HttpClient use BoringSSL inside the Flutter engine,
# while plugins/OkHttp may reference Conscrypt/SLF4J optionally.
-dontwarn org.slf4j.impl.StaticLoggerBinder
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

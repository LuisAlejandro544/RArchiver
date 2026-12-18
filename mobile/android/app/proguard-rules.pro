# Protección de símbolos nativos JNI y flutter_rust_bridge en compilaciones release.
-keep class com.rarchiver.app.** { *; }
-keep class io.flutter.** { *; }
-keepattributes Signature,RuntimeVisibleAnnotations,*Annotation*

# Règles de conservation, utiles si l'optimisation R8 est réactivée un jour.
# ML Kit (détection de visage) et Google Play Services
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_face.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_face_bundled.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_face_detection.** { *; }
-dontwarn com.google.mlkit.**
# Reconnaissance vocale
-keep class com.csdcorp.speech_to_text.** { *; }
# Caméra
-keep class io.flutter.plugins.camera.** { *; }
-keep class io.flutter.plugins.camerax.** { *; }
-keep class androidx.camera.** { *; }

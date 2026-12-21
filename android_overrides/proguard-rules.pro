# flutter_local_notifications بيحفظ الإشعارات المتجدولة بـ Gson.
# من غير القواعد دي، نسخة الـ release بتشيل معلومات الأنواع والجدولة بتفشل في صمت.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.google.gson.** { *; }
-dontwarn com.google.gson.**

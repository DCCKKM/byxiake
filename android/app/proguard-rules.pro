# 安卓侠客 混淆规则（当前 release 默认不开启混淆，保留以备启用）

-keep class com.byxiake.clone.** { *; }
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**

# 分身引擎依赖的反射调用不可被裁剪
-keep class com.byxiake.clone.engine.** { *; }
-keepclassmembers class android.app.Activity {
    *** attach(...);
}
-keep class dalvik.system.** { *; }
-keep class android.app.ActivityThread { *; }

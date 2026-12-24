package com.byxiake.clone.engine;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.os.IBinder;

/**
 * 影子 Instrumentation。
 *
 * 插件 Activity 的 mInstrumentation 会被替换成本类，
 * 它产生的所有 startActivity 都会被重写成宿主桩 Activity，
 * 从而保证"插件 → 插件"的内部跳转也能正常工作。
 *
 * 注意：execStartActivity 在 SDK 中是 @hide 方法，
 * 这里用 Java 实现（不加 @Override）以兼容各版本编译；
 * 运行时按方法签名分派，可以被正确回调。
 */
@SuppressWarnings("unused")
public class ShadowInstrumentation extends Instrumentation {

    private final ShadowContext shadowContext;

    public ShadowInstrumentation(Context context) {
        this.shadowContext = (ShadowContext) context;
    }

    public ActivityResult execStartActivity(
            Context who,
            IBinder contextThread,
            IBinder token,
            Activity target,
            Intent intent,
            int requestCode,
            Bundle options) {

        return execStartActivity(who, contextThread, token, target, intent, requestCode, options, null);
    }

    public ActivityResult execStartActivity(
            Context who,
            IBinder contextThread,
            IBinder token,
            Activity target,
            Intent intent,
            int requestCode,
            Bundle options,
            ActivityManager.UserHandle userHandle) {

        try {
            HookManager.INSTANCE.startFromPlugin(shadowContext, intent);
        } catch (Throwable ignored) {
            // 重写失败时不阻断插件自身逻辑
        }
        return null;
    }
}

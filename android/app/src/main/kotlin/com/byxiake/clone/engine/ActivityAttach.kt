package com.byxiake.clone.engine

import android.app.Activity
import android.app.Application
import android.app.Instrumentation
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.IBinder
import java.lang.reflect.Field

/**
 * 通过反射调用 Activity#attach 把插件 Activity 挂到宿主的运行环境上。
 *
 * attach 的参数在不同 Android 版本之间有增减，
 * 这里按参数类型动态装配参数，因此 5.0 ~ 16 都能适配。
 */
object ActivityAttach {

    private const val ACTIVITY_THREAD_CLASS = "android.app.ActivityThread"

    fun attach(
        activity: Activity,
        host: Activity,
        context: Context,
        intent: Intent,
        application: Application,
        themeRes: Int
    ): Boolean {
        HiddenApi.bypass()

        val methods = Activity::class.java.declaredMethods.filter {
            it.name == "attach" && it.parameterTypes.size >= 11
        }
        if (methods.isEmpty()) {
            EngineLog.log("Attach", "没有找到 Activity.attach 方法")
            return false
        }

        for (m in methods) {
            m.isAccessible = true
            val args = buildArgs(m.parameterTypes, host, context, intent, application)
            try {
                m.invoke(activity, *args)
                applyResources(activity, context, themeRes)
                EngineLog.log("Attach", "attach 成功，参数数=${m.parameterTypes.size}")
                return true
            } catch (t: Throwable) {
                val cause = (t as? java.lang.reflect.InvocationTargetException)?.targetException ?: t
                EngineLog.log(
                    "Attach",
                    "attach 失败(参数数=${m.parameterTypes.size}): ${cause.javaClass.name}: ${cause.message}"
                )
            }
        }
        return false
    }

    private fun buildArgs(
        types: Array<Class<*>>,
        host: Activity,
        context: Context,
        intent: Intent,
        application: Application
    ): Array<Any?> {
        var binderIndex = 0
        return Array(types.size) { i ->
            val t = types[i]
            when {
                t == Context::class.java -> context
                t.name == ACTIVITY_THREAD_CLASS -> readField(host, "mThread")
                t == Instrumentation::class.java -> ShadowInstrumentation(context)
                t == IBinder::class.java -> {
                    binderIndex++
                    if (binderIndex == 1) readField(host, "mToken") else null
                }
                t == Int::class.javaPrimitiveType || t == Integer::class.java -> 0
                t == Boolean::class.javaPrimitiveType || t == java.lang.Boolean::class.java -> false
                t == Application::class.java -> application
                t == Intent::class.java -> intent
                t == ActivityInfo::class.java -> activityInfo(context, intent)
                t == CharSequence::class.java -> intent.component?.className ?: ""
                t == String::class.java -> ""
                t == Configuration::class.java -> host.resources.configuration
                t == Activity::class.java -> null
                else -> null
            }
        }
    }

    private fun activityInfo(context: Context, intent: Intent): ActivityInfo {
        return ActivityInfo().apply {
            packageName = context.packageName
            name = intent.component?.className ?: ""
            applicationInfo = context.applicationInfo
            exported = true
            enabled = true
        }
    }

    /** 用插件资源替换 Activity 自身的资源与主题（带多级兜底，任何一步失败都不中断） */
    private fun applyResources(activity: Activity, context: Context, themeRes: Int) {
        try {
            val res = context.resources
            val field = findField(Activity::class.java, "mResources")
            if (field != null) {
                field.set(activity, res)
                EngineLog.log("Attach", "mResources 替换成功")
            } else {
                EngineLog.log("Attach", "未找到 Activity.mResources 字段")
            }
            findField(Activity::class.java, "mTheme")?.set(activity, null)
        } catch (t: Throwable) {
            EngineLog.log("Attach", "替换资源失败: ${t.javaClass.simpleName}: ${t.message}")
        }

        val candidates = intArrayOf(
            themeRes,
            android.R.style.Theme_DeviceDefault,
            android.R.style.Theme_DeviceDefault_Light_NoActionBar
        )
        for (id in candidates) {
            if (id == 0) continue
            try {
                activity.setTheme(id)
                EngineLog.log("Attach", "应用主题 0x${Integer.toHexString(id)} 成功")
                return
            } catch (t: Throwable) {
                EngineLog.log(
                    "Attach",
                    "应用主题 0x${Integer.toHexString(id)} 失败: ${t.javaClass.simpleName}: ${t.message}"
                )
            }
        }
    }

    private fun readField(target: Any, name: String): Any? {
        return try {
            findField(target.javaClass, name)?.get(target)
        } catch (t: Throwable) {
            null
        }
    }

    private fun findField(cls: Class<*>, name: String): Field? {
        var c: Class<*>? = cls
        while (c != null && c != Any::class.java) {
            try {
                val f = c.getDeclaredField(name)
                f.isAccessible = true
                return f
            } catch (t: Throwable) {
                c = c.superclass
            }
        }
        return null
    }
}

package com.byxiake.clone.engine

import android.app.Application
import android.content.Context
import java.lang.reflect.Method

/**
 * 影子 Application：为每个分身创建一份独立的 Application 实例，
 * 避免插件代码里 (MyApp) getApplication() 强转失败导致启动崩溃。
 */
object ShadowApp {

    private val cache = HashMap<String, Application>()

    @Synchronized
    fun ensure(ctx: ShadowContext): Application {
        val key = ctx.instance.id
        cache[key]?.let { return it }

        val clsName = ctx.plugin.applicationClass.ifEmpty { "android.app.Application" }
        var app: Application? = null

        if (clsName != "android.app.Application") {
            try {
                val cls = Class.forName(clsName, true, ctx.classLoader)
                if (Application::class.java.isAssignableFrom(cls)) {
                    val ctor = cls.getDeclaredConstructor()
                    ctor.isAccessible = true
                    app = ctor.newInstance() as Application
                    EngineLog.log("ShadowApp", "已创建插件 Application: $clsName")
                }
            } catch (t: Throwable) {
                EngineLog.log(
                    "ShadowApp",
                    "创建插件 Application 失败($clsName): ${t.javaClass.simpleName}: ${t.message}"
                )
                EngineLog.logThrowable("ShadowApp", t)
            }
        }

        if (app == null) {
            app = Application()
            EngineLog.log("ShadowApp", "使用通用 Application")
        }

        try {
            val m: Method? = findMethod(
                Application::class.java,
                "attachBaseContext",
                Context::class.java
            )
            if (m != null) {
                m.isAccessible = true
                m.invoke(app, ctx)
            } else {
                EngineLog.log("ShadowApp", "未找到 attachBaseContext")
            }
        } catch (t: Throwable) {
            EngineLog.log("ShadowApp", "attachBaseContext 失败: ${t.javaClass.simpleName}: ${t.message}")
            EngineLog.logThrowable("ShadowApp", t)
        }

        try {
            app.onCreate()
        } catch (t: Throwable) {
            EngineLog.log("ShadowApp", "Application.onCreate 抛异常: ${t.javaClass.simpleName}: ${t.message}")
            EngineLog.logThrowable("ShadowApp", t)
        }

        cache[key] = app
        return app
    }

    @Synchronized
    fun drop(instanceId: String) {
        cache.remove(instanceId)
    }

    private fun findMethod(cls: Class<*>, name: String, vararg types: Class<*>): Method? {
        var c: Class<*>? = cls
        while (c != null && c != Any::class.java) {
            try {
                return c.getDeclaredMethod(name, *types)
            } catch (t: Throwable) {
                c = c.superclass
            }
        }
        return null
    }
}

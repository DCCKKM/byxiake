package com.byxiake.clone.engine

import android.app.Activity
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Toast

import com.byxiake.clone.plugin.PluginManager
import com.byxiake.clone.plugin.PluginParser

import java.lang.reflect.Method

/**
 * 桩 Activity：宿主里真正被系统启动的组件。
 *
 * 它从 Intent 中取出真正的目标与分身 ID，
 * 在沙箱环境里创建插件 Activity，并把后者的视图接管过来显示，
 * 同时把生命周期回调转发给插件 Activity。
 *
 * 任何一步失败都会写日志（设置 → 引擎日志可查看）并弹出 Toast 说明原因。
 */
open class BaseStubActivity : Activity() {

    private var pluginActivity: Activity? = null
    private var shadow: ShadowContext? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)

        val launchIntent = intent
        @Suppress("DEPRECATION")
        val target: Intent? = launchIntent?.getParcelableExtra(HookManager.EXTRA_TARGET)
        val instanceId = launchIntent?.getStringExtra(HookManager.EXTRA_INSTANCE)
        if (target == null || instanceId == null) {
            fail("缺少目标 Intent / 分身 ID")
            return
        }

        EngineLog.log("Stub", "开始启动 instance=$instanceId target=${target.component}")

        val instance = PluginManager.findInstance(instanceId)
        val plugin = instance?.let { PluginManager.findPlugin(it.packageName) }
        if (instance == null || plugin == null) {
            fail("找不到分身或插件记录")
            return
        }

        val ctx = ShadowContext(this, plugin, instance)
        shadow = ctx

        val className = target.component?.className?.takeIf { it.isNotEmpty() }
            ?: PluginParser.normalizeComponent(plugin.packageName, plugin.launchActivity)

        // 1) 先创建插件自己的 Application（加固包会在 Application 里解壳）
        val app = try {
            ShadowApp.ensure(ctx)
        } catch (t: Throwable) {
            EngineLog.log("Stub", "ShadowApp 异常: ${t.javaClass.simpleName}: ${t.message}")
            application
        }

        // 1.5) 加固壳解壳后可能在沙箱里生成新的 dex，扫描并挂进类加载器
        try {
            val cl = ctx.classLoader
            if (cl is PluginClassLoader) {
                cl.scanSandbox(PluginManager.sandboxDir(instance))
            }
        } catch (t: Throwable) {
            EngineLog.log("Stub", "扫描解壳 dex 失败: ${t.javaClass.simpleName}: ${t.message}")
        }

        // 2) 创建插件 Activity（依次尝试多个类加载器）
        val act = instantiate(className, ctx, app)
        if (act == null) {
            fail("无法创建插件 Activity：$className\n$instantiateError")
            return
        }
        pluginActivity = act

        // 3) 反射 attach（带上插件自己的主题，AppCompat 系 Activity 必须）
        val themeRes = PluginTheme.themeRes(plugin)
        if (!ActivityAttach.attach(act, this, ctx, target, app, themeRes)) {
            fail("Activity.attach 失败（隐藏 API 受限或版本不兼容）")
            return
        }

        // 3) onCreate
        if (!life(act, "onCreate", Bundle::class.java to savedInstanceState)) {
            fail("插件 Activity.onCreate 抛异常，详见引擎日志")
            return
        }

        adoptContentView(act)
        EngineLog.log("Stub", "启动成功：${plugin.label} → $className")
    }

    /** 把插件 Activity 的视图接管到当前窗口 */
    private fun adoptContentView(act: Activity) {
        try {
            val decor = act.window?.decorView ?: return
            val parent = decor.parent as? ViewGroup
            parent?.removeView(decor)
            setContentView(decor)
        } catch (t: Throwable) {
            EngineLog.log("Stub", "接管视图失败: ${t.javaClass.simpleName}: ${t.message}")
        }
    }

    private fun fail(reason: String) {
        EngineLog.log("Stub", "启动失败: $reason")
        CloneEngine.setError(reason)
        try {
            Toast.makeText(applicationContext, "分身启动失败：$reason", Toast.LENGTH_LONG).show()
        } catch (t: Throwable) {
        }
        finish()
    }

    private var instantiateError: String = ""

    /**
     * 创建插件 Activity。
     * 依次尝试：影子类加载器 → 插件 Application 的类加载器 → 线程上下文类加载器，
     * 这样加固壳（乐固/梆梆/360 等）在 Application 里换过类加载器时也有机会成功。
     */
    private fun instantiate(className: String, ctx: ShadowContext, app: android.app.Application): Activity? {
        instantiateError = ""

        val loaders = ArrayList<ClassLoader>()
        try {
            loaders.add(ctx.classLoader)
        } catch (t: Throwable) {
            EngineLog.log("Stub", "获取影子类加载器失败: ${t.javaClass.simpleName}: ${t.message}")
        }
        try {
            app.javaClass.classLoader?.let { loaders.add(it) }
        } catch (t: Throwable) {
        }
        try {
            Thread.currentThread().contextClassLoader?.let { loaders.add(it) }
        } catch (t: Throwable) {
        }

        var cls: Class<*>? = null
        val errors = ArrayList<String>()

        for (cl in loaders) {
            try {
                val c = Class.forName(className, false, cl)
                cls = c
                EngineLog.log("Stub", "类加载成功 via ${cl.javaClass.simpleName}")
                break
            } catch (t: Throwable) {
                errors.add("${cl.javaClass.simpleName}: ${t.javaClass.simpleName}: ${t.message}")
            }
        }

        if (cls == null) {
            instantiateError = errors.joinToString("; ")
            EngineLog.log("Stub", "类加载全部失败 → $instantiateError")
            return null
        }

        if (!Activity::class.java.isAssignableFrom(cls)) {
            instantiateError = "目标类不是 Activity"
            EngineLog.log("Stub", instantiateError)
            return null
        }

        try {
            val ctor = cls.getDeclaredConstructor()
            ctor.isAccessible = true
            return ctor.newInstance() as Activity
        } catch (t: Throwable) {
            val cause = (t as? java.lang.reflect.InvocationTargetException)?.targetException ?: t
            instantiateError = "${cause.javaClass.simpleName}: ${cause.message}"
            EngineLog.log("Stub", "newInstance 失败 → $instantiateError")
            EngineLog.logThrowable("Stub", cause)
        }

        try {
            @Suppress("DEPRECATION")
            val inst = cls.newInstance()
            return inst as Activity
        } catch (t: Throwable) {
            EngineLog.log("Stub", "兜底 newInstance() 失败: ${t.javaClass.simpleName}: ${t.message}")
        }
        return null
    }

    // ------------------------------------------------------------ 生命周期转发

    /** 反射调用插件 Activity 的 protected 生命周期方法 */
    private fun life(act: Activity, name: String, vararg spec: Pair<Class<*>, Any?>): Boolean {
        return try {
            val types = Array<Class<*>>(spec.size) { spec[it].first }
            val m = findMethod(act.javaClass, name, types)
            if (m == null) {
                EngineLog.log("Stub", "未找到方法 $name")
                return false
            }
            m.isAccessible = true
            val args = Array<Any?>(spec.size) { spec[it].second }
            m.invoke(act, *args)
            true
        } catch (t: Throwable) {
            val cause = (t as? java.lang.reflect.InvocationTargetException)?.targetException ?: t
            EngineLog.log(
                "Stub",
                "$name 抛异常: ${cause.javaClass.name}: ${cause.message}"
            )
            EngineLog.logThrowable("Stub", cause)
            false
        }
    }

    private fun findMethod(cls: Class<*>, name: String, types: Array<Class<*>>): Method? {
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

    override fun onStart() {
        super.onStart()
        pluginActivity?.let { life(it, "onStart") }
    }

    override fun onRestart() {
        super.onRestart()
        pluginActivity?.let { life(it, "onRestart") }
    }

    override fun onResume() {
        super.onResume()
        pluginActivity?.let { life(it, "onResume") }
    }

    override fun onPause() {
        pluginActivity?.let { life(it, "onPause") }
        super.onPause()
    }

    override fun onStop() {
        pluginActivity?.let { life(it, "onStop") }
        super.onStop()
    }

    override fun onDestroy() {
        pluginActivity?.let { life(it, "onDestroy") }
        pluginActivity = null
        super.onDestroy()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        pluginActivity?.let { life(it, "onSaveInstanceState", Bundle::class.java to outState) }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        pluginActivity?.let {
            life(
                it,
                "onActivityResult",
                Int::class.javaPrimitiveType!! to requestCode,
                Int::class.javaPrimitiveType!! to resultCode,
                Intent::class.java to data
            )
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        try {
            pluginActivity?.onRequestPermissionsResult(requestCode, permissions, grantResults)
        } catch (t: Throwable) {
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        try {
            pluginActivity?.onConfigurationChanged(newConfig)
        } catch (t: Throwable) {
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        try {
            pluginActivity?.onWindowFocusChanged(hasFocus)
        } catch (t: Throwable) {
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        val act = pluginActivity
        if (act == null) {
            @Suppress("DEPRECATION")
            super.onBackPressed()
            return
        }
        try {
            @Suppress("DEPRECATION")
            act.onBackPressed()
            if (act.isFinishing) finish()
        } catch (t: Throwable) {
            @Suppress("DEPRECATION")
            super.onBackPressed()
        }
    }
}

/** 10 个桩，用于承载插件里的各个 Activity */
class StubActivity0 : BaseStubActivity()
class StubActivity1 : BaseStubActivity()
class StubActivity2 : BaseStubActivity()
class StubActivity3 : BaseStubActivity()
class StubActivity4 : BaseStubActivity()
class StubActivity5 : BaseStubActivity()
class StubActivity6 : BaseStubActivity()
class StubActivity7 : BaseStubActivity()
class StubActivity8 : BaseStubActivity()
class StubActivity9 : BaseStubActivity()

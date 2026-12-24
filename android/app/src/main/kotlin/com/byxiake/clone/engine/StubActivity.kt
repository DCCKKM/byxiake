package com.byxiake.clone.engine

import android.app.Activity
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.view.ViewGroup
import android.view.WindowManager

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
 * 注意：Activity 的 onCreate/onResume 等是 protected 方法，
 * 不能直接在另一个实例上调用，因此这里通过反射转发。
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
            finish()
            return
        }

        val instance = PluginManager.findInstance(instanceId)
        val plugin = instance?.let { PluginManager.findPlugin(it.packageName) }
        if (instance == null || plugin == null) {
            finish()
            return
        }

        val ctx = ShadowContext(this, plugin, instance)
        shadow = ctx

        val className = target.component?.className?.takeIf { it.isNotEmpty() }
            ?: PluginParser.normalizeComponent(plugin.packageName, plugin.launchActivity)

        val act = instantiate(className, ctx)
        if (act == null) {
            finish()
            return
        }
        pluginActivity = act

        if (!ActivityAttach.attach(act, this, ctx, target)) {
            finish()
            return
        }

        if (!life(act, "onCreate", Bundle::class.java to savedInstanceState)) {
            finish()
            return
        }

        adoptContentView(act)
    }

    /** 把插件 Activity 的视图接管到当前窗口 */
    private fun adoptContentView(act: Activity) {
        try {
            val decor = act.window?.decorView ?: return
            val parent = decor.parent as? ViewGroup
            parent?.removeView(decor)
            setContentView(decor)
        } catch (t: Throwable) {
            // 接管失败时保持空内容，不崩溃
        }
    }

    private fun instantiate(className: String, ctx: ShadowContext): Activity? {
        return try {
            val cls = Class.forName(className, true, ctx.classLoader)
            if (!Activity::class.java.isAssignableFrom(cls)) return null
            val ctor = cls.getDeclaredConstructor()
            ctor.isAccessible = true
            ctor.newInstance() as Activity
        } catch (t: Throwable) {
            null
        }
    }

    // ------------------------------------------------------------ 生命周期转发

    /** 反射调用插件 Activity 的 protected 生命周期方法 */
    private fun life(act: Activity, name: String, vararg spec: Pair<Class<*>, Any?>): Boolean {
        return try {
            val types = Array<Class<*>>(spec.size) { spec[it].first }
            val m = findMethod(act.javaClass, name, types) ?: return false
            m.isAccessible = true
            val args = Array<Any?>(spec.size) { spec[it].second }
            m.invoke(act, *args)
            true
        } catch (t: Throwable) {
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

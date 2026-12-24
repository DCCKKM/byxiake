package com.byxiake.clone.engine

import android.content.ComponentName
import android.content.Context
import android.content.Intent

import com.byxiake.clone.plugin.CloneInstance
import com.byxiake.clone.plugin.PluginInfo

import java.util.concurrent.atomic.AtomicInteger

/**
 * 意图重写与桩 Activity 管理。
 *
 * 插件内部的每一次 startActivity 都会被重写成宿主里声明的桩 Activity，
 * 真正的目标 Intent 通过 extra 传给桩，由桩再去创建插件 Activity。
 */
object HookManager {

    const val EXTRA_TARGET = "byxiake.intent.TARGET"
    const val EXTRA_INSTANCE = "byxiake.intent.INSTANCE"
    const val STUB_COUNT = 10

    private val counter = AtomicInteger(0)

    val stubClasses: List<String> = listOf(
        StubActivity0::class.java.name,
        StubActivity1::class.java.name,
        StubActivity2::class.java.name,
        StubActivity3::class.java.name,
        StubActivity4::class.java.name,
        StubActivity5::class.java.name,
        StubActivity6::class.java.name,
        StubActivity7::class.java.name,
        StubActivity8::class.java.name,
        StubActivity9::class.java.name
    )

    fun isStub(className: String?): Boolean = className != null && className in stubClasses

    fun nextStub(): String = stubClasses[(counter.getAndIncrement() and 0x7FFFFFFF) % stubClasses.size]

    fun hooks(): List<String> = listOf(
        "ShadowContext",
        "ShadowInstrumentation",
        "PluginClassLoader",
        "AxmlParser",
        "StubActivity×$STUB_COUNT"
    )

    /**
     * 把"发给插件"的 Intent 改写成"发给宿主桩 Activity"的 Intent。
     * 若 Intent 已经指向宿主自身（例如桩 Activity），返回 null 表示无需重写。
     */
    fun rewriteForStub(
        context: Context,
        plugin: PluginInfo,
        instance: CloneInstance,
        intent: Intent?
    ): Intent? {
        if (intent == null) return null
        val target = Intent(intent)

        val comp = target.component
        if (comp != null && comp.packageName == context.packageName) {
            // 已经是宿主组件（含桩 Activity），交给系统自行处理
            return null
        }

        val rawClass = comp?.className
        val className = when {
            rawClass.isNullOrEmpty() -> plugin.launchActivity
            comp?.packageName == plugin.packageName -> rawClass
            else -> plugin.launchActivity
        }
        if (className.isEmpty()) return null

        target.component = ComponentName(plugin.packageName, className)
        target.setPackage(plugin.packageName)

        val stub = Intent()
        stub.setClassName(context.packageName, nextStub())
        stub.putExtra(EXTRA_TARGET, target)
        stub.putExtra(EXTRA_INSTANCE, instance.id)
        return stub
    }

    /**
     * 供 ShadowInstrumentation 使用：插件内部跳转时由这里完成真正的启动。
     * 用宿主的 base context 启动，避免再次回到影子 Instrumentation 造成递归。
     */
    fun startFromPlugin(shadow: ShadowContext, intent: Intent?) {
        if (intent == null) return
        val rewritten = rewriteForStub(shadow.baseContext, shadow.plugin, shadow.instance, intent)
        val toStart = rewritten ?: intent
        try {
            shadow.baseContext.startActivity(toStart)
        } catch (t: Throwable) {
            try {
                shadow.startActivity(toStart)
            } catch (t2: Throwable) {
                // 无法启动时静默忽略
            }
        }
    }
}

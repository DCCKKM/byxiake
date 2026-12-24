package com.byxiake.clone.engine

import android.app.Activity
import android.content.Context
import android.content.Intent

import com.byxiake.clone.plugin.CloneInstance
import com.byxiake.clone.plugin.PluginInfo
import com.byxiake.clone.plugin.PluginManager
import com.byxiake.clone.util.DeviceUtil

/**
 * 分身引擎入口。
 *
 * 与 VirtualApp 等重型虚拟化框架相比，本引擎不依赖任何隐藏 API 的
 * 强制挂钩（不使用 ActivityThread.mH 之类的内部结构），
 * 采用"影子上下文 + 影子 Instrumentation + 桩 Activity"的组合，
 * 因此可以从 Android 5.0 一直支持到最新版本。
 */
object CloneEngine {

    @Volatile
    private var initialized = false

    /** 最近一次启动失败的原因（空串 = 没有失败），供 Flutter 侧弹窗展示 */
    @Volatile
    var lastError: String = ""
        private set

    fun setError(msg: String) {
        lastError = msg
    }

    fun clearError() {
        lastError = ""
    }

    fun init(context: Context) {
        if (initialized) return
        initialized = true
        EngineLog.init(context)
        PluginManager.init(context)
        HiddenApi.bypass()
        EngineLog.log("Engine", "引擎初始化完成 sdk=${DeviceUtil.sdkInt()}")
    }

    fun hooks(): List<String> = HookManager.hooks()

    fun status(): Map<String, Any> = mapOf(
        "ready" to true,
        "message" to "分身引擎已就绪",
        "hooks" to hooks()
    )

    /** 架构兼容性检查：32/64 位 */
    fun abiProblem(plugin: PluginInfo): String? {
        if (plugin.abis.isEmpty()) return null // 纯 Java 应用，无架构限制
        val deviceAbis = DeviceUtil.supportedAbis()
        val usable = plugin.abis.filter { it in deviceAbis }
        if (usable.isEmpty()) {
            return "该应用仅支持 ${plugin.abis.joinToString("/")}，当前设备没有对应架构的运行环境"
        }
        val processAbis = DeviceUtil.processAbis()
        if (usable.none { it in processAbis }) {
            return "该应用架构为 ${plugin.abis.joinToString("/")}，与当前进程（${DeviceUtil.hostAbi()}）不匹配"
        }
        return null
    }

    /** 启动一个分身实例，返回 null 表示成功 */
    fun launch(host: Activity, instance: CloneInstance): String? {
        clearError()
        val plugin = PluginManager.findPlugin(instance.packageName)
            ?: return "该应用尚未导入分身引擎"

        if (plugin.launchActivity.isEmpty()) {
            return "未能解析到该应用的启动组件，请换一个 APK 重试"
        }

        val loadErr = PluginManager.loadErrorOf(plugin.packageName)
        if (loadErr.isNotEmpty()) {
            // 预检失败不再拦死：加固壳会在插件 Application.onCreate 里解壳，
            // 解壳后可能出现新的 dex，因此仍然让它尝试启动。
            EngineLog.log("Engine", "预检提示（不阻止启动）: $loadErr")
        }

        abiProblem(plugin)?.let { return it }

        PluginManager.prepareSandbox(instance)
        try {
            PluginManager.ensureExtracted(plugin)
        } catch (t: Throwable) {
            // 无 native 库的应用忽略
        }

        val target = Intent().setClassName(plugin.packageName, plugin.launchActivity)
        val stub = Intent()
        stub.setClassName(host.packageName, HookManager.nextStub())
        stub.putExtra(HookManager.EXTRA_TARGET, target)
        stub.putExtra(HookManager.EXTRA_INSTANCE, instance.id)

        EngineLog.log(
            "Engine",
            "launch instance=${instance.id} pkg=${plugin.packageName} act=${plugin.launchActivity} " +
                "abi=${plugin.abis} app=${plugin.applicationClass}"
        )

        return try {
            host.startActivity(stub)
            null
        } catch (t: Throwable) {
            val msg = "启动失败：${t.message ?: t.javaClass.simpleName}"
            EngineLog.log("Engine", msg)
            msg
        }
    }
}

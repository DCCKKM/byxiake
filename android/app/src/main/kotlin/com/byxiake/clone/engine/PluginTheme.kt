package com.byxiake.clone.engine

import com.byxiake.clone.plugin.PluginInfo

import java.util.HashMap

/**
 * 从插件 APK 的 AndroidManifest 里取主题资源 id。
 *
 * AppCompat 系 Activity 必须在自己的主题下运行，
 * 否则一进入 onCreate 就会抛
 * "You need to use a Theme.AppCompat theme (or descendant) with this activity"。
 */
object PluginTheme {

    private val cache = HashMap<String, Int>()

    fun themeRes(plugin: PluginInfo): Int {
        cache[plugin.packageName]?.let { return it }
        var theme = 0
        try {
            val r = AxmlParser.parseApk(plugin.apkPath)
            theme = when {
                r == null -> 0
                r.launcherTheme != 0 -> r.launcherTheme
                else -> r.applicationTheme
            }
        } catch (t: Throwable) {
            EngineLog.log("Theme", "解析主题失败: ${t.javaClass.simpleName}: ${t.message}")
        }
        cache[plugin.packageName] = theme
        EngineLog.log("Theme", "${plugin.packageName} theme=0x${Integer.toHexString(theme)}")
        return theme
    }

    fun drop(packageName: String) {
        cache.remove(packageName)
    }
}

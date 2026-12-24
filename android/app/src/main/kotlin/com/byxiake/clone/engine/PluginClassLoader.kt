package com.byxiake.clone.engine

import dalvik.system.DexClassLoader

import com.byxiake.clone.plugin.CloneInstance
import com.byxiake.clone.plugin.PluginInfo
import com.byxiake.clone.plugin.PluginManager

import java.io.File

/**
 * 插件类加载器：负责加载被分身 APK 的 dex 与 native 库。
 *
 * - dex：直接加载插件 APK
 * - .so：从插件目录解压后的 lib/<abi> 中按当前进程 ABI 加载
 *         → 因此 32 位插件在 32 位进程 / 64 位插件在 64 位进程都能正常启动
 */
class PluginClassLoader(
    context: android.content.Context,
    val plugin: PluginInfo,
    val instance: CloneInstance
) : DexClassLoader(
    plugin.apkPath,
    File(PluginManager.sandboxDir(instance), "code_cache").apply { mkdirs() }.absolutePath,
    File(PluginManager.pluginDir(plugin.packageName), "lib").apply { mkdirs() }.absolutePath,
    ShadowContext::class.java.classLoader
) {

    private val libRoot: File = File(PluginManager.pluginDir(plugin.packageName), "lib")

    override fun findLibrary(name: String): String? {
        try {
            val soName = System.mapLibraryName(name)
            val candidates = listOf(
                File(libRoot, soName),
                File(File(libRoot, primaryAbi()), soName)
            )
            for (c in candidates) {
                if (c.exists()) return c.absolutePath
            }
            // 遍历所有已解压的 ABI 目录
            libRoot.listFiles()?.forEach { abiDir ->
                if (abiDir.isDirectory) {
                    val f = File(abiDir, soName)
                    if (f.exists()) return f.absolutePath
                }
            }
        } catch (t: Throwable) {
            // 忽略，继续走系统查找
        }
        return super.findLibrary(name)
    }

    private fun primaryAbi(): String {
        val abis = com.byxiake.clone.util.DeviceUtil.processAbis()
        return abis.firstOrNull() ?: "arm64-v8a"
    }
}

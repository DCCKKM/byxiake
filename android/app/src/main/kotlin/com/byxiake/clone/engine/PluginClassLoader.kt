package com.byxiake.clone.engine

import dalvik.system.DexClassLoader

import com.byxiake.clone.plugin.PluginInfo
import com.byxiake.clone.util.DeviceUtil

import java.io.File

/**
 * 插件类加载器：负责加载被分身 APK 的 dex 与 native 库。
 *
 * 关键点 —— **插件优先**的类加载顺序：
 * 宿主自己的 classpath 里带了 androidx / kotlin 等库，若先走父加载器，
 * 插件的类会拿到宿主版本的同名类，版本不匹配就会抛
 * VerifyError: "... attempts to sub-type erroneous class ..."。
 * 所以这里对非系统类先在本 APK 内查找，找不到才回落给父加载器。
 *
 * native 库同理：从插件目录解压后的 lib/<abi> 里按当前进程 ABI 加载，
 * 因此 32 位插件 / 64 位插件都能对上。
 */
class PluginClassLoader(
    optimizedDir: File,
    val plugin: PluginInfo,
    libDir: File
) : DexClassLoader(
    plugin.apkPath,
    optimizedDir.apply { if (!exists()) mkdirs() }.absolutePath,
    libDir.apply { if (!exists()) mkdirs() }.absolutePath,
    ShadowContext::class.java.classLoader
) {

    private val libRoot: File = libDir

    // ------------------------------------------------------------ 类加载

    @Synchronized
    override fun loadClass(name: String, resolve: Boolean): Class<*> {
        if (isSystemClass(name)) {
            return super.loadClass(name, resolve)
        }

        val loaded = findLoadedClass(name)
        if (loaded != null) {
            if (resolve) resolveClass(loaded)
            return loaded
        }

        // 插件自己的类优先
        try {
            val c = findClass(name)
            if (resolve) resolveClass(c)
            return c
        } catch (t: Throwable) {
            // 插件里没有，交给宿主 / 系统
        }

        return super.loadClass(name, resolve)
    }

    /** 系统类必须由父加载器提供，保证与框架同一份类型 */
    private fun isSystemClass(name: String): Boolean {
        return name.startsWith("java.") ||
            name.startsWith("javax.") ||
            name.startsWith("android.") ||
            name.startsWith("dalvik.") ||
            name.startsWith("sun.") ||
            name.startsWith("org.w3c.") ||
            name.startsWith("org.xml.") ||
            name.startsWith("org.json.") ||
            name.startsWith("com.android.internal.")
    }

    // ------------------------------------------------------------ native 库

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
        val abis = DeviceUtil.processAbis()
        return abis.firstOrNull() ?: "arm64-v8a"
    }
}

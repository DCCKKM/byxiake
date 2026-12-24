package com.byxiake.clone.engine

import dalvik.system.DexClassLoader

import com.byxiake.clone.plugin.PluginInfo
import com.byxiake.clone.util.DeviceUtil

import java.io.File

/**
 * 插件类加载器：负责加载被分身 APK 的 dex 与 native 库。
 *
 * ① **插件优先**：宿主 classpath 里带了 androidx/kotlin 等库，若先走父加载器，
 *    插件的类会拿到宿主版本的同名类，版本不匹配就抛
 *    VerifyError: "attempts to sub-type erroneous class"。
 *    所以非系统类先在本 APK 内查找，找不到才回落父加载器。
 *
 * ② **加固壳解壳支持**：加固包在 Application.onCreate 里把真实 dex 解密出来落到沙箱，
 *    这里提供 scanSandbox()，在跑完插件 Application 之后再扫一遍沙箱，
 *    把新出现的 .dex/.jar 挂成附加 DexClassLoader 参与查找。
 *
 * ③ native 库按当前进程 ABI 从插件目录 lib/<abi> 加载 → 32/64 位都能对上。
 */
class PluginClassLoader(
    private val optimizedDir: File,
    val plugin: PluginInfo,
    private val libDir: File
) : DexClassLoader(
    plugin.apkPath,
    optimizedDir.apply { if (!exists()) mkdirs() }.absolutePath,
    libDir.apply { if (!exists()) mkdirs() }.absolutePath,
    ShadowContext::class.java.classLoader
) {

    private val libRoot: File = libDir
    private val extras = ArrayList<DexClassLoader>()
    private val extraPaths = HashSet<String>()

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

        try {
            val c = findClass(name)
            if (resolve) resolveClass(c)
            return c
        } catch (t: Throwable) {
            // 插件里没有，交给宿主 / 系统
        }

        return super.loadClass(name, resolve)
    }

    override fun findClass(name: String): Class<*> {
        try {
            return super.findClass(name)
        } catch (t: Throwable) {
            // 继续在附加 dex 里找
        }
        for (e in extras) {
            try {
                return e.loadClass(name)
            } catch (t: Throwable) {
                // 换下一个
            }
        }
        throw ClassNotFoundException(name)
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

    // ------------------------------------------------------------ 解壳出来的附加 dex

    @Synchronized
    fun addExtraFile(file: File) {
        try {
            val path = file.absolutePath
            if (path == plugin.apkPath) return
            if (!extraPaths.add(path)) return
            val loader = DexClassLoader(path, optimizedDir.absolutePath, libDir.absolutePath, parent)
            extras.add(loader)
            EngineLog.log("Loader", "附加 dex: ${file.name} (${file.length() / 1024} KB)")
        } catch (t: Throwable) {
            EngineLog.log("Loader", "附加 dex 失败 ${file.name}: ${t.javaClass.simpleName}: ${t.message}")
        }
    }

    /** 扫描沙箱里新出现的 dex/jar（加固壳解壳产物） */
    @Synchronized
    fun scanSandbox(root: File) {
        try {
            root.walkTopDown().maxDepth(4).forEach { f ->
                if (f.isFile) {
                    val n = f.name.lowercase()
                    if ((n.endsWith(".dex") || n.endsWith(".jar")) && f.length() > 1024) {
                        addExtraFile(f)
                    }
                }
            }
        } catch (t: Throwable) {
            EngineLog.log("Loader", "扫描沙箱 dex 失败: ${t.javaClass.simpleName}: ${t.message}")
        }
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
                if (c.exists()) {
                    EngineLog.log("Loader", "findLibrary($name) → ${c.absolutePath}")
                    return c.absolutePath
                }
            }
            libRoot.listFiles()?.forEach { abiDir ->
                if (abiDir.isDirectory) {
                    val f = File(abiDir, soName)
                    if (f.exists()) {
                        EngineLog.log("Loader", "findLibrary($name) → ${f.absolutePath}")
                        return f.absolutePath
                    }
                }
            }
            EngineLog.log("Loader", "findLibrary($name) 未找到 ($soName)，回落系统查找")
        } catch (t: Throwable) {
            EngineLog.log("Loader", "findLibrary($name) 异常: ${t.javaClass.simpleName}: ${t.message}")
        }
        return super.findLibrary(name)
    }

    private fun primaryAbi(): String {
        val abis = DeviceUtil.processAbis()
        return abis.firstOrNull() ?: "arm64-v8a"
    }
}

package com.byxiake.clone.engine

import android.content.Context
import android.content.ContextWrapper
import android.content.SharedPreferences
import android.content.pm.ApplicationInfo
import android.content.res.AssetManager
import android.content.res.Resources
import android.view.LayoutInflater

import com.byxiake.clone.plugin.CloneInstance
import com.byxiake.clone.plugin.PluginInfo
import com.byxiake.clone.plugin.PluginManager

import java.io.File

/**
 * 影子上下文：把插件（被分身应用）的资源、类加载器、数据目录
 * 全部重定向到它自己的沙箱里，从而实现与宿主隔离的多开环境。
 */
class ShadowContext(
    base: Context,
    val plugin: PluginInfo,
    val instance: CloneInstance
) : ContextWrapper(base) {

    val sandboxRoot: File get() = PluginManager.sandboxDir(instance)

    private val classLoaderRef: ClassLoader by lazy {
        PluginClassLoader(
            File(sandboxRoot, "code_cache"),
            plugin,
            File(PluginManager.pluginDir(plugin.packageName), "lib")
        )
    }

    private val assetsRef: AssetManager? by lazy { createPluginAssets() }

    private val resourcesRef: Resources? by lazy {
        val am = assetsRef ?: return@lazy null
        try {
            val baseRes = baseContext.resources
            Resources(am, baseRes.displayMetrics, baseRes.configuration)
        } catch (t: Throwable) {
            null
        }
    }

    private var themeCreated = false
    private var themeRef: Resources.Theme? = null
    private var cachedAppInfo: android.content.pm.ApplicationInfo? = null

    // ------------------------------------------------------------ 插件自身的包信息（加固壳强依赖）

    /**
     * 加固壳几乎都会读 base.getApplicationInfo().sourceDir / dataDir / nativeLibraryDir
     * 来定位自己的 APK 和 .so。默认会拿到宿主的（com.byxiake.clone），
     * 于是壳解壳失败 → UnsatisfiedLinkError / 解密失败。
     */
    override fun getApplicationInfo(): ApplicationInfo {
        cachedAppInfo?.let { return it }
        var tmp: ApplicationInfo? = null
        try {
            tmp = baseContext.packageManager
                .getPackageArchiveInfo(plugin.apkPath, 0)?.applicationInfo
        } catch (t: Throwable) {
            EngineLog.log("ShadowCtx", "取插件 ApplicationInfo 失败: ${t.javaClass.simpleName}: ${t.message}")
        }
        val info: ApplicationInfo = tmp ?: baseContext.applicationInfo
        info.sourceDir = plugin.apkPath
        info.publicSourceDir = plugin.apkPath
        try {
            info.dataDir = sandboxRoot.absolutePath
        } catch (t: Throwable) {
        }
        info.nativeLibraryDir = nativeLibDir().absolutePath
        cachedAppInfo = info
        EngineLog.log(
            "ShadowCtx",
            "ApplicationInfo pkg=${info.packageName} src=${info.sourceDir} lib=${info.nativeLibraryDir}"
        )
        return info
    }

    /** 当前进程 ABI 对应的 native 库目录 */
    private fun nativeLibDir(): File {
        val abis = com.byxiake.clone.util.DeviceUtil.processAbis()
        val abi = abis.firstOrNull() ?: "arm64-v8a"
        val dir = File(File(PluginManager.pluginDir(plugin.packageName), "lib"), abi)
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    override fun getPackageCodePath(): String = plugin.apkPath

    override fun getPackageResourcePath(): String = plugin.apkPath

    override fun getDataDir(): File = sandboxRoot

    override fun getObbDir(): File = sub("obb")


    // ------------------------------------------------------------ 包 / 类加载

    override fun getPackageName(): String = plugin.packageName

    override fun getClassLoader(): ClassLoader = classLoaderRef

    override fun getApplicationContext(): Context = ShadowApp.ensure(this)

    // ------------------------------------------------------------ 资源

    override fun getAssets(): AssetManager = assetsRef ?: super.getAssets()

    override fun getResources(): Resources = resourcesRef ?: super.getResources()

    override fun getTheme(): Resources.Theme {
        if (!themeCreated) {
            val res = resourcesRef ?: super.getResources()
            val t = res.newTheme()
            t.applyStyle(android.R.style.Theme_DeviceDefault, true)
            themeRef = t
            themeCreated = true
        }
        return themeRef ?: super.getTheme()
    }

    fun inflater(): LayoutInflater = LayoutInflater.from(this)

    private fun createPluginAssets(): AssetManager? {
        return try {
            val am = AssetManager::class.java.newInstance()
            val m = AssetManager::class.java.getDeclaredMethod("addAssetPath", String::class.java)
            m.isAccessible = true
            val cookie = m.invoke(am, plugin.apkPath)
            if (cookie == null || cookie == 0) {
                EngineLog.log("Res", "addAssetPath 返回 0，插件资源不可用")
                null
            } else {
                EngineLog.log("Res", "插件资源已加载 cookie=$cookie")
                am
            }
        } catch (t: Throwable) {
            EngineLog.log(
                "Res",
                "创建插件 AssetManager 失败: ${t.javaClass.simpleName}: ${t.message}"
            )
            null
        }
    }

    // ------------------------------------------------------------ 数据目录

    private fun sub(name: String): File {
        val f = File(sandboxRoot, name)
        if (!f.exists()) f.mkdirs()
        return f
    }

    override fun getFilesDir(): File = sub("files")

    override fun getCacheDir(): File = sub("cache")

    override fun getCodeCacheDir(): File = sub("code_cache")

    override fun getNoBackupFilesDir(): File = sub("no_backup")

    override fun getDir(name: String, mode: Int): File = sub("app_$name")

    override fun getDatabasePath(name: String): File {
        val dir = sub("databases")
        val safe = name.replace('/', '_')
        return File(dir, safe)
    }

    override fun getExternalFilesDir(type: String?): File =
        sub(if (type == null) "external" else "external_$type")

    override fun getExternalCacheDir(): File = sub("external_cache")

    /** 每个分身使用独立的 SharedPreferences 文件 */
    override fun getSharedPreferences(name: String, mode: Int): SharedPreferences =
        baseContext.getSharedPreferences("${instance.id}_$name", mode)

    override fun openOrCreateDatabase(name: String, mode: Int, factory: android.database.sqlite.SQLiteDatabase.CursorFactory?): android.database.sqlite.SQLiteDatabase =
        android.database.sqlite.SQLiteDatabase.openOrCreateDatabase(getDatabasePath(name), factory)

    // ------------------------------------------------------------ 启动 Activity

    override fun startActivity(intent: android.content.Intent) {
        startActivity(intent, null)
    }

    override fun startActivity(intent: android.content.Intent, options: android.os.Bundle?) {
        val rewritten = HookManager.rewriteForStub(baseContext, plugin, instance, intent)
        if (rewritten != null) {
            baseContext.startActivity(rewritten, options)
        } else {
            super.startActivity(intent, options)
        }
    }
}

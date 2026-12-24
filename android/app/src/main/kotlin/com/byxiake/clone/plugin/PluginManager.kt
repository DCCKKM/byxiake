package com.byxiake.clone.plugin

import android.content.Context
import android.net.Uri
import com.byxiake.clone.engine.EngineLog
import com.byxiake.clone.util.DeviceUtil
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.util.zip.ZipFile

/**
 * 分身引擎的持久化与插件/实例管理。
 *
 * 目录结构（全部位于应用私有目录，无需任何存储权限）：
 *   files/engine/engine_state.json
 *   files/engine/plugins/<pkg>/base.apk
 *   files/engine/plugins/<pkg>/lib/<abi>/  （解压出来的 .so）
 *   files/engine/icons/<pkg>.png
 *   files/engine/sandbox/<pkg>/<instanceId>/{files,cache,code_cache,databases,shared_prefs}
 */
object PluginManager {

    private lateinit var app: Context
    private var loaded = false

    private val plugins = LinkedHashMap<String, PluginInfo>()
    private val instances = ArrayList<CloneInstance>()

    private val engineRoot: File get() = File(app.filesDir, "engine")
    private val pluginsRoot: File get() = File(engineRoot, "plugins")
    private val iconsRoot: File get() = File(engineRoot, "icons")
    private val sandboxRoot: File get() = File(engineRoot, "sandbox")
    private val stateFile: File get() = File(engineRoot, "engine_state.json")

    // ------------------------------------------------------------ 生命周期

    fun init(context: Context) {
        app = context.applicationContext
        if (loaded) return
        loaded = true
        engineRoot.mkdirs()
        pluginsRoot.mkdirs()
        iconsRoot.mkdirs()
        sandboxRoot.mkdirs()
        load()
    }

    fun isReady(): Boolean = loaded

    // ------------------------------------------------------------ 读写状态

    private fun load() {
        plugins.clear()
        instances.clear()
        try {
            if (!stateFile.exists()) return
            val root = JSONObject(stateFile.readText())
            val pArr = root.optJSONArray("plugins") ?: JSONArray()
            for (i in 0 until pArr.length()) {
                val p = PluginInfo.fromJson(pArr.getJSONObject(i))
                if (p.packageName.isNotEmpty()) plugins[p.packageName] = p
            }
            val iArr = root.optJSONArray("instances") ?: JSONArray()
            for (i in 0 until iArr.length()) {
                val inst = CloneInstance.fromJson(iArr.getJSONObject(i))
                if (inst.id.isNotEmpty()) instances.add(inst)
            }
        } catch (t: Throwable) {
            // 状态文件损坏时以空状态继续，避免崩溃
        }
    }

    @Synchronized
    private fun save() {
        try {
            engineRoot.mkdirs()
            val root = JSONObject()
            val pArr = JSONArray()
            plugins.values.forEach { pArr.put(it.toJson()) }
            root.put("plugins", pArr)
            val iArr = JSONArray()
            instances.forEach { iArr.put(it.toJson()) }
            root.put("instances", iArr)
            stateFile.writeText(root.toString())
        } catch (t: Throwable) {
            // 忽略写入失败
        }
    }

    // ------------------------------------------------------------ 查询

    private val loadErrors = HashMap<String, String>()

    /** 该插件启动组件的加载错误（空串 = 可加载） */
    fun loadErrorOf(packageName: String): String = loadErrors[packageName] ?: ""

    /**
     * 导入后预检：能不能加载启动 Activity。
     * 加固包 / 缺 split 的包在这里就能被发现，UI 会直接标"不兼容"。
     */
    fun precheck(plugin: PluginInfo) {
        if (loadErrors.containsKey(plugin.packageName)) return
        var err = ""
        try {
            val dexDir = File(app.cacheDir, "dexcheck")
            val libDir = File(pluginDir(plugin.packageName), "lib")
            val cl = com.byxiake.clone.engine.PluginClassLoader(dexDir, plugin, libDir)
            if (plugin.launchActivity.isNotEmpty()) {
                val c = Class.forName(plugin.launchActivity, false, cl)
                if (!android.app.Activity::class.java.isAssignableFrom(c)) {
                    err = "启动组件不是 Activity"
                }
            }
        } catch (t: Throwable) {
            err = "${t.javaClass.simpleName}: ${t.message}"
        }
        loadErrors[plugin.packageName] = err
        if (err.isNotEmpty()) {
            com.byxiake.clone.engine.EngineLog.log(
                "Precheck",
                "${plugin.packageName} 无法加载启动组件: $err"
            )
        }
    }

    fun list(): List<PluginInfo> {
        plugins.values.forEach { precheck(it) }
        return plugins.values.toList()
    }

    fun instances(): List<CloneInstance> = instances.toList()

    fun findPlugin(packageName: String): PluginInfo? = plugins[packageName]

    fun findInstance(id: String): CloneInstance? = instances.firstOrNull { it.id == id }

    fun instancesOf(packageName: String): List<CloneInstance> =
        instances.filter { it.packageName == packageName }

    // ------------------------------------------------------------ 安装

    /** 从已落地文件安装插件；同时把它的 .so 按需解压 */
    fun installFromFile(src: File, builtin: Boolean = false, assetName: String = ""): PluginInfo? {
        if (!src.exists() || src.length() <= 0) return null
        val parsed = PluginParser.parse(app, src.absolutePath) ?: return null
        if (parsed.packageName.isEmpty()) return null
        val dest = pluginApkFile(parsed.packageName)
        dest.parentFile?.mkdirs()
        if (src.absolutePath != dest.absolutePath) {
            copyFile(src, dest)
        }
        return register(parsed, dest, builtin, assetName)
    }

    /** 从 assets/builtin/ 下安装（内置 APK） */
    fun installFromAsset(assetPath: String): PluginInfo? {
        return try {
            val tmp = File(app.cacheDir, "builtin_tmp.apk")
            if (tmp.exists()) tmp.delete()
            app.assets.open(assetPath).use { input ->
                FileOutputStream(tmp).use { out -> input.copyTo(out) }
            }
            installFromFile(tmp, builtin = true, assetName = assetPath)
        } catch (t: Throwable) {
            null
        }
    }

    /** 从 uri 安装（文件选择器选择的外部 APK） */
    fun installFromUri(uri: Uri): PluginInfo? {
        return try {
            val tmp = File(app.cacheDir, "picked_tmp.apk")
            if (tmp.exists()) tmp.delete()
            val input: InputStream = app.contentResolver.openInputStream(uri) ?: return null
            input.use { i -> FileOutputStream(tmp).use { o -> i.copyTo(o) } }
            installFromFile(tmp, builtin = false)
        } catch (t: Throwable) {
            null
        }
    }

    /** 从本机已安装应用安装（读取其 base.apk） */
    fun installFromInstalled(packageName: String): PluginInfo? {
        return try {
            val info = app.packageManager.getApplicationInfo(packageName, 0)
            val path = info.sourceDir ?: return null
            val file = File(path)
            if (!file.exists()) return null
            installFromFile(file, builtin = false)
        } catch (t: Throwable) {
            null
        }
    }

    private fun register(
        parsed: PluginParser.Parsed,
        dest: File,
        builtin: Boolean,
        assetName: String
    ): PluginInfo {
        val iconFile = File(iconsRoot, "${parsed.packageName}.png")
        val iconPath = PluginParser.saveIcon(parsed.icon, iconFile)
        val old = plugins[parsed.packageName]
        val plugin = PluginInfo(
            packageName = parsed.packageName,
            label = parsed.label,
            versionName = parsed.versionName,
            versionCode = parsed.versionCode,
            apkPath = dest.absolutePath,
            iconPath = iconPath.ifEmpty { old?.iconPath ?: "" },
            launchActivity = parsed.launchActivity,
            abis = parsed.abis,
            builtin = builtin,
            assetName = assetName,
            sizeBytes = dest.length(),
            applicationClass = parsed.applicationClass
        )
        plugins[parsed.packageName] = plugin
        loadErrors.remove(parsed.packageName)
        save()
        try {
            ensureExtracted(plugin)
        } catch (t: Throwable) {
            // 没有 native 库的应用无需解压
        }
        return plugin
    }

    // ------------------------------------------------------------ 解压 native 库

    /**
     * 把插件 APK 中与当前进程 ABI 匹配的 .so 解压到插件目录，
     * 供 Shadow classloader 的 findLibrary 使用（支持 32/64 位）。
     */
    @Synchronized
    fun ensureExtracted(plugin: PluginInfo): File? {
        val apk = File(plugin.apkPath)
        if (!apk.exists()) return null
        val libDir = File(File(pluginsRoot, plugin.packageName), "lib")
        if (!libDir.exists()) libDir.mkdirs()
        val abis = DeviceUtil.processAbis()
        try {
            var count = 0
            ZipFile(apk).use { zip ->
                val entries = zip.entries()
                while (entries.hasMoreElements()) {
                    val e = entries.nextElement()
                    val name = e.name
                    if (!name.startsWith("lib/") || !name.endsWith(".so")) continue
                    val parts = name.split('/')
                    if (parts.size < 3) continue
                    val abi = parts[1]
                    if (abis.isNotEmpty() && abi !in abis) continue
                    val target = File(libDir, "${parts[1]}/${parts[parts.size - 1]}")
                    if (target.exists() && target.length() == e.size) continue
                    target.parentFile?.mkdirs()
                    zip.getInputStream(e).use { input ->
                        FileOutputStream(target).use { out -> input.copyTo(out) }
                    }
                    count++
                }
            }
            EngineLog.log("PluginMgr", "解压 native 库 ${plugin.packageName}: 本次 $count 个，可用 ABI=$abis")
        } catch (t: Throwable) {
            EngineLog.log("PluginMgr", "解压 native 库失败: ${t.javaClass.simpleName}: ${t.message}")
            return null
        }
        return libDir
    }

    fun pluginDir(packageName: String): File = File(pluginsRoot, packageName)

    fun pluginApkFile(packageName: String): File = File(pluginDir(packageName), "base.apk")

    // ------------------------------------------------------------ 实例管理

    fun addInstance(packageName: String, label: String = ""): CloneInstance? {
        val plugin = plugins[packageName] ?: return null
        val existing = instancesOf(packageName)
        val nextIndex = (existing.maxOfOrNull { it.index } ?: -1) + 1
        var id = makeInstanceId(packageName, nextIndex)
        var guard = 0
        while (instances.any { it.id == id } && guard < 1000) {
            guard++
            id = makeInstanceId(packageName, nextIndex + guard)
        }
        val inst = CloneInstance(
            id = id,
            packageName = plugin.packageName,
            index = nextIndex,
            label = label,
            createdAt = System.currentTimeMillis()
        )
        instances.add(inst)
        prepareSandbox(inst)
        save()
        return inst
    }

    fun removeInstance(id: String): Boolean {
        val inst = findInstance(id) ?: return false
        instances.remove(inst)
        deleteRecursive(sandboxDir(inst))
        save()
        return true
    }

    fun renameInstance(id: String, label: String): Boolean {
        val idx = instances.indexOfFirst { it.id == id }
        if (idx < 0) return false
        val old = instances[idx]
        instances[idx] = old.copy(label = label)
        save()
        return true
    }

    fun clearInstanceData(id: String): Boolean {
        val inst = findInstance(id) ?: return false
        val dir = sandboxDir(inst)
        deleteRecursive(dir)
        prepareSandbox(inst)
        return true
    }

    fun removePlugin(packageName: String): Boolean {
        val plugin = plugins.remove(packageName) ?: return false
        loadErrors.remove(packageName)
        val targets = instances.filter { it.packageName == packageName }
        instances.removeAll(targets.toSet())
        deleteRecursive(pluginDir(packageName))
        deleteRecursive(File(sandboxRoot, packageName))
        if (plugin.iconPath.isNotEmpty()) File(plugin.iconPath).delete()
        save()
        return true
    }

    // ------------------------------------------------------------ 沙箱

    fun sandboxDir(inst: CloneInstance): File =
        File(File(sandboxRoot, inst.packageName), inst.id)

    fun prepareSandbox(inst: CloneInstance): File {
        val root = sandboxDir(inst)
        listOf("files", "cache", "code_cache", "databases", "shared_prefs", "no_backup").forEach {
            File(root, it).mkdirs()
        }
        return root
    }

    private fun makeInstanceId(packageName: String, index: Int): String {
        val h = Integer.toHexString(packageName.hashCode())
        return "u${h}_${index + 1}"
    }

    // ------------------------------------------------------------ 内置 APK 列表

    /**
     * spec 可以是两种形式：
     *   - "builtin/xxx.apk"   → APK 内 assets 里的内置安装包
     *   - "/sdcard/xxx.apk"   → 手机存储里的实体文件（MT 管理器手动放入）
     */
    class BuiltinEntry(
        val spec: String,
        val name: String,
        val size: Long,
        val external: Boolean
    )

    fun listBuiltinAssets(): List<BuiltinEntry> {
        val out = ArrayList<BuiltinEntry>()
        val seen = HashSet<String>()

        // 1) APK 内置 assets
        for (dir in listOf("builtin", "flutter_assets/assets/builtin")) {
            try {
                val names = app.assets.list(dir) ?: continue
                for (n in names) {
                    if (!n.lowercase().endsWith(".apk")) continue
                    val asset = "$dir/$n"
                    val size = assetSize(asset)
                    if (seen.add(n)) out.add(BuiltinEntry(asset, n, size, false))
                }
            } catch (t: Throwable) {
                // assets 目录不存在时忽略
            }
        }

        // 2) 手机存储里的实体 APK（MT 管理器手动放入即可被识别）
        for (dir in scanDirs()) {
            try {
                if (!dir.exists() || !dir.isDirectory) continue
                val files = dir.listFiles() ?: continue
                for (f in files) {
                    if (!f.isFile) continue
                    if (!f.name.lowercase().endsWith(".apk")) continue
                    if (seen.add(f.name)) out.add(BuiltinEntry(f.absolutePath, f.name, f.length(), true))
                }
            } catch (t: Throwable) {
                // 没有存储权限或无该目录时忽略
            }
        }
        return out
    }

    /** 内置 APK 的外部扫描目录 */
    fun scanDirs(): List<File> {
        val out = ArrayList<File>()
        try {
            app.getExternalFilesDir("builtin")?.let { out.add(it) }
        } catch (t: Throwable) {
        }
        try {
            val root = android.os.Environment.getExternalStorageDirectory()
            for (name in listOf("ByXiaKe", "安卓侠客", "分析2")) {
                out.add(File(root, name))
            }
        } catch (t: Throwable) {
        }
        try {
            out.add(File(app.filesDir, "builtin"))
        } catch (t: Throwable) {
        }
        return out
    }

    private fun assetSize(asset: String): Long {
        return try {
            app.assets.openFd(asset).use { it.length }
        } catch (t: Throwable) {
            try {
                var c = 0L
                app.assets.open(asset).use { s ->
                    val buf = ByteArray(8192)
                    while (true) {
                        val r = s.read(buf)
                        if (r < 0) break
                        c += r
                    }
                }
                c
            } catch (t2: Throwable) {
                0L
            }
        }
    }

    /** 按 spec 安装：assets 内置或手机存储文件 */
    fun installFromSpec(spec: String): PluginInfo? {
        return if (spec.startsWith("/")) {
            installFromFile(File(spec), builtin = true)
        } else {
            installFromAsset(spec)
        }
    }

    // ------------------------------------------------------------ 工具

    fun copyFile(src: File, dest: File) {
        dest.parentFile?.mkdirs()
        src.inputStream().use { input ->
            FileOutputStream(dest).use { out -> input.copyTo(out, 128 * 1024) }
        }
    }

    fun deleteRecursive(file: File?) {
        if (file == null || !file.exists()) return
        try {
            if (file.isDirectory) {
                file.listFiles()?.forEach { deleteRecursive(it) }
            }
            file.delete()
        } catch (t: Throwable) {
            // 忽略
        }
    }
}

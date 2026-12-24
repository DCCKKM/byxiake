package com.byxiake.clone.bridge

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.OpenableColumns

import com.byxiake.clone.engine.CloneEngine
import com.byxiake.clone.engine.EngineLog
import com.byxiake.clone.plugin.CloneInstance
import com.byxiake.clone.plugin.PluginInfo
import com.byxiake.clone.plugin.PluginManager
import com.byxiake.clone.plugin.PluginParser
import com.byxiake.clone.profile.ProfileManager
import com.byxiake.clone.util.DeviceUtil

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

import java.io.File
import java.io.FileOutputStream

/**
 * Flutter <-> 原生 的方法通道实现。
 */
class BridgeChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    private var pendingResult: MethodChannel.Result? = null
    private var pendingKind: String? = null

    companion object {
        const val REQ_PICK_APK = 1001
        const val REQ_PICK_IMAGE = 1002
        private const val MAX_ICON_EDGE = 512
    }

    // ------------------------------------------------------------ 分发

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "deviceInfo" -> result.success(deviceInfo())
                "engineStatus" -> result.success(CloneEngine.status())
                "listInstalledApps" -> result.success(mapOf("apps" to installedApps()))
                "listPlugins" -> result.success(mapOf("plugins" to plugins()))
                "listInstances" -> result.success(mapOf("instances" to instances()))
                "listBuiltinApks" -> result.success(mapOf("apks" to builtinApks()))
                "addInstance" -> addInstance(call, result)
                "removeInstance" -> simple(result) {
                    PluginManager.removeInstance(call.argument<String>("id") ?: "")
                }
                "renameInstance" -> simple(result) {
                    PluginManager.renameInstance(
                        call.argument<String>("id") ?: "",
                        call.argument<String>("label") ?: ""
                    )
                }
                "clearInstanceData" -> simple(result) {
                    PluginManager.clearInstanceData(call.argument<String>("id") ?: "")
                }
                "removePlugin" -> simple(result) {
                    PluginManager.removePlugin(call.argument<String>("packageName") ?: "")
                }
                "launchInstance" -> launchInstance(call, result)
                "importBuiltin" -> importBuiltin(call, result)
                "importApkFromUri" -> importApkFromUri(call, result)
                "importApkFromPath" -> importApkFromPath(call, result)
                "importInstalledPkg" -> importInstalledPkg(call, result)
                "engineLog" -> result.success(
                    mapOf(
                        "log" to EngineLog.dump(),
                        "path" to EngineLog.filePath()
                    )
                )
                "lastLaunchError" -> result.success(mapOf("error" to CloneEngine.lastError))
                "clearEngineLog" -> {
                    EngineLog.clear()
                    result.success(mapOf("ok" to true))
                }
                "storageGranted" -> result.success(mapOf("granted" to storageGranted()))
                "requestStorage" -> requestStorage(result)
                "profileState" -> result.success(ProfileManager.state(activity))
                "profileCreate" -> result.success(ProfileManager.createProfile(activity))
                "profileRemove" -> result.success(ProfileManager.removeProfile(activity))
                "profileInstall" -> result.success(
                    ProfileManager.installToProfile(activity, call.argument<String>("packageName") ?: "")
                )
                "profileApps" -> result.success(mapOf("apps" to ProfileManager.profileApps(activity)))
                "profileLaunch" -> result.success(
                    ProfileManager.launchInProfile(activity, call.argument<String>("packageName") ?: "")
                )
                "pickApk" -> pickApk(result)
                "pickImage" -> pickImage(result)
                "saveBrandIcon" -> saveBrandIcon(call, result)
                "setLaunchIcon" -> setLaunchIcon(call, result)
                "launchIcons" -> result.success(mapOf("icons" to launchIconNames()))
                "openExternal" -> openExternal(call, result)
                else -> result.notImplemented()
            }
        } catch (t: Throwable) {
            result.error("ERROR", t.message ?: t.javaClass.simpleName, null)
        }
    }

    private inline fun simple(result: MethodChannel.Result, block: () -> Boolean) {
        val ok = try {
            block()
        } catch (t: Throwable) {
            false
        }
        result.success(mapOf("ok" to ok))
    }

    // ------------------------------------------------------------ 设备信息

    private fun deviceInfo(): Map<String, Any> = mapOf(
        "sdkInt" to DeviceUtil.sdkInt(),
        "brand" to android.os.Build.BRAND,
        "model" to android.os.Build.MODEL,
        "hostAbi" to DeviceUtil.hostAbi(),
        "abis" to DeviceUtil.supportedAbis(),
        "is64BitProcess" to DeviceUtil.is64BitProcess(),
        "support32" to DeviceUtil.support32(),
        "support64" to DeviceUtil.support64()
    )

    // ------------------------------------------------------------ 已安装应用

    private fun installedApps(): List<Map<String, Any>> {
        val pm = activity.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = try {
            pm.queryIntentActivities(intent, 0)
        } catch (t: Throwable) {
            emptyList()
        }

        val iconDir = File(activity.cacheDir, "app_icons").apply { mkdirs() }
        val out = ArrayList<Map<String, Any>>()
        val seen = HashSet<String>()

        for (ri in resolved) {
            try {
                val pkg = ri.activityInfo.packageName
                if (pkg == activity.packageName) continue
                if (!seen.add(pkg)) continue

                val label = ri.loadLabel(pm)?.toString() ?: pkg
                val iconPath = File(iconDir, "$pkg.png").let { f ->
                    if (f.exists() && f.length() > 0) {
                        f.absolutePath
                    } else {
                        PluginParser.saveIcon(ri.loadIcon(pm), f)
                    }
                }

                var versionName = ""
                var versionCode = 0L
                try {
                    val pi = pm.getPackageInfo(pkg, 0)
                    versionName = pi.versionName ?: ""
                    versionCode = if (android.os.Build.VERSION.SDK_INT >= 28) pi.longVersionCode
                    else pi.versionCode.toLong()
                } catch (t: Throwable) {
                }

                out.add(
                    mapOf(
                        "packageName" to pkg,
                        "label" to label,
                        "versionName" to versionName,
                        "versionCode" to versionCode,
                        "iconPath" to iconPath
                    )
                )
            } catch (t: Throwable) {
                // 单个应用读取失败不影响整体
            }
        }
        return out
    }

    // ------------------------------------------------------------ 插件 / 实例

    private fun pluginMap(p: PluginInfo): Map<String, Any> = mapOf(
        "packageName" to p.packageName,
        "label" to p.label,
        "versionName" to p.versionName,
        "versionCode" to p.versionCode,
        "apkPath" to p.apkPath,
        "iconPath" to p.iconPath,
        "launchActivity" to p.launchActivity,
        "abis" to p.abis,
        "builtin" to p.builtin,
        "assetName" to p.assetName,
        "sizeBytes" to p.sizeBytes,
        "loadError" to PluginManager.loadErrorOf(p.packageName)
    )

    private fun plugins(): List<Map<String, Any>> = PluginManager.list().map { pluginMap(it) }

    private fun instances(): List<Map<String, Any>> = PluginManager.instances().map { it.toMap() }

    private fun builtinApks(): List<Map<String, Any>> =
        PluginManager.listBuiltinAssets().map {
            mapOf(
                "asset" to it.spec,
                "name" to it.name,
                "size" to it.size,
                "external" to it.external
            )
        }

    // ------------------------------------------------------------ 实例操作

    private fun addInstance(call: MethodCall, result: MethodChannel.Result) {
        val pkg = call.argument<String>("packageName") ?: ""
        val inst = PluginManager.addInstance(pkg)
        if (inst == null) {
            result.success(mapOf("error" to "未找到该应用的插件，请先导入 APK"))
        } else {
            result.success(mapOf("instance" to inst.toMap()))
        }
    }

    private fun launchInstance(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id") ?: ""
        val inst = PluginManager.findInstance(id)
        if (inst == null) {
            result.success(mapOf("error" to "分身不存在"))
            return
        }
        val err = CloneEngine.launch(activity, inst)
        if (err == null) {
            result.success(mapOf("ok" to true, "message" to "已启动 ${inst.label.ifEmpty { "分身" }}"))
        } else {
            result.success(mapOf("error" to err))
        }
    }

    // ------------------------------------------------------------ 导入

    private fun createInstances(pkg: String, count: Int): List<Map<String, Any>> {
        val list = ArrayList<Map<String, Any>>()
        val n = count.coerceIn(0, 99)
        for (i in 0 until n) {
            val inst: CloneInstance = PluginManager.addInstance(pkg) ?: break
            list.add(inst.toMap())
        }
        return list
    }

    private fun importBuiltin(call: MethodCall, result: MethodChannel.Result) {
        val asset = call.argument<String>("asset") ?: ""
        val count = call.argument<Int>("count") ?: 1
        val plugin = PluginManager.installFromSpec(asset)
        if (plugin == null) {
            result.success(mapOf("error" to "内置安装包解析失败：$asset"))
            return
        }
        val created = createInstances(plugin.packageName, count)
        result.success(
            mapOf(
                "plugin" to pluginMap(plugin),
                "instances" to created,
                "instance" to created.firstOrNull()
            )
        )
    }

    private fun importApkFromUri(call: MethodCall, result: MethodChannel.Result) {
        val uriStr = call.argument<String>("uri") ?: ""
        val count = call.argument<Int>("count") ?: 1
        val plugin = try {
            PluginManager.installFromUri(Uri.parse(uriStr))
        } catch (t: Throwable) {
            null
        }
        if (plugin == null) {
            result.success(mapOf("error" to "APK 导入失败，请确认选择的是完整的安装包"))
            return
        }
        val created = createInstances(plugin.packageName, count)
        result.success(
            mapOf(
                "plugin" to pluginMap(plugin),
                "instances" to created,
                "instance" to created.firstOrNull()
            )
        )
    }

    private fun importApkFromPath(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path") ?: ""
        val count = call.argument<Int>("count") ?: 1
        val file = File(path)
        val plugin = if (file.exists()) PluginManager.installFromFile(file) else null
        if (plugin == null) {
            result.success(mapOf("error" to "APK 导入失败：$path"))
            return
        }
        val created = createInstances(plugin.packageName, count)
        result.success(
            mapOf(
                "plugin" to pluginMap(plugin),
                "instances" to created,
                "instance" to created.firstOrNull()
            )
        )
    }

    private fun importInstalledPkg(call: MethodCall, result: MethodChannel.Result) {
        val pkg = call.argument<String>("packageName") ?: ""
        val count = call.argument<Int>("count") ?: 1
        val plugin = PluginManager.installFromInstalled(pkg)
        if (plugin == null) {
            result.success(mapOf("error" to "无法读取该应用的安装包，请改用「本地 APK」方式导入"))
            return
        }
        val created = createInstances(plugin.packageName, count)
        result.success(
            mapOf(
                "plugin" to pluginMap(plugin),
                "instances" to created,
                "instance" to created.firstOrNull()
            )
        )
    }

    // ------------------------------------------------------------ 文件选择

    private fun pickApk(result: MethodChannel.Result) {
        pendingResult?.success(mapOf("error" to "上一次选择尚未完成"))
        pendingResult = result
        pendingKind = "apk"
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            activity.startActivityForResult(intent, REQ_PICK_APK)
        } catch (t: Throwable) {
            pendingResult = null
            result.success(mapOf("error" to "无法打开文件选择器"))
        }
    }

    private fun pickImage(result: MethodChannel.Result) {
        pendingResult?.success(mapOf("error" to "上一次选择尚未完成"))
        pendingResult = result
        pendingKind = "image"
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            activity.startActivityForResult(intent, REQ_PICK_IMAGE)
        } catch (t: Throwable) {
            pendingResult = null
            result.success(mapOf("error" to "无法打开图片选择器"))
        }
    }

    /** MainActivity 转发 */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_PICK_APK && requestCode != REQ_PICK_IMAGE) return
        val res = pendingResult
        pendingResult = null
        if (res == null) return

        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            res.success(mapOf("error" to "已取消"))
            return
        }

        if (requestCode == REQ_PICK_APK) {
            val name = queryDisplayName(uri) ?: "app.apk"
            res.success(mapOf("uri" to uri.toString(), "name" to name))
        } else {
            val path = copyImageToCache(uri)
            if (path == null) {
                res.success(mapOf("error" to "图片读取失败"))
            } else {
                res.success(mapOf("path" to path))
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            activity.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) cursor.getString(idx) else null
            }
        } catch (t: Throwable) {
            null
        }
    }

    private fun copyImageToCache(uri: Uri): String? {
        return try {
            val dest = File(File(activity.filesDir, "engine"), "brand_icon_src.png")
            dest.parentFile?.mkdirs()
            activity.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(dest).use { out -> input.copyTo(out) }
            }
            dest.absolutePath
        } catch (t: Throwable) {
            null
        }
    }

    // ------------------------------------------------------------ 图标

    private fun saveBrandIcon(call: MethodCall, result: MethodChannel.Result) {
        val src = call.argument<String>("src") ?: ""
        val dest = File(File(activity.filesDir, "engine"), "brand_icon.png")
        try {
            if (src.isEmpty()) {
                if (dest.exists()) dest.delete()
                result.success(mapOf("path" to ""))
                return
            }
            val file = File(src)
            if (!file.exists()) {
                result.success(mapOf("error" to "图片文件不存在"))
                return
            }

            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, opts)
            var sample = 1
            while (opts.outWidth / (sample * 2) >= MAX_ICON_EDGE || opts.outHeight / (sample * 2) >= MAX_ICON_EDGE) {
                sample *= 2
            }
            val bmp = BitmapFactory.decodeFile(file.absolutePath, BitmapFactory.Options().apply {
                inSampleSize = sample
            })
            if (bmp == null) {
                result.success(mapOf("error" to "图片解码失败"))
                return
            }
            dest.parentFile?.mkdirs()
            FileOutputStream(dest).use { out ->
                bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
            }
            result.success(mapOf("path" to dest.absolutePath))
        } catch (t: Throwable) {
            result.success(mapOf("error" to (t.message ?: "保存失败")))
        }
    }

    private fun launchIconNames(): List<String> =
        listOf("图标 1", "图标 2", "图标 3", "图标 4", "图标 5")

    /**
     * 通过 activity-alias 切换桌面图标，无需重装。
     * 索引 0~4 对应 Icon0~Icon4。
     */
    private fun setLaunchIcon(call: MethodCall, result: MethodChannel.Result) {
        val index = call.argument<Int>("index") ?: 0
        val pkg = activity.packageName
        val pm = activity.packageManager
        try {
            for (i in 0..4) {
                val cn = ComponentName(pkg, "$pkg.Icon$i")
                val state = if (i == index) {
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                } else {
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                }
                pm.setComponentEnabledSetting(cn, state, PackageManager.DONT_KILL_APP)
            }
            result.success(mapOf("ok" to true))
        } catch (t: Throwable) {
            result.success(mapOf("error" to (t.message ?: "切换图标失败")))
        }
    }

    // ------------------------------------------------------------ 外部跳转

    private fun openExternal(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url") ?: ""
        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            result.success(mapOf("ok" to true))
        } catch (t: Throwable) {
            result.success(mapOf("error" to "无法打开链接"))
        }
    }

    // ------------------------------------------------------------ 存储权限 / 日志

    private fun storageGranted(): Boolean {
        return try {
            if (android.os.Build.VERSION.SDK_INT >= 30) {
                android.os.Environment.isExternalStorageManager()
            } else if (android.os.Build.VERSION.SDK_INT >= 23) {
                activity.checkSelfPermission(android.Manifest.permission.READ_EXTERNAL_STORAGE) ==
                    PackageManager.PERMISSION_GRANTED
            } else {
                true
            }
        } catch (t: Throwable) {
            false
        }
    }

    private fun requestStorage(result: MethodChannel.Result) {
        try {
            if (android.os.Build.VERSION.SDK_INT >= 30) {
                val i = Intent(android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION)
                i.data = Uri.parse("package:${activity.packageName}")
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                activity.startActivity(i)
            } else {
                activity.requestPermissions(
                    arrayOf(
                        android.Manifest.permission.READ_EXTERNAL_STORAGE,
                        android.Manifest.permission.WRITE_EXTERNAL_STORAGE
                    ),
                    2001
                )
            }
            result.success(mapOf("ok" to true))
        } catch (t: Throwable) {
            result.success(mapOf("error" to (t.message ?: "无法打开授权页面")))
        }
    }
}

package com.byxiake.clone.plugin

import android.content.Context
import android.graphics.Bitmap
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import com.byxiake.clone.engine.AxmlParser
import java.io.File
import java.io.FileOutputStream
import java.util.zip.ZipFile

/**
 * APK 解析：读取包名 / 名称 / 版本 / 图标 / ABI / 启动 Activity。
 */
object PluginParser {

    class Parsed(
        val packageName: String,
        val label: String,
        val versionName: String,
        val versionCode: Long,
        val launchActivity: String,
        val abis: List<String>,
        val icon: Drawable?,
        val applicationClass: String
    )

    fun parse(context: Context, apkPath: String): Parsed? {
        val pm = context.packageManager
        val archive = try {
            pm.getPackageArchiveInfo(apkPath, 0)
        } catch (t: Throwable) {
            null
        } ?: return null

        val appInfo = archive.applicationInfo ?: return null
        appInfo.sourceDir = apkPath
        appInfo.publicSourceDir = apkPath

        val label = try {
            appInfo.loadLabel(pm)?.toString()?.takeIf { it.isNotBlank() }
        } catch (t: Throwable) {
            null
        } ?: archive.packageName ?: "未知应用"

        val icon = try {
            appInfo.loadIcon(pm)
        } catch (t: Throwable) {
            null
        }

        val axml = AxmlParser.parseApk(apkPath)
        val launch = axml?.launcher
            ?: archive.activities?.firstOrNull { it.name != null }?.name
            ?: ""

        return Parsed(
            packageName = archive.packageName ?: "",
            label = label,
            versionName = archive.versionName ?: "",
            versionCode = archive.longVersionCode,
            launchActivity = normalizeComponent(archive.packageName ?: "", launch),
            abis = readAbis(apkPath),
            icon = icon,
            applicationClass = normalizeComponent(archive.packageName ?: "", axml?.applicationClass ?: "")
        )
    }

    /** 读取 APK 内 lib/<abi>/ 目录，得到支持的 ABI 列表 */
    fun readAbis(apkPath: String): List<String> {
        val set = LinkedHashSet<String>()
        try {
            ZipFile(apkPath).use { zip ->
                val entries = zip.entries()
                while (entries.hasMoreElements()) {
                    val name = entries.nextElement().name
                    if (name.startsWith("lib/") && name.endsWith(".so")) {
                        val parts = name.split('/')
                        if (parts.size >= 3) set.add(parts[1])
                    }
                }
            }
        } catch (t: Throwable) {
            // 忽略
        }
        return set.toList()
    }

    /** 把 ".MainActivity" 补全为 "包名.MainActivity" */
    fun normalizeComponent(pkg: String, cls: String): String {
        if (cls.isEmpty()) return ""
        return when {
            cls.startsWith(".") -> pkg + cls
            !cls.contains('.') -> "$pkg.$cls"
            else -> cls
        }
    }

    /** 把图标保存为 PNG 文件，返回路径 */
    fun saveIcon(icon: Drawable?, destFile: File): String {
        if (icon == null) return ""
        return try {
            val bmp: Bitmap = when (icon) {
                is BitmapDrawable -> icon.bitmap
                else -> {
                    val w = if (icon.intrinsicWidth > 0) icon.intrinsicWidth else 144
                    val h = if (icon.intrinsicHeight > 0) icon.intrinsicHeight else 144
                    val b = Bitmap.createBitmap(w.coerceAtLeast(1), h.coerceAtLeast(1), Bitmap.Config.ARGB_8888)
                    val c = android.graphics.Canvas(b)
                    icon.setBounds(0, 0, c.width, c.height)
                    icon.draw(c)
                    b
                }
            }
            destFile.parentFile?.mkdirs()
            FileOutputStream(destFile).use { out ->
                bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
            }
            destFile.absolutePath
        } catch (t: Throwable) {
            ""
        }
    }
}

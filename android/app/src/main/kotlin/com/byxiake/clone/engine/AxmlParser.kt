package com.byxiake.clone.engine

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.ZipFile

/**
 * 轻量二进制 AndroidManifest 解析器。
 *
 * 不依赖任何隐藏 API，Android 5.0 ~ 16 全程可用，
 * 用于从 APK 中提取 package / launcher activity / 全部 Activity。
 */
object AxmlParser {

    private const val CHUNK_STRING_POOL = 0x0001
    private const val CHUNK_START_ELEMENT = 0x0102
    private const val CHUNK_END_ELEMENT = 0x0103
    private const val CHUNK_RESOURCE_MAP = 0x0180

    private const val ATTR_ANDROID_NAME = 0x01010003
    private const val ATTR_ANDROID_THEME = 0x01010000
    private const val TYPE_STRING = 0x03

    class Result {
        var packageName: String? = null
        var launcher: String? = null
        var applicationClass: String? = null
        var applicationTheme: Int = 0
        var launcherTheme: Int = 0
        val activities: MutableList<String> = ArrayList()
    }

    fun parseApk(apkPath: String): Result? {
        return try {
            ZipFile(apkPath).use { zip ->
                val entry = zip.getEntry("AndroidManifest.xml") ?: return null
                val bytes = zip.getInputStream(entry).use { it.readBytes() }
                parse(bytes)
            }
        } catch (t: Throwable) {
            null
        }
    }

    fun parse(bytes: ByteArray): Result? {
        return try {
            doParse(bytes)
        } catch (t: Throwable) {
            null
        }
    }

    private fun doParse(bytes: ByteArray): Result {
        val buf = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        val res = Result()

        val headerSize = buf.getShort(2).toInt() and 0xFFFF
        val fileSize = buf.getInt(4)
        val limit = minOf(fileSize, bytes.size)

        var pos = headerSize
        var strings = emptyArray<String>()
        var resIds = IntArray(0)

        val stack = ArrayList<String>()
        var curActivity: String? = null
        var curTheme = 0
        var hasMain = false
        var hasLauncher = false

        while (pos + 8 <= limit) {
            val type = buf.getShort(pos).toInt() and 0xFFFF
            val chunkHeaderSize = buf.getShort(pos + 2).toInt() and 0xFFFF
            val chunkSize = buf.getInt(pos + 4)
            if (chunkSize <= 0) break

            when (type) {
                CHUNK_STRING_POOL -> strings = readStringPool(buf, pos)
                CHUNK_RESOURCE_MAP -> {
                    val count = (chunkSize - chunkHeaderSize) / 4
                    resIds = IntArray(if (count < 0) 0 else count) {
                        buf.getInt(pos + chunkHeaderSize + it * 4)
                    }
                }
                CHUNK_START_ELEMENT -> {
                    val nameIdx = buf.getInt(pos + 20)
                    val attrStart = buf.getShort(pos + 24).toInt() and 0xFFFF
                    val attrSize = buf.getShort(pos + 26).toInt() and 0xFFFF
                    val attrCount = buf.getShort(pos + 28).toInt() and 0xFFFF
                    val tag = str(strings, nameIdx) ?: ""
                    stack.add(tag)

                    when (tag) {
                        "manifest" -> {
                            res.packageName = attr(raw = true, name = "package", buf = buf, strings = strings, resIds = resIds, chunkPos = pos, attrStart = attrStart, attrSize = attrSize, attrCount = attrCount)
                        }
                        "activity", "activity-alias" -> {
                            curActivity = attr(raw = false, name = "name", buf = buf, strings = strings, resIds = resIds, chunkPos = pos, attrStart = attrStart, attrSize = attrSize, attrCount = attrCount)
                            curTheme = attrInt(ATTR_ANDROID_THEME, "theme", buf, strings, resIds, pos, attrStart, attrSize, attrCount)
                            hasMain = false
                            hasLauncher = false
                        }
                        "application" -> {
                            res.applicationClass = attr(raw = false, name = "name", buf = buf, strings = strings, resIds = resIds, chunkPos = pos, attrStart = attrStart, attrSize = attrSize, attrCount = attrCount)
                            res.applicationTheme = attrInt(ATTR_ANDROID_THEME, "theme", buf, strings, resIds, pos, attrStart, attrSize, attrCount)
                        }
                        "action" -> {
                            val n = attr(raw = false, name = "name", buf = buf, strings = strings, resIds = resIds, chunkPos = pos, attrStart = attrStart, attrSize = attrSize, attrCount = attrCount)
                            if (n == "android.intent.action.MAIN") hasMain = true
                        }
                        "category" -> {
                            val n = attr(raw = false, name = "name", buf = buf, strings = strings, resIds = resIds, chunkPos = pos, attrStart = attrStart, attrSize = attrSize, attrCount = attrCount)
                            if (n == "android.intent.category.LAUNCHER") hasLauncher = true
                        }
                    }
                }
                CHUNK_END_ELEMENT -> {
                    if (stack.isNotEmpty()) {
                        val tag = stack.removeAt(stack.size - 1)
                        if (tag == "activity" || tag == "activity-alias") {
                            curActivity?.let { name ->
                                res.activities.add(name)
                                if (hasMain && hasLauncher && res.launcher == null) {
                                    res.launcher = name
                                    res.launcherTheme = curTheme
                                }
                            }
                            curActivity = null
                            curTheme = 0
                            hasMain = false
                            hasLauncher = false
                        }
                    }
                }
            }
            pos += chunkSize
        }
        return res
    }

    // ------------------------------------------------------------ 属性读取

    private fun str(strings: Array<String>, idx: Int): String? {
        if (idx < 0 || idx >= strings.size) return null
        return strings[idx]
    }

    private fun attrInt(
        resId: Int,
        name: String,
        buf: ByteBuffer,
        strings: Array<String>,
        resIds: IntArray,
        chunkPos: Int,
        attrStart: Int,
        attrSize: Int,
        attrCount: Int
    ): Int {
        if (attrSize <= 0) return 0
        val base = chunkPos + 16 + attrStart
        for (i in 0 until attrCount) {
            val p = base + i * attrSize
            val nameIdx = buf.getInt(p + 4)
            val attrName = str(strings, nameIdx)
            val attrResId = if (nameIdx in resIds.indices) resIds[nameIdx] else 0
            if (attrResId == resId || (attrResId == 0 && attrName == name)) {
                return buf.getInt(p + 16)
            }
        }
        return 0
    }

    private fun attr(
        raw: Boolean,
        name: String,
        buf: ByteBuffer,
        strings: Array<String>,
        resIds: IntArray,
        chunkPos: Int,
        attrStart: Int,
        attrSize: Int,
        attrCount: Int
    ): String? {
        if (attrSize <= 0) return null
        val base = chunkPos + 16 + attrStart
        for (i in 0 until attrCount) {
            val p = base + i * attrSize
            val nameIdx = buf.getInt(p + 4)
            val rawIdx = buf.getInt(p + 8)
            val dataType = buf.get(p + 15).toInt() and 0xFF
            val data = buf.getInt(p + 16)
            val attrName = str(strings, nameIdx)
            val attrResId = if (nameIdx in resIds.indices) resIds[nameIdx] else 0

            val matched = if (raw) {
                attrName == name && attrResId == 0
            } else {
                attrResId == ATTR_ANDROID_NAME || (attrResId == 0 && attrName == name)
            }
            if (matched) {
                return when {
                    dataType == TYPE_STRING -> str(strings, data)
                    rawIdx >= 0 -> str(strings, rawIdx)
                    else -> null
                }
            }
        }
        return null
    }

    // ------------------------------------------------------------ 字符串池

    private fun readStringPool(buf: ByteBuffer, pos: Int): Array<String> {
        val stringCount = buf.getInt(pos + 8)
        val flags = buf.getInt(pos + 16)
        val stringsStart = buf.getInt(pos + 20)
        val headerSize = buf.getShort(pos + 2).toInt() and 0xFFFF
        val isUtf8 = (flags and (1 shl 8)) != 0

        val offsetsBase = pos + headerSize
        val dataBase = pos + stringsStart
        val out = Array(stringCount) { "" }
        for (i in 0 until stringCount) {
            val off = buf.getInt(offsetsBase + i * 4)
            out[i] = if (isUtf8) readUtf8(buf, dataBase + off) else readUtf16(buf, dataBase + off)
        }
        return out
    }

    private fun readUtf8(buf: ByteBuffer, start: Int): String {
        var p = start
        var len = buf.get(p).toInt() and 0xFF
        p += 1
        if (len and 0x80 != 0) {
            len = (len and 0x7F) shl 8 or (buf.get(p).toInt() and 0xFF)
            p += 1
        }
        var byteLen = buf.get(p).toInt() and 0xFF
        p += 1
        if (byteLen and 0x80 != 0) {
            byteLen = (byteLen and 0x7F) shl 8 or (buf.get(p).toInt() and 0xFF)
            p += 1
        }
        val arr = ByteArray(byteLen)
        for (i in 0 until byteLen) arr[i] = buf.get(p + i)
        return String(arr, Charsets.UTF_8)
    }

    private fun readUtf16(buf: ByteBuffer, start: Int): String {
        var p = start
        var len = buf.getShort(p).toInt() and 0xFFFF
        p += 2
        if (len and 0x8000 != 0) {
            len = (len and 0x7FFF) shl 16 or (buf.getShort(p).toInt() and 0xFFFF)
            p += 2
        }
        val sb = StringBuilder(len)
        for (i in 0 until len) sb.append(buf.getChar(p + i * 2))
        return sb.toString()
    }
}

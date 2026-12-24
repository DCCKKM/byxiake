package com.byxiake.clone.engine

import android.content.Context
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 引擎运行日志：内存环形缓冲 + 落盘文件，用于在 App 内查看启动失败原因。
 * 文件位置：files/engine/engine.log
 */
object EngineLog {

    private val buffer = ArrayDeque<String>()
    private val fmt = SimpleDateFormat("MM-dd HH:mm:ss.SSS", Locale.US)

    private var file: File? = null
    private var ready = false

    fun init(context: Context) {
        if (ready) return
        ready = true
        // 优先写到「外部专属目录」，这样 MT 管理器能直接看到日志：
        //   /sdcard/Android/data/com.byxiake.clone/files/engine.log
        try {
            val ext = context.getExternalFilesDir(null)
            val dir = ext ?: File(context.filesDir, "engine")
            if (!dir.exists()) dir.mkdirs()
            file = File(dir, "engine.log")
        } catch (t: Throwable) {
            try {
                val dir = File(context.filesDir, "engine")
                if (!dir.exists()) dir.mkdirs()
                file = File(dir, "engine.log")
            } catch (t2: Throwable) {
            }
        }
    }

    /** 日志文件绝对路径，供 UI 展示 */
    fun filePath(): String = try {
        file?.absolutePath ?: ""
    } catch (t: Throwable) {
        ""
    }

    @Synchronized
    fun log(tag: String, msg: String) {
        val line = "${fmt.format(Date())} [$tag] $msg"
        try {
            if (buffer.size > 500) buffer.removeFirst()
            buffer.addLast(line)
        } catch (t: Throwable) {
        }
        try {
            file?.appendText(line + "\n")
        } catch (t: Throwable) {
        }
    }

    @Synchronized
    fun logThrowable(tag: String, t: Throwable, maxFrames: Int = 14) {
        val cause = (t as? java.lang.reflect.InvocationTargetException)?.targetException ?: t
        val sb = StringBuilder()
        sb.append(cause.javaClass.name).append(": ").append(cause.message)
        val st = cause.stackTrace
        val n = if (st.size < maxFrames) st.size else maxFrames
        for (i in 0 until n) {
            sb.append("\n    at ").append(st[i].toString())
        }
        log(tag, sb.toString())
    }

    @Synchronized
    fun dump(): String {
        val sb = StringBuilder()
        for (l in buffer) sb.append(l).append('\n')
        return sb.toString()
    }

    @Synchronized
    fun clear() {
        buffer.clear()
        try {
            file?.writeText("")
        } catch (t: Throwable) {
        }
    }
}

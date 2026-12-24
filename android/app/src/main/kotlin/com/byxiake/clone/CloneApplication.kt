package com.byxiake.clone

import android.app.Application

import com.byxiake.clone.engine.CloneEngine

/**
 * 应用入口：进程启动时就初始化分身引擎，
 * 保证桩 Activity 被系统拉起时环境已经就绪。
 */
class CloneApplication : Application() {

    override fun onCreate() {
        super.onCreate()
        try {
            CloneEngine.init(this)
        } catch (t: Throwable) {
            // 引擎初始化失败也不阻塞 Flutter 启动
        }
    }
}

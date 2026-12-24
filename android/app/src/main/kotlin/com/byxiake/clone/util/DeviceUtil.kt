package com.byxiake.clone.util

import android.os.Build
import android.os.Process

/**
 * 设备与架构信息：用于 32/64 位兼容性判断。
 */
object DeviceUtil {

    fun sdkInt(): Int = Build.VERSION.SDK_INT

    fun supportedAbis(): List<String> {
        return try {
            Build.SUPPORTED_ABIS.toList()
        } catch (t: Throwable) {
            listOfNotNull(Build.CPU_ABI, Build.CPU_ABI2)
        }
    }

    fun hostAbi(): String = supportedAbis().firstOrNull() ?: "unknown"

    /** 当前进程是否为 64 位 */
    fun is64BitProcess(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            return try {
                Process.is64Bit()
            } catch (t: Throwable) {
                fallback64()
            }
        }
        return fallback64()
    }

    private fun fallback64(): Boolean {
        val arch = System.getProperty("os.arch") ?: ""
        return arch.contains("64")
    }

    /** 设备是否支持 32 位应用 */
    fun support32(): Boolean = try {
        Build.SUPPORTED_32_BIT_ABIS.isNotEmpty()
    } catch (t: Throwable) {
        true
    }

    /** 设备是否支持 64 位应用 */
    fun support64(): Boolean = try {
        Build.SUPPORTED_64_BIT_ABIS.isNotEmpty()
    } catch (t: Throwable) {
        true
    }

    /** 当前进程可用的 ABI（用于筛选需要解压的 .so） */
    fun processAbis(): List<String> {
        val all = supportedAbis()
        return if (is64BitProcess()) {
            val only64 = all.filter { it.contains("64") }
            if (only64.isEmpty()) all else only64
        } else {
            val only32 = all.filterNot { it.contains("64") }
            if (only32.isEmpty()) all else only32
        }
    }
}

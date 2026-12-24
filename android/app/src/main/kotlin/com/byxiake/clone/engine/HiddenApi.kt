package com.byxiake.clone.engine

import android.os.Build
import java.lang.reflect.Method

/**
 * Android 9+ 隐藏 API 限制的最佳努力绕过。
 * 全过程都有 try-catch 保护，失败也不会影响主流程。
 */
object HiddenApi {

    @Volatile
    private var done = false

    /** String[] 的 Class 对象（Kotlin 不允许 Array<String>::class 这种写法） */
    private val stringArrayClass: Class<*> =
        java.lang.reflect.Array.newInstance(String::class.java, 0).javaClass

    /** Class[] 的 Class 对象 */
    private val classArrayClass: Class<*> =
        java.lang.reflect.Array.newInstance(Class::class.java, 0).javaClass

    fun bypass(): Boolean {
        if (done) return true
        done = true
        if (Build.VERSION.SDK_INT < 28) return true
        return try {
            directBypass() || doubleReflectionBypass()
        } catch (t: Throwable) {
            try {
                doubleReflectionBypass()
            } catch (t2: Throwable) {
                false
            }
        }
    }

    private fun directBypass(): Boolean {
        return try {
            val vmRuntime = Class.forName("dalvik.system.VMRuntime")
            val runtime = vmRuntime.getDeclaredMethod("getRuntime").invoke(null)
            val m = vmRuntime.getDeclaredMethod("setHiddenApiExemptions", stringArrayClass)
            m.isAccessible = true
            m.invoke(runtime, arrayOf("L"))
            true
        } catch (t: Throwable) {
            false
        }
    }

    /** 通过反射反射 API 自身来绕开黑名单检查 */
    private fun doubleReflectionBypass(): Boolean {
        return try {
            val forName = Class::class.java.getDeclaredMethod("forName", String::class.java)
            val getDeclaredMethod = Class::class.java.getDeclaredMethod(
                "getDeclaredMethod",
                String::class.java,
                classArrayClass
            )

            val vmRuntimeClass = forName.invoke(null, "dalvik.system.VMRuntime") as Class<*>
            val getRuntime = getDeclaredMethod.invoke(
                vmRuntimeClass, "getRuntime", arrayOf<Class<*>>()
            ) as Method
            val setExemptions = getDeclaredMethod.invoke(
                vmRuntimeClass,
                "setHiddenApiExemptions",
                arrayOf<Class<*>>(stringArrayClass)
            ) as Method

            val runtime = getRuntime.invoke(null)
            setExemptions.invoke(runtime, arrayOf("L"))
            true
        } catch (t: Throwable) {
            false
        }
    }
}

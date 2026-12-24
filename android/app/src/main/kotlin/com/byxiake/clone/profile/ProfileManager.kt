package com.byxiake.clone.profile

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.pm.CrossProfileApps
import android.content.pm.LauncherApps
import android.os.Build
import android.os.UserHandle
import android.os.UserManager

/**
 * 系统分身（工作资料 / Work Profile）引擎。
 *
 * 原理：用设备管理员(Device Owner)创建一个独立的 Android 用户「工作资料」，
 * 把真实应用原封不动装进工作资料里运行 —— 相当于系统级双开。
 *
 * 好处：微信、加固包、任何应用都能跑，因为它们根本没被虚拟化，
 *      连签名校验、JNI、加固壳都是原生的。
 *
 * 一次性准备工作（电脑 + adb，一次即可）：
 *   adb shell dpm set-device-owner com.byxiake.clone/.profile.ByAdmin
 */
object ProfileManager {

    private const val PREFS = "byxiake_profile"
    private const val KEY_USER = "profile_user"

    private fun dpm(ctx: Context): DevicePolicyManager =
        ctx.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager

    private fun admin(ctx: Context): ComponentName =
        ComponentName(ctx.packageName, ByAdmin::class.java.name)

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun userManager(ctx: Context): UserManager =
        ctx.getSystemService(Context.USER_SERVICE) as UserManager

    // ------------------------------------------------------------ 状态

    fun profileUserId(ctx: Context): Int = prefs(ctx).getInt(KEY_USER, -1)

    private fun profileUserHandle(ctx: Context): UserHandle? {
        val id = profileUserId(ctx)
        if (id == -1) return null
        return try {
            userManager(ctx).userProfiles.firstOrNull { it.hashCode() == id }
        } catch (t: Throwable) {
            null
        }
    }

    fun state(ctx: Context): Map<String, Any> {
        val isOwner = try {
            dpm(ctx).isDeviceOwnerApp(ctx.packageName)
        } catch (t: Throwable) {
            false
        }
        val user = profileUserHandle(ctx)
        val userId = if (user == null) -1 else userIdOf(user)
        return mapOf(
            "isDeviceOwner" to isOwner,
            "profileReady" to (user != null),
            "profileUserId" to userId,
            "command" to "adb shell dpm set-device-owner ${ctx.packageName}/.profile.ByAdmin"
        )
    }

    private fun userIdOf(h: UserHandle): Int {
        return try {
            h.hashCode()
        } catch (t: Throwable) {
            -1
        }
    }

    // ------------------------------------------------------------ 创建 / 删除

    fun createProfile(ctx: Context): Map<String, Any> {
        val dpm = dpm(ctx)
        val admin = admin(ctx)
        if (!dpm.isDeviceOwnerApp(ctx.packageName)) {
            return mapOf(
                "error" to "还没有「设备管理员」权限。请在电脑上执行一次：\n" +
                    "adb shell dpm set-device-owner ${ctx.packageName}/.profile.ByAdmin"
            )
        }
        profileUserHandle(ctx)?.let {
            return mapOf("ok" to true, "profileUserId" to userIdOf(it))
        }

        return try {
            if (!dpm.isAdminActive(admin)) {
                dpm.setActiveAdmin(admin, false)
            }
            val user = dpm.createAndManageUser(admin, "安卓侠客分身", admin, null, 0)
            val id = userIdOf(user)
            prefs(ctx).edit().putInt(KEY_USER, id).apply()
            // 把本应用也装进工作资料，方便后续做跨资料启动
            try {
                dpm.installExistingPackage(admin, ctx.packageName)
            } catch (t: Throwable) {
                // 某些机型不允许，忽略
            }
            mapOf("ok" to true, "profileUserId" to id)
        } catch (t: Throwable) {
            mapOf("error" to "创建工作资料失败：${t.javaClass.simpleName}: ${t.message}")
        }
    }

    fun removeProfile(ctx: Context): Map<String, Any> {
        val user = profileUserHandle(ctx) ?: return mapOf("ok" to true)
        return try {
            dpm(ctx).removeUser(admin(ctx), user)
            prefs(ctx).edit().remove(KEY_USER).apply()
            mapOf("ok" to true)
        } catch (t: Throwable) {
            mapOf("error" to "删除工作资料失败：${t.javaClass.simpleName}: ${t.message}")
        }
    }

    // ------------------------------------------------------------ 装应用 / 启动

    fun installToProfile(ctx: Context, packageName: String): Map<String, Any> {
        val dpm = dpm(ctx)
        if (!dpm.isDeviceOwnerApp(ctx.packageName)) {
            return mapOf("error" to "缺少设备管理员权限")
        }
        return try {
            dpm.installExistingPackage(admin(ctx), packageName)
            mapOf("ok" to true)
        } catch (t: Throwable) {
            mapOf("error" to "装进工作资料失败：${t.javaClass.simpleName}: ${t.message}")
        }
    }

    fun profileApps(ctx: Context): List<Map<String, Any>> {
        val user = profileUserHandle(ctx) ?: return emptyList()
        val out = ArrayList<Map<String, Any>>()
        try {
            val la = ctx.getSystemService(Context.LAUNCHER_APPS_SERVICE) as LauncherApps
            val list = la.getActivityList(null, user)
            for (ri in list) {
                out.add(
                    mapOf(
                        "packageName" to ri.applicationInfo.packageName,
                        "label" to (ri.label?.toString() ?: ri.applicationInfo.packageName),
                        "activity" to ri.componentName.className
                    )
                )
            }
        } catch (t: Throwable) {
            // 没有跨资料权限时返回空
        }
        return out
    }

    fun launchInProfile(ctx: Context, packageName: String): Map<String, Any> {
        val user = profileUserHandle(ctx) ?: return mapOf("error" to "工作资料还没创建")
        return try {
            val la = ctx.getSystemService(Context.LAUNCHER_APPS_SERVICE) as LauncherApps
            val list = la.getActivityList(packageName, user)
            val ri = list.firstOrNull()
                ?: return mapOf("error" to "工作资料里没有这个应用，先点「装进工作资料」")
            val comp = ri.componentName

            if (Build.VERSION.SDK_INT >= 28) {
                val cpa = ctx.getSystemService(Context.CROSS_PROFILE_APPS_SERVICE) as CrossProfileApps
                cpa.startMainActivity(comp, user)
                return mapOf("ok" to true)
            }
            la.startMainActivity(comp, user, null, null)
            mapOf("ok" to true)
        } catch (t: Throwable) {
            mapOf("error" to "启动失败：${t.javaClass.simpleName}: ${t.message}")
        }
    }
}

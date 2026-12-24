package com.byxiake.clone.plugin

import org.json.JSONArray
import org.json.JSONObject

/** 已导入分身引擎的宿主应用信息 */
data class PluginInfo(
    val packageName: String,
    val label: String,
    val versionName: String,
    val versionCode: Long,
    val apkPath: String,
    val iconPath: String,
    val launchActivity: String,
    val abis: List<String>,
    val builtin: Boolean,
    val assetName: String,
    val sizeBytes: Long,
    val applicationClass: String = ""
) {
    fun toJson(): JSONObject {
        val o = JSONObject()
        o.put("packageName", packageName)
        o.put("label", label)
        o.put("versionName", versionName)
        o.put("versionCode", versionCode)
        o.put("apkPath", apkPath)
        o.put("iconPath", iconPath)
        o.put("launchActivity", launchActivity)
        o.put("abis", JSONArray(abis))
        o.put("builtin", builtin)
        o.put("assetName", assetName)
        o.put("sizeBytes", sizeBytes)
        o.put("applicationClass", applicationClass)
        return o
    }

    companion object {
        fun fromJson(o: JSONObject): PluginInfo {
            val abis = ArrayList<String>()
            val arr = o.optJSONArray("abis")
            if (arr != null) {
                for (i in 0 until arr.length()) abis.add(arr.optString(i))
            }
            return PluginInfo(
                packageName = o.optString("packageName"),
                label = o.optString("label"),
                versionName = o.optString("versionName"),
                versionCode = o.optLong("versionCode"),
                apkPath = o.optString("apkPath"),
                iconPath = o.optString("iconPath"),
                launchActivity = o.optString("launchActivity"),
                abis = abis,
                builtin = o.optBoolean("builtin"),
                assetName = o.optString("assetName"),
                sizeBytes = o.optLong("sizeBytes"),
                applicationClass = o.optString("applicationClass")
            )
        }
    }
}

/** 分身实例 */
data class CloneInstance(
    val id: String,
    val packageName: String,
    val index: Int,
    val label: String,
    val createdAt: Long
) {
    fun toJson(): JSONObject {
        val o = JSONObject()
        o.put("id", id)
        o.put("packageName", packageName)
        o.put("index", index)
        o.put("label", label)
        o.put("createdAt", createdAt)
        return o
    }

    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "packageName" to packageName,
        "index" to index,
        "label" to label,
        "createdAt" to createdAt
    )

    companion object {
        fun fromJson(o: JSONObject): CloneInstance = CloneInstance(
            id = o.optString("id"),
            packageName = o.optString("packageName"),
            index = o.optInt("index"),
            label = o.optString("label"),
            createdAt = o.optLong("createdAt")
        )
    }
}

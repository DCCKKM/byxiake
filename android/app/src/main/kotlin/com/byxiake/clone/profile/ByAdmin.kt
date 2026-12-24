package com.byxiake.clone.profile

import android.app.admin.DeviceAdminReceiver

/**
 * 设备管理员接收器。
 * 一次性授权命令（电脑执行）：
 *   adb shell dpm set-device-owner com.byxiake.clone/.profile.ByAdmin
 */
class ByAdmin : DeviceAdminReceiver()

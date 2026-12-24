import 'package:flutter/services.dart';

import 'constants.dart';

/// 与原生分身引擎通信的桥接层。
class Bridge {
  Bridge._();

  static const MethodChannel _ch = MethodChannel(AppConst.engineChannel);

  static Future<Map<String, dynamic>> _call(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    try {
      final dynamic res = await _ch.invokeMethod<dynamic>(method, args);
      if (res is Map) return Map<String, dynamic>.from(res);
      return <String, dynamic>{'result': res};
    } on PlatformException catch (e) {
      return <String, dynamic>{'error': e.message ?? e.code};
    } on MissingPluginException {
      return <String, dynamic>{'error': '原生引擎通道不可用'};
    }
  }

  static bool _ok(Map<String, dynamic> r) => r['error'] == null;

  // ---------------------------------------------------------------- 设备/引擎

  /// 设备信息：SDK、ABI、32/64 位支持情况
  static Future<Map<String, dynamic>> deviceInfo() => _call('deviceInfo');

  /// 分身引擎状态
  static Future<Map<String, dynamic>> engineStatus() => _call('engineStatus');

  // ---------------------------------------------------------------- 已安装应用

  /// 读取本机已安装应用
  static Future<Map<String, dynamic>> listInstalledApps() =>
      _call('listInstalledApps');

  // ---------------------------------------------------------------- 分身实例

  static Future<Map<String, dynamic>> listInstances() => _call('listInstances');

  static Future<Map<String, dynamic>> listPlugins() => _call('listPlugins');

  /// 为某个已导入的应用新增一个分身
  static Future<Map<String, dynamic>> addInstance(String packageName) =>
      _call('addInstance', {'packageName': packageName});

  static Future<Map<String, dynamic>> removeInstance(String id) =>
      _call('removeInstance', {'id': id});

  static Future<Map<String, dynamic>> renameInstance(String id, String label) =>
      _call('renameInstance', {'id': id, 'label': label});

  static Future<Map<String, dynamic>> clearInstanceData(String id) =>
      _call('clearInstanceData', {'id': id});

  /// 启动分身
  static Future<Map<String, dynamic>> launchInstance(String id) =>
      _call('launchInstance', {'id': id});

  /// 移除已导入的宿主应用（及它的所有分身）
  static Future<Map<String, dynamic>> removePlugin(String packageName) =>
      _call('removePlugin', {'packageName': packageName});

  // ---------------------------------------------------------------- 内置 APK

  /// 列出 assets/builtin 下可识别的 APK
  static Future<Map<String, dynamic>> listBuiltinApks() =>
      _call('listBuiltinApks');

  /// 导入内置 APK，并创建 count 个分身
  static Future<Map<String, dynamic>> importBuiltin(
    String asset, {
    int count = 1,
  }) => _call('importBuiltin', {'asset': asset, 'count': count});

  /// 通过系统文件选择器挑选一个 APK
  static Future<Map<String, dynamic>> pickApk() => _call('pickApk');

  /// 导入指定 uri 的 APK
  static Future<Map<String, dynamic>> importApkFromUri(
    String uri, {
    int count = 1,
  }) => _call('importApkFromUri', {'uri': uri, 'count': count});

  /// 直接按路径导入 APK
  static Future<Map<String, dynamic>> importApkFromPath(
    String path, {
    int count = 1,
  }) => _call('importApkFromPath', {'path': path, 'count': count});

  /// 直接把本机已安装应用导入分身引擎（读取其 base.apk）
  static Future<Map<String, dynamic>> importInstalledPkg(
    String packageName, {
    int count = 1,
  }) => _call('importInstalledPkg', {'packageName': packageName, 'count': count});

  // ---------------------------------------------------------------- 图标

  /// 从相册/文件选择一张图片做自定义图标
  static Future<Map<String, dynamic>> pickImage() => _call('pickImage');

  /// 保存自定义品牌图标，返回落地路径
  static Future<Map<String, dynamic>> saveBrandIcon(String src) =>
      _call('saveBrandIcon', {'src': src});

  /// 切换桌面启动图标（activity-alias 方案）
  static Future<Map<String, dynamic>> setLaunchIcon(int index) =>
      _call('setLaunchIcon', {'index': index});

  static Future<Map<String, dynamic>> launchIcons() => _call('launchIcons');

  // ---------------------------------------------------------------- 系统分身（工作资料）

  /// 工作资料状态：是否设备管理员 / 是否已创建 / adb 命令
  static Future<Map<String, dynamic>> profileState() => _call('profileState');

  static Future<Map<String, dynamic>> profileCreate() => _call('profileCreate');

  static Future<Map<String, dynamic>> profileRemove() => _call('profileRemove');

  /// 把本机已安装应用装进工作资料
  static Future<Map<String, dynamic>> profileInstall(String packageName) =>
      _call('profileInstall', {'packageName': packageName});

  /// 工作资料里已安装的应用
  static Future<Map<String, dynamic>> profileApps() => _call('profileApps');

  /// 在工作资料里启动应用
  static Future<Map<String, dynamic>> profileLaunch(String packageName) =>
      _call('profileLaunch', {'packageName': packageName});

  // ---------------------------------------------------------------- 日志 / 存储

  /// 引擎运行日志（用于排查启动失败）
  static Future<Map<String, dynamic>> engineLog() => _call('engineLog');

  /// 最近一次启动失败原因（空串 = 没有失败）
  static Future<Map<String, dynamic>> lastLaunchError() => _call('lastLaunchError');

  static Future<Map<String, dynamic>> clearEngineLog() => _call('clearEngineLog');

  /// 是否已获得"所有文件访问"权限
  static Future<Map<String, dynamic>> storageGranted() => _call('storageGranted');

  /// 申请存储权限（Android 11+ 跳到"所有文件访问"设置页）
  static Future<Map<String, dynamic>> requestStorage() => _call('requestStorage');

  // ---------------------------------------------------------------- 其他

  static Future<Map<String, dynamic>> openExternal(String url) =>
      _call('openExternal', {'url': url});

  static bool succeeded(Map<String, dynamic> r) => _ok(r);
}

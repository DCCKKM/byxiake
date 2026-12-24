
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bridge.dart';
import 'constants.dart';
import 'models.dart';

/// 全局状态：设备信息、插件、分身、设置。
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState I = AppState._();

  // ------------------------------------------------------------ 运行时数据
  bool booting = true;
  String bootTip = '正在启动分身引擎…';
  String? lastError;

  DeviceInfo device = const DeviceInfo();
  EngineStatus engine = const EngineStatus();

  List<InstalledApp> installed = <InstalledApp>[];
  List<PluginApp> plugins = <PluginApp>[];
  List<CloneInstance> instances = <CloneInstance>[];
  List<BuiltinApk> builtinApks = <BuiltinApk>[];

  // ------------------------------------------------------------ 设置项
  int autoAddCount = AppConst.defaultAutoAddCount;
  int themeMode = 0; // 0 跟随系统 / 1 浅色 / 2 深色
  int accentIndex = 0;
  int launchIconIndex = 0;
  String brandIconPath = '';
  bool autoAddDone = false;
  bool showBuiltinOnly = false;

  SharedPreferences? _prefs;

  // ------------------------------------------------------------ 派生数据

  /// packageName -> 该应用的分身列表
  Map<String, List<CloneInstance>> get instancesByPackage {
    final map = <String, List<CloneInstance>>{};
    for (final it in instances) {
      map.putIfAbsent(it.packageName, () => <CloneInstance>[]).add(it);
    }
    return map;
  }

  PluginApp? pluginOf(String packageName) {
    for (final p in plugins) {
      if (p.packageName == packageName) return p;
    }
    return null;
  }

  /// 只保留仍有分身/已导入的宿主应用
  List<PluginApp> get activePlugins {
    final grouped = instancesByPackage;
    final list = plugins.where((p) => grouped.containsKey(p.packageName)).toList();
    list.sort((a, b) =>
        (grouped[b.packageName]?.length ?? 0) - (grouped[a.packageName]?.length ?? 0));
    return list;
  }

  int get totalInstances => instances.length;

  // ------------------------------------------------------------ 启动流程

  Future<void> bootstrap() async {
    booting = true;
    bootTip = '正在启动分身引擎…';
    notifyListeners();

    _prefs = await SharedPreferences.getInstance();
    _loadSettings();

    bootTip = '正在检测系统架构与兼容性…';
    notifyListeners();

    final di = await Bridge.deviceInfo();
    device = DeviceInfo.fromMap(di);
    final es = await Bridge.engineStatus();
    engine = EngineStatus.fromMap(es);

    bootTip = '正在扫描内置安装包…';
    notifyListeners();

    await refreshAll(silent: true);

    // 首次启动：自动导入内置 APK 并按配置数量创建分身
    if (!autoAddDone && autoAddCount > 0 && builtinApks.isNotEmpty) {
      bootTip = '正在导入内置安装包并自动创建分身…';
      notifyListeners();
      await autoImportBuiltin();
      autoAddDone = true;
      await _saveSettings();
    }

    bootTip = '准备就绪';
    notifyListeners();
    booting = false;
    notifyListeners();
  }

  void _loadSettings() {
    final p = _prefs;
    if (p == null) return;
    autoAddCount = p.getInt('autoAddCount') ?? AppConst.defaultAutoAddCount;
    themeMode = p.getInt('themeMode') ?? 0;
    accentIndex = p.getInt('accentIndex') ?? 0;
    launchIconIndex = p.getInt('launchIconIndex') ?? 0;
    brandIconPath = p.getString('brandIconPath') ?? '';
    autoAddDone = p.getBool('autoAddDone') ?? false;
    showBuiltinOnly = p.getBool('showBuiltinOnly') ?? false;
  }

  Future<void> _saveSettings() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    await p.setInt('autoAddCount', autoAddCount);
    await p.setInt('themeMode', themeMode);
    await p.setInt('accentIndex', accentIndex);
    await p.setInt('launchIconIndex', launchIconIndex);
    await p.setString('brandIconPath', brandIconPath);
    await p.setBool('autoAddDone', autoAddDone);
    await p.setBool('showBuiltinOnly', showBuiltinOnly);
  }

  // ------------------------------------------------------------ 数据刷新

  Future<void> refreshAll({bool silent = false}) async {
    await Future.wait([
      _refreshInstalled(),
      _refreshPlugins(),
      _refreshInstances(),
      _refreshBuiltin(),
    ]);
    if (!silent) notifyListeners();
  }

  Future<void> _refreshInstalled() async {
    final r = await Bridge.listInstalledApps();
    final list = (r['apps'] as List?) ?? const [];
    installed = list
        .whereType<Map>()
        .map((e) => InstalledApp.fromMap(Map<String, dynamic>.from(e)))
        .where((e) => e.packageName.isNotEmpty)
        .toList()
      ..sort((a, b) => a.label.compareTo(b.label));
  }

  Future<void> _refreshPlugins() async {
    final r = await Bridge.listPlugins();
    final list = (r['plugins'] as List?) ?? const [];
    plugins = list
        .whereType<Map>()
        .map((e) => PluginApp.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> _refreshInstances() async {
    final r = await Bridge.listInstances();
    final list = (r['instances'] as List?) ?? const [];
    instances = list
        .whereType<Map>()
        .map((e) => CloneInstance.fromMap(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> _refreshBuiltin() async {
    final r = await Bridge.listBuiltinApks();
    final list = (r['apks'] as List?) ?? const [];
    builtinApks = list
        .whereType<Map>()
        .map((e) => BuiltinApk.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  // ------------------------------------------------------------ 分身操作

  /// 为一个已安装应用创建分身（必要时先把它的 base.apk 导入分身引擎）
  Future<CloneInstance?> addInstanceForInstalled(InstalledApp app) async {
    final r = pluginOf(app.packageName) == null
        ? await Bridge.importInstalledPkg(app.packageName, count: 1)
        : await Bridge.addInstance(app.packageName);
    final m = r['instance'] as Map?;
    if (r['error'] != null) lastError = r['error'].toString();
    await refreshAll();
    if (m == null) return null;
    return CloneInstance.fromMap(Map<String, dynamic>.from(m));
  }

  Future<CloneInstance?> addInstanceForPlugin(String packageName) async {
    final r = await Bridge.addInstance(packageName);
    final m = r['instance'] as Map?;
    await refreshAll();
    if (m == null) return null;
    return CloneInstance.fromMap(Map<String, dynamic>.from(m));
  }

  /// 导入一个已选中的 APK（uri）并创建 count 个分身
  Future<PluginApp?> importApkUri(String uri, {int count = 1}) async {
    final r = await Bridge.importApkFromUri(uri, count: count);
    await refreshAll();
    final m = r['plugin'] as Map?;
    if (m == null) {
      lastError = r['error']?.toString();
      return null;
    }
    return PluginApp.fromMap(Map<String, dynamic>.from(m));
  }

  Future<PluginApp?> importBuiltinApk(BuiltinApk apk, {int count = 1}) async {
    final r = await Bridge.importBuiltin(apk.asset, count: count);
    await refreshAll();
    final m = r['plugin'] as Map?;
    if (m == null) {
      lastError = r['error']?.toString();
      return null;
    }
    return PluginApp.fromMap(Map<String, dynamic>.from(m));
  }

  /// 首次启动自动导入全部内置 APK
  Future<void> autoImportBuiltin() async {
    for (final apk in builtinApks) {
      await Bridge.importBuiltin(apk.asset, count: autoAddCount);
    }
    await refreshAll(silent: true);
  }

  Future<void> removeInstance(String id) async {
    await Bridge.removeInstance(id);
    await refreshAll();
  }

  Future<void> renameInstance(String id, String label) async {
    await Bridge.renameInstance(id, label);
    await refreshAll();
  }

  Future<void> clearInstanceData(String id) async {
    await Bridge.clearInstanceData(id);
    await refreshAll();
  }

  /// 返回 null 表示已成功拉起启动流程；否则返回失败原因
  Future<String?> launchInstance(String id) async {
    final r = await Bridge.launchInstance(id);
    if (r['error'] != null) {
      final e = r['error'].toString();
      return e.isEmpty ? '启动失败' : e;
    }
    return null;
  }

  /// 读取引擎日志
  Future<String> fetchEngineLog() async {
    final r = await Bridge.engineLog();
    return (r['log'] ?? '').toString();
  }

  Future<void> clearEngineLog() async {
    await Bridge.clearEngineLog();
  }

  Future<bool> storageGranted() async {
    final r = await Bridge.storageGranted();
    return r['granted'] == true;
  }

  Future<void> requestStorage() async {
    await Bridge.requestStorage();
  }

  Future<void> removePlugin(String packageName) async {
    await Bridge.removePlugin(packageName);
    await refreshAll();
  }

  // ------------------------------------------------------------ 设置项修改

  Future<void> setAutoAddCount(int v) async {
    autoAddCount = v.clamp(0, 20).toInt();
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setThemeMode(int v) async {
    themeMode = v;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setAccentIndex(int v) async {
    accentIndex = v;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setShowBuiltinOnly(bool v) async {
    showBuiltinOnly = v;
    await _saveSettings();
    notifyListeners();
  }

  Future<String?> setBrandIcon(String srcPath) async {
    final r = await Bridge.saveBrandIcon(srcPath);
    final p = r['path']?.toString();
    if (p == null || p.isEmpty) return r['error']?.toString() ?? '设置失败';
    brandIconPath = p;
    launchIconIndex = 0;
    await _saveSettings();
    notifyListeners();
    return null;
  }

  Future<void> clearBrandIcon() async {
    await Bridge.saveBrandIcon('');
    brandIconPath = '';
    await _saveSettings();
    notifyListeners();
  }

  void notify() => notifyListeners();

  Future<String?> setLaunchIcon(int index) async {
    final r = await Bridge.setLaunchIcon(index);
    if (r['error'] != null) return r['error'].toString();
    launchIconIndex = index;
    await _saveSettings();
    notifyListeners();
    return null;
  }

  void reportError(String e) {
    lastError = e;
    notifyListeners();
  }
}

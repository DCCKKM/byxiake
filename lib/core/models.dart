/// 数据模型
library;

int _asInt(dynamic v, [int d = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? d;
  return d;
}

String _asStr(dynamic v, [String d = '']) => v == null ? d : v.toString();

/// 设备信息
class DeviceInfo {
  final int sdkInt;
  final String brand;
  final String model;
  final String hostAbi;
  final bool is64BitProcess;
  final bool support32;
  final bool support64;
  final List<String> abis;

  const DeviceInfo({
    this.sdkInt = 0,
    this.brand = '',
    this.model = '',
    this.hostAbi = '',
    this.is64BitProcess = true,
    this.support32 = true,
    this.support64 = true,
    this.abis = const [],
  });

  factory DeviceInfo.fromMap(Map<String, dynamic> m) => DeviceInfo(
        sdkInt: _asInt(m['sdkInt']),
        brand: _asStr(m['brand']),
        model: _asStr(m['model']),
        hostAbi: _asStr(m['hostAbi']),
        is64BitProcess: m['is64BitProcess'] != false,
        support32: m['support32'] != false,
        support64: m['support64'] != false,
        abis: (m['abis'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );

  String get archLabel => is64BitProcess ? '64 位' : '32 位';
  String get androidLabel => 'Android ${_androidName(sdkInt)} (API $sdkInt)';

  static String _androidName(int sdk) {
    switch (sdk) {
      case 21:
        return '5.0';
      case 22:
        return '5.1';
      case 23:
        return '6.0';
      case 24:
        return '7.0';
      case 25:
        return '7.1';
      case 26:
        return '8.0';
      case 27:
        return '8.1';
      case 28:
        return '9';
      case 29:
        return '10';
      case 30:
        return '11';
      case 31:
        return '12';
      case 32:
        return '12L';
      case 33:
        return '13';
      case 34:
        return '14';
      case 35:
        return '15';
      case 36:
        return '16';
      default:
        return sdk >= 36 ? '16+' : '$sdk';
    }
  }
}

/// 引擎状态
class EngineStatus {
  final bool ready;
  final String message;
  final List<String> hooks;

  const EngineStatus({
    this.ready = false,
    this.message = '',
    this.hooks = const [],
  });

  factory EngineStatus.fromMap(Map<String, dynamic> m) => EngineStatus(
        ready: m['ready'] == true,
        message: _asStr(m['message']),
        hooks: (m['hooks'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );
}

/// 本机已安装应用
class InstalledApp {
  final String packageName;
  final String label;
  final String versionName;
  final int versionCode;
  final String iconPath;

  const InstalledApp({
    required this.packageName,
    required this.label,
    this.versionName = '',
    this.versionCode = 0,
    this.iconPath = '',
  });

  factory InstalledApp.fromMap(Map<String, dynamic> m) => InstalledApp(
        packageName: _asStr(m['packageName']),
        label: _asStr(m['label']),
        versionName: _asStr(m['versionName']),
        versionCode: _asInt(m['versionCode']),
        iconPath: _asStr(m['iconPath']),
      );

  String get initial =>
      label.isEmpty ? '?' : label.substring(0, 1).toUpperCase();
}

/// 已导入分身引擎的宿主应用（插件）
class PluginApp {
  final String packageName;
  final String label;
  final String versionName;
  final int versionCode;
  final String apkPath;
  final String iconPath;
  final String launchActivity;
  final List<String> abis;
  final bool builtin;
  final int sizeBytes;
  final String assetName;

  /// 启动组件加载失败原因（空串 = 正常）
  final String loadError;

  const PluginApp({
    required this.packageName,
    required this.label,
    this.versionName = '',
    this.versionCode = 0,
    this.apkPath = '',
    this.iconPath = '',
    this.launchActivity = '',
    this.abis = const [],
    this.builtin = false,
    this.sizeBytes = 0,
    this.assetName = '',
    this.loadError = '',
  });

  factory PluginApp.fromMap(Map<String, dynamic> m) => PluginApp(
        packageName: _asStr(m['packageName']),
        label: _asStr(m['label']),
        versionName: _asStr(m['versionName']),
        versionCode: _asInt(m['versionCode']),
        apkPath: _asStr(m['apkPath']),
        iconPath: _asStr(m['iconPath']),
        launchActivity: _asStr(m['launchActivity']),
        abis: (m['abis'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        builtin: m['builtin'] == true,
        sizeBytes: _asInt(m['sizeBytes']),
        assetName: _asStr(m['assetName']),
        loadError: _asStr(m['loadError']),
      );

  bool get unsupported => loadError.isNotEmpty;

  String get sizeLabel {
    if (sizeBytes <= 0) return '';
    final mb = sizeBytes / 1024 / 1024;
    if (mb < 1) return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    return '${mb.toStringAsFixed(1)} MB';
  }

  String get abiLabel => abis.isEmpty ? '通用' : abis.join(' / ');
}

/// 分身实例
class CloneInstance {
  final String id;
  final String packageName;
  final int index;
  final int createdAt;
  final String label;

  const CloneInstance({
    required this.id,
    required this.packageName,
    this.index = 0,
    this.createdAt = 0,
    this.label = '',
  });

  factory CloneInstance.fromMap(Map<String, dynamic> m) => CloneInstance(
        id: _asStr(m['id']),
        packageName: _asStr(m['packageName']),
        index: _asInt(m['index']),
        createdAt: _asInt(m['createdAt']),
        label: _asStr(m['label']),
      );

  String get displayLabel => label.isNotEmpty ? label : '分身 ${index + 1}';

  DateTime get created => DateTime.fromMillisecondsSinceEpoch(createdAt);
}

/// 内置 APK 条目
class BuiltinApk {
  final String asset;
  final String name;
  final int size;
  final bool external;

  const BuiltinApk({
    required this.asset,
    required this.name,
    this.size = 0,
    this.external = false,
  });

  factory BuiltinApk.fromMap(Map<String, dynamic> m) => BuiltinApk(
        asset: _asStr(m['asset']),
        name: _asStr(m['name']),
        size: _asInt(m['size']),
        external: m['external'] == true,
      );

  String get sizeLabel {
    if (size <= 0) return '';
    final mb = size / 1024 / 1024;
    if (mb < 1) return '${(size / 1024).toStringAsFixed(0)} KB';
    return '${mb.toStringAsFixed(1)} MB';
  }
}

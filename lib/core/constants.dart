/// 全局常量配置（可自由修改）
class AppConst {
  AppConst._();

  /// 应用名
  static const String appName = '安卓侠客';
  static const String appNameEn = 'BYXiaKe';

  /// 标语
  static const String slogan = '一键分身 · 无限多开 · 32/64 位全架构兼容';

  /// 版本信息
  static const String version = '1.0.0';
  static const String buildNumber = '1';

  /// 官方网站（可在设置页显示，也可直接改这里）
  static const String website = 'https://www.byxiake.com';
  static const String websiteDisplay = 'www.byxiake.com';

  /// 原生通道
  static const String engineChannel = 'com.byxiake.clone/bridge';

  /// 内嵌 WebView 平台视图类型
  static const String webViewType = 'byxiake/webview';

  /// 内置 APK 目录（Flutter assets）
  static const String builtinAssetDir = 'assets/builtin';

  /// 首次启动默认自动添加的内置 APK 分身数量
  static const int defaultAutoAddCount = 2;

  /// 单个应用最大分身数量（0 = 无限）
  static const int maxInstancesUnlimited = 0;
}

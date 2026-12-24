import 'dart:io';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/bridge.dart';
import '../core/constants.dart';
import 'profile_page.dart';
import 'theme/app_theme.dart';
import 'website_page.dart';
import 'widgets/app_widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('设置')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: <Widget>[
              // ------------------------------------------------ 内置 APK
              const SectionHeader('内置安装包', subtitle: '首次启动自动创建的分身数量'),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text('自动添加数量',
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text(
                                st.autoAddCount == 0
                                    ? '已关闭：首次启动不自动创建分身'
                                    : '首次打开自动为内置 APK 创建 ${st.autoAddCount} 个分身',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${st.autoAddCount}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: st.autoAddCount.clamp(0, 10).toDouble(),
                      min: 0,
                      max: 10,
                      divisions: 10,
                      label: '${st.autoAddCount}',
                      onChanged: (v) => st.setAutoAddCount(v.round()),
                    ),
                    Wrap(
                      spacing: 8,
                      children: <int>[0, 1, 2, 3, 5, 10]
                          .map(
                            (n) => ChoiceChip(
                              label: Text(n == 0 ? '关闭' : '$n 个'),
                              selected: st.autoAddCount == n,
                              onSelected: (_) => st.setAutoAddCount(n),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '已识别内置 APK：${st.builtinApks.length} 个',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            await st.autoImportBuiltin();
                            if (!context.mounted) return;
                            toast(context, '已按当前数量重新导入内置 APK');
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('立即导入'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ------------------------------------------------ 外观
              const SectionHeader('外观'),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('主题模式', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    Row(
                      children: <int>[0, 1, 2].map((mode) {
                        final label = <String>['跟随系统', '浅色', '深色'][mode];
                        final selected = st.themeMode == mode;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => st.setThemeMode(mode),
                              child: Container(
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: selected
                                      ? theme.colorScheme.primary.withOpacity(0.16)
                                      : theme.colorScheme.onSurface.withOpacity(0.05),
                                  border: Border.all(
                                    color: selected
                                        ? theme.colorScheme.primary
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: selected ? theme.colorScheme.primary : null,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    const Text('主题色', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: List<Widget>.generate(AppPalette.accents.length, (i) {
                        final c = AppPalette.accents[i];
                        final selected = st.accentIndex == i;
                        return GestureDetector(
                          onTap: () => st.setAccentIndex(i),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected ? theme.colorScheme.onSurface : Colors.transparent,
                                width: 2.4,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: c.withOpacity(0.4),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: selected
                                ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
                                : null,
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),

              // ------------------------------------------------ 图标
              const SectionHeader('应用图标', subtitle: '可自定义桌面图标，也可用相册图片作为品牌图标'),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('桌面启动图标', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    Row(
                      children: List<Widget>.generate(5, (i) {
                        final selected = st.launchIconIndex == i;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () async {
                              final err = await st.setLaunchIcon(i);
                              if (!context.mounted) return;
                              if (err == null) {
                                toast(context, '桌面图标已切换（部分机型需数秒生效）');
                              } else {
                                toast(context, err, error: true);
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 10),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: selected
                                    ? theme.colorScheme.primary.withOpacity(0.14)
                                    : theme.colorScheme.onSurface.withOpacity(0.05),
                                border: Border.all(
                                  color: selected ? theme.colorScheme.primary : Colors.transparent,
                                ),
                              ),
                              child: Column(
                                children: <Widget>[
                                  _iconPreview(i, theme),
                                  const SizedBox(height: 6),
                                  Text(
                                    '图标 ${i + 1}',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text('自定义品牌图标',
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text(
                                '用相册图片替换 App 内展示的 Logo（非桌面图标）',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (st.brandIconPath.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              await st.clearBrandIcon();
                              if (!context.mounted) return;
                              toast(context, '已恢复默认图标');
                            },
                            child: const Text('恢复默认'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        BrandLogo(size: 52, radius: 16),
                        const SizedBox(width: 14),
                        Expanded(
                          child: GradientButton(
                            label: '从相册选择图片',
                            icon: Icons.image_outlined,
                            expanded: true,
                            onPressed: () async {
                              final picked = await Bridge.pickImage();
                              final path = picked['path']?.toString();
                              if (!context.mounted) return;
                              if (path == null || path.isEmpty) {
                                if (picked['error'] != null) {
                                  toast(context, picked['error'].toString(), error: true);
                                }
                                return;
                              }
                              final err = await st.setBrandIcon(path);
                              if (!context.mounted) return;
                              toast(context, err ?? '品牌图标已更新', error: err != null);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ------------------------------------------------ 内置 APK 来源
              const SectionHeader('内置 APK 来源', subtitle: '手机里的 APK 也会被自动识别'),
              const _StorageCard(),

              // ------------------------------------------------ 官网
              const SectionHeader('关于与官网'),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: theme.colorScheme.primary.withOpacity(0.13),
                          ),
                          child: Icon(Icons.public_rounded, color: theme.colorScheme.primary),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text('官方网站',
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text(
                                AppConst.website,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const WebsitePage(),
                            ),
                          ),
                          child: const Text('打开'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ------------------------------------------------ 引擎信息
              const SectionHeader('分身引擎'),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    _row(context, '引擎状态', st.engine.ready ? '已就绪' : '初始化中'),
                    _row(context, '已挂钩子', st.engine.hooks.isEmpty
                        ? '-'
                        : st.engine.hooks.join(' / ')),
                    _row(context, '设备架构', st.device.abis.join(' / ')),
                    _row(context, '当前进程', '${st.device.archLabel} · ${st.device.hostAbi}'),
                    _row(context, '系统版本', st.device.androidLabel),
                    _row(context, '32位支持', st.device.support32 ? '支持' : '不支持（仅可运行64位应用）'),
                    _row(context, '64位支持', st.device.support64 ? '支持' : '不支持'),
                    _row(context, '设备型号', '${st.device.brand} ${st.device.model}'),
                  ],
                ),
              ),

              // ------------------------------------------------ 系统分身
              const SectionHeader('系统分身（微信 / 加固应用）'),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: const Color(0xFF00B894).withOpacity(0.14),
                      ),
                      child: const Icon(Icons.account_box_rounded, color: Color(0xFF00B894)),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('工作资料引擎', style: TextStyle(fontWeight: FontWeight.w800)),
                          SizedBox(height: 3),
                          Text(
                            '微信、加固包等走系统级双开，不虚拟化，100% 原生运行',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const ProfilePage()),
                      ),
                      child: const Text('进入'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              const _LogCard(),
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: <Widget>[
                    Text(
                      '${AppConst.appName} v${AppConst.version} (${AppConst.buildNumber})',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withOpacity(0.45),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppConst.websiteDisplay,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withOpacity(0.35),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 92,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  /// 图标预览：优先展示用户自定义图标
  Widget _iconPreview(int index, ThemeData theme) {
    final custom = AppState.I.brandIconPath;
    if (index == 0 && custom.isNotEmpty && File(custom).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.file(File(custom), width: 42, height: 42, fit: BoxFit.cover),
      );
    }
    final c = AppPalette.accent(index);
    final icons = <IconData>[
      Icons.content_copy_rounded,
      Icons.layers_rounded,
      Icons.bolt_rounded,
      Icons.shield_rounded,
      Icons.rocket_launch_rounded,
    ];
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[c, Color.lerp(c, Colors.white, 0.4)!],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(icons[index % icons.length], color: Colors.white, size: 22),
    );
  }
}

// ---------------------------------------------------------------------------
// 内置 APK 来源卡片：手机目录扫描 + 存储权限
// ---------------------------------------------------------------------------
class _StorageCard extends StatefulWidget {
  const _StorageCard();

  @override
  State<_StorageCard> createState() => _StorageCardState();
}

class _StorageCardState extends State<_StorageCard> with WidgetsBindingObserver {
  bool? _granted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final g = await AppState.I.storageGranted();
    if (!mounted) return;
    setState(() => _granted = g);
    if (g) {
      await AppState.I.refreshAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dirs = <String>[
      '/sdcard/Android/data/com.byxiake.clone/files/builtin',
      '/sdcard/ByXiaKe',
      '/sdcard/安卓侠客',
      '/sdcard/分析2',
    ];

    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final external = AppState.I.builtinApks.where((e) => e.external).length;
        final inApk = AppState.I.builtinApks.where((e) => !e.external).length;
        return GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    _granted == true ? Icons.folder_open_rounded : Icons.folder_off_rounded,
                    size: 18,
                    color: _granted == true
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _granted == true
                          ? '已获得文件访问权限，可直接读取手机目录'
                          : '未获得文件访问权限，只能识别 APK 内置的安装包',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '用 MT 管理器把 APK 放进下面任意一个目录即可（放好后来这里点「重新扫描」）：',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: theme.colorScheme.onSurface.withOpacity(0.65),
                ),
              ),
              const SizedBox(height: 8),
              ...dirs.map(
                (d) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          d,
                          style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'APK 内置 assets/builtin：$inApk 个 · 手机目录：$external 个',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GradientButton(
                      label: _granted == true ? '已授权' : '授予文件访问权限',
                      icon: Icons.security_rounded,
                      onPressed: _granted == true
                          ? null
                          : () async {
                              await AppState.I.requestStorage();
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientButton(
                      label: '重新扫描',
                      icon: Icons.refresh_rounded,
                      onPressed: () async {
                        await AppState.I.refreshAll();
                        await _refresh();
                        if (!context.mounted) return;
                        toast(context, '已重新扫描手机目录');
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 引擎日志卡片
// ---------------------------------------------------------------------------
class _LogCard extends StatelessWidget {
  const _LogCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: theme.colorScheme.primary.withOpacity(0.13),
            ),
            child: Icon(Icons.bug_report_outlined, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('引擎运行日志', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 3),
                Text(
                  '分身启动失败时，这里能看到具体是哪一步出错',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () async {
              final log = await AppState.I.fetchEngineLog();
              if (!context.mounted) return;
              await showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('引擎运行日志'),
                  content: SizedBox(
                    width: double.maxFinite,
                    height: 420,
                    child: SingleChildScrollView(
                      child: SelectableText(
                        log.isEmpty ? '（暂无日志）' : log,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () async {
                        await AppState.I.clearEngineLog();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('清空'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('关闭'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('查看'),
          ),
        ],
      ),
    );
  }
}

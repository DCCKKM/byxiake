import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/bridge.dart';
import '../core/models.dart';
import 'widgets/app_widgets.dart';

/// 添加应用面板：已安装应用 / 内置安装包 / 本地 APK
class AddAppSheet {
  AddAppSheet._();

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddAppSheet(),
    );
  }
}

class _AddAppSheet extends StatefulWidget {
  const _AddAppSheet();

  @override
  State<_AddAppSheet> createState() => _AddAppSheetState();
}

class _AddAppSheetState extends State<_AddAppSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 3, vsync: this);
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String? _busyKey;
  bool _importing = false;

  @override
  void dispose() {
    _tab.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- 操作

  Future<void> _addInstalled(InstalledApp app) async {
    if (_busyKey != null) return;
    setState(() => _busyKey = app.packageName);
    final inst = await AppState.I.addInstanceForInstalled(app);
    if (!mounted) return;
    setState(() => _busyKey = null);
    if (inst != null) {
      toast(context, '已导入「${app.label}」并创建 ${inst.displayLabel}');
    } else {
      toast(context, AppState.I.lastError ?? '导入失败', error: true);
    }
  }

  Future<void> _addBuiltin(BuiltinApk apk) async {
    if (_busyKey != null) return;
    setState(() => _busyKey = apk.asset);
    final count = AppState.I.autoAddCount <= 0 ? 1 : AppState.I.autoAddCount;
    final plugin = await AppState.I.importBuiltinApk(apk, count: count);
    if (!mounted) return;
    setState(() => _busyKey = null);
    if (plugin != null) {
      toast(context, '已导入「${plugin.label}」并创建 $count 个分身');
    } else {
      toast(context, AppState.I.lastError ?? '导入失败', error: true);
    }
  }

  Future<void> _pickLocalApk() async {
    if (_importing) return;
    setState(() => _importing = true);
    final picked = await Bridge.pickApk();
    if (!mounted) return;
    final uri = picked['uri']?.toString();
    if (uri == null || uri.isEmpty) {
      setState(() => _importing = false);
      if (picked['error'] != null) {
        toast(context, picked['error'].toString(), error: true);
      }
      return;
    }
    final count = await _askCount();
    if (!mounted) return;
    if (count == null) {
      setState(() => _importing = false);
      return;
    }
    final plugin = await AppState.I.importApkUri(uri, count: count);
    if (!mounted) return;
    setState(() => _importing = false);
    if (plugin != null) {
      toast(context, '已导入「${plugin.label}」并创建 $count 个分身');
      await AppState.I.refreshAll();
    } else {
      toast(context, AppState.I.lastError ?? '导入失败', error: true);
    }
  }

  Future<int?> _askCount() async {
    int count = AppState.I.autoAddCount <= 0 ? 1 : AppState.I.autoAddCount;
    return showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('创建几个分身？'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text('数量不限，随时可以再加。', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  IconButton(
                    onPressed: () => setLocal(() => count = (count - 1).clamp(1, 99).toInt()),
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      '$count',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setLocal(() => count = (count + 1).clamp(1, 99).toInt()),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, count), child: const Text('开始分身')),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- 构建

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = MediaQuery.of(context).size.height * 0.84;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withOpacity(0.16),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
            child: Row(
              children: <Widget>[
                Text(
                  '添加分身应用',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tab,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            tabs: const <Widget>[
              Tab(text: '已安装应用'),
              Tab(text: '内置安装包'),
              Tab(text: '本地 APK'),
            ],
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: AppState.I,
              builder: (context, _) => TabBarView(
                controller: _tab,
                children: <Widget>[
                  _buildInstalled(),
                  _buildBuiltin(),
                  _buildLocal(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstalled() {
    final st = AppState.I;
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? st.installed
        : st.installed
            .where((e) =>
                e.label.toLowerCase().contains(q) || e.packageName.toLowerCase().contains(q))
            .toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: '搜索本机已安装应用',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: '没有找到应用',
                  message: '试试其他关键词。',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final app = list[i];
                    final busy = _busyKey == app.packageName;
                    final has = st.pluginOf(app.packageName) != null;
                    return GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      radius: 18,
                      onTap: () => _addInstalled(app),
                      child: Row(
                        children: <Widget>[
                          AppIcon(path: app.iconPath, size: 46, radius: 14),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  app.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  app.packageName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withOpacity(0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (has) const Pill('已导入'),
                          const SizedBox(width: 8),
                          busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(
                                  Icons.add_circle_rounded,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildBuiltin() {
    final st = AppState.I;
    if (st.builtinApks.isEmpty) {
      return const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: '未发现内置安装包',
        message: '两种方式都可以：\n\n① 用 MT 管理器把 APK 放进\n/sdcard/分析2 、/sdcard/ByXiaKe\n或 /sdcard/Android/data/com.byxiake.clone/files/builtin\n（首次需在设置里授予「所有文件访问」权限）\n\n② 构建前放到工程 assets/builtin/ 目录，重新打包即可。',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: st.builtinApks.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.info_outline_rounded,
                    size: 18, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '点击即导入，并按设置创建 ${st.autoAddCount} 个分身（可在设置中调整数量）',
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          );
        }
        final apk = st.builtinApks[i - 1];
        final busy = _busyKey == apk.asset;
        return GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          radius: 18,
          onTap: () => _addBuiltin(apk),
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: const Color(0xFF00B894).withOpacity(0.14),
                ),
                child: const Icon(Icons.android_rounded, color: Color(0xFF00B894)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      apk.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        if (apk.external)
                          const Pill('手机目录', color: Color(0xFF2F80ED)),
                        if (apk.external) const SizedBox(width: 6),
                        if (apk.sizeLabel.isNotEmpty)
                          Pill(apk.sizeLabel, color: const Color(0xFF8E44AD)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      apk.asset,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.45),
                      ),
                    ),
                  ],
                ),
              ),
              busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.add_circle_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLocal() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: <Widget>[
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: <Widget>[
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.folder_open_rounded,
                  size: 34,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '从手机中选择 APK',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                '选中的 APK 会被复制到分身引擎的独立沙箱里，\n原应用无需安装到系统，也可实现多开分身。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              const SizedBox(height: 18),
              GradientButton(
                label: _importing ? '正在导入…' : '选择 APK 文件',
                icon: Icons.upload_file_rounded,
                loading: _importing,
                onPressed: _importing ? null : _pickLocalApk,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(Icons.lightbulb_outline_rounded, size: 16),
                  SizedBox(width: 8),
                  Text('小提示', style: TextStyle(fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 10),
              _tip('32 位应用需要设备支持 32 位运行环境；64 位应用需要 64 位环境。'),
              _tip('导入的 APK 会按需解压 native 库（.so），保证不同架构都能启动。'),
              _tip('分身数量没有上限，创建后可在应用详情页随时增删。'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.68),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

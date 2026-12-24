import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/bridge.dart';
import '../core/models.dart';
import 'widgets/app_widgets.dart';

class AppDetailPage extends StatefulWidget {
  const AppDetailPage({super.key, required this.packageName});

  final String packageName;

  @override
  State<AppDetailPage> createState() => _AppDetailPageState();
}

class _AppDetailPageState extends State<AppDetailPage> {
  bool _busy = false;

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    final inst = await AppState.I.addInstanceForPlugin(widget.packageName);
    if (!mounted) return;
    setState(() => _busy = false);
    if (inst != null) {
      toast(context, '已创建 ${inst.displayLabel}');
    } else {
      toast(context, AppState.I.lastError ?? '创建失败', error: true);
    }
  }

  Future<void> _launch(CloneInstance inst) async {
    final err = await AppState.I.launchInstance(inst.id);
    if (!mounted) return;
    if (err != null) {
      toast(context, err, error: true);
      await _showFailure(err);
      return;
    }
    toast(context, '已启动 ${inst.displayLabel}');

    // 桩 Activity 是异步启动的：稍等片刻回读原生失败原因，失败就把日志弹出来
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    final r = await Bridge.lastLaunchError();
    final e = (r['error'] ?? '').toString();
    if (e.isNotEmpty) {
      toast(context, e, error: true);
      await _showFailure(e);
    }
  }

  /// 启动失败时把引擎日志尾部直接显示出来，方便定位（也方便截图反馈）
  Future<void> _showFailure(String msg) async {
    final log = await AppState.I.fetchEngineLog();
    final lines = log.split('\n').where((e) => e.trim().isNotEmpty).toList();
    final tail = lines.length > 24 ? lines.sublist(lines.length - 24).join('\n') : lines.join('\n');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('分身启动失败'),
        content: SizedBox(
          width: double.maxFinite,
          height: 420,
          child: SingleChildScrollView(
            child: SelectableText(
              '$msg\n\n——— 引擎日志（最近 24 行）———\n$tail',
              style: const TextStyle(fontSize: 11, height: 1.5, fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: <Widget>[
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了')),
        ],
      ),
    );
  }

  Future<void> _rename(CloneInstance inst) async {
    final ctrl = TextEditingController(text: inst.displayLabel);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名分身'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await AppState.I.renameInstance(inst.id, name);
    if (!mounted) return;
    toast(context, '已重命名');
  }

  Future<void> _remove(CloneInstance inst) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除分身'),
        content: Text('确定删除「${inst.displayLabel}」吗？该分身内部数据会一并清除。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD63031)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await AppState.I.removeInstance(inst.id);
    if (!mounted) return;
    toast(context, '已删除');
  }

  Future<void> _showLog() async {
    final log = await AppState.I.fetchEngineLog();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('分身引擎日志'),
        content: SizedBox(
          width: double.maxFinite,
          height: 420,
          child: SingleChildScrollView(
            child: SelectableText(
              log.isEmpty ? '（暂无日志）' : log,
              style: const TextStyle(fontSize: 11.5, height: 1.5, fontFamily: 'monospace'),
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
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
        ],
      ),
    );
  }

  Future<void> _removePlugin() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除应用'),
        content: const Text('将移除该应用的所有分身与沙箱数据，确定继续？'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD63031)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await AppState.I.removePlugin(widget.packageName);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final plugin = st.pluginOf(widget.packageName);
        final list = st.instancesByPackage[widget.packageName] ?? <CloneInstance>[];
        final theme = Theme.of(context);

        if (plugin == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('应用详情')),
            body: const EmptyState(
              icon: Icons.remove_circle_outline_rounded,
              title: '应用已被移除',
              message: '该应用及其分身已被移除。',
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(plugin.label, overflow: TextOverflow.ellipsis),
            actions: <Widget>[
              IconButton(
                tooltip: '引擎日志',
                onPressed: _showLog,
                icon: const Icon(Icons.bug_report_outlined),
              ),
              IconButton(
                tooltip: '移除应用',
                onPressed: _removePlugin,
                icon: const Icon(Icons.delete_sweep_rounded),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _busy ? null : _add,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.add_rounded),
            label: const Text('新增分身'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: <Widget>[
              GlassCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        AppIcon(path: plugin.iconPath, size: 62, radius: 18),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                plugin.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                plugin.packageName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                  color: theme.colorScheme.onSurface.withOpacity(0.55),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  Pill('v${plugin.versionName.isEmpty ? '?' : plugin.versionName}'),
                                  Pill(plugin.abiLabel, color: const Color(0xFF2F80ED)),
                                  if (plugin.builtin)
                                    const Pill('内置APK',
                                        icon: Icons.inventory_2_rounded,
                                        color: Color(0xFF00B894)),
                                  if (plugin.sizeLabel.isNotEmpty)
                                    Pill(plugin.sizeLabel, color: const Color(0xFF8E44AD)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(color: theme.colorScheme.onSurface.withOpacity(0.08)),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _kv('启动组件', plugin.launchActivity.isEmpty ? '-' : _shortCls(plugin.launchActivity)),
                        ),
                        Expanded(child: _kv('分身数量', '${list.length} 个')),
                      ],
                    ),
                  ],
                ),
              ),
              if (plugin.unsupported)
                GlassCard(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(14),
                  borderColor: const Color(0xFFD63031),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(Icons.warning_amber_rounded,
                          color: Color(0xFFD63031), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text('该应用当前无法分身',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text(plugin.loadError,
                                style: const TextStyle(fontSize: 11.5, height: 1.45)),
                            const SizedBox(height: 6),
                            const Text(
                              '常见原因：APK 经过加固/加壳保护，或只导入了 split 分包。\n'
                              '换一个「官方完整安装包 / base.apk」再导入通常即可。',
                              style: TextStyle(fontSize: 11.5, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              SectionHeader(
                '分身列表',
                subtitle: '共 ${list.length} 个分身 · 数量不限',
                trailing: Pill('${list.length}'),
              ),
              if (list.isEmpty)
                const EmptyState(
                  icon: Icons.layers_clear_rounded,
                  title: '还没有分身',
                  message: '点击右下角「新增分身」即可创建。',
                )
              else
                ...list.map((inst) => _instanceTile(inst, theme)),
            ],
          ),
        );
      },
    );
  }

  Widget _kv(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          k,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
        const SizedBox(height: 3),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      ],
    );
  }

  String _shortCls(String cls) {
    final parts = cls.split('.');
    if (parts.length <= 2) return cls;
    return '${parts[parts.length - 2]}.${parts.last}';
  }

  Widget _instanceTile(CloneInstance inst, ThemeData theme) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 18,
      onTap: () => _launch(inst),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: theme.colorScheme.primary.withOpacity(0.13),
            ),
            alignment: Alignment.center,
            child: Text(
              '${inst.index + 1}',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.primary,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  inst.displayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  '沙箱 ID: ${inst.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withOpacity(0.5),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '启动',
            icon: const Icon(Icons.play_circle_fill_rounded, size: 26),
            color: theme.colorScheme.primary,
            onPressed: () => _launch(inst),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (v) async {
              switch (v) {
                case 'rename':
                  await _rename(inst);
                  break;
                case 'clear':
                  await AppState.I.clearInstanceData(inst.id);
                  if (!mounted) return;
                  toast(context, '已清空分身数据');
                  break;
                case 'delete':
                  await _remove(inst);
                  break;
              }
            },
            itemBuilder: (_) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'rename', child: Text('重命名')),
              PopupMenuItem<String>(value: 'clear', child: Text('清空数据')),
              PopupMenuItem<String>(value: 'delete', child: Text('删除分身')),
            ],
          ),
        ],
      ),
    );
  }
}

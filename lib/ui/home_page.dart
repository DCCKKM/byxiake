import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/constants.dart';
import '../core/models.dart';
import 'add_app_sheet.dart';
import 'app_detail_page.dart';
import 'settings_page.dart';
import 'theme/app_theme.dart';
import 'widgets/app_widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  bool _quickBusy = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _quickAdd(PluginApp plugin) async {
    if (_quickBusy) return;
    setState(() => _quickBusy = true);
    final inst = await AppState.I.addInstanceForPlugin(plugin.packageName);
    if (!mounted) return;
    setState(() => _quickBusy = false);
    if (inst != null) {
      toast(context, '已为「${plugin.label}」创建 ${inst.displayLabel}');
    } else {
      toast(context, AppState.I.lastError ?? '创建失败', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final plugins = st.activePlugins;
        final q = _query.trim().toLowerCase();
        final filtered = q.isEmpty
            ? plugins
            : plugins
                .where((p) =>
                    p.label.toLowerCase().contains(q) ||
                    p.packageName.toLowerCase().contains(q))
                .toList();

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => AddAppSheet.show(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('添加应用'),
          ),
          body: RefreshIndicator(
            edgeOffset: 120,
            onRefresh: () => st.refreshAll(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: <Widget>[
                SliverToBoxAdapter(child: _buildHeader(context, st, plugins)),
                SliverToBoxAdapter(child: _buildSearch(context, plugins.length)),
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.layers_outlined,
                      title: plugins.isEmpty ? '还没有分身' : '没有匹配的应用',
                      message: plugins.isEmpty
                          ? '点击右下角「添加应用」，从已安装应用、内置安装包或本地 APK 中\n选择要分身的软件，数量不限。'
                          : '换个关键词试试，或者到设置里调整显示筛选。',
                      action: plugins.isEmpty
                          ? GradientButton(
                              label: '立即添加应用',
                              icon: Icons.add_rounded,
                              expanded: false,
                              onPressed: () => AddAppSheet.show(context),
                            )
                          : null,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.92,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final plugin = filtered[i];
                          final count = st.instancesByPackage[plugin.packageName]?.length ?? 0;
                          return _PluginCard(
                            plugin: plugin,
                            count: count,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => AppDetailPage(packageName: plugin.packageName),
                              ),
                            ),
                            onLongPress: () => _quickAdd(plugin),
                          );
                        },
                        childCount: filtered.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- 头部

  Widget _buildHeader(BuildContext context, AppState st, List<PluginApp> plugins) {
    return HeaderGradient(
      height: 252,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const BrandLogo(size: 54, radius: 18),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          AppConst.appName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          AppConst.slogan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '设置',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
                    ),
                    icon: const Icon(Icons.settings_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  _StatTile(
                    icon: Icons.layers_rounded,
                    value: '${st.totalInstances}',
                    label: '分身总数',
                  ),
                  const SizedBox(width: 10),
                  _StatTile(
                    icon: Icons.apps_rounded,
                    value: '${plugins.length}',
                    label: '已分身应用',
                  ),
                  const SizedBox(width: 10),
                  _StatTile(
                    icon: Icons.memory_rounded,
                    value: st.device.archLabel,
                    label: st.device.support32 && st.device.support64 ? '32/64 双架构' : '当前进程',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 搜索

  Widget _buildSearch(BuildContext context, int total) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '搜索已分身应用',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
              fillColor: theme.brightness == Brightness.dark
                  ? const Color(0xFF171A23)
                  : Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                '共 $total 个应用 · 无限多开',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.55)),
              ),
              const Spacer(),
              if (_quickBusy)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ 统计块

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ 应用卡片

class _PluginCard extends StatelessWidget {
  const _PluginCard({
    required this.plugin,
    required this.count,
    required this.onTap,
    required this.onLongPress,
  });

  final PluginApp plugin;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seed = theme.colorScheme.primary;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              AppIcon(path: plugin.iconPath, size: 50, radius: 15),
              const Spacer(),
              if (plugin.unsupported)
                const Pill('不兼容', icon: Icons.warning_amber_rounded, color: Color(0xFFD63031))
              else if (plugin.builtin)
                const Pill('内置', icon: Icons.inventory_2_rounded, color: Color(0xFF00B894)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            plugin.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            plugin.versionName.isEmpty ? plugin.packageName : 'v${plugin.versionName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall
                ?.copyWith(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5)),
          ),
          const Spacer(),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: seed.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.bolt_rounded, size: 13, color: seed),
                      const SizedBox(width: 4),
                      Text(
                        '$count 个分身',
                        style: TextStyle(color: seed, fontSize: 11.5, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

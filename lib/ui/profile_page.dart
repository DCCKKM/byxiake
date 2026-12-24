import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/bridge.dart';
import 'widgets/app_widgets.dart';

/// 系统分身（工作资料 / Work Profile）
///
/// 原理：用设备管理员创建一个独立的 Android 用户「工作资料」，
/// 把真实应用原封不动装进去运行 —— 相当于系统级双开。
/// 微信、加固包、任何应用都能跑，因为它们根本没被虚拟化。
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with WidgetsBindingObserver {
  bool _loading = true;
  bool _isOwner = false;
  bool _profileReady = false;
  String _command = '';
  List<Map<String, dynamic>> _apps = <Map<String, dynamic>>[];
  String? _busy;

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
    final st = await Bridge.profileState();
    final apps = await Bridge.profileApps();
    if (!mounted) return;
    setState(() {
      _isOwner = st['isDeviceOwner'] == true;
      _profileReady = st['profileReady'] == true;
      _command = (st['command'] ?? '').toString();
      _apps = ((apps['apps'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      _loading = false;
    });
  }

  Future<void> _create() async {
    setState(() => _busy = 'create');
    final r = await Bridge.profileCreate();
    if (!mounted) return;
    setState(() => _busy = null);
    if (r['error'] != null) {
      toast(context, r['error'].toString(), error: true);
    } else {
      toast(context, '工作资料已创建');
    }
    await _refresh();
  }

  Future<void> _pickAndInstall() async {
    await AppState.I.refreshAll();
    if (!mounted) return;
    final app = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AppPicker(apps: AppState.I.installed),
    );
    if (app == null || !mounted) return;

    setState(() => _busy = 'install');
    final r = await Bridge.profileInstall(app['packageName'].toString());
    if (!mounted) return;
    setState(() => _busy = null);
    if (r['error'] != null) {
      toast(context, r['error'].toString(), error: true);
    } else {
      toast(context, '已装进工作资料：${app['label']}');
    }
    await _refresh();
  }

  Future<void> _launch(Map<String, dynamic> app) async {
    final r = await Bridge.profileLaunch(app['packageName'].toString());
    if (!mounted) return;
    if (r['error'] != null) {
      toast(context, r['error'].toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('系统分身（工作资料）')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: <Widget>[
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            _isOwner ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded,
                            color: _isOwner
                                ? const Color(0xFF00B894)
                                : theme.colorScheme.error,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _isOwner ? '已获得设备管理员权限' : '尚未获得设备管理员权限',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '系统分身会创建一个独立的 Android 用户「工作资料」，'
                        '把真实应用原样装进去运行。\n'
                        '微信、加固包、任何应用都能跑，因为它没有被虚拟化。',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.55,
                          color: theme.colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                      if (!_isOwner) ...<Widget>[
                        const SizedBox(height: 14),
                        const Text('一次性授权（电脑 + adb，执行一次即可）',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurface.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: SelectableText(
                            _command,
                            style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '注意：执行前需在系统里移除所有已登录的账号（Google/小米/厂商账号），'
                          '否则系统会拒绝设置 Device Owner。\n'
                          '执行完回到本页即可。',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 12),
                        GradientButton(
                          label: '我已执行，重新检测',
                          icon: Icons.refresh_rounded,
                          onPressed: _refresh,
                        ),
                      ],
                    ],
                  ),
                ),
                if (_isOwner) ...<Widget>[
                  const SectionHeader('工作资料'),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              _profileReady
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: _profileReady
                                  ? const Color(0xFF00B894)
                                  : theme.colorScheme.onSurface.withOpacity(0.4),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _profileReady ? '工作资料已就绪' : '还没有创建工作资料',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (!_profileReady)
                          GradientButton(
                            label: '创建工作资料',
                            icon: Icons.add_to_queue_rounded,
                            loading: _busy == 'create',
                            onPressed: _busy == null ? _create : null,
                          )
                        else
                          GradientButton(
                            label: _busy == 'install' ? '正在安装…' : '把本机应用装进工作资料',
                            icon: Icons.install_mobile_rounded,
                            loading: _busy == 'install',
                            onPressed: _busy == null ? _pickAndInstall : null,
                          ),
                      ],
                    ),
                  ),
                  if (_profileReady) ...<Widget>[
                    SectionHeader(
                      '工作资料里的应用',
                      subtitle: '点一下即可在工作资料里启动（真正的双开）',
                      trailing: Pill('${_apps.length}'),
                    ),
                    if (_apps.isEmpty)
                      const EmptyState(
                        icon: Icons.apps_outlined,
                        title: '工作资料里还没有应用',
                        message: '点上面的「把本机应用装进工作资料」，\n选择微信即可开出第二个微信。',
                      )
                    else
                      ..._apps.map(
                        (a) => GlassCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          radius: 18,
                          onTap: () => _launch(a),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: theme.colorScheme.primary.withOpacity(0.13),
                                ),
                                child: Icon(Icons.android_rounded,
                                    color: theme.colorScheme.primary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      (a['label'] ?? '').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      (a['packageName'] ?? '').toString(),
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
                              Icon(Icons.play_circle_fill_rounded,
                                  color: theme.colorScheme.primary, size: 26),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------

class _AppPicker extends StatefulWidget {
  const _AppPicker({required this.apps});

  final List<dynamic> apps;

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final list = widget.apps
        .where((e) => _q.isEmpty ||
            e.label.toString().toLowerCase().contains(_q.toLowerCase()) ||
            e.packageName.toString().toLowerCase().contains(_q))
        .toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
                Text('选择要装进工作资料的应用',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w900)),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: '搜索应用（例如 微信）',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final app = list[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    radius: 18,
                    onTap: () => Navigator.pop(context, <String, dynamic>{
                      'packageName': app.packageName,
                      'label': app.label,
                    }),
                    child: Row(
                      children: <Widget>[
                        AppIcon(path: app.iconPath, size: 42, radius: 13),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(app.label.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(app.packageName.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurface.withOpacity(0.5),
                                  )),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded,
                            size: 15, color: theme.colorScheme.primary),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

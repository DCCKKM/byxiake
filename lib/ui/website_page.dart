import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/bridge.dart';
import '../core/constants.dart';
import 'widgets/app_widgets.dart';

/// 软件内展示官方网站：内嵌 WebView（原生平台视图），失败可回退到系统浏览器
class WebsitePage extends StatefulWidget {
  const WebsitePage({super.key, this.url = AppConst.website});

  final String url;

  @override
  State<WebsitePage> createState() => _WebsitePageState();
}

class _WebsitePageState extends State<WebsitePage> {
  bool _failed = false;

  bool get _canUsePlatformView =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('官方网站'),
        actions: <Widget>[
          IconButton(
            tooltip: '在浏览器中打开',
            icon: const Icon(Icons.open_in_browser_rounded),
            onPressed: () => Bridge.openExternal(widget.url),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            color: theme.colorScheme.primary.withOpacity(0.08),
            child: Row(
              children: <Widget>[
                Icon(Icons.verified_rounded, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _failed || !_canUsePlatformView
                ? _fallback(context)
                : AndroidView(
                    viewType: AppConst.webViewType,
                    creationParams: <String, dynamic>{'url': widget.url},
                    creationParamsCodec: const StandardMessageCodec(),
                    onPlatformViewCreated: (_) {},
                    gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
                  ),
          ),
        ],
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        const SizedBox(height: 20),
        BrandLogo(size: 78, radius: 24),
        const SizedBox(height: 20),
        Center(
          child: Text(
            AppConst.appName,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            AppConst.slogan,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: theme.colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
        const SizedBox(height: 26),
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.public_rounded, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  const Text('官方网站', style: TextStyle(fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              SelectableText(
                AppConst.website,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: '在浏览器中打开',
                icon: Icons.open_in_new_rounded,
                onPressed: () => Bridge.openExternal(AppConst.website),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('版本信息', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              _kv('版本', 'v${AppConst.version} (${AppConst.buildNumber})'),
              _kv('包名', 'com.byxiake.clone'),
              _kv('官网', AppConst.websiteDisplay),
              _kv('平台', Platform.isAndroid ? 'Android' : Platform.operatingSystem),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 70,
              child: Text(
                k,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
                ),
              ),
            ),
            Expanded(
              child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/constants.dart';
import 'widgets/app_widgets.dart';

/// 启动页：展示初始化进度
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final seed = Theme.of(context).colorScheme.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? <Color>[
                    Color.lerp(seed, Colors.black, 0.62)!,
                    const Color(0xFF07080B),
                  ]
                : <Color>[
                    seed,
                    Color.lerp(seed, Colors.white, 0.5)!,
                  ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              const Spacer(flex: 3),
              const BrandLogo(size: 96, radius: 30),
              const SizedBox(height: 22),
              const Text(
                AppConst.appName,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppConst.slogan,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 12.5,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(flex: 4),
              SizedBox(
                width: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    backgroundColor: Colors.white.withOpacity(0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                st.bootTip,
                style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12.5),
              ),
              const SizedBox(height: 40),
              Text(
                'v${AppConst.version} · ${AppConst.websiteDisplay}',
                style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

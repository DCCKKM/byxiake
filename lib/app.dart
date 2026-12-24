import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_state.dart';
import 'core/constants.dart';
import 'ui/home_page.dart';
import 'ui/splash_page.dart';
import 'ui/theme/app_theme.dart';

class ByXiaKeApp extends StatelessWidget {
  const ByXiaKeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final seed = AppPalette.accent(st.accentIndex);
        return MaterialApp(
          title: AppConst.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(seed),
          darkTheme: AppTheme.dark(seed),
          themeMode: <ThemeMode>[
            ThemeMode.system,
            ThemeMode.light,
            ThemeMode.dark,
          ][st.themeMode.clamp(0, 2).toInt()],
          builder: (context, child) {
            // 锁定文字缩放上限，保证界面美观不乱版
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(
                  mq.textScaler.scale(1).clamp(0.9, 1.15).toDouble(),
                ),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: st.booting ? const SplashPage() : const HomePage(),
        );
      },
    );
  }
}

/// 首次进入时设置状态栏样式
void setupSystemUi() {
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}

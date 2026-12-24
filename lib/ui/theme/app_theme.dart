import 'package:flutter/material.dart';

/// 主题色板
class AppPalette {
  AppPalette._();

  static const List<Color> accents = <Color>[
    Color(0xFF6C5CE7),
    Color(0xFF2F80ED),
    Color(0xFF00B894),
    Color(0xFFFF7A45),
    Color(0xFFE84393),
    Color(0xFF8E44AD),
  ];

  static const List<String> accentNames = <String>[
    '星云紫',
    '深海蓝',
    '侠客绿',
    '丹霞橙',
    '樱绯红',
    '紫罗兰',
  ];

  static Color accent(int index) => accents[index % accents.length];

  /// 主渐变
  static LinearGradient gradient(Color seed, {bool dark = false}) {
    final second = Color.lerp(seed, dark ? Colors.black : Colors.white, dark ? 0.35 : 0.45)!;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? <Color>[
              Color.lerp(seed, Colors.black, 0.55)!,
              Color.lerp(second, Colors.black, 0.65)!,
            ]
          : <Color>[seed, second],
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData light(Color seed) => _build(seed, Brightness.light);
  static ThemeData dark(Color seed) => _build(seed, Brightness.dark);

  static ThemeData _build(Color seed, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: brightness == Brightness.dark
          ? const Color(0xFF15171F)
          : const Color(0xFFFFFFFF),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF0B0C11)
          : const Color(0xFFF4F5FA),
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: brightness == Brightness.dark ? Colors.white : const Color(0xFF15171F),
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      textTheme: Typography.material2021(platform: TargetPlatform.android)
          .black
          .apply(
            bodyColor: brightness == Brightness.dark ? Colors.white : const Color(0xFF15171F),
            displayColor: brightness == Brightness.dark ? Colors.white : const Color(0xFF15171F),
          ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: seed.withOpacity(0.6), width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: seed,
        foregroundColor: Colors.white,
        elevation: 6,
        extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dividerTheme: DividerThemeData(
        space: 1,
        thickness: 1,
        color: brightness == Brightness.dark
            ? Colors.white.withOpacity(0.06)
            : Colors.black.withOpacity(0.06),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: seed,
        thumbColor: seed,
        overlayColor: seed.withOpacity(0.16),
      ),
    );
  }
}

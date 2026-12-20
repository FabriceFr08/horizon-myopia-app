import 'package:flutter/material.dart';

import 'brand.dart';

/// Choix d'apparence proposé dans le profil.
enum ThemeChoice { system, light, dark, black }

/// Thème de l'app : Material 3, couleurs « lever de soleil sur l'horizon ».
class HorizonTheme {
  static const Color seed = Brand.sky;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: seed).copyWith(
      primary: const Color(0xFF1F5FA8),
      secondary: Brand.teal,
      tertiary: Brand.sun,
      surface: const Color(0xFFF6F8FC),
      surfaceContainerLow: Colors.white,
    );
    return _fromScheme(scheme);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark)
        .copyWith(secondary: const Color(0xFF5FD0D3), tertiary: const Color(0xFFFFC45C));
    return _fromScheme(scheme);
  }

  /// Noir pur : confortable le soir, économe sur les écrans OLED.
  static ThemeData black() {
    final base = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);
    final scheme = base.copyWith(
      secondary: const Color(0xFF5FD0D3),
      tertiary: const Color(0xFFFFC45C),
      surface: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: const Color(0xFF0E0E10),
      surfaceContainer: const Color(0xFF141417),
      surfaceContainerHigh: const Color(0xFF1B1B1F),
      surfaceContainerHighest: const Color(0xFF222227),
    );
    return _fromScheme(scheme).copyWith(scaffoldBackgroundColor: Colors.black);
  }

  static ThemeData _fromScheme(ColorScheme scheme) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final t = base.textTheme;
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: t.copyWith(
        displayLarge: t.displayLarge?.copyWith(fontWeight: FontWeight.w700),
        displayMedium: t.displayMedium?.copyWith(fontWeight: FontWeight.w700),
        displaySmall: t.displaySmall?.copyWith(fontWeight: FontWeight.w700),
        headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
        headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: t.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.35)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(shape: const StadiumBorder()),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          t.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }
}

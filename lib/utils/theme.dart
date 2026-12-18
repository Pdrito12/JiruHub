import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';

/// Paleta de JiruHub inspirada en el diseño amarillo/negro.
class JiruColors {
  static const yellow = Color(0xFFFFC107);
  static const yellowLight = Color(0xFFFFD54F);
  static const yellowDark = Color(0xFFD9A400);
  static const black = Color(0xFF0B0B0B);
  static const surface = Color(0xFF161616);
  static const surfaceAlt = Color(0xFF1F1F1F);
}

/// Azul/amarillo de acento para fluent_ui (escritorio).
final fluent.AccentColor jiruAccent = fluent.AccentColor.swatch(const {
  'darkest': Color(0xFF8A6D00),
  'darker': Color(0xFFB38800),
  'dark': Color(0xFFD9A400),
  'normal': JiruColors.yellow,
  'light': JiruColors.yellowLight,
  'lighter': Color(0xFFFFE082),
  'lightest': Color(0xFFFFF8E1),
});

/// Tema Material (Android) con acentos amarillos.
ThemeData jiruMaterialTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: JiruColors.yellow,
    brightness: brightness,
  ).copyWith(
    primary: isDark ? JiruColors.yellow : JiruColors.yellowDark,
    onPrimary: Colors.black,
    secondary: JiruColors.yellow,
    onSecondary: Colors.black,
    surface: isDark ? JiruColors.black : Colors.white,
    onSurface: isDark ? Colors.white : Colors.black,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        isDark ? JiruColors.black : const Color(0xFFFAFAFA),
    iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? JiruColors.black : Colors.white,
      foregroundColor: isDark ? Colors.white : Colors.black,
      centerTitle: false,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: JiruColors.yellow,
      linearTrackColor: JiruColors.surfaceAlt,
      circularTrackColor: JiruColors.surfaceAlt,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: JiruColors.yellow,
        foregroundColor: Colors.black,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: JiruColors.yellow,
        foregroundColor: Colors.black,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: isDark ? JiruColors.yellow : JiruColors.yellowDark,
        side: const BorderSide(color: JiruColors.yellow, width: 1.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: isDark ? JiruColors.yellow : JiruColors.yellowDark,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: isDark ? JiruColors.surface : Colors.white,
      selectedColor: JiruColors.yellow,
      side: const BorderSide(color: JiruColors.yellow),
      labelStyle: TextStyle(
        color: isDark ? Colors.white : Colors.black,
        fontWeight: FontWeight.w600,
      ),
      checkmarkColor: Colors.black,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: isDark ? JiruColors.black : Colors.white,
      indicatorColor: JiruColors.yellow.withValues(alpha: 0.28),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? JiruColors.yellow
              : (isDark ? Colors.white70 : Colors.black54),
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? JiruColors.yellow
              : (isDark ? Colors.white70 : Colors.black54),
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.bold
              : FontWeight.normal,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: isDark ? JiruColors.black : Colors.white,
      indicatorColor: JiruColors.yellow.withValues(alpha: 0.28),
      selectedIconTheme: const IconThemeData(color: JiruColors.yellow),
      unselectedIconTheme: IconThemeData(
        color: isDark ? Colors.white70 : Colors.black54,
      ),
      selectedLabelTextStyle: const TextStyle(
        color: JiruColors.yellow,
        fontWeight: FontWeight.bold,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: isDark ? Colors.white70 : Colors.black54,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? JiruColors.surface : Colors.white,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: JiruColors.yellow.withValues(alpha: 0.45),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: JiruColors.yellow, width: 1.6),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: JiruColors.yellow.withValues(alpha: 0.18),
    ),
  );
}

/// Tema fluent_ui (escritorio) con acento amarillo.
fluent.FluentThemeData jiruFluentTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return fluent.FluentThemeData(
    brightness: brightness,
    accentColor: jiruAccent,
    scaffoldBackgroundColor: isDark ? JiruColors.black : Colors.white,
    acrylicBackgroundColor: isDark ? JiruColors.surface : Colors.white,
    visualDensity: VisualDensity.standard,
    iconTheme: const fluent.IconThemeData(
      color: JiruColors.yellow,
      size: 18.0,
    ),
  );
}

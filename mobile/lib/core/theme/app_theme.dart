/// Sistema visual y temas de RArchiver.
///
/// Evita el minimalismo extremo con superficies en capas, acento cobre/óxido
/// inspirado en Rust (#D95B26 / #F07B3F), bordes definidos y colores distintos
/// por categoría de archivo para una lectura instantánea desde el teléfono.
library;

import 'package:flutter/material.dart';

class AppPalette {
  // Identidad Rust cálida y reconocible
  static const Color rustPrimary = Color(0xFFD95B26);
  static const Color rustBright = Color(0xFFF07B3F);
  static const Color rustDeep = Color(0xFF9F3A12);
  static const Color tealAccent = Color(0xFF1E9E89);

  // Superficies oscuras de alto contraste
  static const Color darkBg = Color(0xFF0E1319);
  static const Color darkSurface = Color(0xFF161E28);
  static const Color darkCard = Color(0xFF1D2734);
  static const Color darkBorder = Color(0xFF2B394A);

  // Superficies claras cálidas
  static const Color lightBg = Color(0xFFF3EFEA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFAF7F3);
  static const Color lightBorder = Color(0xFFDCD3C8);

  // Colores semánticos por tipo de archivo
  static const Color folder = Color(0xFFE9A02E);
  static const Color archive = Color(0xFFD95B26);
  static const Color image = Color(0xFF2B90E2);
  static const Color video = Color(0xFFDC4C64);
  static const Color audio = Color(0xFF8C5CE6);
  static const Color document = Color(0xFF3E63DD);
  static const Color apk = Color(0xFF1E9E6E);
  static const Color code = Color(0xFF1294A8);
  static const Color other = Color(0xFF6B7B8C);
}

class AppTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppPalette.rustPrimary,
      brightness: Brightness.dark,
      primary: AppPalette.rustBright,
      secondary: AppPalette.tealAccent,
      surface: AppPalette.darkSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppPalette.darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppPalette.darkSurface,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppPalette.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppPalette.darkBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppPalette.darkSurface,
        indicatorColor: AppPalette.rustPrimary.withValues(alpha: 0.28),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppPalette.rustPrimary,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.darkBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.rustBright, width: 1.8),
        ),
      ),
      dividerColor: AppPalette.darkBorder,
    );
  }

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppPalette.rustPrimary,
      brightness: Brightness.light,
      primary: AppPalette.rustPrimary,
      secondary: AppPalette.tealAccent,
      surface: AppPalette.lightSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppPalette.lightBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppPalette.lightSurface,
        foregroundColor: Color(0xFF1A222C),
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppPalette.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppPalette.lightBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppPalette.lightSurface,
        indicatorColor: AppPalette.rustPrimary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppPalette.rustPrimary,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.lightCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.rustPrimary, width: 1.8),
        ),
      ),
      dividerColor: AppPalette.lightBorder,
    );
  }
}

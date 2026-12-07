import 'package:flutter/material.dart';

class MagicSortTheme {
  static const Color spaceNavy = Color(0xFF0B132B);
  static const Color deepSpace = Color(0xFF1C2541);
  static const Color nebula = Color(0xFF3A506B);
  static const Color starlight = Color(0xFFE8F1F5);
  static const Color accent = Color(0xFFFF9F1C);
  static const Color success = Color(0xFF2EC4B6);
  static const Color danger = Color(0xFFE71D36);

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Roboto', // system; Korean glyphs available on devices
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.dark,
        primary: accent,
        surface: deepSpace,
      ),
    );
    return base.copyWith(
      scaffoldBackgroundColor: spaceNavy,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: starlight,
          letterSpacing: 0.5,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: spaceNavy,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: starlight),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: deepSpace,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: const TextStyle(
          color: starlight,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(color: starlight, fontSize: 15),
      ),
    );
  }
}
